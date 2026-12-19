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
        and c.status = 'active'
        and (
          (c.owner_id = auth.uid() and c.is_test_character = false)
          or (
            v_instance.is_flow_test is true
            and v_instance.test_mode is false
            and c.owner_id is null
            and c.is_test_character = true
            and c.test_instance_id = v_instance.id
          )
        )
    ) then
      raise exception '只能使用自己的正式角色或此流程測試副本專用的臨時角色申請。' using errcode = '42501';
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

create or replace function private.ir_apply_to_flow_test_instance(p_instance_id uuid)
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
     or v_instance.is_flow_test is not true
     or v_instance.test_mode is true
     or v_instance.visibility <> 'public'
     or v_instance.status <> 'recruiting' then
    raise exception '只有公開招募中的流程測試副本接受此報名。' using errcode = '42501';
  end if;

  if exists (
    select 1
    from public.characters c
    where c.owner_id = v_user_id
      and c.status = 'active'
      and c.is_test_character = false
  ) then
    raise exception '你已有正式角色，請在副本大廳選擇正式角色報名。' using errcode = '22023';
  end if;

  select * into v_member
  from public.instance_members
  where instance_id = p_instance_id
    and user_id = v_user_id
  for update;
  if found then
    raise exception '你已有此副本的席位紀錄，請先查看目前報名狀態。' using errcode = '23505';
  end if;

  if (
    select count(*) from public.instance_members m
    where m.instance_id = p_instance_id
      and m.status in ('pending','approved','active','joined')
  ) >= v_instance.max_players then
    raise exception '副本玩家名額已滿。' using errcode = '22023';
  end if;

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

  insert into public.instance_members(
    instance_id, user_id, character_id, member_role, status
  )
  values (
    p_instance_id, v_user_id, v_character_id, 'player', 'pending'
  )
  returning * into v_member;

  return jsonb_build_object(
    'instance_id', p_instance_id,
    'membership_id', v_member.id,
    'character_id', v_character_id,
    'status', 'pending',
    'character_source', 'temporary_test'
  );
end;
$function$;

create or replace function public.apply_to_flow_test_instance(p_instance_id uuid)
returns jsonb
language sql
security invoker
set search_path = ''
as $function$
  select private.ir_apply_to_flow_test_instance(p_instance_id);
$function$;

revoke all on function private.ir_apply_to_flow_test_instance(uuid) from public, anon, authenticated;
grant execute on function private.ir_apply_to_flow_test_instance(uuid) to authenticated;
revoke all on function public.apply_to_flow_test_instance(uuid) from public, anon;
grant execute on function public.apply_to_flow_test_instance(uuid) to authenticated;
