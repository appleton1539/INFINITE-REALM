-- Water Lock (SPELL-WAT-002): define interruption by specific control effects.
-- User decision: option C. Damage alone and unspecified effects do not interrupt.
-- Specification only; do not enable execution or infer runtime support for these effect keys.

update public.combat_effect_specs
set mechanics = jsonb_set(
  jsonb_set(
    mechanics,
    '{interrupt_definition}',
    jsonb_build_object(
      'policy', 'only_specific_control_effects_interrupt_water_lock_casting',
      'trigger', 'caster_is_affected_by_a_qualifying_control_effect_while_water_lock_casting_is_in_progress',
      'qualifying_effect_keys', jsonb_build_array('stun', 'silence', 'bind'),
      'qualifying_effect_type', 'control',
      'damage_alone_interrupts', false,
      'other_nonlisted_effects_interrupt', false,
      'scope', 'water_lock_casting_only'
    ),
    true
  ),
  '{missing_fields}',
  coalesce(
    (
      select jsonb_agg(value)
      from jsonb_array_elements_text(mechanics->'missing_fields') as value
      where value <> 'interrupt_definition'
    ),
    '[]'::jsonb
  ),
  true
),
updated_at = now(),
rule_version = rule_version + 1
where source_id = 'SPELL-WAT-002'
  and implementation_status = 'needs_specification'
  and coalesce(mechanics->'missing_fields', '[]'::jsonb) ? 'interrupt_definition'
  and coalesce(mechanics->>'execution_allowed', 'false') = 'false';
