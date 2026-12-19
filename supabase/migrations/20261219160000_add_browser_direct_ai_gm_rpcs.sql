-- Browser-direct AI: authenticated GM/member wrappers around legacy service-only story functions.
-- Every wrapper derives identity from auth.uid(); caller-supplied user IDs are not accepted.
create or replace function public.get_gm_browser_story_preview_context(p_instance_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := auth.uid();
  v_instance public.instances%rowtype;
  v_entry public.entries%rowtype;
  v_version public.entry_versions%rowtype;
  v_secret public.scenario_gm_secrets%rowtype;
  v_scene_keys jsonb;
  v_player_count integer;
begin
  if v_user is null then raise exception '請先登入。' using errcode='42501'; end if;
  select * into v_instance from public.instances i
  where i.id=p_instance_id and i.gm_id=v_user and i.test_mode=true and i.status='recruiting';
  if not found then raise exception '只有此招募中測試副本的指定 GM 可以執行開局預檢。' using errcode='42501'; end if;
  select count(*) into v_player_count from public.instance_members m
  where m.instance_id=p_instance_id and m.member_role='player' and m.status='approved';
  if v_player_count<>1 or v_instance.max_players<>1 then
    raise exception '單人測試副本必須恰有一名核准玩家且名額上限為 1。' using errcode='22023';
  end if;
  select * into v_entry from public.entries e
  where e.id=v_instance.scenario_entry_id and e.category='scripts'::public.ir_category;
  if not found then raise exception '副本綁定劇本不存在。' using errcode='55000'; end if;
  select * into v_version from public.entry_versions ev
  where ev.entry_id=v_instance.scenario_entry_id
    and ev.status in ('draft'::public.ir_status,'review'::public.ir_status,'published'::public.ir_status)
  order by ev.published_at desc nulls last,ev.created_at desc limit 1;
  if not found then raise exception '找不到可供測試的劇本版本。' using errcode='55000'; end if;
  select * into v_secret from public.scenario_gm_secrets s where s.version_id=v_version.id;
  if not found then raise exception '此劇本版本尚未設定獨立 GM 隱藏資料。' using errcode='55000'; end if;
  select coalesce(jsonb_agg(s->>'key' order by ordinality),'[]'::jsonb)
  into v_scene_keys
  from jsonb_array_elements(coalesce(v_version.structured_data->'player_visible'->'scenes','[]'::jsonb))
       with ordinality as scene(s,ordinality)
  where jsonb_typeof(s)='object' and jsonb_typeof(s->'key')='string';
  if not (v_scene_keys ? 'S0') then raise exception '劇本沒有定義 S0 起始場景。' using errcode='22023'; end if;
  return jsonb_build_object(
    'status','script_context_loaded',
    'scenario',jsonb_build_object(
      'entry_id',v_entry.id,'title',v_entry.title,'summary',v_entry.summary,
      'version_id',v_version.id,'version_label',v_version.version_label,
      'content_md',v_version.content_md,'structured_data',v_version.structured_data,
      'scene_keys',v_scene_keys
    ),
    'gm_context',v_secret.gm_context
  );
end;
$function$;

create or replace function public.gm_start_ai_story_runtime(p_instance_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare v_user uuid := auth.uid();
begin
  if v_user is null or not exists(
    select 1 from public.instances i
    where i.id=p_instance_id and i.gm_id=v_user and i.status='active' and i.test_mode=true
  ) then raise exception '只有此進行中的測試副本 GM 可以初始化劇情。' using errcode='42501'; end if;
  return public.start_ai_story_runtime(p_instance_id,v_user,'{}'::jsonb);
end;
$function$;

create or replace function public.gm_save_ai_story_state(
  p_instance_id uuid,p_current_scene_key text,p_story_state jsonb,p_expected_revision integer
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare v_user uuid := auth.uid(); v_context jsonb;
begin
  if v_user is null or not exists(
    select 1 from public.instances i
    where i.id=p_instance_id and i.gm_id=v_user and i.status='active' and i.test_mode=true
  ) then raise exception '只有此進行中的測試副本 GM 可以保存劇情狀態。' using errcode='42501'; end if;
  select r.gm_context into v_context from public.instance_story_runtime r
  where r.instance_id=p_instance_id and r.status='active';
  if not found then raise exception '劇情 Runtime 不存在或已結束。' using errcode='22023'; end if;
  return public.save_ai_story_state(p_instance_id,v_user,p_current_scene_key,p_story_state,v_context,p_expected_revision);
end;
$function$;

create or replace function public.gm_finish_developer_test_instance(
  p_instance_id uuid,p_outcome text,p_summary text default ''
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare v_user uuid := auth.uid();
begin
  if v_user is null or not exists(
    select 1 from public.instances i
    where i.id=p_instance_id and i.gm_id=v_user and i.status='active' and i.test_mode=true
  ) then raise exception '只有此進行中的測試副本 GM 可以結束副本。' using errcode='42501'; end if;
  return public.finish_developer_test_instance(p_instance_id,v_user,p_outcome,coalesce(p_summary,''));
end;
$function$;

create or replace function public.gm_create_ai_story_proposal(
  p_instance_id uuid,p_base_revision integer,p_proposal jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare v_user uuid := auth.uid();
begin
  if v_user is null or not exists(
    select 1 from public.instances i
    where i.id=p_instance_id and i.status='active' and i.test_mode=true
      and (i.gm_id=v_user or exists(
        select 1 from public.instance_members m
        where m.instance_id=i.id and m.user_id=v_user and m.member_role='player'
          and m.status in ('approved','active','joined')
      ))
  ) then raise exception '只有此副本 GM 或核准玩家可以提出劇情更新。' using errcode='42501'; end if;
  return public.create_ai_story_proposal(p_instance_id,v_user,p_base_revision,p_proposal);
end;
$function$;

-- The existing context function already verifies auth.uid() == p_user_id and exact GM identity.
grant execute on function public.get_ai_story_context(uuid,uuid) to authenticated;

revoke all on function public.get_gm_browser_story_preview_context(uuid) from public,anon;
revoke all on function public.gm_start_ai_story_runtime(uuid) from public,anon;
revoke all on function public.gm_save_ai_story_state(uuid,text,jsonb,integer) from public,anon;
revoke all on function public.gm_finish_developer_test_instance(uuid,text,text) from public,anon;
revoke all on function public.gm_create_ai_story_proposal(uuid,integer,jsonb) from public,anon;
grant execute on function public.get_gm_browser_story_preview_context(uuid) to authenticated;
grant execute on function public.gm_start_ai_story_runtime(uuid) to authenticated;
grant execute on function public.gm_save_ai_story_state(uuid,text,jsonb,integer) to authenticated;
grant execute on function public.gm_finish_developer_test_instance(uuid,text,text) to authenticated;
grant execute on function public.gm_create_ai_story_proposal(uuid,integer,jsonb) to authenticated;
