-- Water Lock (SPELL-WAT-002): define STR escape/resistance check using a fixed DC.
-- User decision: option B.
-- Target rolls one D20 + STR modifier against DC 10 + caster INT modifier.
-- Success is >= DC; failure is < DC. This updates source specification only.
-- Water Lock remains disabled until cast range and interrupt definition are specified.

update public.combat_effect_specs
set mechanics = jsonb_set(
  jsonb_set(
    jsonb_set(
      mechanics,
      '{resistance}',
      coalesce(mechanics->'resistance', '{}'::jsonb) || jsonb_build_object(
        'check_type', 'single_d20_vs_fixed_dc',
        'target_roll', 'D20 + target.STR_modifier',
        'difficulty_class', '10 + caster.INT_modifier',
        'success_condition', 'target_total_greater_than_or_equal_to_dc',
        'failure_condition', 'target_total_less_than_dc',
        'tie_handling', 'not_applicable_fixed_dc'
      ),
      true
    ),
    '{escape_attempts}',
    coalesce(mechanics->'escape_attempts', '{}'::jsonb) || jsonb_build_object(
      'check', 'D20_plus_target_STR_modifier_vs_fixed_DC',
      'check_type', 'single_d20_vs_fixed_dc',
      'target_roll', 'D20 + target.STR_modifier',
      'difficulty_class', '10 + caster.INT_modifier',
      'success_condition', 'target_total_greater_than_or_equal_to_dc',
      'failure_condition', 'target_total_less_than_dc',
      'implementation_note', 'Before each new target action, roll one server-side D20 plus target STR modifier against DC 10 plus caster INT modifier. Success immediately removes only this Water Lock bind and its source-scoped Wet; failure leaves the bind active and the attempted action proceeds subject to blocked-action restrictions. Maximum one attempt per action start.'
    ),
    true
  ),
  '{missing_fields}',
  coalesce(
    (
      select jsonb_agg(value)
      from jsonb_array_elements_text(mechanics->'missing_fields') as value
      where value <> 'opposed_check_dice_and_modifier_formula'
    ),
    '[]'::jsonb
  ),
  true
),
updated_at = now(),
rule_version = rule_version + 1
where source_id = 'SPELL-WAT-002'
  and implementation_status = 'needs_specification';
