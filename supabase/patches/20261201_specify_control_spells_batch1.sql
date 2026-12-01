-- 2026-12-01: source-specific control spell specifications.
-- This patch stores only explicit source mechanics. Missing fields remain
-- documented and execution_allowed stays false; no effect is executable.

update public.combat_effect_specs
set mechanics = case source_id
when 'SPELL-SHD-011' then '{"effect_type":"fear","mp_cost":16,"targeting":{"shape":"single_target","range":null},"resistance":{"attribute":"WIL","resolution":"unspecified_in_source"},"forced_behavior":{"priority":"move_away_from_caster","blocks":["none_specified"],"allows":["defend","act_against_other_targets"]},"duration":{"maximum_rounds":1,"retest_triggers":["after_receiving_damage"]},"stack_policy":"not_specified","execution_allowed":false,"missing_fields":["cast_range","resistance_resolution_method","whether_retest_success_ends_effect_immediately"]}'::jsonb
when 'SPELL-SHD-012' then '{"effect_type":"fear_aura","mp_cost":36,"area":{"shape":"radius","radius_m":8},"target_filter":{"include":"enemy_creatures_that_hear_the_howl","exclude":["allies","fear_immune"]},"resistance":{"attribute":"WIL","resolution":"unspecified_in_source"},"on_failure":{"apply_source_effect":"SPELL-SHD-011"},"duration_inherited_from":"SPELL-SHD-011","execution_allowed":false,"missing_fields":["resistance_resolution_method","how_hearing_is_validated","whether re-test_after_damage_is_inherited"]}'::jsonb
when 'SPELL-SHD-016' then '{"effect_type":"attribute_debuff","mp_cost":16,"targeting":{"shape":"single_target"},"resistance":{"attribute":"WIL","resolution":"unspecified_in_source"},"modifiers":[{"attribute":"STR","operation":"multiply","value":0.8},{"attribute":"DEX","operation":"multiply","value":0.9}],"duration":{"rounds":3},"stack_policy":"same_category_does_not_stack","boss_retest":{"timing":"end_of_each_round","attribute":"WIL"},"execution_allowed":false,"missing_fields":["resistance_resolution_method","cast_range","boss_retest_success_consequence","round_tick_boundary"]}'::jsonb
when 'SPELL-WAT-002' then '{"effect_type":"bind","mp_cost":6,"targeting":{"shape":"single_target"},"status_applied":["wet","bound"],"duration":{"rounds":1},"resistance":{"attribute":"STR","opposed_against":"caster.INT","success_consequence":"escape"},"blocked_actions":["movement","dodge"],"allowed_actions":["attack","spellcasting"],"conditional":{"if_target_already_wet":{"mp_cost_reduction":3,"max_discount_per_cast":1,"additional_effect":"interrupt"}},"ally_hit_bonus":{"value":0.30,"condition":"target_failed_dodge_due_to_bind","expires":"end_of_target_next_turn"},"execution_allowed":false,"missing_fields":["opposed_check_dice_and_modifier_formula","cast_range","interrupt_definition","whether_early_escape_uses_repeated_check_or_one_attempt","whether_bind_can_be_reapplied"]}'::jsonb
when 'SPELL-WAT-001' then '{"effect_type":"terrain_zone","mp_cost":6,"area":{"shape":"radius","radius_m":3},"terrain_tag":"mud","movement_speed_multiplier":0.6,"duration":{"maximum_rounds":5,"early_end":"caster_dismisses"},"exit_condition":{"remove_movement_penalty_when_target_leaves_area":true},"execution_allowed":false,"missing_fields":["zone_placement_and_legal_geometry","whether_reentry_reapplies_effect","round_tick_boundary"]}'::jsonb
when 'SPELL-ICE-004' then '{"effect_type":"ice_terrain_and_slow","mp_cost":4,"terrain_creation":{"surface":"water","maximum_area_m2":5},"wet_target_modifiers":{"movement_speed_multiplier":0.8,"dodge_modifier_multiplier":0.9,"duration_rounds":1},"synergy":{"with":"SPELL-WAT-002","bind_escape_difficulty_multiplier":1.3,"explicitly_not_damage":true},"mud_interaction":{"immobilize_rounds":1,"remove_mud_after_success":true},"execution_allowed":false,"missing_fields":["how wet status is identified","whether slow applies only to wet targets on ice or all wet targets","immobilize resistance and success condition","terrain duration and placement rules"]}'::jsonb
when 'SPELL-HOL-003' then '{"effect_type":"cleanse","mp_cost":16,"maximum_statuses_removed":2,"eligible_statuses":"removable_negative_statuses_only","excluded":["death","limb_loss","permanent_curse","EX_effect","concept_effect"],"action_cost":{"if_removing_control_status":"major_action"},"execution_allowed":false,"missing_fields":["authoritative_removable_status_catalog","selection_order_if_more_than_two_statuses","whether cleanse requires target consent or range","whether mixed control and non-control cleansing always costs major_action"]}'::jsonb
else mechanics end,
implementation_status='needs_specification',
ai_policy='STRICT: Use only mechanics stored in this record. Do not infer missing values, targets, durations, resistance checks, or side effects. If a required field is absent or implementation_status is not implemented, request GM adjudication and do not execute.',
rule_version=rule_version+1,
updated_at=now()
where source_kind='spell'
and source_id in ('SPELL-SHD-011','SPELL-SHD-012','SPELL-SHD-016','SPELL-WAT-002','SPELL-WAT-001','SPELL-ICE-004','SPELL-HOL-003');

-- Verification: every row must remain non-executable.
select source_id, implementation_status, mechanics->>'execution_allowed' as execution_allowed,
       jsonb_array_length(mechanics->'missing_fields') as missing_field_count
from public.combat_effect_specs
where source_id in ('SPELL-SHD-011','SPELL-SHD-012','SPELL-SHD-016','SPELL-WAT-002','SPELL-WAT-001','SPELL-ICE-004','SPELL-HOL-003')
order by source_id;
