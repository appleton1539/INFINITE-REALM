-- INFINITE REALM: hardened damage DSL v1.0 validator
-- Validation only: no formula evaluation, dice rolls, target selection, or damage application.
create or replace function private.ir_validate_damage_dsl(p_contract jsonb)
returns jsonb language plpgsql immutable security invoker set search_path = ''
as $$
declare
  v_components jsonb; v_component jsonb; v_amount jsonb;
  v_out jsonb := '[]'::jsonb; v_blockers jsonb := '[]'::jsonb;
  v_seen_keys text[] := array[]::text[];
  v_key text; v_origin text; v_class text; v_element text; v_mode text;
  v_basis text; v_effect_key text; v_expr text; v_token text;
  v_pct numeric; v_count integer := 0;
begin
  if p_contract is null or jsonb_typeof(p_contract) <> 'object' then
    return jsonb_build_object('valid',false,'ready_for_execution',false,'components','[]'::jsonb,'blockers',jsonb_build_array('contract_must_be_object'));
  end if;
  if p_contract->>'schema_version' is distinct from '1.0' then v_blockers := v_blockers || jsonb_build_array('schema_version_must_be_1_0'); end if;
  v_components := p_contract->'components';
  if v_components is null or jsonb_typeof(v_components) <> 'array' or jsonb_array_length(v_components) < 1 or jsonb_array_length(v_components) > 30 then
    return jsonb_build_object('valid',false,'ready_for_execution',false,'components','[]'::jsonb,'blockers',v_blockers || jsonb_build_array('components_must_be_array_with_1_to_30_items'));
  end if;
  for v_component in select value from jsonb_array_elements(v_components) loop
    v_count := v_count + 1;
    if jsonb_typeof(v_component) <> 'object' then v_blockers := v_blockers || jsonb_build_array(format('component_%s_must_be_object',v_count)); continue; end if;
    v_key := nullif(btrim(v_component->>'component_key'),''); v_origin := v_component->>'origin';
    v_class := v_component->>'damage_class'; v_element := v_component->>'damage_element';
    v_effect_key := nullif(btrim(v_component->>'effect_key'),''); v_amount := v_component->'amount'; v_mode := v_amount->>'mode';
    if v_key is null or v_key !~ '^[a-z][a-z0-9_]{1,63}$' then
      v_blockers := v_blockers || jsonb_build_array(format('component_%s_component_key_invalid',v_count));
    elsif v_key = any(v_seen_keys) then
      v_blockers := v_blockers || jsonb_build_array(format('component_%s_component_key_duplicate',v_count));
    else v_seen_keys := array_append(v_seen_keys,v_key); end if;
    if v_origin not in ('direct','effect') then v_blockers := v_blockers || jsonb_build_array(format('component_%s_origin_invalid',v_count)); end if;
    if v_origin = 'effect' and v_effect_key is null then v_blockers := v_blockers || jsonb_build_array(format('component_%s_effect_key_required',v_count)); end if;
    if v_origin = 'direct' and v_effect_key is not null then v_blockers := v_blockers || jsonb_build_array(format('component_%s_direct_origin_must_not_set_effect_key',v_count)); end if;
    if v_class not in ('physical','magic','true') then v_blockers := v_blockers || jsonb_build_array(format('component_%s_damage_class_invalid',v_count)); end if;
    if v_class = 'magic' then
      if v_element not in ('non_elemental','fire','ice','lightning','water','earth','wind','light','dark','holy','shadow') then v_blockers := v_blockers || jsonb_build_array(format('component_%s_magic_damage_element_invalid',v_count)); end if;
    elsif v_element is not null then v_blockers := v_blockers || jsonb_build_array(format('component_%s_non_magic_component_must_not_set_damage_element',v_count)); end if;
    if v_amount is null or jsonb_typeof(v_amount) <> 'object' then v_blockers := v_blockers || jsonb_build_array(format('component_%s_amount_object_required',v_count)); continue; end if;
    if v_mode not in ('fixed','dice','attribute_formula','percentage') then
      v_blockers := v_blockers || jsonb_build_array(format('component_%s_amount_mode_invalid',v_count));
    elsif v_mode = 'fixed' then
      if coalesce(v_amount->>'value','') !~ '^[0-9]+([.][0-9]+)?$' then v_blockers := v_blockers || jsonb_build_array(format('component_%s_fixed_value_invalid',v_count)); end if;
    elsif v_mode in ('dice','attribute_formula') then
      v_expr := nullif(btrim(v_amount->>'expression'),'');
      if v_expr is null then
        v_blockers := v_blockers || jsonb_build_array(format('component_%s_expression_required',v_count));
      elsif length(v_expr) > 160 or v_expr !~ '^[A-Za-z0-9_ .()+*/-]+$' or v_expr ~ '([+*/]{2}|[*/][+-]|[+-][*/])' then
        v_blockers := v_blockers || jsonb_build_array(format('component_%s_expression_lexical_format_invalid',v_count));
      else
        for v_token in select (m)[1] from regexp_matches(v_expr,'[A-Za-z_][A-Za-z0-9_]*|[0-9]+d[0-9]+|[0-9]+(?:[.][0-9]+)?','g') as m loop
          if v_token ~ '^[A-Za-z_]' and upper(v_token) not in ('STR','DEX','CON','INT','WIS','CHA','WIL','LUK') then
            v_blockers := v_blockers || jsonb_build_array(format('component_%s_expression_identifier_not_allowed',v_count));
          elsif v_token ~ '^[0-9]+d[0-9]+$' then
            if split_part(lower(v_token),'d',1)::integer < 1 or split_part(lower(v_token),'d',2)::integer < 1 or split_part(lower(v_token),'d',1)::integer > 100 or split_part(lower(v_token),'d',2)::integer > 10000 then
              v_blockers := v_blockers || jsonb_build_array(format('component_%s_dice_bounds_invalid',v_count));
            end if;
          end if;
        end loop;
        if v_mode = 'dice' and v_expr !~ '[0-9]+d[0-9]+' then v_blockers := v_blockers || jsonb_build_array(format('component_%s_dice_expression_requires_dice_token',v_count)); end if;
      end if;
    elsif v_mode = 'percentage' then
      v_basis := v_amount->>'basis_key';
      if v_basis not in ('current_hp','max_hp','current_mp','max_mp','str','dex','con','int','wis','cha','wil','luk') then v_blockers := v_blockers || jsonb_build_array(format('component_%s_percentage_basis_invalid',v_count)); end if;
      if coalesce(v_amount->>'percentage','') !~ '^[0-9]+([.][0-9]+)?$' then
        v_blockers := v_blockers || jsonb_build_array(format('component_%s_percentage_invalid',v_count));
      else
        v_pct := (v_amount->>'percentage')::numeric;
        if v_pct < 0 or v_pct > 100 then v_blockers := v_blockers || jsonb_build_array(format('component_%s_percentage_out_of_range',v_count)); end if;
      end if;
    end if;
    v_out := v_out || jsonb_build_array(jsonb_build_object('component_key',v_key,'trigger',coalesce(nullif(btrim(v_component->>'trigger'),''),'on_cast'),'origin',v_origin,'effect_key',v_effect_key,'damage_class',v_class,'damage_element',v_element,'amount',v_amount));
  end loop;
  return jsonb_build_object('valid',jsonb_array_length(v_blockers)=0,'ready_for_execution',false,'component_count',v_count,'components',v_out,'blockers',v_blockers,'expression_validation','lexical_only_not_ast_or_evaluation','note','Validation only. Expressions are not evaluated, dice are not rolled, targets are not bound, and damage is not applied.');
end;
$$;
revoke all on function private.ir_validate_damage_dsl(jsonb) from public, anon, authenticated;

-- Fixtures: allowed formula passes; unknown identifiers, duplicate keys and excessive dice fail closed.
do $$
declare v_ok jsonb; v_unknown jsonb; v_dup jsonb; v_dice jsonb;
begin
  v_ok := private.ir_validate_damage_dsl('{"schema_version":"1.0","components":[{"component_key":"main_hit","origin":"direct","damage_class":"magic","damage_element":"fire","amount":{"mode":"attribute_formula","expression":"INT + 2d6 + 4"}}]}'::jsonb);
  if (v_ok->>'valid')::boolean is not true then raise exception 'valid DSL fixture failed: %',v_ok; end if;
  v_unknown := private.ir_validate_damage_dsl('{"schema_version":"1.0","components":[{"component_key":"main_hit","origin":"direct","damage_class":"physical","amount":{"mode":"attribute_formula","expression":"INT + pg_sleep(1)"}}]}'::jsonb);
  if (v_unknown->>'valid')::boolean is not false then raise exception 'unknown identifier fixture did not fail: %',v_unknown; end if;
  v_dup := private.ir_validate_damage_dsl('{"schema_version":"1.0","components":[{"component_key":"same_key","origin":"direct","damage_class":"physical","amount":{"mode":"fixed","value":3}},{"component_key":"same_key","origin":"direct","damage_class":"physical","amount":{"mode":"fixed","value":4}}]}'::jsonb);
  if (v_dup->>'valid')::boolean is not false then raise exception 'duplicate component fixture did not fail: %',v_dup; end if;
  v_dice := private.ir_validate_damage_dsl('{"schema_version":"1.0","components":[{"component_key":"main_hit","origin":"direct","damage_class":"physical","amount":{"mode":"dice","expression":"101d6"}}]}'::jsonb);
  if (v_dice->>'valid')::boolean is not false then raise exception 'dice bounds fixture did not fail: %',v_dice; end if;
end $$;
