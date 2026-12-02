-- INFINITE REALM: explicit spell damage DSL contract extractor
-- Reads only mechanics.damage_dsl v1.0. Legacy mechanics are never inferred.
-- This is a validation layer only; execution remains disabled pending trusted targets/runtime.
create or replace function private.ir_extract_spell_damage_dsl_contract(p_spell_spec_snapshot jsonb)
returns jsonb
language plpgsql
immutable
security invoker
set search_path = ''
as $function$
declare
  v_mechanics jsonb;
  v_dsl jsonb;
  v_validation jsonb;
  v_blockers jsonb := '[]'::jsonb;
begin
  if p_spell_spec_snapshot is null or jsonb_typeof(p_spell_spec_snapshot) <> 'object' then
    return jsonb_build_object('contract_present',false,'contract_valid',false,'ready_for_execution',false,'blockers',jsonb_build_array('spell_spec_snapshot_must_be_object'));
  end if;
  if p_spell_spec_snapshot->>'source_kind' is distinct from 'spell'
     or nullif(p_spell_spec_snapshot->>'source_id','') is null
     or nullif(p_spell_spec_snapshot->>'source_effect_spec_id','') is null then
    v_blockers := v_blockers || jsonb_build_array('spell_spec_snapshot_identity_invalid');
  end if;
  if p_spell_spec_snapshot->>'implementation_status' is distinct from 'implemented' then
    v_blockers := v_blockers || jsonb_build_array('spell_spec_not_implemented');
  end if;
  v_mechanics := p_spell_spec_snapshot->'mechanics';
  if v_mechanics is null or jsonb_typeof(v_mechanics) <> 'object' then
    v_blockers := v_blockers || jsonb_build_array('mechanics_object_required');
  else
    if v_mechanics->'execution_allowed' is distinct from 'true'::jsonb then
      v_blockers := v_blockers || jsonb_build_array('mechanics_execution_gate_not_true');
    end if;
    if v_mechanics->'missing_fields' is null
       or jsonb_typeof(v_mechanics->'missing_fields') <> 'array'
       or jsonb_array_length(v_mechanics->'missing_fields') <> 0 then
      v_blockers := v_blockers || jsonb_build_array('mechanics_missing_fields_not_explicitly_empty');
    end if;
  end if;
  v_dsl := v_mechanics->'damage_dsl';
  if v_dsl is null or jsonb_typeof(v_dsl) <> 'object' then
    v_blockers := v_blockers || jsonb_build_array('damage_dsl_v1_not_present');
    return jsonb_build_object(
      'contract_present',false,'contract_valid',false,'ready_for_execution',false,
      'source_effect_spec_id',p_spell_spec_snapshot->>'source_effect_spec_id',
      'source_id',p_spell_spec_snapshot->>'source_id',
      'rule_version',p_spell_spec_snapshot->'rule_version',
      'blockers',v_blockers,
      'note','Only explicit mechanics.damage_dsl v1.0 is accepted. Legacy effect_components are not inferred or converted.'
    );
  end if;
  v_validation := private.ir_validate_damage_dsl(v_dsl);
  if coalesce((v_validation->>'valid')::boolean,false) is not true then
    v_blockers := v_blockers || jsonb_build_array(jsonb_build_object('damage_dsl_validation_failed',v_validation->'blockers'));
  end if;
  return jsonb_build_object(
    'contract_present',true,'contract_valid',jsonb_array_length(v_blockers)=0,
    'ready_for_execution',false,
    'source_effect_spec_id',p_spell_spec_snapshot->>'source_effect_spec_id',
    'source_id',p_spell_spec_snapshot->>'source_id',
    'rule_version',p_spell_spec_snapshot->'rule_version',
    'damage_dsl_validation',v_validation,
    'blockers',v_blockers,
    'execution_blocker','dynamic_target_binding_and_runtime_persistence_not_implemented'
  );
end;
$function$;
revoke all on function private.ir_extract_spell_damage_dsl_contract(jsonb) from public, anon, authenticated;

-- Regression fixtures: explicit DSL accepted for validation, legacy and incomplete specs fail closed.
do $$
declare v_good jsonb; v_legacy jsonb; v_unimplemented jsonb; v_bad jsonb;
begin
  v_good := private.ir_extract_spell_damage_dsl_contract('{"source_kind":"spell","source_id":"FIXTURE-SPELL-001","source_effect_spec_id":"00000000-0000-0000-0000-000000000001","rule_version":1,"implementation_status":"implemented","mechanics":{"execution_allowed":true,"missing_fields":[],"damage_dsl":{"schema_version":"1.0","components":[{"component_key":"main_hit","origin":"direct","damage_class":"magic","damage_element":"fire","amount":{"mode":"attribute_formula","expression":"INT + 2d6 + 4"}}]}}}'::jsonb);
  if (v_good->>'contract_valid')::boolean is not true or (v_good->>'ready_for_execution')::boolean is not false then raise exception 'explicit DSL fixture failed: %',v_good; end if;
  v_legacy := private.ir_extract_spell_damage_dsl_contract('{"source_kind":"spell","source_id":"FIXTURE-SPELL-002","source_effect_spec_id":"00000000-0000-0000-0000-000000000002","rule_version":1,"implementation_status":"implemented","mechanics":{"execution_allowed":true,"missing_fields":[],"effect_components":[{"damage_per_tick":3}]}}'::jsonb);
  if (v_legacy->>'contract_valid')::boolean is not false then raise exception 'legacy mechanics must not be inferred: %',v_legacy; end if;
  v_unimplemented := private.ir_extract_spell_damage_dsl_contract('{"source_kind":"spell","source_id":"FIXTURE-SPELL-003","source_effect_spec_id":"00000000-0000-0000-0000-000000000003","rule_version":1,"implementation_status":"needs_specification","mechanics":{"execution_allowed":false,"missing_fields":["targeting"],"damage_dsl":{"schema_version":"1.0","components":[{"component_key":"main_hit","origin":"direct","damage_class":"physical","amount":{"mode":"fixed","value":10}}]}}}'::jsonb);
  if (v_unimplemented->>'contract_valid')::boolean is not false then raise exception 'unimplemented spell must fail closed: %',v_unimplemented; end if;
  v_bad := private.ir_extract_spell_damage_dsl_contract('{"source_kind":"spell","source_id":"FIXTURE-SPELL-004","source_effect_spec_id":"00000000-0000-0000-0000-000000000004","rule_version":1,"implementation_status":"implemented","mechanics":{"execution_allowed":true,"missing_fields":[],"damage_dsl":{"schema_version":"1.0","components":[{"component_key":"main_hit","origin":"direct","damage_class":"physical","amount":{"mode":"attribute_formula","expression":"INT + current_user"}}]}}}'::jsonb);
  if (v_bad->>'contract_valid')::boolean is not false then raise exception 'invalid DSL must fail closed: %',v_bad; end if;
end $$;
