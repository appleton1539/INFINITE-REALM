-- 2026-12-01: source-specific technique effect specifications.
-- These mechanics preserve explicit source details only. Unknown values are
-- listed in missing_fields; no record is executable.

update public.combat_effect_specs
set mechanics = case source_id
when 'BOW-005' then '{"effect_type":"armor_penetration_debuff","weapon_requirement":"bow","ammo_requirement":"suitable_arrow","effect":"reduce_part_of_target_armor_benefit","bypasses_defense":false,"execution_allowed":false,"missing_fields":["armor_reduction_amount_or_ratio","duration_or_single_attack_scope","whether_armor_reduction_applies_to_followup_attacks","armor_slot_or_global_armor_scope"]}'::jsonb
when 'KAT-003' then '{"effect_type":"movement_debuff","weapon_requirement":"blade","hit_location_required":"limb","modifies":"target_movement_ability","mitigated_by":["armor","target_size"],"execution_allowed":false,"missing_fields":["valid_limb_hit_locations","movement_penalty_value","duration","armor_and_size_mitigation_formula","resistance_or_save_rule"]}'::jsonb
when 'KAT-006' then '{"effect_type":"localized_armor_debuff","weapon_requirement":"blade","preparation_rounds":1,"targeting":{"shape":"single_target"},"trigger":"on_hit","effect":"reduce_local_protection","full_armor_negation":false,"execution_allowed":false,"missing_fields":["hit_location_selection","local_armor_reduction_amount","duration_or_scope","whether_protection_reduction_stacks","preparation_interruption_rule"]}'::jsonb
when 'MAR-002' then '{"effect_type":"off_balance_minor","weapon_requirement":"unarmed","targeting":{"trigger":"on_hit","body_region":"lower_body"},"possible_effects":["movement_impairment","stance_impairment"],"execution_allowed":false,"missing_fields":["which_of_movement_or_stance_is_affected","quantified_penalty","duration","resistance_rule","recovery_rule"]}'::jsonb
when 'MAR-004' then '{"effect_type":"throw_prone","weapon_requirement":"unarmed","precondition":"enter_grapple_range","resolution":"opposed_check","attributes_mentioned":["STR","DEX"],"success_effect":"target_is_thrown_down","damage_role":"secondary_limited_damage","execution_allowed":false,"missing_fields":["which_side_selects_STR_or_DEX","opposed_check_formula","target_size_or_mass_restrictions","prone_condition_definition","stand_up_cost_and_recovery","throw_distance_and_landing_rules"]}'::jsonb
when 'MAR-005' then '{"effect_type":"joint_grapple","weapon_requirement":"unarmed","precondition":"successful_grapple","target_restriction":"one_limb","escape_attributes":["STR","DEX"],"resolution":"opposed_check","execution_allowed":false,"missing_fields":["limb_action_restrictions","opposed_check_formula","escape_attempt_timing","duration_or_maintenance_cost","whether_grappler_must_keep_contact","limb_injury_or_damage_rule"]}'::jsonb
when 'SP-003' then '{"effect_type":"off_balance","weapon_requirement":"spear_or_staff","trigger":"on_hit","target_condition":"lighter_target","effect":"may_cause_loss_of_balance","execution_allowed":false,"missing_fields":["lighter_target_threshold","off_balance_condition_definition","resistance_rule","duration","consequence_of_losing_balance"]}'::jsonb
when 'SP-005' then '{"effect_type":"off_balance_brief","weapon_requirement":"spear_or_staff","trigger":"close_range_hit","effect":"brief_off_balance","damage_role":"low_damage_control","execution_allowed":false,"missing_fields":["duration","off_balance_condition_definition","resistance_rule","movement_and_action_penalties"]}'::jsonb
when 'SWR-004' then '{"effect_type":"defense_efficiency_debuff","weapon_requirement":"sword","trigger":"on_hit","effect":"reduce_target_defense_or_block_efficiency","duration":"short_unspecified","damage_role":"lower_than_same_rank_pure_damage_spell","execution_allowed":false,"missing_fields":["defense_or_block_value_reduction","duration","whether_dodge_is_affected","stacking_rule","resistance_rule"]}'::jsonb
else mechanics end,
implementation_status='needs_specification',
ai_policy='STRICT: Use only mechanics stored in this record. Do not infer missing values, targets, durations, resistance checks, or side effects. If a required field is absent or implementation_status is not implemented, request GM adjudication and do not execute.',
rule_version=rule_version+1, updated_at=now()
where source_kind='technique'
and source_id in ('BOW-005','KAT-003','KAT-006','MAR-002','MAR-004','MAR-005','SP-003','SP-005','SWR-004');

select source_id, implementation_status, mechanics->>'execution_allowed' as execution_allowed,
       jsonb_array_length(mechanics->'missing_fields') as missing_field_count
from public.combat_effect_specs
where source_id in ('BOW-005','KAT-003','KAT-006','MAR-002','MAR-004','MAR-005','SP-003','SP-005','SWR-004')
order by source_id;
