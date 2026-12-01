# INFINITE REALM — 戰鬥特殊效果規格庫

## 目的

本資料夾是法術書、戰技表與 AI GM 之間的規則中介層。法術／戰技的文字描述是設計來源，不是可由 AI 自由解讀的執行指令。

## 目前檢索範圍

- 正式法術：從 `public.spells` 讀取，依 `spell_type` 分類。
- 正式戰技：從 `public.techniques` 讀取，依 `technique_type` 分類。
- 每個正式法術及戰技均已建立一筆 `public.combat_effect_specs` 規格索引，唯一鍵為 `(source_kind, source_id)`。
- 原始效果描述完整保留於 `source_description`；`mechanics` 是經過規格化、供規則引擎使用的結構化欄位。

## 強制 AI 規則

1. 必須先以 source_kind + source_id 精確檢索，不可只靠名稱相似度猜測。
2. 必須同時讀取對應效果模組與該筆來源規格。
3. 只有 `implementation_status = implemented` 才能呼叫自動效果執行器。
4. `needs_specification`、`specified`、`partially_implemented`、`gm_only` 一律不可由 AI 自行執行；應提出待 GM 裁定事項。
5. 缺少目標、距離、範圍、抵抗屬性、持續時間、觸發頻率、傷害類型或資源成本時，不得補值。
6. AI 只能輸出結構化行動提案。命中、骰點、資源扣除、效果建立／移除及傷害必須由伺服器規則引擎執行。
7. 效果描述與規格衝突時，以已核准的 mechanics 為準；來源描述保留供 GM 審核，不得由 AI 自行選擇較強版本。

## 狀態定義

| 狀態 | 意義 | AI 可否自動執行 |
|---|---|---|
| needs_specification | 已索引，尚未完成可執行規格 | 否 |
| specified | 已定義規則，尚未接上執行器 | 否 |
| partially_implemented | 部分機制已接上，仍有缺口 | 否 |
| implemented | 規格、伺服器執行器與測試均完成 | 是 |
| gm_only | 需 GM 明確裁定或劇情判斷 | 否 |
| deprecated | 停用 | 否 |

## 效果模組

- [傷害與抗性](damage.md)
- [持續傷害與週期觸發](damage-over-time.md)
- [治療與資源恢復](healing.md)
- [護盾與傷害吸收](shield.md)
- [控制、抵抗與解除](control.md)
- [增益、減益與屬性修正](buff-debuff.md)
- [召喚物與持續存在物](summoning.md)
- [位移、傳送與空間物件](movement-space.md)
- [地形、區域與環境效果](terrain-zone.md)
- [資訊、偵查與功能法術](utility.md)
- [戰技：多段、連射與範圍](technique-multiattack.md)
- [戰技：破甲、破防與失衡](technique-guard-break.md)
- [戰技：擒拿、摔投與控制](technique-grapple.md)
- [戰技：防禦、反擊、架勢與迎擊](technique-reaction-stance.md)

## 共用效果定義

共用效果字典已獨立建立於 `public.combat_effect_definitions`，只定義效果語義與必要參數，不會替每個來源自動補數值。

- [燃燒／灼傷](definitions/burning.md)
- [冰凍／凍結](definitions/freezing.md)
- [麻痺](definitions/paralysis.md)
- [破甲、護甲穿透與無視護甲](definitions/armor.md)
- [破防、無視防禦與護盾穿透](definitions/defense-bypass.md)
- [共通傷害結算順序](definitions/damage-resolution-order.md)

重要區分：破甲只降低護甲減傷；護甲穿透忽略部分護甲減傷；無視護甲跳過護甲減免階段；破防降低指定防禦方式效率；無視防禦判定只跳過明確列出的防禦方式；護盾穿透只作用於護盾吸收。

### 來源元件欄位規則

- `component_key`：單一來源內穩定且唯一的元件識別碼。
- `effect_key`：必須精確對應共用效果字典；沒有適合定義時必須為 null，不得依名稱或分類猜測。
- `confirmed_source_rules`：只保存原始來源已明確確認的規則。
- `resolved_parameters`：只有完整、符合共用定義的參數才能填入；未完成時保持空物件。
- `missing_fields`：列出所有尚缺的必要欄位。
- `execution_allowed`：未完成規格、抵抗／結算規則及測試前一律為 false。

執行驗證器只讀取元件的明確 `effect_key` 與 `resolved_parameters`；舊有來源層級的 `effect_key` 不得取代元件欄位作為執行依據。

## 元素與防禦來源完整檢查

- [元素狀態與防禦穿透來源檢查紀錄](ELEMENTAL_DEFENSE_AUDIT.md)
- [追加來源效果規格檢查（2026-12-01）](ADDITIONAL_SOURCE_AUDIT_20261201.md)

## 逐筆效果規格

各來源需完整填寫 mechanics，並保持未完成狀態，直到必要參數、執行器與測試全部通過。

### 法術
- [恐懼術（SPELL-SHD-011）](spells/fear.md)
- [恐懼嚎叫（SPELL-SHD-012）](spells/fear-howl.md)
- [虛弱詛咒（SPELL-SHD-016）](spells/weakness-curse.md)
- [水之鎖（SPELL-WAT-002）](spells/water-bind.md)
- [泥沼（SPELL-WAT-001）](spells/mud-zone.md)
- [結冰（SPELL-ICE-004）](spells/ice.md)
- [淨化術（SPELL-HOL-003）](spells/purification.md)

### 戰技
- [穿甲箭（BOW-005）](techniques/armor-piercing-arrow.md)
- [斷筋斬（KAT-003）](techniques/tendon-cut.md)
- [破甲居合（KAT-006）](techniques/quick-draw-armor-break.md)
- [低踢（MAR-002）](techniques/low-kick.md)
- [摔投（MAR-004）](techniques/throw.md)
- [關節制壓（MAR-005）](techniques/joint-lock.md)
- [挑擊（SP-003）](techniques/spear-uppercut.md)
- [掃腿槍（SP-005）](techniques/spear-sweep.md)
- [破勢斬（SWR-004）](techniques/guard-break-slash.md)

## 傷害入口與事件流程稽核

- [傷害結算入口與受傷觸發稽核](DAMAGE_ENTRYPOINT_AUDIT.md)

- [共用傷害事件與受傷後重抵抗管線（2026-12-02）](../../supabase/patches/20261202_create_shared_damage_event_pipeline.sql)

## 伺服器端效果執行器

- [可信任效果套用與回合結算執行器](TRUSTED_EFFECT_EXECUTOR.md)

目前建立 fail-closed 的伺服器端執行框架；一般 DOT/HOT 與控制效果分流。控制效果執行器目前只接受來源規格完整且 runtime 明確符合契約的 freezing、paralysis、stun；目前沒有來源規格通過啟用條件。

## 效果狀態資料模型

- [角色效果生命週期資料模型](CHARACTER_EFFECT_LIFECYCLE.md)
- [效果執行前規格驗證器](EFFECT_EXECUTION_GATE.md)
- [控制效果抵抗擲骰安全修正](CONTROL_RESISTANCE_ROLL_SECURITY.md)

## 尚未完成

目前已建立共用效果定義、來源規格索引、執行前驗證器，以及 fail-closed 的伺服器端效果套用／回合結算框架。控制效果新增獨立 RPC，僅允許 freezing、paralysis、stun，並由 runtime 產生 blocked_actions、持續時間及抵抗設定；movement、attack、spellcasting、reactions 的現有伺服器 RPC 已有控制狀態檢查。現有來源尚無任何一筆通過可執行條件；burning、fire_zone、bind、fear、slow、off_balance、護甲與防禦類效果仍需專用 resolver，並完成逐筆來源參數與端到端測試後才能標記 implemented。
