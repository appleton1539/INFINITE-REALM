-- Check DSL v1: read-only contract validator.
-- Does not roll dice, resolve DC, load modifier values, consume resources, or apply effects.
create or replace function private.ir_validate_check_dsl(p_contract jsonb)
returns jsonb language plpgsql immutable security invoker set search_path = ''
as $function$
declare
  v_blockers jsonb := '[]'::jsonb; v_allowed_top text[] := array['schema_version','check_key','attribute','roll_expression','dc','modifier_sources','success_rule','on_success','on_failure'];
  v_key text; v_dc jsonb; v_dc_mode text; v_mods jsonb; v_mod jsonb; v_source text; v_seen text[] := array[]::text[];
  v_expr text; v_token text; v_effects jsonb; v_effect jsonb;
begin
  if p_contract is null or jsonb_typeof(p_contract) <> 'object' then return jsonb_build_object('valid',false,'ready_for_execution',false,'preview_only',true,'blockers',jsonb_build_array('contract_must_be_object')); end if;
  for v_key in select jsonb_object_keys(p_contract) loop if not (v_key = any(v_allowed_top)) then v_blockers := v_blockers || jsonb_build_array('unknown_top_level_field:' || v_key); end if; end loop;
  if p_contract->>'schema_version' is distinct from '1.0' then v_blockers := v_blockers || jsonb_build_array('schema_version_must_be_1_0'); end if;
  if coalesce(p_contract->>'check_key','') !~ '^[a-z][a-z0-9_]{1,63}$' then v_blockers := v_blockers || jsonb_build_array('check_key_invalid'); end if;
  if coalesce(p_contract->>'attribute','') not in ('STR','DEX','CON','INT','WIS','CHA','WIL') then v_blockers := v_blockers || jsonb_build_array('attribute_invalid_or_unsupported'); end if;
  if p_contract->>'success_rule' is distinct from 'total_gte_dc' then v_blockers := v_blockers || jsonb_build_array('success_rule_must_be_total_gte_dc'); end if;
  v_expr := p_contract->>'roll_expression';
  if v_expr is null or length(v_expr) not between 1 and 256 then v_blockers := v_blockers || jsonb_build_array('roll_expression_length_invalid');
  elsif v_expr !~ '^[A-Za-z0-9_ .()+*/-]+$' or v_expr ~ '([+*/]{2}|[*/][+-]|[+-][*/])' then v_blockers := v_blockers || jsonb_build_array('roll_expression_lexical_format_invalid');
  else
    if v_expr !~* '(^|[^A-Za-z0-9_])1d20([^A-Za-z0-9_]|$)' then v_blockers := v_blockers || jsonb_build_array('roll_expression_must_include_1d20'); end if;
    for v_token in select x.token[1] from regexp_matches(v_expr,'([A-Za-z_][A-Za-z0-9_]*)','g') as x(token) loop
      if upper(v_token) not in ('STR','DEX','CON','INT','WIS','CHA','WIL') and v_token !~* '^d[0-9]+$' then v_blockers := v_blockers || jsonb_build_array('roll_expression_identifier_not_allowed:' || lower(v_token)); end if;
    end loop;
    for v_token in select x.token[1] from regexp_matches(v_expr,'([0-9]+[dD][0-9]+)','g') as x(token) loop
      if split_part(lower(v_token),'d',1)::integer < 1 or split_part(lower(v_token),'d',1)::integer > 20 or split_part(lower(v_token),'d',2)::integer < 2 or split_part(lower(v_token),'d',2)::integer > 1000 then v_blockers := v_blockers || jsonb_build_array('roll_expression_dice_bounds_invalid'); end if;
    end loop;
  end if;
  v_dc := p_contract->'dc';
  if v_dc is null or jsonb_typeof(v_dc) <> 'object' then v_blockers := v_blockers || jsonb_build_array('dc_must_be_object');
  else
    v_dc_mode := v_dc->>'mode';
    if v_dc_mode = 'fixed' then
      for v_key in select jsonb_object_keys(v_dc) loop if v_key not in ('mode','value') then v_blockers := v_blockers || jsonb_build_array('dc_unknown_field:' || v_key); end if; end loop;
      if coalesce(v_dc->>'value','') !~ '^-?[0-9]{1,4}$' or abs(coalesce(nullif(v_dc->>'value','')::integer,0)) > 1000 then v_blockers := v_blockers || jsonb_build_array('dc_fixed_value_invalid'); end if;
    elsif v_dc_mode = 'parameter' then
      for v_key in select jsonb_object_keys(v_dc) loop if v_key not in ('mode','parameter_key') then v_blockers := v_blockers || jsonb_build_array('dc_unknown_field:' || v_key); end if; end loop;
      if coalesce(v_dc->>'parameter_key','') !~ '^[a-z][a-z0-9_]{1,63}$' then v_blockers := v_blockers || jsonb_build_array('dc_parameter_key_invalid'); end if;
    else v_blockers := v_blockers || jsonb_build_array('dc_mode_invalid'); end if;
  end if;
  v_mods := p_contract->'modifier_sources';
  if v_mods is null or jsonb_typeof(v_mods) <> 'array' then
    v_blockers := v_blockers || jsonb_build_array('modifier_sources_must_be_array');
  elsif jsonb_array_length(v_mods) > 8 then
    v_blockers := v_blockers || jsonb_build_array('modifier_sources_max_8');
  else
    for v_mod in select value from jsonb_array_elements(v_mods) loop
      if jsonb_typeof(v_mod) <> 'object' then v_blockers := v_blockers || jsonb_build_array('modifier_source_entry_must_be_object'); continue; end if;
      for v_key in select jsonb_object_keys(v_mod) loop if v_key not in ('source','required') then v_blockers := v_blockers || jsonb_build_array('modifier_source_unknown_field:' || v_key); end if; end loop;
      v_source := v_mod->>'source';
      if coalesce(v_source,'') not in ('proficiency','condition','environment') then v_blockers := v_blockers || jsonb_build_array('modifier_source_invalid');
      elsif v_source = any(v_seen) then v_blockers := v_blockers || jsonb_build_array('modifier_source_duplicate:' || v_source);
      else v_seen := array_append(v_seen,v_source); end if;
      if jsonb_typeof(v_mod->'required') is distinct from 'boolean' then v_blockers := v_blockers || jsonb_build_array('modifier_source_required_flag_must_be_boolean'); end if;
    end loop;
  end if;
  foreach v_key in array array['on_success','on_failure'] loop
    v_effects := p_contract->v_key;
    if v_effects is not null then
      if jsonb_typeof(v_effects) <> 'array' then v_blockers := v_blockers || jsonb_build_array(v_key || '_must_be_array');
      elsif jsonb_array_length(v_effects) > 20 then v_blockers := v_blockers || jsonb_build_array(v_key || '_max_20');
      else
        for v_effect in select value from jsonb_array_elements(v_effects) loop
          if jsonb_typeof(v_effect) is distinct from 'string' or (v_effect #>> '{}') !~ '^[a-z][a-z0-9_]{1,63}$' then v_blockers := v_blockers || jsonb_build_array(v_key || '_effect_key_invalid'); end if;
        end loop;
      end if;
    end if;
  end loop;
  return jsonb_build_object('valid',jsonb_array_length(v_blockers)=0,'ready_for_execution',false,'preview_only',true,'normalized_contract',p_contract,'blockers',v_blockers,'expression_validation','bounded_lexical_validation_only','modifier_values','not accepted; server-side trusted bindings required','note','Validation only. No dice are rolled, DC is not resolved, modifiers are not loaded, resources are not consumed, and effects are not applied.');
end;
$function$;
revoke all on function private.ir_validate_check_dsl(jsonb) from public, anon, authenticated;
