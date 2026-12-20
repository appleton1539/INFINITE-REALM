do $migration$
declare
  v_create text;
  v_review text;
  v_old text;
  v_new text;
  v_block text;
begin
  select pg_get_functiondef('public.create_ai_story_proposal(uuid,uuid,integer,jsonb)'::regprocedure) into v_create;
  select pg_get_functiondef('public.review_ai_story_proposal(uuid,uuid,uuid,text,integer,text)'::regprocedure) into v_review;

  v_old := 'where k not in (''scene_key'',''clues'',''objectives'',''npc_updates'',''rationale'')';
  v_new := 'where k not in (''scene_key'',''clues'',''objectives'',''npc_updates'',''object_updates'',''rationale'')';
  if position(v_old in v_create)=0 then raise exception 'create proposal allowed-key guard not found'; end if;
  v_create := replace(v_create,v_old,v_new);

  v_old := 'or jsonb_typeof(coalesce(p_proposal->''npc_updates'',''{}''::jsonb)) <> ''object''';
  v_new := v_old || E'\n     or jsonb_typeof(coalesce(p_proposal->''object_updates'',''{}''::jsonb)) <> ''object''';
  if position(v_old in v_create)=0 then raise exception 'create proposal object type guard not found'; end if;
  v_create := replace(v_create,v_old,v_new);

  v_old := '  v_authorized boolean;';
  v_new := v_old || E'\n  v_current_object_status text;\n  v_new_object_status text;';
  if position(v_old in v_create)=0 then raise exception 'create proposal declaration anchor not found'; end if;
  v_create := replace(v_create,v_old,v_new);

  v_old := '  for v_key,v_value in select key,value from jsonb_each(coalesce(p_proposal->''npc_updates'',''{}''::jsonb)) loop';
  v_block := E'  if (select count(*) from jsonb_object_keys(coalesce(p_proposal->''object_updates'',''{}''::jsonb))) > 12 then\n    raise exception ''單次物件狀態提案最多十二項。'' using errcode=''22023'';\n  end if;\n  for v_key,v_value in select key,value from jsonb_each(coalesce(p_proposal->''object_updates'',''{}''::jsonb)) loop\n    if jsonb_typeof(v_value)<>''object''\n       or not (coalesce(v_secret.gm_context->''items'',''{}''::jsonb) ? v_key)\n       or exists (select 1 from jsonb_object_keys(v_value) k where k not in (''status'',''note''))\n       or not (v_value ? ''status'') or not (v_value ? ''note'')\n       or jsonb_typeof(v_value->''status'')<>''string''\n       or v_value->>''status'' not in (''discovered'',''acquired'',''held'',''used'',''delivered'',''consumed'',''lost'',''destroyed'')\n       or jsonb_typeof(v_value->''note'')<>''string''\n       or length(btrim(v_value->>''note'')) not between 1 and 300 then\n      raise exception ''物件狀態提案包含未知物件、欄位或不合法狀態。'' using errcode=''22023'';\n    end if;\n    v_current_object_status := coalesce(v_runtime.story_state->''objects''->v_key->>''status'','''');\n    v_new_object_status := v_value->>''status'';\n    if not (\n      (v_current_object_status='''' and v_new_object_status=''discovered'') or\n      (v_current_object_status=''discovered'' and v_new_object_status in (''acquired'',''lost'',''destroyed'')) or\n      (v_current_object_status in (''acquired'',''held'') and v_new_object_status in (''held'',''used'',''delivered'',''consumed'',''lost'',''destroyed'')) or\n      (v_current_object_status=''used'' and v_new_object_status in (''held'',''used'',''delivered'',''consumed'',''lost'',''destroyed''))\n    ) then\n      raise exception ''物件狀態轉移不合法：% -> %。'',v_current_object_status,v_new_object_status using errcode=''22023'';\n    end if;\n  end loop;\n\n';
  if position(v_old in v_create)=0 then raise exception 'create proposal NPC loop anchor not found'; end if;
  v_create := replace(v_create,v_old,v_block||v_old);

  v_old := '     and coalesce(p_proposal->''npc_updates'',''{}''::jsonb)=''{}''::jsonb then';
  v_new := '     and coalesce(p_proposal->''npc_updates'',''{}''::jsonb)=''{}''::jsonb' || E'\n     and coalesce(p_proposal->''object_updates'',''{}''::jsonb)=''{}''::jsonb then';
  if position(v_old in v_create)=0 then raise exception 'create proposal empty guard anchor not found'; end if;
  v_create := replace(v_create,v_old,v_new);

  v_old := '  v_destination text;';
  v_new := v_old || E'\n  v_objects jsonb;\n  v_current_object_status text;\n  v_new_object_status text;';
  if position(v_old in v_review)=0 then raise exception 'review declaration anchor not found'; end if;
  v_review := replace(v_review,v_old,v_new);

  v_old := '  v_npcs := coalesce(v_runtime.story_state->''npcs'',''{}''::jsonb);';
  v_block := E'  v_objects := coalesce(v_runtime.story_state->''objects'',''{}''::jsonb);\n  for v_key,v_value in select key,value from jsonb_each(coalesce(v_proposal.proposal->''object_updates'',''{}''::jsonb)) loop\n    if jsonb_typeof(v_value)<>''object''\n       or not (coalesce(v_secret.gm_context->''items'',''{}''::jsonb) ? v_key)\n       or exists (select 1 from jsonb_object_keys(v_value) k where k not in (''status'',''note''))\n       or not (v_value ? ''status'') or not (v_value ? ''note'')\n       or jsonb_typeof(v_value->''status'')<>''string''\n       or v_value->>''status'' not in (''discovered'',''acquired'',''held'',''used'',''delivered'',''consumed'',''lost'',''destroyed'')\n       or jsonb_typeof(v_value->''note'')<>''string''\n       or length(btrim(v_value->>''note'')) not between 1 and 300 then\n      raise exception ''物件狀態提案包含未知物件、欄位或不合法狀態。'' using errcode=''22023'';\n    end if;\n    v_current_object_status := coalesce(v_runtime.story_state->''objects''->v_key->>''status'','''');\n    v_new_object_status := v_value->>''status'';\n    if not (\n      (v_current_object_status='''' and v_new_object_status=''discovered'') or\n      (v_current_object_status=''discovered'' and v_new_object_status in (''acquired'',''lost'',''destroyed'')) or\n      (v_current_object_status in (''acquired'',''held'') and v_new_object_status in (''held'',''used'',''delivered'',''consumed'',''lost'',''destroyed'')) or\n      (v_current_object_status=''used'' and v_new_object_status in (''held'',''used'',''delivered'',''consumed'',''lost'',''destroyed''))\n    ) then\n      raise exception ''物件狀態轉移不合法：% -> %。'',v_current_object_status,v_new_object_status using errcode=''22023'';\n    end if;\n    v_objects := jsonb_set(v_objects,array[v_key],jsonb_build_object(\n      ''status'',v_new_object_status,\n      ''note'',v_value->''note'',\n      ''approved_revision'',v_runtime.revision+1,\n      ''approved_at'',now()\n    ),true);\n  end loop;\n\n';
  if position(v_old in v_review)=0 then raise exception 'review object merge anchor not found'; end if;
  v_review := replace(v_review,v_old,v_block||v_old);

  v_old := $old$story_state=jsonb_set(jsonb_set(jsonb_set(story_state,'{clues}',v_clues,true),
        '{objectives}',v_objectives,true),'{npcs}',v_npcs,true),$old$;
  v_new := $new$story_state=jsonb_set(jsonb_set(jsonb_set(jsonb_set(story_state,'{clues}',v_clues,true),
        '{objectives}',v_objectives,true),'{objects}',v_objects,true),'{npcs}',v_npcs,true),$new$;
  if position(v_old in v_review)=0 then raise exception 'review runtime update anchor not found'; end if;
  v_review := replace(v_review,v_old,v_new);

  execute v_create;
  execute v_review;
end
$migration$;