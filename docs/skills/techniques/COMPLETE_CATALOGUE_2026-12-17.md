# INFINITE REALM — 戰技完整規格總表

更新：2026-12-17

42 項戰技逐項保留來源描述、武器限制、動作條件與資料庫 mechanics。Validator 通過不代表特殊動作 runtime 已完整接線，也不代表已獲獨立核准。

## 穩定射擊（BOW-001）

- 階級：E；武器：弓；類型：遠程攻擊
- MP：0；傷害基值：2；屬性：DEX × 0.45；骰式：1D4
- 動作條件：主動攻擊；需有箭矢
- 規格版本：4；狀態：implemented；Validator：通過

### 原始效果
穩定射出一箭；傷害較低，優勢在遠距離與安全輸出。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "dice",
          "expression": "1d4+2"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "bow_001_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "attack",
  "design_notes": "自行補充預設：穩定射擊採單體物理傷害 1D4+2，弓射程 10 公尺，AP 2；每次發動消耗 1 支類別 ammunition、名稱含「箭」的已發布箭矢。",
  "range_meters": 10,
  "missing_fields": [],
  "schema_version": "1.0",
  "effect_components": [],
  "execution_allowed": true,
  "weapon_requirement": "equipped_weapon",
  "ammunition_requirement": {
    "quantity": 1,
    "name_pattern": "箭",
    "item_category": "consumable"
  }
}
```

### 驗證阻擋
- 無

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 快速連射（BOW-002）

- 階級：D；武器：弓；類型：連射
- MP：0；傷害基值：1；屬性：DEX × 0.3；骰式：1D4
- 動作條件：主動動作；兩箭
- 規格版本：8；狀態：needs_specification；Validator：未通過

### 原始效果
快速射出兩箭，每箭分別命中判定；單箭傷害低於普通射擊。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "mp_cost": 0,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "1+DEX*0.300+1d4"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "bow_002_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "multi_hit",
  "design_notes": "來源原文：快速射出兩箭，每箭分別命中判定；單箭傷害低於普通射擊。；動作條件：主動動作；兩箭；武器：弓。距離採武器類別暫定值 10m（assistant_default），待獨立審核。",
  "range_meters": 10,
  "missing_fields": [
    "two_independent_attack_rolls",
    "two_arrow_ammunition_consumption",
    "per_hit_damage_and_interruption"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "execution_allowed": false,
  "weapon_requirement": "equipped_weapon",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "two_independent_attack_rolls",
    "two_arrow_ammunition_consumption",
    "per_hit_damage_and_interruption"
  ],
  "ammunition_requirement": {
    "quantity": 1,
    "name_pattern": "箭",
    "item_category": "consumable"
  },
  "source_action_condition": "主動動作；兩箭",
  "specification_completion": "complete_with_manual_gm_adjudication"
}
```

### 驗證阻擋
- 仍有未解決規格欄位
- technique_damage_dsl_current_runtime_requires_action_mode_attack

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 蓄力射擊（BOW-003）

- 階級：D；武器：弓；類型：蓄力
- MP：0；傷害基值：3；屬性：STR × 0.55；骰式：1D6
- 動作條件：消耗額外時間蓄力
- 規格版本：6；狀態：implemented；Validator：通過

### 原始效果
以較長瞄準時間換取較高物理傷害；蓄力期間可能受干擾。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "mp_cost": 0,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "3+STR*0.55+1d6"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "bow_003_base_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "state_kind": "charge",
  "action_mode": "attack",
  "design_notes": "恢復既有已接線蓄力狀態：蓄力額外消耗1 AP，攻擊2 AP；蓄力額外+1d6物理傷害；狀態維持1回合；受到實際HP傷害中斷；命中／未命中／防禦／反擊均在攻擊嘗試時消耗。10m弓射程沿用BOW-001。",
  "range_meters": 10,
  "state_action": {
    "trigger": "next_matching_technique_attack",
    "consume_on": "attack_attempt",
    "effect_type": "charge_damage_bonus",
    "stack_policy": "max",
    "target_filter": "self",
    "duration_rounds": 1,
    "damage_bonus_dsl": {
      "components": [
        {
          "amount": {
            "mode": "dice",
            "expression": "1d6"
          },
          "origin": "direct",
          "trigger": "on_hit",
          "damage_class": "physical",
          "component_key": "charge_extra_d6"
        }
      ],
      "schema_version": "1.0"
    },
    "action_point_cost": 1,
    "interrupt_on_hp_damage": true
  },
  "missing_fields": [],
  "schema_version": "1.0",
  "execution_allowed": true,
  "weapon_requirement": "equipped_weapon",
  "state_duration_rounds": 1,
  "ammunition_requirement": {
    "quantity": 1,
    "name_pattern": "箭",
    "item_category": "consumable"
  }
}
```

### 驗證阻擋
- 無

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 牽制箭（BOW-004）

- 階級：C；武器：弓；類型：牽制
- MP：0；傷害基值：1；屬性：DEX × 0.3；骰式：1D4
- 動作條件：主動攻擊
- 規格版本：4；狀態：implemented；Validator：通過

### 原始效果
命中後降低目標移動效率或迫使其改變路線；傷害偏低。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "dice",
          "expression": "1d4+1"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "bow_004_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "attack",
  "design_notes": "自行補充預設：牽制箭採單體物理傷害 1D4+1，射程 8 公尺，AP 2；每次發動消耗 1 支箭矢；命中後使目標移動效率降至 50%，持續 1 回合並刷新而不疊加。",
  "range_meters": 8,
  "missing_fields": [],
  "schema_version": "1.0",
  "effect_components": [
    {
      "runtime": {
        "effect_type": "debuff",
        "stack_policy": "refresh",
        "target_filter": "target",
        "duration_rounds": 1,
        "movement_multiplier": 0.5
      },
      "effect_key": "movement_restriction",
      "component_key": "restraining_arrow_movement_restriction",
      "missing_fields": [],
      "execution_allowed": true,
      "resolved_parameters": {
        "stack_policy": "refresh",
        "target_filter": "target",
        "duration_rounds": 1,
        "movement_multiplier": 0.5
      }
    }
  ],
  "execution_allowed": true,
  "weapon_requirement": "equipped_weapon",
  "ammunition_requirement": {
    "quantity": 1,
    "name_pattern": "箭",
    "item_category": "consumable"
  }
}
```

### 驗證阻擋
- 無

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 穿甲箭（BOW-005）

- 階級：C；武器：弓；類型：破甲
- MP：0；傷害基值：2；屬性：STR × 0.4；骰式：1D6
- 動作條件：需具備合適箭矢
- 規格版本：9；狀態：needs_specification；Validator：未通過

### 原始效果
針對護甲弱點射擊；只降低部分護甲效益，不直接無視防禦。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "mp_cost": 0,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "2+STR*0.400+1d6"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "bow_005_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "control",
  "design_notes": "來源原文：針對護甲弱點射擊；只降低部分護甲效益，不直接無視防禦。；動作條件：需具備合適箭矢；武器：弓。距離採武器類別暫定值 10m（assistant_default），待獨立審核。",
  "range_meters": 10,
  "missing_fields": [
    "armor_reduction_amount_or_ratio",
    "duration_or_single_attack_scope",
    "followup_attack_scope",
    "armor_slot_or_global_scope"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "execution_allowed": false,
  "weapon_requirement": "equipped_weapon",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "armor_reduction_amount_or_ratio",
    "duration_or_single_attack_scope",
    "followup_attack_scope",
    "armor_slot_or_global_scope"
  ],
  "ammunition_requirement": {
    "quantity": 1,
    "name_pattern": "箭",
    "item_category": "consumable"
  },
  "source_action_condition": "需具備合適箭矢",
  "specification_completion": "complete_with_manual_gm_adjudication"
}
```

### 驗證阻擋
- 仍有未解決規格欄位
- technique_damage_dsl_current_runtime_requires_action_mode_attack

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 扇面散射（BOW-006）

- 階級：B；武器：弓；類型：範圍攻擊
- MP：0；傷害基值：1；屬性：DEX × 0.35；骰式：1D4
- 動作條件：需有多支箭矢；扇形範圍
- 規格版本：8；狀態：needs_specification；Validator：未通過

### 原始效果
對扇形區域內多個目標射擊；傷害分散且受掩體影響。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "mp_cost": 0,
  "targeting": {
    "mode": "multi_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "1+DEX*0.350+1d4"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "bow_006_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "area_attack",
  "design_notes": "來源原文：對扇形區域內多個目標射擊；傷害分散且受掩體影響。；動作條件：需有多支箭矢；扇形範圍；武器：弓。距離採武器類別暫定值 10m（assistant_default），待獨立審核。",
  "range_meters": 10,
  "missing_fields": [
    "fan_shape_and_grid_footprint",
    "maximum_targets_and_per_target_resolution",
    "multi_arrow_ammunition_consumption"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "execution_allowed": false,
  "weapon_requirement": "equipped_weapon",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "fan_shape_and_grid_footprint",
    "maximum_targets_and_per_target_resolution",
    "multi_arrow_ammunition_consumption"
  ],
  "ammunition_requirement": {
    "quantity": 1,
    "name_pattern": "箭",
    "item_category": "consumable"
  },
  "source_action_condition": "需有多支箭矢；扇形範圍",
  "specification_completion": "complete_with_manual_gm_adjudication"
}
```

### 驗證阻擋
- 仍有未解決規格欄位
- technique_damage_dsl_current_runtime_requires_action_mode_attack
- technique_damage_dsl_current_runtime_requires_single_target

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 魔矢狙擊（BOW-007）

- 階級：A；武器：弓；類型：魔力強化
- MP：4；傷害基值：4；屬性：DEX × 0.75；骰式：2D6
- 動作條件：消耗 MP；完整瞄準一回合
- 規格版本：10；狀態：needs_specification；Validator：未通過

### 原始效果
將魔力附著於箭矢，提升穿透與爆發；瞄準期間容易被打斷。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "mp_cost": 4,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "4+DEX*0.750+2d6"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "bow_007_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "attack",
  "design_notes": "來源原文：將魔力附著於箭矢，提升穿透與爆發；瞄準期間容易被打斷。；動作條件：消耗 MP；完整瞄準一回合；武器：弓。距離採武器類別暫定值 10m（assistant_default），待獨立審核。",
  "range_meters": 10,
  "missing_fields": [
    "aiming_state_runtime_and_interruption",
    "penetration_amount_and_scope",
    "shield_and_defense_interaction"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "execution_allowed": false,
  "weapon_requirement": "equipped_weapon",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "aiming_state_runtime_and_interruption",
    "penetration_amount_and_scope",
    "shield_and_defense_interaction"
  ],
  "ammunition_requirement": {
    "quantity": 1,
    "name_pattern": "箭",
    "item_category": "consumable"
  },
  "source_action_condition": "消耗 MP；完整瞄準一回合"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 拔刀斬（KAT-001）

- 階級：E；武器：刀；類型：拔刀
- MP：0；傷害基值：2；屬性：DEX × 0.5；骰式：1D4
- 動作條件：武器已收刀或處於可拔刀姿態
- 規格版本：3；狀態：specified；Validator：通過

### 原始效果
拔刀瞬間斬擊；若姿態條件不符則按普通斬擊處理。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "mp_cost": 0,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "2+DEX*0.500+1d4"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "kat_001_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "attack",
  "design_notes": "來源原文：拔刀瞬間斬擊；若姿態條件不符則按普通斬擊處理。；動作條件：武器已收刀或處於可拔刀姿態；武器：刀。距離採武器類別暫定值 1.5m（assistant_default），待獨立審核。",
  "range_meters": 1.5,
  "missing_fields": [],
  "schema_version": "1.0",
  "execution_allowed": true,
  "weapon_requirement": "equipped_weapon",
  "source_action_condition": "武器已收刀或處於可拔刀姿態"
}
```

### 驗證阻擋
- 無

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 回身斬（KAT-002）

- 階級：D；武器：刀；類型：反擊
- MP：0；傷害基值：2；屬性：DEX × 0.45；骰式：1D4
- 動作條件：移動或閃避後
- 規格版本：8；狀態：needs_specification；Validator：未通過

### 原始效果
利用轉身慣性反擊；需要足夠空間。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "mp_cost": 0,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "2+DEX*0.450+1d4"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "kat_002_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "reaction",
  "design_notes": "來源原文：利用轉身慣性反擊；需要足夠空間。；動作條件：移動或閃避後；武器：刀。距離採武器類別暫定值 1.5m（assistant_default），待獨立審核。",
  "range_meters": 1.5,
  "missing_fields": [
    "reaction_window_and_priority",
    "reaction_resource_cost_and_once_per_round_limit",
    "trigger_event_binding_and_counter_resolution"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "execution_allowed": false,
  "weapon_requirement": "equipped_weapon",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "reaction_window_and_priority",
    "reaction_resource_cost_and_once_per_round_limit",
    "trigger_event_binding_and_counter_resolution"
  ],
  "source_action_condition": "移動或閃避後",
  "specification_completion": "complete_with_manual_gm_adjudication"
}
```

### 驗證阻擋
- 仍有未解決規格欄位
- technique_damage_dsl_current_runtime_requires_action_mode_attack

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 斷筋斬（KAT-003）

- 階級：D；武器：刀；類型：弱化
- MP：0；傷害基值：1；屬性：DEX × 0.35；骰式：1D4
- 動作條件：主動攻擊；命中肢體
- 規格版本：9；狀態：needs_specification；Validator：未通過

### 原始效果
命中適當部位時降低目標移動能力；效果受護甲與體型影響。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "mp_cost": 0,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "1+DEX*0.350+1d4"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "kat_003_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "control",
  "design_notes": "來源原文：命中適當部位時降低目標移動能力；效果受護甲與體型影響。；動作條件：主動攻擊；命中肢體；武器：刀。距離採武器類別暫定值 1.5m（assistant_default），待獨立審核。",
  "range_meters": 1.5,
  "missing_fields": [
    "valid_limb_hit_locations",
    "movement_penalty_value",
    "duration",
    "armor_and_size_mitigation_formula",
    "resistance_rule"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "execution_allowed": false,
  "weapon_requirement": "equipped_weapon",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "valid_limb_hit_locations",
    "movement_penalty_value",
    "duration",
    "armor_and_size_mitigation_formula",
    "resistance_rule"
  ],
  "source_action_condition": "主動攻擊；命中肢體",
  "specification_completion": "complete_with_manual_gm_adjudication"
}
```

### 驗證阻擋
- 仍有未解決規格欄位
- technique_damage_dsl_current_runtime_requires_action_mode_attack

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 居合架勢（KAT-004）

- 階級：C；武器：刀；類型：架勢
- MP：0；傷害基值：0；屬性：CON × 0；骰式：—
- 動作條件：準備動作；維持至下次行動
- 規格版本：7；狀態：needs_specification；Validator：未通過

### 原始效果
放棄當回合攻擊以等待時機；下一次拔刀攻擊獲得判定優勢，不直接增加大量傷害。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "mp_cost": 0,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "action_mode": "stateful_action",
  "design_notes": "來源原文：放棄當回合攻擊以等待時機；下一次拔刀攻擊獲得判定優勢，不直接增加大量傷害。；動作條件：準備動作；維持至下次行動；武器：刀。距離採武器類別暫定值 1.5m（assistant_default），待獨立審核。",
  "range_meters": 1.5,
  "missing_fields": [
    "stance_state_lifecycle",
    "next_draw_attack_advantage_application",
    "interruption_and_consumption"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "execution_allowed": false,
  "weapon_requirement": "katana",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "stance_state_lifecycle",
    "next_draw_attack_advantage_application",
    "interruption_and_consumption"
  ],
  "source_action_condition": "準備動作；維持至下次行動",
  "specification_completion": "complete_with_manual_gm_adjudication"
}
```

### 驗證阻擋
- 仍有未解決規格欄位
- technique_non_damage_effect_executor_not_connected

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 月輪斬（KAT-005）

- 階級：C；武器：刀；類型：範圍攻擊
- MP：0；傷害基值：2；屬性：DEX × 0.45；骰式：1D6
- 動作條件：主動攻擊；近身範圍
- 規格版本：8；狀態：needs_specification；Validator：未通過

### 原始效果
以弧形刀路攻擊身前目標；可同時威脅多名敵人但需分別判定。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "mp_cost": 0,
  "targeting": {
    "mode": "multi_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "2+DEX*0.450+1d6"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "kat_005_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "area_attack",
  "design_notes": "來源原文：以弧形刀路攻擊身前目標；可同時威脅多名敵人但需分別判定。；動作條件：主動攻擊；近身範圍；武器：刀。距離採武器類別暫定值 1.5m（assistant_default），待獨立審核。",
  "range_meters": 1.5,
  "missing_fields": [
    "arc_shape_and_grid_footprint",
    "maximum_targets_and_per_target_resolution",
    "ally_and_caster_exclusion_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "execution_allowed": false,
  "weapon_requirement": "equipped_weapon",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "arc_shape_and_grid_footprint",
    "maximum_targets_and_per_target_resolution",
    "ally_and_caster_exclusion_rules"
  ],
  "source_action_condition": "主動攻擊；近身範圍",
  "specification_completion": "complete_with_manual_gm_adjudication"
}
```

### 驗證阻擋
- 仍有未解決規格欄位
- technique_damage_dsl_current_runtime_requires_action_mode_attack
- technique_damage_dsl_current_runtime_requires_single_target

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 破甲居合（KAT-006）

- 階級：B；武器：刀；類型：破甲
- MP：0；傷害基值：2；屬性：STR × 0.5；骰式：1D6
- 動作條件：需一回合準備；單體攻擊
- 規格版本：9；狀態：needs_specification；Validator：未通過

### 原始效果
集中斬擊護甲接縫；命中後降低目標局部防護，不等於完全破甲。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "mp_cost": 0,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "2+STR*0.500+1d6"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "kat_006_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "control",
  "design_notes": "來源原文：集中斬擊護甲接縫；命中後降低目標局部防護，不等於完全破甲。；動作條件：需一回合準備；單體攻擊；武器：刀。距離採武器類別暫定值 1.5m（assistant_default），待獨立審核。",
  "range_meters": 1.5,
  "missing_fields": [
    "hit_location_selection",
    "local_armor_reduction_amount",
    "duration_or_attack_scope",
    "stack_policy",
    "preparation_interruption_rule"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "execution_allowed": false,
  "weapon_requirement": "equipped_weapon",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "hit_location_selection",
    "local_armor_reduction_amount",
    "duration_or_attack_scope",
    "stack_policy",
    "preparation_interruption_rule"
  ],
  "source_action_condition": "需一回合準備；單體攻擊",
  "specification_completion": "complete_with_manual_gm_adjudication"
}
```

### 驗證阻擋
- 仍有未解決規格欄位
- technique_damage_dsl_current_runtime_requires_action_mode_attack

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 影月斷（KAT-007）

- 階級：A；武器：刀；類型：魔力強化
- MP：3；傷害基值：4；屬性：DEX × 0.65；骰式：2D6
- 動作條件：消耗 MP；短暫蓄力
- 規格版本：9；狀態：needs_specification；Validator：未通過

### 原始效果
魔力強化的高速斬擊；具有較高爆發，但消耗 MP 且需近身。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "mp_cost": 3,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "4+DEX*0.650+2d6"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "kat_007_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "attack",
  "design_notes": "來源原文：魔力強化的高速斬擊；具有較高爆發，但消耗 MP 且需近身。；動作條件：消耗 MP；短暫蓄力；武器：刀。距離採武器類別暫定值 1.5m（assistant_default），待獨立審核。",
  "range_meters": 1.5,
  "missing_fields": [
    "charge_state_duration_and_interruption"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "execution_allowed": false,
  "weapon_requirement": "equipped_weapon",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "charge_state_duration_and_interruption"
  ],
  "source_action_condition": "消耗 MP；短暫蓄力"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 直拳（MAR-001）

- 階級：E；武器：徒手；類型：單體攻擊
- MP：0；傷害基值：1；屬性：STR × 0.4；骰式：1D4
- 動作條件：主動攻擊
- 規格版本：4；狀態：implemented；Validator：通過

### 原始效果
基本拳擊；不需裝備武器，傷害低於多數武器戰技。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "dice",
          "expression": "1d4+1"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "mar_001_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "attack",
  "design_notes": "自行補充的預設：直拳為單體徒手攻擊，採既有 damage_dice 1D4 與 base_damage_bonus 1；攻擊距離採 1.5 公尺（允許相鄰斜角格），AP 2；不增加失衡或控制效果。STR 作為命中屬性，attribute_coefficient 不加入傷害，以免與既有攻擊判定重複計算。",
  "range_meters": 1.5,
  "missing_fields": [],
  "schema_version": "1.0",
  "execution_allowed": true,
  "weapon_requirement": "unarmed"
}
```

### 驗證阻擋
- 無

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 低踢（MAR-002）

- 階級：E；武器：徒手；類型：失衡
- MP：0；傷害基值：1；屬性：DEX × 0.35；骰式：1D4
- 動作條件：主動攻擊
- 規格版本：4；狀態：implemented；Validator：通過

### 原始效果
攻擊下盤；命中後可輕微影響移動或站姿。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "dice",
          "expression": "1d4+1"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "mar_002_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "attack",
  "design_notes": "自行補充預設：低踢沿用既有 1D4+1 傷害；命中後使目標移動效率降至 50%，持續至下一回合結束；相同來源再次命中刷新持續時間，不疊加倍率；不新增倒地、暈眩或額外命中部位系統。",
  "range_meters": 1.5,
  "missing_fields": [],
  "schema_version": "1.0",
  "effect_components": [
    {
      "runtime": {
        "effect_type": "debuff",
        "stack_policy": "refresh",
        "target_filter": "target",
        "duration_rounds": 1,
        "movement_multiplier": 0.5
      },
      "effect_key": "movement_restriction",
      "component_key": "low_kick_movement_restriction",
      "missing_fields": [],
      "execution_allowed": true,
      "resolved_parameters": {
        "stack_policy": "refresh",
        "target_filter": "target",
        "duration_rounds": 1,
        "movement_multiplier": 0.5
      }
    }
  ],
  "execution_allowed": true,
  "weapon_requirement": "unarmed"
}
```

### 驗證阻擋
- 無

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 肘擊（MAR-003）

- 階級：D；武器：徒手；類型：近身攻擊
- MP：0；傷害基值：2；屬性：STR × 0.45；骰式：1D4
- 動作條件：近身貼靠
- 規格版本：3；狀態：implemented；Validator：通過

### 原始效果
近距離短促打擊；需要貼近目標。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "dice",
          "expression": "1d4+2"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "mar_003_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "attack",
  "design_notes": "自行補充預設：肘擊視為單體徒手直接物理攻擊；依既有 1D4 與固定加值 2；「近身貼靠」以距離不超過 1 公尺判定；AP 2；不額外創造擊退、暈眩或控制效果。",
  "range_meters": 1,
  "missing_fields": [],
  "schema_version": "1.0",
  "execution_allowed": true,
  "weapon_requirement": "unarmed"
}
```

### 驗證阻擋
- 無

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 摔投（MAR-004）

- 階級：D；武器：徒手；類型：摔投
- MP：0；傷害基值：1；屬性：STR × 0.35；骰式：1D4
- 動作條件：需先進入擒抱距離；對抗判定
- 規格版本：9；狀態：needs_specification；Validator：未通過

### 原始效果
力量或敏捷對抗成功後將目標摔倒；傷害有限，主要價值是控制。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "mp_cost": 0,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "1+STR*0.350+1d4"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "mar_004_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "control",
  "design_notes": "來源原文：力量或敏捷對抗成功後將目標摔倒；傷害有限，主要價值是控制。；動作條件：需先進入擒抱距離；對抗判定；武器：徒手。距離採武器類別暫定值 1.5m（assistant_default），待獨立審核。",
  "range_meters": 1.5,
  "missing_fields": [
    "opposed_check_formula_and_attribute_choice",
    "target_size_or_mass_restrictions",
    "prone_condition_and_recovery",
    "throw_distance_and_landing_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "execution_allowed": false,
  "weapon_requirement": "unarmed",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "opposed_check_formula_and_attribute_choice",
    "target_size_or_mass_restrictions",
    "prone_condition_and_recovery",
    "throw_distance_and_landing_rules"
  ],
  "source_action_condition": "需先進入擒抱距離；對抗判定",
  "specification_completion": "complete_with_manual_gm_adjudication"
}
```

### 驗證阻擋
- 仍有未解決規格欄位
- technique_damage_dsl_current_runtime_requires_action_mode_attack

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 關節制壓（MAR-005）

- 階級：C；武器：徒手；類型：擒拿
- MP：0；傷害基值：0；屬性：STR × 0；骰式：—
- 動作條件：擒抱成功後；持續對抗
- 規格版本：8；狀態：needs_specification；Validator：未通過

### 原始效果
限制目標一處肢體；目標可用力量或敏捷對抗掙脫。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "mp_cost": 0,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "action_mode": "control",
  "design_notes": "來源原文：限制目標一處肢體；目標可用力量或敏捷對抗掙脫。；動作條件：擒抱成功後；持續對抗；武器：徒手。距離採武器類別暫定值 1.5m（assistant_default），待獨立審核。",
  "range_meters": 1.5,
  "missing_fields": [
    "limb_action_restrictions",
    "opposed_check_formula",
    "escape_attempt_timing",
    "duration_or_maintenance_cost",
    "contact_requirement",
    "limb_injury_rule"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "execution_allowed": false,
  "weapon_requirement": "unarmed",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "limb_action_restrictions",
    "opposed_check_formula",
    "escape_attempt_timing",
    "duration_or_maintenance_cost",
    "contact_requirement",
    "limb_injury_rule"
  ],
  "source_action_condition": "擒抱成功後；持續對抗",
  "specification_completion": "complete_with_manual_gm_adjudication"
}
```

### 驗證阻擋
- 仍有未解決規格欄位
- technique_non_damage_effect_executor_not_connected

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 連環拳（MAR-006）

- 階級：C；武器：徒手；類型：連擊
- MP：0；傷害基值：1；屬性：DEX × 0.3；骰式：1D4
- 動作條件：主動動作；最多三段
- 規格版本：8；狀態：needs_specification；Validator：未通過

### 原始效果
多段攻擊，每段單獨判定；每段傷害低，且可能因受擊中斷。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "mp_cost": 0,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "1+DEX*0.300+1d4"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "mar_006_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "multi_hit",
  "design_notes": "來源原文：多段攻擊，每段單獨判定；每段傷害低，且可能因受擊中斷。；動作條件：主動動作；最多三段；武器：徒手。距離採武器類別暫定值 1.5m（assistant_default），待獨立審核。",
  "range_meters": 1.5,
  "missing_fields": [
    "three_hit_action_point_schedule",
    "per_hit_target_and_hit_roll_binding",
    "per_hit_interruption_lifecycle"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "execution_allowed": false,
  "weapon_requirement": "unarmed",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "three_hit_action_point_schedule",
    "per_hit_target_and_hit_roll_binding",
    "per_hit_interruption_lifecycle"
  ],
  "source_action_condition": "主動動作；最多三段",
  "specification_completion": "complete_with_manual_gm_adjudication"
}
```

### 驗證阻擋
- 仍有未解決規格欄位
- technique_damage_dsl_current_runtime_requires_action_mode_attack

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 鐵布衫（MAR-007）

- 階級：B；武器：徒手／防禦；類型：防禦
- MP：0；傷害基值：0；屬性：CON × 0；骰式：—
- 動作條件：消耗主要動作；持續短時間
- 規格版本：5；狀態：implemented；Validator：通過

### 原始效果
以體質與呼吸控制降低受到的物理傷害；不能抵銷法術或特殊穿透效果。

### 資料庫執行規格
```json
{
  "state_kind": "preparation",
  "action_mode": "stateful_action",
  "design_notes": "恢復既有已接線鐵布衫準備狀態：assistant_default 減免一般物理傷害20%，持續1回合，AP 2；不影響法術、真實傷害或特殊穿透；同類狀態取最高值不疊加。數值仍須獨立審核。",
  "state_action": {
    "trigger": "while_active",
    "effect_type": "physical_damage_reduction",
    "stack_policy": "max",
    "target_filter": "self",
    "duration_rounds": 1,
    "damage_class_scope": "physical",
    "interrupt_on_hp_damage": false,
    "damage_reduction_percent": 20
  },
  "missing_fields": [],
  "schema_version": "1.0",
  "action_point_cost": 2,
  "execution_allowed": true,
  "state_duration_rounds": 1
}
```

### 驗證阻擋
- 無

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 崩山肘（MAR-008）

- 階級：A；武器：徒手；類型：魔力強化
- MP：2；傷害基值：3；屬性：STR × 0.6；骰式：1D8
- 動作條件：消耗 MP；近身蓄力
- 規格版本：9；狀態：needs_specification；Validator：未通過

### 原始效果
以魔力強化肘擊造成高衝擊；需貼身並消耗 MP，作為少數爆發型體術。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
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
          "expression": "3+STR*0.600+1d8"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "mar_008_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "attack",
  "design_notes": "來源原文：以魔力強化肘擊造成高衝擊；需貼身並消耗 MP，作為少數爆發型體術。；動作條件：消耗 MP；近身蓄力；武器：徒手。距離採武器類別暫定值 1.5m（assistant_default），待獨立審核。",
  "range_meters": 1.5,
  "missing_fields": [
    "charge_state_duration_and_interruption"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "execution_allowed": false,
  "weapon_requirement": "unarmed",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "charge_state_duration_and_interruption"
  ],
  "source_action_condition": "消耗 MP；近身蓄力"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 棍擊（PSM-001）

- 階級：E；武器：棍；類型：單體攻擊
- MP：0；傷害基值：1；屬性：STR × 0.4；骰式：1D4
- 動作條件：主動攻擊
- 規格版本：3；狀態：implemented；Validator：通過

### 原始效果
以棍身進行基本打擊；攻擊距離略長於徒手，但傷害仍低於多數武器技。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "dice",
          "expression": "1d4+1"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "psm_001_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "attack",
  "design_notes": "自行補充預設：棍擊為單體直接物理攻擊；依既有 1D4+1；棍類武器射程採 2 公尺；AP 2；不額外創造擊退或失衡。",
  "range_meters": 2,
  "missing_fields": [],
  "schema_version": "1.0",
  "execution_allowed": true,
  "weapon_requirement": "equipped_weapon"
}
```

### 驗證阻擋
- 無

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 架棍格擋（PSM-002）

- 階級：D；武器：棍；類型：防禦／格擋
- MP：0；傷害基值：0；屬性：CON × 0；骰式：—
- 動作條件：反應；受到近戰攻擊時
- 規格版本：7；狀態：needs_specification；Validator：未通過

### 原始效果
以棍身卸開攻擊；成功判定後降低本次受到的物理傷害，不直接造成傷害。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "mp_cost": 0,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "action_mode": "reaction",
  "design_notes": "來源原文：以棍身卸開攻擊；成功判定後降低本次受到的物理傷害，不直接造成傷害。；動作條件：反應；受到近戰攻擊時；武器：棍。距離採武器類別暫定值 2m（assistant_default），待獨立審核。",
  "range_meters": 2,
  "missing_fields": [
    "reaction_window_and_priority",
    "guard_check_formula",
    "damage_reduction_formula_and_reaction_consumption"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "execution_allowed": false,
  "weapon_requirement": "staff",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "reaction_window_and_priority",
    "guard_check_formula",
    "damage_reduction_formula_and_reaction_consumption"
  ],
  "source_action_condition": "反應；受到近戰攻擊時",
  "specification_completion": "complete_with_manual_gm_adjudication"
}
```

### 驗證阻擋
- 仍有未解決規格欄位
- technique_non_damage_effect_executor_not_connected

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 橫掃棍（PSM-003）

- 階級：D；武器：棍；類型：範圍／失衡
- MP：0；傷害基值：1；屬性：STR × 0.35；骰式：1D4
- 動作條件：主動攻擊；近身範圍
- 規格版本：8；狀態：needs_specification；Validator：未通過

### 原始效果
以棍身橫掃對手下盤；命中後可造成輕微失衡，傷害偏低。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "mp_cost": 0,
  "targeting": {
    "mode": "multi_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "1+STR*0.350+1d4"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "psm_003_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "area_attack",
  "design_notes": "來源原文：以棍身橫掃對手下盤；命中後可造成輕微失衡，傷害偏低。；動作條件：主動攻擊；近身範圍；武器：棍。距離採武器類別暫定值 2m（assistant_default），待獨立審核。",
  "range_meters": 2,
  "missing_fields": [
    "sweep_area_footprint",
    "per_target_hit_and_imbalance_resolution",
    "resistance_and_duration"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "execution_allowed": false,
  "weapon_requirement": "equipped_weapon",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "sweep_area_footprint",
    "per_target_hit_and_imbalance_resolution",
    "resistance_and_duration"
  ],
  "source_action_condition": "主動攻擊；近身範圍",
  "specification_completion": "complete_with_manual_gm_adjudication"
}
```

### 驗證阻擋
- 仍有未解決規格欄位
- technique_damage_dsl_current_runtime_requires_action_mode_attack
- technique_damage_dsl_current_runtime_requires_single_target

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 連環棍打（PSM-004）

- 階級：C；武器：棍；類型：連擊
- MP：0；傷害基值：1；屬性：DEX × 0.3；骰式：1D4
- 動作條件：主動動作；最多兩段
- 規格版本：8；狀態：needs_specification；Validator：未通過

### 原始效果
連續以棍身打擊，每段獨立命中判定；單段傷害較低，容易被格擋或中斷。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "mp_cost": 0,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "1+DEX*0.300+1d4"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "psm_004_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "multi_hit",
  "design_notes": "來源原文：連續以棍身打擊，每段獨立命中判定；單段傷害較低，容易被格擋或中斷。；動作條件：主動動作；最多兩段；武器：棍。距離採武器類別暫定值 2m（assistant_default），待獨立審核。",
  "range_meters": 2,
  "missing_fields": [
    "two_hit_action_point_schedule",
    "per_hit_target_and_hit_roll_binding",
    "per_hit_interruption_lifecycle"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "execution_allowed": false,
  "weapon_requirement": "equipped_weapon",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "two_hit_action_point_schedule",
    "per_hit_target_and_hit_roll_binding",
    "per_hit_interruption_lifecycle"
  ],
  "source_action_condition": "主動動作；最多兩段",
  "specification_completion": "complete_with_manual_gm_adjudication"
}
```

### 驗證阻擋
- 仍有未解決規格欄位
- technique_damage_dsl_current_runtime_requires_action_mode_attack

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 崩岳重棍（PSM-005）

- 階級：B；武器：棍；類型：重擊／破勢
- MP：0；傷害基值：2；屬性：STR × 0.45；骰式：1D6
- 動作條件：主動攻擊；需雙手持棍
- 規格版本：9；狀態：needs_specification；Validator：未通過

### 原始效果
以全身力量揮出重擊；可對護盾或防禦架勢施加較高破勢壓力，但前搖明顯。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "mp_cost": 0,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "2+STR*0.450+1d6"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "psm_005_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "attack",
  "design_notes": "來源原文：以全身力量揮出重擊；可對護盾或防禦架勢施加較高破勢壓力，但前搖明顯。；動作條件：主動攻擊；需雙手持棍；武器：棍。距離採武器類別暫定值 2m（assistant_default），待獨立審核。",
  "range_meters": 2,
  "missing_fields": [
    "two_handed_weapon_equipment_enforcement",
    "windup_and_interruption_rule",
    "shield_or_guard_break_pressure_formula"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "execution_allowed": false,
  "weapon_requirement": "equipped_weapon",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "two_handed_weapon_equipment_enforcement",
    "windup_and_interruption_rule",
    "shield_or_guard_break_pressure_formula"
  ],
  "source_action_condition": "主動攻擊；需雙手持棍"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 震地棍（PSM-006）

- 階級：A；武器：棍；類型：魔力強化／範圍
- MP：2；傷害基值：3；屬性：STR × 0.55；骰式：1D6
- 動作條件：消耗 MP；雙手持棍並蓄力
- 規格版本：8；狀態：needs_specification；Validator：未通過

### 原始效果
將少量魔力導入棍身後重擊地面，對近距離範圍造成衝擊與失衡；傷害低於同級高爆發法術。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "mp_cost": 2,
  "targeting": {
    "mode": "multi_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "3+STR*0.550+1d6"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "psm_006_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "area_attack",
  "design_notes": "來源原文：將少量魔力導入棍身後重擊地面，對近距離範圍造成衝擊與失衡；傷害低於同級高爆發法術。；動作條件：消耗 MP；雙手持棍並蓄力；武器：棍。距離採武器類別暫定值 2m（assistant_default），待獨立審核。",
  "range_meters": 2,
  "missing_fields": [
    "area_shape_and_grid_footprint",
    "per_target_damage_and_imbalance_resolution",
    "charge_and_two_handed_weapon_enforcement"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "execution_allowed": false,
  "weapon_requirement": "equipped_weapon",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "area_shape_and_grid_footprint",
    "per_target_damage_and_imbalance_resolution",
    "charge_and_two_handed_weapon_enforcement"
  ],
  "source_action_condition": "消耗 MP；雙手持棍並蓄力",
  "specification_completion": "complete_with_manual_gm_adjudication"
}
```

### 驗證阻擋
- 仍有未解決規格欄位
- technique_damage_dsl_current_runtime_requires_action_mode_attack
- technique_damage_dsl_current_runtime_requires_single_target

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 直刺（SP-001）

- 階級：E；武器：槍／長柄武器；類型：單體攻擊
- MP：0；傷害基值：2；屬性：DEX × 0.5；骰式：1D4
- 動作條件：主動攻擊
- 規格版本：3；狀態：implemented；Validator：通過

### 原始效果
以槍尖進行直接刺擊；保持距離是主要優勢。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "dice",
          "expression": "1d4+2"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "sp_001_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "attack",
  "design_notes": "自行補充預設：直刺為單體直接物理攻擊；依既有 1D4+2；槍／長柄武器射程採 2 公尺；AP 2；不額外創造穿透或失衡。",
  "range_meters": 2,
  "missing_fields": [],
  "schema_version": "1.0",
  "execution_allowed": true,
  "weapon_requirement": "equipped_weapon"
}
```

### 驗證阻擋
- 無

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 架槍（SP-002）

- 階級：D；武器：槍／長柄武器；類型：迎擊
- MP：0；傷害基值：1；屬性：DEX × 0.35；骰式：1D4
- 動作條件：準備動作；迎擊突進者
- 規格版本：8；狀態：needs_specification；Validator：未通過

### 原始效果
建立迎擊姿態；敵人進入槍尖範圍時可反應攻擊。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "mp_cost": 0,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "1+DEX*0.350+1d4"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "sp_002_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "reaction",
  "design_notes": "來源原文：建立迎擊姿態；敵人進入槍尖範圍時可反應攻擊。；動作條件：準備動作；迎擊突進者；武器：槍／長柄武器。距離採武器類別暫定值 2m（assistant_default），待獨立審核。",
  "range_meters": 2,
  "missing_fields": [
    "stance_setup_and_duration",
    "reaction_window_and_priority",
    "trigger_event_binding_and_counter_resolution"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "execution_allowed": false,
  "weapon_requirement": "equipped_weapon",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "stance_setup_and_duration",
    "reaction_window_and_priority",
    "trigger_event_binding_and_counter_resolution"
  ],
  "source_action_condition": "準備動作；迎擊突進者",
  "specification_completion": "complete_with_manual_gm_adjudication"
}
```

### 驗證阻擋
- 仍有未解決規格欄位
- technique_damage_dsl_current_runtime_requires_action_mode_attack

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 挑擊（SP-003）

- 階級：D；武器：槍／棍；類型：失衡
- MP：0；傷害基值：2；屬性：STR × 0.45；骰式：1D4
- 動作條件：主動攻擊
- 規格版本：4；狀態：implemented；Validator：通過

### 原始效果
由下往上挑擊；可迫使較輕型目標失去平衡。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "dice",
          "expression": "1d4+2"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "sp_003_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "attack",
  "design_notes": "槍／棍單體物理攻擊。來源提及可使較輕型目標失衡，但未定義體型門檻、抵抗、持續時間；保留 GM 裁定，不自動施加失衡。2m 為 assistant_default。",
  "range_meters": 2,
  "missing_fields": [],
  "schema_version": "1.0",
  "effect_components": [],
  "execution_allowed": true,
  "weapon_requirement": "equipped_weapon"
}
```

### 驗證阻擋
- 無

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 穿陣突刺（SP-004）

- 階級：C；武器：槍／長柄武器；類型：突進
- MP：0；傷害基值：2；屬性：STR × 0.5；骰式：1D6
- 動作條件：直線移動後攻擊
- 規格版本：8；狀態：needs_specification；Validator：未通過

### 原始效果
沿直線突進並刺擊；移動路徑受地形與阻擋限制。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "mp_cost": 0,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "2+STR*0.500+1d6"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "sp_004_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "movement_attack",
  "design_notes": "來源原文：沿直線突進並刺擊；移動路徑受地形與阻擋限制。；動作條件：直線移動後攻擊；武器：槍／長柄武器。距離採武器類別暫定值 2m（assistant_default），待獨立審核。",
  "range_meters": 2,
  "missing_fields": [
    "movement_path_and_collision_resolution",
    "movement_cost_and_attack_order",
    "interruption_and_destination_validation"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "execution_allowed": false,
  "weapon_requirement": "equipped_weapon",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "movement_path_and_collision_resolution",
    "movement_cost_and_attack_order",
    "interruption_and_destination_validation"
  ],
  "source_action_condition": "直線移動後攻擊",
  "specification_completion": "complete_with_manual_gm_adjudication"
}
```

### 驗證阻擋
- 仍有未解決規格欄位
- technique_damage_dsl_current_runtime_requires_action_mode_attack

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 掃腿槍（SP-005）

- 階級：C；武器：槍／棍；類型：控制
- MP：0；傷害基值：1；屬性：DEX × 0.35；骰式：1D4
- 動作條件：近身攻擊
- 規格版本：9；狀態：needs_specification；Validator：未通過

### 原始效果
以槍桿掃擊下盤；命中後可造成短暫失衡，傷害不高。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "mp_cost": 0,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "1+DEX*0.350+1d4"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "sp_005_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "control",
  "design_notes": "來源原文：以槍桿掃擊下盤；命中後可造成短暫失衡，傷害不高。；動作條件：近身攻擊；武器：槍／棍。距離採武器類別暫定值 2m（assistant_default），待獨立審核。",
  "range_meters": 2,
  "missing_fields": [
    "imbalance_resistance_formula",
    "effect_duration",
    "movement_and_action_penalties"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "execution_allowed": false,
  "weapon_requirement": "equipped_weapon",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "imbalance_resistance_formula",
    "effect_duration",
    "movement_and_action_penalties"
  ],
  "source_action_condition": "近身攻擊",
  "specification_completion": "complete_with_manual_gm_adjudication"
}
```

### 驗證阻擋
- 仍有未解決規格欄位
- technique_damage_dsl_current_runtime_requires_action_mode_attack

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 封鎖戰線（SP-006）

- 階級：B；武器：槍／長柄武器；類型：區域控制
- MP：0；傷害基值：1；屬性：STR × 0.4；骰式：1D4
- 動作條件：維持姿態；反應
- 規格版本：8；狀態：needs_specification；Validator：未通過

### 原始效果
控制一段狹窄區域，限制敵人直接接近；不提供必中效果。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "mp_cost": 0,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "1+STR*0.400+1d4"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "sp_006_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "control",
  "design_notes": "來源原文：控制一段狹窄區域，限制敵人直接接近；不提供必中效果。；動作條件：維持姿態；反應；武器：槍／長柄武器。距離採武器類別暫定值 2m（assistant_default），待獨立審核。",
  "range_meters": 2,
  "missing_fields": [
    "controlled_zone_grid_footprint",
    "entry_exit_and_intercept_triggers",
    "duration_and_maintenance"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "execution_allowed": false,
  "weapon_requirement": "equipped_weapon",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "controlled_zone_grid_footprint",
    "entry_exit_and_intercept_triggers",
    "duration_and_maintenance"
  ],
  "source_action_condition": "維持姿態；反應",
  "specification_completion": "complete_with_manual_gm_adjudication"
}
```

### 驗證阻擋
- 仍有未解決規格欄位
- technique_damage_dsl_current_runtime_requires_action_mode_attack

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 雷鳴貫穿（SP-007）

- 階級：A；武器：槍；類型：魔力強化
- MP：4；傷害基值：4；屬性：STR × 0.7；骰式：2D6
- 動作條件：消耗 MP；直線蓄力攻擊
- 規格版本：9；狀態：needs_specification；Validator：未通過

### 原始效果
魔力沿槍身集中後貫穿目標；高傷害但需直線空間與蓄力。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "mp_cost": 4,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "4+STR*0.700+2d6"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "sp_007_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "attack",
  "design_notes": "來源原文：魔力沿槍身集中後貫穿目標；高傷害但需直線空間與蓄力。；動作條件：消耗 MP；直線蓄力攻擊；武器：槍。距離採武器類別暫定值 2m（assistant_default），待獨立審核。",
  "range_meters": 2,
  "missing_fields": [
    "charge_state_and_linear_path_enforcement"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "execution_allowed": false,
  "weapon_requirement": "equipped_weapon",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "charge_state_and_linear_path_enforcement"
  ],
  "source_action_condition": "消耗 MP；直線蓄力攻擊"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 斜斬（SWR-001）

- 階級：E；武器：單手劍；類型：單體攻擊
- MP：0；傷害基值：2；屬性：STR × 0.5；骰式：1D4
- 動作條件：主動攻擊
- 規格版本：3；狀態：implemented；Validator：通過

### 原始效果
快速斜向斬擊，造成基礎物理傷害。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "dice",
          "expression": "1d4+2"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "swr_001_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "attack",
  "design_notes": "自行補充預設：斜斬為單體直接物理攻擊；依既有 1D4+2；單手劍射程採 1.5 公尺；AP 2；不額外創造破甲或格擋削弱。",
  "range_meters": 1.5,
  "missing_fields": [],
  "schema_version": "1.0",
  "execution_allowed": true,
  "weapon_requirement": "equipped_weapon"
}
```

### 驗證阻擋
- 無

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 格擋反擊（SWR-002）

- 階級：D；武器：單手劍／劍盾；類型：反擊
- MP：0；傷害基值：1；屬性：DEX × 0.4；骰式：1D4
- 動作條件：成功格擋近戰攻擊後；反應
- 規格版本：8；狀態：needs_specification；Validator：未通過

### 原始效果
格擋成功後立即反擊；反擊傷害偏低。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "mp_cost": 0,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "1+DEX*0.400+1d4"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "swr_002_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "reaction",
  "design_notes": "來源原文：格擋成功後立即反擊；反擊傷害偏低。；動作條件：成功格擋近戰攻擊後；反應；武器：單手劍／劍盾。距離採武器類別暫定值 1.5m（assistant_default），待獨立審核。",
  "range_meters": 1.5,
  "missing_fields": [
    "successful_guard_event_binding",
    "reaction_window_and_priority",
    "counterattack_resolution_and_resource_cost"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "execution_allowed": false,
  "weapon_requirement": "equipped_weapon",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "successful_guard_event_binding",
    "reaction_window_and_priority",
    "counterattack_resolution_and_resource_cost"
  ],
  "source_action_condition": "成功格擋近戰攻擊後；反應",
  "specification_completion": "complete_with_manual_gm_adjudication"
}
```

### 驗證阻擋
- 仍有未解決規格欄位
- technique_damage_dsl_current_runtime_requires_action_mode_attack

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 突刺（SWR-003）

- 階級：D；武器：劍；類型：穿刺
- MP：0；傷害基值：2；屬性：DEX × 0.5；骰式：1D6
- 動作條件：直線近戰攻擊
- 規格版本：3；狀態：implemented；Validator：通過

### 原始效果
集中力量刺擊；對未防備目標較容易命中，但不額外提高大量傷害。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "dice",
          "expression": "1d6+2"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "swr_003_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "attack",
  "design_notes": "直線近戰攻擊；對未防備目標較容易命中，但來源未定義命中優勢的數值或觸發條件，保留 GM 裁定，不自動加成。1.5m 為 assistant_default。",
  "range_meters": 1.5,
  "missing_fields": [],
  "schema_version": "1.0",
  "effect_components": [],
  "execution_allowed": true,
  "weapon_requirement": "equipped_weapon"
}
```

### 驗證阻擋
- 無

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 破勢斬（SWR-004）

- 階級：C；武器：劍；類型：破防
- MP：0；傷害基值：1；屬性：STR × 0.4；骰式：1D4
- 動作條件：主動攻擊；命中後
- 規格版本：4；狀態：implemented；Validator：通過

### 原始效果
降低目標短時間內的防禦或格擋效率；傷害低於同級純輸出法術。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "dice",
          "expression": "1d4+1"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "swr_004_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "attack",
  "design_notes": "自行補充預設：破勢斬命中後降低目標固定防禦與玩家主動防禦判定 2 點，持續 1 回合；重複命中刷新持續時間，不疊加懲罰；不降低護甲值、不移除護盾、不影響法術抗性。",
  "range_meters": 1.5,
  "missing_fields": [],
  "schema_version": "1.0",
  "effect_components": [
    {
      "runtime": {
        "effect_type": "debuff",
        "stack_policy": "refresh",
        "target_filter": "target",
        "defense_penalty": 2,
        "duration_rounds": 1
      },
      "effect_key": "defense_break",
      "component_key": "defense_break_on_hit",
      "missing_fields": [],
      "execution_allowed": true,
      "resolved_parameters": {
        "stack_policy": "refresh",
        "target_filter": "target",
        "defense_penalty": 2,
        "duration_rounds": 1
      }
    }
  ],
  "execution_allowed": true,
  "weapon_requirement": "equipped_weapon"
}
```

### 驗證阻擋
- 無

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 連環劍擊（SWR-005）

- 階級：C；武器：劍；類型：連擊
- MP：0；傷害基值：1；屬性：DEX × 0.35；骰式：1D4
- 動作條件：消耗主要動作；最多兩段
- 規格版本：8；狀態：needs_specification；Validator：未通過

### 原始效果
可進行兩次較弱攻擊；每段獨立判定，第二段不保證命中。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "mp_cost": 0,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "1+DEX*0.350+1d4"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "swr_005_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "multi_hit",
  "design_notes": "來源原文：可進行兩次較弱攻擊；每段獨立判定，第二段不保證命中。；動作條件：消耗主要動作；最多兩段；武器：劍。距離採武器類別暫定值 1.5m（assistant_default），待獨立審核。",
  "range_meters": 1.5,
  "missing_fields": [
    "two_hit_action_point_schedule",
    "per_hit_target_and_hit_roll_binding",
    "per_hit_interruption_lifecycle"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "execution_allowed": false,
  "weapon_requirement": "equipped_weapon",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "two_hit_action_point_schedule",
    "per_hit_target_and_hit_roll_binding",
    "per_hit_interruption_lifecycle"
  ],
  "source_action_condition": "消耗主要動作；最多兩段",
  "specification_completion": "complete_with_manual_gm_adjudication"
}
```

### 驗證阻擋
- 仍有未解決規格欄位
- technique_damage_dsl_current_runtime_requires_action_mode_attack

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 旋身斬（SWR-006）

- 階級：B；武器：劍；類型：近身範圍
- MP：0；傷害基值：2；屬性：STR × 0.45；骰式：1D6
- 動作條件：主動攻擊；周圍近身目標
- 規格版本：8；狀態：needs_specification；Validator：未通過

### 原始效果
對周圍敵人造成分散的低至中等傷害；多目標時每個目標分別判定。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "mp_cost": 0,
  "targeting": {
    "mode": "multi_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "2+STR*0.450+1d6"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "swr_006_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "area_attack",
  "design_notes": "來源原文：對周圍敵人造成分散的低至中等傷害；多目標時每個目標分別判定。；動作條件：主動攻擊；周圍近身目標；武器：劍。距離採武器類別暫定值 1.5m（assistant_default），待獨立審核。",
  "range_meters": 1.5,
  "missing_fields": [
    "spin_area_footprint",
    "per_target_hit_and_damage_resolution",
    "ally_and_caster_exclusion_rules"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "execution_allowed": false,
  "weapon_requirement": "equipped_weapon",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "spin_area_footprint",
    "per_target_hit_and_damage_resolution",
    "ally_and_caster_exclusion_rules"
  ],
  "source_action_condition": "主動攻擊；周圍近身目標",
  "specification_completion": "complete_with_manual_gm_adjudication"
}
```

### 驗證阻擋
- 仍有未解決規格欄位
- technique_damage_dsl_current_runtime_requires_action_mode_attack
- technique_damage_dsl_current_runtime_requires_single_target

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

## 流光斷空（SWR-007）

- 階級：A；武器：劍；類型：魔力強化
- MP：3；傷害基值：4；屬性：STR × 0.7；骰式：2D6
- 動作條件：消耗 MP；蓄勢後攻擊
- 規格版本：9；狀態：needs_specification；Validator：未通過

### 原始效果
以魔力強化劍刃形成高速斬擊；爆發較高，但仍受命中、防禦與 MP 成本限制。

### 資料庫執行規格
```json
{
  "ap_cost": 2,
  "mp_cost": 3,
  "targeting": {
    "mode": "single_target",
    "requires_map_position": true
  },
  "damage_dsl": {
    "components": [
      {
        "amount": {
          "mode": "attribute_formula",
          "expression": "4+STR*0.700+2d6"
        },
        "origin": "direct",
        "trigger": "on_hit",
        "damage_class": "physical",
        "component_key": "swr_007_damage"
      }
    ],
    "schema_version": "1.0"
  },
  "action_mode": "attack",
  "design_notes": "來源原文：以魔力強化劍刃形成高速斬擊；爆發較高，但仍受命中、防禦與 MP 成本限制。；動作條件：消耗 MP；蓄勢後攻擊；武器：劍。距離採武器類別暫定值 1.5m（assistant_default），待獨立審核。",
  "range_meters": 1.5,
  "missing_fields": [
    "charge_state_duration_and_interruption"
  ],
  "schema_version": "1.0",
  "execution_policy": "manual_gm_adjudication_required",
  "execution_allowed": false,
  "weapon_requirement": "equipped_weapon",
  "ai_adjudication_rule": "Do not infer or invent missing mechanics; pause and request a human GM ruling.",
  "gm_adjudicated_fields": [
    "charge_state_duration_and_interruption"
  ],
  "source_action_condition": "消耗 MP；蓄勢後攻擊"
}
```

### 驗證阻擋
- 仍有未解決規格欄位

### 啟用要求
- 檢查武器、彈藥、AP／MP、動作條件、距離與目標合法性。
- 多段、範圍、反擊、控制、擒抱及狀態型戰技須有對應 runtime lifecycle。
- exact spec revision 必須由不同於提交者的管理員核准。

