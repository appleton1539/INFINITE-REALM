-- 2026-12-02: record the adjudicated ice-seal accumulation rule for SPELL-ICE-007.
-- Live data was updated and verified separately. This patch records the DML
-- needed to reproduce the source-spec change in another database.

begin;

update public.combat_effect_specs
set mechanics = jsonb_set(
  jsonb_set(
    jsonb_set(
      jsonb_set(mechanics,
        '{effect_components,0,trigger}',
        '"each_round_CON_resistance_result"'::jsonb, true),
      '{effect_components,0,effect_key}',
      '"freezing"'::jsonb, true),
    '{effect_components,0,ice_seal_accumulation}',
    '{"key":"ice_seal","on_failed_CON_resistance":{"add_stacks":1},"threshold":3,"at_threshold_apply_effect":"freezing","on_success":"no_ice_seal_accumulation_this_round"}'::jsonb,
    true),
  '{missing_fields}',
  '["fire_spell_stack_removal_scope","CON_resistance_formula_and_DC"]'::jsonb,
  true
) || jsonb_build_object(
  'ice_seal_rule',
  jsonb_build_object(
    'accumulation_key','ice_seal',
    'failed_CON_resistance_adds_stacks',1,
    'full_freezing_threshold',3,
    'threshold_effect_key','freezing',
    'success_adds_no_stack',true
  ),
  'execution_allowed',false
),
implementation_status='needs_specification',
rule_version=rule_version+1,
updated_at=now()
where source_kind='spell' and source_id='SPELL-ICE-007';

commit;
