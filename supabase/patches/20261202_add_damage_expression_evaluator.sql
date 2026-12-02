-- INFINITE REALM: bounded server-side damage expression evaluator v1
-- Uses cryptographic server-side random bytes. No client dice results are accepted.
create or replace function private.ir_evaluate_damage_expression(
  p_expression text,
  p_attributes jsonb
)
returns jsonb
language plpgsql
volatile
security invoker
set search_path = ''
as $$
declare
  v_expr text;
  v_matches text[];
  v_token text;
  v_tokens text[] := array[]::text[];
  v_ops text[] := array[]::text[];
  v_values numeric[] := array[]::numeric[];
  v_rpn text[] := array[]::text[];
  v_rolls jsonb := '[]'::jsonb;
  v_token_count integer := 0;
  v_dice_count integer := 0;
  v_i integer;
  v_j integer;
  v_top text;
  v_expected text;
  v_attr text;
  v_attr_value numeric;
  v_bytes bytea;
  v_roll integer;
  v_count integer;
  v_sides integer;
  v_left numeric;
  v_right numeric;
  v_result numeric;
  v_precedence integer;
  v_top_precedence integer;
begin
  if p_expression is null or length(p_expression) < 1 or length(p_expression) > 256 then raise exception 'expression length must be 1..256'; end if;
  if p_attributes is null or jsonb_typeof(p_attributes) <> 'object' then raise exception 'attributes must be a JSON object'; end if;
  v_expr := regexp_replace(p_expression, '\\s+', '', 'g');
  for v_matches in select regexp_matches(v_expr, '([0-9]+[dD][0-9]+|[0-9]+([.][0-9]+)?|[A-Za-z_][A-Za-z0-9_]*|[()+*/-])', 'g') loop
    v_token := v_matches[1];
    v_tokens := array_append(v_tokens, v_token);
    v_token_count := v_token_count + 1;
    if v_token_count > 64 then raise exception 'expression token limit exceeded'; end if;
  end loop;
  v_expected := array_to_string(v_tokens, '');
  if v_expected <> v_expr or v_token_count = 0 then raise exception 'expression contains unsupported characters or syntax'; end if;

  for v_i in 1..v_token_count loop
    v_token := v_tokens[v_i];
    if v_token ~ '^[0-9]+([.][0-9]+)?$' or v_token ~ '^[0-9]+[dD][0-9]+$' or v_token ~ '^[A-Za-z_][A-Za-z0-9_]*$' then
      v_rpn := array_append(v_rpn, v_token);
    elsif v_token = '(' then
      v_ops := array_append(v_ops, v_token);
    elsif v_token = ')' then
      while coalesce(array_length(v_ops,1),0) > 0 loop
        v_top := v_ops[array_upper(v_ops,1)];
        exit when v_top = '(';
        v_rpn := array_append(v_rpn, v_top);
        v_ops := v_ops[1:array_upper(v_ops,1)-1];
      end loop;
      if coalesce(array_length(v_ops,1),0) = 0 then raise exception 'unmatched closing parenthesis'; end if;
      v_ops := v_ops[1:array_upper(v_ops,1)-1];
    else
      v_precedence := case when v_token in ('*','/') then 2 else 1 end;
      while coalesce(array_length(v_ops,1),0) > 0 loop
        v_top := v_ops[array_upper(v_ops,1)];
        exit when v_top = '(';
        v_top_precedence := case when v_top in ('*','/') then 2 else 1 end;
        exit when v_top_precedence < v_precedence;
        v_rpn := array_append(v_rpn, v_top);
        v_ops := v_ops[1:array_upper(v_ops,1)-1];
      end loop;
      v_ops := array_append(v_ops, v_token);
    end if;
  end loop;
  while coalesce(array_length(v_ops,1),0) > 0 loop
    v_top := v_ops[array_upper(v_ops,1)];
    if v_top = '(' then raise exception 'unmatched opening parenthesis'; end if;
    v_rpn := array_append(v_rpn, v_top);
    v_ops := v_ops[1:array_upper(v_ops,1)-1];
  end loop;

  foreach v_token in array v_rpn loop
    if v_token ~ '^[0-9]+([.][0-9]+)?$' then
      v_values := array_append(v_values, v_token::numeric);
    elsif v_token ~ '^[0-9]+[dD][0-9]+$' then
      v_count := split_part(lower(v_token),'d',1)::integer;
      v_sides := split_part(lower(v_token),'d',2)::integer;
      if v_count < 1 or v_count > 20 or v_sides < 2 or v_sides > 1000 then raise exception 'dice limits: count 1..20, sides 2..1000'; end if;
      v_result := 0;
      for v_j in 1..v_count loop
        v_bytes := extensions.gen_random_bytes(4);
        v_roll := (get_byte(v_bytes,0)::bigint * 16777216 + get_byte(v_bytes,1)::bigint * 65536 + get_byte(v_bytes,2)::bigint * 256 + get_byte(v_bytes,3)::bigint) % v_sides + 1;
        v_result := v_result + v_roll;
        v_rolls := v_rolls || jsonb_build_array(jsonb_build_object('dice',v_token,'roll',v_roll));
      end loop;
      v_dice_count := v_dice_count + v_count;
      if v_dice_count > 40 then raise exception 'total dice limit exceeded'; end if;
      v_values := array_append(v_values, v_result);
    elsif v_token ~ '^[A-Za-z_][A-Za-z0-9_]*$' then
      v_attr := lower(v_token);
      if v_attr not in ('str','dex','con','int','wis','cha','wil','luk') then raise exception 'unsupported attribute: %',v_token; end if;
      if coalesce(p_attributes->>v_attr,'') !~ '^-?[0-9]+([.][0-9]+)?$' then raise exception 'missing or invalid attribute: %',v_attr; end if;
      v_attr_value := (p_attributes->>v_attr)::numeric;
      if abs(v_attr_value) > 1000000 then raise exception 'attribute value out of range'; end if;
      v_values := array_append(v_values, v_attr_value);
    else
      if coalesce(array_length(v_values,1),0) < 2 then raise exception 'malformed expression'; end if;
      v_right := v_values[array_upper(v_values,1)];
      v_values := v_values[1:array_upper(v_values,1)-1];
      v_left := v_values[array_upper(v_values,1)];
      v_values := v_values[1:array_upper(v_values,1)-1];
      if v_token = '+' then v_result := v_left + v_right;
      elsif v_token = '-' then v_result := v_left - v_right;
      elsif v_token = '*' then v_result := v_left * v_right;
      elsif v_token = '/' then if v_right = 0 then raise exception 'division by zero'; end if; v_result := v_left / v_right;
      else raise exception 'unsupported operator'; end if;
      if abs(v_result) > 1000000000 then raise exception 'expression result out of range'; end if;
      v_values := array_append(v_values, v_result);
    end if;
  end loop;
  if coalesce(array_length(v_values,1),0) <> 1 then raise exception 'malformed expression: expected one result'; end if;
  return jsonb_build_object('result',v_values[1],'rolls',v_rolls,'dice_count',v_dice_count,'expression',p_expression,'resolver_version','damage_expr_v1');
end;
$$;
revoke all on function private.ir_evaluate_damage_expression(text,jsonb) from public, anon, authenticated;

-- Fixed tests
do $$
declare v jsonb; v_rejected boolean;
begin
  v := private.ir_evaluate_damage_expression('INT * 4 + 5d10', '{"int":10}'::jsonb);
  if (v->>'result')::numeric < 45 or (v->>'result')::numeric > 90 or (v->>'dice_count')::int <> 5 then raise exception 'dice fixture out of range: %',v; end if;
  v := private.ir_evaluate_damage_expression('(STR + 2) * 3', '{"str":8}'::jsonb);
  if (v->>'result')::numeric <> 30 then raise exception 'arithmetic fixture failed: %',v; end if;
  v_rejected := false;
  begin perform private.ir_evaluate_damage_expression('INT; DROP TABLE characters', '{"int":10}'::jsonb); exception when others then v_rejected := true; end;
  if not v_rejected then raise exception 'injection fixture unexpectedly passed'; end if;
  v_rejected := false;
  begin perform private.ir_evaluate_damage_expression('INT / 0', '{"int":10}'::jsonb); exception when others then v_rejected := true; end;
  if not v_rejected then raise exception 'division-by-zero fixture unexpectedly passed'; end if;
end $$;
