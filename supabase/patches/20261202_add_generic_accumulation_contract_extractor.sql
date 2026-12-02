-- Generic, read-only accumulation contract extractor.
-- It normalizes source-skill mechanics without accepting client-supplied
-- thresholds, stack counts, resistance rolls, or effect parameters.
-- A contract with missing resistance runtime is explicitly not executable.

create or replace function private.ir_extract_accumulation_contract(p_mechanics jsonb)
returns jsonb
language plpgsql
immutable
security invoker
set search_path = ''
as $function$
declare
  v_rule jsonb;
  v_component jsonb;
  v_acc jsonb;
  v_key text;
  v_threshold_effect text;
  v_attribute text;
  v_add integer;
  v_threshold integer;
  v_success_no_stack boolean;
  v_missing jsonb := '[]'::jsonb;
  v_dc jsonb;
  v_formula text;
begin
  if p_mechanics is null or jsonb_typeof(p_mechanics) <> 'object' then
    raise exception '技能 mechanics 必須是 JSON 物件。';
  end if;

  v_rule := coalesce(p_mechanics->'accumulation_rule',p_mechanics->'ice_seal_rule');
  if jsonb_typeof(v_rule) is distinct from 'object' then
    select e.value into v_component
    from jsonb_array_elements(coalesce(p_mechanics->'effect_components','[]'::jsonb)) e(value)
    where jsonb_typeof(e.value->'accumulation')='object'
       or jsonb_typeof(e.value->'ice_seal_accumulation')='object'
    limit 1;
    if v_component is null then
      raise exception '來源技能未定義可辨識的累積規則。';
    end if;
    v_acc := coalesce(v_component->'accumulation',v_component->'ice_seal_accumulation');
    v_key := v_acc->>'key';
    v_threshold := nullif(v_acc->>'threshold','')::integer;
    v_threshold_effect := coalesce(v_acc->>'at_threshold_apply_effect',v_acc->>'threshold_effect_key');
    v_add := coalesce(nullif(v_acc#>>'{on_failed_resistance,add_stacks}','')::integer,
                      nullif(v_acc#>>'{on_failed_CON_resistance,add_stacks}','')::integer);
    v_success_no_stack := coalesce(
      v_acc->>'on_success' in ('no_accumulation','no_stack'),
      (v_acc->>'success_adds_no_stack')::boolean,
      (v_acc#>>'{on_success,add_stacks}')='0',
      false
    );
    v_attribute := coalesce(v_acc->>'resistance_attribute',v_component->>'resistance_attribute');
    v_dc := coalesce(v_acc->'resistance_dc',v_component#>'{runtime,resistance_dc}');
    v_formula := coalesce(v_acc->>'resistance_formula',v_component#>>'{runtime,resistance_formula}');
  else
    v_key := coalesce(v_rule->>'accumulation_key',v_rule->>'key');
    v_threshold := coalesce(nullif(v_rule->>'threshold','')::integer,
                             nullif(v_rule->>'full_freezing_threshold','')::integer);
    v_threshold_effect := coalesce(v_rule->>'threshold_effect_key',v_rule->>'at_threshold_apply_effect');
    v_add := coalesce(nullif(v_rule->>'failed_resistance_adds_stacks','')::integer,
                      nullif(v_rule->>'failed_CON_resistance_adds_stacks','')::integer,
                      nullif(v_rule#>>'{on_failed_resistance,add_stacks}','')::integer,
                      nullif(v_rule#>>'{on_failed_CON_resistance,add_stacks}','')::integer);
    v_success_no_stack := coalesce((v_rule->>'success_adds_no_stack')::boolean,
                                   (v_rule->>'on_success')='no_accumulation',
                                   false);
    select e.value into v_component
    from jsonb_array_elements(coalesce(p_mechanics->'effect_components','[]'::jsonb)) e(value)
    where e.value ? 'ice_seal_accumulation'
       or e.value ? 'accumulation'
    limit 1;
    v_acc := coalesce(v_component->'accumulation',v_component->'ice_seal_accumulation','{}'::jsonb);
    v_attribute := coalesce(v_rule->>'resistance_attribute',v_acc->>'resistance_attribute',
                            v_component->>'resistance_attribute');
    v_dc := coalesce(v_rule->'resistance_dc',v_acc->'resistance_dc',v_component#>'{runtime,resistance_dc}');
    v_formula := coalesce(v_rule->>'resistance_formula',v_acc->>'resistance_formula',
                          v_component#>>'{runtime,resistance_formula}');
  end if;

  if coalesce(v_key,'') !~ '^[a-z][a-z0-9_]{1,63}$' then
    raise exception '累積規則缺少合法 key。';
  end if;
  if v_threshold is null or v_threshold < 1 or v_threshold > 1000 then
    raise exception '累積規則缺少有效 threshold。';
  end if;
  if coalesce(v_add,0) < 1 or v_add > 100 then
    raise exception '累積規則缺少有效失敗累積量。';
  end if;
  if coalesce(v_threshold_effect,'') = '' then
    raise exception '累積規則缺少門檻觸發效果。';
  end if;

  if coalesce(v_attribute,'') = '' then
    v_missing := v_missing || jsonb_build_array('resistance_attribute');
  end if;
  if jsonb_typeof(v_dc) is distinct from 'number' then
    v_missing := v_missing || jsonb_build_array('resistance_dc');
  end if;
  if coalesce(v_formula,'') = '' then
    v_missing := v_missing || jsonb_build_array('resistance_formula');
  end if;
  if not v_success_no_stack then
    v_missing := v_missing || jsonb_build_array('success_no_accumulation_rule');
  end if;

  return jsonb_build_object(
    'contract_version',1,
    'accumulation_key',v_key,
    'threshold',v_threshold,
    'threshold_effect_key',v_threshold_effect,
    'add_stacks_on_failed_resistance',v_add,
    'success_adds_no_stack',v_success_no_stack,
    'resistance_attribute',v_attribute,
    'resistance_dc',v_dc,
    'resistance_formula',v_formula,
    'missing_runtime_fields',v_missing,
    'ready_for_execution',jsonb_array_length(v_missing)=0
  );
end;
$function$;

revoke all on function private.ir_extract_accumulation_contract(jsonb) from public, anon, authenticated;
