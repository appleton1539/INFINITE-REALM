-- Structural validator for normalized spell damage DSL v1.0.
-- This function deliberately never resolves formulas, rolls dice, selects targets,
-- calculates final damage, or applies combat effects.
create or replace function private.ir_validate_damage_dsl(p_contract jsonb)
returns jsonb
language plpgsql
immutable
security invoker
set search_path = ''
as $$
declare
  v_blockers jsonb := '[]'::jsonb;
  v_components jsonb;
  v_component jsonb;
  v_index integer := 0;
  v_mode text;
  v_class text;
  v_origin text;
  v_element text;
  v_basis text;
  v_allowed_basis text[] := array['current_hp','max_hp','current_mp','max_mp','str','dex','con','int','wis','cha','wil','luk'];
begin
  if p_contract is null or jsonb_typeof(p_contract) <> 'object' then
    return jsonb_build_object('valid',false,'ready_for_execution',false,'blockers',jsonb_build_array('contract_must_be_object'));
  end if;
  if p_contract->>'schema_version' <> '1.0' then
    v_blockers := v_blockers || jsonb_build_array('unsupported_or_missing_schema_version');
  end if;
  if jsonb_typeof(p_contract->'components') <> 'array' or jsonb_array_length(coalesce(p_contract->'components','[]'::jsonb)) = 0 then
    v_blockers := v_blockers || jsonb_build_array('components_must_be_nonempty_array');
  else
    v_components := p_contract->'components';
    for v_component in select value from jsonb_array_elements(v_components)
    loop
      v_index := v_index + 1;
      if jsonb_typeof(v_component) <> 'object' then
        v_blockers := v_blockers || jsonb_build_array(format('component_%s_must_be_object',v_index));
        continue;
      end if;
      if nullif(v_component->>'component_key','') is null then
        v_blockers := v_blockers || jsonb_build_array(format('component_%s_missing_component_key',v_index));
      end if;
      if nullif(v_component->>'trigger','') is null then
        v_blockers := v_blockers || jsonb_build_array(format('component_%s_missing_trigger',v_index));
      end if;
      v_origin := v_component->>'origin';
      if v_origin not in ('direct','effect') then
        v_blockers := v_blockers || jsonb_build_array(format('component_%s_invalid_origin',v_index));
      end if;
      v_class := v_component->>'damage_class';
      if v_class not in ('physical','magic','true') then
        v_blockers := v_blockers || jsonb_build_array(format('component_%s_invalid_damage_class',v_index));
      end if;
      v_element := v_component->>'damage_element';
      if v_class = 'magic' and (v_element is null or v_element not in ('non_elemental','fire','ice','lightning','water','earth','wind','light','dark','holy','shadow')) then
        v_blockers := v_blockers || jsonb_build_array(format('component_%s_magic_requires_supported_element',v_index));
      end if;
      if v_class <> 'magic' and v_element is not null then
        v_blockers := v_blockers || jsonb_build_array(format('component_%s_non_magic_must_not_set_element',v_index));
      end if;
      if v_origin = 'effect' and nullif(v_component->>'effect_key','') is null then
        v_blockers := v_blockers || jsonb_build_array(format('component_%s_effect_origin_requires_effect_key',v_index));
      end if;
      if jsonb_typeof(v_component->'amount') <> 'object' then
        v_blockers := v_blockers || jsonb_build_array(format('component_%s_amount_must_be_object',v_index));
      else
        v_mode := v_component->'amount'->>'mode';
        if v_mode = 'fixed' then
          if coalesce(v_component->'amount'->>'value','') !~ '^[0-9]+([.][0-9]+)?$' then
            v_blockers := v_blockers || jsonb_build_array(format('component_%s_fixed_requires_nonnegative_numeric_value',v_index));
          end if;
        elsif v_mode in ('dice','attribute_formula') then
          if nullif(v_component->'amount'->>'expression','') is null then
            v_blockers := v_blockers || jsonb_build_array(format('component_%s_expression_required',v_index));
          end if;
        elsif v_mode = 'percentage' then
          v_basis := v_component->'amount'->>'basis_key';
          if v_basis is null or not (v_basis = any(v_allowed_basis)) then
            v_blockers := v_blockers || jsonb_build_array(format('component_%s_invalid_percentage_basis',v_index));
          end if;
          if coalesce(v_component->'amount'->>'percentage','') !~ '^(100([.]0+)?|[0-9]{1,2}([.][0-9]+)?)$' then
            v_blockers := v_blockers || jsonb_build_array(format('component_%s_percentage_must_be_between_0_and_100',v_index));
          end if;
        else
          v_blockers := v_blockers || jsonb_build_array(format('component_%s_unsupported_amount_mode',v_index));
        end if;
      end if;
    end loop;
  end if;
  return jsonb_build_object(
    'schema_version',p_contract->>'schema_version',
    'component_count',case when jsonb_typeof(p_contract->'components')='array' then jsonb_array_length(p_contract->'components') else 0 end,
    'valid',jsonb_array_length(v_blockers)=0,
    'ready_for_execution',false,
    'execution_note','Structural validation only. This validator does not resolve expressions, roll dice, select targets, calculate damage, or apply damage.',
    'blockers',v_blockers
  );
end;
$$;
revoke all on function private.ir_validate_damage_dsl(jsonb) from public, anon, authenticated;
