-- Read-only validation gate for accumulation execution.
-- This does not perform resistance rolls or mutate combat state.

create or replace function private.ir_validate_accumulation_execution_contract(p_source_effect_spec_id uuid)
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $function$
declare
  v_spec public.combat_effect_specs%rowtype;
  v_contract jsonb;
  v_component jsonb;
  v_runtime jsonb;
  v_definition public.combat_effect_definitions%rowtype;
  v_blockers jsonb := '[]'::jsonb;
  v_param text;
begin
  if p_source_effect_spec_id is null then
    raise exception '來源技能規格 ID 不可為空。';
  end if;

  select * into v_spec
  from public.combat_effect_specs
  where id = p_source_effect_spec_id;

  if not found then
    return jsonb_build_object(
      'ready_for_execution', false,
      'blockers', jsonb_build_array('source_spec_not_found')
    );
  end if;

  if v_spec.source_kind <> 'spell' then
    v_blockers := v_blockers || jsonb_build_array('source_kind_must_be_spell');
  end if;
  if v_spec.implementation_status <> 'implemented' then
    v_blockers := v_blockers || jsonb_build_array('source_spec_not_implemented');
  end if;
  if coalesce((v_spec.mechanics->>'execution_allowed')::boolean, false) is not true then
    v_blockers := v_blockers || jsonb_build_array('source_execution_not_allowed');
  end if;
  if private.ir_jsonb_array_has_items_or_missing(v_spec.mechanics->'missing_fields') then
    v_blockers := v_blockers || jsonb_build_array('source_spec_has_missing_fields');
  end if;

  v_contract := private.ir_extract_accumulation_contract(v_spec.mechanics);
  if coalesce((v_contract->>'ready_for_execution')::boolean, false) is not true then
    v_blockers := v_blockers || jsonb_build_array('accumulation_resistance_contract_incomplete');
    for v_param in
      select jsonb_array_elements_text(coalesce(v_contract->'missing_runtime_fields','[]'::jsonb))
    loop
      v_blockers := v_blockers || jsonb_build_array('accumulation_missing:' || v_param);
    end loop;
  end if;

  select e.value into v_component
  from jsonb_array_elements(coalesce(v_spec.mechanics->'effect_components','[]'::jsonb)) e(value)
  where e.value->>'effect_key' = v_contract->>'threshold_effect_key'
  limit 1;

  if v_component is null then
    v_blockers := v_blockers || jsonb_build_array('threshold_effect_component_not_found');
  else
    if private.ir_jsonb_array_has_items_or_missing(v_component->'missing_fields') then
      v_blockers := v_blockers || jsonb_build_array('threshold_effect_component_has_missing_fields');
    end if;

    v_runtime := v_component->'runtime';
    if jsonb_typeof(v_runtime) is distinct from 'object' then
      v_blockers := v_blockers || jsonb_build_array('threshold_effect_runtime_missing');
    else
      select * into v_definition
      from public.combat_effect_definitions
      where effect_key = v_contract->>'threshold_effect_key';

      if not found then
        v_blockers := v_blockers || jsonb_build_array('threshold_effect_definition_not_found');
      else
        foreach v_param in array coalesce(v_definition.required_parameters, array[]::text[])
        loop
          if not (v_runtime ? v_param)
             or jsonb_typeof(v_runtime->v_param) is null
             or jsonb_typeof(v_runtime->v_param) = 'null' then
            v_blockers := v_blockers || jsonb_build_array('threshold_effect_missing:' || v_param);
          end if;
        end loop;
      end if;
    end if;
  end if;

  return jsonb_build_object(
    'ready_for_execution', jsonb_array_length(v_blockers) = 0,
    'source_effect_spec_id', v_spec.id,
    'source_id', v_spec.source_id,
    'accumulation_contract', v_contract,
    'threshold_effect_key', v_contract->>'threshold_effect_key',
    'blockers', v_blockers
  );
end;
$function$;

revoke all on function private.ir_validate_accumulation_execution_contract(uuid)
from public, anon, authenticated;
