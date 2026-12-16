# 法術與戰技啟用結算報告

- 稽核日期：2026-12-16
- 資料來源：Supabase 專案 `rblbxkupztphkehhzojr` 的即時資料庫查詢
- 判定基準：`private.ir_validate_skill_execution_spec(uuid)` 與中央執行閘門 `private.ir_assert_skill_execution_ready(source_kind, source_id)`
- 範圍：目前資料庫內全部 95 項法術規格與 42 項戰技規格
- 本報告不代表已完成所有技能實裝；「已連結定義」與「可執行」分開計算。

## 一、總結

| 項目 | 法術 | 戰技 | 合計 |
|---|---:|---:|---:|
| 規格總數 | 95 | 42 | 137 |
| 標記 implemented | 0 | 0 | 0 |
| execution_allowed=true | 0 | 0 | 0 |
| 完整驗證器通過 | 0 | 0 | 0 |
| 有 effect_components | 21 | 5 | 26 |
| 有 damage_dsl | 1 | 0 | 1 |
| 可正式啟用 | 0 | 0 | 0 |

法術規格狀態：92 項 `needs_specification`、3 項 `gm_only`。戰技 42 項均為 `needs_specification`。

## 二、共用異常狀態表連結

- 共用定義表：`public.combat_effect_definitions`，40 筆定義。
- 角色狀態表：`public.character_effects`。
- 技能規格效果元件：目前 26 項規格含非空效果元件。
- 本次已補入焚空引用但原本缺少的 `movement_restriction` 定義。語意限定為移動限制，不推定封鎖攻擊、施法、閃避或反應。
- 目前所有已查到的效果元件引用均可對應至共用定義表；但這不代表各 effect family 均有可用的正式執行器。
- 稽核時 `character_effects` 沒有 active 效果資料；本次沒有建立角色狀態或更改玩家資源。

## 三、現有執行能力與限制

| 效果類別 | 現況 | 啟用前仍需確認 |
|---|---|---|
| 直接傷害 | 法術有結構化傷害 DSL 草稿；戰技仍有舊版骰式結算器 | 新 DSL 必須真正進入結算器；確認快照、護甲、護盾、抗性、HP、冪等與傷害紀錄 |
| 治療 | 有法術來源執行函式 | 逐項確認來源規格、目標合法性、上限、快照與重複請求 |
| 護盾 | 有法術來源執行函式 | 確認吸收順序、持續時間、過期與戰技來源橋接 |
| 屬性增益／減益 | 有法術來源執行路徑 | 驗證聚合屬性、疊加、刷新、過期及死亡處理 |
| 控制狀態 | 部分控制執行器存在 | 只可使用明確支援的 effect key；每項仍須完整抵抗、持續、解除及重試規則 |
| DOT／HOT | 有通用效果路徑，但只接受特定 runtime contract | 元素抗性、tick 順序、來源快照、最大 tick、刷新／疊加及解除條件 |
| 狀態移除 | 有法術來源移除路徑 | 驗證可移除標籤、來源範圍、數量上限與永久狀態保護 |
| 召喚 | 有法術來源召喚路徑 | 驗證 NPC 生命週期、數量限制、來源死亡、效果結束及副本結束 |
| 環境危害／複合效果 | 未具備完整通用執行器 | 需專用地圖區域、觸發、持續、抗性與清除機制 |
| 戰技狀態效果 | 尚無完整 technique-origin effect executor | 必須以 `combat_action_logs` 的攻擊時規格快照為來源，不可偽裝成法術施法紀錄 |

## 四、驗證器回報的主要阻擋原因

下表是各 blocker 出現於多少份規格的計數；同一份規格可能同時有多個 blocker，因此不可加總成技能數。

| 阻擋原因 | 受影響規格數 |
|---|---:|
| 未明確設定 `mechanics.execution_allowed=true` | 137 |
| `missing_fields` 未提供明確空陣列 | 100 |
| 尚有未解決規格欄位 | 36 |
| 效果元件未明確核准／缺少 component_key／缺少 missing_fields／resolved_parameters | 19 |
| 效果元件缺少通用執行器類型 | 9 |
| 控制效果缺少抵抗、限制行動、持續時間、重測或免疫規則 | 多項規格 |
| 燃燒 DOT 尚未接入相符的正式 resolver contract | 6 |
| 技能效果元件尚未連接戰技 action-log 執行生命週期 | 5 |
| 火焰區域等環境危害尚未接入執行器 | 3 |
| GM-only 技能禁止自動執行 | 3 |

## 五、已確認的特定風險

1. 戰技傷害結算函式目前讀取 `techniques.damage_dice` 與 `base_damage_bonus`，而不是以 `combat_action_logs.roll_data.technique_spec_snapshot` 的 DSL 作為唯一結算來源。現有攻擊時快照已存在，但尚未真正完成 DSL 執行整合。
2. 技能效果通用分派器目前有法術施法紀錄來源依賴。不能直接拿來處理戰技；需要獨立的戰技來源執行流程。
3. 部分共用效果定義要求的數值、抵抗、持續時間與解除方式仍缺少來源規格。不可由系統自行補猜。
4. 目前沒有任何一項技能通過完整規格驗證，也沒有獨立管理員審核後可啟用的技能。

## 六、下一階段必做項目

- [ ] 建立 technique-origin effect executor：驗證攻擊紀錄、攻擊時 spec snapshot、目標參戰資格、命中結果、技能學習狀態、AP／MP 成本及冪等性。
- [ ] 將戰技直接傷害結算器改為使用已驗證的 attack-time DSL snapshot，保留舊技能相容性但不得讓新 DSL 走舊版任意數值旁路。
- [ ] 對 DOT／HOT、控制、移動限制、護盾、屬性、淨化、召喚及環境危害分別建立可回滾的資料庫測試。
- [ ] 測試抵抗成功／失敗、狀態施加、疊加／刷新、tick、到期、解除、死亡、來源死亡、重複 RPC 與跨遭遇拒絕。
- [ ] 從來源規則完整的技能挑選一個法術與一個戰技作為 reference implementation。
- [ ] 完成獨立管理員審核；只有審核通過且驗證器全綠才允許啟用。
- [ ] 登入後以真實 GM／玩家帳號執行瀏覽器端到端測試。
- [ ] 每項技能產出獨立結算列，標示規格、執行器、整合測試、審核與啟用狀態。

## 七、測試與變更界線

- 本次使用即時資料庫查詢讀取規格、執行器定義及驗證器結果。
- 沒有呼叫正式技能施放或戰技攻擊 RPC。
- 沒有修改角色 HP／MP／AP、正式戰鬥紀錄或 active character effects。
- 沒有自動核准技能，也沒有將任何技能設為可執行。
- 沒有登入後瀏覽器端到端測試；本報告不是 E2E 通過證明。
- Supabase Security Advisor 仍回報既有 private schema RLS-without-policy INFO 與 leaked-password-protection WARN；本次未更改相關安全設定。
- 本次資料庫變更若要正式部署，仍需補做 Supabase CLI migration 檔與 migration history 對帳。

**最終判定：尚未達到啟用條件。** 此結算報告是本輪的即時稽核基線；下一輪應先完成戰技 action-log 效果執行器與 DSL 傷害結算，再用同一驗證器重新產生逐項結算表。


## 八、逐項規格結算表（即時資料庫快照）

> 每一列均直接取自最新技能規格的完整驗證器輸出。阻擋原因可能很多，表格完整列出；修復後必須重新產生本表，不能沿用舊快照。

| 類型 | 技能 ID | 名稱 | 規格狀態 | 尚存問題 |
|---|---|---|---|---|
| 法術 | SPELL-ARC-001 | 占卜 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-ARC-002 | 祕法智力 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-ARC-003 | 冥想 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-ARC-004 | 閃現 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-ARC-005 | 大空間扭曲傳送術 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-ARC-006 | 招喚餐點 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-ARC-007 | 空間袋 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-ARC-008 | 魔力偵查 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-ARC-009 | 混亂術 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-ARC-010 | 奧術護盾 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-ARC-011 | 法術反制 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-ARC-012 | 瞬念施法 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-ARC-013 | 法力洪流 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-ARC-014 | 魔爆術 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-ARC-015 | 隱身術 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-CMP-001 | 地獄浮現 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-CMP-002 | 萬鈞聖雷 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key；效果元件 1 未明確核准執行；效果元件 1 缺少 missing_fields 陣列；效果元件 1 缺少 resolved_parameters object；效果元件 1 缺少必要參數 resistance_attribute；效果元件 1 缺少必要參數 resistance_formula；效果元件 1 缺少必要參數 blocked_action_categories；效果元件 1 缺少必要參數 duration_or_trigger_count；效果元件 1 缺少必要參數 retest_rule；效果元件 1 缺少必要參數 immunity_tags；control_runtime_contract_incomplete:paralysis |
| 法術 | SPELL-CMP-003 | 熾雷光刃 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key；效果元件 1 未明確核准執行；效果元件 1 缺少 missing_fields 陣列；效果元件 1 缺少 resolved_parameters object；效果元件 1 缺少必要參數 damage_per_tick；效果元件 1 缺少必要參數 tick_interval；效果元件 1 缺少必要參數 duration_or_max_ticks；效果元件 1 缺少必要參數 stack_policy；效果元件 1 缺少必要參數 extinguish_conditions；效果元件 1 缺少必要參數 fire_resistance_interaction；效果元件 1 尚未指定通用執行器類型（heal／damage／dot／hot／summon／remove_status／shield）；第 2 個效果元件缺少 component_key；效果元件 2 未明確核准執行；效果元件 2 缺少 missing_fields 陣列；效果元件 2 缺少 resolved_parameters object；效果元件 2 缺少必要參數 resistance_attribute；效果元件 2 缺少必要參數 resistance_formula；效果元件 2 缺少必要參數 blocked_action_categories；效果元件 2 缺少必要參數 duration_or_trigger_count；效果元件 2 缺少必要參數 retest_rule；效果元件 2 缺少必要參數 immunity_tags；effect_family_executor_not_connected:damage_over_time:burning；control_runtime_contract_incomplete:paralysis |
| 法術 | SPELL-CMP-004 | 三十又十九之死 | gm_only | GM-only 技能不可自動執行；missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-FIR-001 | 點燃 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key；效果元件 1 未明確核准執行；效果元件 1 缺少 missing_fields 陣列；效果元件 1 缺少 resolved_parameters object；效果元件 1 缺少必要參數 damage_per_tick；效果元件 1 缺少必要參數 tick_interval；效果元件 1 缺少必要參數 duration_or_max_ticks；效果元件 1 缺少必要參數 stack_policy；效果元件 1 缺少必要參數 extinguish_conditions；效果元件 1 缺少必要參數 fire_resistance_interaction；效果元件 1 尚未指定通用執行器類型（heal／damage／dot／hot／summon／remove_status／shield）；effect_family_executor_not_connected:damage_over_time:burning |
| 法術 | SPELL-FIR-002 | 火焰射線 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true；效果元件 continuous_fire_beam_damage 未明確核准執行；效果元件 continuous_fire_beam_damage 尚有未完成欄位；效果元件 continuous_fire_beam_damage 缺少 effect_key |
| 法術 | SPELL-FIR-003 | 烈焰焚化 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key；效果元件 1 未明確核准執行；效果元件 1 缺少 missing_fields 陣列；效果元件 1 缺少 resolved_parameters object；效果元件 1 缺少必要參數 damage_per_tick；效果元件 1 缺少必要參數 tick_interval；效果元件 1 缺少必要參數 duration_or_max_ticks；效果元件 1 缺少必要參數 stack_policy；效果元件 1 缺少必要參數 extinguish_conditions；效果元件 1 缺少必要參數 fire_resistance_interaction；效果元件 1 尚未指定通用執行器類型（heal／damage／dot／hot／summon／remove_status／shield）；effect_family_executor_not_connected:damage_over_time:burning |
| 法術 | SPELL-FIR-004 | 火球術 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-FIR-005 | 焰矢術 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key；效果元件 1 未明確核准執行；效果元件 1 缺少 missing_fields 陣列；效果元件 1 缺少 resolved_parameters object；效果元件 1 缺少必要參數 damage_per_tick；效果元件 1 缺少必要參數 tick_interval；效果元件 1 缺少必要參數 duration_or_max_ticks；效果元件 1 缺少必要參數 stack_policy；效果元件 1 缺少必要參數 extinguish_conditions；效果元件 1 缺少必要參數 fire_resistance_interaction；效果元件 1 尚未指定通用執行器類型（heal／damage／dot／hot／summon／remove_status／shield）；effect_family_executor_not_connected:damage_over_time:burning |
| 法術 | SPELL-FIR-006 | 炎爆術 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-FIR-007 | 紅蓮新星 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key；效果元件 1 未明確核准執行；效果元件 1 缺少 missing_fields 陣列；效果元件 1 缺少 resolved_parameters object；效果元件 1 缺少必要參數 damage_per_tick；效果元件 1 缺少必要參數 tick_interval；效果元件 1 缺少必要參數 duration_or_max_ticks；效果元件 1 缺少必要參數 stack_policy；效果元件 1 缺少必要參數 extinguish_conditions；效果元件 1 缺少必要參數 fire_resistance_interaction；效果元件 1 尚未指定通用執行器類型（heal／damage／dot／hot／summon／remove_status／shield）；effect_family_executor_not_connected:damage_over_time:burning |
| 法術 | SPELL-FIR-008 | 烽火連城 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true；效果元件 fire_wall_hazard 未明確核准執行；效果元件 fire_wall_hazard 尚有未完成欄位；效果元件 fire_wall_hazard 缺少必要參數 geometry；效果元件 fire_wall_hazard 缺少必要參數 target_filter；效果元件 fire_wall_hazard 缺少必要參數 damage_per_tick_or_formula；效果元件 fire_wall_hazard 缺少必要參數 tick_frequency；效果元件 fire_wall_hazard 缺少必要參數 duration；效果元件 fire_wall_hazard 缺少必要參數 cover_and_resistance_interaction；效果元件 fire_wall_hazard 尚未指定通用執行器類型（heal／damage／dot／hot／summon／remove_status／shield）；effect_family_executor_not_connected:environmental_hazard:fire_zone |
| 法術 | SPELL-FIR-009 | 炎龍之息 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-FIR-010 | 烈焰風暴 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true；效果元件 fire_storm_area_damage 未明確核准執行；效果元件 fire_storm_area_damage 尚有未完成欄位；效果元件 fire_storm_area_damage 缺少必要參數 geometry；效果元件 fire_storm_area_damage 缺少必要參數 target_filter；效果元件 fire_storm_area_damage 缺少必要參數 damage_per_tick_or_formula；效果元件 fire_storm_area_damage 缺少必要參數 tick_frequency；效果元件 fire_storm_area_damage 缺少必要參數 duration；效果元件 fire_storm_area_damage 缺少必要參數 cover_and_resistance_interaction；效果元件 fire_storm_area_damage 尚未指定通用執行器類型（heal／damage／dot／hot／summon／remove_status／shield）；effect_family_executor_not_connected:environmental_hazard:fire_zone |
| 法術 | SPELL-FIR-011 | 焰湧 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key；效果元件 1 未明確核准執行；效果元件 1 缺少 missing_fields 陣列；效果元件 1 缺少 resolved_parameters object；效果元件 1 缺少必要參數 damage_per_tick；效果元件 1 缺少必要參數 tick_interval；效果元件 1 缺少必要參數 duration_or_max_ticks；效果元件 1 缺少必要參數 stack_policy；效果元件 1 缺少必要參數 extinguish_conditions；效果元件 1 缺少必要參數 fire_resistance_interaction；效果元件 1 尚未指定通用執行器類型（heal／damage／dot／hot／summon／remove_status／shield）；第 2 個效果元件缺少 component_key；效果元件 2 未明確核准執行；效果元件 2 缺少 missing_fields 陣列；效果元件 2 缺少 resolved_parameters object；效果元件 2 缺少必要參數 reduction_amount_or_ratio；效果元件 2 缺少必要參數 scope_local_or_global；效果元件 2 缺少必要參數 duration_or_attack_scope；效果元件 2 缺少必要參數 stack_policy；效果元件 2 缺少必要參數 armor_type_filter；效果元件 2 尚未指定通用執行器類型（heal／damage／dot／hot／summon／remove_status／shield）；effect_family_executor_not_connected:damage_over_time:burning；effect_family_executor_not_connected:defense_mitigation:armor_break |
| 法術 | SPELL-FIR-012 | 熾燃升騰 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-FIR-013 | 焚空 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key；效果元件 1 未明確核准執行；效果元件 1 缺少 missing_fields 陣列；效果元件 1 缺少 resolved_parameters object；效果元件 1 缺少必要參數 geometry；效果元件 1 缺少必要參數 target_filter；效果元件 1 缺少必要參數 damage_per_tick_or_formula；效果元件 1 缺少必要參數 tick_frequency；效果元件 1 缺少必要參數 duration；效果元件 1 缺少必要參數 cover_and_resistance_interaction；效果元件 1 尚未指定通用執行器類型（heal／damage／dot／hot／summon／remove_status／shield）；第 2 個效果元件缺少 component_key；效果元件 2 未明確核准執行；效果元件 2 缺少 missing_fields 陣列；效果元件 2 缺少 resolved_parameters object；效果元件 2 缺少必要參數 target_filter；效果元件 2 缺少必要參數 movement_multiplier；效果元件 2 缺少必要參數 duration_rounds；效果元件 2 缺少必要參數 stack_policy；effect_family_executor_not_connected:environmental_hazard:fire_zone；control_effect_executor_not_supported:movement_restriction；control_runtime_contract_incomplete:movement_restriction |
| 法術 | SPELL-HOL-001 | 照明術 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-HOL-002 | 治療術 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-HOL-003 | 淨化術 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-HOL-004 | 聖化 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-HOL-005 | 天國神判 | gm_only | GM-only 技能不可自動執行；missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-HOL-006 | 薩埵十二惡皆空 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-ICE-001 | 寒冰箭 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key；效果元件 1 未明確核准執行；效果元件 1 缺少 missing_fields 陣列；效果元件 1 缺少 resolved_parameters object；效果元件 1 缺少必要參數 movement_multiplier；效果元件 1 缺少必要參數 duration；效果元件 1 缺少必要參數 stack_policy；效果元件 1 缺少必要參數 refresh_rule；control_effect_executor_not_supported:slow；control_runtime_contract_incomplete:slow |
| 法術 | SPELL-ICE-002 | 冰霜新星 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key；效果元件 1 未明確核准執行；效果元件 1 缺少 missing_fields 陣列；效果元件 1 缺少 resolved_parameters object；效果元件 1 缺少必要參數 duration_rounds；效果元件 1 缺少必要參數 resistance_dc；效果元件 1 缺少必要參數 resistance_formula；效果元件 1 缺少必要參數 retest_rule；效果元件 1 缺少必要參數 immunity_tags；效果元件 1 缺少必要參數 stack_policy；control_runtime_contract_incomplete:ice_nova_root |
| 法術 | SPELL-ICE-003 | 寒冰屏障 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-ICE-004 | 結冰 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-ICE-005 | 凝結 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-ICE-006 | 凝結之氣 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-ICE-007 | 零度扼殺 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key；效果元件 1 未明確核准執行；效果元件 1 缺少 missing_fields 陣列；效果元件 1 缺少 resolved_parameters object；效果元件 1 缺少必要參數 duration_rounds；效果元件 1 缺少必要參數 resistance_attribute；效果元件 1 缺少必要參數 resistance_formula；效果元件 1 缺少必要參數 retest_triggers；效果元件 1 缺少必要參數 break_conditions；效果元件 1 缺少必要參數 immunity_tags；效果元件 1 缺少必要參數 post_expiry_effect_key；效果元件 1 缺少必要參數 post_expiry_parameters；control_runtime_contract_incomplete:freezing |
| 法術 | SPELL-LGT-001 | 電弧 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key；效果元件 1 未明確核准執行；效果元件 1 缺少 missing_fields 陣列；效果元件 1 缺少 resolved_parameters object；效果元件 1 缺少必要參數 affected_action_categories；效果元件 1 缺少必要參數 penalty_values；效果元件 1 缺少必要參數 duration；效果元件 1 缺少必要參數 resistance_or_recovery；control_effect_executor_not_supported:off_balance；control_runtime_contract_incomplete:off_balance |
| 法術 | SPELL-LGT-002 | 千雷怒嘯 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key；效果元件 1 未明確核准執行；效果元件 1 缺少 missing_fields 陣列；效果元件 1 缺少 resolved_parameters object；效果元件 1 缺少必要參數 resistance_attribute；效果元件 1 缺少必要參數 resistance_formula；效果元件 1 缺少必要參數 blocked_action_categories；效果元件 1 缺少必要參數 duration_or_trigger_count；效果元件 1 缺少必要參數 retest_rule；效果元件 1 缺少必要參數 immunity_tags；control_runtime_contract_incomplete:paralysis |
| 法術 | SPELL-LGT-003 | 閃電箭 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key；效果元件 1 未明確核准執行；效果元件 1 缺少 missing_fields 陣列；效果元件 1 缺少 resolved_parameters object；效果元件 1 缺少必要參數 resistance_attribute；效果元件 1 缺少必要參數 resistance_formula；效果元件 1 缺少必要參數 blocked_action_categories；效果元件 1 缺少必要參數 duration_or_trigger_count；效果元件 1 缺少必要參數 retest_rule；效果元件 1 缺少必要參數 immunity_tags；control_runtime_contract_incomplete:paralysis |
| 法術 | SPELL-LGT-004 | 閃電鏈 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key；效果元件 1 未明確核准執行；效果元件 1 缺少 missing_fields 陣列；效果元件 1 缺少 resolved_parameters object；效果元件 1 缺少必要參數 resistance_attribute；效果元件 1 缺少必要參數 resistance_formula；效果元件 1 缺少必要參數 blocked_action_categories；效果元件 1 缺少必要參數 duration_or_trigger_count；效果元件 1 缺少必要參數 retest_rule；效果元件 1 缺少必要參數 immunity_tags；control_runtime_contract_incomplete:paralysis |
| 法術 | SPELL-LGT-005 | 落雷術 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key；效果元件 1 未明確核准執行；效果元件 1 缺少 missing_fields 陣列；效果元件 1 缺少 resolved_parameters object；效果元件 1 缺少必要參數 resistance_attribute；效果元件 1 缺少必要參數 resistance_formula；效果元件 1 缺少必要參數 blocked_action_categories；效果元件 1 缺少必要參數 duration_or_trigger_count；效果元件 1 缺少必要參數 retest_rule；效果元件 1 缺少必要參數 immunity_tags；control_runtime_contract_incomplete:paralysis |
| 法術 | SPELL-LGT-006 | 充能 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-LGT-007 | 雷神天明閃 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key；效果元件 1 未明確核准執行；效果元件 1 缺少 missing_fields 陣列；效果元件 1 缺少 resolved_parameters object；效果元件 1 缺少必要參數 resistance_attribute；效果元件 1 缺少必要參數 resistance_formula；效果元件 1 缺少必要參數 blocked_action_categories；效果元件 1 缺少必要參數 duration_or_trigger_count；效果元件 1 缺少必要參數 retest_rule；效果元件 1 缺少必要參數 immunity_tags；第 2 個效果元件缺少 component_key；效果元件 2 未明確核准執行；效果元件 2 缺少 missing_fields 陣列；效果元件 2 缺少 resolved_parameters object；效果元件 2 缺少必要參數 penetration_amount_or_ratio；效果元件 2 缺少必要參數 damage_type_scope；效果元件 2 缺少必要參數 duration_or_attack_scope；效果元件 2 尚未指定通用執行器類型（heal／damage／dot／hot／summon／remove_status／shield）；control_runtime_contract_incomplete:paralysis；effect_family_executor_not_connected:defense_mitigation:armor_penetration |
| 法術 | SPELL-NAT-001 | 土牆 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-NAT-002 | 大地傀儡 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-NAT-003 | 浩然森羅 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-NAT-004 | 青山不語 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-NAT-005 | 藤鞭 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-NAT-006 | 岩崩 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-NAT-007 | 枯海狂沙 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-NAT-008 | 地震 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-OTH-001 | 萬咒皆終 | gm_only | GM-only 技能不可自動執行；missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-SHD-001 | 影斗篷 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-SHD-002 | 暗影之力 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-SHD-003 | 亡者復甦 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-SHD-004 | 靈魂石 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-SHD-005 | 暗影箭 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-SHD-006 | 製作治療石 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-SHD-007 | 製作靈魂之井 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-SHD-008 | 止心術 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-SHD-009 | 死亡之門 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-SHD-010 | 暗影斗篷 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-SHD-011 | 恐懼術 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-SHD-012 | 恐懼嚎叫 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-SHD-013 | 屍爆術 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-SHD-014 | 骨槍 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-SHD-015 | 骨矛 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-SHD-016 | 虛弱詛咒 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-SHD-017 | 侵蝕 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-SHD-018 | 終焉的倒數計時 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-SHD-019 | 褻瀆 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-SHD-020 | 死告天使 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-WAT-001 | 泥沼 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-WAT-002 | 水之鎖 | needs_specification | mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-WAT-003 | 控水術 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-WAT-004 | 祈雨 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-WAT-005 | 洛水驚鴻 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-WAT-006 | 碧海潮生 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-WAT-007 | 水槍 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-WAT-008 | 水之波動 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-WAT-009 | 激流葬 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-WAT-010 | 驅水 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key；效果元件 1 未明確核准執行；效果元件 1 缺少 missing_fields 陣列；效果元件 1 缺少 resolved_parameters object；效果元件 1 缺少必要參數 eligible_status_tags；效果元件 1 缺少必要參數 maximum_count；效果元件 1 缺少必要參數 targeting；效果元件 1 缺少必要參數 action_cost；效果元件 1 尚未指定通用執行器類型（heal／damage／dot／hot／summon／remove_status／shield）；effect_family_executor_not_connected:state_removal:cleanse |
| 法術 | SPELL-WND-001 | 引風術 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-WND-002 | 風刃 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-WND-003 | 上升氣流 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 法術 | SPELL-WND-004 | 順風 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | BOW-001 | 穩定射擊 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | BOW-002 | 快速連射 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | BOW-003 | 蓄力射擊 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | BOW-004 | 牽制箭 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | BOW-005 | 穿甲箭 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；效果元件 armor_penetration 未明確核准執行；效果元件 armor_penetration 尚有未完成欄位；效果元件 armor_penetration 缺少必要參數 penetration_amount_or_ratio；效果元件 armor_penetration 缺少必要參數 damage_type_scope；效果元件 armor_penetration 缺少必要參數 duration_or_attack_scope；效果元件 armor_penetration 尚未指定通用執行器類型（heal／damage／dot／hot／summon／remove_status／shield）；technique_effect_component_runtime_not_connected_to_combat_action_logs |
| 戰技 | BOW-006 | 扇面散射 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | BOW-007 | 魔矢狙擊 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key；效果元件 1 未明確核准執行；效果元件 1 缺少 missing_fields 陣列；效果元件 1 缺少 resolved_parameters object；效果元件 1 缺少必要參數 penetration_amount_or_ratio；效果元件 1 缺少必要參數 damage_type_scope；效果元件 1 缺少必要參數 duration_or_attack_scope；效果元件 1 尚未指定通用執行器類型（heal／damage／dot／hot／summon／remove_status／shield）；technique_effect_component_runtime_not_connected_to_combat_action_logs |
| 戰技 | KAT-001 | 拔刀斬 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | KAT-002 | 回身斬 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | KAT-003 | 斷筋斬 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | KAT-004 | 居合架勢 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | KAT-005 | 月輪斬 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | KAT-006 | 破甲居合 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；效果元件 armor_break 未明確核准執行；效果元件 armor_break 尚有未完成欄位；效果元件 armor_break 缺少必要參數 reduction_amount_or_ratio；效果元件 armor_break 缺少必要參數 scope_local_or_global；效果元件 armor_break 缺少必要參數 duration_or_attack_scope；效果元件 armor_break 缺少必要參數 stack_policy；效果元件 armor_break 缺少必要參數 armor_type_filter；效果元件 armor_break 尚未指定通用執行器類型（heal／damage／dot／hot／summon／remove_status／shield）；technique_effect_component_runtime_not_connected_to_combat_action_logs |
| 戰技 | KAT-007 | 影月斷 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | MAR-001 | 直拳 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | MAR-002 | 低踢 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | MAR-003 | 肘擊 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | MAR-004 | 摔投 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | MAR-005 | 關節制壓 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | MAR-006 | 連環拳 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | MAR-007 | 鐵布衫 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true；效果元件 physical_damage_reduction_buff 未明確核准執行；效果元件 physical_damage_reduction_buff 尚有未完成欄位；效果元件 physical_damage_reduction_buff 缺少 effect_key；technique_effect_component_runtime_not_connected_to_combat_action_logs |
| 戰技 | MAR-008 | 崩山肘 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | PSM-001 | 棍擊 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | PSM-002 | 架棍格擋 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | PSM-003 | 橫掃棍 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | PSM-004 | 連環棍打 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | PSM-005 | 崩岳重棍 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | PSM-006 | 震地棍 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | SP-001 | 直刺 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | SP-002 | 架槍 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | SP-003 | 挑擊 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | SP-004 | 穿陣突刺 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | SP-005 | 掃腿槍 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | SP-006 | 封鎖戰線 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | SP-007 | 雷鳴貫穿 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | SWR-001 | 斜斬 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | SWR-002 | 格擋反擊 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | SWR-003 | 突刺 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | SWR-004 | 破勢斬 | needs_specification | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；效果元件 defense_break 未明確核准執行；效果元件 defense_break 尚有未完成欄位；效果元件 defense_break 缺少必要參數 affected_defense_modes；效果元件 defense_break 缺少必要參數 reduction_amount_or_ratio；效果元件 defense_break 缺少必要參數 duration；效果元件 defense_break 缺少必要參數 stack_policy；效果元件 defense_break 尚未指定通用執行器類型（heal／damage／dot／hot／summon／remove_status／shield）；technique_effect_component_runtime_not_connected_to_combat_action_logs |
| 戰技 | SWR-005 | 連環劍擊 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | SWR-006 | 旋身斬 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| 戰技 | SWR-007 | 流光斷空 | needs_specification | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |

共 137 項。所有列目前均未通過完整啟用驗證；GM-only 技能亦按既定規則保留為不可自動執行。
