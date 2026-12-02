# 異常狀態分類與凍結規則

更新日期：2026-12-02

## 設計原則

《賽爾號》只作為異常狀態種類、效果方向及複合／衍化關係的參考，不照搬數值、傷害比例、持續回合或能力階級。所有數值、公式、持續時間、觸發條件與疊加規則，均由《INFINITE REALM》施加該狀態的技能來源自行設計。

每個狀態先建立獨立 effect definition，再由技能來源提供完整 runtime。來源缺少必要欄位、尚未註冊專用 resolver 或 implementation gate 未開啟時，一律 fail-closed，不得推測執行。狀態定義存在不代表已具備戰鬥執行能力。

## 冰凍家族

| effect_key | 名稱 | 效果 | 數值來源 |
|---|---|---|---|
| ice_nova_root | 冰霜新星（移動封鎖） | 只封鎖移動；攻擊、施法、反應仍可使用；受傷後重抵抗 | 冰霜新星技能規格 |
| freezing | 完全凍結 | 封鎖所有行動；自然結束後轉化為凍傷 | 施加凍結的技能規格 |
| frostbite | 凍傷 | 每回合造成寒冷傷害並降低移動速度；不封鎖行動 | 施加凍傷的技能規格 |

### 冰霜新星

- 範圍半徑 12 公尺；CON 抵抗失敗後施加 ice_nova_root。
- 最長持續 1 回合；每目標每次施法最多套用一次。
- 只封鎖 movement，不封鎖 attack、spellcasting、reactions。
- 護甲後傷害大於 0 即觸發重抵抗；護盾完全吸收也會觸發。護甲後傷害為 0 不觸發。
- 重抵抗成功立即解除；失敗則保留效果。
- 尚缺 CON 抵抗 DC／公式、冰抗／免疫互動、重複施加政策；SPELL-ICE-002 維持 needs_specification，不可執行。

### 完全凍結與凍傷

- 完全凍結與冰霜新星的移動封鎖是不同 effect key，不得共用行動封鎖範圍。
- 完全凍結自然結束後轉化為凍傷。
- 凍傷傷害公式、tick 時點、持續回合、減速幅度、疊加政策、冰抗互動及解除方式，均由施加凍傷的技能來源設計。
- 不套用《賽爾號》的最大生命百分比、固定傷害、減速幅度或回合數。
- 目前已建立狀態定義及必要欄位；尚未實作完全凍結結束轉化排程或 frostbite tick resolver。

## 狀態登錄總表

### 已有定義（此前已存在）

| 家族 | effect_key | 名稱 | 定義層級 |
|---|---|---|---|
| 控制 | bind | 束縛 | 已登錄 |
| 控制 | fear | 恐懼 | 已登錄 |
| 控制 | freezing | 完全凍結 | 已登錄；轉化流程未實作 |
| 控制 | ice_nova_root | 冰霜新星移動封鎖 | 已登錄；來源規格未完成 |
| 控制 | off_balance | 失衡 | 已登錄 |
| 控制 | paralysis | 麻痺 | 已登錄 |
| 控制 | slow | 減速 | 已登錄 |
| 控制 | stun | 暈眩 | 已登錄 |
| 持續傷害 | burning | 燃燒／灼傷 | 已登錄 |
| 持續傷害 | frostbite | 凍傷 | 已登錄；技能數值待定 |
| 防禦判定 | defense_break | 破防 | 已登錄 |
| 防禦判定 | defense_bypass | 無視防禦判定 | 已登錄 |
| 防禦減傷 | armor_break | 破甲 | 已登錄 |
| 防禦減傷 | armor_ignore | 無視護甲 | 已登錄 |
| 防禦減傷 | armor_penetration | 護甲穿透 | 已登錄 |
| 防禦減傷 | shield_penetration | 護盾穿透 | 已登錄 |
| 環境 | fire_zone | 火焰危險區域 | 已登錄 |
| 狀態移除 | cleanse | 淨化／解除狀態 | 已登錄 |

### 本次新增定義（尚未接入專用執行器）

| 家族 | effect_key | 名稱 | 核心效果 |
|---|---|---|---|
| 控制 | sleep | 睡眠 | 依來源限制行動，並定義喚醒條件 |
| 控制 | petrification | 石化 | 身體硬化；行動限制及防禦變化依來源 |
| 控制 | unconsciousness | 失神／昏迷 | 失去意識與自主行動 |
| 行動干擾 | confusion | 混亂 | 干擾目標、方向或指令判斷 |
| 行動干擾 | blindness | 失明 | 限制視覺感知及相關判定 |
| 行動干擾 | silence | 沉默 | 封鎖來源指定的語言／聲音技能 |
| 持續傷害 | poison | 中毒 | 毒性持續傷害及來源指定附加效果 |
| 持續傷害 | bleeding | 流血 | 持續失血 |
| 資源轉移 | parasitic_drain | 寄生／生命汲取 | 依來源汲取指定資源 |
| 能力弱化 | weakness | 衰弱 | 降低指定能力、輸出或抗性 |
| 能力弱化 | fatigue | 疲憊 | 降低指定體能或行動表現 |
| 能力弱化 | flammable | 易燃 | 改變火焰效果互動，不自行造成傷害 |
| 複合／衍化 | infection | 感染 | 可依來源傳播或衍生其他狀態 |
| 複合／衍化 | scorch_mark | 焚灼印記 | 可依來源觸發燃燒或其他火焰衍生效果 |
| 能力弱化 | curse | 詛咒 | 來源指定的持續性負面效果 |

## 參考狀態與專案對應

- 麻痺、恐懼、束縛、減速、暈眩、燃燒等已有定義，不重複建立。
- 睡眠、石化、失神分開登錄；不得將三者直接等同暈眩。
- 瘫痪與麻痺可能在語義上重疊，先由 paralysis 承接；若未來要區分，需先明確定義兩者在行動限制上的差異。
- 寄生不等於單純 DOT；它涉及來源與目標間的資源轉移。
- 易燃本身不造成傷害，也不會自動點燃；它只改變來源明確指定的火焰互動。
- 感染、焚灼印記屬複合狀態，衍生鏈必須由技能來源明確列出。
- 中毒、流血、凍傷、燃燒雖同屬持續傷害，但傷害類型、抗性、解除方式及 tick 規則各自獨立。

## 控制狀態與行動限制執行

- 新增共用資料庫函式 `private.ir_assert_character_action_allowed(character_id, action_category)`，統一檢查角色目前所有 active control 效果的 `metadata.blocked_actions`。
- 支援行動分類：`movement`、`attack`、`spellcasting`、`reactions`；`all` 代表封鎖全部上述分類。
- 已接入伺服器端正式入口：角色移動、一般攻擊、反擊、玩家主動防禦反應、施放法術。
- 冰霜新星的 `blocked_actions=["movement"]` 因此只會限制移動，不會封鎖攻擊、施法或反應；完全凍結的 `["all"]` 則會封鎖上述四種行動。
- 此 helper 只統一執行已存在控制效果的封鎖欄位，不會自行推定睡眠、石化、失神等新狀態的 blocked_actions；新狀態仍需來源技能提供完整 runtime 並由對應套用流程建立 effect row。
- 已以 transaction rollback 測試：移動封鎖會被拒絕；同一效果未封鎖的攻擊分類仍可通過。五種正式入口已確認改為呼叫共用 gate；尚未進行雙帳號瀏覽器端到端測試。

## 執行器現況與限制

目前共用效果元件執行器只接受已完成來源規格、具有標準 runtime，且 resolver 已註冊的效果。現有週期執行器支援一般非元素 DOT 與 HOT；不能因此推定已支援毒、火、冰、流血等元素／物理傷害的完整抗性流程。控制類效果亦尚未由通用 effect component executor 完整支援。

本次新增的 15 個狀態僅完成 definition registry 登錄及必要參數／禁止解讀規則，沒有開啟 execution_allowed，也沒有宣稱實際戰鬥流程已完成。每個狀態都必須由來源技能填完 required_parameters，並有相符 resolver 與測試後，才可逐項開放。

## 已盤點的技能規格待補項目

| 技能 ID | 技能 | 已有來源內容 | 尚缺內容 |
|---|---|---|---|
| SPELL-ICE-001 | 寒冰箭 | 命中後減速；來源已有 1 回合與移動速度倍率 0.8 | 減速套用時點、倍率影響移動距離或 AP 成本、冰抗互動 |
| SPELL-ICE-002 | 冰霜新星 | 12m 範圍；CON 抵抗失敗後只封鎖移動；受傷後重抵抗；最長 1 回合 | CON 抵抗公式／DC、冰抗與免疫、疊加政策 |
| SPELL-ICE-007 | 零度扼殺 | 每回合寒冰傷害 5、最多 3 回合、每回合 CON 重抵抗；抵抗失敗增加 1 層冰封累積，達 3 層施加完全凍結；火焰法術可提前解除 | 火焰法術解除冰封累積的範圍、CON 抵抗公式／DC |

零度扼殺已完成冰封累積規則裁定：每次 CON 抵抗失敗增加 1 層，累積達 3 層施加 `freezing` 完全凍結；抵抗成功當回合不增加累積。火焰法術解除累積的範圍及 CON 抵抗公式／DC 仍未確認，因此 SPELL-ICE-007 維持 `needs_specification`、`execution_allowed=false`。其他技能仍不得因部分數值已知而跳過必要欄位或開放執行。

## 參考來源

- 賽爾號手游 WIKI「異常狀態」：https://wiki.biligame.com/seerm/异常状态
- 賽爾號 WIKI「對戰機制」：https://wiki.biligame.com/seer/对战机制
- PVE 機制整理：https://jiangshibiao.github.io/Summary-of-Game-Mechanism-in-Seer/index.html


## 共用累積狀態儲存（2026-12-02）

- 新增私有資料表 `private.character_effect_accumulations`，以角色、來源施法紀錄與 accumulation key 唯一識別一次累積狀態。
- 欄位保存目前層數、門檻、狀態（active／triggered／cleared／expired）、來源技能與時間戳；可供不同技能重用，不把冰封規則寫死在資料表。
- 新增受信任函式 `private.ir_add_effect_accumulation_stack_trusted(...)`：驗證 GM 身分、本場戰鬥、成功施法、來源技能與有效參戰目標；使用 row lock 保護併發疊加，層數不超過門檻，達門檻時只回報一次 `triggered_now=true`。
- 資料表啟用 RLS，並撤銷 public／anon／authenticated 的直接表權限；helper 不授權給客戶端角色執行，只供後續受信任的伺服器端 resolver 呼叫。三個外鍵欄位均已建立索引。
- 本 helper 只負責累積狀態儲存與門檻轉換訊號，不會自行施加凍結、清除累積或套用任何傷害。呼叫端必須在同一交易中處理 `triggered_now`，才能避免「達門檻但效果未套用」的半完成狀態。
- 驗證結果：資料表已建立、RLS 已啟用、目前資料列為 0；authenticated 無 SELECT 權限，authenticated／anon 均無 helper EXECUTE 權限。由於目前沒有進行中的戰鬥及可用的成功施法紀錄，尚未完成真實遭遇中的疊加／門檻觸發整合測試。
- 尚未接入 `resist_character_control`；因此零度扼殺目前仍不會在實戰中自動累積或於 3 層施加完全凍結。SPELL-ICE-007 仍維持 `needs_specification`。


## 目前控制抵抗與到期流程的整合缺口（2026-12-02 追加盤點）

- `private.ir_apply_control_effect_trusted` 目前在來源規格通過 execution gate 後，會於首次抵抗失敗時直接建立控制效果；其流程沒有讀取 `ice_seal_accumulation` 或共用累積表。
- `private.resist_character_control` 目前只會執行單次 CON 等屬性抵抗、更新抵抗歷史與剩餘回合，並依成功／到期取消或結束效果；尚未呼叫累積 helper。
- `private.ir_tick_encounter_effects_trusted` 目前只處理已註冊的 dot／hot runtime，並不會自動處理控制效果到期或 post-expiry 狀態轉換。
- `private.tick_character_effect` 的目前實作亦只對 dot／hot 執行 HP 結算，並更新剩餘回合與狀態；沒有建立衍化效果的步驟。
- 因此，僅新增累積表和 helper 不足以讓零度扼殺運作。後續必須在同一個受信任交易流程中：記錄每次抵抗失敗的累積、在第 3 層建立完全凍結、並確保不會在第 1 層就提前套用完全凍結。
- 完全凍結到期轉化也必須從來源技能規格讀取 `post_expiry_effect_key` 及 `post_expiry_effect_params`，並確認參數完整後才建立衍化效果；若缺值或沒有 resolver，必須保持 fail-closed。
- 上述是程式碼盤點結果，尚未修改現有抵抗／tick 函式；不會把「資料表已建立」誤報為「戰鬥功能已接通」。


## 累積門檻技能的 fail-closed 防繞過保護（2026-12-02）

- 已在正式資料庫的 `private.ir_apply_control_effect_trusted` 加入防護：若來源技能 mechanics 含 `ice_seal_rule`，或任一 effect component 含 `ice_seal_accumulation`，一般直接套用控制效果入口會拒絕執行，避免首次抵抗失敗就跳過累積門檻建立完全凍結。
- 已在 `private.resist_character_control` 加入對應防護：來源技能屬於累積門檻技能時，一般控制重抵抗入口會拒絕執行，避免未更新累積層數便繼續沿用普通控制流程。
- 線上驗證：兩個函式定義均確認包含防護字串；`SPELL-ICE-007` 仍為 `needs_specification`、`execution_allowed=false)，缺少 `fire_spell_stack_removal_scope` 與 `CON_resistance_formula_and_DC`；累積 helper 仍未授權 authenticated 執行。
- 此變更是防止錯誤路徑繞過門檻的安全保護，不是零度扼殺的完整執行器。尚未完成抵抗失敗時自動累積、第三層自動施加完全凍結、完全凍結到期衍化凍傷，也未完成真實遭遇或瀏覽器端到端測試。
- 可重放 SQL 補丁：`supabase/patches/20261202_fail_closed_accumulation_control_guards.sql`。補丁使用既有函式定義的明確錨點；若未找到錨點會中止，不會靜默覆寫不相符的函式版本。


## 共用累積規格解析器（2026-12-02）

- 新增唯讀函式 `private.ir_extract_accumulation_contract(jsonb)`，將來源技能 mechanics 中的累積規則正規化為統一契約：累積 key、門檻、失敗增加層數、門檻效果、抵抗屬性與抵抗 runtime。
- 支援通用 `accumulation_rule`／元件 `accumulation` 欄位，同時相容目前已登錄的 `ice_seal_rule`／`ice_seal_accumulation` 格式，避免把冰封邏輯寫死於後續執行器。
- 此函式不接受 client 傳入的層數、門檻、骰值或效果參數；只解析技能來源資料。函式為 immutable、security invoker、固定空 search_path，並撤銷 public／anon／authenticated EXECUTE。
- 已對固定 JSON fixture 執行驗證，並直接解析線上 SPELL-ICE-007 mechanics。回傳值正確包含 `ice_seal`、門檻 3、失敗增加 1 層、門檻效果 `freezing`。
- 解析器同時回報缺少的 runtime 欄位；目前實際結果為缺少 `resistance_dc` 與 `resistance_formula)，因此 `ready_for_execution=false`。這與技能目前缺少 CON 抵抗公式／DC 的裁定一致。
- 此次完成的是規格正規化與 fail-closed 驗證層，不是實戰累積 resolver；尚未自動擲骰、更新累積表、建立完全凍結或處理凍傷衍化。SPELL-ICE-007 的 `needs_specification`／`execution_allowed=false` 不變。
- SQL 補丁：`supabase/patches/20261202_add_generic_accumulation_contract_extractor.sql`。


## 累積執行契約驗證器（2026-12-02）

- 新增唯讀函式 `private.ir_validate_accumulation_execution_contract(uuid)`，供後續受信任抵抗／累積 resolver 在任何骰值或狀態寫入前檢查來源規格。
- 驗證來源技能必須是已 implemented 的法術規格、`execution_allowed=true)、`missing_fields=[])，並要求共用累積契約完整。
- 同時依照門檻效果的 `effect_key` 查找對應元件與共用 effect definition，檢查元件缺漏欄位、runtime 物件及 definition 的所有 required_parameters。
- 回傳明確的 `blockers` 清單；驗證器不擲骰、不更新累積、不建立效果，也不接受 client 提供的抵抗結果或參數。
- 函式為 `STABLE SECURITY INVOKER`、固定空 `search_path`，並撤銷 public／anon／authenticated EXECUTE；它不是可由客戶端呼叫的戰鬥 API。
- 線上驗證 SPELL-ICE-007 正確 fail-closed，阻擋項目包括：技能尚未 implemented、execution gate 關閉、來源 missing_fields、CON 抵抗 DC／公式缺失、門檻效果元件缺漏，以及 freezing runtime 未提供。
- 權限驗證：`authenticated_can_execute=false`、`anon_can_execute=false`；函式 `prosecdef=false`。
- 本次尚未實作 server-side resistance resolver、未擲骰、未累積層數、未套用 freezing，也未改變 SPELL-ICE-007 的 `needs_specification`／`execution_allowed=false`。下一步需先補齊來源技能及完全凍結 runtime，再實作同一交易中的抵抗、累積與門檻效果套用。
- SQL 補丁：`supabase/patches/20261202_add_accumulation_execution_contract_validator.sql`。


## 元素交互規則與通用到期衍化契約（2026-12-02）

### 元素交互登錄

元素交互採資料驅動設計；效果範圍、數值、傷害、抵抗與目標選取仍由施放技能的來源規格提供。以下為已確認的規則方向：

| 交互 key | 來源元素 → 目標元素 | 規則 | 狀態 |
|---|---|---|---|
| fire_clears_ice_seal | 火 → 冰封累積 | B 級（含 B-/B/B+）以上火焰法術清除全部冰封累積；低於 B 級清除 1 層 | 規則已登錄；尚無受信任執行器 |
| water_clears_fire_effects | 水 → 火焰效果 | 水元素可清除火焰效果；實際作用範圍由水技能規格指定 | 待補技能作用範圍及執行器 |
| ice_freezes_water | 冰 → 水 | 冰元素可使水凍結；是否形成冰面、移動危險或限制移動由技能／場景規格決定 | 待補水域／地形模型及執行器 |
| lightning_conducts_through_water | 雷 → 水 | 雷元素可沿水域導電傳播；傳播路徑、範圍、目標數、傷害與抵抗由來源技能指定 | 待補導電路徑模型及執行器 |

B 級門檻以階級本體判斷，階級 +/- 修飾不改變本體級別；因此 B-、B、B+ 均屬 B 級。低於 B 級的法術只移除一層冰封累積。此規則不代表火焰法術會自動移除完全凍結效果；目前明確裁定的目標是冰封累積。

水清火目前登錄的候選效果包括 burning、scorch_mark、fire_zone，但水技能必須明確指定可清除的效果與範圍；不能因為「水元素」標籤便無條件清除所有火焰效果。冰凍水與雷電導水亦同：不自動推定整片水域皆凍結或所有水中目標皆受雷擊。

### 資料庫登錄與安全狀態

- 新增 private.elemental_interaction_rules，以 interaction key 保存元素來源／目標、交互類型、mechanics、缺漏欄位及執行狀態。
- 四條交互規則已寫入資料庫；目前全部 execution_allowed=false。火清冰封累積規則標記為 specified，但仍缺少受信任元素交互執行器、法術階級驗證及交易式累積清除。
- 該表位於 private schema，啟用 RLS，並撤銷 public／anon／authenticated 直接存取權限。

### 通用到期衍化驗證器

- 新增唯讀函式 private.ir_validate_post_expiry_contract(uuid,text)。
- 驗證來源技能是否已 implemented、execution_allowed 是否開啟、來源 missing_fields 是否清空、到期效果元件是否完整，以及 runtime 是否提供 post_expiry_effect_key、post_expiry_parameters。
- 驗證器會依衍生效果 definition 的 required_parameters 檢查衍生參數是否齊全。
- 函式為 STABLE、SECURITY INVOKER、固定空 search_path，撤銷 public／anon／authenticated EXECUTE；不會更新效果、不會自動建立衍生效果。
- 以 SPELL-ICE-007 的 freezing 元件測試，正確回報來源尚未 implemented、execution gate 關閉、來源缺漏欄位及到期元件缺漏，ready_for_execution=false。
- 目前 tick／expiry 流程尚未接入此驗證器，也尚未建立 freezing 到期後的 frostbite；此輪完成的是規格登錄與唯讀驗證，不是到期衍化執行器。

SQL 補丁：supabase/patches/20261202_add_elemental_interaction_registry_and_expiry_validator.sql。


## 自然到期衍化佇列（2026-12-02）

- 新增私有表 `private.character_effect_derivation_queue`，保存來源效果、來源技能、來源 effect key、目標衍生效果與參數、佇列狀態及阻擋原因。
- 新增 `private.ir_capture_natural_control_expiry()` 觸發函式，掛接 `public.character_effects` 的 active → expired 狀態轉換。
- 只有 control 效果、具有來源技能與 effect key，且最後一次重抵抗明確失敗並使剩餘回合歸零時，才會建立衍化佇列項目。
- 抵抗成功導致的 cancelled 不會進入佇列；一般淨化／取消亦不會進入。其他未帶有明確失敗重抵抗紀錄的 expired 更新會被忽略，採 fail-closed。
- 觸發器在原本 UPDATE 的同一交易中寫入佇列；唯一約束 source_effect_id 避免同一來源效果重複排程。
- 佇列只記錄待處理／阻擋狀態，不會直接建立 frostbite 或其他效果。只有到期契約驗證成功才標記 pending；缺規格則標記 blocked 並保留 blockers。
- 線上驗證：觸發器存在且只有一個；佇列表 RLS 已啟用；authenticated 無 SELECT 權限；觸發函式無 authenticated EXECUTE 權限；目前佇列為 0 筆。
- SPELL-ICE-007 的 freezing 到期契約仍正確 blocked：來源尚未 implemented、execution gate 關閉、來源缺漏欄位、到期元件不完整。這是預期結果，不會因此建立凍傷。
- 尚未完成實際 active encounter 的觸發器整合測試；尚未實作佇列 worker／衍生效果套用器，因此不能宣稱完全凍結到期後已自動施加凍傷。

SQL 補丁：`supabase/patches/20261202_capture_natural_control_expiry.sql`。


## 衍化佇列 Worker 開發前置盤點（2026-12-02）

本輪先檢查 `public.character_effects` schema、既有控制效果建立流程及 DOT tick resolver；尚未建立 worker，也未修改正式戰鬥函式。

### 已確認的資料契約

- `character_effects` 已具備衍生效果可用的欄位：`effect_key`、`source_effect_spec_id`、`source_cast_log_id`、`source_character_id`、`source_instance_id`、`amount`、`remaining_rounds`、`stack_count`、`stack_policy`、`tick_timing`、`next_tick_round`、`metadata` 等。
- 現有控制效果建立流程會從來源技能元件讀取 runtime，檢查 definition.required_parameters，並將來源 runtime snapshot 與抵抗資料寫入效果列；不能以 client 傳入值取代來源技能規格。
- 現有 encounter DOT/HOT tick resolver 會重新驗證來源技能必須為 implemented、execution_allowed=true、missing_fields 清空，並核對元件 runtime、amount、tick_timing、effect_type 與 definition.required_parameters。
- 目前 DOT resolver 僅接受 `generic_non_elemental_dot_v1` 且 damage_type 必須為 `non_elemental`；不能直接把 frostbite 的 cold damage 填入既有一般 DOT 路徑。

### 線上資料盤點

- `combat_effect_specs` 共 137 筆；目前 `implementation_status='implemented'` 為 0 筆。
- 目前沒有任何技能元件以 `effect_key='frostbite'` 登錄；有 1 個 `freezing` 元件。
- 目前 active control effects 為 0 筆；衍化佇列 pending 為 0 筆、blocked 為 0 筆。
- `frostbite` definition 的 required_parameters 為：`damage_per_tick_or_formula`、`tick_timing`、`duration_or_max_ticks`、`movement_speed_penalty_or_formula`、`stack_policy`、`cold_resistance_interaction`、`cleanse_conditions`、`source_skill_id`。

### Worker 尚不可安全實作的原因

1. SPELL-ICE-007 仍為 `needs_specification`，且 `execution_allowed=false`；目前缺少 CON 抵抗公式／DC 與火焰法術清除冰封累積的範圍。
2. 該技能目前沒有完整的 `freezing.runtime`，也沒有 `post_expiry_effect_key='frostbite'` 及完整的 `post_expiry_parameters`。
3. frostbite 尚未有來源技能元件，也沒有提供完整 required parameters 所需的傷害、持續、減速、疊加、寒冷抗性及解除資料。
4. 現有 DOT resolver 不支援 cold damage；在未建立並驗證寒冷傷害 resolver／抗性互動前，直接建立 frostbite row 會造成效果存在但無法依契約結算的狀態。
5. 因此目前不建立可執行的 queue worker，不放寬 execution gate，也不為 SPELL-ICE-007 填入推測數值。後續應先完成來源技能規格、寒冷傷害 resolver 契約與測試，再實作同一交易內的衍生效果建立及 queue applied 更新。

本輪僅完成 schema／resolver 盤點與文件更新；沒有修改資料庫 schema、沒有新增執行器、沒有建立 frostbite，也沒有進行實戰 encounter 或瀏覽器 E2E 測試。


## 元素傷害與角色抗性模型盤點（2026-12-02）

本輪檢查角色資料結構、一般傷害結算函式及既有 DOT tick；僅盤點與文件更新，沒有改動角色資料或戰鬥結算函式。

### 角色資料現況

- `characters.character_data` 使用 JSONB 儲存角色資料。
- 目前角色屬性鍵包含 STR、DEX、CON、INT、WIS、CHA、LUK、WIL；衍生數值包含 HP／MP、目前值、最大值、死亡與失能狀態。
- 目前資料列數為 2；兩筆角色都有 CON 與 WIL。
- 目前沒有角色資料列使用 `resistances` 或 `elemental_resistances` 欄位。
- `character_effects` 雖有 `resistance_attribute` 與 `resistance_dc`，但這是控制效果的抵抗判定欄位，不是元素傷害抗性。

### 現有傷害結算現況

- `private.resolve_combat_damage` 接受原始傷害與額外護甲減傷，計算裝備護甲、護盾吸收及 HP 實際損失；函式沒有 damage type 參數，也沒有元素抗性計算。
- `private.tick_character_effect` 對 DOT 直接以 effect.amount 扣除 HP，再套用護盾吸收；目前沒有依來源 damage type 查詢抗性。
- 目前 encounter DOT/HOT resolver 的標準 runtime 僅支援 `generic_non_elemental_dot_v1`，且要求 `damage_type='non_elemental'`。因此不能把 cold damage 填入此 resolver 假裝已完成元素傷害。
- 一般護甲、護盾與元素抗性是不同層級；不能在沒有明確規則時把元素抗性併入 armor_reduction。

### 實作前需要的系統決策

目前尚未建立通用元素抗性模型。後續新增欄位／resolver 前，必須先決定並文件化：

1. 抗性資料表示方式：固定數值減傷、百分比、階級／標籤，或允許多種模式並由來源技能指定。
2. 抗性適用範圍：元素傷害類型（火、冰、水、雷等）與物理／非元素傷害是否共用同一資料結構。
3. 抗性計算順序：原始傷害、技能加成、抗性、護甲、護盾及 HP 扣除之間的先後關係。
4. 抗性下限／上限，以及弱點、免疫、吸收或反射是否屬於同一模型或獨立互動。
5. 抗性來源：角色天生種族／被動、裝備、狀態效果、場景環境的加總與優先順序。
6. DOT 是否在每次 tick 重新讀取當前抗性，或在施加時快照；裝備或狀態變動後如何處理。

### 下一步技術方向

- 先定義與驗證通用 damage profile，明確區分 `non_elemental`、`physical` 與元素 damage type；不把 damage type 交由客戶端任意指定。
- 再設計共用傷害計算核心，讓直接傷害與 DOT 共用同一套抗性／護甲／護盾順序，並保留現有 damage event 與受傷後抵抗規則。
- 元素抗性模型與計算順序尚未裁定前，不新增推測的角色抗性 JSON、不修改既有傷害公式，也不開放 frostbite 執行。
- 本輪未修改資料庫 schema、角色 JSON、戰鬥函式或技能規格；未進行實戰傷害測試及瀏覽器 E2E。
