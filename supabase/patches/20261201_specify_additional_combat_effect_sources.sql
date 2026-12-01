-- 2026-12-01: normalize additional effect source records.
-- This patch only records confirmed source rules and missing parameters.
-- No source is marked implemented; no effect can be executed from these records.

update public.combat_effect_specs
set mechanics = mechanics || jsonb_build_object(
  'effect_components', jsonb_build_array(jsonb_build_object(
    'component_key','armor_break','classification','localized_or_partial_armor_reduction',
    'execution_allowed',false,
    'confirmed_source_rules',jsonb_build_object('weapon_requirement','bow','ammo_requirement','suitable_arrow','bypasses_defense',false),
    'missing_fields',jsonb_build_array('armor_reduction_amount_or_ratio','duration_or_single_attack_scope','whether_armor_reduction_applies_to_followup_attacks','armor_slot_or_global_armor_scope')
  )),
  'execution_allowed',false
), updated_at=now()
where source_id='BOW-005';

update public.combat_effect_specs
set mechanics = mechanics || jsonb_build_object(
  'effect_components', jsonb_build_array(jsonb_build_object(
    'component_key','armor_break','classification','localized_armor_protection_reduction',
    'execution_allowed',false,
    'confirmed_source_rules',jsonb_build_object('trigger','on_hit','targeting','single_target','preparation_rounds',1,'weapon_requirement','blade','full_armor_negation',false),
    'missing_fields',jsonb_build_array('hit_location_selection','local_armor_reduction_amount','duration_or_scope','whether_protection_reduction_stacks','preparation_interruption_rule')
  )),
  'execution_allowed',false
), updated_at=now()
where source_id='KAT-006';

update public.combat_effect_specs
set mechanics = mechanics || jsonb_build_object(
  'effect_components', jsonb_build_array(jsonb_build_object(
    'component_key','defense_break','classification','defense_and_or_block_efficiency_reduction',
    'execution_allowed',false,
    'confirmed_source_rules',jsonb_build_object('trigger','on_hit','weapon_requirement','sword','damage_role','lower_than_same_rank_pure_damage_spell'),
    'missing_fields',jsonb_build_array('defense_or_block_value_reduction','duration','whether_dodge_is_affected','stacking_rule','resistance_rule')
  )),
  'execution_allowed',false
), updated_at=now()
where source_id='SWR-004';

update public.combat_effect_specs
set mechanics = mechanics || jsonb_build_object(
  'effect_components', jsonb_build_array(jsonb_build_object(
    'component_key','physical_damage_reduction_buff','classification','self_physical_damage_mitigation',
    'execution_allowed',false,
    'confirmed_source_rules',jsonb_build_object('damage_scope','physical_damage_only','does_not_mitigate',jsonb_build_array('spell_damage','special_penetration_effects')),
    'missing_fields',jsonb_build_array('reduction_amount_or_formula','duration','activation_cost_or_action','stacking_rule','whether_all_physical_damage_types_are_covered')
  )),
  'execution_allowed',false
), updated_at=now()
where source_id='MAR-007';

update public.combat_effect_specs
set mechanics = mechanics || jsonb_build_object(
  'effect_components', jsonb_build_array(jsonb_build_object(
    'component_key','continuous_fire_beam_damage','classification','continuous_direct_fire_damage_not_burning',
    'execution_allowed',false,
    'confirmed_source_rules',jsonb_build_object('range_m',10,'width_m',0.5,'mp_cost_per_round',5,'max_hits_per_target_per_round',1,'damage_formula','4 + INT + 2d6','damage_roll','reroll_each_round','aim_adjustment','caster_may_slightly_adjust_direction_each_round','blocked_by_cover',true),
    'missing_fields',jsonb_build_array('duration_or_channel_termination','target_hit_geometry','whether_multiple_targets_can_be_hit','concentration_or_interruption_rule','whether_beam_requires_action_each_round')
  )),
  'execution_allowed',false
), updated_at=now()
where source_id='SPELL-FIR-002';

update public.combat_effect_specs
set mechanics = mechanics || jsonb_build_object(
  'effect_components', jsonb_build_array(jsonb_build_object(
    'component_key','fire_wall_hazard','classification','persistent_fire_hazard_not_individual_burning',
    'execution_allowed',false,
    'confirmed_source_rules',jsonb_build_object('wall_length_m',5,'wall_height_m',3,'duration_rounds',3,'mp_cost_per_wall',18,'damage_formula','INT * 4 + 5d10','trigger','crossing_wall','max_triggers_per_target_per_round',1,'can_be_weakened_or_extinguished_by','water_or_ice_corresponding_effects'),
    'missing_fields',jsonb_build_array('whether_crossing_in_either_direction_triggers','whether_standing_inside_wall_triggers','whether_multiple_walls_can_damage_same_target_in_one_round','damage_timing_within_movement','how_water_or_ice_weakens_or_extinguishes')
  )),
  'execution_allowed',false
), updated_at=now()
where source_id='SPELL-FIR-008';

update public.combat_effect_specs
set mechanics = mechanics || jsonb_build_object(
  'effect_components', jsonb_build_array(jsonb_build_object(
    'component_key','fire_storm_area_damage','classification','persistent_area_fire_damage_not_individual_burning',
    'execution_allowed',false,
    'confirmed_source_rules',jsonb_build_object('casting_time_rounds',1,'radius_m',4,'duration_rounds',3,'damage_formula','INT * 4 + 5d10','max_damage_events_per_target_per_round',1,'ends_if_caster_loses_concentration','at_end_of_that_round'),
    'missing_fields',jsonb_build_array('area_shape_and_vertical_extent','damage_tick_timing','whether_targets_entering_late_are_hit_immediately_or_next_tick','whether_concentration_requires_action_or_check','whether_storm_can_be_moved_or_redirected')
  )),
  'execution_allowed',false
), updated_at=now()
where source_id='SPELL-FIR-010';
