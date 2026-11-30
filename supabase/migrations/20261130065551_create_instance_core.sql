create table if not exists public.instances (
  id uuid primary key default gen_random_uuid(),
  title text not null check (char_length(btrim(title)) between 2 and 80),
  description text not null default '' check (char_length(description) <= 5000),
  scenario_entry_id uuid references public.entries(id) on delete set null,
  created_by uuid not null references auth.users(id) on delete restrict,
  gm_id uuid not null references auth.users(id) on delete restrict,
  status text not null default 'draft'
    check (status in ('draft','recruiting','active','completed','cancelled')),
  visibility text not null default 'public'
    check (visibility in ('public','private')),
  max_players smallint not null default 10 check (max_players between 1 and 10),
  duration_hours smallint not null default 72 check (duration_hours between 1 and 336),
  starts_at timestamptz,
  started_at timestamptz,
  ended_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (created_by = gm_id),
  check (ended_at is null or started_at is not null)
);

create index if not exists instances_status_created_idx
  on public.instances(status, created_at desc);
create index if not exists instances_gm_idx
  on public.instances(gm_id, created_at desc);

create table if not exists public.instance_members (
  id uuid primary key default gen_random_uuid(),
  instance_id uuid not null references public.instances(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  character_id uuid not null references public.characters(id) on delete restrict,
  member_role text not null default 'player' check (member_role = 'player'),
  status text not null default 'pending'
    check (status in ('pending','approved','rejected','left','removed')),
  joined_at timestamptz not null default now(),
  reviewed_at timestamptz,
  reviewed_by uuid references auth.users(id) on delete set null,
  unique (instance_id, user_id),
  unique (instance_id, character_id)
);

create index if not exists instance_members_user_idx
  on public.instance_members(user_id, status);
create index if not exists instance_members_instance_status_idx
  on public.instance_members(instance_id, status);

create or replace function private.ir_validate_instance_member_insert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_instance public.instances%rowtype;
begin
  if auth.uid() is null or new.user_id <> auth.uid() then
    raise exception '只能替自己的帳號申請加入副本。' using errcode = '42501';
  end if;
  if private.ir_is_super_admin() then
    raise exception '最高管理員僅能以觀察員身分查看副本，不可加入玩家席位。' using errcode = '42501';
  end if;
  if new.member_role <> 'player' or new.status <> 'pending' then
    raise exception '玩家申請只能建立待審核的玩家席位。' using errcode = '42501';
  end if;
  select * into v_instance from public.instances where id = new.instance_id for update;
  if not found or v_instance.status <> 'recruiting' then
    raise exception '此副本目前不開放加入。' using errcode = '22023';
  end if;
  if v_instance.visibility <> 'public' and v_instance.gm_id <> auth.uid() then
    raise exception '此副本不開放公開申請。' using errcode = '42501';
  end if;
  if not exists (
    select 1 from public.characters c
    where c.id = new.character_id and c.owner_id = auth.uid() and c.status = 'active'
  ) then
    raise exception '只能使用自己已核准的角色申請。' using errcode = '42501';
  end if;
  if (select count(*) from public.instance_members m
      where m.instance_id = new.instance_id and m.status = 'approved') >= v_instance.max_players then
    raise exception '副本玩家名額已滿。' using errcode = '22023';
  end if;
  return new;
end;
$$;

drop trigger if exists ir_validate_instance_member_insert on public.instance_members;
create trigger ir_validate_instance_member_insert
before insert on public.instance_members
for each row execute function private.ir_validate_instance_member_insert();

alter table public.instances enable row level security;
alter table public.instance_members enable row level security;

drop policy if exists "signed-in users read public instances" on public.instances;
create policy "signed-in users read public instances"
on public.instances for select to authenticated
using (visibility = 'public' or gm_id = (select auth.uid()) or (select private.ir_is_admin()));

drop policy if exists "gms create own instances" on public.instances;
create policy "gms create own instances"
on public.instances for insert to authenticated
with check (
  created_by = (select auth.uid())
  and gm_id = (select auth.uid())
  and status = 'draft'
  and (select private.ir_is_gm_or_admin())
);

drop policy if exists "gms update own instances" on public.instances;
create policy "gms update own instances"
on public.instances for update to authenticated
using (gm_id = (select auth.uid()) or (select private.ir_is_admin()))
with check (gm_id = (select auth.uid()) or (select private.ir_is_admin()));

drop policy if exists "members and gms read instance members" on public.instance_members;
create policy "members and gms read instance members"
on public.instance_members for select to authenticated
using (
  user_id = (select auth.uid())
  or exists (
    select 1 from public.instances i
    where i.id = instance_id
      and (i.gm_id = (select auth.uid()) or (select private.ir_is_admin()))
  )
);

drop policy if exists "players request instance membership" on public.instance_members;
create policy "players request instance membership"
on public.instance_members for insert to authenticated
with check (
  user_id = (select auth.uid())
  and member_role = 'player'
  and status = 'pending'
  and exists (
    select 1 from public.instances i
    where i.id = instance_id
      and i.status = 'recruiting'
      and i.visibility = 'public'
  )
);

drop policy if exists "gms review instance membership" on public.instance_members;
create policy "gms review instance membership"
on public.instance_members for update to authenticated
using (
  exists (
    select 1 from public.instances i
    where i.id = instance_id
      and (i.gm_id = (select auth.uid()) or (select private.ir_is_admin()))
  )
)
with check (
  member_role = 'player'
  and exists (
    select 1 from public.instances i
    where i.id = instance_id
      and (i.gm_id = (select auth.uid()) or (select private.ir_is_admin()))
  )
);

revoke all on function private.ir_validate_instance_member_insert() from public, anon, authenticated;
grant select, insert, update on public.instances to authenticated;
grant select, insert, update on public.instance_members to authenticated;
