# 法術與戰技最終交付狀態報告

- 稽核日期：2026-12-16
- Supabase 專案：`rblbxkupztphkehhzojr`
- GitHub 專案：`appleton1539/INFINITE-REALM`
- 範圍：95 項法術規格、42 項戰技規格，共 137 項
- 本報告是本次即時資料庫重查結果；不是正式技能啟用證明。

## 1. 最終狀態

| 檢查項目 | 法術 | 戰技 | 合計 |
|---|---:|---:|---:|
| 規格數 | 95 | 42 | 137 |
| implementation_status = implemented | 0 | 0 | 0 |
| mechanics.execution_allowed = true | 0 | 0 | 0 |
| 完整驗證器通過 | 0 | 0 | 0 |
| 可正式啟用 | 0 | 0 | 0 |

**最終判定：本輪未達到可啟用交付標準。** 這不是把技能標記成失敗，而是完整驗證器目前沒有任何一項通過。沒有任何技能被自動核准或啟用。

## 2. 本輪實際測試

| 測試 | 結果 | 限制 |
|---|---|---|
| 137 項技能完整驗證器重跑 | 0/137 通過 | 全部仍有 blocker |
| 傷害表達式解析：`2d6 + STR`，STR=12 | 通過 | 本次重測伺服器骰出 4、5，合計 9 + STR 12 = 21；骰值每次不同，不代表正式角色傷害已套用 |
| 傷害 DSL 結構驗證：`1d6+STR` | 通過 | 僅驗證格式；函式明確回報尚未評估、擲骰、綁定目標或套用傷害 |
| 正式法術施放 RPC | 未執行 | 避免改動正式角色／戰鬥資料 |
| 正式戰技傷害 RPC | 未執行 | 尚未完成 DSL resolver 整合 |
| 戰技效果 action-log E2E | 未執行 | technique-origin effect executor 尚未完成 |
| 登入後玩家／GM 瀏覽器 E2E | 未執行 | 本工作階段沒有可用的登入瀏覽器測試證據 |

## 3. 即時 blocker 統計

同一規格可能有多個 blocker，以下是 blocker 出現次數，不可加總成技能數。

| Blocker | 規格數 |
|---|---:|
| 未明確設定 `mechanics.execution_allowed=true` | 137 |
| `missing_fields` 未提供明確空陣列 | 100 |
| 尚有未解決規格欄位 | 36 |
| 效果元件結構／核准欄位不完整 | 19 |
| 效果元件未指定通用執行器類型 | 9 |
| 燃燒 DOT resolver contract 未接通 | 6 |
| 戰技效果尚未連接 combat action log 生命週期 | 5 |
| 火焰區域環境危害執行器未接通 | 3 |
| GM-only 技能不可自動執行 | 3 |

完整 137 項逐項清單沿用：[原始逐項結算表](https://github.com/appleton1539/INFINITE-REALM/blob/main/docs/reports/SPELL_TECHNIQUE_ENABLEMENT_SETTLEMENT_2026-12-16.md)。

## 4. 已確認的實際架構缺口

1. 戰技攻擊時已將 `technique_spec_snapshot` 寫入 `combat_action_logs.roll_data`，但 `private.resolve_combat_technique_damage` 仍讀取 `techniques.damage_dice` 與 `base_damage_bonus`，尚未將 attack-time snapshot DSL 作為唯一傷害依據。
2. 現有通用效果套用函式多以 `spell_cast_logs` 作為來源；不能直接假裝戰技也有法術施放紀錄。
3. 技能規格中的多種效果尚未具備完整 executor：DOT／HOT、控制、護盾、屬性、狀態移除、召喚、環境危害與戰技來源效果。
4. 部分技能缺少可從現有資料推導的規則數值，例如破甲比例、燃燒傷害與 tick 間隔、控制抵抗公式、範圍幾何與目標篩選。

## 5. 自行補充規則的處理原則

使用者已授權由開發者自行補充缺漏。為避免把任意猜測寫成既有規則，本輪將以下項目列為**建議採用的預設規則**，但尚未寫入正式技能規格或啟用：

- 一般持續效果：預設刷新持續時間，不自動倍增效果數值。
- 控制效果：建議使用 D20 + 對應抵抗屬性修正對抗 DC；具體抵抗屬性須依效果類型固定。
- 未設定解除方式的控制效果：建議只按已定義回合數到期，不額外創造解除手段。
- DOT／HOT：建議每回合固定 tick 一次；刷新與疊加分開定義，未明確者採刷新。
- 護盾：建議先吸收一般傷害，再扣 HP；不同護盾優先序尚需統一。
- 範圍技能：建議按地圖格與明確目標篩選逐目標結算，不以敘述文字猜測命中數。
- 未提供傷害、治療、破甲、召喚數量等數值時，不以任意數字填補；需先形成可追溯的預設值，再進入規格版本與審核。

以上均為本次新增的設計建議，**不是已實裝或已核准的遊戲規則**。

## 6. 為何沒有直接強制啟用

目前資料庫的執行閘門要求：規格完成、`missing_fields=[]`、驗證器通過，並存在與目前規格版本對應的獨立管理員審核紀錄。將 137 項直接標成 implemented／execution_allowed，或移除審核閘門，會使未完成的技能進入正式戰鬥，可能造成 HP／MP／AP、狀態持續時間與戰鬥紀錄錯誤。

使用者授權我自行補充規則，不等於我可以偽造另一名管理員的獨立審核紀錄。因此本輪沒有繞過此安全閘門。

## 7. Supabase Advisor

本輪 Advisor 回報：
- Security：10 個 private schema RLS enabled without policy 的 INFO；1 個 leaked password protection disabled 的 WARN。
- Performance：42 個未建立 covering index 的 foreign key INFO；3 個 RLS initplan WARN；另有未使用索引及多個 permissive policies 提示。
- 這些是專案既有健康檢查結果；本輪未修改它們，以免擴大變更範圍。

## 8. 未完成項目（正式交付阻擋）

- [ ] 以攻擊時快照 DSL 重寫戰技傷害 resolver，保留舊資料相容層但禁止新技能繞過 DSL。
- [ ] 建立獨立 technique-origin effect executor，支援攻擊紀錄來源、目標參戰驗證、命中條件、技能學習、成本與冪等。
- [ ] 完成 DOT／HOT、控制、護盾、屬性、解除、召喚與環境危害的各自 resolver。
- [ ] 建立可回滾的 DB 測試 fixtures，覆蓋命中／未命中、抵抗成功／失敗、刷新／疊加、tick／到期、死亡、來源死亡、重複請求及跨遭遇。
- [ ] 對所有自動補充的規則建立版本化規格。
- [ ] 由不同於提交者的管理員完成獨立審核。
- [ ] 真實登入玩家／GM E2E。
- [ ] 重新產生逐項結算表，僅將所有條件通過的技能列為可啟用。
- [ ] 建立並對帳正式 Supabase CLI migration history。

## 9. 本輪變更界線

- 本輪執行資料庫讀取、驗證器與純函式測試。
- 未修改角色 HP／MP／AP、正式戰鬥紀錄或 active character effects。
- 未執行正式施法／戰技攻擊。
- 未修改 execution flags，未核准任何技能。
- 未建立新的資料庫 migration。
- 沒有聲稱瀏覽器端到端測試通過。

**交付結論：已交付最新稽核、測試證據、逐項 blocker 參照及自行補充規則清單；但「137 項技能皆可執行」尚未完成，不能宣稱已達成。**


## 10. 逐項驗證明細

已由資料庫即時匯出完整 137 筆規格驗證清單（95 法術 + 42 戰技），每筆包含 ID、名稱、實作狀態、execution_allowed、阻擋數與主要阻擋原因：

- [法術與戰技逐項驗證清單](./SPELL_TECHNIQUE_ITEMIZED_VALIDATION_2026-12-16.md)


## 11. 交付後獨立複核（2026-12-16）

重新讀取 GitHub 三份文件與 Supabase 即時資料後，確認：

- 最終報告與逐項清單均可從 GitHub 讀取。
- 逐項清單實際有 137 列：95 列 spell、42 列 technique，無缺列。
- Supabase 當前規格數仍為 95 法術、42 戰技；implemented、execution_allowed=true、完整驗證通過均為 0。
- `private.resolve_combat_technique_damage(uuid,text,numeric)` 的目前函式本文未讀取 `technique_spec_snapshot`，仍讀取 `damage_dice` 與 `base_damage_bonus`。戰技 DSL 傷害尚未接通的判斷成立。
- 傷害表達式解析器重測成功；本次隨機骰值為 4、5，回傳總值 21。DSL 驗證器回傳 valid=true，但同時明確標示 lexical-only、未擲骰、未綁定目標、未套用傷害，且 ready_for_execution=false。
- GitHub commit combined status 查無任何 status entries；因此不能把它解讀為 CI 通過。
- Supabase Security Advisor 重查：10 個 private schema RLS-without-policy INFO、1 個 leaked-password protection WARN。
- Supabase Performance Advisor 重查：42 個 unindexed foreign keys、3 個 RLS initplan WARN、45 個 unused-index INFO、8 個 multiple-permissive-policies WARN。

本次複核只讀取 GitHub、資料庫函式定義、規格驗證器與 Advisor；沒有變更正式角色或戰鬥資料。


## 12. 戰技 DSL 執行器 v1（2026-12-16 後續開發）

本次已新增並安裝戰技直接傷害 DSL 執行路徑：

- `private.ir_evaluate_technique_damage_dsl(jsonb,jsonb)`：只接受單一、直接、物理、命中後觸發的傷害元件；支援 fixed、dice、attribute_formula。從攻擊時規格快照讀取 DSL，以伺服器有效屬性和安全骰子函式計算。
- `private.resolve_combat_technique_damage(uuid,text,numeric)`：改用 `combat_action_logs.roll_data.technique_spec_snapshot`，確認戰技 ID、快照 spec ID／rule version、當前獨立審核狀態、角色已學會、攻擊者狀態、GM／AI 授權、MP、未重複結算，再交由既有 canonical damage resolver 處理護甲、護盾、HP、死亡及 damage event。
- 新 resolver 不再讀取舊版 `techniques.damage_dice` 或 `base_damage_bonus` 作為傷害計算依據。
- Validator 已移除「戰技 DSL runtime 未連接」的舊 blocker，改為只接受目前實際支援的單一 direct physical on-hit DSL；有舊傷害骰但無 DSL 的戰技，以及非傷害／狀態效果戰技仍會被阻擋。
- 權限複核：authenticated 可透過既有 public wrapper 呼叫 private resolver；anon 不可呼叫；內部 DSL evaluator 不開放給 authenticated／anon。
- Rollback-only 測試通過：合法 DSL（4 + STR 12 + 2d6）伺服器計算成功；effect-origin 元件被拒絕；MAR-001（直拳）候選 DSL 在交易內完整 validator 通過，交易已 rollback，沒有寫入正式規格。

**啟用狀態沒有改變：** 42 項戰技目前仍是 0 項 implemented、0 項 execution_allowed、0 項完整驗證通過；審核表仍是 0 筆案件、0 筆獨立核准。沒有偽造管理員核准，也沒有啟用任何技能。MAR-001 只在 rollback fixture 中驗證，並未保存或送審。

**尚未完成：** technique-origin 狀態效果 executor、multi-hit／area／counter／stance／preparation／armor penetration 等個別機制、登入後 public RPC／瀏覽器 E2E，以及 Supabase CLI migration reconciliation。此次 DDL 是直接執行於資料庫，尚未納入正式 migration history。故本次是「直接物理傷害 DSL runtime v1 已實裝」，不是「所有戰技已正式啟用」。


## 13. 戰技執行鏈 v1.2 後續完善（2026-12-16）

### 已實裝

- 修正攻擊時快照，補入 `source_kind='technique'`，避免 DSL resolver 因快照欄位不完整而拒絕。
- 正常攻擊、PvP 攻擊、反擊三條入口均補入戰技規格快照、武器類別／射程檢查、MP 行動時預扣及結算來源標記。
- 主要屬性係數改為攻擊判定加值：`floor(有效主要屬性 × attribute_coefficient)`；傷害仍為固定加值 + 傷害骰，不重複計入屬性係數。
- 武器攻擊加值只取符合該戰技武器類別的已裝備武器；徒手戰技不會取得不相干武器加值。
- 新增 `character_effects.source_action_log_id`，讓戰技效果有可追蹤的攻擊紀錄來源。
- 完成 movement_restriction technique-origin executor，並接入移動 AP 計算及回合結束到期流程。
- 新增 authenticated-only `get_technique_execution_status()` RPC，前端戰技目錄可顯示審核狀態、規格 UUID，並提供送交獨立審核按鈕。

### 六項通過完整規格驗證的戰技

| 戰技 | 傷害 DSL | 射程 | 武器條件 | 附加效果 |
|---|---|---:|---|---|
| MAR-001 直拳 | 1D4+1 | 1.5m | 徒手 | 無 |
| MAR-002 低踢 | 1D4+1 | 1.5m | 徒手 | 目標移動效率 50%，1 回合 |
| MAR-003 肘擊 | 1D4+2 | 1.0m | 徒手 | 無 |
| PSM-001 棍擊 | 1D4+1 | 2.0m | 棍類武器 | 無 |
| SP-001 直刺 | 1D4+2 | 2.0m | 槍／長柄武器 | 無 |
| SWR-001 斜斬 | 1D4+2 | 1.5m | 單手劍 | 無 |

### 測試結果

- MAR-002 完整 rollback-only 整合測試：命中 → DSL 傷害 → movement_restriction 建立 → 同距離移動 AP 消耗由 1 增至 2 → 下一回合到期 → AP 恢復為 1。
- 戰技 MP 在攻擊行動建立時預扣；即使未命中也不退款。交易測試確認 MP/AP 與快照紀錄一致。
- 攻擊屬性係數測試通過；伺服器紀錄的係數加值與 `floor(attribute × coefficient)` 一致。
- 超出規格射程的攻擊被拒絕，未扣 AP。
- 沒有裝備符合類別武器時，棍擊被拒絕，未扣 AP。
- 所有測試使用 rollback-only fixtures；正式角色、HP／MP／AP、戰鬥紀錄、角色效果、學習紀錄及審核表沒有測試殘留。

### 最新即時狀態

- 法術：0/95 完整驗證通過。
- 戰技：6/42 implemented 且完整 validator 通過；其餘 36 項仍需補規格或執行器。
- 獨立審核：0 筆；auto-executable：0 項。
- PSM-001、SP-001、SWR-001 需要已發布且符合類別的武器；目前已發布武器數為 0。
- 目前帳號角色只有一位 super-admin 與一位 player，沒有第二位 admin 可獨立核准；送審者不可核准自己的案件。前端已提供送審按鈕，仍需新增／提升另一位管理員後才能正式開放這六項。
- 尚未完成登入後 public RPC／瀏覽器 E2E，亦未產生正式 Supabase CLI migration。Security Advisor 有一項新 warning：authenticated 可呼叫唯讀 SECURITY DEFINER 狀態 RPC；該函式有 auth.uid 檢查、空 search_path、anon 權限已撤銷，只回傳技能狀態布林值與版本資訊。


## 14. 戰技規格即時重查與前版數字校正（2026-12-17）

本次重新查詢 Supabase live database，發現第 13 節所列的 6 項是當時已完成完整驗證的候選數，但資料庫目前另有 3 筆較早或後續更新的候選規格已標記 implemented。為避免舊報告數字被誤當成當前狀態，以下列出本次查詢結果：

| 即時欄位 | 數量 |
|---|---:|
| 戰技規格總數 | 42 |
| implementation_status = implemented | 9 |
| mechanics.execution_allowed = true | 9 |
| mechanics.missing_fields 為空陣列 | 9 |
| 完整規格 validator valid = true | 9 |
| 私有審核表案件 | 0 |
| 獨立核准案件 | 0 |

9 筆 validator-valid 規格為：BOW-001 穩定射擊、BOW-004 牽制箭、MAR-001 直拳、MAR-002 低踢、MAR-003 肘擊、PSM-001 棍擊、SP-001 直刺、SWR-001 斜斬、SWR-004 破勢斬。

**重要區分：** validator valid 僅表示規格通過目前規格檢查，不代表所有效果都已接入 runtime，更不代表可正式使用。BOW-001／BOW-004 等項目仍須逐一核對其 damage DSL 與現有單一 direct physical on-hit executor 的相容性；SWR-004 的 defense_break 與 MAR-002 的 movement_restriction 有專用效果執行路徑，但仍受獨立審核閘門限制。資料庫審核表為 0 案件、0 核准，故目前 auto-executable 仍為 0。

本次沒有修改任何正式技能規格或審核狀態，也沒有把 validator-valid 直接轉成核准。


## 15. 戰技屬性修正效果執行器（2026-12-17）

### 本次實作
- 新增內部函式 `private.ir_apply_technique_attribute_modifier(uuid,uuid,uuid,text)`，讓戰技命中後可以建立 buff／debuff 類型的屬性修正效果。
- 僅允許 STR、DEX、CON、INT、WIS、CHA、WIL、LUK 八項屬性；每項數值必須是非零數值且絕對值不超過 100。
- 必須有完整的 runtime 與 resolved_parameters，且兩者的 effect type、target、duration、stack policy、attribute_modifiers 必須一致。
- 支援 independent、refresh、no_stack、replace 四種明確堆疊政策；持續時間限制 1–1000 回合。
- 效果寫入既有 `character_effects`，使用 `metadata.attribute_modifiers`；沿用有效屬性聚合函式，避免直接改寫角色基礎屬性。
- 以 `source_action_log_id`、source spec、target character 追蹤效果來源；相同 action log 的重複呼叫不重複建立效果。
- 將屬性修正 helper 權限限制為內部呼叫；authenticated／anon 均不可直接執行。由既有受信任戰技效果 dispatcher 在已驗證攻擊上下文中呼叫。
- 更新戰技效果 validator：允許 `modify_attribute` 的 buff 或 debuff contract；movement_restriction／defense_break 仍維持既有 debuff contract。

### 測試
- Rollback-only 規格 fixture：以 MAR-001 暫時附加 STR -1 的 modify_attribute 元件，完整 validator 通過；交易已 rollback。
- 回查正式資料：MAR-001 沒有殘留測試 effect component；42 項戰技仍有 9 項設定候選；審核表 0 筆。
- 權限檢查：authenticated／anon 均無法直接執行新 attribute helper。
- Supabase Security Advisor：仍為 10 個 private schema RLS-without-policy INFO、1 個 leaked-password protection WARN；未發現本次新增 helper 的額外 Advisor finding。
- 尚未執行真實登入後的命中戰鬥 RPC E2E，因此不能宣稱已通過正式角色效果套用流程。

### 執行邊界
本次只增加通用屬性修正效果執行能力，沒有替任何正式戰技新增屬性修正數值，也沒有修改技能規格、角色屬性、HP／MP／AP、正式戰鬥紀錄或審核狀態。這項 runtime 支援不代表任何技能已獲准執行。

本次 SQL 直接套用於 Supabase live database，尚未產生／對帳 Supabase CLI migration。


## 16. 42 項戰技全量盤點與 runtime 邊界（2026-12-17）

新增文件：[42 項戰技完整實裝矩陣](TECHNIQUE_FULL_IMPLEMENTATION_MATRIX_2026-12-17.md)。

本次逐項盤點資料庫 `public.techniques` 全部 42 筆已發布戰技，依原始描述分類為：基本單體傷害、遠程與彈藥、多段攻擊、蓄力／架勢、範圍攻擊、穿甲／破防、控制／失衡、擒抱／摔投、防禦／格擋、反擊／迎擊、突進等。矩陣逐項記錄現有 runtime 與缺少的伺服器端流程。

本次修正了屬性效果 helper 的來源欄位：`character_effects.source_instance_id` 原先錯誤使用 action log UUID，現已改為 `combat_encounters.instance_id`。修正透過 Supabase migration 套用，版本 `20261217043922`，名稱 `fix_technique_attribute_effect_instance_source`。回查函式定義確認 refresh 與 insert 兩條路徑皆使用 encounter instance_id。

即時回查：
- 戰技總數：42。
- implementation_status=implemented：9。
- validator valid：9。
- 獨立審核案件：0。
- 正式可自動執行：0。

Advisor 回查：既有 10 項 private schema RLS 無 policy INFO、1 項 Auth leaked-password protection WARN；Performance Advisor 顯示既有 42 項未索引外鍵、3 項 RLS initplan WARN、41 項 unused index INFO、8 項 multiple permissive policies WARN。未將既有全庫問題誤報成本次新 helper 專屬問題。

限制：本次新增的 migration 已存在於 Supabase 遠端 migration history；目前執行環境未安裝 Supabase CLI，尚未將 migration SQL 檔同步提交至 repository 的 `supabase/migrations`。其餘先前直接套用的多項 SQL 變更也需要整體 migration reconciliation。


## 17. 戰技效果執行上下文與參數驗證加固（2026-12-17）

新增遠端 Supabase migration：`20261217044434_harden_technique_effect_context_and_validation`。

修正與加固：
- technique-origin `movement_restriction`／`defense_break` dispatcher 寫入 `character_effects.source_instance_id` 時，改用 encounter 的 `instance_id`，不再誤用 action log UUID。
- 屬性增益／減益 executor 對 null effect_type、duration_rounds、stack_policy 加上明確拒絕，避免 PL/pgSQL 三值邏輯讓缺值意外通過。
- 驗證了 helper 與 dispatcher 的函式定義均包含正確 instance source 與 null guards。
- Rollback-only 正向 fixture：MAR-001 暫時設定 STR +2、duration 1、independent 的 modify_attribute 元件，完整 skill validator 通過，交易已 rollback。
- 初次 fixture 因缺少 resolved_parameters.source_id/effect_type 被 validator 正確拒絕；補齊必要欄位後通過。這是規格驗證結果，不是正式套用效果測試。

本次 Advisor 回查仍顯示既有 10 項 private schema RLS-without-policy INFO、1 項 leaked-password protection WARN；Performance Advisor 仍顯示 42 項未索引外鍵、3 項 RLS initplan WARN、41 項 unused index INFO、8 項 multiple permissive policies WARN。這些是全庫既有事項，非本次新 migration 新增的專屬警示。

即時狀態仍為 42 項已發布戰技／42 份規格／9 項 validator-valid／0 件獨立審核／0 項正式可自動執行。登入後戰鬥 E2E 尚未完成。


## 18. Technique effect dispatcher insert-path correction (2026-12-17)

Fresh inspection of `private.ir_apply_technique_effect_component_trusted` found that the existing effect refresh path correctly used `combat_encounters.instance_id`, but the new-effect INSERT path still wrote `p_action_log_id` into `character_effects.source_instance_id`. This was a real data-lineage defect in technique-origin movement/debuff effects.

- Applied remote migration `20261217045552_fix_technique_effect_insert_instance_source`.
- The migration retrieves the current function definition, asserts the faulty SQL fragment occurs exactly once, replaces only that assignment with `v_enc.instance_id`, and recreates the function. It aborts if the expected fragment is not unique.
- Verified after migration: INSERT path contains `v_spec.id,v_log.actor_character_id,v_enc.instance_id,`; the old `p_action_log_id` source assignment is absent.
- No live character effect, combat log, character resource, technique spec or review record was modified by this function-definition correction.

This correction does not add a new technique family or change the current 42/9/0/0 status (published/specs/validator-valid/independently approved). It fixes source attribution only. The next implementation work remains the shared non-damage action context and atomic combat action pipeline. No authenticated browser E2E has been performed.


## 19. Non-damage technique state-action runtime foundation (2026-12-17)

Applied remote migrations:
- `20261217050812_add_approved_technique_state_action_runtime`
- `20261217050857_harden_technique_state_action_idempotency`
- `20261217050937_expire_technique_states_on_round_advance`
- `20261217050958_add_technique_state_lifecycle_transitions`
- `20261217051008_record_technique_state_expiry_events`
- `20261217051031_index_technique_state_foreign_keys`

Implementation:
- Dedicated private state ledger for stance, charge, guard, grapple, zone_control and preparation.
- Event ledger records consumed/interrupted/released/expired transitions.
- Authenticated public RPCs create and transition state records; internal SECURITY DEFINER functions are not callable directly by authenticated/anon.
- Start RPC verifies player owns the active participant, correct turn, not dead/incapacitated/blocked, technique learned and published, exact latest spec independently approved by a different reviewer, validation report valid, execution_allowed, no missing fields, explicit state action contract and bounded AP/duration values.
- AP and technique MP are deducted in the same transaction as the action log and state snapshot. Client cannot submit cost/duration/effect values.
- Request UUID replay returns the original result only when encounter/actor/technique/state kind match; mismatched reuse is rejected.
- Round advancement expires states and writes expiry events.
- Added covering indexes for all new foreign keys after Advisor flagged them.

Verification: tables and function source confirmed; public wrapper privilege matrix confirmed (authenticated allowed, anon denied, private internals denied); unauthenticated private calls rejected; no live state/event rows created. The state-action runtime remains gated by independent approval; current approval count is 0. No signed-in browser E2E has been performed. State-specific reactions and effect application are still incomplete.


## 20. Charge state interruption wired to damage events (2026-12-17)

Applied remote migration `20261217052400_interrupt_technique_charge_on_hp_damage`.

A database trigger now observes inserted combat damage events. It interrupts active charge states only when the same character in the same encounter actually loses HP (`hp_damage > 0`). It deliberately does not interrupt on a miss, zero damage, or damage fully absorbed by shields. Each interruption appends a lifecycle event containing the source damage event and HP delta. The state transition and event insert share the damage settlement transaction.

Post-migration verification confirmed the trigger and function definition are installed and that no live state/event rows were created. No live character or combat data was modified. This is not yet an authenticated browser E2E test, and does not complete all charge-based techniques; remaining work includes guard/reaction, grapple/throw/escape, zone triggers, self-buffs, and per-technique execution tests.
