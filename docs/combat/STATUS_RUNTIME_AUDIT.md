# INFINITE REALM — 標準異常狀態執行器對照稽核

核對日期：2026-12-18

## 結論

標準狀態定義表已存在，但定義、技能來源規格與實際執行器是三個不同層次。以目前資料庫的 137 筆 `combat_effect_specs` 為準，尚沒有任何一個標準異常狀態同時具備完整且可執行的技能來源元件。

因此，圖鑑顯示的「標準狀態」不可被解讀成玩家已能在副本內穩定施加該效果。

## 目前來源規格盤點

`combat_effect_specs.mechanics.effect_components` 的元件分布：

| 元件 effect_key | 筆數 | 來源 | 現況 |
|---|---:|---|---|
| damage | 61 | 法術 23、戰技 38 | 有傷害 DSL；個別技能仍須獨立審核與接線 |
| text_rule | 72 | 法術 68、戰技 4 | 文字規則契約，不是可執行狀態 |
| heal | 1 | 法術 1 | 有規格元件；須依治療執行路徑檢查 |
| movement_restriction | 2 | 戰技 2 | 有戰技入口，但兩筆均有 missing_fields：independent_approval_and_runtime_integration，execution_allowed=false |
| defense_break | 1 | 戰技 1 | 有戰技入口，但該筆同樣未完成獨立審核與 runtime integration，execution_allowed=false |

注意：上述合計 137 筆，不能將 text_rule 或資料庫中存在 runtime JSON 直接視為可執行。

## 標準狀態與執行器現況

### 有專用執行器入口，但沒有可執行來源規格

| 狀態 | 執行器入口 | 現況 |
|---|---|---|
| `freezing` 一般冰凍 | 法術控制執行器 | allowlist 已有；目前沒有完整來源技能元件 |
| `ice_nova_root` 冰霜新星移動封鎖 | 法術控制執行器 | allowlist 已有；目前沒有完整來源技能元件 |
| `paralysis` 麻痺 | 法術控制執行器 | allowlist 已有；目前沒有完整來源技能元件 |
| `stun` 暈眩 | 法術控制執行器 | allowlist 已有；目前沒有完整來源技能元件 |

法術控制入口要求來源規格 implementation_status=implemented、execution_allowed=true、missing_fields 空，並要求完整抵抗、DC、持續回合、封鎖行動及重抵抗規則。沒有來源元件時不得呼叫或繞過 gate。

### 有部分戰技執行器，但來源規格尚未核准

| 狀態 | 來源規格 | 現況 |
|---|---|---|
| `movement_restriction` 移動限制 | BOW-004、MAR-002 | 兩筆 execution_allowed=false，缺獨立審核及 runtime integration |
| `defense_break` 破防 | SWR-004 | execution_allowed=false，缺獨立審核及 runtime integration |

這三筆資料不代表可在正式戰鬥中執行。通過獨立審核與真實戰鬥整合測試之前，網站顯示為「部分接線／待來源規格」。

### 有通用週期效果基礎，但尚無標準狀態來源元件

- `ir_apply_effect_component_trusted` 目前只接受法術來源，且只開放 generic non-elemental DOT 與 generic HOT resolver。
- `ir_tick_encounter_effects_trusted` 會從成功施法來源與已核准技能元件讀取效果，按 start_of_round / end_of_round 結算。
- `tick_character_effect` 另支援來源 action log 或 spell cast log 的狀態 tick，但同樣會驗證來源與效果規格。
- 目前 27 種標準狀態沒有已核准的 bleeding、burning、frostbite、poison 等 DOT 來源元件。因此不能因通用 DOT 函式存在，就宣稱上述狀態已能施加。

## 目前尚未接入專用自動執行器的狀態

- 感知／行動干擾：`blindness`、`confusion`、`silence`
- 行動控制：`bind`、`fear`、`off_balance`、`petrification`、`sleep`、`slow`、`unconsciousness`
- 持續傷害：`bleeding`、`burning`、`frostbite`、`poison`
- 負面修正：`curse`、`fatigue`、`flammable`、`weakness`
- 複合／衍生：`infection`、`scorch_mark`
- 資源汲取：`parasitic_drain`

另外，`movement_restriction` 與 `defense_break` 雖有部分戰技執行入口，仍因來源規格尚未核准而不可執行。

## 執行器安全規則

1. 不得僅因 effect_key 存在於 `combat_effect_definitions` 就允許建立效果。
2. 必須比對施加技能的來源種類、source_id、規格版本、技能快照與獨立審核結果。
3. 必須檢查元件 execution_allowed、missing_fields、required_parameters、runtime resolver 及實際執行器 allowlist。
4. 缺少抵抗、持續時間、tick 時點、疊加、解除、轉化或免疫規則時，拒絕自動執行，交由 GM 補齊／裁定。
5. 不可將 text_rule 當成 runtime，不可把 implementation_status 或 execution_allowed 單一欄位當成執行許可。
6. 不可把《賽爾號》或其他遊戲的數值直接套用至本系統。
7. 冰霜新星只封鎖移動；一般冰凍才是完全凍結；凍傷是獨立衍生狀態。三者不可合併。

## 下一階段建議順序

1. 先完成一條完整的控制狀態垂直切片：以冰霜新星或一般冰凍為例，補來源法術規格、抵抗／持續／重抵抗、執行器接線、狀態 tick／解除及前端顯示。
2. 再完成 DOT：先從燃燒或流血選一種，確認傷害類型、tick 時點、護盾／抗性、HP 整數、止血／滅火與解除條件。
3. 再完成 movement_restriction / defense_break 戰技來源的獨立審核與實戰整合。
4. 之後才擴充睡眠、石化、恐懼、混亂、沉默、感染、寄生等需要更多專用邏輯的狀態。

## 本次網站圖鑑變更

網站每張狀態卡現在會顯示執行狀態：
- 「部分接線／待來源規格」：存在部分執行器入口，但沒有已核准的完整來源技能元件。
- 「尚未支援自動執行」：目前沒有對應專用執行器。
- 不會把資料定義誤標為已可在戰鬥中使用。
