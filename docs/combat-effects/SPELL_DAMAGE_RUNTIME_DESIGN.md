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


## 2026-12-02 實作補充：DSL v1.0 唯讀驗證器

本輪已在正式資料庫建立／更新 private.ir_validate_damage_dsl(jsonb)，採用 schema_version: "1.0" 與 components[]。每個元件使用 component_key、trigger、origin、damage_class、可選 damage_element／effect_key，以及 amount 物件。

amount mode 支援 fixed（非負 value）、dice（非空 expression）、attribute_formula（非空 expression）、percentage（技能規格指定 basis_key 與 0–100 percentage）。驗證器檢查 schema version、1–30 個元件、origin、effect_key、底層 damage_class、magic 元素、百分比基準及範圍。

即使 valid=true，ready_for_execution 仍固定為 false；不評估公式、不擲骰、不綁定目標、不計算傷害、不扣 HP。函式為 immutable、security invoker、空 search_path，已撤銷 public／anon／authenticated EXECUTE。

測試：合法雙元件 fixture 通過；未知元素、client_value 百分比基準與 150% 的錯誤 fixture 被拒絕。authenticated／anon EXECUTE 均為 false；security_definer=false。正式法術資料仍未遷移到 DSL，沒有啟用法術傷害執行。


## 2026-12-02 實作補充：受限公式／骰式解析器 v1

正式資料庫新增 `private.ir_evaluate_damage_expression(text,jsonb)`。此函式使用 tokenization + shunting-yard/RPN 評估，不執行 SQL、PL/pgSQL 動態程式碼或 JavaScript。

支援：
- 數字常數、括號、加減乘除。
- STR／DEX／CON／INT／WIS／CHA／WIL／LUK 屬性讀取。
- 骰式 token，例如 `2d6`、`5d10`。
- 伺服器端以 `extensions.gen_random_bytes(4)` 產生骰值，回傳每顆骰子的結果與總值。

安全限制：
- 表達式長度最多 256 字元、最多 64 個 token。
- 每組骰式最多 20 顆、每顆 2–1000 面，單次總骰數最多 40。
- 屬性必須由呼叫端可信角色資料 JSON 提供，僅接受八項既定屬性。
- 除以零、未知屬性、非法字元、括號錯誤、結果超過上限均拒絕。
- 函式為 VOLATILE、SECURITY INVOKER、空 search_path；已撤銷 public／anon／authenticated EXECUTE。

### 本輪測試
- `INT * 4 + 5d10`，INT=10：結果落在 45–90，且記錄 5 顆骰子。
- `(STR + 2) * 3`，STR=8：結果 30。
- SQL 注入樣式字串：拒絕。
- 除以零：拒絕。
- authenticated／anon EXECUTE 均為 false。

**限制與未完成：** 這是受限算術表達式 evaluator，不是完整技能 Runtime。尚未接入 DSL validator、技能快照、目標選擇、傷害 mitigation、護盾、HP 或 damage events。尚未做統計隨機性／公平性檢驗、併發壓力測試或真實遭遇 E2E。呼叫端不得接受 client 提供的 attributes，必須從伺服器端鎖定的角色資料讀取。


## 2026-12-02 DSL v1.0 強化補充

已更新 `private.ir_validate_damage_dsl(jsonb)`，維持唯讀與 `ready_for_execution=false`，本次補強：
- `component_key` 必須符合小寫 snake_case 格式且長度受限。
- 同一份 DSL 的 `component_key` 不可重複。
- direct 元件不可附帶 effect_key；effect 元件必須提供 effect_key。
- 公式只允許八項角色屬性識別字、數字、骰式 token 與基本算術符號；未知識別字（例如 `pg_sleep`）拒絕。
- 公式字串最多 256 字元；骰式限制與現有 evaluator 對齊：每組 1–20 顆、每顆 2–1000 面。
- 回傳 `expression_validation=lexical_only_not_ast_or_evaluation`，明確表示這仍不是 AST 語法驗證或公式執行。

### 強化測試結果
- `INT + 2d6 + 4`：通過。
- `INT + pg_sleep(1)`：拒絕未知識別字。
- 重複 component_key：拒絕。
- `101d6`：拒絕超出骰數上限。
- authenticated／anon EXECUTE 均為 false；函式仍為 SECURITY INVOKER。
- 驗證器不呼叫公式 evaluator，不擲骰、不計算傷害、不扣 HP。

**限制：** 詞彙驗證不等於完整語法驗證；括號配對、運算元順序等仍由獨立 evaluator 在真正執行時檢查。正式技能資料尚未遷移到 DSL，未接入正式扣血。


## 2026-12-02 實作補充：明確 DSL 契約解析器

正式資料庫新增 `private.ir_extract_spell_damage_dsl_contract(jsonb)`。此函式只接受不可變 `spell_spec_snapshot` 中明確存在的 `mechanics.damage_dsl`，並交由 `ir_validate_damage_dsl` 驗證。

### Fail-closed 條件
- snapshot 必須具有 spell 身分、source_id 與 source_effect_spec_id。
- implementation_status 必須是 `implemented`。
- mechanics.execution_allowed 必須明確為 true。
- mechanics.missing_fields 必須明確是空陣列。
- mechanics.damage_dsl 必須是物件，並符合 DSL v1.0。
- 舊版 effect_components、damage_components、damage_per_tick、confirmed_source_rules.damage_formula 等欄位不會被猜測、轉換或自動映射成 DSL。

即使以上條件全部通過，解析器仍固定回傳 `ready_for_execution=false`，因為可信目標綁定、動態角色屬性讀取、runtime 持久化與正式傷害交易尚未完成。函式為 immutable、security invoker、空 search_path，已撤銷 public／anon／authenticated EXECUTE。

### Fixture 測試
- 完整且合法的明確 DSL：contract_valid=true，但 ready_for_execution=false。
- 只有 legacy effect_components、沒有 damage_dsl：拒絕，不自動推斷。
- implementation_status=needs_specification、execution_allowed=false、missing_fields 非空：拒絕。
- 公式含未允許識別字 current_user：拒絕。
- 測試只使用固定 JSON fixture，不新增真實法術、施法紀錄或角色資料。

### 本次真實資料盤點
- 法術規格：95 筆。
- mechanics 非空：31 筆。
- implementation_status=implemented：0 筆。
- 明確 mechanics.damage_dsl：0 筆。
- spell_cast_logs：0 筆，且沒有 target 欄位。
- cast_character_spell 仍無目標參數。

因此本輪只完成「快照 → 明確 DSL 驗證」的規格解析層，尚未建立每目標 Runtime，也未修改 GM damage batch、record_spell_effect 或正式扣血入口。


## 2026-12-02 實作補充：唯讀法術傷害 Runtime 預覽器

正式資料庫新增 `private.ir_preview_spell_damage_runtime(jsonb,jsonb)`。輸入為伺服器捕捉的技能規格快照及目標角色資料，先呼叫 DSL 契約解析器，再逐元件產生預覽。此函式不是正式結算器，固定回傳 `preview_only=true`、`ready_for_execution=false`，不更新任何遊戲資料。

### 目前可預覽的 amount mode
- `fixed`：讀取 DSL 明確提供的固定數值。
- `percentage`：呼叫 `ir_resolve_percentage_damage`，依技能規格指定的 basis_key 讀取目標資料並產生原始傷害。
- `dice`：回傳 `dice_runtime_not_implemented`，不擲骰。
- `attribute_formula`：回傳 `formula_ast_evaluator_not_implemented`，不執行公式。

固定值與百分比元件會呼叫 `ir_calculate_typed_damage` 預覽 physical／magic／true 的分類效果。這仍不是完整減傷結算：目前 physical 預覽的護甲減免輸入固定為 0，尚未接入角色裝備護甲彙整；true damage 只回報 bypass_shield 標記，並未進入護盾／HP 結算。

### 安全與限制
- 函式位於 private schema，SECURITY DEFINER、固定空 search_path。
- 已撤銷 public、anon、authenticated 的 EXECUTE 權限。
- 只讀技能快照與呼叫端提供的目標 JSON；尚未自行從 cast log 綁定真實目標，因此目前只能用於受控 fixture／內部預覽。
- 不擲骰、不扣 HP、不消耗護盾、不建立 damage event、不執行受傷後抵抗、不套用狀態效果。
- 即使 DSL 合法，仍固定禁止執行；global blockers 明確列出護甲彙整、傷害取整、可信目標綁定、Runtime 持久化及正式傷害套用尚未完成。

### Fixture 測試
使用虛構目標資料（max HP 120、current HP 80）：
- Magic fire 固定傷害 40：產生 typed damage 預覽。
- Physical 25% max HP：解析原始傷害 30。
- True damage 2d6：不擲骰，回報 dice runtime 尚未實作。
- 整體回傳 preview_only=true、ready_for_execution=false，三個元件均保留於結果，並只有骰式元件列為 blocker。
- 正式資料庫查核：函式存在、SECURITY DEFINER、authenticated／anon EXECUTE 均為 false。

SQL patch：`supabase/patches/20261202_add_spell_damage_runtime_preview.sql`。


## 2026-12-02 實作補充：可信施法與目標綁定預覽入口

正式資料庫新增 `private.ir_preview_cast_spell_damage(uuid,uuid)`。此入口以 cast log ID 與目標角色 ID 查詢正式資料，不接受 Client 傳入角色屬性、技能快照、傷害數值或 Runtime。

### 伺服器端檢查
- 必須登入，且 profiles.role 為 gm／admin／super_admin。
- 施法紀錄必須存在、resolution_status=success，並綁定 encounter。
- encounter 必須仍為 active。
- 一般 GM 必須是該場 encounter 的 gm_id；admin／super_admin 可管理。
- 施法者與目標都必須是該場 active combat_participants。
- 目標角色必須存在且未正式死亡。
- 取出資料庫中的不可變 spell_spec_snapshot 與目標 character_data，再交由唯讀預覽器處理。

### 安全限制與驗證
- 位於 private schema，SECURITY DEFINER、固定空 search_path。
- 已撤銷 public／anon／authenticated EXECUTE。
- 函式只讀，不扣 HP、不消耗護盾、不寫入施法結果或傷害事件。
- 已確認函式存在、SECURITY DEFINER、空 search_path，authenticated／anon EXECUTE 均為 false。
- 目前 spell_cast_logs 為 0 筆，因此無法做有效 cast + active encounter + target 的正向整合測試；此入口的正向流程尚未經真實資料測試。

SQL patch：`supabase/patches/20261202_add_trusted_cast_damage_preview.sql`。


## 2026-12-02 實作補充：骰式與屬性公式 Runtime v1.1（唯讀預覽）

本輪更新正式資料庫函式 `private.ir_evaluate_damage_expression(text,jsonb)`，並將其接入 `private.ir_preview_spell_damage_runtime(jsonb,jsonb)`。這一節取代前文「骰式／公式尚未實作」的舊狀態描述；舊段落保留作為當時的歷史紀錄。

### 支援語法

- 數字常數、括號、加減乘除。
- 一元負號；一元正號可忽略。
- STR／DEX／CON／INT／WIS／CHA／WIL／LUK 屬性。
- 骰式 token，例如 `2d6`、`5d10`。
- 使用 shunting-yard 轉換為 postfix，再以堆疊求值；不執行 eval、動態 SQL 或任意程式碼。

### 伺服器骰務與限制

- 使用 `extensions.gen_random_bytes(4)` 產生 32-bit 隨機值，並以 rejection sampling 取骰值，避免簡單取模造成的分布偏差。
- 每組骰式 1–20 顆、每顆 2–1000 面；單一公式總骰數最多 50 顆。
- 表達式最多 256 字元、最多 128 個 token、括號深度最多 16。
- 限定八項角色屬性；未知識別字、非法 token、括號／運算元錯誤、除以零、超過數值上限均拒絕。
- 回傳 postfix、每組骰式的逐顆結果與總值、公式結果及 resolver version。
- 函式為 VOLATILE、SECURITY DEFINER、固定空 search_path；已撤銷 public／anon／authenticated EXECUTE。只供其他受信任 private 函式內部呼叫，不作為 client RPC。

### 預覽器整合

`ir_preview_spell_damage_runtime` 現在會：
- 對 `dice` 與 `attribute_formula` amount mode 呼叫公式 Runtime。
- 屬性由目標角色 JSON 的 attributes 取得，不接受 client 單獨提供屬性值。
- 將公式結果作為 raw damage，交由既有 typed damage helper 預覽 physical／magic／true 與元素抗性。
- 若公式結果為負值，該元件會列為 blocker，不會轉成負傷害或治療。

預覽器更新為 VOLATILE、SECURITY DEFINER、空 search_path，並維持撤銷 public／anon／authenticated EXECUTE。

### Fixture 測試結果

使用固定角色屬性 INT=18：
- `2d6`：成功回傳兩顆骰值、總和及結果。
- `INT + 2d6 + 4`：成功解析，結果等於 18 + 骰值總和 + 4。
- `(INT + 2d6) * 2`：括號優先序正確。
- `-INT + 3`：一元負號正確。
- 除以零、未允許識別字 `pg_sleep`、超過骰數限制、超過括號深度：均拒絕。
- 組合預覽 fixture 同時包含 magic fire `2d6` 與 physical `INT + 2d6 + 4`，兩個元件均成功產生 typed damage preview，且保留逐顆骰值。
- 權限查核：evaluator 與 preview helper 的 authenticated／anon EXECUTE 均為 false；兩者均為 SECURITY DEFINER、VOLATILE。

### 尚未完成與限制

- 這是安全受限的 postfix evaluator，不是持久化 AST；公式仍只供預覽，不代表正式傷害已可執行。
- Luck 尚未接入骰值干涉與消耗；不得將本輪骰值解讀為已套用 Luck 的最終結果。
- 小數傷害取整規則仍未裁定。
- Physical preview 的護甲減免仍以 0 作為預覽輸入；裝備護甲彙整未完成。
- 尚未接入護盾、HP、damage event、受傷後抵抗或狀態效果套用。
- 正式法術規格目前仍沒有已 implemented 且含 damage_dsl 的項目，spell_cast_logs 仍無真實施法紀錄，因此沒有真實技能／遭遇正向 E2E。
- 尚未進行統計隨機性檢驗、併發壓力測試或瀏覽器雙帳號測試。

SQL patch：`supabase/patches/20261202_secure_dice_formula_runtime_and_preview.sql`。


## 2026-12-02 Luck 整組公式調整（B 方案，唯讀預覽）

使用者確認採 **B：整組調整**。Luck 不逐顆改骰，而是在整個公式（屬性、常數與所有骰式運算完成後）對最終結果加上／減去調整值。

### 混合骰種消耗

為保持舊版 Luck 規則相容，混合骰種仍以公式內**最低面數骰種**作為整組消耗倍率：
- D4：每調整 1 點消耗 3 點 Luck。
- D6／D8／D10：每調整 1 點消耗 2 點 Luck。
- D12／D20：每調整 1 點消耗 1 點 Luck。
- D100：每調整 5 點消耗 1 點 Luck，不足 5 點進位。

例如 `2d6 + 1d20 + INT` 的混合骰組，整組使用 D6 倍率；調整 +3 消耗 6 點 Luck。整組調整不改變逐顆骰值，只改變公式最終結果。

### 新增唯讀 helper

`private.ir_preview_luck_adjustment(jsonb,integer,integer)`：
- 輸入伺服器公式 Runtime 結果、角色當前 Luck 儲備與調整值。
- 從 Runtime 的骰式明細計算最低骰面數；不接受 client 自行傳入骰種。
- 回傳調整前後總結果、最低骰面數、消耗、調整後儲備、是否跨越 0，以及是否進入負 Luck。
- 支援 Luck 儲備低於 0，不會將負值截斷為 0。
- 對沒有骰子的純數值／純屬性公式拒絕 Luck 骰值調整。
- IMMUTABLE、SECURITY INVOKER，已撤銷 public／anon／authenticated EXECUTE；目前僅供受信任 private 程式內部使用。
- 此 helper 只計算預覽，不更新角色、不更新擲骰紀錄、不寫入 Luck log。

### Fixture

- `2d6 + 1d20 + INT`，INT=10，公式 Runtime 結果 20，Luck=20，調整 +3：最低骰種 D6，消耗 6，預覽儲備 14，總結果 23。
- 同一骰組調整 -2：消耗 4，預覽儲備 16，總結果 18。
- `1d20`，Luck=2，調整 -5：消耗 5，預覽儲備 -3，標記跨越 0 並進入負 Luck。
- 無骰式公式與超過 100000 的單次調整均拒絕。
- 權限查核：authenticated／anon EXECUTE=false。

### 尚未完成

- 本 helper 尚未連接真實角色資料列的 row lock、Luck reserve 更新與 `character_luck_logs` 寫入。
- 尚未與 `instance_dice_rolls` 新版公式紀錄整合，也未將最終調整結果寫回正式檢定結果。
- 跨越 0 的厄運事件尚未觸發；既有規則只確定歸零時「可能」觸發事件，事件條件與內容尚待完整裁定。
- 尚未完成 Luck 與傷害預覽、施法者角色綁定及正式傷害結算整合。

SQL patch：`supabase/patches/20261202_add_whole_expression_luck_preview.sql`。


## 2026-12-02 Luck 正式擲骰交易入口盤點與回傳強化

既有正式入口 `private.ir_adjust_instance_dice_with_luck(uuid,integer)` 已具備單一資料庫交易內的核心更新流程：
1. 鎖定擲骰紀錄（`FOR UPDATE`），拒絕重複調整。
2. 驗證副本仍 active、使用者／GM 權限及角色所有權。
3. 鎖定角色資料列（`FOR UPDATE`）。
4. 對整組公式最終總值套用調整值。
5. 更新角色 `luck_reserve`、骰紀錄總值及正式檢定結果。
6. 寫入唯一 `dice_roll_id` 的 `character_luck_logs`。

本輪確認既有正式函式本來就是 B 方案（整組結果調整），並非逐顆骰子修改；混合骰種以最低面數骰種決定整組消耗倍率。已更新回傳 JSON，新增：
- `cost_basis = lowest_die_type_across_expression`
- `crosses_zero`：原儲備大於 0 且調整後小於或等於 0。
- `is_negative_after`：調整後儲備小於 0。

這些欄位只回報狀態，不會自動觸發未裁定的厄運事件。正式入口保留 SECURITY DEFINER、空 search_path；authenticated 可呼叫、anon 不可呼叫。每次操作仍需經函式內的 auth.uid、角色所有權與副本 GM 權限驗證。

### 本輪驗證限制

- 已驗證函式定義、SECURITY DEFINER、固定空 search_path、authenticated/anon EXECUTE 權限。
- 目前 `instance_dice_rolls`、`instance_check_rolls`、`character_luck_logs` 都是 0 筆，因此沒有可用的真實資料列做正向交易測試。
- 既有正式入口仍使用舊版 `normalized_expression` 解析格式；新 Damage Expression Runtime v1.1 的完整 postfix／骰值明細尚未持久化到此表，也尚未整合進正式 Luck 交易入口。
- 尚未做並行重複請求、rollback、雙帳號瀏覽器 E2E。
- 跨越 0 的事件規則尚未定義，因此目前只回傳 crossing flags，不建立厄運事件。

SQL patch：`supabase/patches/20261202_update_luck_transaction_zero_crossing.sql`。


## 2026-12-02 新公式 Runtime 正式擲骰入口與 Luck 整合

新增正式擲骰入口：
- Public RPC：`public.roll_instance_expression(uuid,text,uuid,text)`（SECURITY INVOKER）。
- 內部 resolver：`private.ir_roll_instance_expression(uuid,text,uuid,text)`（SECURITY DEFINER、固定空 search_path）。
- Public RPC 僅授權 authenticated；anon 不可執行。內部 resolver 另有 authenticated EXECUTE，並自行驗證 `auth.uid()`、副本狀態、玩家／GM 權限、核准成員、角色所有權。

### 新入口流程

1. 玩家或 GM 指定副本、角色與公式。
2. 從資料庫載入角色屬性，不接受 client 傳入屬性 JSON。
3. 呼叫 `private.ir_evaluate_damage_expression`，由 PostgreSQL pgcrypto rejection sampling 產生骰值。
4. 驗證公式結果為整數且在正式紀錄可儲存範圍內；小數結果因取整規則未裁定而拒絕。
5. 將 Runtime、骰式明細、postfix 與 resolver version 保存至 `instance_dice_rolls.breakdown`。
6. 回傳正式擲骰 ID、公式結果及 Runtime 明細。

舊版 `roll_instance_dice` 與 `roll_instance_dice_mode` 保留，不覆蓋、不改變舊格式。

### Luck 結算器相容更新

`private.ir_adjust_instance_dice_with_luck(uuid,integer)` 現在先檢查擲骰紀錄是否包含新 Runtime：
- 新格式：從 `breakdown.runtime.rolls` 讀取每組骰式，找出最低面數骰種，依 B 方案整組計價。
- 舊格式：仍使用既有 `normalized_expression` parser。
- 兩種格式最後都在同一正式交易中更新 Luck reserve、擲骰總值、檢定結果（若有）及 Luck log。
- 不改動任何單顆骰值；只調整公式最終總值。

### Fixture 與權限驗證

- `INT + 2d6 + 1d20 + 4`，INT=18：Runtime 成功回傳兩組骰式及總結果 40。
- 將該 Runtime 傳入 Luck 預覽，Luck=20、調整 +3：最低骰種 D6，消耗 6，預覽儲備 14，最終結果 43。
- Public RPC：authenticated EXECUTE=true、anon=false。
- 內部 resolver：SECURITY DEFINER；public wrapper 為 SECURITY INVOKER。
- authenticated 可執行 Luck 結算入口。
- 目前正式 `instance_dice_rolls` 與 `character_luck_logs` 仍為 0 筆，故尚無真實資料列正向交易測試。

### 尚未完成與限制

- 本輪建立了資料庫 RPC，但尚未修改前端呼叫流程或 UI；瀏覽器尚未使用新入口。
- 新入口要求綁定角色；不支援無角色的純骰式擲骰。
- 公式結果若為小數會 fail-closed，等待全系統取整規則裁定。
- 新入口產生的通用公式擲骰紀錄不會自動建立 `instance_check_rolls`；正式屬性檢定目前仍走既有 D20 檢定入口。
- 尚未完成真實帳號下的角色權限、Luck 消耗、重複提交、交易 rollback、併發及雙帳號瀏覽器 E2E。
- Luck 跨越 0 目前只回傳狀態旗標，不觸發厄運事件。

SQL patch：`supabase/patches/20261202_integrate_expression_runtime_with_luck.sql`。


## 2026-12-02 正式屬性檢定改接 Damage Expression Runtime v1.1

已更新既有伺服器端入口 `private.ir_resolve_instance_attribute_check(uuid,uuid,text,integer,integer,integer,text)`，保留 public RPC 名稱與參數，避免前端 API 破壞。

### 新檢定流程

1. 仍由伺服器驗證登入、副本 active、核准成員、角色所有權、GM 身分、屬性與 DC。
2. 伺服器讀取角色指定屬性，依既有公式計算屬性修正值 `floor((attribute-10)/2)`。
3. 將屬性修正、技能加值與情境修正合併成一個伺服器端 modifier。
4. 建立 `1d20+modifier` 或 `1d20-modifier` 公式，交由 `private.ir_roll_instance_expression` 擲骰與保存 Runtime。
5. 從 Runtime 取得 D20 原始點數與最終檢定結果。
6. 寫入 `instance_check_rolls`，保留 DC、屬性值、屬性修正、技能加值與情境修正。

玩家檢定仍只能使用自己在該副本登記的角色；GM 檢定仍需 GM／管理員權限，且目標角色必須是該副本核准成員。對外 `public.resolve_instance_attribute_check` 保持 SECURITY INVOKER；內部 resolver SECURITY DEFINER 並自行驗證 auth.uid 與權限。

### Luck 相容性

檢定現在建立的 `instance_dice_rolls.breakdown` 含有 Runtime v1.1 和 `rolls` 骰式明細，因此既有 `private.ir_adjust_instance_dice_with_luck` 能辨識 D20 並套用整組調整。Luck 交易更新 `instance_check_rolls.total/outcome` 的既有流程不變，故調整後會依同一筆 DC 重新判定成功／失敗。

### Fixture 與驗證

- Runtime 正向修正公式 `1d20+7` 可解析。
- Runtime 負向修正公式 `1d20-4` 可解析。
- Runtime 零修正公式 `1d20+0` 可解析。
- 權限檢查：public wrapper authenticated EXECUTE=true、anon=false；wrapper SECURITY INVOKER；private resolver SECURITY DEFINER、固定空 search_path。
- Luck 結算器 authenticated EXECUTE=true、anon=false。
- 正式 `instance_dice_rolls`、`instance_check_rolls`、`character_luck_logs` 目前仍為空，尚未進行真實資料列交易測試。

### 未完成

- 尚未在前端接入／驗證新流程。
- 尚未完成真實玩家與 GM 帳號的端到端檢定、Luck 調整、重複提交、併發及 rollback 測試。
- 屬性修正算法仍沿用既有 D20 規則；尚未重新平衡屬性與 DC。
- Luck 歸零／負值厄運事件仍未定義或執行。

SQL patch：`supabase/patches/20261202_integrate_attribute_checks_with_expression_runtime.sql`。


補充：本次檢定屬性白名單維持 STR／DEX／CON／INT／WIS／CHA／WIL。雖然角色系統另有 LUK，但 `instance_check_rolls.attribute` 現有 CHECK constraint 尚未包含 LUK，因此本次沒有擅自擴充檢定資料表允許值；若未來要支援 LUK 檢定，需先獨立變更資料表 constraint 與規則文件。


## 2026-12-02 技能判定前置盤點與玩家修正值防護

### 資料盤點
- `combat_effect_specs` 目前有 95 筆 `source_kind=spell`，42 筆 `source_kind=technique`；兩類目前 `implementation_status='implemented'` 均為 0。
- 目前沒有 `source_kind='skill'` 的規格列，也沒有獨立的 skill/proficiency 資料表。
- technique 規格包含低踢、回身斬、封鎖戰線等戰鬥招式，但多數缺少命中、DC、屬性、消耗、失敗與成功效果等完整執行契約；不可把 technique 自動等同於通用技能檢定。
- `instance_check_rolls` 與 `instance_dice_rolls` 目前均為 0 筆，尚無真實檢定資料列可做正向端到端測試。

### 發現的安全缺口
既有 `private.ir_resolve_instance_attribute_check` 接受 client 傳入 `p_skill_bonus` 與 `p_situational_modifier`，且玩家檢定原本允許非零值。這會讓玩家自行放大／降低檢定結果，不能視為可信技能加值。

### 本輪修正
已更新 `private.ir_resolve_instance_attribute_check`：
- `player_check` 必須將 `p_skill_bonus` 與 `p_situational_modifier` 設為 0；任何非零值均拒絕。
- `gm_check` 維持原本 GM／管理員權限檢查，允許 GM 提供 -100 至 100 的兩種修正。
- 屬性修正、D20 Runtime、檢定結果與紀錄欄位保持原樣。
- public wrapper 名稱與參數未變，避免破壞既有前端 RPC 介面。

### 驗證與限制
- 正式資料庫函式定義已確認包含玩家修正值防護。
- 函式仍為 SECURITY DEFINER，固定空 search_path；authenticated EXECUTE=true、anon EXECUTE=false。
- 本輪沒有真實登入 session、active instance 與角色資料可做 player/GM 正向 RPC 測試；目前檢定紀錄仍為 0。
- 這是安全防護，不代表技能判定系統已完成。尚未建立技能熟練度、技能等級、可信情境修正來源、通用技能 DC 契約或技能執行器。
- 需要先定義 skill/proficiency 與 technique 的資料模型，再將加值從可信資料來源載入；在此之前玩家端非零加值會被拒絕。


## 2026-12-02 技能／戰技 Runtime 前置驗證器

### 現有資料模型盤點
- 專案並非完全沒有角色技能進度表：已有 `public.techniques` 技戰目錄與 `public.character_techniques` 角色已學戰技表。
- `character_techniques` 欄位包含 `character_id`、`technique_id`、`proficiency`（非負整數）、`acquisition_method`、`status`（active/forgotten）、`learned_at`、`granted_by`、`notes`；目前資料列 0。
- `techniques` 目錄有 rank、primary_attribute、attribute_coefficient、mp_cost、damage_dice 等舊制欄位。
- `combat_effect_specs` 有 42 筆 technique 規格，已實裝 0 筆；MAR-002「低踢」仍為 needs_specification，缺少失衡影響、數值、持續時間、抵抗與恢復規則。
- 因此先前「沒有任何角色技能資料表」的描述不正確；正確說法是已有戰技學習／熟練度模型，但尚無獨立通用非戰鬥技能熟練度模型。

### 本輪新增
新增唯讀 helper `private.ir_validate_character_technique_runtime(uuid,text)`：
- 確認角色已學會且戰技 active。
- 確認舊戰技目錄項目已 published。
- 尋找對應 `combat_effect_specs` 最新 rule_version。
- 驗證規格 implementation_status、execution_allowed、missing_fields。
- 要求未來明確提供 `mechanics.check_dsl`，不會把舊版傷害骰欄位猜成新版檢定契約。
- 回傳 blocker 清單與舊目錄欄位快照；固定 `ready_for_execution=false` 除非所有檢查通過。
- SECURITY INVOKER、STABLE、固定空 search_path；撤銷 public/anon/authenticated EXECUTE。此 helper 目前只供受信任伺服器端內部流程使用。

### 驗證
- Fixture 使用既有 MAR-002 與不存在的角色 UUID，成功回傳未學會、規格未實裝、execution gate 關閉、missing fields 未清空、缺 check_dsl 等 blockers。
- authenticated 與 anon 均無 EXECUTE 權限。
- 不修改角色、熟練度、技能資料或戰鬥紀錄。
- 尚無真實 character_techniques rows，無法做正向已學會戰技測試；尚未接入戰鬥或非戰鬥技能執行器。


## 2026-12-02 Check DSL v1（唯讀技能檢定契約）

### 目的與邊界

Check DSL v1 將「技能檢定條件」與傷害 DSL 分離。它只描述檢定契約，不會自行擲骰、計算 DC、套用熟練度、消耗 MP／Luck，或套用成功／失敗效果。現有 `techniques`、`character_techniques` 舊欄位不會被自動轉換，也不會因此將任何戰技標記為已實裝。

### 契約欄位

- `schema_version`: 固定 `1.0`。
- `check_key`: 穩定且唯一的檢定識別字（小寫 snake_case）。
- `attribute`: STR／DEX／CON／INT／WIS／CHA／WIL；目前不含 LUK，與正式屬性檢定資料表的既有限制一致。
- `roll_expression`: 有界公式字串，必須含 `1d20`，可引用上述屬性；最多 256 字元。
- `dc`: `{mode:"fixed",value:15}` 或 `{mode:"parameter",parameter_key:"target_defense"}`。參數模式只保存可信參數名稱，不接受 client 自行提供實際 DC。
- `modifier_sources`: 來源清單，目前僅允許 `proficiency`、`condition`、`environment`，每項只有 `source` 與 `required`，不包含可由 client 注入的數值。
- `success_rule`: v1 固定 `total_gte_dc`。
- `on_success`／`on_failure`: 可選 effect key 陣列，只引用效果識別字，不在此定義效果內容。

### 新增 Validator

正式資料庫新增 `private.ir_validate_check_dsl(jsonb)`：
- IMMUTABLE、SECURITY INVOKER、固定空 `search_path`。
- 拒絕未知頂層欄位、未知 DC 欄位、非法屬性、未知公式識別字、非法骰式範圍、未知 modifier source、重複 modifier source、modifier 數值注入及超限 DC。
- 公式目前採有界 lexical validation，不代表完整 AST 語法驗證；正式執行前必須再交由既有安全公式 parser 驗證，且由可信伺服器載入角色屬性。
- 固定回傳 `ready_for_execution=false`、`preview_only=true`。
- 不擲骰、不計算 DC、不讀取角色、不更新任何資料、不扣資源、不套用效果。
- 已撤銷 PUBLIC／anon／authenticated 的 EXECUTE；目前僅供受信任資料庫內部流程使用。

### Fixture 與 ACL 驗證

- 合法 DEX 契約 `1d20+DEX`：valid=true，blockers=[]。
- 缺少 attribute：拒絕。
- 公式識別字 `pg_sleep`：拒絕。
- 未支援屬性 LUK：拒絕。
- modifier source 注入 `value:99`：拒絕未知欄位。
- DC=99999：拒絕超出範圍。
- 所有 fixture 的 `ready_for_execution` 均為 false。
- 權限查核：IMMUTABLE（provolatile=i）、SECURITY INVOKER（prosecdef=false）、固定空 search_path；PUBLIC／anon／authenticated EXECUTE 均為 false。

### 尚未完成

- 尚未建立可信 modifier resolver；`character_techniques.proficiency` 如何換算成檢定加值尚未裁定。
- 尚未建立技能通用熟練度資料模型、DC parameter resolver、狀態／環境修正資料來源。
- 尚未把 Check DSL 寫入任何既有戰技規格；42 筆 technique specs 仍未有 implemented 項目。
- 尚未接入正式檢定 RPC、戰鬥流程或非戰鬥技能流程。
- lexical validation 不等於完整公式語法驗證；未來 runtime 必須呼叫既有安全 parser，不得自行使用 SQL eval 或動態 SQL。

SQL patch：`supabase/patches/20261202_add_check_dsl_validator.sql`。


## 2026-12-02 可信技能檢定輸入預覽

正式資料庫新增 `private.ir_preview_check_inputs(uuid,uuid,text,text,jsonb)`，作為 Check DSL 與正式檢定 RPC 之間的唯讀資料邊界。

### 可信資料來源
- 角色屬性：從 `characters.character_data.attributes` 讀取，不接受 client 傳入屬性數值。
- 屬性修正：沿用既有正式屬性檢定規則 `floor((attribute_value-10)/2)`。
- 戰技熟練度：從 `character_techniques` 與 `techniques` JOIN 讀取 active 學習資料，回傳原始 proficiency，不轉換成加值。
- 副本授權：要求登入、active instance、approved instance member、active character、角色 owner 與 member owner 一致；非 GM／admin 僅能查詢自己的角色。
- 若 Check DSL 宣告 proficiency modifier，必須提供 technique_id；若找不到 active 學習紀錄則阻擋。即使讀到 proficiency，仍因換算規則未定而回傳 blocker。
- 技能目錄不是 published 時也會阻擋。
- condition／environment 修正目前只列出來源需求，不讀取或計算任何數值。

### 執行邊界
- 函式為 STABLE、SECURITY DEFINER、固定空 `search_path`，位於 private schema。
- PUBLIC／anon／authenticated EXECUTE 全部撤銷；僅供受信任資料庫內部流程呼叫。
- 固定 `ready_for_execution=false`、`preview_only=true`。
- 不擲骰、不解析 DC、不套用 proficiency、不讀取場景修正、不扣資源、不寫入檢定紀錄、不套用效果。
- 只回傳必要的角色屬性值／修正與戰技原始熟練度，不回傳完整角色 JSON。

### 驗證與限制
- DDL 已在正式資料庫建立成功；ACL 查核：SECURITY DEFINER、STABLE、固定空 search_path，PUBLIC／anon／authenticated EXECUTE 均為 false。
- 正式資料目前沒有 active character_techniques 資料列；也沒有可用的真實 active instance／approved member 組合，因此無法完成正向授權資料預覽測試。
- 尚未做真實登入 session 的正向／拒絕權限 E2E。
- proficiency 如何換算檢定加值尚未裁定；condition／environment 的可信資料模型尚未建立。
- 尚未接入正式屬性檢定 RPC 或任何戰技執行流程。

SQL patch：`supabase/patches/20261202_add_trusted_check_input_preview.sql`。


## 2026-12-02 可信檢定輸入盤點補充：戰技熟練度與情境來源

### 熟練度規則：已有戰鬥攻擊規則，但沒有通用技能檢定換算

本輪檢查正式資料庫 private.resolve_combat_attack_trusted(...) 與 private.resolve_combat_counter_attack_trusted(...)，確認現有戰鬥攻擊流程已有明確規則：

- 使用戰技時，伺服器從 public.character_techniques.proficiency 讀取該角色對應已學、active 戰技的整數熟練度。
- 戰技熟練度直接加入攻擊檢定加值；目前程式沒有額外級距、除數或倍率換算。
- 攻擊總加值中的 skill bonus = 戰技熟練度 + 已裝備武器攻擊加值；situational modifier 固定傳入 0。
- 反擊流程同樣將熟練度與武器攻擊加值相加。
- 戰技的 primary_attribute 若有設定，必須與玩家選擇的攻擊屬性一致。
- 沒有選戰技時，戰技熟練度為 0。

因此，現有可證實的規則是「戰鬥攻擊／反擊中，每 1 點戰技熟練度直接提供 +1 攻擊檢定加值」。這個規則目前只適用於已存在的戰技攻擊與反擊流程，不能擴大解讀為一般 STR／DEX／INT 等非戰鬥技能檢定的通用熟練度規則。一般屬性檢定目前沒有通用技能熟練度資料表，也沒有可確認的熟練度轉換規則。

前端 index.html 已有戰技清單顯示熟練度、GM 管理角色戰技時設定熟練度（0–100）、玩家戰鬥介面選擇已學戰技，以及顯示伺服器回傳的戰技熟練度。前端沒有找到熟練度提升、訓練或自動成長規則；目前看到的是管理員授予／更新整數值。

### condition／environment 來源盤點

- techniques.action_condition 是戰技目錄上的文字條件描述，不是可直接計算的數值修正來源。
- character_effects 已有 active effect、amount、metadata、stack policy、duration、resistance 欄位等，可描述角色身上的效果；但這些欄位本身沒有定義通用檢定 modifier 的來源優先序、加值／減值規則或疊加方式。
- private.character_effect_accumulations 儲存累積狀態的 stack_count、threshold、accumulation_key 與 metadata；它是狀態累積資料，不是一般情境修正表。
- combat_effect_specs.mechanics 是技能效果規格 JSON，可保存來源技能機制；目前盤點的規格尚不能作為已實作的通用 condition modifier resolver。
- combat_encounters 目前有格距、回合與時間等戰鬥資訊，但沒有可確認的通用地形／環境檢定修正欄位或場景修正資料表。
- 本次 schema 搜尋只找到 techniques.action_condition 這個條件文字欄位；未找到明確命名為 condition、environment、terrain 或 scene 的通用檢定修正欄位／資料表。

### 對 Check DSL v1 的接入決策

1. proficiency modifier source 可在「使用已學戰技的戰鬥攻擊／反擊」沿用既有 +1／點規則；不可直接把此規則套用到通用技能檢定。
2. 一般技能檢定的 proficiency 應維持 blocker，直到通用技能熟練度模型與成長規則有正式決議。
3. condition 與 environment 目前只保留來源需求，不自行讀取 character_effects.amount 或 action_condition 文字來推算修正。
4. 本輪不新增資料表、不修改熟練度值、不改變既有攻擊流程；避免重複建模或引入未裁定的數值規則。

### 驗證與限制

- 前端已檢查 index.html：角色戰技清單、管理員授予熟練度、玩家攻擊／反擊選擇戰技及伺服器結果顯示皆存在。
- 資料庫函式已直接檢查：戰技熟練度直接加入 attack skill bonus，反擊流程亦相同。
- character_techniques 有非負整數 constraint，管理員前端輸入範圍為 0–100；沒有資料庫定義的熟練度成長公式。
- 目前 character_techniques 為 0 筆，active encounter／approved instance member 也沒有可用資料，因此沒有真實角色／戰鬥正向 E2E。
- 本輪為 schema、程式碼與函式定義盤點，沒有新增或修改正式資料庫 schema。
