-- INFINITE REALM: secure dice/formula runtime and preview integration
-- Applied to project rblbxkupztphkehhzojr on 2026-12-02.
-- Reapply with the database SQL editor in dependency order.

CREATE OR REPLACE FUNCTION private.ir_evaluate_damage_expression(p_expression text, p_attributes jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_rest text := coalesce(p_expression,'');
  v_match text[];
  v_token text;
  v_postfix text[] := array[]::text[];
  v_ops text[] := array[]::text[];
  v_values numeric[] := array[]::numeric[];
  v_rolls jsonb := '[]'::jsonb;
  v_roll_group jsonb;
  v_ws integer;
  v_tokens integer := 0;
  v_depth integer := 0;
  v_expect_operand boolean := true;
  v_precedence integer;
  v_top_precedence integer;
  v_count integer;
  v_sides integer;
  v_i integer;
  v_attr text;
  v_attr_value numeric;
  v_left numeric;
  v_right numeric;
  v_result numeric;
  v_bytes bytea;
  v_u bigint;
  v_limit numeric;
  v_roll integer;
  v_total_dice integer := 0;
begin
  if p_expression is null or length(p_expression) not between 1 and 256 then
    raise exception 'expression length must be 1..256';
  end if;
  if p_attributes is null or jsonb_typeof(p_attributes) <> 'object' then
    raise exception 'attributes must be a JSON object';
  end if;

  -- Lexer and shunting-yard parser. Only explicit arithmetic tokens are accepted.
  while length(v_rest) > 0 loop
    if v_rest ~ '^\s+$' then v_rest := ''; exit; end if;
    v_ws := length(v_rest)-length(ltrim(v_rest));
    v_match := regexp_match(v_rest, '^\s*([0-9]+[dD][0-9]+|[0-9]+([.][0-9]+)?|[A-Za-z_][A-Za-z0-9_]*|[()+*/-])');
    if v_match is null then raise exception 'expression contains unsupported characters'; end if;
    v_token := v_match[1];
    v_rest := substring(v_rest from v_ws+length(v_token)+1);
    v_tokens := v_tokens+1;
    if v_tokens>128 then raise exception 'expression token limit exceeded'; end if;

    if v_token ~* '^[0-9]+[dD][0-9]+$' or v_token ~ '^[0-9]+([.][0-9]+)?$'
       or upper(v_token) in ('STR','DEX','CON','INT','WIS','CHA','WIL','LUK') then
      if not v_expect_operand then raise exception 'missing operator between operands'; end if;
      if v_token ~* '^[0-9]+[dD][0-9]+$' then
        v_count := split_part(lower(v_token),'d',1)::integer;
        v_sides := split_part(lower(v_token),'d',2)::integer;
        if v_count<1 or v_count>20 or v_sides<2 or v_sides>1000 then raise exception 'dice limits: count 1..20, sides 2..1000'; end if;
      end if;
      v_postfix := array_append(v_postfix,lower(v_token));
      v_expect_operand := false;
    elsif v_token='(' then
      if not v_expect_operand then raise exception 'implicit multiplication is not supported'; end if;
      v_ops := array_append(v_ops,'(');
      v_depth := v_depth+1;
      if v_depth>16 then raise exception 'parenthesis depth limit exceeded'; end if;
    elsif v_token=')' then
      if v_expect_operand then raise exception 'missing operand before closing parenthesis'; end if;
      while coalesce(array_length(v_ops,1),0)>0 and v_ops[array_upper(v_ops,1)]<>'(' loop
        v_postfix := array_append(v_postfix,v_ops[array_upper(v_ops,1)]);
        v_ops := v_ops[1:array_upper(v_ops,1)-1];
      end loop;
      if coalesce(array_length(v_ops,1),0)=0 then raise exception 'unmatched closing parenthesis'; end if;
      v_ops := v_ops[1:array_upper(v_ops,1)-1];
      v_depth := v_depth-1;
      v_expect_operand := false;
    elsif v_token in ('+','-','*','/') then
      if v_expect_operand then
        if v_token='+' then continue;
        elsif v_token='-' then v_token:='u-';
        else raise exception 'operator cannot appear here'; end if;
      end if;
      v_precedence := case when v_token='u-' then 3 when v_token in ('*','/') then 2 else 1 end;
      while coalesce(array_length(v_ops,1),0)>0 and v_ops[array_upper(v_ops,1)]<>'(' loop
        v_top_precedence := case when v_ops[array_upper(v_ops,1)]='u-' then 3 when v_ops[array_upper(v_ops,1)] in ('*','/') then 2 else 1 end;
        if v_top_precedence>v_precedence or (v_top_precedence=v_precedence and v_token<>'u-') then
          v_postfix:=array_append(v_postfix,v_ops[array_upper(v_ops,1)]);
          v_ops:=v_ops[1:array_upper(v_ops,1)-1];
        else exit; end if;
      end loop;
      v_ops:=array_append(v_ops,v_token);
      v_expect_operand:=true;
    else
      raise exception 'unsupported identifier: %',v_token;
    end if;
  end loop;

  if v_expect_operand or v_depth<>0 then raise exception 'incomplete expression or unmatched parenthesis'; end if;
  while coalesce(array_length(v_ops,1),0)>0 loop
    if v_ops[array_upper(v_ops,1)]='(' then raise exception 'unmatched opening parenthesis'; end if;
    v_postfix:=array_append(v_postfix,v_ops[array_upper(v_ops,1)]);
    v_ops:=v_ops[1:array_upper(v_ops,1)-1];
  end loop;

  foreach v_token in array v_postfix loop
    if v_token ~ '^[0-9]+([.][0-9]+)?$' then
      v_values:=array_append(v_values,v_token::numeric);
    elsif v_token ~ '^[0-9]+d[0-9]+$' then
      v_count:=split_part(v_token,'d',1)::integer;
      v_sides:=split_part(v_token,'d',2)::integer;
      v_total_dice:=v_total_dice+v_count;
      if v_total_dice>50 then raise exception 'total dice limit exceeded (50)'; end if;
      v_roll_group:='[]'::jsonb;
      v_result:=0;
      v_limit:=floor(4294967296::numeric/v_sides)*v_sides;
      for v_i in 1..v_count loop
        loop
          v_bytes:=extensions.gen_random_bytes(4);
          v_u:=get_byte(v_bytes,0)::bigint*16777216
             +get_byte(v_bytes,1)::bigint*65536
             +get_byte(v_bytes,2)::bigint*256
             +get_byte(v_bytes,3)::bigint;
          exit when v_u::numeric<v_limit;
        end loop;
        v_roll:=(v_u % v_sides)+1;
        v_result:=v_result+v_roll;
        v_roll_group:=v_roll_group||jsonb_build_array(v_roll);
      end loop;
      v_rolls:=v_rolls||jsonb_build_array(jsonb_build_object('dice',v_token,'rolls',v_roll_group,'total',v_result));
      v_values:=array_append(v_values,v_result);
    elsif upper(v_token) in ('STR','DEX','CON','INT','WIS','CHA','WIL','LUK') then
      v_attr:=lower(v_token);
      if jsonb_typeof(p_attributes->v_attr)='object' then
        v_attr_value:=nullif(p_attributes->v_attr->>'value','')::numeric;
      else
        v_attr_value:=nullif(p_attributes->>v_attr,'')::numeric;
      end if;
      if v_attr_value is null or abs(v_attr_value)>1000000 then raise exception 'missing or invalid attribute: %',v_attr; end if;
      v_values:=array_append(v_values,v_attr_value);
    elsif v_token='u-' then
      if coalesce(array_length(v_values,1),0)<1 then raise exception 'malformed unary expression'; end if;
      v_values[array_upper(v_values,1)]:=-v_values[array_upper(v_values,1)];
    elsif v_token in ('+','-','*','/') then
      if coalesce(array_length(v_values,1),0)<2 then raise exception 'malformed binary expression'; end if;
      v_right:=v_values[array_upper(v_values,1)];
      v_values:=v_values[1:array_upper(v_values,1)-1];
      v_left:=v_values[array_upper(v_values,1)];
      v_values:=v_values[1:array_upper(v_values,1)-1];
      if v_token='+' then v_result:=v_left+v_right;
      elsif v_token='-' then v_result:=v_left-v_right;
      elsif v_token='*' then v_result:=v_left*v_right;
      else
        if v_right=0 then raise exception 'division by zero'; end if;
        v_result:=v_left/v_right;
      end if;
      if abs(v_result)>1000000 then raise exception 'expression result out of range'; end if;
      v_values:=array_append(v_values,v_result);
    else raise exception 'internal parser token error'; end if;
    if coalesce(array_length(v_values,1),0)>128 then raise exception 'evaluation stack limit exceeded'; end if;
  end loop;

  if coalesce(array_length(v_values,1),0)<>1 then raise exception 'malformed expression: expected one result'; end if;
  v_result:=v_values[1];
  if abs(v_result)>1000000 then raise exception 'expression result out of range'; end if;
  return jsonb_build_object(
    'result',v_result,'rolls',v_rolls,'dice_count',v_total_dice,
    'expression',p_expression,'postfix',to_jsonb(v_postfix),
    'resolver_version','damage_expr_v1.1','rng','server_side_pgcrypto_rejection_sampling',
    'rounding','unresolved'
  );
end;
$function$;

CREATE OR REPLACE FUNCTION private.ir_preview_spell_damage_runtime(p_spell_spec_snapshot jsonb, p_target_character_data jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_contract jsonb;
  v_validation jsonb;
  v_component jsonb;
  v_amount jsonb;
  v_mode text;
  v_raw numeric;
  v_percentage jsonb;
  v_expression_result jsonb;
  v_typed jsonb;
  v_results jsonb := '[]'::jsonb;
  v_blockers jsonb := '[]'::jsonb;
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
    v_percentage := null;
    v_expression_result := null;

    if v_mode='fixed' then
      v_raw := (v_amount->>'value')::numeric;
    elsif v_mode='percentage' then
      v_percentage := private.ir_resolve_percentage_damage(
        p_target_character_data,v_amount->>'basis_key',(v_amount->>'percentage')::numeric
      );
      v_raw := (v_percentage->>'raw_damage')::numeric;
    elsif v_mode in ('dice','attribute_formula') then
      v_expression_result := private.ir_evaluate_damage_expression(
        v_amount->>'expression',coalesce(p_target_character_data->'attributes','{}'::jsonb)
      );
      v_raw := (v_expression_result->>'result')::numeric;
      if v_raw<0 then
        v_blockers:=v_blockers||jsonb_build_array(jsonb_build_object(
          'component_key',v_key,'reason','negative_damage_result_not_supported'
        ));
        v_results:=v_results||jsonb_build_array(jsonb_build_object(
          'component_key',v_key,'origin',v_origin,'effect_key',v_effect_key,
          'damage_class',v_class,'damage_element',v_element,
          'amount_mode',v_mode,'expression_runtime',v_expression_result,'resolved',false
        ));
        continue;
      end if;
    else
      v_blockers:=v_blockers||jsonb_build_array(jsonb_build_object(
        'component_key',v_key,'reason','unsupported_amount_mode'
      ));
      v_results:=v_results||jsonb_build_array(jsonb_build_object(
        'component_key',v_key,'origin',v_origin,'effect_key',v_effect_key,
        'damage_class',v_class,'damage_element',v_element,'amount_mode',v_mode,'resolved',false
      ));
      continue;
    end if;

    v_typed:=private.ir_calculate_typed_damage(p_target_character_data,v_class,v_element,v_raw,0);
    v_results:=v_results||jsonb_build_array(jsonb_build_object(
      'component_key',v_key,'origin',v_origin,'effect_key',v_effect_key,
      'damage_class',v_class,'damage_element',v_element,'amount_mode',v_mode,
      'percentage_basis',v_percentage,'expression_runtime',v_expression_result,
      'raw_damage',v_raw,'typed_damage_preview',v_typed,'resolved',true,
      'note','Preview only; armor source aggregation, shield/HP application, rounding, damage events and effect scheduling are not executed.'
    ));
  end loop;

  return jsonb_build_object(
    'preview_only',true,'ready_for_execution',false,'contract_valid',true,
    'component_count',jsonb_array_length(coalesce(v_validation->'components','[]'::jsonb)),
    'resolved_preview_count',(select count(*) from jsonb_array_elements(v_results) x where coalesce((x->>'resolved')::boolean,false)),
    'blockers',v_blockers,'components',v_results,
    'global_blockers',jsonb_build_array(
      'preview_function_never_authorizes_execution',
      'armor_aggregation_not_connected',
      'rounding_rule_unresolved',
      'trusted_cast_target_runtime_persistence_not_implemented',
      'damage_application_not_performed',
      'luck_interference_not_integrated'
    )
  );
end;
$function$;

revoke all on function private.ir_evaluate_damage_expression(text,jsonb) from public, anon, authenticated;
revoke all on function private.ir_preview_spell_damage_runtime(jsonb,jsonb) from public, anon, authenticated;
