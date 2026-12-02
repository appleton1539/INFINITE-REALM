-- 2026-12-02
-- Clarify that Seer is an effect-archetype reference only. All numerical
-- values for frostbite are authored by the applying skill source.

update public.combat_effect_definitions
set definition = '凍傷是冰凍衍化或其他來源直接施加的持續性寒冷傷害狀態。每回合依造成該狀態的技能／效果來源規格造成寒冷傷害，並降低移動速度。《賽爾號》僅作為狀態種類、作用方向與衍化關係的效果參考，不採用其傷害比例、固定數值、回合數或能力階級；本專案所有數值、公式與持續時間均由施加凍傷的技能來源設計。來源未完整提供參數時不得推定、套用通用預設或執行。',
    mechanics = jsonb_set(
      jsonb_set(
        jsonb_set(mechanics, '{numeric_values_policy}', '"defined_by_applying_skill_source"'),
        '{reference_game_policy}', '"effect_archetypes_only_no_numeric_transfer"'
      ),
      '{execution_gate}', '"fail_closed_when_source_parameters_incomplete"'
    ),
    required_parameters = array['damage_per_tick_or_formula','tick_timing','duration_or_max_ticks','movement_speed_penalty_or_formula','stack_policy','cold_resistance_interaction','cleanse_conditions','source_skill_id'],
    prohibited_interpretations = array['not_equivalent_to_freezing','does_not_block_actions_by_default','do_not_copy_seer_numeric_values','do_not_assume_max_hp_fraction_damage','do_not_assume_fixed_slow_or_duration','no_unspecified_damage_or_slow_values'],
    definition_version = 2,
    updated_at = now()
where effect_key = 'frostbite';
