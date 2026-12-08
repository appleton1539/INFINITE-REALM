-- Reproducible deployed definitions for the unified skill execution review workflow.
create table if not exists private.skill_execution_reviews (
 id uuid primary key default gen_random_uuid(),
 spec_id uuid not null references public.combat_effect_specs(id) on delete restrict,
 source_kind text not null check(source_kind in ('spell','technique')),
 source_id text not null,
 submitted_by uuid not null references auth.users(id) on delete restrict,
 submitted_at timestamptz not null default now(),
 spec_snapshot jsonb not null check(jsonb_typeof(spec_snapshot)='object'),
 checklist jsonb not null check(jsonb_typeof(checklist)='object'),
 status text not null default 'pending' check(status in ('pending','approved','changes_requested','rejected','stale')),
 reviewed_by uuid references auth.users(id) on delete restrict,
 reviewed_at timestamptz,
 review_notes text,
 validation_report jsonb not null default '{}'::jsonb check(jsonb_typeof(validation_report)='object'),
 reviewer_checklist jsonb not null default '{}'::jsonb check(jsonb_typeof(reviewer_checklist)='object')
);
create unique index if not exists skill_execution_reviews_one_pending_per_spec on private.skill_execution_reviews(spec_id) where status='pending';
create index if not exists skill_execution_reviews_status_submitted_idx on private.skill_execution_reviews(status,submitted_at desc);
alter table private.skill_execution_reviews enable row level security;
revoke all on private.skill_execution_reviews from public,anon,authenticated;
drop function if exists public.decide_skill_execution_review(uuid,text,text);
drop function if exists private.ir_decide_skill_execution_review(uuid,text,text);
CREATE OR REPLACE FUNCTION private.ir_decide_skill_execution_review(p_review_id uuid, p_decision text, p_notes text DEFAULT NULL::text, p_reviewer_checklist jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid:=auth.uid(); v_role text; v_review private.skill_execution_reviews%rowtype;
  v_spec public.combat_effect_specs%rowtype; v_validation jsonb; v_key text;
  v_required text[]:=array['source_rules_confirmed','action_costs_confirmed','targeting_and_range_confirmed',
    'checks_and_resistance_confirmed','effect_components_confirmed','duration_and_stacking_confirmed',
    'edge_cases_tested','rollback_and_idempotency_tested'];
begin
  if v_user is null then raise exception '需要登入'; end if;
  select role::text into v_role from public.profiles where id=v_user;
  if v_role not in ('admin','super_admin') then raise exception '只有管理員可以審核技能執行權限'; end if;
  if p_decision not in ('approved','changes_requested','rejected') then raise exception '不支援的審核決定'; end if;
  if p_reviewer_checklist is null or jsonb_typeof(p_reviewer_checklist) is distinct from 'object' then
    raise exception '審核者清單必須是 JSON object';
  end if;
  select * into v_review from private.skill_execution_reviews where id=p_review_id for update;
  if not found then raise exception '找不到審核案件'; end if;
  if v_review.status<>'pending' then raise exception '此案件已經處理'; end if;
  if v_review.submitted_by=v_user then raise exception '送審者不可審核自己的案件'; end if;
  select * into v_spec from public.combat_effect_specs where id=v_review.spec_id for update;
  if not found or to_jsonb(v_spec) is distinct from v_review.spec_snapshot then
    update private.skill_execution_reviews set status='stale',reviewed_by=v_user,reviewed_at=now(),
      review_notes=coalesce(p_notes,'規格在送審後已變更，請重新送審') where id=p_review_id;
    return jsonb_build_object('review_id',p_review_id,'status','stale','message','技能規格已變更，必須重新送審');
  end if;
  if p_decision='approved' then
    foreach v_key in array v_required loop
      if p_reviewer_checklist->>v_key is distinct from 'true' then
        raise exception '審核者尚未確認：%',v_key;
      end if;
    end loop;
    v_validation:=private.ir_validate_skill_execution_spec(v_spec.id);
    if coalesce((v_validation->>'valid')::boolean,false) is not true then
      update private.skill_execution_reviews set validation_report=v_validation where id=p_review_id;
      raise exception '技能規格未通過自動檢查：%',v_validation->'blockers';
    end if;
    update public.combat_effect_specs set implementation_status='implemented',
      mechanics=mechanics||jsonb_build_object('execution_allowed',true,'missing_fields','[]'::jsonb),
      rule_version=rule_version+1,updated_at=now() where id=v_spec.id;
  else
    v_validation:=private.ir_validate_skill_execution_spec(v_spec.id);
  end if;
  update private.skill_execution_reviews set status=p_decision,reviewed_by=v_user,reviewed_at=now(),
    review_notes=left(coalesce(p_notes,''),4000),reviewer_checklist=p_reviewer_checklist,
    validation_report=coalesce(v_validation,'{}'::jsonb) where id=p_review_id;
  return jsonb_build_object('review_id',p_review_id,'status',p_decision,'validation',v_validation);
end;
$function$


CREATE OR REPLACE FUNCTION private.ir_list_skill_execution_reviews(p_status text DEFAULT 'pending'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid := auth.uid();
  v_role text;
  v_result jsonb;
begin
  if v_user is null then raise exception '需要登入'; end if;
  select role::text into v_role from public.profiles where id=v_user;
  if v_role not in ('gm','admin','super_admin') then raise exception '沒有查看技能審核案件的權限'; end if;
  if p_status not in ('pending','approved','changes_requested','rejected','stale','all') then
    raise exception '不支援的審核狀態';
  end if;
  select coalesce(jsonb_agg(jsonb_build_object(
    'id',r.id,'spec_id',r.spec_id,'source_kind',r.source_kind,'source_id',r.source_id,
    'submitted_by',r.submitted_by,'submitted_at',r.submitted_at,'status',r.status,
    'checklist',r.checklist,'validation_report',r.validation_report,
    'reviewed_by',r.reviewed_by,'reviewed_at',r.reviewed_at,'review_notes',r.review_notes,
    'spec_snapshot',r.spec_snapshot
  ) order by r.submitted_at desc),'[]'::jsonb)
  into v_result
  from private.skill_execution_reviews r
  where p_status='all' or r.status=p_status;
  return v_result;
end;
$function$


CREATE OR REPLACE FUNCTION private.ir_submit_skill_execution_review(p_spec_id uuid, p_checklist jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid := auth.uid();
  v_role text;
  v_spec public.combat_effect_specs%rowtype;
  v_review_id uuid;
begin
  if v_user is null then raise exception '需要登入'; end if;
  select role::text into v_role from public.profiles where id=v_user;
  if v_role not in ('gm','admin','super_admin') then raise exception '只有 GM 或管理員可以送交技能審核'; end if;
  if p_checklist is null or jsonb_typeof(p_checklist) is distinct from 'object' then
    raise exception '審核清單必須是 JSON object';
  end if;
  select * into v_spec from public.combat_effect_specs where id=p_spec_id for update;
  if not found then raise exception '找不到技能規格'; end if;
  if v_spec.source_kind not in ('spell','technique') then raise exception '僅支援法術與戰技'; end if;
  insert into private.skill_execution_reviews(spec_id,source_kind,source_id,submitted_by,spec_snapshot,checklist,validation_report)
  values(v_spec.id,v_spec.source_kind,v_spec.source_id,v_user,to_jsonb(v_spec),p_checklist,private.ir_validate_skill_execution_spec(v_spec.id))
  returning id into v_review_id;
  return jsonb_build_object('review_id',v_review_id,'status','pending','validation',private.ir_validate_skill_execution_spec(v_spec.id));
exception when unique_violation then
  raise exception '此技能已有待審核案件，請先處理既有案件';
end;
$function$


CREATE OR REPLACE FUNCTION private.ir_validate_skill_execution_spec(p_spec_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_spec public.combat_effect_specs%rowtype;
  v_components jsonb;
  v_component jsonb;
  v_definition public.combat_effect_definitions%rowtype;
  v_blockers jsonb := '[]'::jsonb;
  v_component_count integer := 0;
  v_required text;
  v_params jsonb;
begin
  select * into v_spec from public.combat_effect_specs where id=p_spec_id;
  if not found then
    return jsonb_build_object('valid',false,'blockers',jsonb_build_array('找不到技能規格'));
  end if;
  if v_spec.source_kind not in ('spell','technique') then
    v_blockers := v_blockers || jsonb_build_array('來源類型必須是 spell 或 technique');
  end if;
  if v_spec.implementation_status='gm_only' then
    v_blockers := v_blockers || jsonb_build_array('GM-only 技能不可自動執行');
  end if;
  if jsonb_typeof(v_spec.mechanics) is distinct from 'object' then
    v_blockers := v_blockers || jsonb_build_array('mechanics 必須是 JSON object');
  end if;
  if jsonb_typeof(v_spec.mechanics->'missing_fields') is distinct from 'array' then
    v_blockers := v_blockers || jsonb_build_array('missing_fields 必須明確提供空陣列；null 或缺欄位不視為完成');
  elsif jsonb_array_length(v_spec.mechanics->'missing_fields') > 0 then
    v_blockers := v_blockers || jsonb_build_array('仍有未解決規格欄位');
  end if;
  if v_spec.mechanics->>'execution_allowed' is distinct from 'true' then
    v_blockers := v_blockers || jsonb_build_array('mechanics.execution_allowed 尚未明確設為 true');
  end if;
  if nullif(v_spec.source_id,'') is null or nullif(v_spec.source_name,'') is null then
    v_blockers := v_blockers || jsonb_build_array('技能來源 ID 或名稱缺失');
  end if;

  v_components := v_spec.mechanics->'effect_components';
  if v_components is not null then
    if jsonb_typeof(v_components) is distinct from 'array' then
      v_blockers := v_blockers || jsonb_build_array('effect_components 必須是陣列');
    else
      for v_component in select value from jsonb_array_elements(v_components)
      loop
        v_component_count := v_component_count + 1;
        if nullif(v_component->>'component_key','') is null then
          v_blockers := v_blockers || jsonb_build_array(format('第 %s 個效果元件缺少 component_key',v_component_count));
        end if;
        if v_component->>'execution_allowed' is distinct from 'true' then
          v_blockers := v_blockers || jsonb_build_array(format('效果元件 %s 未明確核准執行',coalesce(v_component->>'component_key',v_component_count::text)));
        end if;
        if jsonb_typeof(v_component->'missing_fields') is distinct from 'array'
           or jsonb_array_length(v_component->'missing_fields') > 0 then
          v_blockers := v_blockers || jsonb_build_array(format('效果元件 %s 尚有未完成欄位',coalesce(v_component->>'component_key',v_component_count::text)));
        end if;
        if jsonb_typeof(v_component->'resolved_parameters') is distinct from 'object' then
          v_blockers := v_blockers || jsonb_build_array(format('效果元件 %s 缺少 resolved_parameters object',coalesce(v_component->>'component_key',v_component_count::text)));
        end if;
        if nullif(v_component->>'effect_key','') is null then
          v_blockers := v_blockers || jsonb_build_array(format('效果元件 %s 缺少 effect_key',coalesce(v_component->>'component_key',v_component_count::text)));
        else
          select * into v_definition from public.combat_effect_definitions where effect_key=v_component->>'effect_key';
          if not found then
            v_blockers := v_blockers || jsonb_build_array(format('效果元件 %s 引用不存在的共用效果定義',coalesce(v_component->>'component_key',v_component_count::text)));
          else
            v_params := v_component->'resolved_parameters';
            foreach v_required in array v_definition.required_parameters
            loop
              if jsonb_typeof(v_params) is distinct from 'object'
                 or not (v_params ? v_required)
                 or v_params->v_required='null'::jsonb
                 or (jsonb_typeof(v_params->v_required)='string' and length(btrim(v_params->>v_required))=0) then
                v_blockers := v_blockers || jsonb_build_array(format('效果元件 %s 缺少必要參數 %s',coalesce(v_component->>'component_key',v_component_count::text),v_required));
              end if;
            end loop;
          end if;
        end if;
      end loop;
    end if;
  end if;
  return jsonb_build_object('valid',jsonb_array_length(v_blockers)=0,'blockers',v_blockers,
    'component_count',v_component_count,'spec_id',v_spec.id,'source_kind',v_spec.source_kind,'source_id',v_spec.source_id);
end;
$function$


CREATE OR REPLACE FUNCTION public.decide_skill_execution_review(p_review_id uuid, p_decision text, p_notes text DEFAULT NULL::text, p_reviewer_checklist jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$ select private.ir_decide_skill_execution_review(p_review_id,p_decision,p_notes,p_reviewer_checklist); $function$


CREATE OR REPLACE FUNCTION public.list_skill_execution_reviews(p_status text DEFAULT 'pending'::text)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$ select private.ir_list_skill_execution_reviews(p_status); $function$


CREATE OR REPLACE FUNCTION public.submit_skill_execution_review(p_spec_id uuid, p_checklist jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$ select private.ir_submit_skill_execution_review(p_spec_id,p_checklist); $function$


CREATE OR REPLACE FUNCTION public.validate_skill_execution_spec(p_spec_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$ select private.ir_validate_skill_execution_spec(p_spec_id); $function$


revoke all on function private.ir_validate_skill_execution_spec(uuid) from public,anon,authenticated;
revoke all on function private.ir_submit_skill_execution_review(uuid,jsonb) from public,anon,authenticated;
revoke all on function private.ir_decide_skill_execution_review(uuid,text,text,jsonb) from public,anon,authenticated;
revoke all on function private.ir_list_skill_execution_reviews(text) from public,anon,authenticated;
grant execute on function public.validate_skill_execution_spec(uuid) to authenticated;
grant execute on function public.submit_skill_execution_review(uuid,jsonb) to authenticated;
grant execute on function public.decide_skill_execution_review(uuid,text,text,jsonb) to authenticated;
grant execute on function public.list_skill_execution_reviews(text) to authenticated;
revoke all on function public.validate_skill_execution_spec(uuid) from public,anon;
revoke all on function public.submit_skill_execution_review(uuid,jsonb) from public,anon;
revoke all on function public.decide_skill_execution_review(uuid,text,text,jsonb) from public,anon;
revoke all on function public.list_skill_execution_reviews(text) from public,anon;
