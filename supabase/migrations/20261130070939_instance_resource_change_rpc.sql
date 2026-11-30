create table if not exists public.instance_resource_events (
  id uuid primary key default gen_random_uuid(),
  instance_id uuid not null references public.instances(id) on delete cascade,
  character_id uuid not null references public.characters(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  hp_delta integer not null default 0,
  mp_delta integer not null default 0,
  hp_before integer not null check (hp_before >= 0),
  hp_after integer not null check (hp_after >= 0),
  mp_before integer not null check (mp_before >= 0),
  mp_after integer not null check (mp_after >= 0),
  reason text not null check (char_length(btrim(reason)) between 2 and 300),
  created_at timestamptz not null default now(),
  check (hp_delta <> 0 or mp_delta <> 0)
);

create index if not exists instance_resource_events_instance_created_idx
  on public.instance_resource_events(instance_id, created_at desc);
create index if not exists instance_resource_events_character_created_idx
  on public.instance_resource_events(character_id, created_at desc);
create index if not exists instance_resource_events_actor_created_idx
  on public.instance_resource_events(actor_id, created_at desc);

alter table public.instance_resource_events enable row level security;
revoke all on public.instance_resource_events from anon, authenticated;
grant select on public.instance_resource_events to authenticated;

drop policy if exists "participants and game managers read resource events" on public.instance_resource_events;
create policy "participants and game managers read resource events"
on public.instance_resource_events for select to authenticated
using (
  exists (
    select 1 from public.instances i
    where i.id = instance_id
      and (
        i.gm_id = (select auth.uid())
        or (select private.ir_is_admin())
        or exists (
          select 1
          from public.instance_members m
          join public.characters c on c.id = m.character_id
          where m.instance_id = i.id
            and m.character_id = instance_resource_events.character_id
            and m.user_id = (select auth.uid())
            and m.status = 'approved'
            and c.owner_id = (select auth.uid())
        )
      )
  )
);

create or replace function private.ir_sync_character_resources()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_attributes jsonb := coalesce(new.character_data->'attributes', '{}'::jsonb);
  v_stats jsonb := coalesce(new.character_data->'derived_stats', '{}'::jsonb);
  v_con integer;
  v_int integer;
  v_max_hp integer;
  v_max_mp integer;
  v_current_hp integer;
  v_current_mp integer;
begin
  v_con := greatest(0, least(100, coalesce(
    nullif(regexp_replace(coalesce(v_attributes->'CON'->>'value', v_attributes->>'CON', ''), '[^0-9-]', '', 'g'), '')::integer,
    8
  )));
  v_int := greatest(0, least(100, coalesce(
    nullif(regexp_replace(coalesce(v_attributes->'INT'->>'value', v_attributes->>'INT', ''), '[^0-9-]', '', 'g'), '')::integer,
    8
  )));
  v_max_hp := 20 + v_con * 5;
  v_max_mp := 10 + v_int * 5;

  if tg_op = 'UPDATE' then
    if current_setting('ir.allow_character_resource_change', true) = 'on' then
      v_current_hp := coalesce(
        nullif(regexp_replace(coalesce(v_stats->>'current_hp', ''), '[^0-9-]', '', 'g'), '')::integer,
        nullif(regexp_replace(coalesce(old.character_data->'derived_stats'->>'current_hp', ''), '[^0-9-]', '', 'g'), '')::integer,
        v_max_hp
      );
      v_current_mp := coalesce(
        nullif(regexp_replace(coalesce(v_stats->>'current_mp', ''), '[^0-9-]', '', 'g'), '')::integer,
        nullif(regexp_replace(coalesce(old.character_data->'derived_stats'->>'current_mp', ''), '[^0-9-]', '', 'g'), '')::integer,
        v_max_mp
      );
    else
      v_current_hp := coalesce(
        nullif(regexp_replace(coalesce(old.character_data->'derived_stats'->>'current_hp', ''), '[^0-9-]', '', 'g'), '')::integer,
        v_max_hp
      );
      v_current_mp := coalesce(
        nullif(regexp_replace(coalesce(old.character_data->'derived_stats'->>'current_mp', ''), '[^0-9-]', '', 'g'), '')::integer,
        v_max_mp
      );
    end if;
  else
    v_current_hp := v_max_hp;
    v_current_mp := v_max_mp;
  end if;

  v_current_hp := greatest(0, least(v_max_hp, v_current_hp));
  v_current_mp := greatest(0, least(v_max_mp, v_current_mp));

  new.character_data := jsonb_set(
    new.character_data,
    '{derived_stats}',
    v_stats || jsonb_build_object(
      'max_hp', v_max_hp,
      'current_hp', v_current_hp,
      'max_mp', v_max_mp,
      'current_mp', v_current_mp,
      'HP', jsonb_build_object('value', v_max_hp, 'formula', '20 + CON × 5'),
      'MP', jsonb_build_object('value', v_max_mp, 'formula', '10 + INT × 5')
    ),
    true
  );
  return new;
end;
$$;

create or replace function private.ir_apply_instance_resource_change(
  p_instance_id uuid,
  p_character_id uuid,
  p_hp_delta integer,
  p_mp_delta integer,
  p_reason text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_instance public.instances%rowtype;
  v_character public.characters%rowtype;
  v_role public.ir_role;
  v_stats jsonb;
  v_hp_before integer;
  v_mp_before integer;
  v_hp_max integer;
  v_mp_max integer;
  v_hp_after integer;
  v_mp_after integer;
  v_event_id uuid;
begin
  if v_actor is null then
    raise exception '請先登入。' using errcode = '28000';
  end if;
  if p_instance_id is null or p_character_id is null
     or p_hp_delta is null or p_mp_delta is null then
    raise exception '缺少必要參數。' using errcode = '22023';
  end if;
  if abs(p_hp_delta::bigint) > 10000 or abs(p_mp_delta::bigint) > 10000
     or (p_hp_delta = 0 and p_mp_delta = 0) then
    raise exception '數值變更幅度不合法。' using errcode = '22023';
  end if;
  if p_reason is null or char_length(btrim(p_reason)) not between 2 and 300 then
    raise exception '必須提供 2 至 300 字的變更原因。' using errcode = '22023';
  end if;

  select p.role into v_role from public.profiles p where p.id = v_actor;
  if v_role is null or v_role not in ('gm','admin') then
    raise exception '只有該副本 GM 或一般管理員可以調整角色資源。' using errcode = '42501';
  end if;

  select * into v_instance
  from public.instances i where i.id = p_instance_id for update;
  if not found or v_instance.status <> 'active' then
    raise exception '只有進行中的副本可以調整角色資源。' using errcode = '22023';
  end if;
  if v_instance.gm_id <> v_actor and v_role <> 'admin' then
    raise exception '只有該副本 GM 或一般管理員可以執行此操作。' using errcode = '42501';
  end if;

  if not exists (
    select 1 from public.instance_members m
    where m.instance_id = p_instance_id
      and m.character_id = p_character_id
      and m.status = 'approved'
  ) then
    raise exception '該角色不是此副本的正式參與者。' using errcode = '42501';
  end if;

  select * into v_character
  from public.characters c
  where c.id = p_character_id and c.status = 'active'
  for update;
  if not found then
    raise exception '找不到有效的正式角色。' using errcode = 'P0002';
  end if;

  v_stats := coalesce(v_character.character_data->'derived_stats', '{}'::jsonb);
  v_hp_before := coalesce(nullif(v_stats->>'current_hp','')::integer, nullif(v_stats->>'max_hp','')::integer, 0);
  v_mp_before := coalesce(nullif(v_stats->>'current_mp','')::integer, nullif(v_stats->>'max_mp','')::integer, 0);
  v_hp_max := coalesce(nullif(v_stats->>'max_hp','')::integer, 0);
  v_mp_max := coalesce(nullif(v_stats->>'max_mp','')::integer, 0);

  if p_mp_delta < 0 and v_mp_before < abs(p_mp_delta::bigint) then
    raise exception 'MP 不足，無法支付此消耗。' using errcode = '22023';
  end if;

  v_hp_after := greatest(0, least(v_hp_max, v_hp_before + p_hp_delta));
  v_mp_after := greatest(0, least(v_mp_max, v_mp_before + p_mp_delta));

  perform set_config('ir.allow_character_resource_change', 'on', true);
  update public.characters
  set character_data = jsonb_set(
    jsonb_set(character_data, '{derived_stats,current_hp}', to_jsonb(v_hp_after), true),
    '{derived_stats,current_mp}', to_jsonb(v_mp_after), true
  ), updated_at = now()
  where id = p_character_id;

  insert into public.instance_resource_events(
    instance_id, character_id, actor_id, hp_delta, mp_delta,
    hp_before, hp_after, mp_before, mp_after, reason
  ) values (
    p_instance_id, p_character_id, v_actor, p_hp_delta, p_mp_delta,
    v_hp_before, v_hp_after, v_mp_before, v_mp_after, btrim(p_reason)
  ) returning id into v_event_id;

  return jsonb_build_object(
    'character_id', p_character_id,
    'hp', jsonb_build_object('current', v_hp_after, 'max', v_hp_max),
    'mp', jsonb_build_object('current', v_mp_after, 'max', v_mp_max),
    'event_id', v_event_id
  );
end;
$$;

create or replace function public.apply_instance_resource_change(
  p_instance_id uuid,
  p_character_id uuid,
  p_hp_delta integer,
  p_mp_delta integer,
  p_reason text
)
returns jsonb
language sql
set search_path = ''
as $$
  select private.ir_apply_instance_resource_change(
    p_instance_id, p_character_id, p_hp_delta, p_mp_delta, p_reason
  );
$$;

revoke all on function private.ir_apply_instance_resource_change(uuid,uuid,integer,integer,text) from public, anon, authenticated;
grant execute on function private.ir_apply_instance_resource_change(uuid,uuid,integer,integer,text) to authenticated;
revoke all on function public.apply_instance_resource_change(uuid,uuid,integer,integer,text) from public, anon;
grant execute on function public.apply_instance_resource_change(uuid,uuid,integer,integer,text) to authenticated;
