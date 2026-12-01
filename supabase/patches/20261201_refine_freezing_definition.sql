-- Freeze must not have a universal action-block list. Every source defines
-- exactly which actions are blocked.
update public.combat_effect_definitions
set mechanics=(mechanics - 'default_blocked_actions') ||
  '{"blocked_actions":"source_defined_only"}'::jsonb,
    definition='冰凍是強控制狀態，與減速、寒冷傷害及冰面地形分開。只有來源明確定義為凍結時才施加；必須指定可用行動、持續時間、抵抗與受傷後重抵抗規則。實際封鎖哪些行動完全依來源規格，不設通用預設封鎖清單。',
    definition_version=definition_version+1,updated_at=now()
where effect_key='freezing';
