
-- Unified remove_status effect dispatcher, 2026-12-03.
-- Only exact effect keys listed in the reviewed skill spec can be removed.
insert into public.combat_effect_definitions
(effect_key,effect_name,effect_family,definition,mechanics,required_parameters,prohibited_interpretations,definition_version,updated_at)
values
('remove_status','狀態移除','utility',
 '依技能規格明確列出的 effect_key，移除目標身上符合來源範圍的有效狀態。只處理指定戰鬥遭遇中的效果，不推測負面狀態。',
 jsonb_build_object(
   'storage','character_effects','match_policy','exact_effect_key_only',
   'source_scope_supported',jsonb_build_array('any_source_in_same_encounter','same_caster_in_same_encounter'),
   'targeting','single_target_character','removal_transition','active_to_cancelled',
   'idempotency','one_component_resolution_per_cast_and_target',
   'no_match_behavior','record_successful_zero_removal_resolution','ai_inference','forbidden'
 ),
 array['source_id','effect_keys','source_scope'],
 array['does_not_guess_negative_effects','does_not_remove_unlisted_effect_keys','does_not_remove_effects_from_other_encounters','does_not_remove_statuses_from_other_targets','does_not_refresh_or_reapply_effects'],
 1,now()
)
on conflict(effect_key) do update set
 effect_name=excluded.effect_name,effect_family=excluded.effect_family,definition=excluded.definition,
 mechanics=excluded.mechanics,required_parameters=excluded.required_parameters,
 prohibited_interpretations=excluded.prohibited_interpretations,
 definition_version=public.combat_effect_definitions.definition_version+1,updated_at=now();

alter table public.spell_effect_resolutions drop constraint spell_effect_resolutions_effect_type_check;
alter table public.spell_effect_resolutions add constraint spell_effect_resolutions_effect_type_check
 check (effect_type = any(array['damage','heal','mp_restore','shield','control','buff','debuff','summon','utility','other','status_removal']::text[]));

CREATE OR REPLACE FUNCTION private.ir_remove_status_effects_trusted(p_source_effect_spec_id uuid, p_cast_log_id uuid, p_target_character_id uuid, p_component_key text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
 v_user uuid:=auth.uid(); v_role text;
 v_spec public.combat_effect_specs%rowtype; v_cast public.spell_cast_logs%rowtype;
 v_enc public.combat_encounters%rowtype; v_component jsonb; v_runtime jsonb;
 v_effect public.character_effects%rowtype; v_effect_keys text[];
 v_key_count integer; v_source_scope text; v_marker text;
 v_removed_ids uuid[]:='{}'::uuid[]; v_removed_count integer:=0; v_rows integer;
begin
 if v_user is null then raise exception '請先登入。'; end if;
 select role::text into v_role from public.profiles where id=v_user;
 if coalesce(v_role,'') not in ('gm','admin','super_admin') then raise exception '只有本場 GM 或管理員可以執行狀態移除效果。'; end if;
 if p_source_effect_spec_id is null or p_cast_log_id is null or p_target_character_id is null or nullif(btrim(p_component_key),'') is null then raise exception '缺少必要參數。'; end if;
 select * into v_spec from public.combat_effect_specs where id=p_source_effect_spec_id;
 if not found or v_spec.source_kind<>'spell' or v_spec.implementation_status<>'implemented'
    or coalesce((v_spec.mechanics->>'execution_allowed')::boolean,false) is not true
    or jsonb_typeof(v_spec.mechanics->'missing_fields') is distinct from 'array'
    or jsonb_array_length(v_spec.mechanics->'missing_fields')<>0 then raise exception '狀態移除來源規格尚未完成實作審核。'; end if;
 select e.value into v_component from jsonb_array_elements(coalesce(v_spec.mechanics->'effect_components','[]'::jsonb)) e(value)
 where e.value->>'component_key'=p_component_key or (e.value->>'component_key' is null and e.value->>'effect_key'=p_component_key) limit 1;
 if v_component is null then raise exception '來源規格不存在指定狀態移除元件。'; end if;
 v_runtime:=v_component->'runtime';
 if jsonb_typeof(v_runtime) is distinct from 'object' or v_runtime->>'effect_type' is distinct from 'remove_status'
    or v_runtime->>'source_id' is distinct from v_spec.source_id then raise exception '狀態移除元件 runtime 欄位不完整或格式錯誤。'; end if;
 if jsonb_typeof(v_runtime->'effect_keys') is distinct from 'array' then raise exception 'effect_keys 必須是明確陣列。'; end if;
 if jsonb_array_length(v_runtime->'effect_keys')<1 or jsonb_array_length(v_runtime->'effect_keys')>20 then raise exception 'effect_keys 必須包含 1 至 20 個項目。'; end if;
 select array_agg(value order by ordinality),count(*) into v_effect_keys,v_key_count
 from jsonb_array_elements_text(v_runtime->'effect_keys') with ordinality;
 if v_key_count is null or v_key_count<>cardinality(v_effect_keys)
    or exists(select 1 from unnest(v_effect_keys) k where k is null or k !~ '^[a-z0-9_:-]{1,80}$')
    or (select count(distinct k) from unnest(v_effect_keys) k)<>v_key_count then raise exception 'effect_keys 只能包含不重複的小寫 effect_key。'; end if;
 v_source_scope:=v_runtime->>'source_scope';
 if coalesce(v_source_scope,'') not in ('any_source','same_caster') then raise exception 'source_scope 只接受 any_source 或 same_caster。'; end if;
 v_marker:='skill_component:'||p_component_key||':remove_status';
 select * into v_cast from public.spell_cast_logs where id=p_cast_log_id for update;
 if not found or v_cast.resolution_status<>'success' or v_cast.spell_id<>v_spec.source_id then raise exception '施法紀錄未成功，或與目前技能來源不符。'; end if;
 if jsonb_typeof(v_cast.spell_spec_snapshot) is distinct from 'object'
    or v_cast.spell_spec_snapshot->>'source_effect_spec_id' is distinct from v_spec.id::text
    or v_cast.spell_spec_snapshot->>'source_kind' is distinct from 'spell'
    or v_cast.spell_spec_snapshot->>'source_id' is distinct from v_spec.source_id
    or v_cast.spell_spec_snapshot->>'rule_version' is distinct from v_spec.rule_version::text
    or v_cast.spell_spec_snapshot->>'implementation_status' is distinct from v_spec.implementation_status
    or v_cast.spell_spec_snapshot->'mechanics' is distinct from v_spec.mechanics then raise exception '施法時技能規格快照與目前已審核規格不一致，拒絕執行。'; end if;
 if not exists(select 1 from public.spells s where s.id=v_spec.source_id and s.status='published') then raise exception '來源法術未發布或已失效。'; end if;
 if v_cast.encounter_id is null then raise exception '施法紀錄未綁定戰鬥遭遇。'; end if;
 select * into v_enc from public.combat_encounters where id=v_cast.encounter_id for update;
 if not found or v_enc.status<>'active' then raise exception '戰鬥不存在或已結束。'; end if;
 if coalesce(v_role,'') not in ('admin','super_admin') and v_enc.gm_id<>v_user then raise exception '只有本場 GM 可以執行此狀態移除。'; end if;
 if not exists(select 1 from public.combat_participants cp where cp.encounter_id=v_enc.id and cp.character_id=v_cast.character_id and cp.is_active) then raise exception '施法者不是本場有效參戰角色。'; end if;
 if not exists(select 1 from public.combat_participants cp where cp.encounter_id=v_enc.id and cp.character_id=p_target_character_id and cp.is_active) then raise exception '目標不是本場有效參戰角色。'; end if;
 if exists(select 1 from public.spell_effect_resolutions r where r.cast_log_id=p_cast_log_id and r.target_character_id=p_target_character_id
   and r.effect_type='status_removal' and r.effect_note=v_marker) then
   return jsonb_build_object('success',true,'already_applied',true,'effect_type','remove_status','target_character_id',p_target_character_id,
    'removed_count',(select r.amount from public.spell_effect_resolutions r where r.cast_log_id=p_cast_log_id and r.target_character_id=p_target_character_id and r.effect_type='status_removal' and r.effect_note=v_marker),
    'effect_keys',to_jsonb(v_effect_keys),'source_scope',v_source_scope,'component_key',p_component_key);
 end if;
 perform 1 from public.characters where id=p_target_character_id for update;
 if not found then raise exception '找不到狀態移除目標角色。'; end if;
 for v_effect in
  select ce.* from public.character_effects ce
  join public.spell_cast_logs source_cast on source_cast.id=ce.source_cast_log_id
  where ce.character_id=p_target_character_id and ce.status='active' and ce.effect_key=any(v_effect_keys)
   and source_cast.encounter_id=v_enc.id and (v_source_scope='any_source' or ce.source_character_id=v_cast.character_id)
  order by ce.created_at,ce.id for update of ce
 loop
  update public.character_effects set status='cancelled',
   metadata=coalesce(metadata,'{}'::jsonb)||jsonb_build_object(
    'cancel_reason','removed_by_skill:'||v_spec.source_id,'removed_by_cast_log_id',p_cast_log_id,
    'removed_by_component_key',p_component_key,'removed_by_character_id',v_cast.character_id,
    'removal_source_scope',v_source_scope,'removed_at',now()),
   updated_at=now() where id=v_effect.id and status='active';
  get diagnostics v_rows=row_count;
  if v_rows=1 then v_removed_count:=v_removed_count+1; v_removed_ids:=array_append(v_removed_ids,v_effect.id); end if;
 end loop;
 insert into public.spell_effect_resolutions(cast_log_id,spell_id,target_character_id,effect_type,amount,effect_note,applied_by)
 values(p_cast_log_id,v_cast.spell_id,p_target_character_id,'status_removal',v_removed_count,v_marker,v_user);
 return jsonb_build_object('success',true,'already_applied',false,'effect_type','remove_status',
  'target_character_id',p_target_character_id,'removed_count',v_removed_count,'removed_effect_ids',to_jsonb(v_removed_ids),
  'effect_keys',to_jsonb(v_effect_keys),'source_scope',v_source_scope,'component_key',p_component_key);
end;
$function$
;

revoke all on function private.ir_remove_status_effects_trusted(uuid,uuid,uuid,text) from public,anon;
grant execute on function private.ir_remove_status_effects_trusted(uuid,uuid,uuid,text) to authenticated;

CREATE OR REPLACE FUNCTION public.apply_skill_effect_component(p_source_effect_spec_id uuid, p_cast_log_id uuid, p_target_character_id uuid, p_effect_key text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_spec public.combat_effect_specs%rowtype; v_component jsonb; v_effect_family text; v_runtime_type text; v_dispatch_effect_key text;
begin
 if auth.uid() is null then raise exception '請先登入才能執行技能效果。'; end if;
 if p_source_effect_spec_id is null or p_cast_log_id is null or p_target_character_id is null or p_effect_key is null or length(btrim(p_effect_key))=0 then raise exception '缺少必要參數。'; end if;
 select * into v_spec from public.combat_effect_specs where id=p_source_effect_spec_id;
 if not found then raise exception '找不到技能效果來源規格。'; end if;
 if v_spec.implementation_status is distinct from 'implemented' or v_spec.mechanics->>'execution_allowed' is distinct from 'true'
  or jsonb_typeof(v_spec.mechanics->'missing_fields') is distinct from 'array' or jsonb_array_length(v_spec.mechanics->'missing_fields')<>0 then raise exception '技能來源尚未完成實作審核，禁止執行。'; end if;
 if jsonb_typeof(v_spec.mechanics->'effect_components') is distinct from 'array' then raise exception '缺少效果元件陣列。'; end if;
 select e.value into v_component from jsonb_array_elements(v_spec.mechanics->'effect_components') e(value)
 where e.value->>'component_key'=p_effect_key or (e.value->>'component_key' is null and e.value->>'effect_key'=p_effect_key) limit 1;
 if v_component is null then raise exception '技能來源不包含指定效果元件。'; end if;
 v_dispatch_effect_key:=nullif(v_component->>'effect_key',''); v_runtime_type:=coalesce(v_component#>>'{runtime,effect_type}',v_component->>'effect_type');
 select d.effect_family into v_effect_family from public.combat_effect_definitions d where d.effect_key=v_dispatch_effect_key;
 if v_dispatch_effect_key='shield' or v_runtime_type='shield' then return public.apply_combat_shield_effect(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,'shield');
 elsif v_runtime_type='heal' then return private.ir_apply_instant_heal_trusted(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,p_effect_key);
 elsif v_runtime_type='damage' then return private.ir_apply_instant_damage_trusted(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,p_effect_key);
 elsif v_runtime_type='remove_status' or v_dispatch_effect_key='remove_status' then return private.ir_remove_status_effects_trusted(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,p_effect_key);
 elsif v_effect_family='control' or v_runtime_type='control' then return public.apply_combat_control_effect(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,v_dispatch_effect_key);
 elsif v_runtime_type in ('dot','hot') then return public.apply_combat_effect_component(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,v_dispatch_effect_key);
 else raise exception '此效果類型尚未接入通用執行器：family=%, runtime_type=%',coalesce(v_effect_family,'未定義'),coalesce(v_runtime_type,'未定義');
 end if;
end;
$function$
;

revoke all on function public.apply_skill_effect_component(uuid,uuid,uuid,text) from public,anon;
grant execute on function public.apply_skill_effect_component(uuid,uuid,uuid,text) to authenticated;
