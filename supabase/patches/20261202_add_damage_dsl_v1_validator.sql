-- INFINITE REALM: strict damage DSL v1.0 validator
-- Validation only: no formula evaluation, dice rolls, target selection, or damage application.
create or replace function private.ir_validate_damage_dsl(p_contract jsonb)
returns jsonb
language plpgsql
immutable
security invoker
set search_path = ''
as $$
declare
  v_components jsonb;
  v_component jsonb;
  v_amount jsonb;
  v_out jsonb := '[]'::jsonb;
  v_blockers jsonb := '[]'::jsonb;
  v_key text;
  v_origin text;
  v_class text;
  v_element text;
  v_mode text;
  v_basis text;
  v_effect_key text;
  v_pct numeric;
  v_count integer := 0;
begin
  if p_contract is null or jsonb_typeof(p_contract) <> 'object' then
    return jsonb_build_object('valid',false,'ready_for_execution',false,'components','[]'::jsonb,'blockers',jsonb_build_array('contract_must_be_object'));
  end if;
  if p_contract->>'schema_version' is distinct from '1.0' then
    v_blockers := v_blockers || jsonb_build_array('schema_version_must_be_1_0');
  end if;
  v_components := p_contract->'components';
  if v_components is null or jsonb_typeof(v_components) <> 'array' or jsonb_array_length(v_components) < 1 or jsonb_array_length(v_components) > 30 then
    return jsonb_build_object('valid',false,'ready_for_execution',false,'components','[]'::jsonb,'blockers',v_blockers || jsonb_build_array('components_must_be_array_with_1_to_30_items'));
  end if;
  for v_component in select value from jsonb_array_elements(v_components) loop
    v_count := v_count + 1;
    if jsonb_typeof(v_component) <> 'object' then
      v_blockers := v_blockers || jsonb_build_array(format('component_%s_must_be_object',v_count));
      continue;
    end if;
    v_key := nullif(btrim(v_component->>'component_key'),'');
    v_origin := v_component->>'origin';
    v_class := v_component->>'damage_class';
    v_element := v_component->>'damage_element';
    v_effect_key := nullif(btrim(v_component->>'effect_key'),'');
    v_amount := v_component->'amount';
    v_mode := v_amount->>'mode';
    if v_key is null then v_blockers := v_blockers || jsonb_build_array(format('component_%s_component_key_missing',v_count)); end if;
    if v_origin not in ('direct','effect') then v_blockers := v_blockers || jsonb_build_array(format('component_%s_origin_invalid',v_count)); end if;
    if v_origin = 'effect' and v_effect_key is null then v_blockers := v_blockers || jsonb_build_array(format('component_%s_effect_key_required',v_count)); end if;
    if v_class not in ('physical','magic','true') then v_blockers := v_blockers || jsonb_build_array(format('component_%s_damage_class_invalid',v_count)); end if;
    if v_class = 'magic' then
      if v_element not in ('non_elemental','fire','ice','lightning','water','earth','wind','light','dark','holy','shadow') then
        v_blockers := v_blockers || jsonb_build_array(format('component_%s_magic_damage_element_invalid',v_count));
      end if;
    elsif v_element is not null then
      v_blockers := v_blockers || jsonb_build_array(format('component_%s_non_magic_component_must_not_set_damage_element',v_count));
    end if;
    if v_amount is null or jsonb_typeof(v_amount) <> 'object' then
      v_blockers := v_blockers || jsonb_build_array(format('component_%s_amount_object_required',v_count));
      continue;
    end if;
    if v_mode not in ('fixed','dice','attribute_formula','percentage') then
      v_blockers := v_blockers || jsonb_build_array(format('component_%s_amount_mode_invalid',v_count));
    elsif v_mode = 'fixed' then
      if coalesce(v_amount->>'value','') !~ '^[0-9]+([.][0-9]+)?$' then
        v_blockers := v_blockers || jsonb_build_array(format('component_%s_fixed_value_invalid',v_count));
      end if;
    elsif v_mode in ('dice','attribute_formula') then
      if nullif(btrim(v_amount->>'expression'),'') is null then
        v_blockers := v_blockers || jsonb_build_array(format('component_%s_expression_required',v_count));
      end if;
    elsif v_mode = 'percentage' then
      v_basis := v_amount->>'basis_key';
      if v_basis not in ('current_hp','max_hp','current_mp','max_mp','str','dex','con','int','wis','cha','wil','luk') then
        v_blockers := v_blockers || jsonb_build_array(format('component_%s_percentage_basis_invalid',v_count));
      end if;
      if coalesce(v_amount->>'percentage','') !~ '^[0-9]+([.][0-9]+)?$' then
        v_blockers := v_blockers || jsonb_build_array(format('component_%s_percentage_invalid',v_count));
      else
        v_pct := (v_amount->>'percentage')::numeric;
        if v_pct < 0 or v_pct > 100 then v_blockers := v_blockers || jsonb_build_array(format('component_%s_percentage_out_of_range',v_count)); end if;
      end if;
    end if;
    v_out := v_out || jsonb_build_array(jsonb_build_object(
      'component_key',v_key,'trigger',coalesce(v_component->>'trigger','on_cast'),
      'origin',v_origin,'effect_key',v_effect_key,'damage_class',v_class,
      'damage_element',v_element,'amount',v_amount
    ));
  end loop;
  return jsonb_build_object(
    'valid',jsonb_array_length(v_blockers)=0,
    'ready_for_execution',false,
    'component_count',v_count,
    'components',v_out,
    'blockers',v_blockers,
    'note','Validation only. Expressions are not evaluated, dice are not rolled, targets are not bound, and damage is not applied.'
  );
end;
$$;
revoke all on function private.ir_validate_damage_dsl(jsonb) from public, anon, authenticated;

-- Fixed fixtures: canonical format passes; malformed class/element/basis/percentage fails closed.
do $$
declare v_good jsonb; v_bad jsonb;
begin
  v_good := private.ir_validate_damage_dsl('{"schema_version":"1.0","components":[{"component_key":"slash","trigger":"on_hit","origin":"direct","damage_class":"physical","amount":{"mode":"dice","expression":"STR + 2d6"}},{"component_key":"burn_tick","trigger":"each_round","origin":"effect","effect_key":"burning","damage_class":"magic","damage_element":"fire","amount":{"mode":"percentage","basis_key":"max_hp","percentage":5}}]}'::jsonb);
  if (v_good->>'valid')::boolean is not true or (v_good->>'component_count')::int <> 2 then raise exception 'canonical valid fixture failed: %',v_good; end if;
  v_bad := private.ir_validate_damage_dsl('{"schema_version":"1.0","components":[{"component_key":"bad","origin":"direct","damage_class":"magic","damage_element":"unknown","amount":{"mode":"percentage","basis_key":"client_value","percentage":150}}]}'::jsonb);
  if (v_bad->>'valid')::boolean is not false or jsonb_array_length(v_bad->'blockers') < 3 then raise exception 'invalid fixture did not fail closed: %',v_bad; end if;
end $$;
