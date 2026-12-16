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
