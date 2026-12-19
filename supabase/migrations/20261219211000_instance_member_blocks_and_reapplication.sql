create table if not exists public.instance_member_blocks (
  id uuid primary key default gen_random_uuid(),
  instance_id uuid not null references public.instances(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  blocked_by uuid not null references auth.users(id) on delete restrict,
  blocked_at timestamptz not null default now(),
  unique (instance_id, user_id)
);

alter table public.instance_member_blocks enable row level security;
revoke all on public.instance_member_blocks from public, anon, authenticated;

create or replace function private.ir_reject_blocked_instance_member()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if new.status in ('pending','approved','active','joined')
     and exists (
       select 1
       from public.instance_member_blocks b
       where b.instance_id = new.instance_id
         and b.user_id = new.user_id
     ) then
    raise exception '你已被此副本房主封鎖，無法重新加入。' using errcode = '42501';
  end if;
  return new;
end;
$function$;

drop trigger if exists ir_reject_blocked_instance_member on public.instance_members;
create trigger ir_reject_blocked_instance_member
before insert or update on public.instance_members
for each row execute function private.ir_reject_blocked_instance_member();
revoke all on function private.ir_reject_blocked_instance_member() from public, anon, authenticated;

create or replace function private.ir_apply_to_instance(
  p_instance_id uuid,
  p_character_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_instance public.instances%rowtype;
  v_member public.instance_members%rowtype;
  v_character_id uuid := p_character_id;
  v_character_name text;
  v_has_formal_character boolean;
  v_has_member boolean;
begin
  if v_user_id is null then
    raise exception '請先登入。' using errcode = '28000';
  end if;
  if private.ir_is_super_admin() then
    raise exception '最高管理員僅能以觀察員身分查看副本，不可申請玩家席位。' using errcode = '42501';
  end if;

  select * into v_instance
  from public.instances
  where id = p_instance_id
  for update;
  if not found
     or v_instance.gm_id = v_user_id
     or v_instance.status <> 'recruiting'
     or v_instance.visibility <> 'public' then
    raise exception '只有公開招募中的副本接受玩家報名。' using errcode = '42501';
  end if;
  if exists (
    select 1
    from public.instance_member_blocks b
    where b.instance_id = p_instance_id
      and b.user_id = v_user_id
  ) then
    raise exception '你已被此副本房主封鎖，無法重新加入。' using errcode = '42501';
  end if;

  select exists (
    select 1
    from public.characters c
    where c.owner_id = v_user_id
      and c.status = 'active'
      and c.is_test_character = false
  ) into v_has_formal_character;

  if v_has_formal_character then
    if v_character_id is null or not exists (
      select 1
      from public.characters c
      where c.id = v_character_id
        and c.owner_id = v_user_id
        and c.status = 'active'
        and c.is_test_character = false
    ) then
      raise exception '請選擇自己的已核准正式角色。' using errcode = '42501';
    end if;
  else
    if v_instance.is_flow_test is not true or v_instance.test_mode is true then
      raise exception '此副本需要正式角色才能報名。' using errcode = '42501';
    end if;
    if p_character_id is not null then
      raise exception '沒有正式角色時，流程測試副本會使用專屬臨時角色。' using errcode = '22023';
    end if;
  end if;

  select * into v_member
  from public.instance_members
  where instance_id = p_instance_id
    and user_id = v_user_id
  for update;
  v_has_member := found;
  if v_has_member and v_member.status in ('pending','approved','active','joined') then
    raise exception '你已在此副本報名或加入，請查看目前席位狀態。' using errcode = '23505';
  end if;

  if (
    select count(*) from public.instance_members m
    where m.instance_id = p_instance_id
      and m.status in ('pending','approved','active','joined')
  ) >= v_instance.max_players then
    raise exception '副本玩家名額已滿。' using errcode = '22023';
  end if;

  if not v_has_formal_character then
    if v_has_member
       and exists (
         select 1 from public.characters c
         where c.id = v_member.character_id
           and c.owner_id is null
           and c.is_test_character = true
           and c.test_instance_id = p_instance_id
           and c.status = 'active'
       ) then
      v_character_id := v_member.character_id;
    else
      insert into public.characters(
        owner_id, source_entry_id, status, character_data, portrait_path,
        is_npc, is_test_character, test_instance_id
      )
      values (
        null, null, 'active'::public.ir_character_status,
        jsonb_build_object(
          'cname', '臨時測試玩家',
          'ctitle', '流程測試角色',
          'crace', '人類',
          'cclass', '測試角色',
          'attributes', jsonb_build_object(
            'STR', 10, 'DEX', 10, 'CON', 10, 'INT', 10,
            'WIS', 10, 'CHA', 10, 'WIL', 10, 'LUK', 8
          ),
          'derived_stats', jsonb_build_object(
            'max_hp', 70, 'current_hp', 70,
            'max_mp', 60, 'current_mp', 60,
            'dead', false, 'incapacitated', false, 'death_threshold', -10
          ),
          'ruleNote', '僅供此流程測試副本使用的臨時測試角色。'
        ),
        null, false, true, p_instance_id
      )
      returning id into v_character_id;
    end if;
  end if;

  if v_has_member then
    update public.instance_members
    set character_id = v_character_id,
        status = 'pending',
        joined_at = now(),
        reviewed_at = null,
        reviewed_by = null
    where id = v_member.id
    returning * into v_member;
  else
    insert into public.instance_members(
      instance_id, user_id, character_id, member_role, status
    )
    values (p_instance_id, v_user_id, v_character_id, 'player', 'pending')
    returning * into v_member;
  end if;

  select coalesce(c.character_data->>'cname', c.character_data->>'name', '未命名角色')
  into v_character_name
  from public.characters c
  where c.id = v_character_id;

  return jsonb_build_object(
    'instance_id', p_instance_id,
    'membership_id', v_member.id,
    'character_id', v_character_id,
    'character_name', coalesce(v_character_name, '未命名角色'),
    'status', 'pending',
    'character_source', case when v_has_formal_character then 'account' else 'temporary_test' end
  );
end;
$function$;

create or replace function public.apply_to_instance(
  p_instance_id uuid,
  p_character_id uuid default null
)
returns jsonb
language sql
security invoker
set search_path = ''
as $function$
  select private.ir_apply_to_instance(p_instance_id, p_character_id);
$function$;

create or replace function private.ir_block_instance_member(p_member_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_member public.instance_members%rowtype;
  v_instance public.instances%rowtype;
  v_block_id uuid;
begin
  if v_user_id is null then
    raise exception '請先登入。' using errcode = '28000';
  end if;
  select * into v_member
  from public.instance_members
  where id = p_member_id
  for update;
  if not found then
    raise exception '找不到此玩家席位。' using errcode = 'P0002';
  end if;

  select * into v_instance
  from public.instances
  where id = v_member.instance_id
  for update;
  if not found
     or v_instance.gm_id <> v_user_id
     or v_instance.status not in ('recruiting','active') then
    raise exception '只有此副本 GM 可以封鎖玩家。' using errcode = '42501';
  end if;
  if v_member.member_role <> 'player'
     or v_member.user_id = v_user_id
     or v_member.status not in ('pending','approved','active','joined') then
    raise exception '只能封鎖其他待審或已加入的玩家。' using errcode = '22023';
  end if;

  insert into public.instance_member_blocks(instance_id, user_id, blocked_by)
  values (v_instance.id, v_member.user_id, v_user_id)
  on conflict (instance_id, user_id)
  do update set blocked_by = excluded.blocked_by, blocked_at = now()
  returning id into v_block_id;

  update public.instance_members
  set status = 'removed',
      reviewed_at = now(),
      reviewed_by = v_user_id
  where id = v_member.id;

  return jsonb_build_object(
    'instance_id', v_instance.id,
    'block_id', v_block_id,
    'status', 'blocked'
  );
end;
$function$;

create or replace function public.block_instance_member(p_member_id uuid)
returns jsonb
language sql
security invoker
set search_path = ''
as $function$
  select private.ir_block_instance_member(p_member_id);
$function$;

create or replace function private.ir_unblock_instance_member(p_block_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_instance_id uuid;
begin
  if v_user_id is null then
    raise exception '請先登入。' using errcode = '28000';
  end if;
  delete from public.instance_member_blocks b
  using public.instances i
  where b.id = p_block_id
    and i.id = b.instance_id
    and i.gm_id = v_user_id
    and i.status in ('recruiting','active')
  returning b.instance_id into v_instance_id;
  if v_instance_id is null then
    raise exception '找不到你可解除的封鎖紀錄。' using errcode = '42501';
  end if;
  return jsonb_build_object('instance_id', v_instance_id, 'status', 'unblocked');
end;
$function$;

create or replace function public.unblock_instance_member(p_block_id uuid)
returns jsonb
language sql
security invoker
set search_path = ''
as $function$
  select private.ir_unblock_instance_member(p_block_id);
$function$;

create or replace function private.ir_get_my_instance_blocked_ids()
returns table(instance_id uuid)
language sql
stable
security definer
set search_path = ''
as $function$
  select b.instance_id
  from public.instance_member_blocks b
  where b.user_id = auth.uid();
$function$;

create or replace function public.get_my_instance_blocked_ids()
returns table(instance_id uuid)
language sql
security invoker
set search_path = ''
as $function$
  select * from private.ir_get_my_instance_blocked_ids();
$function$;

create or replace function private.ir_get_instance_room_roster(p_instance_id uuid)
returns table(
  member_id uuid,
  player_name text,
  member_status text,
  is_self boolean,
  character_data jsonb
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_is_gm boolean;
begin
  if v_user_id is null then
    raise exception '請先登入。' using errcode = '28000';
  end if;
  select exists (
    select 1 from public.instances i
    where i.id = p_instance_id
      and i.gm_id = v_user_id
      and i.status in ('draft','recruiting','active')
  ) into v_is_gm;
  if not v_is_gm and not exists (
    select 1 from public.instances i
    where i.id = p_instance_id
      and i.status in ('draft','recruiting','active')
      and exists (
        select 1 from public.instance_members m
        where m.instance_id = i.id
          and m.user_id = v_user_id
          and m.member_role = 'player'
          and m.status in ('pending','approved','active','joined')
      )
  ) then
    raise exception '你目前沒有權限查看此副本房間。' using errcode = '42501';
  end if;

  return query
  select m.id,
         coalesce(nullif(btrim(p.display_name), ''), '未設定暱稱'),
         m.status,
         m.user_id = v_user_id,
         jsonb_strip_nulls(jsonb_build_object(
           'cname', coalesce(c.character_data->>'cname', c.character_data->>'name', c.character_data->>'character_name'),
           'ctitle', coalesce(c.character_data->>'ctitle', c.character_data->>'title'),
           'crace', coalesce(c.character_data->>'crace', c.character_data->>'race'),
           'cclass', coalesce(c.character_data->>'cclass', c.character_data->>'class'),
           'cage', coalesce(c.character_data->>'cage', c.character_data->>'age'),
           'corigin', coalesce(c.character_data->>'corigin', c.character_data->>'origin'),
           'attributes', c.character_data->'attributes',
           'derived_stats', c.character_data->'derived_stats'
         ))
  from public.instance_members m
  left join public.characters c on c.id = m.character_id
  left join public.profiles p on p.id = m.user_id
  where m.instance_id = p_instance_id
    and m.member_role = 'player'
    and not exists (
      select 1 from public.instance_member_blocks b
      where b.instance_id = m.instance_id and b.user_id = m.user_id
    )
    and (
      (v_is_gm and m.status in ('pending','approved','active','joined'))
      or m.status in ('approved','active','joined')
      or (m.user_id = v_user_id and m.status = 'pending')
    )

  union all

  select b.id,
         coalesce(nullif(btrim(p.display_name), ''), '未設定暱稱'),
         'blocked'::text,
         false,
         null::jsonb
  from public.instance_member_blocks b
  left join public.profiles p on p.id = b.user_id
  where v_is_gm
    and b.instance_id = p_instance_id

  order by 3, 2;
end;
$function$;

create or replace function public.get_instance_room_roster(p_instance_id uuid)
returns table(
  member_id uuid,
  player_name text,
  member_status text,
  is_self boolean,
  character_data jsonb
)
language sql
security invoker
set search_path = ''
as $function$
  select * from private.ir_get_instance_room_roster(p_instance_id);
$function$;

revoke all on function private.ir_apply_to_instance(uuid,uuid) from public, anon, authenticated;
grant execute on function private.ir_apply_to_instance(uuid,uuid) to authenticated;
revoke all on function public.apply_to_instance(uuid,uuid) from public, anon;
grant execute on function public.apply_to_instance(uuid,uuid) to authenticated;
revoke all on function private.ir_block_instance_member(uuid) from public, anon, authenticated;
grant execute on function private.ir_block_instance_member(uuid) to authenticated;
revoke all on function public.block_instance_member(uuid) from public, anon;
grant execute on function public.block_instance_member(uuid) to authenticated;
revoke all on function private.ir_unblock_instance_member(uuid) from public, anon, authenticated;
grant execute on function private.ir_unblock_instance_member(uuid) to authenticated;
revoke all on function public.unblock_instance_member(uuid) from public, anon;
grant execute on function public.unblock_instance_member(uuid) to authenticated;
revoke all on function private.ir_get_my_instance_blocked_ids() from public, anon, authenticated;
grant execute on function private.ir_get_my_instance_blocked_ids() to authenticated;
revoke all on function public.get_my_instance_blocked_ids() from public, anon;
grant execute on function public.get_my_instance_blocked_ids() to authenticated;
revoke all on function private.ir_get_instance_room_roster(uuid) from public, anon, authenticated;
grant execute on function private.ir_get_instance_room_roster(uuid) to authenticated;
revoke all on function public.get_instance_room_roster(uuid) from public, anon;
grant execute on function public.get_instance_room_roster(uuid) to authenticated;
