# 法術動態傷害 Runtime：現況盤點與設計限制

更新日期：2026-12-02

## 本輪結論

本輪完成資料結構與現有法術結算入口盤點，**尚未建立動態傷害 Runtime 表、解析器或執行器**。目前技能規格並沒有足夠一致的傷害欄位可供安全通用解析；而施法紀錄本身也沒有目標資料。因此暫不修改正式扣血入口，維持 fail-closed。

## 施法紀錄與目標資訊

目前 `private.cast_character_spell(p_character_id uuid, p_spell_id text, p_action_point_cost integer)`：

1. 驗證角色所有權、存活／失能狀態、行動限制、戰鬥回合、法術學習狀態及 MP。
2. 扣除 MP 與必要 AP。
3. 寫入 `public.spell_cast_logs`。
4. 由 INSERT trigger 自動保存 `spell_spec_snapshot`。

目前 `spell_cast_logs` 欄位包括施法者角色、spell_id、MP 前後值、encounter_id、action point cost、resolution_status、combat_action_log_id 與不可變 spell_spec_snapshot；**沒有 target_character_id、targets、component runtime 或本次骰值**。施法函式也沒有目標參數。

現有目標選取發生在 GM 結算階段：
- `private.record_spell_damage_batch(p_log_id uuid, p_targets jsonb)` 接收目標陣列，每項包含 target_character_id、amount、note。
- 函式會驗證 GM 權限、施法紀錄成功、遭遇有效、目標為本場有效參戰者，並鎖定目標角色。
- 但目前 `amount` 是 GM 呼叫時提供的數值，並非由不可變技能快照及目標即時屬性自動解析而來。
- `private.record_spell_effect(...)` 的 damage 分支同樣接受 p_amount。
- 因此這些入口目前仍是 GM 手動數值結算，不等於可信的動態技能 Runtime。

## 95 筆法術規格的 JSON 結構盤點

資料庫目前有 95 筆 source_kind=spell 的規格；21 筆包含 effect_components 陣列。所有已盤點法術規格均未達 implemented 執行條件。

mechanics 常見頂層鍵包括：
- execution_allowed（28）
- missing_fields（25）
- effect_components（21）
- effect_type（7）
- mp_cost（7）
- damage_components（1）

effect_components 常見鍵包括：
- effect_key（25）
- trigger（19）
- resistance_attribute（9）
- tick_interval（7）
- damage_per_tick（7）
- damage_type（7）
- duration_rounds（7）

重要的不一致例子：
- `SPELL-CMP-003` 在頂層使用 `damage_components: {fire: 5, total: 10, lightning: 5}`，同時在效果元件中定義 burning tick 與 paralysis。
- `SPELL-CMP-002` 把 `damage_components` 放在 paralysis 元件內，且使用 holy／lightning 分項。
- `SPELL-FIR-002` 使用 `confirmed_source_rules.damage_formula` 字串 `4 + INT + 2d6`，並有重新擲骰及持續光束規則。
- `SPELL-FIR-010` 的 `damage_per_tick` 是物件，內含公式、damage_type 與 reroll_each_tick，而非單一數值。
- `SPELL-FIR-003` 有燃燒 tick 與 burn_damage_multiplier，且倍率帶 floor rounding。
- `SPELL-ICE-007` 的冰凍元件雖有 damage_per_tick=5，但技能仍 needs_specification，且冰封累積、CON 抵抗與完全凍結 runtime 均未完成。

因此不能只用一組 JSON path 假設所有傷害欄位格式一致；不能把 damage_components 的元素名稱直接當作 damage_class；也不能把 damage_per_tick 一律視為已確認的 raw damage。

## 動態 Runtime 必要欄位（設計草案，尚未建表）

未來每次施法、每個目標、每個傷害元件應至少保存：
- cast_log_id
- target_character_id
- component_key（穩定元件識別碼）
- source_effect_spec_id、rule_version、snapshot reference
- damage_class（physical／magic／true；effect／percentage 必須先解析底層分類）
- damage_element（依 damage_class 規則指定）
- raw_damage 與其計算依據
- percentage_basis_key、basis_value、percentage（只適用百分比技能）
- server_rolls／formula evaluation record（由伺服器可信骰務／公式引擎產生）
- resolved_at、resolver_version
- execution status 與 blockers

這是多目標、多元件設計的必要資料方向，不是已建立的資料表 schema。應以 cast log + target + component 作為冪等識別依據，並在同一交易中完成 runtime 建立與傷害事件結算，避免重複套用。

## 實作前置條件

1. 先定義統一的技能傷害 DSL／JSON schema，明確區分固定值、屬性公式、骰式、百分比基準、元素及底層傷害分類。
2. 決定目標選取生命週期：目前施法紀錄不含目標；可以在可信 GM 結算入口驗證並保存目標，但不能假設 cast 時已經選定。
3. 建立伺服器端公式／骰式解析器；禁止執行任意 SQL／JavaScript，也不接受 client 提供 raw_damage、dice result、percentage basis 或 damage class。
4. 對每個 component 先通過 implementation_status、execution_allowed、missing_fields 與 required_parameters 驗證。
5. 以資料庫 fixture 測試不同 schema；沒有已實裝法術時，不偽造正式施法紀錄或真實角色資料。
6. 只有在 runtime 與 damage mitigation、shield、HP、damage event／受傷後抵抗能於同一交易整合後，才接入正式扣血入口。

## 本輪已驗證

- spell_cast_logs 欄位、constraints、RLS policies 與 triggers 已盤點。
- RLS 已啟用；目前兩個 SELECT policies 限制 GM/admin 與角色擁有者讀取。
- 快照 INSERT trigger 與 UPDATE immutable trigger 各一個。
- cast function 無 target 參數，spell_cast_logs 無 target 欄位。
- spell_cast_logs 目前 0 筆。
- 95 筆法術規格、21 筆含 effect_components array。
- 現有 GM damage batch 仍接收 GM 提供的 amount；尚未由技能規格自動解析。
- 尚未建立 runtime table、resolver、worker 或新的扣血流程。
- 未進行瀏覽器、雙帳號或真實 encounter E2E 測試。

## 相關文件

- [元素抗性與傷害分類計算契約](./ELEMENTAL_RESISTANCE.md)


## 統一傷害 DSL v1.0（結構契約，尚未成為技能執行規格）

本輪依照現有資料庫真實 mechanics 欄位盤點，新增一個正規化的傷害 DSL 契約。它是**新技能規格應採用的標準格式**，不是把舊有 95 筆法術自動轉換後的結果。

### 頂層結構

```json
{
  "schema_version": "1.0",
  "components": [
    {
      "component_key": "fire_bolt_hit",
      "trigger": "on_hit",
      "origin": "direct",
      "damage_class": "magic",
      "damage_element": "fire",
      "amount": { "mode": "fixed", "value": 18 }
    }
  ]
}
```

### 欄位規則

- `component_key`：同一技能內穩定且唯一的元件識別碼；後續 runtime 以它區分多段傷害。
- `trigger`：觸發時機標籤，例如 `on_hit`、`each_round`。目前只做非空檢查，實際觸發語義需由對應 resolver 支援。
- `origin`：`direct` 或 `effect`。這是傷害來源分類，不是防禦分類。
- `damage_class`：必須是 `physical`、`magic`、`true` 其中之一。百分比與效果傷害不得作為底層防禦分類。
- `damage_element`：僅 magic 必須指定；目前 validator 接受 non_elemental、fire、ice、lightning、water、earth、wind、light、dark、holy、shadow。非 magic 不得指定元素。
- `effect_key`：當 origin=effect 時必填，用於連結來源狀態／效果。
- `amount.mode`：`fixed`、`dice`、`attribute_formula` 或 `percentage`。
  - fixed：`value` 為非負數值。
  - dice：`expression` 為骰式描述；目前不解析、不擲骰。
  - attribute_formula：`expression` 為受限公式描述；目前不解析、不執行。
  - percentage：必須由技能指定 `basis_key` 與 0–100 的 `percentage`。允許基準為 current_hp、max_hp、current_mp、max_mp、STR/DEX/CON/INT/WIS/CHA/WIL/LUK 對應的小寫 key。
- 真實傷害依既定規則略過護甲、抗性與護盾；正式 runtime 必須將此防禦路徑明確傳遞至後段結算，不可由 client 決定。

### 範例：持續燃燒效果

```json
{
  "schema_version": "1.0",
  "components": [
    {
      "component_key": "burn_tick",
      "trigger": "each_round",
      "origin": "effect",
      "effect_key": "burning",
      "damage_class": "magic",
      "damage_element": "fire",
      "amount": {
        "mode": "percentage",
        "basis_key": "max_hp",
        "percentage": 5
      }
    }
  ]
}
```

此範例只展示結構，不代表燃燒效果的實際規則或數值已被裁定。

### 資料庫驗證器

已新增 `private.ir_validate_damage_dsl(jsonb)`：
- immutable、security invoker、固定空 search_path。
- 驗證 schema version、components、origin、底層 damage_class、元素欄位、effect_key、amount mode、百分比基準與範圍。
- 回傳 valid 與 blockers。
- **即使 valid=true，ready_for_execution 仍固定為 false**。這個函式只做結構驗證，不代表技能已實裝。
- 不解析任意公式、不擲骰、不選目標、不算傷害、不扣 HP。
- execute 權限已撤銷 public／anon／authenticated；僅供受信任後續流程呼叫。

### 本輪 fixture 測試

1. 固定火焰魔法傷害格式：valid=true、blockers=[]。
2. 燃燒效果以 max_hp 5% 作為基準：valid=true、blockers=[]。
3. 錯誤 damage_class、未允許的 client_value 百分比基準、150%：valid=false，正確回報三項 blockers。
4. 權限檢查：authenticated_can_execute=false、anon_can_execute=false；prosecdef=false、provolatile=immutable。

### 尚未完成

- 尚未將舊技能資料遷移至 DSL v1.0。
- 尚未建立公式 parser／骰式 resolver。
- 尚未定義小數傷害取整政策。
- 尚未建立每次施法、每個目標、每個元件的 runtime snapshot。
- 尚未接入正式扣血、護盾與 damage event pipeline。
