create or replace function public.start_ai_story_runtime(
  p_instance_id uuid,
  p_gm_user_id uuid,
  p_gm_context jsonb default '{}'::jsonb
)
returns jsonb language plpgsql security invoker set search_path=''
as $$
declare
  v_instance public.instances%rowtype;
  v_version public.entry_versions%rowtype;
  v_runtime public.instance_story_runtime%rowtype;
  v_count integer;
begin
  if p_instance_id is null or p_gm_user_id is null
     or coalesce(jsonb_typeof(p_gm_context),'')<>'object'
     or pg_column_size(p_gm_context)>65536 then
    raise exception '副本、GM 身分或 GM 劇本資料格式不正確。' using errcode='22023';
  end if;
  select * into v_instance from public.instances i
  where i.id=p_instance_id and i.gm_id=p_gm_user_id and i.status='active' and i.test_mode=true for update;
  if not found then raise exception '只有已啟動的單人開發者測試副本 GM 可以初始化劇情。' using errcode='42501'; end if;
  select count(*) into v_count from public.instance_members m
  where m.instance_id=p_instance_id and m.member_role='player' and m.status='approved';
  if v_count<>1 then raise exception '單人測試副本必須恰有一名已核准玩家角色。' using errcode='22023'; end if;

  -- Repeated initialization must never reset the player's story progress.
  select * into v_runtime from public.instance_story_runtime r where r.instance_id=p_instance_id;
  if found then
    if v_runtime.status<>'active' then raise exception '此副本劇情 Runtime 已結束，不可重新初始化。' using errcode='55000'; end if;
    return jsonb_build_object('instance_id',p_instance_id,'scenario_version_id',v_runtime.scenario_version_id,
      'current_scene_key',v_runtime.current_scene_key,'revision',v_runtime.revision,'status',v_runtime.status,'already_initialized',true);
  end if;

  select ev.* into v_version from public.entry_versions ev join public.entries e on e.id=ev.entry_id
  where ev.entry_id=v_instance.scenario_entry_id and ev.status='published'::public.ir_status
    and e.category='scripts'::public.ir_category
  order by ev.published_at desc nulls last,ev.created_at desc limit 1;
  if not found then raise exception '副本尚未綁定已發布的劇本版本。' using errcode='22023'; end if;

  insert into public.instance_story_runtime(instance_id,scenario_version_id,current_scene_key,story_state,gm_context,revision,status,updated_by)
  values(p_instance_id,v_version.id,'S0','{"scene_flags":{},"clues":{},"objectives":{},"npcs":{}}'::jsonb,p_gm_context,0,'active',p_gm_user_id);
  return jsonb_build_object('instance_id',p_instance_id,'scenario_version_id',v_version.id,'version_label',v_version.version_label,
    'current_scene_key','S0','revision',0,'status','active','already_initialized',false);
end;
$$;

create or replace function public.append_ai_story_exchange(
  p_instance_id uuid,p_user_id uuid,p_request_id uuid,p_user_message text,p_ai_response text
)
returns jsonb language plpgsql security invoker set search_path=''
as $$
declare v_instance public.instances%rowtype; v_event_id bigint; v_existing public.instance_story_events%rowtype;
begin
  if p_instance_id is null or p_user_id is null or p_request_id is null
     or p_user_message is null or length(btrim(p_user_message)) not between 1 and 8000
     or p_ai_response is null or length(btrim(p_ai_response)) not between 1 and 12000 then
    raise exception '對話內容或識別資料格式不正確。' using errcode='22023';
  end if;
  select * into v_instance from public.instances i where i.id=p_instance_id and i.status='active' and i.test_mode=true;
  if not found then raise exception '副本不存在、未啟動或不是開發者測試副本。' using errcode='22023'; end if;
  if not exists(select 1 from public.instance_members m where m.instance_id=p_instance_id and m.user_id=p_user_id
      and m.member_role='player' and m.status='approved') then
    raise exception '只有此單人測試副本的已核准玩家可以保存對話。' using errcode='42501';
  end if;
  if (select count(*) from public.instance_members m where m.instance_id=p_instance_id and m.member_role='player' and m.status='approved')<>1 then
    raise exception '副本玩家席位數不符合單人模式。' using errcode='22023';
  end if;
  select * into v_existing from public.instance_story_events e where e.instance_id=p_instance_id and e.request_id=p_request_id;
  if found then
    if v_existing.event_type<>'chat_exchange' or v_existing.actor_user_id<>p_user_id
       or v_existing.payload->>'user_message' is distinct from p_user_message then
      raise exception '此 request_id 已用於不同內容。' using errcode='23505';
    end if;
    return jsonb_build_object('event_id',v_existing.id,'replayed',true,'ai_response',v_existing.payload->>'ai_response');
  end if;
  insert into public.instance_story_events(instance_id,request_id,actor_kind,actor_user_id,event_type,visibility,payload)
  values(p_instance_id,p_request_id,'player',p_user_id,'chat_exchange','public',
    jsonb_build_object('user_message',p_user_message,'ai_response',p_ai_response))
  returning id into v_event_id;
  return jsonb_build_object('event_id',v_event_id,'replayed',false,'ai_response',p_ai_response);
end;
$$;
