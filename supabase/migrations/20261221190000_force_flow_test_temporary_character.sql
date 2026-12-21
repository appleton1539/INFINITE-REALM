-- Flow-test players must always use an instance-scoped temporary character.
-- Existing memberships created with a formal character are switched to a new
-- temporary character; the formal character itself is never modified.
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
  v_character_name text := '測試角色';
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

  if found and v_member.status <> 'approved' then
    raise exception '你的帳號已有此副本的席位紀錄，請先由 GM 處理。' using errcode = '23505';
  end if;

  if not found and (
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

  if v_member.id is not null then
    update public.instance_members
    set character_id = v_character_id,
        member_role = 'player',
        status = 'approved',
        joined_at = coalesce(joined_at, now()),
        reviewed_at = now(),
        reviewed_by = v_user_id
    where id = v_member.id;
  else
    insert into public.instance_members(
      instance_id, user_id, character_id, member_role, status,
      joined_at, reviewed_at, reviewed_by
    )
    values (
      p_instance_id, v_user_id, v_character_id, 'player', 'approved',
      now(), now(), v_user_id
    )
    returning * into v_member;
  end if;

  return jsonb_build_object(
    'instance_id', p_instance_id,
    'membership_id', v_member.id,
    'character_id', v_character_id,
    'character_name', v_character_name,
    'character_source', 'temporary_test',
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
