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
