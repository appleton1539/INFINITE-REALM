-- 2026-12-01: shared combat effect dictionary.
-- This dictionary defines semantics only. Source-specific values and status
-- must still be complete before an effect can execute.

create table if not exists public.combat_effect_definitions (
  effect_key text primary key,
  effect_name text not null,
  effect_family text not null,
  definition text not null,
  mechanics jsonb not null default '{}'::jsonb,
  required_parameters text[] not null default '{}',
  prohibited_interpretations text[] not null default '{}',
  definition_version integer not null default 1 check (definition_version > 0),
  updated_at timestamptz not null default now()
);
create index if not exists combat_effect_definitions_family_idx
  on public.combat_effect_definitions(effect_family);
alter table public.combat_effect_definitions enable row level security;
revoke all on public.combat_effect_definitions from public, anon;
grant select on public.combat_effect_definitions to authenticated;
drop policy if exists combat_effect_definitions_read_authenticated on public.combat_effect_definitions;
create policy combat_effect_definitions_read_authenticated
  on public.combat_effect_definitions for select to authenticated using (true);
revoke insert, update, delete, truncate, references, trigger
  on public.combat_effect_definitions from authenticated;

insert into public.combat_effect_definitions
(effect_key,effect_name,effect_family,definition,mechanics,required_parameters,prohibited_interpretations)
values
('burning','燃燒／灼傷','damage_over_time','燃燒是持續性火焰傷害狀態。每個來源必須明確指定每次tick傷害、tick頻率、持續時間及滅火條件。燃燒本身不自動代表恐懼、失衡或護甲降低。','{"tick_unit":"round","damage_type":"fire","tick_schedule":"source_defined","default_stacking":"refresh_or_source_defined","early_removal":["extinguish","source_defined_cleanse"],"execution_allowed_only_if_source_spec_complete":true}'::jsonb,array['damage_per_tick','tick_interval','duration_or_max_ticks','stack_policy','extinguish_conditions','fire_resistance_interaction'],array['does_not_automatically_spread','does_not_automatically_reduce_armor','does_not_automatically_interrupt_actions','does_not_imply_panic']),
('freezing','冰凍／凍結','control','冰凍是強控制狀態，與減速、寒冷傷害及冰面地形分開。只有來源明確定義為凍結時才施加；必須指定可用行動、持續時間、抵抗與受傷後重抵抗規則。','{"control_tier":"hard_control","default_blocked_actions":["movement"],"other_action_blocks":"source_defined_only","resistance_attribute":"CON","retest_after_damage":"source_defined_only","execution_allowed_only_if_source_spec_complete":true}'::jsonb,array['blocked_actions','duration','resistance_attribute','resistance_formula','retest_triggers','break_conditions','immunity_tags'],array['not_equivalent_to_slow','not_equivalent_to_stun','does_not_automatically_block_all_actions','damage_does_not_automatically_break_unless_specified']),
('paralysis','麻痺','control','麻痺是神經或肌肉控制受限狀態，不能預設為完全不能行動。每個來源必須指定限制的行動類別及觸發次數。','{"control_tier":"partial_control","resistance_attribute":"CON","blocked_actions":"source_defined_only","default_scope":"next_action_or_reaction_only_if_source_defined","execution_allowed_only_if_source_spec_complete":true}'::jsonb,array['resistance_attribute','resistance_formula','blocked_action_categories','duration_or_trigger_count','retest_rule','immunity_tags'],array['not_equivalent_to_stun','not_equivalent_to_freezing','does_not_remove_turn_or_ap','does_not_block_all_actions_by_default']),
('slow','減速','control','減速只修改移動速度或移動距離，不會自動限制攻擊、施法、閃避或反應。','{"movement_multiplier":"source_defined","duration":"source_defined","stacking":"source_defined"}'::jsonb,array['movement_multiplier','duration','stack_policy','refresh_rule'],array['does_not_block_movement','does_not_reduce_dodge_unless_specified','does_not_modify_ap_cost_unless_specified']),
('armor_break','破甲','defense_mitigation','破甲降低目標護甲提供的傷害減免，不等同於命中判定成功、不等同於無視防禦，也不自動摧毀裝備。','{"operation":"reduce_armor_damage_reduction","floor":0,"scope":"source_defined_local_or_global","duration":"source_defined","applies_before":["additional_damage_reduction","shield_absorption"]}'::jsonb,array['reduction_amount_or_ratio','scope_local_or_global','duration_or_attack_scope','stack_policy','armor_type_filter'],array['does_not_bypass_dodge_or_block','does_not_ignore_all_armor','does_not_destroy_equipment','does_not_bypass_shields']),
('armor_penetration','護甲穿透','defense_mitigation','護甲穿透使部分傷害不受指定比例或數值的護甲減免；未明確指定比例時不得推定為完全無視護甲。','{"operation":"ignore_part_of_armor_reduction","penetration_amount":"source_defined","floor":0}'::jsonb,array['penetration_amount_or_ratio','damage_type_scope','duration_or_attack_scope'],array['not_equal_to_defense_bypass','not_equal_to_shield_penetration','not_equal_to_invulnerability_bypass']),
('armor_ignore','無視護甲','defense_mitigation','無視護甲代表指定傷害在護甲減免階段不扣減；只作用於一般護甲，不代表無視閃避、格擋、護盾、無敵或概念級防護。','{"operation":"skip_armor_reduction","scope":"specified_damage_instance_only","default_scope":"one_hit"}'::jsonb,array['damage_instance_scope','damage_type_scope','explicit_armor_classes_ignored'],array['does_not_bypass_dodge','does_not_bypass_block','does_not_bypass_shields','does_not_bypass_invulnerability_or_EX']),
('defense_break','破防','defense_check_modifier','破防降低目標指定防禦方式的有效防禦值或效率；必須明確指定作用於閃避、格擋、招架或其他防禦，不可自行擴大範圍。','{"operation":"reduce_selected_defense_value","scope":"source_defined","duration":"source_defined"}'::jsonb,array['affected_defense_modes','reduction_amount_or_ratio','duration','stack_policy'],array['does_not_guarantee_hit','does_not_ignore_armor_damage_reduction','does_not_disable_all_reactions']),
('defense_bypass','無視防禦判定','defense_check_modifier','無視防禦判定代表指定攻擊不進行某一種防禦反應或防禦判定；必須明確列出被排除的防禦方式及適用條件。','{"operation":"bypass_named_defense_checks","default_bypass":[],"counterplay":"must_be_source_defined"}'::jsonb,array['bypassed_defense_modes','target_scope','conditions','counterplay_or_exception'],array['does_not_mean_auto_hit_unless_explicitly_defined','does_not_ignore_armor','does_not_ignore_shields','does_not_bypass_invulnerability_or_EX']),
('shield_penetration','護盾穿透','defense_mitigation','護盾穿透只作用於指定護盾吸收量；不得與護甲穿透混用。','{"operation":"ignore_part_of_shield_absorption","amount":"source_defined"}'::jsonb,array['penetration_amount_or_ratio','shield_types','damage_scope'],array['does_not_bypass_armor','does_not_bypass_dodge_or_block','does_not_bypass_invulnerability']),
('off_balance','失衡','control','失衡是姿態或重心受干擾狀態，可能影響移動、攻擊或防禦，但只能套用來源明確指定的限制。','{"blocked_actions":"source_defined_only","duration":"source_defined"}'::jsonb,array['affected_action_categories','penalty_values','duration','resistance_or_recovery'],array['not_equivalent_to_prone','not_equivalent_to_stun','does_not_force_fall_unless_specified']),
('stun','暈眩','control','暈眩是獨立於麻痺與冰凍的控制狀態；須明確定義失去哪些行動與持續時間。','{"blocked_actions":"source_defined_only","duration":"source_defined"}'::jsonb,array['blocked_actions','duration','resistance_formula','recovery_rule'],array['not_equivalent_to_paralysis','not_equivalent_to_freezing','does_not_remove_turn_unless_specified']),
('bind','束縛','control','束縛限制目標指定的移動或脫離方式，不代表禁止攻擊或施法。','{"blocked_actions":"source_defined_only","escape_check":"source_defined"}'::jsonb,array['blocked_actions','duration','escape_attribute','escape_formula','reapply_policy'],array['does_not_block_attack_or_spellcasting_unless_specified','not_equivalent_to_stun']),
('fear','恐懼','control','恐懼影響目標行為優先序或指定行動；不預設為精神控制或完全失去控制權。','{"resistance_attribute":"WIL","forced_behavior":"source_defined","duration":"source_defined"}'::jsonb,array['resistance_formula','forced_behavior','duration','retest_triggers','immunity_tags'],array['does_not_force_attack_allies_unless_specified','does_not_block_all_actions_by_default']),
('cleanse','淨化／解除狀態','state_removal','解除狀態必須查詢狀態標籤與可解除性；不可只依負面描述推定可解除。','{"selection":"source_defined","max_count":"source_defined","eligible_tags":"registry_defined"}'::jsonb,array['eligible_status_tags','maximum_count','targeting','action_cost'],array['cannot_remove_death_or_permanent_effects_unless_explicitly_allowed']),
('fire_zone','火焰危險區域','environmental_hazard','持續存在於地圖上的火焰區域，對符合觸發條件的單位造成週期性火焰傷害。火焰區域傷害不自動等同於個體燃燒狀態。','{"tick_unit":"round","damage_type":"fire","trigger":"source_defined_contact_or_presence","maximum_ticks_per_target_per_round":1,"duration":"source_defined"}'::jsonb,array['geometry','target_filter','damage_per_tick_or_formula','tick_frequency','duration','cover_and_resistance_interaction'],array['does_not_automatically_apply_burning_status','does_not_automatically_spread','does_not_ignore_fire_immunity'])
on conflict (effect_key) do update set
 effect_name=excluded.effect_name,effect_family=excluded.effect_family,definition=excluded.definition,
 mechanics=excluded.mechanics,required_parameters=excluded.required_parameters,
 prohibited_interpretations=excluded.prohibited_interpretations,
 definition_version=public.combat_effect_definitions.definition_version+1,updated_at=now();
