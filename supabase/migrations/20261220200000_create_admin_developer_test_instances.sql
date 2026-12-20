create or replace function public.create_developer_test_instance(
  p_title text,
  p_description text,
  p_scenario_entry_id uuid,
  p_duration_hours smallint default 72
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := auth.uid();
  v_instance_id uuid;
begin
  if v_user is null or not private.ir_is_admin() then
    raise exception '只有管理員可以建立開發者測試副本。' using errcode = '42501';
  end if;
  if p_title is null or length(btrim(p_title)) not between 2 and 80
     or p_scenario_entry_id is null
     or p_duration_hours is null or p_duration_hours not between 1 and 336 then
    raise exception '測試副本資料不正確。' using errcode = '22023';
  end if;
  if not exists (
    select 1 from public.published_knowledge
    where entry_id = p_scenario_entry_id and category = 'scripts'
  ) then
    raise exception '必須選擇已發布的劇本。' using errcode = '22023';
  end if;
  insert into public.instances(
    title, description, scenario_entry_id, created_by, gm_id, status,
    visibility, max_players, duration_hours, test_mode, is_flow_test
  ) values (
    btrim(p_title), coalesce(p_description,''), p_scenario_entry_id,
    v_user, v_user, 'draft', 'private', 1, p_duration_hours, true, false
  ) returning id into v_instance_id;
  insert into public.developer_test_instance_access(
    instance_id,user_id,is_active,granted_by,granted_at,updated_at
  ) values (v_instance_id,v_user,true,v_user,now(),now());
  update public.instances set status='recruiting',updated_at=now() where id=v_instance_id;
  return jsonb_build_object('instance_id',v_instance_id,'test_mode',true,'visibility','private','max_players',1);
end;
$function$;
revoke all on function public.create_developer_test_instance(text,text,uuid,smallint) from public;
grant execute on function public.create_developer_test_instance(text,text,uuid,smallint) to authenticated;