do $migration$
declare
  v_def text;
begin
  v_def := pg_get_functiondef('private.ir_create_developer_test_character(uuid,text)'::regprocedure);
  if position('''player'', ''approved'', now(), v_instance.gm_id' in v_def) = 0 then
    raise exception 'Expected approved-membership insert not found; aborting';
  end if;
  v_def := replace(
    v_def,
    '''player'', ''approved'', now(), v_instance.gm_id',
    '''player'', ''pending'', null, null'
  );
  v_def := replace(v_def, '''status'', ''approved'',', '''status'', ''pending'',');
  execute v_def;

  v_def := pg_get_functiondef('private.ir_get_developer_test_character_templates(uuid)'::regprocedure);
  if position('  v_templates jsonb;' in v_def) = 0
     or position('  if exists (select 1 from public.characters c where c.owner_id = v_user_id) then' in v_def) = 0 then
    raise exception 'Expected template getter structure not found; aborting';
  end if;
  v_def := replace(v_def, '  v_templates jsonb;', E'  v_templates jsonb;\n  v_existing_status text;\n  v_existing_name text;');
  v_def := replace(
    v_def,
    '  if exists (select 1 from public.characters c where c.owner_id = v_user_id) then',
    E'  select m.status, coalesce(c.character_data->>''cname'', c.character_data->>''name'', ''測試角色'')\n  into v_existing_status, v_existing_name\n  from public.instance_members m\n  join public.characters c on c.id = m.character_id\n  where m.instance_id = p_instance_id\n    and m.user_id = v_user_id\n    and m.member_role = ''player''\n    and m.status in (''pending'', ''approved'')\n  order by m.joined_at desc\n  limit 1;\n\n  if found then\n    return jsonb_build_object(\n      ''instance_id'', v_instance.id,\n      ''instance_title'', v_instance.title,\n      ''membership_status'', v_existing_status,\n      ''character_name'', v_existing_name,\n      ''reward_policy'', ''none'',\n      ''templates'', ''[]''::jsonb\n    );\n  end if;\n\n  if exists (select 1 from public.characters c where c.owner_id = v_user_id) then'
  );
  execute v_def;

  v_def := pg_get_functiondef('private.ir_review_instance_member(uuid,text)'::regprocedure);
  if position('v_role not in (''gm'',''admin'')' in v_def) = 0
     or position('v_role <> ''admin''' in v_def) = 0 then
    raise exception 'Expected membership reviewer role checks not found; aborting';
  end if;
  v_def := replace(v_def, 'v_role not in (''gm'',''admin'')', 'v_role not in (''gm'',''admin'',''super_admin'')');
  v_def := replace(v_def, 'v_role <> ''admin''', 'v_role not in (''admin'',''super_admin'')');
  execute v_def;
end;
$migration$;