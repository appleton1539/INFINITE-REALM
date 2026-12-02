-- Water Lock (SPELL-WAT-002): define a fixed 5-meter casting range.
-- User decision: option A. No line-of-sight rule is inferred by this decision.
-- Specification only; interrupt_definition remains unresolved and execution stays disabled.

update public.combat_effect_specs
set mechanics = jsonb_set(
  jsonb_set(
    mechanics,
    '{cast_range}',
    jsonb_build_object(
      'range_type', 'fixed_distance',
      'distance_meters', 5,
      'measurement', 'maximum_distance_between_caster_and_target'
    ),
    true
  ),
  '{missing_fields}',
  coalesce(
    (
      select jsonb_agg(value)
      from jsonb_array_elements_text(mechanics->'missing_fields') as value
      where value <> 'cast_range'
    ),
    '[]'::jsonb
  ),
  true
),
updated_at = now(),
rule_version = rule_version + 1
where source_id = 'SPELL-WAT-002'
  and implementation_status = 'needs_specification'
  and coalesce(mechanics->'missing_fields', '[]'::jsonb) ? 'cast_range';
