-- INFINITE REALM: read-only spell damage runtime preview
-- Created: 2026-12-02
-- This function intentionally never authorizes execution or applies damage.

create or replace function private.ir_preview_spell_damage_runtime(
  p_spell_spec_snapshot jsonb,
  p_target_character_data jsonb
) returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_contract jsonb;
  v_validation jsonb;
  v_component jsonb;
  v_amount jsonb;
  v_mode text;
  v_raw numeric;
  v_percentage jsonb;
  v_typed jsonb;
  v_results jsonb := '[]'::jsonb;
  v_blockers jsonb := '[]'::jsonb;
  v_preview jsonb;
  v_class text;
  v_element text;
  v_key text;
  v_origin text;
  v_effect_key text;
begin
  if p_target_character_data is null or jsonb_typeof(p_target_character_data) is distinct from 'object' then
    return jsonb_build_object('preview_only',true,'ready_for_execution',false,
      'blockers',jsonb_build_array('target_character_data_must_be_object'));
  end if;

  v_contract := private.ir_extract_spell_damage_dsl_contract(p_spell_spec_snapshot);
  if coalesce((v_contract->>'contract_valid')::boolean,false) is not true then
    return jsonb_build_object('preview_only',true,'ready_for_execution',false,
      'contract',v_contract,'blockers',coalesce(v_contract->'blockers','[]'::jsonb));
  end if;

  v_validation := v_contract->'damage_dsl_validation';
  for v_component in select value from jsonb_array_elements(coalesce(v_validation->'components','[]'::jsonb))
  loop
    v_key := v_component->>'component_key';
    v_origin := v_component->>'origin';
    v_effect_key := v_component->>'effect_key';
    v_class := v_component->>'damage_class';
    v_element := v_component->>'damage_element';
    v_amount := v_component->'amount';
    v_mode := v_amount->>'mode';
    v_raw := null;

    if v_mode = 'fixed' then
      v_raw := (v_amount->>'value')::numeric;
    elsif v_mode = 'percentage' then
      v_percentage := private.ir_resolve_percentage_damage(
        p_target_character_data,
        v_amount->>'basis_key',
        (v_amount->>'percentage')::numeric
      );
      v_raw := (v_percentage->>'raw_damage')::numeric;
    else
      v_blockers := v_blockers || jsonb_build_array(jsonb_build_object(
        'component_key',v_key,
        'reason',case when v_mode='dice' then 'dice_runtime_not_implemented'
                      when v_mode='attribute_formula' then 'formula_ast_evaluator_not_implemented'
                      else 'unsupported_amount_mode' end
      ));
      v_results := v_results || jsonb_build_array(jsonb_build_object(
        'component_key',v_key,'origin',v_origin,'effect_key',v_effect_key,
        'damage_class',v_class,'damage_element',v_element,
        'amount_mode',v_mode,'resolved',false
      ));
      continue;
    end if;

    v_typed := private.ir_calculate_typed_damage(
      p_target_character_data,v_class,v_element,v_raw,0
    );
    v_preview := jsonb_build_object(
      'component_key',v_key,
      'origin',v_origin,
      'effect_key',v_effect_key,
      'damage_class',v_class,
      'damage_element',v_element,
      'amount_mode',v_mode,
      'percentage_basis',case when v_mode='percentage' then v_percentage else null end,
      'raw_damage',v_raw,
      'typed_damage_preview',v_typed,
      'resolved',true,
      'note','Preview only; armor source aggregation, shield/HP application, rounding, damage events and effect scheduling are not executed.'
    );
    v_results := v_results || jsonb_build_array(v_preview);
  end loop;

  return jsonb_build_object(
    'preview_only',true,
    'ready_for_execution',false,
    'contract_valid',true,
    'component_count',jsonb_array_length(coalesce(v_validation->'components','[]'::jsonb)),
    'resolved_preview_count',(select count(*) from jsonb_array_elements(v_results) x where coalesce((x->>'resolved')::boolean,false)),
    'blockers',v_blockers,
    'components',v_results,
    'global_blockers',jsonb_build_array(
      'preview_function_never_authorizes_execution',
      'armor_aggregation_not_connected',
      'rounding_rule_unresolved',
      'trusted_cast_target_runtime_persistence_not_implemented',
      'damage_application_not_performed'
    )
  );
end;
$function$;

revoke all on function private.ir_preview_spell_damage_runtime(jsonb,jsonb) from public, anon, authenticated;

-- Fixture: fixed elemental + percentage + unsupported dice; no writes to game data.
do $test$
declare
  v_snapshot jsonb;
  v_target jsonb;
  v_out jsonb;
  v_components jsonb;
begin
  v_target := '{"derived_stats":{"current_hp":80,"max_hp":120,"current_mp":30,"max_mp":50},"attributes":{"INT":{"value":12},"CON":{"value":10}}}'::jsonb;
  v_snapshot := jsonb_build_object(
    'source_kind','spell','source_id','fixture_spell','source_effect_spec_id','00000000-0000-0000-0000-000000000001',
    'implementation_status','implemented','rule_version','fixture-v1',
    'mechanics',jsonb_build_object('execution_allowed',true,'missing_fields','[]'::jsonb,
      'damage_dsl',jsonb_build_object('schema_version','1.0','components',jsonb_build_array(
        jsonb_build_object('component_key','fixed_fire','origin','direct','damage_class','magic','damage_element','fire','amount',jsonb_build_object('mode','fixed','value',40)),
        jsonb_build_object('component_key','hp_percent','origin','direct','damage_class','physical','amount',jsonb_build_object('mode','percentage','basis_key','max_hp','percentage',25)),
        jsonb_build_object('component_key','pending_dice','origin','direct','damage_class','true','amount',jsonb_build_object('mode','dice','expression','2d6'))
      ))
    )
  );
  v_out := private.ir_preview_spell_damage_runtime(v_snapshot,v_target);
  v_components := v_out->'components';
  if coalesce((v_out->>'preview_only')::boolean,false) is not true
     or coalesce((v_out->>'ready_for_execution')::boolean,true) is not false
     or jsonb_array_length(v_components) <> 3
     or (v_components->0->>'raw_damage')::numeric <> 40
     or (v_components->1->>'raw_damage')::numeric <> 30
     or (v_components->2->>'resolved')::boolean is not false
     or (v_components->2->>'amount_mode') <> 'dice'
     or jsonb_array_length(v_out->'blockers') <> 1 then
    raise exception 'preview runtime fixture failed: %',v_out;
  end if;
end;
$test$;
