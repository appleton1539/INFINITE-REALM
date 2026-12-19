create or replace function private.ir_remove_instance_member(p_member_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_member public.instance_members%rowtype;
  v_instance public.instances%rowtype;
begin
  if v_user_id is null then
    raise exception '請先登入。' using errcode = '28000';
  end if;
  if p_member_id is null then
    raise exception '玩家席位編號不可為空。' using errcode = '22023';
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
    raise exception '只有此副本 GM 可以管理招募中或進行中的玩家席位。' using errcode = '42501';
  end if;
  if v_member.member_role <> 'player'
     or v_member.status not in ('approved','active','joined') then
    raise exception '只能移除已加入的玩家。' using errcode = '22023';
  end if;

  update public.instance_members
  set status = 'removed',
      reviewed_at = now(),
      reviewed_by = v_user_id
  where id = p_member_id;

  return jsonb_build_object(
    'instance_id', v_instance.id,
    'membership_id', p_member_id,
    'status', 'removed'
  );
end;
$function$;

do $migration$
declare
  v_definition text;
  v_marker text := $marker$    raise exception '你的帳號已有此副本的席位紀錄，請先由 GM 處理。' using errcode = '23505';$marker$;
  v_replacement text := $replacement$    if v_member.status in ('left','removed') then
      if (
        select count(*) from public.instance_members m
        where m.instance_id = p_instance_id
          and m.status in ('pending','approved','active','joined')
      ) >= v_instance.max_players then
        raise exception '副本玩家名額已滿。' using errcode = '22023';
      end if;
      if not exists (
        select 1
        from public.characters c
        where c.id = v_member.character_id
          and c.status = 'active'
          and (
            (c.owner_id = v_user_id and c.is_test_character = false)
            or (
              c.owner_id is null
              and c.is_test_character = true
              and c.test_instance_id = p_instance_id
            )
          )
      ) then
        raise exception '無法使用已失效或不屬於此副本的測試角色重新加入。' using errcode = '42501';
      end if;

      update public.instance_members
      set status = 'approved',
          joined_at = now(),
          reviewed_at = now(),
          reviewed_by = v_user_id
      where id = v_member.id
      returning * into v_member;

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
    raise exception '你的帳號已有此副本的席位紀錄，請先由 GM 處理。' using errcode = '23505';$replacement$;
begin
  v_definition := pg_catalog.pg_get_functiondef(
    'private.ir_add_flow_test_instance_player(uuid)'::regprocedure
  );
  if pg_catalog.strpos(v_definition, v_marker) = 0 then
    raise exception 'Could not find the existing flow-test membership guard.';
  end if;
  execute pg_catalog.replace(v_definition, v_marker, v_replacement);
end;
$migration$;
