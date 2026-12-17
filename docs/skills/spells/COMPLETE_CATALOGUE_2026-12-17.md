# INFINITE REALM — 法術完整規格總表

更新：2026-12-17

本文件逐項保留已發布法術的原始描述，並附上資料庫現行 mechanics、規格版本及 validator 結果。規格驗證不等於正式啟用；所有法術仍受獨立審核與伺服器執行閘門限制。

## 占卜（SPELL-ARC-001）

- 階級：C；分類：功能／輔助；MP：20；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
資訊法術不造成傷害；雙D100總和除以200作為提示完整度比例。提示不得直接揭露未知真相或保證正確，GM/AI需標示推測與確定資訊。

### 執行規格
```json
{
  "mp_cost": 20,
  "targeting": {
    "mode": "gm_adjudicated",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "target_scope_and_range",
    "world_state_interaction_contract",
    "detection_privacy_and_failure_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "功能／輔助",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "target_scope_and_range",
    "world_state_interaction_contract",
    "detection_privacy_and_failure_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "資訊法術不造成傷害；雙D100總和除以200作為提示完整度比例。提示不得直接揭露未知真相或保證正確，GM/AI需標示推測與確定資訊。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 祕法智力（SPELL-ARC-002）

- 階級：D+；分類：增益／減益；MP：未指定；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
每個目標消耗最大MP的1%，最低1 MP；INT提高5%（向下取整），持續1小時。隊伍效果需逐人計費；不能使INT突破屬性上限或疊加同名效果。

### 執行規格
```json
{
  "mp_cost": null,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "stat_or_defense_magnitude",
    "duration_and_tick_timing",
    "stack_refresh_and_dispel_rules",
    "resistance_or_activation_conditions"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "增益／減益",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "mp_cost_or_cost_formula",
    "stat_or_defense_magnitude",
    "duration_and_tick_timing",
    "stack_refresh_and_dispel_rules",
    "resistance_or_activation_conditions"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "每個目標消耗最大MP的1%，最低1 MP；INT提高5%（向下取整），持續1小時。隊伍效果需逐人計費；不能使INT突破屬性上限或疊加同名效果。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 冥想（SPELL-ARC-003）

- 階級：D-；分類：規則干涉；MP：4；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
完整冥想佔用整回合，回復最大MP的5%；非戰鬥每6秒回復最大MP的10%。受傷/移動/施法即中斷；不能超過MP上限。

### 執行規格
```json
{
  "mp_cost": 4,
  "targeting": {
    "mode": "gm_adjudicated",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "explicit_rule_scope",
    "authority_and_conflict_resolution",
    "duration_and_reversal_conditions"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "規則干涉",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "explicit_rule_scope",
    "authority_and_conflict_resolution",
    "duration_and_reversal_conditions"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "完整冥想佔用整回合，回復最大MP的5%；非戰鬥每6秒回復最大MP的10%。受傷/移動/施法即中斷；不能超過MP上限。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 閃現（SPELL-ARC-004）

- 階級：C；分類：控制；MP：16；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
閃現作反應動作，每回合最多一次；可解除束縛/拘束，但不能解除昏迷、失去意識或精神控制。若在同一回合連續遭受多次攻擊，不可每次都免費觸發。

### 執行規格
```json
{
  "mp_cost": 16,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "resistance_formula",
    "control_condition_effects",
    "duration_and_break_conditions"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "控制",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "cast_range_or_area_origin",
    "resistance_formula",
    "control_condition_effects",
    "duration_and_break_conditions"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "閃現作反應動作，每回合最多一次；可解除束縛/拘束，但不能解除昏迷、失去意識或精神控制。若在同一回合連續遭受多次攻擊，不可每次都免費觸發。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 大空間扭曲傳送術（SPELL-ARC-005）

- 階級：A-；分類：位移／空間；MP：未指定；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
每公里消耗10 MP；單次最大距離10公里，最多攜帶施法者加2名自願目標。需已知目的地；未知座標傳送需額外檢定，不能跨世界/維度。

### 執行規格
```json
{
  "mp_cost": null,
  "targeting": {
    "mode": "gm_adjudicated",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "destination_validation",
    "path_collision_and_map_bounds",
    "passenger_and_object_rules",
    "failure_and_resource_refund"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "位移／空間",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "mp_cost_or_cost_formula",
    "destination_validation",
    "path_collision_and_map_bounds",
    "passenger_and_object_rules",
    "failure_and_resource_refund"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "每公里消耗10 MP；單次最大距離10公里，最多攜帶施法者加2名自願目標。需已知目的地；未知座標傳送需額外檢定，不能跨世界/維度。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 招喚餐點（SPELL-ARC-006）

- 階級：E+；分類：召喚；MP：3；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
召喚一份普通、可食用餐點，營養相當於一人一餐；15分鐘後未食用部分消失。不能召喚稀有食材、毒物或魔法效果食物。

### 執行規格
```json
{
  "mp_cost": 3,
  "targeting": {
    "mode": "location_or_entity",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "summon_entity_template",
    "ownership_and_turn_order",
    "map_placement_and_collision",
    "duration_death_and_cleanup"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "召喚",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "summon_entity_template",
    "ownership_and_turn_order",
    "map_placement_and_collision",
    "duration_death_and_cleanup"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "召喚一份普通、可食用餐點，營養相當於一人一餐；15分鐘後未食用部分消失。不能召喚稀有食材、毒物或魔法效果食物。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 空間袋（SPELL-ARC-007）

- 階級：E-；分類：位移／空間；MP：1；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
非活體物品總容量1立方公尺、重量上限100公斤；存取需一次互動動作。活物、正在生效的法術及大型魔法裝置不可存入。

### 執行規格
```json
{
  "mp_cost": 1,
  "targeting": {
    "mode": "gm_adjudicated",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "destination_validation",
    "path_collision_and_map_bounds",
    "passenger_and_object_rules",
    "failure_and_resource_refund"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "位移／空間",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "destination_validation",
    "path_collision_and_map_bounds",
    "passenger_and_object_rules",
    "failure_and_resource_refund"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "非活體物品總容量1立方公尺、重量上限100公斤；存取需一次互動動作。活物、正在生效的法術及大型魔法裝置不可存入。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 魔力偵查（SPELL-ARC-008）

- 階級：E；分類：功能／輔助；MP：2；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
等級E、消耗2 MP；掃描半徑10公尺，取得地形/生命體大略方向，不顯示身份/精確數量。被掃描到的魔力生命體可感知來源方向。

### 執行規格
```json
{
  "mp_cost": 2,
  "targeting": {
    "mode": "gm_adjudicated",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "target_scope_and_range",
    "world_state_interaction_contract",
    "detection_privacy_and_failure_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "功能／輔助",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "target_scope_and_range",
    "world_state_interaction_contract",
    "detection_privacy_and_failure_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "等級E、消耗2 MP；掃描半徑10公尺，取得地形/生命體大略方向，不顯示身份/精確數量。被掃描到的魔力生命體可感知來源方向。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 混亂術（SPELL-ARC-009）

- 階級：C；分類：控制；MP：7；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
等級C、消耗7 MP；單體以WIL對抗施法者INT判定，失敗後接下來3次動作擲混亂表。每次動作前可重作WIL判定；首領可有優勢/抗性。

### 執行規格
```json
{
  "mp_cost": 7,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "resistance_formula",
    "control_condition_effects",
    "duration_and_break_conditions"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "控制",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "cast_range_or_area_origin",
    "resistance_formula",
    "control_condition_effects",
    "duration_and_break_conditions"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "等級C、消耗7 MP；單體以WIL對抗施法者INT判定，失敗後接下來3次動作擲混亂表。每次動作前可重作WIL判定；首領可有優勢/抗性。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 奧術護盾（SPELL-ARC-010）

- 階級：C；分類：護盾；MP：16；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=0；INT係數=2；骰式=3d8

### 原始效果
護盾值為施法者INT×5，最多吸收該數值傷害；持續3回合或耗盡。不可與自身同名護盾疊加，可由法術反制/破盾效果解除。
護盾吸收量 = 固定值（B） + INT × 2 + 3d8（每次施放擲骰）；護盾耗盡或持續時間結束時消失。

### 執行規格
```json
{
  "mp_cost": 16,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "shield_capacity_formula",
    "damage_absorption_order",
    "stack_policy_and_duration",
    "break_and_dispel_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "護盾",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "shield_capacity_formula",
    "damage_absorption_order",
    "stack_policy_and_duration",
    "break_and_dispel_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "護盾值為施法者INT×5，最多吸收該數值傷害；持續3回合或耗盡。不可與自身同名護盾疊加，可由法術反制/破盾效果解除。\n護盾吸收量 = 固定值（B） + INT × 2 + 3d8（每次施放擲骰）；護盾耗盡或持續時間結束時消失。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 法術反制（SPELL-ARC-011）

- 階級：C；分類：增益／減益；MP：16；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
反制需消耗反應；施法者需察覺施法並在10公尺內。雙方以INT檢定對抗；成功中止同級或低級法術，高一級僅降低效果，差兩級以上/EX不能直接反制。

### 執行規格
```json
{
  "mp_cost": 16,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "stat_or_defense_magnitude",
    "duration_and_tick_timing",
    "stack_refresh_and_dispel_rules",
    "resistance_or_activation_conditions"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "增益／減益",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "stat_or_defense_magnitude",
    "duration_and_tick_timing",
    "stack_refresh_and_dispel_rules",
    "resistance_or_activation_conditions"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "反制需消耗反應；施法者需察覺施法並在10公尺內。雙方以INT檢定對抗；成功中止同級或低級法術，高一級僅降低效果，差兩級以上/EX不能直接反制。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 瞬念施法（SPELL-ARC-012）

- 階級：B；分類：增益／減益；MP：36；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
每回合限使用一次，使下一個法術吟唱時間減少1回合；該法術MP消耗+100%。不能將需多回合吟唱的法術直接變成零時間，至少保留一次施法動作。

### 執行規格
```json
{
  "mp_cost": 36,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "stat_or_defense_magnitude",
    "duration_and_tick_timing",
    "stack_refresh_and_dispel_rules",
    "resistance_or_activation_conditions"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "增益／減益",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "stat_or_defense_magnitude",
    "duration_and_tick_timing",
    "stack_refresh_and_dispel_rules",
    "resistance_or_activation_conditions"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "每回合限使用一次，使下一個法術吟唱時間減少1回合；該法術MP消耗+100%。不能將需多回合吟唱的法術直接變成零時間，至少保留一次施法動作。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 法力洪流（SPELL-ARC-013）

- 階級：A；分類：增益／減益；MP：80；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
啟動消耗20 MP，持續3回合；每回合回復最大MP的10%，法術消耗降低25%，冷卻10回合。啟動需消耗主要行動，回魔不得超過MP上限。

### 執行規格
```json
{
  "mp_cost": 80,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "stat_or_defense_magnitude",
    "duration_and_tick_timing",
    "stack_refresh_and_dispel_rules",
    "resistance_or_activation_conditions"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "增益／減益",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "stat_or_defense_magnitude",
    "duration_and_tick_timing",
    "stack_refresh_and_dispel_rules",
    "resistance_or_activation_conditions"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "啟動消耗20 MP，持續3回合；每回合回復最大MP的10%，法術消耗降低25%，冷卻10回合。啟動需消耗主要行動，回魔不得超過MP上限。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 魔爆術（SPELL-ARC-014）

- 階級：D；分類：範圍傷害；MP：6；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=5；INT係數=1；骰式=2d6

### 原始效果
維持每名目標5點傷害，但爆炸範圍固定為半徑2公尺；施法者免傷，友軍仍可能受波及。若要恢復原本8公尺範圍，升至C級並將每名目標傷害降至3點。
每名目標分別結算：D = B(5) + INT × 1 + 2d6；每名目標各自擲骰。

### 執行規格
```json
{
  "mp_cost": 6,
  "targeting": {
    "mode": "multi_target",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "area_shape_and_grid_footprint",
    "per_target_hit_and_damage_resolution",
    "ally_caster_exclusion_and_cover_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "範圍傷害",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "cast_range_or_area_origin",
    "area_shape_and_radius",
    "grid_target_selection",
    "per_target_hit_and_damage_resolution",
    "ally_caster_exclusion_and_cover_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "維持每名目標5點傷害，但爆炸範圍固定為半徑2公尺；施法者免傷，友軍仍可能受波及。若要恢復原本8公尺範圍，升至C級並將每名目標傷害降至3點。\n每名目標分別結算：D = B(5) + INT × 1 + 2d6；每名目標各自擲骰。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 隱身術（SPELL-ARC-015）

- 階級：C；分類：功能／輔助；MP：16；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
隱身期間首次攻擊、施法或互動即解除隱身；被直接注視、觸碰或進入警戒區時可進行WIS察覺。不能把「低智力生物失去仇恨」視為無條件脫戰。

### 執行規格
```json
{
  "mp_cost": 16,
  "targeting": {
    "mode": "gm_adjudicated",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "target_scope_and_range",
    "world_state_interaction_contract",
    "detection_privacy_and_failure_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "功能／輔助",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "target_scope_and_range",
    "world_state_interaction_contract",
    "detection_privacy_and_failure_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "隱身期間首次攻擊、施法或互動即解除隱身；被直接注視、觸碰或進入警戒區時可進行WIS察覺。不能把「低智力生物失去仇恨」視為無條件脫戰。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 地獄浮現（SPELL-CMP-001）

- 階級：B；分類：範圍傷害；MP：45；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=12；INT係數=4；骰式=5d10

### 原始效果
半徑8公尺，每名目標受12點傷害，火/暗影各6點分開計算抗性；吟唱1回合，施法者可在施法前指定最多3名不受影響者。
每名目標分別結算：D = B(12) + INT × 4 + 5d10；每名目標各自擲骰。

### 執行規格
```json
{
  "mp_cost": 45,
  "targeting": {
    "mode": "multi_target",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "area_shape_and_grid_footprint",
    "per_target_hit_and_damage_resolution",
    "ally_caster_exclusion_and_cover_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "範圍傷害",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "cast_range_or_area_origin",
    "area_shape_and_radius",
    "grid_target_selection",
    "per_target_hit_and_damage_resolution",
    "ally_caster_exclusion_and_cover_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "半徑8公尺，每名目標受12點傷害，火/暗影各6點分開計算抗性；吟唱1回合，施法者可在施法前指定最多3名不受影響者。\n每名目標分別結算：D = B(12) + INT × 4 + 5d10；每名目標各自擲骰。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 萬鈞聖雷（SPELL-CMP-002）

- 階級：A+；分類：召喚；MP：110；來源射程：未指定
- 規格版本：5；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
範圍半徑8公尺，每名目標18點總傷害（雷/神聖各9點）；麻痺以CON抵抗且最多1回合。對亡靈/不死生物額外+4點神聖傷害；吟唱1回合可被打斷。

### 執行規格
```json
{
  "mp_cost": 110,
  "targeting": {
    "mode": "location_or_entity",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "summon_entity_template",
    "ownership_and_turn_order",
    "map_placement_and_collision",
    "duration_death_and_cleanup"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "召喚",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "summon_entity_template",
    "ownership_and_turn_order",
    "map_placement_and_collision",
    "duration_death_and_cleanup"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "範圍半徑8公尺，每名目標18點總傷害（雷/神聖各9點）；麻痺以CON抵抗且最多1回合。對亡靈/不死生物額外+4點神聖傷害；吟唱1回合可被打斷。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 熾雷光刃（SPELL-CMP-003）

- 階級：B；分類：持續傷害；MP：36；來源射程：12
- 規格版本：5；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=10；INT係數=4；骰式=5d10

### 原始效果
單體命中10點傷害，火/雷各5點；麻痺與灼燒分開抵抗。灼燒每回合2點、最多2回合；射程12公尺。
每回合結算：D = B(10) + INT × 4 + 5d10；預設每回合重新擲骰，除非效果另有註明。
每回合重新擲骰。

### 執行規格
```json
{
  "mp_cost": 36,
  "targeting": {
    "mode": "gm_adjudicated",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": 12,
  "missing_fields": [
    "tick_damage_formula",
    "tick_timing",
    "duration_and_stack_policy",
    "interruption_and_early_expiry"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "持續傷害",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "tick_damage_formula",
    "tick_timing",
    "duration_and_stack_policy",
    "interruption_and_early_expiry"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "單體命中10點傷害，火/雷各5點；麻痺與灼燒分開抵抗。灼燒每回合2點、最多2回合；射程12公尺。\n每回合結算：D = B(10) + INT × 4 + 5d10；預設每回合重新擲骰，除非效果另有註明。\n每回合重新擲骰。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 三十又十九之死（SPELL-CMP-004）

- 階級：EX；分類：範圍傷害；MP：未指定；來源射程：未指定
- 規格版本：3；狀態：gm_only；Validator：未通過
- 原始傷害欄位：B=35；INT係數=—；骰式=個別設計

### 原始效果
維持EX論外，不套用一般數值表。5回合吟唱期間必須可被打斷；「極罪處決」需依事先公布的裁決條件判定，對Boss/EX/世界級存在改為重創或封印，施法者死亡代價不可由本法術自動取消。
每名目標分別結算：EX／待定等級：依個別設計，不套用通用公式；每名目標各自擲骰。

### 執行規格
```json
{
  "mp_cost": null,
  "targeting": {
    "mode": "multi_target",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "area_shape_and_grid_footprint",
    "per_target_hit_and_damage_resolution",
    "ally_caster_exclusion_and_cover_rules"
  ],
  "schema_version": "1.0",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "範圍傷害",
  "source_effect_description": "維持EX論外，不套用一般數值表。5回合吟唱期間必須可被打斷；「極罪處決」需依事先公布的裁決條件判定，對Boss/EX/世界級存在改為重創或封印，施法者死亡代價不可由本法術自動取消。\n每名目標分別結算：EX／待定等級：依個別設計，不套用通用公式；每名目標各自擲骰。"
}
```

### 驗證阻擋
- GM-only 技能不可自動執行
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 點燃（SPELL-FIR-001）

- 階級：E-；分類：功能／輔助；MP：1；來源射程：未指定
- 規格版本：5；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
非戰鬥點火：點燃一件可燃物；不直接造成戰鬥傷害。對生物只能造成微弱灼傷（1點），不可隔空點燃厚重/濕潤/防火物體。

### 執行規格
```json
{
  "mp_cost": 1,
  "targeting": {
    "mode": "gm_adjudicated",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "target_scope_and_range",
    "world_state_interaction_contract",
    "detection_privacy_and_failure_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "功能／輔助",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "target_scope_and_range",
    "world_state_interaction_contract",
    "detection_privacy_and_failure_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "非戰鬥點火：點燃一件可燃物；不直接造成戰鬥傷害。對生物只能造成微弱灼傷（1點），不可隔空點燃厚重/濕潤/防火物體。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 火焰射線（SPELL-FIR-002）

- 階級：D；分類：持續傷害；MP：未指定；來源射程：10
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=4；INT係數=1；骰式=2d6

### 原始效果
在你指的方向持續產生一股火焰，維持期間每回合額外消耗5 MP、每回合最多造成一次傷害。射程10公尺、寬度0.5公尺；施法者每回合可微調方向，受遮蔽物阻擋。
每回合結算：D = B(4) + INT × 1 + 2d6；每回合重新擲骰。

### 執行規格
```json
{
  "mp_cost": null,
  "targeting": {
    "mode": "gm_adjudicated",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": 10,
  "missing_fields": [
    "tick_damage_formula",
    "tick_timing",
    "duration_and_stack_policy",
    "interruption_and_early_expiry"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "持續傷害",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "mp_cost_or_cost_formula",
    "tick_damage_formula",
    "tick_timing",
    "duration_and_stack_policy",
    "interruption_and_early_expiry"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "在你指的方向持續產生一股火焰，維持期間每回合額外消耗5 MP、每回合最多造成一次傷害。射程10公尺、寬度0.5公尺；施法者每回合可微調方向，受遮蔽物阻擋。\n每回合結算：D = B(4) + INT × 1 + 2d6；每回合重新擲骰。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 烈焰焚化（SPELL-FIR-003）

- 階級：C；分類：持續傷害；MP：16；來源射程：未指定
- 規格版本：5；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=10；INT係數=2；骰式=3d8

### 原始效果
向前方短距離目標射出一道強大的火焰，目標死亡時會被爆炸成燃燒的餘燼散佈到周圍。餘燼持續時間為兩回合。踩到餘燼的生物將被點燃，燒傷的頻率也會翻倍，目標越大餘燼散布範圍越大
直擊D = B(10) + INT × 2 + 3d8點火傷；死亡餘燼存在2回合，半徑2公尺。踩入者每回合受3點灼傷，最多觸發一次/回合；餘燼使目標受到灼傷傷害傷害+50%（向下取整）。

### 執行規格
```json
{
  "mp_cost": 16,
  "targeting": {
    "mode": "gm_adjudicated",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "tick_damage_formula",
    "tick_timing",
    "duration_and_stack_policy",
    "interruption_and_early_expiry"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "持續傷害",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "cast_range_or_area_origin",
    "tick_damage_formula",
    "tick_timing",
    "duration_and_stack_policy",
    "interruption_and_early_expiry"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "向前方短距離目標射出一道強大的火焰，目標死亡時會被爆炸成燃燒的餘燼散佈到周圍。餘燼持續時間為兩回合。踩到餘燼的生物將被點燃，燒傷的頻率也會翻倍，目標越大餘燼散布範圍越大\n直擊D = B(10) + INT × 2 + 3d8點火傷；死亡餘燼存在2回合，半徑2公尺。踩入者每回合受3點灼傷，最多觸發一次/回合；餘燼使目標受到灼傷傷害傷害+50%（向下取整）。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 火球術（SPELL-FIR-004）

- 階級：D；分類：範圍傷害；MP：6；來源射程：10
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=4；INT係數=1；骰式=2d6

### 原始效果
朝你指的方向發射一個火球
爆炸半徑1公尺。射程10公尺；不穿透硬質掩體。
每名目標分別結算：D = B(4) + INT × 1 + 2d6；每名目標各自擲骰。

### 執行規格
```json
{
  "mp_cost": 6,
  "targeting": {
    "mode": "multi_target",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": 10,
  "missing_fields": [
    "area_shape_and_grid_footprint",
    "per_target_hit_and_damage_resolution",
    "ally_caster_exclusion_and_cover_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "範圍傷害",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "area_shape_and_radius",
    "grid_target_selection",
    "per_target_hit_and_damage_resolution",
    "ally_caster_exclusion_and_cover_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "朝你指的方向發射一個火球\n爆炸半徑1公尺。射程10公尺；不穿透硬質掩體。\n每名目標分別結算：D = B(4) + INT × 1 + 2d6；每名目標各自擲骰。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 焰矢術（SPELL-FIR-005）

- 階級：D+；分類：持續傷害；MP：8；來源射程：20
- 規格版本：5；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=5；INT係數=1.25；骰式=2d8

### 原始效果
朝你指的方向發射一段火焰，擊中點燃目標，火焰箭不受重力影響，並且能夠射出較遠的距離
命中D = B(5) + INT × 1.25 + 2d8點火傷；點燃後每回合2點灼傷，最多持續2回合或被滅火。射程20公尺，火矢不受重力影響但仍受視線/遮蔽物限制。

### 執行規格
```json
{
  "mp_cost": 8,
  "targeting": {
    "mode": "gm_adjudicated",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": 20,
  "missing_fields": [
    "tick_damage_formula",
    "tick_timing",
    "duration_and_stack_policy",
    "interruption_and_early_expiry"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "持續傷害",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "tick_damage_formula",
    "tick_timing",
    "duration_and_stack_policy",
    "interruption_and_early_expiry"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "朝你指的方向發射一段火焰，擊中點燃目標，火焰箭不受重力影響，並且能夠射出較遠的距離\n命中D = B(5) + INT × 1.25 + 2d8點火傷；點燃後每回合2點灼傷，最多持續2回合或被滅火。射程20公尺，火矢不受重力影響但仍受視線/遮蔽物限制。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 炎爆術（SPELL-FIR-006）

- 階級：C+；分類：範圍傷害；MP：24；來源射程：15
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=12；INT係數=2.5；骰式=4d8

### 原始效果
發射一顆破壞力強大的火球
爆炸半徑2公尺，射程15公尺
每名目標分別結算：D = B(12) + INT × 2.5 + 4d8；每名目標各自擲骰。

### 執行規格
```json
{
  "mp_cost": 24,
  "targeting": {
    "mode": "multi_target",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": 15,
  "missing_fields": [
    "area_shape_and_grid_footprint",
    "per_target_hit_and_damage_resolution",
    "ally_caster_exclusion_and_cover_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "範圍傷害",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "area_shape_and_radius",
    "grid_target_selection",
    "per_target_hit_and_damage_resolution",
    "ally_caster_exclusion_and_cover_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "發射一顆破壞力強大的火球\n爆炸半徑2公尺，射程15公尺\n每名目標分別結算：D = B(12) + INT × 2.5 + 4d8；每名目標各自擲骰。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 紅蓮新星（SPELL-FIR-007）

- 階級：A+；分類：持續傷害；MP：220；來源射程：未指定
- 規格版本：5；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=28；INT係數=12；骰式=12d20

### 原始效果
由三人進行兩回合的引導，招喚一顆半徑25公尺毀天滅地的隕石落下，除三位法術引導者其他人皆會受到高額傷害，隕石落下後會點燃'場地五回合，造成持續灼燒效果並降低水元素魔法威力
隕石直擊每目標D = B(28) + INT × 12 + 12d20點火焰傷害，落地後場地燃燒改為3回合、每回合2點灼傷。引導2回合期間可被打斷；三名引導者合計消耗220 MP（每人約74 MP），不得把220 MP解讀為每人消耗。

### 執行規格
```json
{
  "mp_cost": 220,
  "targeting": {
    "mode": "gm_adjudicated",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "tick_damage_formula",
    "tick_timing",
    "duration_and_stack_policy",
    "interruption_and_early_expiry"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "持續傷害",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "cast_range_or_area_origin",
    "tick_damage_formula",
    "tick_timing",
    "duration_and_stack_policy",
    "interruption_and_early_expiry"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "由三人進行兩回合的引導，招喚一顆半徑25公尺毀天滅地的隕石落下，除三位法術引導者其他人皆會受到高額傷害，隕石落下後會點燃'場地五回合，造成持續灼燒效果並降低水元素魔法威力\n隕石直擊每目標D = B(28) + INT × 12 + 12d20點火焰傷害，落地後場地燃燒改為3回合、每回合2點灼傷。引導2回合期間可被打斷；三名引導者合計消耗220 MP（每人約74 MP），不得把220 MP解讀為每人消耗。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 烽火連城（SPELL-FIR-008）

- 階級：B；分類：護盾；MP：未指定；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=0；INT係數=4；骰式=5d10

### 原始效果
施法者在一回合內連續召喚多道火焰屏障。每道火牆可以獨立指定生成位置，並依照施法者的意志排列，形成連續防線、包圍圈或交錯的火焰屏障
每道火牆建議消耗18 MP；每道長5公尺、高3公尺，持續3回合。穿越火牆受 INT × 4 + 5d10點火傷，每回合最多觸發一次；牆體可被水/冰等對應效果削弱或熄滅。

### 執行規格
```json
{
  "mp_cost": null,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "shield_capacity_formula",
    "damage_absorption_order",
    "stack_policy_and_duration",
    "break_and_dispel_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "護盾",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "mp_cost_or_cost_formula",
    "shield_capacity_formula",
    "damage_absorption_order",
    "stack_policy_and_duration",
    "break_and_dispel_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "施法者在一回合內連續召喚多道火焰屏障。每道火牆可以獨立指定生成位置，並依照施法者的意志排列，形成連續防線、包圍圈或交錯的火焰屏障\n每道火牆建議消耗18 MP；每道長5公尺、高3公尺，持續3回合。穿越火牆受 INT × 4 + 5d10點火傷，每回合最多觸發一次；牆體可被水/冰等對應效果削弱或熄滅。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 炎龍之息（SPELL-FIR-009）

- 階級：B；分類：直接傷害；MP：36；來源射程：未指定
- 規格版本：5；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=12；INT係數=4；骰式=5d10

### 原始效果
施法者將大量火元素聚集於口部、雙手或法杖前端，凝聚成龍首形狀的火焰。隨著咒語完成，火焰化為巨龍吐息般的烈焰洪流，向施法者面前猛烈噴發
建議每名目標命中D = B(12) + INT × 4 + 5d10。點火傷；吐息為長8公尺、寬3公尺的錐形區域。每次施放只結算一次傷害；暴露目標可用閃避或掩體應對。

### 執行規格
```json
{
  "mp_cost": 36,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "12.0+INT*4.0+5d10"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "magic",
        "component_key": "spell_fir_009_direct_damage",
        "damage_element": "fire"
      }
    ],
    "schema_version": "1.0"
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": 8,
  "missing_fields": [
    "cone_area_targeting_and_per_target_resolution"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [
    {
      "runtime": {
        "source_id": "SPELL-FIR-009",
        "expression": "12.0+INT*4.0+5d10",
        "effect_type": "damage",
        "damage_class": "magic",
        "range_meters": 8,
        "damage_element": "fire"
      },
      "effect_key": "damage",
      "component_key": "spell_fir_009_direct_damage",
      "missing_fields": [],
      "execution_allowed": true,
      "resolved_parameters": {
        "amount": "12.0+INT*4.0+5d10",
        "source_id": "SPELL-FIR-009",
        "damage_class": "magic",
        "range_meters": 8,
        "damage_element_for_magic": "fire"
      }
    }
  ],
  "execution_allowed": false,
  "source_spell_type": "直接傷害",
  "ai_adjudication_rule": "Area targeting requires a human GM to select valid targets from the cone; AI must not invent target positions or outcomes.",
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "施法者將大量火元素聚集於口部、雙手或法杖前端，凝聚成龍首形狀的火焰。隨著咒語完成，火焰化為巨龍吐息般的烈焰洪流，向施法者面前猛烈噴發\n建議每名目標命中D = B(12) + INT × 4 + 5d10。點火傷；吐息為長8公尺、寬3公尺的錐形區域。每次施放只結算一次傷害；暴露目標可用閃避或掩體應對。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 烈焰風暴（SPELL-FIR-010）

- 階級：B+；分類：召喚；MP：45；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
吟唱1回合，施法者在指定位置召喚一場半徑4公尺的火焰風暴，形成持續旋轉的烈焰區域，持續3回合
第二輪中速校準：每回合每名目標最多受D = INT × 4 + 5d10點火傷，持續3回合；同一目標每回合只結算一次。若施法者失去專注，風暴於該回合結束。

### 執行規格
```json
{
  "mp_cost": 45,
  "targeting": {
    "mode": "location_or_entity",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "summon_entity_template",
    "ownership_and_turn_order",
    "map_placement_and_collision",
    "duration_death_and_cleanup"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "召喚",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "summon_entity_template",
    "ownership_and_turn_order",
    "map_placement_and_collision",
    "duration_death_and_cleanup"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "吟唱1回合，施法者在指定位置召喚一場半徑4公尺的火焰風暴，形成持續旋轉的烈焰區域，持續3回合\n第二輪中速校準：每回合每名目標最多受D = INT × 4 + 5d10點火傷，持續3回合；同一目標每回合只結算一次。若施法者失去專注，風暴於該回合結束。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 焰湧（SPELL-FIR-011）

- 階級：C；分類：增益／減益；MP：16；來源射程：未指定
- 規格版本：8；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
點燃半徑五公尺內的生物並附加破甲效果
半徑5公尺內目標進行CON或對應防禦判定；失敗附加餘燼2回合，每回合3點灼傷，並使護甲提供的物理減傷降低2點（最低0）。同一目標不疊加。

### 執行規格
```json
{
  "mp_cost": 16,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "stat_or_defense_magnitude",
    "duration_and_tick_timing",
    "stack_refresh_and_dispel_rules",
    "resistance_or_activation_conditions"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "增益／減益",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "stat_or_defense_magnitude",
    "duration_and_tick_timing",
    "stack_refresh_and_dispel_rules",
    "resistance_or_activation_conditions"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "點燃半徑五公尺內的生物並附加破甲效果\n半徑5公尺內目標進行CON或對應防禦判定；失敗附加餘燼2回合，每回合3點灼傷，並使護甲提供的物理減傷降低2點（最低0）。同一目標不疊加。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 熾燃升騰（SPELL-FIR-012）

- 階級：B；分類：召喚；MP：36；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
施法者召喚數道巨大的火焰柱，從地面向上猛烈竄升，可在自身周圍環繞或圍困敵人
建議每根火柱造成D = INT × 4 + 5d10點火傷，最多同時3根；每根直徑1公尺、高4公尺。指定位置生成需可見或已知；被火柱命中者可閃避，火柱不永久困住目標。

### 執行規格
```json
{
  "mp_cost": 36,
  "targeting": {
    "mode": "location_or_entity",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "summon_entity_template",
    "ownership_and_turn_order",
    "map_placement_and_collision",
    "duration_death_and_cleanup"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "召喚",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "summon_entity_template",
    "ownership_and_turn_order",
    "map_placement_and_collision",
    "duration_death_and_cleanup"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "施法者召喚數道巨大的火焰柱，從地面向上猛烈竄升，可在自身周圍環繞或圍困敵人\n建議每根火柱造成D = INT × 4 + 5d10點火傷，最多同時3根；每根直徑1公尺、高4公尺。指定位置生成需可見或已知；被火柱命中者可閃避，火柱不永久困住目標。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 焚空（SPELL-FIR-013）

- 階級：A；分類：持續傷害；MP：80；來源射程：未指定
- 規格版本：6；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=7；INT係數=9；骰式=10d12

### 原始效果
吟唱1回合，施法者選定一片半徑20公尺區域，使其上空的火元素大量聚集並進入持續燃燒狀態，限制敵方飛行與空中移動，持續3回合
半徑20公尺空域、持續3回合；飛行移動距離降低50%。室內/有頂遮蔽處不受影響。
每回合結算：D = B(7) + INT × 9 + 10d12；預設每回合重新擲骰，除非效果另有註明。
。

### 執行規格
```json
{
  "mp_cost": 80,
  "targeting": {
    "mode": "gm_adjudicated",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "tick_damage_formula",
    "tick_timing",
    "duration_and_stack_policy",
    "interruption_and_early_expiry"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "持續傷害",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "cast_range_or_area_origin",
    "tick_damage_formula",
    "tick_timing",
    "duration_and_stack_policy",
    "interruption_and_early_expiry"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "吟唱1回合，施法者選定一片半徑20公尺區域，使其上空的火元素大量聚集並進入持續燃燒狀態，限制敵方飛行與空中移動，持續3回合\n半徑20公尺空域、持續3回合；飛行移動距離降低50%。室內/有頂遮蔽處不受影響。\n每回合結算：D = B(7) + INT × 9 + 10d12；預設每回合重新擲骰，除非效果另有註明。\n。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 照明術（SPELL-HOL-001）

- 階級：E-；分類：功能／輔助；MP：1；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
光球照亮半徑5公尺，持續10分鐘；不造成傷害，可被遮蔽或熄滅。

### 執行規格
```json
{
  "mp_cost": 1,
  "targeting": {
    "mode": "gm_adjudicated",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "target_scope_and_range",
    "world_state_interaction_contract",
    "detection_privacy_and_failure_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "功能／輔助",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "target_scope_and_range",
    "world_state_interaction_contract",
    "detection_privacy_and_failure_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "光球照亮半徑5公尺，持續10分鐘；不造成傷害，可被遮蔽或熄滅。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 治療術（SPELL-HOL-002）

- 階級：C；分類：治療；MP：12；來源射程：未指定
- 規格版本：5；狀態：specified；Validator：通過
- 原始傷害欄位：B=0；INT係數=2；骰式=3d8

### 原始效果
C級基準消耗12 MP，單體回復14 HP；若需治療更多HP，應使用更高階法術或延長施法時間。不可超過目標最大HP。
治療量 = 固定值（B） + INT × 2 + 3d8（每次施放擲骰）；不得超過目標最大HP。

### 執行規格
```json
{
  "mp_cost": 12,
  "targeting": {
    "mode": "single_target",
    "selection_policy": "human_gm_selects_a_valid_living_target",
    "requires_map_position": false
  },
  "design_notes": "Source text defines C-rank healing as 14 HP for 12 MP. Fixed 14 HP is used; no unsupported formula is substituted. Target must be selected by the human GM. Range/line-of-sight remain GM adjudicated until a specific range is supplied; AI must not invent a target or range.",
  "range_meters": null,
  "missing_fields": [],
  "schema_version": "1.0",
  "execution_policy": "independent_review_required",
  "action_point_cost": 2,
  "effect_components": [
    {
      "runtime": {
        "amount": 14,
        "source_id": "SPELL-HOL-002",
        "effect_type": "heal"
      },
      "effect_key": "heal",
      "component_key": "healing",
      "missing_fields": [],
      "execution_allowed": true,
      "resolved_parameters": {
        "amount": 14,
        "source_id": "SPELL-HOL-002"
      }
    }
  ],
  "execution_allowed": false,
  "source_spell_type": "治療",
  "source_effect_description": "C級基準消耗12 MP，單體回復14 HP；若需治療更多HP，應使用更高階法術或延長施法時間。不可超過目標最大HP。\n治療量 = 固定值（B） + INT × 2 + 3d8（每次施放擲骰）；不得超過目標最大HP。"
}
```

### 驗證阻擋
- 無

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 淨化術（SPELL-HOL-003）

- 階級：C；分類：控制；MP：16；來源射程：未指定
- 規格版本：5；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
C級消耗16 MP，解除最多2個可解除的負面狀態；不能解除死亡、斷肢、永久詛咒、EX/概念效果。若解除控制中的狀態，施法需消耗主要行動。

### 執行規格
```json
{
  "mp_cost": 16,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "resistance_formula",
    "control_condition_effects",
    "duration_and_break_conditions"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "控制",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "cast_range_or_area_origin",
    "resistance_formula",
    "control_condition_effects",
    "duration_and_break_conditions"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "C級消耗16 MP，解除最多2個可解除的負面狀態；不能解除死亡、斷肢、永久詛咒、EX/概念效果。若解除控制中的狀態，施法需消耗主要行動。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 聖化（SPELL-HOL-004）

- 階級：D；分類：功能／輔助；MP：7；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
等級D、消耗7 MP；附魔1件物品5回合。神聖法術效果+10%（向下取整），接觸不死生物額外造成3點神聖傷害；同一物品不可重複附魔。

### 執行規格
```json
{
  "mp_cost": 7,
  "targeting": {
    "mode": "gm_adjudicated",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "target_scope_and_range",
    "world_state_interaction_contract",
    "detection_privacy_and_failure_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "功能／輔助",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "target_scope_and_range",
    "world_state_interaction_contract",
    "detection_privacy_and_failure_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "等級D、消耗7 MP；附魔1件物品5回合。神聖法術效果+10%（向下取整），接觸不死生物額外造成3點神聖傷害；同一物品不可重複附魔。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 天國神判（SPELL-HOL-005）

- 階級：EX；分類：護盾；MP：777；來源射程：未指定
- 規格版本：3；狀態：gm_only；Validator：未通過
- 原始傷害欄位：B=0；INT係數=—；骰式=個別設計

### 原始效果
EX效果仍屬論外，不納入一般平衡。需由GM事先界定「善良者」與「罪惡」判定；300%生命上限護盾及全屬性+100%僅能作劇情/世界級事件效果，不能作一般遭遇可反覆使用的戰鬥增益。
護盾採EX／特殊等級個別設計，不套用通用公式。

### 執行規格
```json
{
  "mp_cost": 777,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "shield_capacity_formula",
    "damage_absorption_order",
    "stack_policy_and_duration",
    "break_and_dispel_rules"
  ],
  "schema_version": "1.0",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "護盾",
  "source_effect_description": "EX效果仍屬論外，不納入一般平衡。需由GM事先界定「善良者」與「罪惡」判定；300%生命上限護盾及全屬性+100%僅能作劇情/世界級事件效果，不能作一般遭遇可反覆使用的戰鬥增益。\n護盾採EX／特殊等級個別設計，不套用通用公式。"
}
```

### 驗證阻擋
- GM-only 技能不可自動執行
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 薩埵十二惡皆空（SPELL-HOL-006）

- 階級：A+；分類：護盾；MP：110；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=0；INT係數=12；骰式=12d20

### 原始效果
不得維持「抵擋一切」的絕對免疫。改為蓮花屏障最多吸收全隊合計40點傷害，或抵擋最多2次命中，持續3回合；兩種方案擇一，屏障耗盡即消失。
護盾吸收量 = 固定值（B） + INT × 12 + 12d20（每次施放擲骰）；護盾耗盡或持續時間結束時消失。

### 執行規格
```json
{
  "mp_cost": 110,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "shield_capacity_formula",
    "damage_absorption_order",
    "stack_policy_and_duration",
    "break_and_dispel_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "護盾",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "shield_capacity_formula",
    "damage_absorption_order",
    "stack_policy_and_duration",
    "break_and_dispel_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "不得維持「抵擋一切」的絕對免疫。改為蓮花屏障最多吸收全隊合計40點傷害，或抵擋最多2次命中，持續3回合；兩種方案擇一，屏障耗盡即消失。\n護盾吸收量 = 固定值（B） + INT × 12 + 12d20（每次施放擲骰）；護盾耗盡或持續時間結束時消失。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 寒冰箭（SPELL-ICE-001）

- 階級：D；分類：直接傷害；MP：6；來源射程：未指定
- 規格版本：7；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=4；INT係數=1；骰式=2d6

### 原始效果
命中5點冰傷；目標移動速度降低20%，持續1回合。減速不疊加。
單次命中：D = B(4) + INT × 1 + 2d6。

### 執行規格
```json
{
  "mp_cost": 6,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "4.0+INT*1.0+2d6"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "magic",
        "component_key": "spell_ice_001_direct_damage",
        "damage_element": "ice"
      }
    ],
    "schema_version": "1.0"
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。 Range assistant_default: ICE-001 10m based on basic elemental projectile; LGT-004 15m based on the same lightning projectile family; LGT-007 20m for a high-tier lightning strike. All require independent review.",
  "range_meters": 10,
  "missing_fields": [
    "slow_rider_effect_runtime"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [
    {
      "runtime": {
        "source_id": "SPELL-ICE-001",
        "expression": "4.0+INT*1.0+2d6",
        "effect_type": "damage",
        "damage_class": "magic",
        "damage_element": "ice"
      },
      "effect_key": "damage",
      "component_key": "spell_ice_001_direct_damage",
      "missing_fields": [],
      "execution_allowed": true,
      "resolved_parameters": {
        "amount": "4.0+INT*1.0+2d6",
        "source_id": "SPELL-ICE-001",
        "damage_class": "magic",
        "damage_element_for_magic": "ice"
      }
    }
  ],
  "execution_allowed": false,
  "source_spell_type": "直接傷害",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "cast_range_or_area_origin"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "命中5點冰傷；目標移動速度降低20%，持續1回合。減速不疊加。\n單次命中：D = B(4) + INT × 1 + 2d6。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 冰霜新星（SPELL-ICE-002）

- 階級：C+；分類：範圍傷害；MP：30；來源射程：未指定
- 規格版本：5；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=7；INT係數=2.5；骰式=4d8

### 原始效果
12公尺作施法影響範圍，凍結效果改為最多1回合且每名目標可用CON抵抗；目標受到任何傷害後可立即重作抵抗。每名目標每次施法最多被凍結一次。
每名目標分別結算：D = B(7) + INT × 2.5 + 4d8；每名目標各自擲骰。

### 執行規格
```json
{
  "mp_cost": 30,
  "targeting": {
    "mode": "multi_target",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "area_shape_and_grid_footprint",
    "per_target_hit_and_damage_resolution",
    "ally_caster_exclusion_and_cover_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "範圍傷害",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "cast_range_or_area_origin",
    "area_shape_and_radius",
    "grid_target_selection",
    "per_target_hit_and_damage_resolution",
    "ally_caster_exclusion_and_cover_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "12公尺作施法影響範圍，凍結效果改為最多1回合且每名目標可用CON抵抗；目標受到任何傷害後可立即重作抵抗。每名目標每次施法最多被凍結一次。\n每名目標分別結算：D = B(7) + INT × 2.5 + 4d8；每名目標各自擲骰。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 寒冰屏障（SPELL-ICE-003）

- 階級：B；分類：護盾；MP：36；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=0；INT係數=4；骰式=5d10

### 原始效果
護盾吸收上限30點，持續2回合；護盾期間仍不能攻擊、移動、施法或使用物品。傷害吸收完畢立即解除，不提供對控制/狀態效果的全面免疫。
護盾吸收量 = 固定值（B） + INT × 4 + 5d10（每次施放擲骰）；護盾耗盡或持續時間結束時消失。

### 執行規格
```json
{
  "mp_cost": 36,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "shield_capacity_formula",
    "damage_absorption_order",
    "stack_policy_and_duration",
    "break_and_dispel_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "護盾",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "shield_capacity_formula",
    "damage_absorption_order",
    "stack_policy_and_duration",
    "break_and_dispel_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "護盾吸收上限30點，持續2回合；護盾期間仍不能攻擊、移動、施法或使用物品。傷害吸收完畢立即解除，不提供對控制/狀態效果的全面免疫。\n護盾吸收量 = 固定值（B） + INT × 4 + 5d10（每次施放擲骰）；護盾耗盡或持續時間結束時消失。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 結冰（SPELL-ICE-004）

- 階級：D-；分類：控制；MP：4；來源射程：未指定
- 規格版本：5；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
結冰水面最多5平方公尺；連結水之鎖時束縛效果+30%（明確為掙脫難度，不是傷害），潮濕目標移速-20%、閃避-10%持續1回合。對泥沼可禁錮1回合，成功後泥沼消失。

### 執行規格
```json
{
  "mp_cost": 4,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "resistance_formula",
    "control_condition_effects",
    "duration_and_break_conditions"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "控制",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "cast_range_or_area_origin",
    "resistance_formula",
    "control_condition_effects",
    "duration_and_break_conditions"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "結冰水面最多5平方公尺；連結水之鎖時束縛效果+30%（明確為掙脫難度，不是傷害），潮濕目標移速-20%、閃避-10%持續1回合。對泥沼可禁錮1回合，成功後泥沼消失。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 凝結（SPELL-ICE-005）

- 階級：E-；分類：功能／輔助；MP：1；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
最多使1平方公尺水面結冰；不造成直接傷害，冰面可因熱源/重擊融化或破裂。

### 執行規格
```json
{
  "mp_cost": 1,
  "targeting": {
    "mode": "gm_adjudicated",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "target_scope_and_range",
    "world_state_interaction_contract",
    "detection_privacy_and_failure_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "功能／輔助",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "target_scope_and_range",
    "world_state_interaction_contract",
    "detection_privacy_and_failure_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "最多使1平方公尺水面結冰；不造成直接傷害，冰面可因熱源/重擊融化或破裂。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 凝結之氣（SPELL-ICE-006）

- 階級：E；分類：召喚；MP：2；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
半徑3公尺、持續2回合；降低局部溫度，不直接造成傷害。可使裸露液體降溫，無法瞬間凍結大型水體。

### 執行規格
```json
{
  "mp_cost": 2,
  "targeting": {
    "mode": "location_or_entity",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "summon_entity_template",
    "ownership_and_turn_order",
    "map_placement_and_collision",
    "duration_death_and_cleanup"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "召喚",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "summon_entity_template",
    "ownership_and_turn_order",
    "map_placement_and_collision",
    "duration_death_and_cleanup"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "半徑3公尺、持續2回合；降低局部溫度，不直接造成傷害。可使裸露液體降溫，無法瞬間凍結大型水體。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 零度扼殺（SPELL-ICE-007）

- 階級：B；分類：持續傷害；MP：36；來源射程：未指定
- 規格版本：6；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=5；INT係數=4；骰式=5d10

### 原始效果
單體持續3回合；每回合造成5點冰傷。目標每回合可用CON抵抗，成功則該回合不累積冰封；火系攻擊命中可提前解除冰封。
每回合結算：D = B(5) + INT × 4 + 5d10；預設每回合重新擲骰，除非效果另有註明。
每回合重新擲骰。

### 執行規格
```json
{
  "mp_cost": 36,
  "targeting": {
    "mode": "gm_adjudicated",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "tick_damage_formula",
    "tick_timing",
    "duration_and_stack_policy",
    "interruption_and_early_expiry"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "持續傷害",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "cast_range_or_area_origin",
    "tick_damage_formula",
    "tick_timing",
    "duration_and_stack_policy",
    "interruption_and_early_expiry"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "單體持續3回合；每回合造成5點冰傷。目標每回合可用CON抵抗，成功則該回合不累積冰封；火系攻擊命中可提前解除冰封。\n每回合結算：D = B(5) + INT × 4 + 5d10；預設每回合重新擲骰，除非效果另有註明。\n每回合重新擲骰。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 電弧（SPELL-LGT-001）

- 階級：E；分類：直接傷害；MP：2；來源射程：8
- 規格版本：5；狀態：specified；Validator：通過
- 原始傷害欄位：B=2；INT係數=0.4；骰式=1d6

### 原始效果
命中2點雷傷；射程8公尺，不附加麻痺或只在自然骰高結果時造成輕微失衡。
單次命中：D = B(2) + INT × 0.4 + 1d6。

### 執行規格
```json
{
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "2+INT*0.4+1d6"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "magic",
        "component_key": "spell_lgt_001_direct_damage",
        "damage_element": "lightning"
      }
    ],
    "schema_version": "1.0"
  },
  "design_notes": "AP 2 is an assistant_default based on the existing cast_character_spell default; source MP cost is 2. The optional slight-imbalance rider is not auto-executed because the original description does not define the natural-roll threshold or duration; GM adjudication only. No paralysis is added.",
  "range_meters": 8,
  "missing_fields": [],
  "schema_version": "1.0",
  "action_point_cost": 2,
  "effect_components": [
    {
      "runtime": {
        "source_id": "SPELL-LGT-001",
        "expression": "2+INT*0.4+1d6",
        "effect_type": "damage",
        "damage_class": "magic",
        "range_meters": 8,
        "damage_element": "lightning"
      },
      "effect_key": "damage",
      "component_key": "spell_lgt_001_direct_damage",
      "missing_fields": [],
      "execution_allowed": true,
      "resolved_parameters": {
        "amount": "2+INT*0.4+1d6",
        "source_id": "SPELL-LGT-001",
        "damage_class": "magic",
        "range_meters": 8,
        "damage_element_for_magic": "lightning"
      }
    }
  ],
  "execution_allowed": false
}
```

### 驗證阻擋
- 無

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 千雷怒嘯（SPELL-LGT-002）

- 階級：A；分類：持續傷害；MP：80；來源射程：未指定
- 規格版本：5；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=8；INT係數=9；骰式=10d12

### 原始效果
每名目標每回合最多受到一次雷擊，每次5點雷傷，持續2回合；麻痺每回合最多判定一次且可用CON抵抗。移出區域或進入完整遮蔽可避免後續雷擊。
每回合結算：D = B(8) + INT × 9 + 10d12；預設每回合重新擲骰，除非效果另有註明。
每回合重新擲骰。

### 執行規格
```json
{
  "mp_cost": 80,
  "targeting": {
    "mode": "gm_adjudicated",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "tick_damage_formula",
    "tick_timing",
    "duration_and_stack_policy",
    "interruption_and_early_expiry"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "持續傷害",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "cast_range_or_area_origin",
    "tick_damage_formula",
    "tick_timing",
    "duration_and_stack_policy",
    "interruption_and_early_expiry"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "每名目標每回合最多受到一次雷擊，每次5點雷傷，持續2回合；麻痺每回合最多判定一次且可用CON抵抗。移出區域或進入完整遮蔽可避免後續雷擊。\n每回合結算：D = B(8) + INT × 9 + 10d12；預設每回合重新擲骰，除非效果另有註明。\n每回合重新擲骰。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 閃電箭（SPELL-LGT-003）

- 階級：D；分類：直接傷害；MP：6；來源射程：15
- 規格版本：5；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=4；INT係數=1；骰式=2d6

### 原始效果
命中4點雷傷；射程15公尺，麻痺需CON判定，失敗則下一次反應/移動受限，不使目標整回合無法行動。
單次命中：D = B(4) + INT × 1 + 2d6。

### 執行規格
```json
{
  "mp_cost": 6,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "4.0+INT*1.0+2d6"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "magic",
        "component_key": "spell_lgt_003_direct_damage",
        "damage_element": "lightning"
      }
    ],
    "schema_version": "1.0"
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": 15,
  "missing_fields": [
    "paralysis_resistance_and_action_restriction_runtime"
  ],
  "schema_version": "1.0",
  "action_point_cost": 2,
  "effect_components": [
    {
      "runtime": {
        "source_id": "SPELL-LGT-003",
        "expression": "4.0+INT*1.0+2d6",
        "effect_type": "damage",
        "damage_class": "magic",
        "range_meters": 15,
        "damage_element": "lightning"
      },
      "effect_key": "damage",
      "component_key": "spell_lgt_003_direct_damage",
      "missing_fields": [],
      "execution_allowed": true,
      "resolved_parameters": {
        "amount": "4.0+INT*1.0+2d6",
        "source_id": "SPELL-LGT-003",
        "damage_class": "magic",
        "range_meters": 15,
        "damage_element_for_magic": "lightning"
      }
    }
  ],
  "execution_allowed": false,
  "source_spell_type": "直接傷害",
  "source_effect_description": "命中4點雷傷；射程15公尺，麻痺需CON判定，失敗則下一次反應/移動受限，不使目標整回合無法行動。\n單次命中：D = B(4) + INT × 1 + 2d6。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 閃電鏈（SPELL-LGT-004）

- 階級：C；分類：直接傷害；MP：16；來源射程：未指定
- 規格版本：7；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=7；INT係數=2；骰式=3d8

### 原始效果
第一目標受7點雷傷，最多跳躍2次；每次跳躍傷害降低至前一目標的50%（向上取整），跳躍距離3公尺。麻痺分別判定。
單次命中：D = B(7) + INT × 2 + 3d8。

### 執行規格
```json
{
  "mp_cost": 16,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "7.0+INT*2.0+3d8"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "magic",
        "component_key": "spell_lgt_004_direct_damage",
        "damage_element": "lightning"
      }
    ],
    "schema_version": "1.0"
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。 Range assistant_default: ICE-001 10m based on basic elemental projectile; LGT-004 15m based on the same lightning projectile family; LGT-007 20m for a high-tier lightning strike. All require independent review.",
  "range_meters": 15,
  "missing_fields": [
    "chain_target_selection_and_falloff_runtime"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [
    {
      "runtime": {
        "source_id": "SPELL-LGT-004",
        "expression": "7.0+INT*2.0+3d8",
        "effect_type": "damage",
        "damage_class": "magic",
        "damage_element": "lightning"
      },
      "effect_key": "damage",
      "component_key": "spell_lgt_004_direct_damage",
      "missing_fields": [],
      "execution_allowed": true,
      "resolved_parameters": {
        "amount": "7.0+INT*2.0+3d8",
        "source_id": "SPELL-LGT-004",
        "damage_class": "magic",
        "damage_element_for_magic": "lightning"
      }
    }
  ],
  "execution_allowed": false,
  "source_spell_type": "直接傷害",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "cast_range_or_area_origin"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "第一目標受7點雷傷，最多跳躍2次；每次跳躍傷害降低至前一目標的50%（向上取整），跳躍距離3公尺。麻痺分別判定。\n單次命中：D = B(7) + INT × 2 + 3d8。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 落雷術（SPELL-LGT-005）

- 階級：C；分類：範圍傷害；MP：16；來源射程：未指定
- 規格版本：5；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=9；INT係數=2；骰式=3d8

### 原始效果
指定位置半徑1公尺，每名目標受9點雷傷；需視線或明確定位，麻痺需CON判定。室內可施放但遮蔽可提供防護。
每名目標分別結算：D = B(9) + INT × 2 + 3d8；每名目標各自擲骰。

### 執行規格
```json
{
  "mp_cost": 16,
  "targeting": {
    "mode": "multi_target",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "area_shape_and_grid_footprint",
    "per_target_hit_and_damage_resolution",
    "ally_caster_exclusion_and_cover_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "範圍傷害",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "cast_range_or_area_origin",
    "area_shape_and_radius",
    "grid_target_selection",
    "per_target_hit_and_damage_resolution",
    "ally_caster_exclusion_and_cover_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "指定位置半徑1公尺，每名目標受9點雷傷；需視線或明確定位，麻痺需CON判定。室內可施放但遮蔽可提供防護。\n每名目標分別結算：D = B(9) + INT × 2 + 3d8；每名目標各自擲骰。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 充能（SPELL-LGT-006）

- 階級：B；分類：增益／減益；MP：36；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
移動速度加成下修為30%、造成傷害提高15%、吟唱時間最多減少1回合，持續3回合；施法者每回合最多施放一次非吟唱法術。結束後疲勞懲罰持續2回合，避免增益期過度爆發。

### 執行規格
```json
{
  "mp_cost": 36,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "stat_or_defense_magnitude",
    "duration_and_tick_timing",
    "stack_refresh_and_dispel_rules",
    "resistance_or_activation_conditions"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "增益／減益",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "stat_or_defense_magnitude",
    "duration_and_tick_timing",
    "stack_refresh_and_dispel_rules",
    "resistance_or_activation_conditions"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "移動速度加成下修為30%、造成傷害提高15%、吟唱時間最多減少1回合，持續3回合；施法者每回合最多施放一次非吟唱法術。結束後疲勞懲罰持續2回合，避免增益期過度爆發。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 雷神天明閃（SPELL-LGT-007）

- 階級：A+；分類：直接傷害；MP：110；來源射程：未指定
- 規格版本：8；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=22；INT係數=12；骰式=12d20

### 原始效果
傷害18點；移除「無法閃避」的絕對描述，改為極難閃避但可用反應/掩體/反制應對。穿透只作用於一般護甲，不穿透無敵、EX防護或概念級防禦；麻痺需CON抵抗。
單次命中：D = B(22) + INT × 12 + 12d20。

### 執行規格
```json
{
  "mp_cost": 110,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "22.0+INT*12.0+12d20"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "magic",
        "component_key": "spell_lgt_007_direct_damage",
        "damage_element": "lightning"
      }
    ],
    "schema_version": "1.0"
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。 Range assistant_default: ICE-001 10m based on basic elemental projectile; LGT-004 15m based on the same lightning projectile family; LGT-007 20m for a high-tier lightning strike. All require independent review.",
  "range_meters": 20,
  "missing_fields": [
    "armor_penetration_scope_and_paralysis_resistance_runtime"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [
    {
      "runtime": {
        "source_id": "SPELL-LGT-007",
        "expression": "22.0+INT*12.0+12d20",
        "effect_type": "damage",
        "damage_class": "magic",
        "damage_element": "lightning"
      },
      "effect_key": "damage",
      "component_key": "spell_lgt_007_direct_damage",
      "missing_fields": [],
      "execution_allowed": true,
      "resolved_parameters": {
        "amount": "22.0+INT*12.0+12d20",
        "source_id": "SPELL-LGT-007",
        "damage_class": "magic",
        "damage_element_for_magic": "lightning"
      }
    }
  ],
  "execution_allowed": false,
  "source_spell_type": "直接傷害",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "cast_range_or_area_origin"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "傷害18點；移除「無法閃避」的絕對描述，改為極難閃避但可用反應/掩體/反制應對。穿透只作用於一般護甲，不穿透無敵、EX防護或概念級防禦；麻痺需CON抵抗。\n單次命中：D = B(22) + INT × 12 + 12d20。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 土牆（SPELL-NAT-001）

- 階級：C-；分類：召喚；MP：12；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
土牆長5公尺、高3公尺、厚0.5公尺，持續5回合或被摧毀；牆體耐久20。完全阻擋視線及一般直線投射物，可攀越/破壞；大型牆需額外MP。

### 執行規格
```json
{
  "mp_cost": 12,
  "targeting": {
    "mode": "location_or_entity",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "summon_entity_template",
    "ownership_and_turn_order",
    "map_placement_and_collision",
    "duration_death_and_cleanup"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "召喚",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "summon_entity_template",
    "ownership_and_turn_order",
    "map_placement_and_collision",
    "duration_death_and_cleanup"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "土牆長5公尺、高3公尺、厚0.5公尺，持續5回合或被摧毀；牆體耐久20。完全阻擋視線及一般直線投射物，可攀越/破壞；大型牆需額外MP。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 大地傀儡（SPELL-NAT-002）

- 階級：C+；分類：召喚；MP：20；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
召喚物HP 25、每次攻擊5點傷害、移動速度等同一般人；持續5回合或HP歸零。每位施法者最多維持1隻；傀儡每回合執行一次粗略指令。

### 執行規格
```json
{
  "mp_cost": 20,
  "targeting": {
    "mode": "location_or_entity",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "summon_entity_template",
    "ownership_and_turn_order",
    "map_placement_and_collision",
    "duration_death_and_cleanup"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "召喚",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "summon_entity_template",
    "ownership_and_turn_order",
    "map_placement_and_collision",
    "duration_death_and_cleanup"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "召喚物HP 25、每次攻擊5點傷害、移動速度等同一般人；持續5回合或HP歸零。每位施法者最多維持1隻；傀儡每回合執行一次粗略指令。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 浩然森羅（SPELL-NAT-003）

- 階級：A；分類：治療；MP：80；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=0；INT係數=9；骰式=10d12

### 原始效果
臨時護盾下修為最大HP的20%；每回合治療最大HP的3%，持續5回合（總治療上限15%）。護盾不疊加；離開領域後持續治療停止，已獲護盾保留至耗盡或法術結束。
治療量 = 固定值（B） + INT × 9 + 10d12（每次施放擲骰）；不得超過目標最大HP。

### 執行規格
```json
{
  "mp_cost": 80,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "healing_amount_formula",
    "target_and_range",
    "overheal_and_dead_target_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "治療",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "healing_amount_formula",
    "target_and_range",
    "overheal_and_dead_target_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "臨時護盾下修為最大HP的20%；每回合治療最大HP的3%，持續5回合（總治療上限15%）。護盾不疊加；離開領域後持續治療停止，已獲護盾保留至耗盡或法術結束。\n治療量 = 固定值（B） + INT × 9 + 10d12（每次施放擲骰）；不得超過目標最大HP。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 青山不語（SPELL-NAT-004）

- 階級：B；分類：增益／減益；MP：36；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
25%減傷持續3回合，單體；不得與其他全傷害減免直接相乘，採最高單一減傷值。打斷/擊退抗性只提供一次額外抵抗，不是完全免疫。

### 執行規格
```json
{
  "mp_cost": 36,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "stat_or_defense_magnitude",
    "duration_and_tick_timing",
    "stack_refresh_and_dispel_rules",
    "resistance_or_activation_conditions"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "增益／減益",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "stat_or_defense_magnitude",
    "duration_and_tick_timing",
    "stack_refresh_and_dispel_rules",
    "resistance_or_activation_conditions"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "25%減傷持續3回合，單體；不得與其他全傷害減免直接相乘，採最高單一減傷值。打斷/擊退抗性只提供一次額外抵抗，不是完全免疫。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 藤鞭（SPELL-NAT-005）

- 階級：E；分類：召喚；MP：2；來源射程：5
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
命中2點物理傷害；藤蔓射程5公尺，可作簡單攀附/拉動小型物件，不自動束縛生物。

### 執行規格
```json
{
  "mp_cost": 2,
  "targeting": {
    "mode": "location_or_entity",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": 5,
  "missing_fields": [
    "summon_entity_template",
    "ownership_and_turn_order",
    "map_placement_and_collision",
    "duration_death_and_cleanup"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "召喚",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "summon_entity_template",
    "ownership_and_turn_order",
    "map_placement_and_collision",
    "duration_death_and_cleanup"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "命中2點物理傷害；藤蔓射程5公尺，可作簡單攀附/拉動小型物件，不自動束縛生物。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 岩崩（SPELL-NAT-006）

- 階級：D+；分類：範圍傷害；MP：8；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=6；INT係數=1.25；骰式=2d8

### 原始效果
半徑3公尺，每名目標受6點物理傷害；失衡/暈眩需DEX判定，失敗只使其下一次行動判定-1，不直接失去整回合。
每名目標分別結算：D = B(6) + INT × 1.25 + 2d8；每名目標各自擲骰。

### 執行規格
```json
{
  "mp_cost": 8,
  "targeting": {
    "mode": "multi_target",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "area_shape_and_grid_footprint",
    "per_target_hit_and_damage_resolution",
    "ally_caster_exclusion_and_cover_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "範圍傷害",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "cast_range_or_area_origin",
    "area_shape_and_radius",
    "grid_target_selection",
    "per_target_hit_and_damage_resolution",
    "ally_caster_exclusion_and_cover_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "半徑3公尺，每名目標受6點物理傷害；失衡/暈眩需DEX判定，失敗只使其下一次行動判定-1，不直接失去整回合。\n每名目標分別結算：D = B(6) + INT × 1.25 + 2d8；每名目標各自擲骰。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 枯海狂沙（SPELL-NAT-007）

- 階級：B；分類：召喚；MP：36；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
半徑10公尺、持續3回合；每回合暴露目標受4點磨蝕傷害；視線內遠程攻擊判定-2。裝備不自動損壞，需在沙暴結束後另作耐久判定。

### 執行規格
```json
{
  "mp_cost": 36,
  "targeting": {
    "mode": "location_or_entity",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "summon_entity_template",
    "ownership_and_turn_order",
    "map_placement_and_collision",
    "duration_death_and_cleanup"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "召喚",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "summon_entity_template",
    "ownership_and_turn_order",
    "map_placement_and_collision",
    "duration_death_and_cleanup"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "半徑10公尺、持續3回合；每回合暴露目標受4點磨蝕傷害；視線內遠程攻擊判定-2。裝備不自動損壞，需在沙暴結束後另作耐久判定。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 地震（SPELL-NAT-008）

- 階級：C+；分類：範圍傷害；MP：20；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=7；INT係數=2.5；骰式=4d8

### 原始效果
半徑5公尺，每名接地目標受7點震擊傷害並進行DEX判定，失敗則倒地；飛行目標不受地面震動傷害。建築/障礙物依耐久另行結算。
每名目標分別結算：D = B(7) + INT × 2.5 + 4d8；每名目標各自擲骰。

### 執行規格
```json
{
  "mp_cost": 20,
  "targeting": {
    "mode": "multi_target",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "area_shape_and_grid_footprint",
    "per_target_hit_and_damage_resolution",
    "ally_caster_exclusion_and_cover_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "範圍傷害",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "cast_range_or_area_origin",
    "area_shape_and_radius",
    "grid_target_selection",
    "per_target_hit_and_damage_resolution",
    "ally_caster_exclusion_and_cover_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "半徑5公尺，每名接地目標受7點震擊傷害並進行DEX判定，失敗則倒地；飛行目標不受地面震動傷害。建築/障礙物依耐久另行結算。\n每名目標分別結算：D = B(7) + INT × 2.5 + 4d8；每名目標各自擲骰。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 萬咒皆終（SPELL-OTH-001）

- 階級：EX；分類：規則干涉；MP：未指定；來源射程：未指定
- 規格版本：3；狀態：gm_only；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
禁魔區維持EX規格。一般法術可被壓制/驅散，但已完成的永久附魔、神授權能、EX/概念效果不應自動全部消失；需逐項由GM裁定。

### 執行規格
```json
{
  "mp_cost": null,
  "targeting": {
    "mode": "gm_adjudicated",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "explicit_rule_scope",
    "authority_and_conflict_resolution",
    "duration_and_reversal_conditions"
  ],
  "schema_version": "1.0",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "規則干涉",
  "source_effect_description": "禁魔區維持EX規格。一般法術可被壓制/驅散，但已完成的永久附魔、神授權能、EX/概念效果不應自動全部消失；需逐項由GM裁定。"
}
```

### 驗證阻擋
- GM-only 技能不可自動執行
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 影斗篷（SPELL-SHD-001）

- 階級：D；分類：功能／輔助；MP：7；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
持續2次敏捷相關判定；改以施法者INT修正值替代DEX修正值，不替代DEX原始值，也不影響非判定性移動/閃避。

### 執行規格
```json
{
  "mp_cost": 7,
  "targeting": {
    "mode": "gm_adjudicated",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "target_scope_and_range",
    "world_state_interaction_contract",
    "detection_privacy_and_failure_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "功能／輔助",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "target_scope_and_range",
    "world_state_interaction_contract",
    "detection_privacy_and_failure_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "持續2次敏捷相關判定；改以施法者INT修正值替代DEX修正值，不替代DEX原始值，也不影響非判定性移動/閃避。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 暗影之力（SPELL-SHD-002）

- 階級：D；分類：功能／輔助；MP：7；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
持續2次力量相關判定；改以施法者INT修正值替代STR修正值，不替代STR原始值，不影響負重或持續性力量效果。

### 執行規格
```json
{
  "mp_cost": 7,
  "targeting": {
    "mode": "gm_adjudicated",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "target_scope_and_range",
    "world_state_interaction_contract",
    "detection_privacy_and_failure_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "功能／輔助",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "target_scope_and_range",
    "world_state_interaction_contract",
    "detection_privacy_and_failure_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "持續2次力量相關判定；改以施法者INT修正值替代STR修正值，不替代STR原始值，不影響負重或持續性力量效果。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 亡者復甦（SPELL-SHD-003）

- 階級：C；分類：召喚；MP：16；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
召喚一具亡靈，HP 15、每次攻擊3點傷害，持續5回合；不得保留生前特殊能力。最多控制1具，屍體消耗。

### 執行規格
```json
{
  "mp_cost": 16,
  "targeting": {
    "mode": "location_or_entity",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "summon_entity_template",
    "ownership_and_turn_order",
    "map_placement_and_collision",
    "duration_death_and_cleanup"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "召喚",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "summon_entity_template",
    "ownership_and_turn_order",
    "map_placement_and_collision",
    "duration_death_and_cleanup"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "召喚一具亡靈，HP 15、每次攻擊3點傷害，持續5回合；不得保留生前特殊能力。最多控制1具，屍體消耗。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 靈魂石（SPELL-SHD-004）

- 階級：A；分類：功能／輔助；MP：80；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
預先標記單一目標1次；死亡後需屍體/靈魂仍完整且未被封印，施法者消耗80 MP使其復活，復活後回復最大HP 60%、最大MP 20%。每個目標每次冒險限觸發一次；不復活靈魂已消滅者。

### 執行規格
```json
{
  "mp_cost": 80,
  "targeting": {
    "mode": "gm_adjudicated",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "target_scope_and_range",
    "world_state_interaction_contract",
    "detection_privacy_and_failure_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "功能／輔助",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "target_scope_and_range",
    "world_state_interaction_contract",
    "detection_privacy_and_failure_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "預先標記單一目標1次；死亡後需屍體/靈魂仍完整且未被封印，施法者消耗80 MP使其復活，復活後回復最大HP 60%、最大MP 20%。每個目標每次冒險限觸發一次；不復活靈魂已消滅者。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 暗影箭（SPELL-SHD-005）

- 階級：D；分類：直接傷害；MP：6；來源射程：10
- 規格版本：6；狀態：specified；Validator：通過
- 原始傷害欄位：B=4；INT係數=1；骰式=2d6

### 原始效果
命中4點暗影傷害；射程10公尺，不附加額外控制。
單次命中：D = B(4) + INT × 1 + 2d6。

### 執行規格
```json
{
  "mp_cost": 6,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "4.0+INT*1.0+2d6"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "magic",
        "component_key": "spell_shd_005_direct_damage",
        "damage_element": "shadow"
      }
    ],
    "schema_version": "1.0"
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": 10,
  "missing_fields": [],
  "schema_version": "1.0",
  "action_point_cost": 2,
  "effect_components": [
    {
      "runtime": {
        "source_id": "SPELL-SHD-005",
        "expression": "4.0+INT*1.0+2d6",
        "effect_type": "damage",
        "damage_class": "magic",
        "range_meters": 10,
        "damage_element": "shadow"
      },
      "effect_key": "damage",
      "component_key": "spell_shd_005_direct_damage",
      "missing_fields": [],
      "execution_allowed": true,
      "resolved_parameters": {
        "amount": "4.0+INT*1.0+2d6",
        "source_id": "SPELL-SHD-005",
        "damage_class": "magic",
        "range_meters": 10,
        "damage_element_for_magic": "shadow"
      }
    }
  ],
  "execution_allowed": false,
  "source_spell_type": "直接傷害",
  "source_effect_description": "命中4點暗影傷害；射程10公尺，不附加額外控制。\n單次命中：D = B(4) + INT × 1 + 2d6。"
}
```

### 驗證阻擋
- 無

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 製作治療石（SPELL-SHD-006）

- 階級：D+；分類：治療；MP：8；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=0；INT係數=1.25；骰式=2d8

### 原始效果
每次製作消耗8 MP，產生1顆治療石；每名角色最多持有1顆，使用時回復最大HP的25%，戰鬥中使用消耗一次物品/行動。
治療量 = 固定值（B） + INT × 1.25 + 2d8（每次施放擲骰）；不得超過目標最大HP。

### 執行規格
```json
{
  "mp_cost": 8,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "healing_amount_formula",
    "target_and_range",
    "overheal_and_dead_target_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "治療",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "healing_amount_formula",
    "target_and_range",
    "overheal_and_dead_target_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "每次製作消耗8 MP，產生1顆治療石；每名角色最多持有1顆，使用時回復最大HP的25%，戰鬥中使用消耗一次物品/行動。\n治療量 = 固定值（B） + INT × 1.25 + 2d8（每次施放擲骰）；不得超過目標最大HP。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 製作靈魂之井（SPELL-SHD-007）

- 階級：B；分類：治療；MP：36；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=0；INT係數=4；骰式=5d10

### 原始效果
持續20回合，每4回合產生1顆，總計最多5顆；全隊共享產量，不能由每人各自領取5顆。治療石規則依製作治療石。
治療量 = 固定值（B） + INT × 4 + 5d10（每次施放擲骰）；不得超過目標最大HP。

### 執行規格
```json
{
  "mp_cost": 36,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "healing_amount_formula",
    "target_and_range",
    "overheal_and_dead_target_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "治療",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "healing_amount_formula",
    "target_and_range",
    "overheal_and_dead_target_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "持續20回合，每4回合產生1顆，總計最多5顆；全隊共享產量，不能由每人各自領取5顆。治療石規則依製作治療石。\n治療量 = 固定值（B） + INT × 4 + 5d10（每次施放擲骰）；不得超過目標最大HP。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 止心術（SPELL-SHD-008）

- 階級：A；分類：護盾；MP：80；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=0；INT係數=9；骰式=10d12

### 原始效果
維持2回合，但最多吸收相當於最大HP 40%的傷害；結束時回饋所吸收傷害的50%。回饋傷害可由一般護盾吸收，不能將超出上限的傷害延後累積。
護盾吸收量 = 固定值（B） + INT × 9 + 10d12（每次施放擲骰）；護盾耗盡或持續時間結束時消失。

### 執行規格
```json
{
  "mp_cost": 80,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "shield_capacity_formula",
    "damage_absorption_order",
    "stack_policy_and_duration",
    "break_and_dispel_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "護盾",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "shield_capacity_formula",
    "damage_absorption_order",
    "stack_policy_and_duration",
    "break_and_dispel_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "維持2回合，但最多吸收相當於最大HP 40%的傷害；結束時回饋所吸收傷害的50%。回饋傷害可由一般護盾吸收，不能將超出上限的傷害延後累積。\n護盾吸收量 = 固定值（B） + INT × 9 + 10d12（每次施放擲骰）；護盾耗盡或持續時間結束時消失。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 死亡之門（SPELL-SHD-009）

- 階級：A；分類：持續傷害；MP：110；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=18；INT係數=9；骰式=10d12

### 原始效果
半徑10公尺、持續3回合；觸手每回合最多將目標拖近8公尺，目標每回合可用STR對抗。第三回合結束時，門內目標受18點暗影傷害；引導受傷即中斷，已拖入者不自動即死。
每回合結算：D = B(18) + INT × 9 + 10d12；預設每回合重新擲骰，除非效果另有註明。
每回合重新擲骰。

### 執行規格
```json
{
  "mp_cost": 110,
  "targeting": {
    "mode": "gm_adjudicated",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "tick_damage_formula",
    "tick_timing",
    "duration_and_stack_policy",
    "interruption_and_early_expiry"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "持續傷害",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "cast_range_or_area_origin",
    "tick_damage_formula",
    "tick_timing",
    "duration_and_stack_policy",
    "interruption_and_early_expiry"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "半徑10公尺、持續3回合；觸手每回合最多將目標拖近8公尺，目標每回合可用STR對抗。第三回合結束時，門內目標受18點暗影傷害；引導受傷即中斷，已拖入者不自動即死。\n每回合結算：D = B(18) + INT × 9 + 10d12；預設每回合重新擲骰，除非效果另有註明。\n每回合重新擲骰。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 暗影斗篷（SPELL-SHD-010）

- 階級：B+；分類：增益／減益；MP：45；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
法術抗性+50%而非+90%，持續1回合；解除最多2個B級以下可解除負面魔法效果。不能解除封鎖本技能的效果，也不能抵抗EX/概念法術。

### 執行規格
```json
{
  "mp_cost": 45,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "stat_or_defense_magnitude",
    "duration_and_tick_timing",
    "stack_refresh_and_dispel_rules",
    "resistance_or_activation_conditions"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "增益／減益",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "stat_or_defense_magnitude",
    "duration_and_tick_timing",
    "stack_refresh_and_dispel_rules",
    "resistance_or_activation_conditions"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "法術抗性+50%而非+90%，持續1回合；解除最多2個B級以下可解除負面魔法效果。不能解除封鎖本技能的效果，也不能抵抗EX/概念法術。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 恐懼術（SPELL-SHD-011）

- 階級：C；分類：控制；MP：16；來源射程：未指定
- 規格版本：5；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
恐懼最多持續1回合；目標以WIL抵抗，失敗時必須優先遠離施法者，但仍可防禦及對其他目標行動。受到傷害後可立即重作WIL抵抗。

### 執行規格
```json
{
  "mp_cost": 16,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "resistance_formula",
    "control_condition_effects",
    "duration_and_break_conditions"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "控制",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "cast_range_or_area_origin",
    "resistance_formula",
    "control_condition_effects",
    "duration_and_break_conditions"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "恐懼最多持續1回合；目標以WIL抵抗，失敗時必須優先遠離施法者，但仍可防禦及對其他目標行動。受到傷害後可立即重作WIL抵抗。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 恐懼嚎叫（SPELL-SHD-012）

- 階級：B；分類：控制；MP：36；來源射程：未指定
- 規格版本：5；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
半徑8公尺，聽見嚎叫的敵方生物以WIL抵抗；失敗套用恐懼術效果。友軍不受影響，免疫恐懼者免疫。

### 執行規格
```json
{
  "mp_cost": 36,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "resistance_formula",
    "control_condition_effects",
    "duration_and_break_conditions"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "控制",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "cast_range_or_area_origin",
    "resistance_formula",
    "control_condition_effects",
    "duration_and_break_conditions"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "半徑8公尺，聽見嚎叫的敵方生物以WIL抵抗；失敗套用恐懼術效果。友軍不受影響，免疫恐懼者免疫。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 屍爆術（SPELL-SHD-013）

- 階級：C；分類：範圍傷害；MP：16；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=8；INT係數=2；骰式=3d8

### 原始效果
屍體爆炸半徑3公尺，每名目標受8點暗影/物理傷害；屍體消耗，友軍同樣受傷，屍體尺寸可調整範圍但不提高單次傷害。
每名目標分別結算：D = B(8) + INT × 2 + 3d8；每名目標各自擲骰。

### 執行規格
```json
{
  "mp_cost": 16,
  "targeting": {
    "mode": "multi_target",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "area_shape_and_grid_footprint",
    "per_target_hit_and_damage_resolution",
    "ally_caster_exclusion_and_cover_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "範圍傷害",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "cast_range_or_area_origin",
    "area_shape_and_radius",
    "grid_target_selection",
    "per_target_hit_and_damage_resolution",
    "ally_caster_exclusion_and_cover_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "屍體爆炸半徑3公尺，每名目標受8點暗影/物理傷害；屍體消耗，友軍同樣受傷，屍體尺寸可調整範圍但不提高單次傷害。\n每名目標分別結算：D = B(8) + INT × 2 + 3d8；每名目標各自擲骰。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 骨槍（SPELL-SHD-014）

- 階級：D+；分類：直接傷害；MP：8；來源射程：10
- 規格版本：5；狀態：specified；Validator：通過
- 原始傷害欄位：B=4；INT係數=1.25；骰式=2d8

### 原始效果
命中4點穿刺傷害；射程10公尺，命中後骨槍消失。
單次命中：D = B(4) + INT × 1.25 + 2d8。

### 執行規格
```json
{
  "mp_cost": 8,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "4.0+INT*1.25+2d8"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "magic",
        "component_key": "spell_shd_014_direct_damage",
        "damage_element": "shadow"
      }
    ],
    "schema_version": "1.0"
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": 10,
  "missing_fields": [],
  "schema_version": "1.0",
  "action_point_cost": 2,
  "effect_components": [
    {
      "runtime": {
        "source_id": "SPELL-SHD-014",
        "expression": "4.0+INT*1.25+2d8",
        "effect_type": "damage",
        "damage_class": "magic",
        "range_meters": 10,
        "damage_element": "shadow"
      },
      "effect_key": "damage",
      "component_key": "spell_shd_014_direct_damage",
      "missing_fields": [],
      "execution_allowed": true,
      "resolved_parameters": {
        "amount": "4.0+INT*1.25+2d8",
        "source_id": "SPELL-SHD-014",
        "damage_class": "magic",
        "range_meters": 10,
        "damage_element_for_magic": "shadow"
      }
    }
  ],
  "execution_allowed": false,
  "source_spell_type": "直接傷害",
  "source_effect_description": "命中4點穿刺傷害；射程10公尺，命中後骨槍消失。\n單次命中：D = B(4) + INT × 1.25 + 2d8。"
}
```

### 驗證阻擋
- 無

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 骨矛（SPELL-SHD-015）

- 階級：C；分類：直接傷害；MP：16；來源射程：15
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=7；INT係數=2；骰式=3d8

### 原始效果
第一個目標受7點穿刺傷害；最多貫穿2名後續目標，每次後續傷害降低50%（向上取整），射程15公尺。
單次命中：D = B(7) + INT × 2 + 3d8。

### 執行規格
```json
{
  "mp_cost": 16,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "7.0+INT*2.0+3d8"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "magic",
        "component_key": "spell_shd_015_direct_damage",
        "damage_element": "shadow"
      }
    ],
    "schema_version": "1.0"
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": 15,
  "missing_fields": [
    "piercing_target_sequence_and_falloff_runtime"
  ],
  "schema_version": "1.0",
  "action_point_cost": 2,
  "effect_components": [
    {
      "runtime": {
        "source_id": "SPELL-SHD-015",
        "expression": "7.0+INT*2.0+3d8",
        "effect_type": "damage",
        "damage_class": "magic",
        "range_meters": 15,
        "damage_element": "shadow"
      },
      "effect_key": "damage",
      "component_key": "spell_shd_015_direct_damage",
      "missing_fields": [],
      "execution_allowed": true,
      "resolved_parameters": {
        "amount": "7.0+INT*2.0+3d8",
        "source_id": "SPELL-SHD-015",
        "damage_class": "magic",
        "range_meters": 15,
        "damage_element_for_magic": "shadow"
      }
    }
  ],
  "execution_allowed": false,
  "source_spell_type": "直接傷害",
  "source_effect_description": "第一個目標受7點穿刺傷害；最多貫穿2名後續目標，每次後續傷害降低50%（向上取整），射程15公尺。\n單次命中：D = B(7) + INT × 2 + 3d8。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 虛弱詛咒（SPELL-SHD-016）

- 階級：C；分類：控制；MP：16；來源射程：未指定
- 規格版本：5；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
單體持續3回合；STR-20%、DEX-10%，目標以WIL抵抗；同類屬性減益不疊加，BOSS可在每回合結束重作抵抗。

### 執行規格
```json
{
  "mp_cost": 16,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "resistance_formula",
    "control_condition_effects",
    "duration_and_break_conditions"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "控制",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "cast_range_or_area_origin",
    "resistance_formula",
    "control_condition_effects",
    "duration_and_break_conditions"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "單體持續3回合；STR-20%、DEX-10%，目標以WIL抵抗；同類屬性減益不疊加，BOSS可在每回合結束重作抵抗。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 侵蝕（SPELL-SHD-017）

- 階級：B；分類：護盾；MP：36；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=0；INT係數=4；骰式=5d10

### 原始效果
每回合造成3點暗影傷害，持續3回合；暗影法術對其增傷15%。對神聖護盾的1.5倍僅作用於護盾消耗值，不擴及所有神聖效果。
護盾吸收量 = 固定值（B） + INT × 4 + 5d10（每次施放擲骰）；護盾耗盡或持續時間結束時消失。

### 執行規格
```json
{
  "mp_cost": 36,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "shield_capacity_formula",
    "damage_absorption_order",
    "stack_policy_and_duration",
    "break_and_dispel_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "護盾",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "shield_capacity_formula",
    "damage_absorption_order",
    "stack_policy_and_duration",
    "break_and_dispel_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "每回合造成3點暗影傷害，持續3回合；暗影法術對其增傷15%。對神聖護盾的1.5倍僅作用於護盾消耗值，不擴及所有神聖效果。\n護盾吸收量 = 固定值（B） + INT × 4 + 5d10（每次施放擲骰）；護盾耗盡或持續時間結束時消失。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 終焉的倒數計時（SPELL-SHD-018）

- 階級：A；分類：範圍傷害；MP：80；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=16；INT係數=9；骰式=10d12

### 原始效果
倒數5回合應有明確警示/標記，受影響目標可在倒數期間離開區域或以解咒解除；爆發傷害16點，對首領可改為半傷或附加短暫虛弱，不可無視所有防護。
每名目標分別結算：D = B(16) + INT × 9 + 10d12；每名目標各自擲骰。

### 執行規格
```json
{
  "mp_cost": 80,
  "targeting": {
    "mode": "multi_target",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "area_shape_and_grid_footprint",
    "per_target_hit_and_damage_resolution",
    "ally_caster_exclusion_and_cover_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "範圍傷害",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "cast_range_or_area_origin",
    "area_shape_and_radius",
    "grid_target_selection",
    "per_target_hit_and_damage_resolution",
    "ally_caster_exclusion_and_cover_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "倒數5回合應有明確警示/標記，受影響目標可在倒數期間離開區域或以解咒解除；爆發傷害16點，對首領可改為半傷或附加短暫虛弱，不可無視所有防護。\n每名目標分別結算：D = B(16) + INT × 9 + 10d12；每名目標各自擲骰。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 褻瀆（SPELL-SHD-019）

- 階級：A；分類：範圍傷害；MP：80；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=10；INT係數=9；骰式=10d12

### 原始效果
每次爆發傷害10點；擊殺觸發的連鎖最多額外3次，每次傷害提高10%，每次連鎖需有合法新目標且範圍內可見。不可無限連鎖或重複命中同一目標。
每名目標分別結算：D = B(10) + INT × 9 + 10d12；每名目標各自擲骰。

### 執行規格
```json
{
  "mp_cost": 80,
  "targeting": {
    "mode": "multi_target",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "area_shape_and_grid_footprint",
    "per_target_hit_and_damage_resolution",
    "ally_caster_exclusion_and_cover_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "範圍傷害",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "cast_range_or_area_origin",
    "area_shape_and_radius",
    "grid_target_selection",
    "per_target_hit_and_damage_resolution",
    "ally_caster_exclusion_and_cover_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "每次爆發傷害10點；擊殺觸發的連鎖最多額外3次，每次傷害提高10%，每次連鎖需有合法新目標且範圍內可見。不可無限連鎖或重複命中同一目標。\n每名目標分別結算：D = B(10) + INT × 9 + 10d12；每名目標各自擲骰。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 死告天使（SPELL-SHD-020）

- 階級：A+；分類：控制；MP：110；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
斬殺門檻改為目標最大HP的5%以下，並要求目標進行WIL或CON抵抗；Boss/EX目標不直接處決，改為重創。施法者需消耗主要行動且每場遭遇最多成功斬殺一次。

### 執行規格
```json
{
  "mp_cost": 110,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "resistance_formula",
    "control_condition_effects",
    "duration_and_break_conditions"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "控制",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "cast_range_or_area_origin",
    "resistance_formula",
    "control_condition_effects",
    "duration_and_break_conditions"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "斬殺門檻改為目標最大HP的5%以下，並要求目標進行WIL或CON抵抗；Boss/EX目標不直接處決，改為重創。施法者需消耗主要行動且每場遭遇最多成功斬殺一次。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 泥沼（SPELL-WAT-001）

- 階級：D；分類：增益／減益；MP：6；來源射程：未指定
- 規格版本：5；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
指定區域地面變為沼澤，使進入該區域的目標減速40%，直到目標走出該範圍
作用半徑3公尺、持續至施法者解除或最多5回合；區域內移動速度降低40%，離開區域立即解除。

### 執行規格
```json
{
  "mp_cost": 6,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "stat_or_defense_magnitude",
    "duration_and_tick_timing",
    "stack_refresh_and_dispel_rules",
    "resistance_or_activation_conditions"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "增益／減益",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "stat_or_defense_magnitude",
    "duration_and_tick_timing",
    "stack_refresh_and_dispel_rules",
    "resistance_or_activation_conditions"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "指定區域地面變為沼澤，使進入該區域的目標減速40%，直到目標走出該範圍\n作用半徑3公尺、持續至施法者解除或最多5回合；區域內移動速度降低40%，離開區域立即解除。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 水之鎖（SPELL-WAT-002）

- 階級：D-；分類：控制；MP：6；來源射程：未指定
- 規格版本：12；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
對指定目標進行束縛(生效則附加潮濕效果)，若成功使對方閃避(或友方命中+30%)/限制對方1回合行動，對方可提前掙脫(掙脫和力量屬性正相關)，對已擁有潮濕效果的目標施放水之鎖則MP消耗-3，且該次水之鎖附加打斷效果
單體束縛1回合；目標以STR對抗施法者INT，成功則掙脫。被束縛者仍可攻擊/施法但不能移動或閃避；若因束縛使其閃避失敗，友軍對其命中+30%僅持續至其下一回合結束。潮濕減費-3 MP每次施放最多一次。

### 執行規格
```json
{
  "mp_cost": 6,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "resistance_formula",
    "control_condition_effects",
    "duration_and_break_conditions"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "控制",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "cast_range_or_area_origin",
    "resistance_formula",
    "control_condition_effects",
    "duration_and_break_conditions"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "對指定目標進行束縛(生效則附加潮濕效果)，若成功使對方閃避(或友方命中+30%)/限制對方1回合行動，對方可提前掙脫(掙脫和力量屬性正相關)，對已擁有潮濕效果的目標施放水之鎖則MP消耗-3，且該次水之鎖附加打斷效果\n單體束縛1回合；目標以STR對抗施法者INT，成功則掙脫。被束縛者仍可攻擊/施法但不能移動或閃避；若因束縛使其閃避失敗，友軍對其命中+30%僅持續至其下一回合結束。潮濕減費-3 MP每次施放最多一次。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 控水術（SPELL-WAT-003）

- 階級：E；分類：增益／減益；MP：2；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
從空氣中抽取水元素或直接操控現有水源進行非攻擊指令
非戰鬥操控：每次操控最多移動約20公升水，距離5公尺；不可直接操控生物體液或造成傷害。較大水量需提高MP或改用更高階法術。

### 執行規格
```json
{
  "mp_cost": 2,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "stat_or_defense_magnitude",
    "duration_and_tick_timing",
    "stack_refresh_and_dispel_rules",
    "resistance_or_activation_conditions"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "增益／減益",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "stat_or_defense_magnitude",
    "duration_and_tick_timing",
    "stack_refresh_and_dispel_rules",
    "resistance_or_activation_conditions"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "從空氣中抽取水元素或直接操控現有水源進行非攻擊指令\n非戰鬥操控：每次操控最多移動約20公升水，距離5公尺；不可直接操控生物體液或造成傷害。較大水量需提高MP或改用更高階法術。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 祈雨（SPELL-WAT-004）

- 階級：D-；分類：增益／減益；MP：5；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
凝聚空氣中的水氣或抽取現有水源進行降雨
半徑5公尺、降雨持續3回合；範圍內生物獲得潮濕。火系法術效果降低20%，每回合只更新一次；可熄滅一般裸露火焰，不直接驅散法術本體。

### 執行規格
```json
{
  "mp_cost": 5,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "stat_or_defense_magnitude",
    "duration_and_tick_timing",
    "stack_refresh_and_dispel_rules",
    "resistance_or_activation_conditions"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "增益／減益",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "stat_or_defense_magnitude",
    "duration_and_tick_timing",
    "stack_refresh_and_dispel_rules",
    "resistance_or_activation_conditions"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "凝聚空氣中的水氣或抽取現有水源進行降雨\n半徑5公尺、降雨持續3回合；範圍內生物獲得潮濕。火系法術效果降低20%，每回合只更新一次；可熄滅一般裸露火焰，不直接驅散法術本體。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 洛水驚鴻（SPELL-WAT-005）

- 階級：A+；分類：範圍傷害；MP：110；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=25；INT係數=12；骰式=12d20

### 原始效果
吟唱1回合，在指定區域上方凝聚大量水體，使其形成巨大的浪潮，隨後垂直砸落(半徑15公尺)，範圍內所有生物受到巨浪衝擊。造成D = B(25) + INT × 12 + 12d20水元素傷害。目標可能被擊飛、擊倒或捲入洪流，無視並破除目標傷害限制效果，持續一回合

### 執行規格
```json
{
  "mp_cost": 110,
  "targeting": {
    "mode": "multi_target",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "area_shape_and_grid_footprint",
    "per_target_hit_and_damage_resolution",
    "ally_caster_exclusion_and_cover_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "範圍傷害",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "cast_range_or_area_origin",
    "area_shape_and_radius",
    "grid_target_selection",
    "per_target_hit_and_damage_resolution",
    "ally_caster_exclusion_and_cover_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "吟唱1回合，在指定區域上方凝聚大量水體，使其形成巨大的浪潮，隨後垂直砸落(半徑15公尺)，範圍內所有生物受到巨浪衝擊。造成D = B(25) + INT × 12 + 12d20水元素傷害。目標可能被擊飛、擊倒或捲入洪流，無視並破除目標傷害限制效果，持續一回合"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 碧海潮生（SPELL-WAT-006）

- 階級：A；分類：持續傷害；MP：80；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=7；INT係數=9；骰式=10d12

### 原始效果
使指定區域(半徑20公尺)逐漸形成一片碧藍水域，每回合可以引發一次潮汐，對範圍內指定方向推進，造成水元素傷害與擊退效果，降低範圍內火系攻擊效果，持續5回合
潮汐每回合每名目標D = B(7) + INT × 9 + 10d12點水傷，最多5次；推退每回合最多一次。

### 執行規格
```json
{
  "mp_cost": 80,
  "targeting": {
    "mode": "gm_adjudicated",
    "requires_map_position": true
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "tick_damage_formula",
    "tick_timing",
    "duration_and_stack_policy",
    "interruption_and_early_expiry"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "持續傷害",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "cast_range_or_area_origin",
    "tick_damage_formula",
    "tick_timing",
    "duration_and_stack_policy",
    "interruption_and_early_expiry"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "使指定區域(半徑20公尺)逐漸形成一片碧藍水域，每回合可以引發一次潮汐，對範圍內指定方向推進，造成水元素傷害與擊退效果，降低範圍內火系攻擊效果，持續5回合\n潮汐每回合每名目標D = B(7) + INT × 9 + 10d12點水傷，最多5次；推退每回合最多一次。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 水槍（SPELL-WAT-007）

- 階級：E；分類：直接傷害；MP：2；來源射程：5
- 規格版本：4；狀態：specified；Validator：通過
- 原始傷害欄位：B=2；INT係數=0.4；骰式=1d6

### 原始效果
命中2點水傷；射程5公尺，對非生物物件可用於沖洗/推動輕物，不直接附加潮濕以外的控制。
單次命中：D = B(2) + INT × 0.4 + 1d6。

### 執行規格
```json
{
  "mp_cost": 2,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "2.0+INT*0.4+1d6"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "magic",
        "component_key": "spell_wat_007_direct_damage",
        "damage_element": "water"
      }
    ],
    "schema_version": "1.0"
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": 5,
  "missing_fields": [],
  "schema_version": "1.0",
  "action_point_cost": 2,
  "effect_components": [
    {
      "runtime": {
        "source_id": "SPELL-WAT-007",
        "expression": "2.0+INT*0.4+1d6",
        "effect_type": "damage",
        "damage_class": "magic",
        "range_meters": 5,
        "damage_element": "water"
      },
      "effect_key": "damage",
      "component_key": "spell_wat_007_direct_damage",
      "missing_fields": [],
      "execution_allowed": true,
      "resolved_parameters": {
        "amount": "2.0+INT*0.4+1d6",
        "source_id": "SPELL-WAT-007",
        "damage_class": "magic",
        "range_meters": 5,
        "damage_element_for_magic": "water"
      }
    }
  ],
  "execution_allowed": false,
  "source_spell_type": "直接傷害",
  "source_effect_description": "命中2點水傷；射程5公尺，對非生物物件可用於沖洗/推動輕物，不直接附加潮濕以外的控制。\n單次命中：D = B(2) + INT × 0.4 + 1d6。"
}
```

### 驗證阻擋
- 無

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 水之波動（SPELL-WAT-008）

- 階級：D-；分類：直接傷害；MP：6；來源射程：10
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=4；INT係數=0.8；骰式=1d8

### 原始效果
命中4點水傷；射程10公尺。目標失衡需通過DEX判定，失敗則下一次移動或攻擊判定-1，不直接跳過整回合。
單次命中：D = B(4) + INT × 0.8 + 1d8。

### 執行規格
```json
{
  "mp_cost": 6,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "4.0+INT*0.8+1d8"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "magic",
        "component_key": "spell_wat_008_direct_damage",
        "damage_element": "water"
      }
    ],
    "schema_version": "1.0"
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": 10,
  "missing_fields": [
    "range_or_additional_effect_runtime"
  ],
  "schema_version": "1.0",
  "action_point_cost": 2,
  "effect_components": [
    {
      "runtime": {
        "source_id": "SPELL-WAT-008",
        "expression": "4.0+INT*0.8+1d8",
        "effect_type": "damage",
        "damage_class": "magic",
        "range_meters": 10,
        "damage_element": "water"
      },
      "effect_key": "damage",
      "component_key": "spell_wat_008_direct_damage",
      "missing_fields": [],
      "execution_allowed": true,
      "resolved_parameters": {
        "amount": "4.0+INT*0.8+1d8",
        "source_id": "SPELL-WAT-008",
        "damage_class": "magic",
        "range_meters": 10,
        "damage_element_for_magic": "water"
      }
    }
  ],
  "execution_allowed": false,
  "source_spell_type": "直接傷害",
  "source_effect_description": "命中4點水傷；射程10公尺。目標失衡需通過DEX判定，失敗則下一次移動或攻擊判定-1，不直接跳過整回合。\n單次命中：D = B(4) + INT × 0.8 + 1d8。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 激流葬（SPELL-WAT-009）

- 階級：C；分類：召喚；MP：16；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
半徑5公尺，每名目標受8點水/衝擊傷害並推退最多2公尺；被捲入/擊倒需進行STR或DEX防禦判定。友軍同樣可能受影響，除非施法者逐一排除。

### 執行規格
```json
{
  "mp_cost": 16,
  "targeting": {
    "mode": "location_or_entity",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "summon_entity_template",
    "ownership_and_turn_order",
    "map_placement_and_collision",
    "duration_death_and_cleanup"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "召喚",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "summon_entity_template",
    "ownership_and_turn_order",
    "map_placement_and_collision",
    "duration_death_and_cleanup"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "半徑5公尺，每名目標受8點水/衝擊傷害並推退最多2公尺；被捲入/擊倒需進行STR或DEX防禦判定。友軍同樣可能受影響，除非施法者逐一排除。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 驅水（SPELL-WAT-010）

- 階級：E；分類：功能／輔助；MP：3；來源射程：未指定
- 規格版本：5；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
解除單一目標的潮濕狀態；不移除水之鎖、冰凍、泥沼等獨立狀態。非戰鬥可解除物件表面潮濕。

### 執行規格
```json
{
  "mp_cost": 3,
  "targeting": {
    "mode": "gm_adjudicated",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "target_scope_and_range",
    "world_state_interaction_contract",
    "detection_privacy_and_failure_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "功能／輔助",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "target_scope_and_range",
    "world_state_interaction_contract",
    "detection_privacy_and_failure_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "解除單一目標的潮濕狀態；不移除水之鎖、冰凍、泥沼等獨立狀態。非戰鬥可解除物件表面潮濕。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 引風術（SPELL-WND-001）

- 階級：D+；分類：功能／輔助；MP：10；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
影響半徑10公尺、持續10分鐘；順風/逆風對火系法術的效果修正由±30%下修為±15%。風向固定，施法者可用一次行動改變風向。

### 執行規格
```json
{
  "mp_cost": 10,
  "targeting": {
    "mode": "gm_adjudicated",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "target_scope_and_range",
    "world_state_interaction_contract",
    "detection_privacy_and_failure_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "功能／輔助",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "target_scope_and_range",
    "world_state_interaction_contract",
    "detection_privacy_and_failure_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "影響半徑10公尺、持續10分鐘；順風/逆風對火系法術的效果修正由±30%下修為±15%。風向固定，施法者可用一次行動改變風向。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 風刃（SPELL-WND-002）

- 階級：D-；分類：直接傷害；MP：4；來源射程：12
- 規格版本：4；狀態：specified；Validator：通過
- 原始傷害欄位：B=4；INT係數=0.8；骰式=1d8

### 原始效果
命中4點風傷；射程12公尺。可切割繩索/薄布等脆弱物，對厚重護甲不額外穿透。
單次命中：D = B(4) + INT × 0.8 + 1d8。

### 執行規格
```json
{
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "4+INT*0.8+1d8"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "magic",
        "component_key": "spell_wnd_002_direct_damage",
        "damage_element": "wind"
      }
    ],
    "schema_version": "1.0"
  },
  "design_notes": "AP 2 is an assistant_default based on the existing cast_character_spell default; the source MP cost remains 4. Cutting ropes/thin cloth is retained as GM-adjudicated environmental utility and is not auto-executed by this combat damage component. No armor bypass is granted.",
  "range_meters": 12,
  "missing_fields": [],
  "schema_version": "1.0",
  "action_point_cost": 2,
  "effect_components": [
    {
      "runtime": {
        "source_id": "SPELL-WND-002",
        "expression": "4+INT*0.8+1d8",
        "effect_type": "damage",
        "damage_class": "magic",
        "range_meters": 12,
        "damage_element": "wind"
      },
      "effect_key": "damage",
      "component_key": "spell_wnd_002_direct_damage",
      "missing_fields": [],
      "execution_allowed": true,
      "resolved_parameters": {
        "amount": "4+INT*0.8+1d8",
        "source_id": "SPELL-WND-002",
        "damage_class": "magic",
        "range_meters": 12,
        "damage_element_for_magic": "wind"
      }
    }
  ],
  "execution_allowed": false
}
```

### 驗證阻擋
- 無

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 上升氣流（SPELL-WND-003）

- 階級：D；分類：功能／輔助；MP：6；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
半徑3公尺、持續2回合；每回合可將一個生物向上推升最多3公尺，需DEX判定抵抗；不造成直接傷害。

### 執行規格
```json
{
  "mp_cost": 6,
  "targeting": {
    "mode": "gm_adjudicated",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "target_scope_and_range",
    "world_state_interaction_contract",
    "detection_privacy_and_failure_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "功能／輔助",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "target_scope_and_range",
    "world_state_interaction_contract",
    "detection_privacy_and_failure_rules"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "半徑3公尺、持續2回合；每回合可將一個生物向上推升最多3公尺，需DEX判定抵抗；不造成直接傷害。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

## 順風（SPELL-WND-004）

- 階級：D；分類：增益／減益；MP：未指定；來源射程：未指定
- 規格版本：4；狀態：needs_specification；Validator：未通過
- 原始傷害欄位：B=—；INT係數=—；骰式=—

### 原始效果
半徑5公尺，最多影響3個指定目標，每目標消耗6 MP；移動速度+10%，持續3回合，不可與同名效果疊加。

### 執行規格
```json
{
  "mp_cost": null,
  "targeting": {
    "mode": "single_or_self_target",
    "requires_map_position": false
  },
  "design_notes": "此規格依原始已發布法術描述建立；AP 2 沿用既有施法預設。所有未明確定義的執行參數列入 missing_fields；尚未經獨立審核，不可自動執行。",
  "range_meters": null,
  "missing_fields": [
    "stat_or_defense_magnitude",
    "duration_and_tick_timing",
    "stack_refresh_and_dispel_rules",
    "resistance_or_activation_conditions"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "action_point_cost": 2,
  "effect_components": [],
  "execution_allowed": false,
  "source_spell_type": "增益／減益",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "mp_cost_or_cost_formula",
    "stat_or_defense_magnitude",
    "duration_and_tick_timing",
    "stack_refresh_and_dispel_rules",
    "resistance_or_activation_conditions"
  ],
  "specification_completion": "complete_with_manual_gm_adjudication",
  "source_effect_description": "半徑5公尺，最多影響3個指定目標，每目標消耗6 MP；移動速度+10%，持續3回合，不可與同名效果疊加。"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- exact spec revision 必須由不同於提交者的管理員獨立審核。
- 需完成目標、距離、視線、資源、命中、抗性、效果持續及結算測試。
- GM-only 技能不得自動執行。
- 未經核准不可由玩家直接呼叫效果執行器。

