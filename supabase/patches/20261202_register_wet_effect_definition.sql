-- Data patch: register the canonical wet status definition.
-- This adds vocabulary/validation metadata only. It does NOT implement wet application,
-- expiry, cleansing, MP discounts, spell interrupts, or enable any spell executor.

INSERT INTO public.combat_effect_definitions (
  effect_key,
  effect_name,
  effect_family,
  definition,
  mechanics,
  required_parameters,
  prohibited_interpretations,
  definition_version,
  updated_at
)
VALUES (
  'wet',
  '潮濕',
  'utility',
  '潮濕是由水、雨或其他明確來源施加的環境／身體狀態標記。它本身不造成傷害、不限制行動，也不自動代表浸水、導電或任何元素弱點。每個來源必須定義持續時間、施加範圍、刷新與移除規則；來源紀錄彼此獨立。',
  '{
    "status_key": "wet",
    "effect_type": "utility",
    "source_scoped": true,
    "duration": "source_defined_only",
    "stack_policy": "independent_by_source",
    "execution_gate": "fail_closed_when_source_parameters_incomplete",
    "automatic_side_effects": []
  }'::jsonb,
  ARRAY[
    'source_id',
    'application_trigger',
    'targeting_or_area',
    'duration_or_expiry',
    'refresh_or_reapplication_policy',
    'removal_policy',
    'source_scope'
  ],
  ARRAY[
    'does_not_deal_damage',
    'does_not_block_actions',
    'does_not_imply_electrocution_or_elemental_vulnerability',
    'does_not_apply_unspecified_fire_or_ice_modifiers',
    'does_not_merge_independent_sources',
    'does_not_persist_beyond_source_expiry_without_explicit_rule'
  ],
  1,
  now()
)
ON CONFLICT (effect_key) DO NOTHING;

DO $verify$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM public.combat_effect_definitions
    WHERE effect_key = 'wet'
      AND effect_name = '潮濕'
      AND effect_family = 'utility'
      AND mechanics->>'status_key' = 'wet'
      AND mechanics->>'execution_gate' = 'fail_closed_when_source_parameters_incomplete'
  ) THEN
    RAISE EXCEPTION 'Canonical wet effect definition is missing or inconsistent';
  END IF;
END;
$verify$;
