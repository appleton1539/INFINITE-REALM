-- Water Lock (SPELL-WAT-002): prohibit reapplying an active bind to the same target.
-- User decision: option A. No stacking and no duration refresh.
-- This is a source-specification update only; MP/AP handling on rejected recasts remains unspecified.

update public.combat_effect_specs
set mechanics = jsonb_set(
  jsonb_set(
    mechanics,
    '{reapplication}',
    '{
      "policy": "reject_if_target_already_has_active_water_lock_bind",
      "scope": "active_BIND_from_source_id_SPELL-WAT-002_on_same_target",
      "on_reapplication_attempt": "do_not_apply_a_second_bind_or_refresh_the_existing_bind",
      "stacking": "not_allowed",
      "duration_refresh": "not_allowed",
      "cost_and_action_point_handling": "unspecified_and_not_changed_by_this_rule"
    }'::jsonb,
    true
  ),
  '{missing_fields}',
  coalesce(
    (
      select jsonb_agg(value)
      from jsonb_array_elements_text(mechanics->'missing_fields') as value
      where value <> 'whether_bind_can_be_reapplied'
    ),
    '[]'::jsonb
  ),
  true
),
updated_at = now(),
rule_version = rule_version + 1
where source_id = 'SPELL-WAT-002'
  and implementation_status = 'needs_specification';
