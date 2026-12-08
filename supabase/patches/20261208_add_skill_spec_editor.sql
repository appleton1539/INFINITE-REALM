-- Skill specification editor APIs; deployed 2026-12-08.
-- Uses the existing combat_effect_specs and combat_effect_definitions catalogues.
CREATE OR REPLACE FUNCTION private.ir_list_skill_spec_editor_catalog()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_user uuid:=auth.uid();v_role text;v_specs jsonb;v_effects jsonb;
begin
 if v_user is null then raise exception '需要登入'; end if;
 select role::text into v_role from public.profiles where id=v_user;
 if v_role not in ('gm','admin','super_admin') then raise exception '只有 GM 或管理員可以使用技能規格編輯器'; end if;
 select coalesce(jsonb_agg(jsonb_build_object(
  'id',s.id,'source_kind',s.source_kind,'source_id',s.source_id,'source_name',s.source_name,
  'source_category',s.source_category,'source_rank',s.source_rank,'source_description',s.source_description,
  'effect_key',s.effect_key,'mechanics',s.mechanics,'implementation_status',s.implementation_status,
  'ai_policy',s.ai_policy,'rule_version',s.rule_version,'updated_at',s.updated_at
 ) order by s.source_kind,s.source_name),'[]'::jsonb)
 into v_specs from public.combat_effect_specs s;
 select coalesce(jsonb_agg(jsonb_build_object(
  'effect_key',d.effect_key,'effect_name',d.effect_name,'effect_family',d.effect_family,
  'definition',d.definition,'required_parameters',to_jsonb(d.required_parameters),
  'prohibited_interpretations',to_jsonb(d.prohibited_interpretations)
 ) order by d.effect_family,d.effect_name),'[]'::jsonb)
 into v_effects from public.combat_effect_definitions d;
 return jsonb_build_object('specs',v_specs,'effects',v_effects);
end;$function$


CREATE OR REPLACE FUNCTION private.ir_save_skill_spec_draft(p_spec_id uuid, p_mechanics jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_user uuid:=auth.uid();v_role text;v_spec public.combat_effect_specs%rowtype;v_mechanics jsonb;
begin
 if v_user is null then raise exception '需要登入'; end if;
 select role::text into v_role from public.profiles where id=v_user;
 if v_role not in ('gm','admin','super_admin') then raise exception '只有 GM 或管理員可以編輯技能規格'; end if;
 if p_mechanics is null or jsonb_typeof(p_mechanics) is distinct from 'object' then
  raise exception 'mechanics 必須是 JSON object';
 end if;
 select * into v_spec from public.combat_effect_specs where id=p_spec_id for update;
 if not found then raise exception '找不到技能規格'; end if;
 if v_spec.source_kind not in ('spell','technique') then raise exception '僅支援法術與戰技'; end if;
 if exists(select 1 from private.skill_execution_reviews where spec_id=p_spec_id and status='pending') then
  update private.skill_execution_reviews set status='stale',review_notes='技能規格已由編輯器修改，請重新送審'
  where spec_id=p_spec_id and status='pending';
 end if;
 v_mechanics:=p_mechanics||jsonb_build_object('execution_allowed',false);
 if jsonb_typeof(v_mechanics->'missing_fields') is distinct from 'array' then
  v_mechanics:=jsonb_set(v_mechanics,'{missing_fields}','[]'::jsonb,true);
 end if;
 update public.combat_effect_specs
 set mechanics=v_mechanics,implementation_status='needs_specification',
     rule_version=rule_version+1,updated_at=now()
 where id=p_spec_id;
 return jsonb_build_object('saved',true,'spec_id',p_spec_id,'implementation_status','needs_specification',
  'execution_allowed',false,'rule_version',v_spec.rule_version+1);
end;$function$


CREATE OR REPLACE FUNCTION private.ir_validate_skill_execution_spec(p_spec_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
 v_spec public.combat_effect_specs%rowtype;
 v_components jsonb;v_component jsonb;v_definition public.combat_effect_definitions%rowtype;
 v_blockers jsonb:='[]'::jsonb;v_component_count integer:=0;v_required text;
 v_params jsonb;v_runtime_type text;v_component_label text;
begin
 select * into v_spec from public.combat_effect_specs where id=p_spec_id;
 if not found then return jsonb_build_object('valid',false,'blockers',jsonb_build_array('找不到技能規格')); end if;
 if v_spec.source_kind not in ('spell','technique') then v_blockers:=v_blockers||jsonb_build_array('來源類型必須是 spell 或 technique'); end if;
 if v_spec.implementation_status='gm_only' then v_blockers:=v_blockers||jsonb_build_array('GM-only 技能不可自動執行'); end if;
 if jsonb_typeof(v_spec.mechanics) is distinct from 'object' then
  v_blockers:=v_blockers||jsonb_build_array('mechanics 必須是 JSON object');
 else
  if jsonb_typeof(v_spec.mechanics->'missing_fields') is distinct from 'array' then
   v_blockers:=v_blockers||jsonb_build_array('missing_fields 必須明確提供空陣列');
  elsif jsonb_array_length(v_spec.mechanics->'missing_fields')>0 then
   v_blockers:=v_blockers||jsonb_build_array('仍有未解決規格欄位');
  end if;
  if v_spec.mechanics->>'execution_allowed' is distinct from 'true' then
   v_blockers:=v_blockers||jsonb_build_array('mechanics.execution_allowed 尚未明確設為 true');
  end if;
 end if;
 if nullif(v_spec.source_id,'') is null or nullif(v_spec.source_name,'') is null then
  v_blockers:=v_blockers||jsonb_build_array('技能來源 ID 或名稱缺失');
 end if;
 v_components:=v_spec.mechanics->'effect_components';
 if v_components is not null then
  if jsonb_typeof(v_components) is distinct from 'array' then
   v_blockers:=v_blockers||jsonb_build_array('effect_components 必須是陣列');
  else
   for v_component in select value from jsonb_array_elements(v_components) loop
    v_component_count:=v_component_count+1;
    v_component_label:=coalesce(v_component->>'component_key',v_component_count::text);
    if nullif(v_component->>'component_key','') is null then
     v_blockers:=v_blockers||jsonb_build_array(format('第 %s 個效果元件缺少 component_key',v_component_count));
    end if;
    if v_component->>'execution_allowed' is distinct from 'true' then
     v_blockers:=v_blockers||jsonb_build_array(format('效果元件 %s 未明確核准執行',v_component_label));
    end if;
    if jsonb_typeof(v_component->'missing_fields') is distinct from 'array' then
     v_blockers:=v_blockers||jsonb_build_array(format('效果元件 %s 缺少 missing_fields 陣列',v_component_label));
    elsif jsonb_array_length(v_component->'missing_fields')>0 then
     v_blockers:=v_blockers||jsonb_build_array(format('效果元件 %s 尚有未完成欄位',v_component_label));
    end if;
    if jsonb_typeof(v_component->'resolved_parameters') is distinct from 'object' then
     v_blockers:=v_blockers||jsonb_build_array(format('效果元件 %s 缺少 resolved_parameters object',v_component_label));
    end if;
    if nullif(v_component->>'effect_key','') is null then
     v_blockers:=v_blockers||jsonb_build_array(format('效果元件 %s 缺少 effect_key',v_component_label));
    else
     select * into v_definition from public.combat_effect_definitions where effect_key=v_component->>'effect_key';
     if not found then
      v_blockers:=v_blockers||jsonb_build_array(format('效果元件 %s 引用不存在的共用效果定義',v_component_label));
     else
      v_params:=v_component->'resolved_parameters';
      foreach v_required in array v_definition.required_parameters loop
       if jsonb_typeof(v_params) is distinct from 'object' or not (v_params ? v_required)
          or v_params->v_required='null'::jsonb
          or (jsonb_typeof(v_params->v_required)='string' and length(btrim(v_params->>v_required))=0) then
        v_blockers:=v_blockers||jsonb_build_array(format('效果元件 %s 缺少必要參數 %s',v_component_label,v_required));
       end if;
      end loop;
      v_runtime_type:=coalesce(v_component#>>'{runtime,effect_type}',v_component->>'effect_type');
      if v_definition.effect_family<>'control'
        and v_component->>'effect_key' not in ('shield','modify_attribute','remove_status','summon')
        and coalesce(v_runtime_type,'') not in ('heal','damage','dot','hot','summon','remove_status','shield') then
       v_blockers:=v_blockers||jsonb_build_array(format('效果元件 %s 尚未指定通用執行器類型（heal／damage／dot／hot／summon／remove_status／shield）',v_component_label));
      end if;
     end if;
    end if;
   end loop;
  end if;
 end if;
 return jsonb_build_object('valid',jsonb_array_length(v_blockers)=0,'blockers',v_blockers,
  'component_count',v_component_count,'spec_id',v_spec.id,'source_kind',v_spec.source_kind,'source_id',v_spec.source_id);
end;$function$


CREATE OR REPLACE FUNCTION public.list_skill_spec_editor_catalog()
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$ select private.ir_list_skill_spec_editor_catalog(); $function$


CREATE OR REPLACE FUNCTION public.save_skill_spec_draft(p_spec_id uuid, p_mechanics jsonb)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$ select private.ir_save_skill_spec_draft(p_spec_id,p_mechanics); $function$


CREATE OR REPLACE FUNCTION public.validate_skill_execution_spec(p_spec_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$ select private.ir_validate_skill_execution_spec(p_spec_id); $function$

revoke all on function private.ir_list_skill_spec_editor_catalog() from public,anon,authenticated;
revoke all on function private.ir_save_skill_spec_draft(uuid,jsonb) from public,anon,authenticated;
revoke all on function private.ir_validate_skill_execution_spec(uuid) from public,anon,authenticated;
grant execute on function public.list_skill_spec_editor_catalog() to authenticated;
grant execute on function public.save_skill_spec_draft(uuid,jsonb) to authenticated;
grant execute on function public.validate_skill_execution_spec(uuid) to authenticated;
revoke all on function public.list_skill_spec_editor_catalog() from public,anon;
revoke all on function public.save_skill_spec_draft(uuid,jsonb) from public,anon;
revoke all on function public.validate_skill_execution_spec(uuid) from public,anon;
