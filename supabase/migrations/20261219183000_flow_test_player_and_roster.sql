alter table public.instances
  add column if not exists is_flow_test boolean not null default false;

update public.instances
set is_flow_test = true
where test_mode = false
  and scenario_entry_id is null
  and description = '測試流程範本，未綁定正式劇本。';

alter table public.characters
  alter column owner_id drop not null,
  alter column source_entry_id drop not null;

alter table public.characters
  add column if not exists test_instance_id uuid
  references public.instances(id) on delete set null;

create index if not exists characters_test_instance_idx
  on public.characters(test_instance_id)
  where is_test_character = true;

update public.characters c
set test_instance_id = m.instance_id
from public.instance_members m
where m.character_id = c.id
  and c.is_test_character = true
  and c.owner_id is null
  and c.test_instance_id is null;

create or replace function private.ir_validate_instance_member_insert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_instance public.instances%rowtype;
begin
  if auth.uid() is null or new.user_id <> auth.uid() then
    raise exception '只能替自己的帳號申請加入副本。' using errcode = '42501';
  end if;

  select * into v_instance
  from public.instances
  where id = new.instance_id
  for update;

  if not found or v_instance.status <> 'recruiting' then
    raise exception '此副本目前不開放加入。' using errcode = '22023';
  end if;

  if new.member_role <> 'player' then
    raise exception '副本席位必須使用玩家身分。' using errcode = '42501';
  end if;

  if v_instance.test_mode is true then
    if v_instance.visibility <> 'private' or v_instance.max_players <> 1
       or new.status <> 'approved' then
      raise exception '開發者測試副本只接受已授權的臨時測試角色。' using errcode = '42501';
    end if;
    if not exists (
      select 1 from public.developer_test_instance_access a
      where a.instance_id = new.instance_id
        and a.user_id = new.user_id
        and a.is_active = true
    ) then
      raise exception '此帳號尚未獲准參加開發者測試。' using errcode = '42501';
    end if;
    if not exists (
      select 1 from public.characters c
      where c.id = new.character_id
        and c.owner_id is null
        and c.is_test_character = true
        and c.status = 'active'
        and c.source_entry_id = v_instance.scenario_entry_id
    ) then
      raise exception '只能使用此測試副本提供的臨時測試角色。' using errcode = '42501';
    end if;
  elsif v_instance.is_flow_test is true
        and v_instance.gm_id = auth.uid()
        and new.status = 'approved' then
    if v_instance.visibility <> 'public'
       or not exists (
         select 1
         from public.characters c
         where c.id = new.character_id
           and c.status = 'active'
           and (
             (c.owner_id = auth.uid() and c.is_test_character = false)
             or (
               c.owner_id is null
               and c.is_test_character = true
               and c.test_instance_id = v_instance.id
             )
           )
       ) then
      raise exception '測試玩家只能使用自己的正式角色或此副本專用的臨時測試角色。' using errcode = '42501';
    end if;
  else
    if new.status <> 'pending' then
      raise exception '一般副本申請必須先進入待審核狀態。' using errcode = '42501';
    end if;
    if v_instance.visibility <> 'public' and v_instance.gm_id <> auth.uid() then
      raise exception '此副本不開放公開申請。' using errcode = '42501';
    end if;
    if not exists (
      select 1 from public.characters c
      where c.id = new.character_id
        and c.owner_id = auth.uid()
        and c.status = 'active'
        and c.is_test_character = false
    ) then
      raise exception '只能使用自己已核准的正式角色申請。' using errcode = '42501';
    end if;
  end if;

  if (
    select count(*) from public.instance_members m
    where m.instance_id = new.instance_id
      and m.status in ('pending','approved','active','joined')
  ) >= v_instance.max_players then
    raise exception '副本玩家名額已滿。' using errcode = '22023';
  end if;

  return new;
end;
$function$;

drop policy if exists "flow test members read their temporary characters" on public.characters;
create policy "flow test members read their temporary characters"
on public.characters for select to authenticated
using (
  is_test_character = true
  and owner_id is null
  and test_instance_id is not null
  and exists (
    select 1
    from public.instance_members m
    where m.character_id = characters.id
      and m.instance_id = characters.test_instance_id
      and m.user_id = (select auth.uid())
      and m.member_role = 'player'
      and m.status in ('approved','active','joined')
  )
);

create or replace function private.ir_sync_character_public_profile()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if new.status = 'active' and new.is_test_character = false then
    insert into public.character_public_profiles(character_id, portrait_path)
    values (new.id, new.portrait_path)
    on conflict (character_id) do update
      set portrait_path = excluded.portrait_path;
  else
    delete from public.character_public_profiles where character_id = new.id;
  end if;
  return new;
end;
$function$;

delete from public.character_public_profiles p
using public.characters c
where p.character_id = c.id
  and c.is_test_character = true;

create or replace function private.ir_add_flow_test_instance_player(p_instance_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_instance public.instances%rowtype;
  v_member public.instance_members%rowtype;
  v_character_id uuid;
  v_character_name text;
  v_character_source text;
begin
  if v_user_id is null then
    raise exception '請先登入。' using errcode = '28000';
  end if;

  select * into v_instance
  from public.instances
  where id = p_instance_id
  for update;

  if not found
     or v_instance.gm_id <> v_user_id
     or v_instance.is_flow_test is not true
     or v_instance.test_mode is true
     or v_instance.visibility <> 'public'
     or v_instance.status <> 'recruiting' then
    raise exception '只有招募中的流程測試副本建立者可以建立測試玩家。' using errcode = '42501';
  end if;

  select * into v_member
  from public.instance_members
  where instance_id = p_instance_id
    and user_id = v_user_id
  for update;

  if found then
    if v_member.status = 'approved' then
      select coalesce(c.character_data->>'cname', c.character_data->>'name', '測試角色')
      into v_character_name
      from public.characters c
      where c.id = v_member.character_id;
      return jsonb_build_object(
        'instance_id', p_instance_id,
        'membership_id', v_member.id,
        'character_id', v_member.character_id,
        'character_name', coalesce(v_character_name, '測試角色'),
        'character_source', 'existing',
        'status', 'approved'
      );
    end if;
    raise exception '你的帳號已有此副本的席位紀錄，請先由 GM 處理。' using errcode = '23505';
  end if;

  if (
    select count(*) from public.instance_members m
    where m.instance_id = p_instance_id
      and m.status in ('pending','approved','active','joined')
  ) >= v_instance.max_players then
    raise exception '副本玩家名額已滿。' using errcode = '22023';
  end if;

  select c.id,
         coalesce(c.character_data->>'cname', c.character_data->>'name', '未命名角色')
  into v_character_id, v_character_name
  from public.characters c
  where c.owner_id = v_user_id
    and c.status = 'active'
    and c.is_test_character = false
  limit 1;

  if found then
    v_character_source := 'account';
  else
    insert into public.characters(
      owner_id, source_entry_id, status, character_data, portrait_path,
      is_npc, is_test_character, test_instance_id
    )
    values (
      null, null, 'active'::public.ir_character_status,
      jsonb_build_object(
        'cname', '測試角色',
        'ctitle', '臨時測試玩家',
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
    v_character_name := '測試角色';
    v_character_source := 'temporary_test';
  end if;

  insert into public.instance_members(
    instance_id, user_id, character_id, member_role, status, joined_at, reviewed_at, reviewed_by
  )
  values (
    p_instance_id, v_user_id, v_character_id, 'player', 'approved', now(), now(), v_user_id
  )
  returning * into v_member;

  return jsonb_build_object(
    'instance_id', p_instance_id,
    'membership_id', v_member.id,
    'character_id', v_character_id,
    'character_name', v_character_name,
    'character_source', v_character_source,
    'status', 'approved'
  );
end;
$function$;

create or replace function public.add_flow_test_instance_player(p_instance_id uuid)
returns jsonb
language sql
security invoker
set search_path = ''
as $function$
  select private.ir_add_flow_test_instance_player(p_instance_id);
$function$;

revoke all on function private.ir_add_flow_test_instance_player(uuid) from public, anon;
grant execute on function private.ir_add_flow_test_instance_player(uuid) to authenticated;
revoke all on function public.add_flow_test_instance_player(uuid) from public, anon;
grant execute on function public.add_flow_test_instance_player(uuid) to authenticated;

create or replace function public.get_instance_rosters(p_instance_ids uuid[])
returns table(instance_id uuid, player_name text)
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
begin
  if v_user_id is null then
    raise exception '請先登入。' using errcode = '28000';
  end if;
  if coalesce(cardinality(p_instance_ids), 0) > 100 then
    raise exception '一次最多查詢 100 個副本名單。' using errcode = '22023';
  end if;

  return query
  select i.id,
         coalesce(nullif(btrim(p.display_name), ''), '未設定暱稱')
  from public.instance_members m
  join public.instances i on i.id = m.instance_id
  left join public.profiles p on p.id = m.user_id
  where i.id = any(coalesce(p_instance_ids, array[]::uuid[]))
    and i.status in ('recruiting','active')
    and (i.visibility = 'public' or i.gm_id = v_user_id)
    and m.member_role = 'player'
    and m.status = 'approved'
  order by i.id, coalesce(nullif(btrim(p.display_name), ''), '未設定暱稱');
end;
$function$;

revoke all on function public.get_instance_rosters(uuid[]) from public, anon;
grant execute on function public.get_instance_rosters(uuid[]) to authenticated;

create or replace function private.ir_review_instance_member(
  p_member_id uuid,
  p_decision text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_role public.ir_role;
  v_member public.instance_members%rowtype;
  v_instance public.instances%rowtype;
  v_approved_count integer;
begin
  if v_actor is null then
    raise exception '請先登入。' using errcode = '28000';
  end if;
  if p_member_id is null or p_decision not in ('approve','reject') then
    raise exception '審核參數不正確。' using errcode = '22023';
  end if;

  select role into v_role from public.profiles where id = v_actor;
  if v_role is null then
    raise exception '找不到登入帳號的角色資料。' using errcode = '42501';
  end if;

  select * into v_member
  from public.instance_members
  where id = p_member_id
  for update;
  if not found then
    raise exception '找不到此報名紀錄。' using errcode = 'P0002';
  end if;

  select * into v_instance
  from public.instances
  where id = v_member.instance_id
  for update;
  if not found or v_instance.status <> 'recruiting' then
    raise exception '只有招募中的副本可以審核報名。' using errcode = '22023';
  end if;
  if v_instance.gm_id <> v_actor and v_role <> 'admin' then
    raise exception '只有該副本 GM 或一般管理員可以審核。' using errcode = '42501';
  end if;
  if v_member.status <> 'pending' then
    raise exception '此報名已經審核，不能重複處理。' using errcode = '22023';
  end if;

  if p_decision = 'approve' then
    select count(*) into v_approved_count
    from public.instance_members
    where instance_id = v_instance.id
      and status = 'approved';
    if v_approved_count >= v_instance.max_players then
      raise exception '副本名額已滿，無法核准更多玩家。' using errcode = '22023';
    end if;
  end if;

  update public.instance_members
  set status = case when p_decision = 'approve' then 'approved' else 'rejected' end,
      reviewed_at = now(),
      reviewed_by = v_actor
  where id = p_member_id;

  return jsonb_build_object(
    'member_id', p_member_id,
    'status', case when p_decision = 'approve' then 'approved' else 'rejected' end
  );
end;
$function$;

create or replace function public.review_instance_member(
  p_member_id uuid,
  p_decision text
)
returns jsonb
language sql
security invoker
set search_path = ''
as $function$
  select private.ir_review_instance_member(p_member_id, p_decision);
$function$;

revoke all on function private.ir_review_instance_member(uuid,text) from public, anon;
grant execute on function private.ir_review_instance_member(uuid,text) to authenticated;
revoke all on function public.review_instance_member(uuid,text) from public, anon;
grant execute on function public.review_instance_member(uuid,text) to authenticated;

do $migration$
declare
  v_def text;
  v_old_character text :=
    'v_character.is_test_character=true and v_character.owner_id is null and v_instance.test_mode=true';
  v_new_character text :=
    'v_character.is_test_character=true and v_character.owner_id is null and (v_instance.test_mode=true or (v_instance.is_flow_test=true and v_character.test_instance_id=v_instance.id))';
  v_old_roster text :=
    'c.is_test_character=true and c.owner_id is null and i.test_mode=true';
  v_new_roster text :=
    'c.is_test_character=true and c.owner_id is null and (i.test_mode=true or (i.is_flow_test=true and c.test_instance_id=i.id))';
begin
  v_def := pg_get_functiondef(
    'private.ir_resolve_instance_attribute_check(uuid,uuid,text,integer,integer,integer,text)'::regprocedure
  );
  if position(v_old_character in v_def) = 0 then
    raise exception 'Could not find the temporary-character guard for instance checks.';
  end if;
  execute replace(v_def, v_old_character, v_new_character);

  v_def := pg_get_functiondef(
    'public.gm_create_instance_check_request(uuid,uuid,text,integer,text)'::regprocedure
  );
  if position(v_old_roster in v_def) = 0 then
    raise exception 'Could not find the temporary-character guard for GM check requests.';
  end if;
  execute replace(v_def, v_old_roster, v_new_roster);

  v_def := pg_get_functiondef(
    'public.get_gm_instance_check_overview(uuid)'::regprocedure
  );
  if position(v_old_roster in v_def) = 0 then
    raise exception 'Could not find the temporary-character guard for GM check overview.';
  end if;
  execute replace(v_def, v_old_roster, v_new_roster);
end;
$migration$;
