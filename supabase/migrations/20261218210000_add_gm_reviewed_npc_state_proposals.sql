CREATE OR REPLACE FUNCTION public.create_ai_story_proposal(p_instance_id uuid, p_user_id uuid, p_base_revision integer, p_proposal jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_instance public.instances%rowtype;
  v_runtime public.instance_story_runtime%rowtype;
  v_version public.entry_versions%rowtype;
  v_secret public.scenario_gm_secrets%rowtype;
  v_id uuid;
  v_scene text;
  v_key text;
  v_value jsonb;
  v_field text;
  v_authorized boolean;
begin
  if p_instance_id is null or p_user_id is null or p_base_revision is null
     or jsonb_typeof(p_proposal) <> 'object'
     or pg_column_size(p_proposal) > 12288
     or exists (select 1 from jsonb_object_keys(p_proposal) k
                where k not in ('scene_key','clues','objectives','npc_updates','rationale'))
     or jsonb_typeof(coalesce(p_proposal->'clues','{}'::jsonb)) <> 'object'
     or jsonb_typeof(coalesce(p_proposal->'objectives','{}'::jsonb)) <> 'object'
     or jsonb_typeof(coalesce(p_proposal->'npc_updates','{}'::jsonb)) <> 'object'
     or (p_proposal ? 'rationale' and (jsonb_typeof(p_proposal->'rationale') <> 'string'
         or length(p_proposal->>'rationale') > 1200)) then
    raise exception '劇情提案格式不正確。' using errcode='22023';
  end if;
  if (select count(*) from jsonb_object_keys(coalesce(p_proposal->'npc_updates','{}'::jsonb))) > 5 then
    raise exception '單次 NPC 狀態提案最多五名角色。' using errcode='22023';
  end if;

  select * into v_instance from public.instances where id=p_instance_id and status='active' and test_mode=true;
  if not found then raise exception '副本不存在、未啟動或不是測試副本。' using errcode='22023'; end if;
  v_authorized := v_instance.gm_id=p_user_id or exists (
    select 1 from public.instance_members m where m.instance_id=p_instance_id and m.user_id=p_user_id
      and m.member_role='player' and m.status='approved');
  if not v_authorized then raise exception '只有此副本 GM 或唯一已核准玩家可建立 AI 劇情提案。' using errcode='42501'; end if;
  select * into v_runtime from public.instance_story_runtime where instance_id=p_instance_id and status='active';
  if not found or v_runtime.revision<>p_base_revision then raise exception '劇情版本已更新，請重新讀取後再提出。' using errcode='40001'; end if;
  select * into v_version from public.entry_versions where id=v_runtime.scenario_version_id;
  if not found then raise exception '劇本版本不存在。' using errcode='22023'; end if;
  select * into v_secret from public.scenario_gm_secrets where version_id=v_runtime.scenario_version_id;
  if not found then raise exception 'GM 隱藏資料不存在。' using errcode='22023'; end if;

  if p_proposal ? 'scene_key' and p_proposal->'scene_key'<>'null'::jsonb then
    v_scene:=p_proposal->>'scene_key';
    if not exists (select 1 from jsonb_array_elements(coalesce(v_version.structured_data->'player_visible'->'scenes','[]'::jsonb)) s where s->>'key'=v_scene) then
      raise exception '提案場景不屬於目前劇本。' using errcode='22023';
    end if;
  end if;
  for v_key,v_value in select key,value from jsonb_each(coalesce(p_proposal->'clues','{}'::jsonb)) loop
    if v_value<>'true'::jsonb or not (v_secret.gm_context->'clues' ? v_key) then raise exception '提案包含未知線索或不合法的線索狀態。' using errcode='22023'; end if;
  end loop;
  for v_key,v_value in select key,value from jsonb_each(coalesce(p_proposal->'objectives','{}'::jsonb)) loop
    if v_value not in ('"active"'::jsonb,'"completed"'::jsonb,'"failed"'::jsonb)
       or not exists (select 1 from jsonb_array_elements(coalesce(v_version.structured_data->'player_visible'->'objectives','[]'::jsonb)) o where o->>'key'=v_key) then
      raise exception '提案包含未知目標或不合法狀態。' using errcode='22023';
    end if;
  end loop;

  for v_key,v_value in select key,value from jsonb_each(coalesce(p_proposal->'npc_updates','{}'::jsonb)) loop
    if jsonb_typeof(v_value)<>'object'
       or not (coalesce(v_secret.gm_context->'npc','{}'::jsonb) ? v_key)
       or exists (select 1 from jsonb_object_keys(v_value) k
                  where k not in ('status','relationship','location','memory_note'))
       or v_value='{}'::jsonb then
      raise exception 'NPC 提案包含未知角色或欄位。' using errcode='22023';
    end if;
    if v_value ? 'status' and v_value->'status' not in
       ('"unknown"'::jsonb,'"present"'::jsonb,'"trapped"'::jsonb,'"rescued"'::jsonb,'"missing"'::jsonb,'"deceased"'::jsonb,'"inactive"'::jsonb) then
      raise exception 'NPC 狀態值不合法。' using errcode='22023';
    end if;
    if v_value ? 'relationship' and v_value->'relationship' not in
       ('"unknown"'::jsonb,'"wary"'::jsonb,'"neutral"'::jsonb,'"cooperative"'::jsonb,'"hostile"'::jsonb,'"unavailable"'::jsonb) then
      raise exception 'NPC 關係值不合法。' using errcode='22023';
    end if;
    if v_value ? 'location' and (
       jsonb_typeof(v_value->'location')<>'string'
       or not ((v_value->>'location') in ('offscreen','unknown')
          or exists (select 1 from jsonb_array_elements(coalesce(v_version.structured_data->'player_visible'->'scenes','[]'::jsonb)) s where s->>'key'=v_value->>'location'))
    ) then raise exception 'NPC 位置必須是已定義場景或 offscreen/unknown。' using errcode='22023'; end if;
    if v_value ? 'memory_note' and (
       jsonb_typeof(v_value->'memory_note')<>'string'
       or length(btrim(v_value->>'memory_note')) not between 1 and 300
    ) then raise exception 'NPC 記憶摘要長度必須為 1 至 300 字。' using errcode='22023'; end if;
  end loop;

  if (not (p_proposal ? 'scene_key') or p_proposal->'scene_key'='null'::jsonb)
     and coalesce(p_proposal->'clues','{}'::jsonb)='{}'::jsonb
     and coalesce(p_proposal->'objectives','{}'::jsonb)='{}'::jsonb
     and coalesce(p_proposal->'npc_updates','{}'::jsonb)='{}'::jsonb then
    raise exception '提案至少要包含一項狀態變更。' using errcode='22023';
  end if;
  insert into public.instance_story_proposals(instance_id,proposed_by,base_revision,proposal)
  values(p_instance_id,p_user_id,p_base_revision,p_proposal) returning id into v_id;
  return jsonb_build_object('proposal_id',v_id,'status','pending','base_revision',p_base_revision);
end;
$function$


CREATE OR REPLACE FUNCTION public.review_ai_story_proposal(p_instance_id uuid, p_user_id uuid, p_proposal_id uuid, p_decision text, p_expected_revision integer, p_review_note text DEFAULT ''::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_instance public.instances%rowtype;
  v_runtime public.instance_story_runtime%rowtype;
  v_proposal public.instance_story_proposals%rowtype;
  v_version public.entry_versions%rowtype;
  v_secret public.scenario_gm_secrets%rowtype;
  v_clues jsonb;
  v_objectives jsonb;
  v_npcs jsonb;
  v_npc_state jsonb;
  v_memory jsonb;
  v_scene text;
  v_key text;
  v_value jsonb;
begin
  if p_instance_id is null or p_user_id is null or p_proposal_id is null
     or p_decision not in ('approve','reject')
     or p_expected_revision is null
     or length(coalesce(p_review_note,'')) > 1000 then
    raise exception '審核參數不正確。' using errcode='22023';
  end if;

  select * into v_instance from public.instances
  where id=p_instance_id and status='active' and test_mode=true;
  if not found or v_instance.gm_id <> p_user_id then
    raise exception '只有副本 GM 可以審核劇情提案。' using errcode='42501';
  end if;

  select * into v_runtime from public.instance_story_runtime
  where instance_id=p_instance_id and status='active' for update;
  if not found then raise exception '劇情 Runtime 不存在或已結束。' using errcode='22023'; end if;

  select * into v_proposal from public.instance_story_proposals
  where id=p_proposal_id and instance_id=p_instance_id for update;
  if not found or v_proposal.status <> 'pending' then
    raise exception '提案不存在或已經審核。' using errcode='22023';
  end if;

  if p_decision='reject' then
    update public.instance_story_proposals
    set status='rejected', reviewed_by=p_user_id, reviewed_at=now(),
        review_note=coalesce(p_review_note,'')
    where id=p_proposal_id;
    return jsonb_build_object('proposal_id',p_proposal_id,'status','rejected',
      'revision',v_runtime.revision,'state_changed',false);
  end if;

  if v_runtime.revision <> p_expected_revision
     or v_proposal.base_revision <> p_expected_revision then
    update public.instance_story_proposals set status='stale',
      reviewed_by=p_user_id, reviewed_at=now(),
      review_note='劇情版本已變更，需重新生成提案。'
    where id=p_proposal_id;
    return jsonb_build_object('proposal_id',p_proposal_id,'status','stale',
      'revision',v_runtime.revision,'state_changed',false);
  end if;

  select * into v_version from public.entry_versions where id=v_runtime.scenario_version_id;
  select * into v_secret from public.scenario_gm_secrets where version_id=v_runtime.scenario_version_id;
  if not found then raise exception 'GM 隱藏資料不存在，無法核准提案。' using errcode='22023'; end if;

  if v_proposal.proposal ? 'scene_key' and v_proposal.proposal->'scene_key' <> 'null'::jsonb then
    v_scene := v_proposal.proposal->>'scene_key';
    if not exists (select 1 from jsonb_array_elements(
      coalesce(v_version.structured_data->'player_visible'->'scenes','[]'::jsonb)
    ) s where s->>'key'=v_scene) then
      raise exception '提案場景不屬於目前劇本。' using errcode='22023';
    end if;
  else
    v_scene := v_runtime.current_scene_key;
  end if;

  v_clues := coalesce(v_runtime.story_state->'clues','{}'::jsonb);
  for v_key, v_value in select key,value from jsonb_each(coalesce(v_proposal.proposal->'clues','{}'::jsonb))
  loop
    if v_value <> 'true'::jsonb or not (v_secret.gm_context->'clues' ? v_key) then
      raise exception '提案包含未知線索或不合法狀態。' using errcode='22023';
    end if;
    v_clues := jsonb_set(v_clues,array[v_key],'true'::jsonb,true);
  end loop;

  v_objectives := coalesce(v_runtime.story_state->'objectives','{}'::jsonb);
  for v_key, v_value in select key,value from jsonb_each(coalesce(v_proposal.proposal->'objectives','{}'::jsonb))
  loop
    if v_value not in ('"active"'::jsonb,'"completed"'::jsonb,'"failed"'::jsonb)
       or not exists (select 1 from jsonb_array_elements(
         coalesce(v_version.structured_data->'player_visible'->'objectives','[]'::jsonb)
       ) o where o->>'key'=v_key) then
      raise exception '提案包含未知目標或不合法狀態。' using errcode='22023';
    end if;
    v_objectives := jsonb_set(v_objectives,array[v_key],v_value,true);
  end loop;

  v_npcs := coalesce(v_runtime.story_state->'npcs','{}'::jsonb);
  for v_key,v_value in select key,value from jsonb_each(coalesce(v_proposal.proposal->'npc_updates','{}'::jsonb)) loop
    if jsonb_typeof(v_value)<>'object'
       or not (coalesce(v_secret.gm_context->'npc','{}'::jsonb) ? v_key)
       or exists (select 1 from jsonb_object_keys(v_value) k
                  where k not in ('status','relationship','location','memory_note')) then
      raise exception 'NPC 提案包含未知角色或欄位。' using errcode='22023';
    end if;
    if v_value ? 'status' and v_value->'status' not in
       ('"unknown"'::jsonb,'"present"'::jsonb,'"trapped"'::jsonb,'"rescued"'::jsonb,'"missing"'::jsonb,'"deceased"'::jsonb,'"inactive"'::jsonb) then
      raise exception 'NPC 狀態值不合法。' using errcode='22023';
    end if;
    if v_value ? 'relationship' and v_value->'relationship' not in
       ('"unknown"'::jsonb,'"wary"'::jsonb,'"neutral"'::jsonb,'"cooperative"'::jsonb,'"hostile"'::jsonb,'"unavailable"'::jsonb) then
      raise exception 'NPC 關係值不合法。' using errcode='22023';
    end if;
    if v_value ? 'location' and (
       jsonb_typeof(v_value->'location')<>'string'
       or not ((v_value->>'location') in ('offscreen','unknown')
          or exists (select 1 from jsonb_array_elements(coalesce(v_version.structured_data->'player_visible'->'scenes','[]'::jsonb)) s where s->>'key'=v_value->>'location'))
    ) then raise exception 'NPC 位置必須是已定義場景或 offscreen/unknown。' using errcode='22023'; end if;
    if v_value ? 'memory_note' and (
       jsonb_typeof(v_value->'memory_note')<>'string'
       or length(btrim(v_value->>'memory_note')) not between 1 and 300
    ) then raise exception 'NPC 記憶摘要長度必須為 1 至 300 字。' using errcode='22023'; end if;

    v_npc_state := coalesce(v_npcs->v_key,'{}'::jsonb);
    if v_value ? 'status' then v_npc_state:=jsonb_set(v_npc_state,'{status}',v_value->'status',true); end if;
    if v_value ? 'relationship' then v_npc_state:=jsonb_set(v_npc_state,'{relationship}',v_value->'relationship',true); end if;
    if v_value ? 'location' then v_npc_state:=jsonb_set(v_npc_state,'{location}',v_value->'location',true); end if;
    if v_value ? 'memory_note' then
      select coalesce(jsonb_agg(x.value order by x.ordinality),'[]'::jsonb) into v_memory
      from (
        select e.value,e.ordinality
        from jsonb_array_elements(case when jsonb_typeof(v_npc_state->'memory')='array' then v_npc_state->'memory' else '[]'::jsonb end)
             with ordinality e(value,ordinality)
        order by e.ordinality desc limit 19
      ) x;
      v_memory:=v_memory || jsonb_build_array(v_value->'memory_note');
      v_npc_state:=jsonb_set(v_npc_state,'{memory}',v_memory,true);
    end if;
    v_npcs:=jsonb_set(v_npcs,array[v_key],v_npc_state,true);
  end loop;

  update public.instance_story_runtime
  set current_scene_key=v_scene,
      story_state=jsonb_set(jsonb_set(jsonb_set(story_state,'{clues}',v_clues,true),
        '{objectives}',v_objectives,true),'{npcs}',v_npcs,true),
      revision=revision+1, updated_at=now(), updated_by=p_user_id
  where instance_id=p_instance_id;

  update public.instance_story_proposals
  set status='approved', reviewed_by=p_user_id, reviewed_at=now(),
      review_note=coalesce(p_review_note,'')
  where id=p_proposal_id;

  return jsonb_build_object('proposal_id',p_proposal_id,'status','approved',
    'revision',v_runtime.revision+1,'current_scene_key',v_scene,'state_changed',true);
end;
$function$


revoke all on function public.create_ai_story_proposal(uuid,uuid,integer,jsonb) from public, anon, authenticated;
grant execute on function public.create_ai_story_proposal(uuid,uuid,integer,jsonb) to service_role;
revoke all on function public.review_ai_story_proposal(uuid,uuid,uuid,text,integer,text) from public, anon, authenticated;
grant execute on function public.review_ai_story_proposal(uuid,uuid,uuid,text,integer,text) to service_role;
