-- 2026-12-02: distinguish Ice Nova's movement-only root from full freezing.
-- Applied to the live Supabase project and verified. This patch is intended
-- for repository history/reproducibility; do not run repeatedly without review.

begin;

insert into public.combat_effect_definitions
(effect_key,effect_name,effect_family,definition,mechanics,required_parameters,prohibited_interpretations,definition_version,updated_at)
values
(
  'ice_nova_root','冰霜新星（移動封鎖）','control',
  '冰霜新星的專屬冰凍變體。只封鎖移動，不封鎖攻擊、施法、反應或其他未明確列出的行動。持續時間與 CON 抵抗規則由來源法術規格提供；受傷後重抵抗依共用 after_any_damage 事件規則。',
  jsonb_build_object('control_tier','partial_control','blocked_actions',jsonb_build_array('movement'),
    'explicitly_unblocked_actions',jsonb_build_array('attack','spellcasting','reactions'),
    'retest_rule','after_any_damage','retest_damage_threshold','post_armor_damage_gt_zero',
    'resistance_attribute','CON','execution_allowed_only_if_source_spec_complete',true,'special_variant_of','freezing'),
  array['duration_rounds','resistance_dc','resistance_formula','retest_rule','immunity_tags','stack_policy'],
  array['does_not_block_attack','does_not_block_spellcasting','does_not_block_reactions','not_equivalent_to_full_freezing'],1,now()
),
(
  'frostbite','凍傷','damage_over_time',
  '凍傷是冰凍衍化或其他來源直接施加的持續性寒冷傷害狀態。每回合依來源規格造成寒冷傷害，並施加移動速度弱化。傷害量、tick 時點、持續時間、減速幅度、疊加與抗性互動不得使用未經指定的預設值。',
  jsonb_build_object('tick_unit','round','damage_type','cold','tick_schedule','source_defined',
    'movement_slow','source_defined','transformation_sources',jsonb_build_array('freezing'),
    'execution_allowed_only_if_source_spec_complete',true),
  array['damage_per_tick_or_formula','tick_timing','duration_or_max_ticks','movement_speed_penalty',
    'stack_policy','cold_resistance_interaction','cleanse_conditions'],
  array['not_equivalent_to_freezing','does_not_block_actions_by_default','no_unspecified_damage_or_slow_values'],1,now()
)
on conflict (effect_key) do update set
 effect_name=excluded.effect_name,effect_family=excluded.effect_family,definition=excluded.definition,
 mechanics=excluded.mechanics,required_parameters=excluded.required_parameters,
 prohibited_interpretations=excluded.prohibited_interpretations,
 definition_version=public.combat_effect_definitions.definition_version+1,updated_at=now();

update public.combat_effect_definitions
set definition='一般冰凍是完全凍結型強控制狀態，與冰霜新星的移動封鎖型冰凍、減速、寒冷傷害及冰面地形分開。完全凍結期間封鎖移動、攻擊、施法及反應；結束後轉化為凍傷。實際持續時間、抵抗與免疫依來源規格。',
 mechanics=mechanics||jsonb_build_object('control_tier','hard_control',
   'blocked_actions',jsonb_build_array('movement','attack','spellcasting','reactions'),
   'transformation_required',true,'transforms_on_natural_expiry_to','frostbite',
   'execution_allowed_only_if_source_spec_complete',true),
 required_parameters=array['duration_rounds','resistance_attribute','resistance_formula','retest_triggers',
   'break_conditions','immunity_tags','post_expiry_effect_key','post_expiry_parameters'],
 prohibited_interpretations=array['not_equivalent_to_slow','not_equivalent_to_frostbite',
   'does_not_apply_ice_nova_partial_lock','damage_does_not_automatically_break_unless_specified'],
 definition_version=definition_version+1,updated_at=now()
where effect_key='freezing';

update public.combat_effect_specs
set mechanics=jsonb_set(
  jsonb_set(
    jsonb_set(mechanics,'{effect_components,0,effect_key}','"ice_nova_root"'::jsonb,true),
    '{effect_components,0,retest_rule}','"after_any_damage"'::jsonb,true),
  '{missing_fields}',
  '["CON_resistance_formula_and_DC","cold_immunity_and_resistance_interaction","ice_nova_stack_policy"]'::jsonb,true)
where source_kind='spell' and source_id='SPELL-ICE-002';

do $$
declare
  v_oid oid;
  v_def text;
begin
  select p.oid into v_oid from pg_proc p join pg_namespace n on n.oid=p.pronamespace
  where n.nspname='private' and p.proname='ir_apply_control_effect_trusted';
  if v_oid is null then raise exception 'control effect executor not found'; end if;
  v_def:=pg_get_functiondef(v_oid);
  if position('ice_nova_root' in v_def)=0 then
    v_def:=replace(v_def,
      'if p_effect_key not in (''freezing'',''paralysis'',''stun'') then',
      'if p_effect_key not in (''freezing'',''ice_nova_root'',''paralysis'',''stun'') then');
  end if;
  if position('p_effect_key = ''ice_nova_root'' and v_retest <> ''after_any_damage''' in v_def)=0 then
    v_def:=replace(v_def,
      'if v_retest <> ''each_round'' then',
      'if (p_effect_key = ''ice_nova_root'' and v_retest <> ''after_any_damage'') or (p_effect_key <> ''ice_nova_root'' and v_retest <> ''each_round'') then');
  end if;
  if position('p_effect_key = ''ice_nova_root'' and v_retest <> ''after_any_damage''' in v_def)=0 then
    raise exception 'could not patch control retest guard';
  end if;
  execute v_def;
end $$;

commit;
