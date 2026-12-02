-- Water Lock (SPELL-WAT-002): record approved repeated escape-attempt cadence.
-- User decision: option B, one STR-vs-caster-INT escape attempt before each attempted target action.
-- This updates source specification only; it does not enable execution or create runtime effects.

update public.combat_effect_specs
set mechanics = jsonb_set(
  jsonb_set(
    mechanics,
    '{escape_attempts}',
    '{
      "policy": "before_each_target_action",
      "attempt_frequency": "once_per_action_start",
      "check": "STR_vs_caster_INT",
      "on_success": "immediately_remove_this_water_lock_bind_and_its_source_scoped_wet_status",
      "on_failure": "bind_remains_active_and_the_attempted_action_continues_subject_to_blocked_action_rules",
      "action_scope": "each_action_the_bound_target_attempts_to_take",
      "implementation_note": "Repeated attempts are permitted before each subsequent action; exact opposed dice and modifier formula remain unspecified."
    }'::jsonb,
    true
  ),
  '{missing_fields}',
  coalesce(
    (
      select jsonb_agg(value)
      from jsonb_array_elements_text(mechanics->'missing_fields') as value
      where value <> 'whether_early_escape_uses_repeated_check_or_one_attempt'
    ),
    '[]'::jsonb
  ),
  true
),
updated_at = now(),
rule_version = rule_version + 1
where source_id = 'SPELL-WAT-002'
  and implementation_status = 'needs_specification';
