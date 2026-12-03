# 戰鬥戰技／法術選單

更新日期：2026-12-02

## 使用方式

在戰鬥頁面的「目前回合攻擊判定」（GM）或「直接發動攻擊」（玩家）區塊：

1. 點「選擇戰技」展開目前行動角色已學會、仍有效且已發布的戰技。
2. 點選一項戰技，選取名稱會顯示在按鈕旁。一般攻擊不選戰技即可。
3. 點「擲骰並結算攻擊」發動攻擊；伺服器仍會重新驗證角色是否擁有戰技、戰技是否發布，以及屬性相容性。
4. 點「選擇法術」展開目前角色已學會且已發布的法術，選取後再按「施放選定法術（2 AP）」。
5. 施法時由伺服器驗證學習紀錄、法術發布狀態、固定 MP 消耗、MP 餘額、角色行動限制、回合及 AP，並建立正式施法紀錄。
6. 直接傷害／範圍傷害法術會進入待結算法術傷害區塊；其他法術依現有 GM 法術效果審核流程處理。

## 權限與資源

- 玩家角色：使用 `cast_character_spell`，只能由角色持有者施放。
- GM 管理 NPC：使用 `cast_npc_combat_spell`，僅允許此場戰鬥 GM 或管理員對 ownerless、`is_npc=true` 的有效參戰 NPC 施法。
- GM 不會透過 NPC RPC 代替其他玩家施放玩家角色法術。
- 預設施法消耗 2 AP；MP 成本從正式法術資料讀取。
- MP 成本待核對或非固定數值的法術會在清單中標示為暫不可自動施放。
- 展開選單與選取法術不會消耗 AP／MP；只有按下施放並經伺服器成功驗證後才扣除。

## 後端 RPC

- `public.cast_character_spell(uuid,text,integer)`
- `public.cast_npc_combat_spell(uuid,uuid,text,integer)`

NPC RPC 使用 SECURITY DEFINER，但只允許 authenticated 呼叫，且函式內再次驗證登入者、GM 權限、戰鬥狀態、NPC 身分、參戰資格、目前回合、控制狀態、已學法術與資源。函式固定空 search_path。

## 驗證狀態

- 前端 module JavaScript 語法解析：通過。
- NPC 施法 RPC ACL：anon 無 EXECUTE、authenticated 有 EXECUTE。
- GM 讀取參戰角色法術的 RLS policy：已部署。
- 私有 NPC 施法函式：SECURITY DEFINER、固定空 search_path。
- Supabase advisors：目前可見警告包含既有 RLS／索引／密碼保護設定；未確認這些警告由本次改動引起。
- 尚未進行登入瀏覽器端 E2E 施法測試；目前沒有可用測試 NPC／active encounter，因此未實際扣除任何角色 MP 或 AP。

## 反擊戰技選單（2026-12-02）

- GM 與玩家的「取得反擊機會」區塊，已統一改為按鈕式戰技選單。
- 點「選擇反擊戰技」展開該反擊角色已學會、有效且已發布的戰技；點選後顯示戰技名稱與熟練度。
- 不選擇戰技時維持一般反擊。
- 前端使用隱藏欄位傳送所選 technique ID；既有 `resolve_combat_counter_attack_trusted` RPC 不變，仍由伺服器重新驗證戰技、熟練度、武器、目標防禦及 AP。
- 反擊仍固定消耗 1 AP；此 UI 調整不更動既有戰技熟練度規則。
- 前端 module JavaScript 語法解析：通過；尚未使用真實 GM／玩家帳號完成瀏覽器端反擊 E2E 測試。

## 命中後傷害戰技選單（2026-12-02）

- GM 在「待結算命中傷害」區塊選擇傷害戰技時，已改為按鈕式清單，不再使用原生下拉選單。
- 清單只列出該次攻擊角色已學會、且正式戰技資料具有傷害骰式的戰技；顯示名稱、骰式與 MP 資訊。
- 未選戰技時維持「一般攻擊／GM 特殊裁定」；選擇後才會呼叫既有 `resolve_combat_technique_damage`。
- 武器傷害與一般 GM 自訂傷害路徑維持原狀；選擇戰技與武器同時存在時，仍由前端阻止並要求擇一。
- 前端 module JavaScript 語法解析：通過；尚未以真實遭遇戰資料完成傷害結算 E2E 測試。

## 戰鬥 HUD 顯示正式狀態效果（2026-12-02）

- 玩家戰鬥狀態卡與 GM 戰鬥 HUD 現在直接讀取 `public.character_effects` 中 `status='active'` 的資料，不再只依賴 `characters.character_data.active_effects/status_effects` 敘事欄位。
- 顯示狀態名稱、效果類型、剩餘回合；護盾顯示剩餘量，DoT／HoT 顯示每次結算數值，多層效果顯示層數，控制效果顯示抵抗屬性與 DC。
- 若正式狀態資料為空，仍會顯示舊角色敘事欄位作為標示為「角色敘事資料」的備援，不會將敘事內容誤認為正式狀態效果。
- 玩家查詢僅針對本人擁有的角色 ID；GM 查詢僅針對目前戰鬥參戰角色 ID，仍受 `character_effects` RLS 控制。
- 即時同步原已訂閱 `character_effects`，此更新沿用現有即時刷新流程。
- JavaScript module 語法解析：通過。
- 正式資料庫目前 `character_effects` 總筆數 0、active 筆數 0；目前進行中遭遇戰 0。因此本次無法進行有實際效果資料的 HUD 顯示驗證，也沒有建立測試狀態或更動角色資料。

## 控制效果的伺服器端行動限制（2026-12-02）

- 共用檢查器：`private.ir_assert_character_action_allowed(character_id, action_category)`。僅接受 `movement`、`attack`、`spellcasting`、`reactions`；會讀取角色所有 active 的 control effects，若 `metadata.blocked_actions` 含指定類別或 `all` 即拒絕行動。
- 已核對正式執行入口：
  - 玩家攻擊申請：檢查 control effect 的 `blocked_actions`。
  - 正式攻擊判定：呼叫共用檢查器的 `attack` 分類；可信攻擊入口會進入此判定流程。
  - 移動：呼叫共用檢查器的 `movement` 分類。
  - 玩家角色施法及 GM NPC 施法：呼叫共用檢查器的 `spellcasting` 分類。
  - 玩家防禦反應：先呼叫共用檢查器的 `reactions` 分類；若選擇 dodge，再額外檢查 `dodge`。GM 直接攻擊判定亦採相同規則。
  - 反擊：可信反擊入口呼叫共用檢查器；舊版反擊結算入口亦直接檢查 `attack` 與 `reactions`。
- 控制效果建立時會驗證 `blocked_actions` 必須為非空陣列，且只接受 `all`、`movement`、`attack`、`spellcasting`、`reactions`、`dodge`。來源規格控制效果由伺服器核對 runtime、抵抗屬性、DC、持續時間及來源施法紀錄。
- 本輪沒有新增第二套行動限制表，也沒有更改現有 RPC；現有伺服器端限制已覆蓋目前正式行動入口。
- 已執行交易回滾測試：對四種單項分類分別確認被封鎖行動會拒絕、不同分類仍允許；另確認 `all` 會封鎖四種分類。測試插入的狀態效果已 rollback，正式資料庫回查測試資料 0 筆、active effects 0 筆。
- 戰鬥 HUD（玩家與 GM）新增控制效果的「限制」標籤，顯示全部行動、移動、攻擊、施法及防禦反應等封鎖內容。
- JavaScript module 語法解析：通過。尚未以真實遭遇戰與瀏覽器帳號完成端到端測試。


## 控制效果專項深化：束縛（技術盤點，2026-12-02）

### 現有來源規則

- 來源：水之鎖（`SPELL-WAT-002`），目前規格版本 2。
- 已明確規則：單體束縛 1 回合；目標以 STR 對抗施法者 INT；成功代表掙脫；束縛期間不能移動或閃避，但仍可攻擊及施法。
- 已記錄條件：目標原本具有潮濕時，該次施放 MP 消耗減少 3（每次施放最多一次），並附加打斷效果；目前「打斷」定義尚未完成。
- 已記錄命中協同效果：若目標因束縛而閃避失敗，友軍命中加成 30%，至目標下一回合結束。
- 目前 `combat_effect_specs.implementation_status='needs_specification'` 且 `mechanics.execution_allowed=false`，不可自動執行。

### 已確認的後端缺口

1. 共用行動限制器 `private.ir_assert_character_action_allowed` 目前只接受 `movement`、`attack`、`spellcasting`、`reactions`，沒有獨立的 `dodge` 分類。
2. 玩家防禦 RPC `private.resolve_combat_player_defense` 先驗證反應類型，再統一檢查 `reactions`。若只把 dodge 加進通用 `reactions`，會錯誤地連帶封鎖格擋及反擊；必須在確認 `p_reaction='dodge'` 後額外檢查 dodge，不能以 reactions 取代。
3. 一般控制效果建立驗證器目前不接受 `dodge`；可信來源控制效果執行器也尚未允許 `bind`，且其執行器明確拒絕尚未支援的控制類型。
4. 目前來源規格缺少：對抗骰與修正公式、施法距離、打斷定義、提前掙脫的嘗試次數，以及束縛重複施加規則。
5. 「STR 對抗施法者 INT」不能直接等同既有的「D20 + 屬性修正 vs DC」公式；在規則核定前不可自行轉換成 DC 或固定骰式。

### 實作順序與安全條件

- 第一步：補齊並核定來源規則欄位；未完成前保持 `needs_specification`、`execution_allowed=false`。
- 第二步：擴充行動限制時，將 `dodge` 作為獨立分類；防禦 RPC 只在 dodge 反應時檢查該分類，格擋與反擊不受束縛的 dodge 限制影響。
- 第三步：在控制效果建立驗證器及可信來源效果執行器同步加入 bind 專用驗證；不得只放寬前端或 metadata。
- 第四步：加入可信的提前掙脫流程，必須綁定來源施法紀錄、遭遇戰、有效參戰角色、回合與目標本人／GM 權限，並避免同回合重複結算。
- 第五步：以交易回滾測試驗證「束縛封鎖移動與閃避、仍允許攻擊與施法、格擋與反擊不受影響」，再安排真實帳號瀏覽器 E2E。

### 本次盤點結論

本次僅完成現有資料與 RPC 的唯讀盤點，未修改資料庫、未更改法術規格、未建立測試角色或遭遇戰。水之鎖仍不可自動施放控制效果；不能將 HUD 顯示或現有一般控制效果封鎖機制視為束縛已完成。


## 獨立閃避限制分類（2026-12-02）

- 新增行動分類 `dodge`，與 `reactions` 分開；共用檢查器現在可獨立檢查閃避。
- 一般 GM 建立控制狀態的驗證器與可信來源控制效果 runtime 驗證器均接受 `dodge`，不代表任何尚未核定的束縛來源技能已可執行。
- 玩家防禦 RPC 仍先檢查通用 `reactions` 限制；只有當玩家選擇 `dodge` 時，才額外檢查 `dodge`。因此只封鎖 dodge 的狀態不會連帶封鎖 block 或 counter。
- 其他行動（attack、spellcasting）與 movement 仍由各自分類處理。此變更不會將 dodge 自動映射成所有 reactions。
- 正式資料庫 migration：`add_dodge_as_separate_control_action`。
- GitHub patch：`supabase/patches/20261202_add_dodge_control_action_category.sql`。
- ACL 回查：上述 private functions 均非 anon 可執行；原有 authenticated 權限保持不變；共用 assertion helper 仍不對 anon/authenticated 開放直接執行。
- 已使用既有角色資料進行交易回滾測試：控制狀態封鎖 `movement` 與 `dodge` 時，兩者均被拒絕；`attack`、`spellcasting`、`reactions` 仍可通過。測試交易已 rollback，未留下狀態效果。
- 尚未有 active encounter，因此未能透過真實防禦請求完整測試 dodge、block、counter 三種 RPC 路徑；尚未進行瀏覽器 E2E。
- 水之鎖（`SPELL-WAT-002`）仍是 `needs_specification` 且 `execution_allowed=false`。本次只完成通用底層分類，不啟用束縛，不決定雙方對抗骰公式，也未改動來源法術規格。
- Security Advisor 本次可見項目為既有 private schema RLS 無 policy（INFO）及 Auth 外洩密碼防護停用（WARN）；未見本次新增的權限警告。


## 束縛掙脫解析器設計界線（2026-12-02）

### 為何不能沿用每回合控制抵抗

- 現有 `private.advance_combat_turn` 在整輪推進時，會對 active control effect 呼叫 `private.resist_character_control`。
- `resist_character_control` 是 GM 觸發的伺服器 D20 + 目標屬性修正 vs DC；每回合最多一次，成功即取消效果，失敗則扣減剩餘回合。
- 這種「回合結束自動抵抗」與水之鎖記錄的「STR 對抗施法者 INT、成功代表掙脫」不是同一種規則。直接將 bind 放入一般控制抵抗流程，會錯把主動掙脫變成自動回合判定，且無法保留施法者 INT 作為對抗方參數。
- 因此 bind 必須由專用掙脫解析入口處理；一般 `resist_character_control` 必須拒絕 bind，回合推進也不得對 bind 自動擲抵抗骰。

### 專用解析器的必要驗證

未來的 `resolve_bind_escape`（名稱暫定）應由伺服器權威執行，至少驗證：

1. 登入者是被束縛角色本人，或該場 GM／管理員；不可讓其他玩家代替目標掙脫。
2. 狀態仍為 active、effect_type 為 control、effect_key 為 bind，且來源規格、來源施法紀錄與來源角色一致。
3. 來源施法紀錄屬於同一場仍 active 的 encounter；施法者與目標仍是有效參戰角色。
4. 目標未死亡／失能，且符合正式回合及行動點規則；同一回合不得重複利用 RPC 重擲。
5. 施法者 INT 必須從來源角色的正式角色資料讀取，目標 STR 必須從目標正式角色資料讀取；不得接受前端傳入屬性值、骰值或成功結果。
6. 成功掙脫時，只解除該次來源綁定的 bind effect；不得誤解除其他來源的束縛或控制效果。
7. 解析結果、骰值、雙方屬性快照、來源施法紀錄、回合、消耗資源與解除原因應寫入正式戰鬥紀錄，並以資料列鎖避免併發重擲。

### 尚待核定、不可自行補值

- 對抗骰：雙方是否各擲 D20、是否採固定骰式，或採其他對抗判定。
- 屬性修正：STR／INT 是否使用既有 `floor((attribute-10)/2)`，以及是否另有技能／情境修正。
- 掙脫時機：目標每回合可嘗試一次、每次行動可嘗試，或僅有一次初始對抗。
- 行動成本：掙脫是否消耗 AP，以及消耗多少。
- 失敗後果：是否僅維持束縛，或另有其他代價。
- 持續時間：原規格寫 1 回合；需明確界定從施法成功時計算，還是到目標回合結束。
- 打斷：潮濕目標觸發的 interrupt 究竟打斷何種行動、是否消耗對方 AP，以及觸發時點。
- 重複施加：同一目標已有 bind 時，刷新、拒絕、替換或疊加何者適用。

### 實作狀態

本節是後端設計契約，不是已部署功能。尚未新增掙脫 RPC、尚未變更自動抵抗流程、尚未更改水之鎖規格；`SPELL-WAT-002` 仍保持 `needs_specification` 與 `execution_allowed=false`。在上述規則核定前，不可對玩家開放掙脫按鈕或啟用 bind。


## 回合推進與束縛效果的整合風險（2026-12-02）

### 正式函式盤點結果

- `private.advance_combat_turn(uuid)` 在每輪結束時，會查詢該場遭遇戰所有 active 的角色效果。
- 目前凡是 `effect_type='control'` 的效果，都會直接呼叫 `private.resist_character_control(effect_id, round_number, server_d20)`；沒有依 `effect_key` 分流。
- `private.resist_character_control` 會讀取效果 metadata 的 `resistance_dc`、`resistance_attribute`，執行 D20 + 目標屬性修正 vs DC，成功便取消效果，失敗便扣減剩餘回合。
- 這表示若未來只把 bind 寫入 `character_effects`，卻沒有調整回合推進，系統就會錯誤地將 bind 當成每輪自動抵抗效果。若其 metadata 沒有一般抵抗所需欄位，回合推進還可能因無效／空值判定而中斷。

### 必須同步修改的流程

1. `advance_combat_turn` 必須按 effect_key 或正式效果合約分流，不能再把所有 control 效果視為同一種抵抗模式。
2. bind 應走專用生命週期處理：主動掙脫由專用解析器處理；自然到期由回合推進處理；不得呼叫一般自動抵抗函式。
3. `resist_character_control` 應明確拒絕 bind，作為第二道防線，避免其他呼叫端誤用。
4. 自然到期的回合邊界必須與法術持續時間定義一致，不能自行假設施法當下、施法者回合結束或目標回合結束哪一個才是到期點。
5. 回合推進與掙脫 RPC 必須鎖定同一遭遇戰及效果資料列，避免同時發生時重複扣回合、重複解除或多次擲骰。

### 實作狀態

本次已完成正式資料庫函式唯讀檢查，未修改資料庫。尚未加入 bind 分流、自然到期或拒絕一般抵抗的程式碼，因為 1 回合的起訖定義與掙脫嘗試時機尚未核定。水之鎖仍維持 `needs_specification`、`execution_allowed=false`。


## 水之鎖持續時間與 AP 成本盤點（2026-12-02）

### 正式回合語義

- `advance_combat_turn` 只有在目前回合索引之後找不到下一名有效參戰角色時，才會將 `round_number` 加 1，並統一處理該遭遇戰的 active effects。
- 也就是說，現有的 `remaining_rounds`／`last_tick_round` 是以「整場遭遇戰輪次」推進，不是以「目標角色自己的回合」推進。
- 整輪結束時，效果處理發生在下一輪第一名角色取得回合及 AP 重置之前。
- 因此，若水之鎖在第 R 輪施放並設定 1 輪，現有輪次 tick 可能在 R 輪結束、R+1 輪第一名角色開始前就處理它；目標不一定能完整取得一次被束縛狀態下的行動回合。
- 若設計意圖是「持續至目標下一回合結束」，不能只使用現有的 `remaining_rounds=1`；必須記錄施放時輪次、目標 turn_order，以及目標回合是否已完整結束，並在目標回合結束邊界自然到期。

### AP 成本現況

- 正式玩家法術施放預設 2 AP；伺服器會驗證目前回合與 AP 餘額，成功後才扣除。
- 玩家主動防禦（dodge／block／counter）目前各消耗 1 AP。
- 現有一般控制抵抗由 GM 在整輪推進時觸發，不會扣除目標 AP；但這不是水之鎖所需的主動掙脫規則，不能據此推定掙脫免費。
- 因此，若水之鎖採主動掙脫，是否扣 AP、扣多少，仍是必須由遊戲規則決定的項目。

### 建議規則草案（尚未核准，不得部署）

為了讓「束縛一回合」具備可預期的玩家體驗，建議把持續時間定義為：

1. 施法成功後立即生效。
2. 目標仍可在自己的回合攻擊及施法，但不能移動或使用 dodge。
3. 效果持續到目標下一次完整行動回合結束時自然到期；若目標在該回合開始前已成功掙脫，則提前解除。
4. 自然到期不擲抵抗骰，也不扣 AP。
5. 掙脫可考慮每個目標回合一次、消耗 1 AP；失敗則維持束縛。這是建議值，不是既定規則。
6. 對抗骰、屬性修正、潮濕打斷與重複施加規則仍須另行核定。

### 實作影響

若採上述持續時間，後端需在「目標角色回合結束」的明確流程中處理 bind 到期，而不是在整輪結束時交給一般 effect tick。現有 `advance_combat_turn` 需能辨識即將結束的角色，並在切換到下一位角色前完成該角色回合結束事件；掙脫解析器與自然到期流程需鎖定同一 encounter、participant 與 effect row，避免競態。

本次僅盤點既有函式與 AP 行為，未修改資料庫、未改變任何正式法術規則，也未啟用水之鎖。來源規格仍為 `needs_specification`、`execution_allowed=false`。


## STR 對抗施法者 INT：判定公式提案（待規則核准，2026-12-02）

### 與既有戰鬥判定的相容性

- 現有攻擊與主動防禦採雙方各自伺服器 D20，分別加上 `floor((屬性值-10)/2)` 與伺服器計算的其他加值，再比較總值。
- 一般屬性檢定則採 `1d20 + 屬性修正 + 情境修正` 對固定 DC。
- 水之鎖明確描述「目標 STR 對抗施法者 INT」，語意更接近雙方對抗，而不是目標對固定 DC。因此較一致的作法是採雙方各擲一次的 opposed check；但這仍屬規則提案，並非已核定規則。

### 建議採用的最小公式

```text
目標掙脫總值 = 目標伺服器 D20 + floor((目標 STR - 10) / 2)
施法者束縛總值 = 施法者伺服器 D20 + floor((施法者 INT - 10) / 2)

若目標掙脫總值 > 施法者束縛總值：掙脫成功
若目標掙脫總值 <= 施法者束縛總值：掙脫失敗（平手由施法者勝）
```

### 為何建議平手由施法者勝

- 水之鎖的既有敘述是「束縛」效果；平手視為維持現狀，避免在雙方能力完全相等時讓束縛自動解除。
- 不額外加入自然 20／自然 1 特殊規則，避免在尚無此技能專屬規則時改變一般戰鬥機率。
- 初版不加入技能熟練度或情境修正，因目前沒有指定相關技能，也沒有可信的場景修正資料來源；若未來要加入，應由 GM 透過受信任的規則欄位提供，而不是接受前端任意加值。

### 實作前仍需核准的規則

1. 是否同意雙方各擲一次伺服器 D20，並套用既有屬性修正公式。
2. 是否同意「目標總值必須嚴格大於施法者總值」才算掙脫成功（平手施法者勝）。
3. 是否同意初版不套用技能熟練度、裝備加值及情境修正。
4. 是否同意每個目標回合最多一次、消耗 1 AP，失敗只維持束縛。
5. 是否同意束縛持續到目標下一次完整行動回合結束。

此公式提案尚未寫入 `combat_effect_specs`，也未建立或部署任何掙脫 RPC。正式法術仍維持 `needs_specification` 與 `execution_allowed=false`。


## 水之鎖回合邊界：施放時點與到期目標（2026-12-02）

### 重要實作更正

檢視 `private.advance_combat_turn(uuid)` 完整定義後，確認它每次由 GM 推進回合時，都能取得推進前的 `combat_encounters.active_turn_index`。因此系統其實有明確的「目前角色回合結束」入口；先前將束縛到期機制描述成只能掛在整輪結束，是不完整的。正確作法應是在推進函式選出下一位角色之前，處理目前角色的回合結束事件。

### 一回合束縛的目標定位

只用 `round_number` 不足以描述「目標下一次完整行動回合結束」，因為施法者可能在目標本輪行動前或行動後施放：

- 若施法當下目標的 `turn_order` 大於目前 `active_turn_index`，目標本輪尚未行動；可將本輪目標回合標記為到期邊界。
- 若目標的 `turn_order` 小於目前 `active_turn_index`，目標本輪已行動；到期邊界應是下一輪目標回合。
- 若目標就是目前施法者的回合（自我施法或同角色效果），必須明確定義是否允許及到期如何計算，不應套用一般比較規則。

### 建議的最小快照欄位（待實作）

水之鎖效果建立時，在 effect metadata 中保存伺服器推導的：
- `bind_cast_round`
- `bind_cast_active_turn_index`
- `bind_target_turn_order`
- `bind_expires_after_round`
- `bind_expires_after_turn_order`
- `bind_escape_attempt_round`（用來限制每目標回合一次；若規則採每回合一次）

以上欄位必須由後端從 encounter、participant 與 cast log 取得，不可接受前端自行指定。若未來允許多次掙脫且每回合一次，單用 `bind_escape_attempt_round` 可能不足以處理同一輪內的不同角色回合；屆時應使用目標回合序號或明確的 turn token，而不是只用 round number。

### 推進時的處理順序

1. 鎖定 encounter（現有函式已使用 `FOR UPDATE`）。
2. 讀取推進前的 `active_turn_index`，找出該角色。
3. 鎖定該角色 participant row 與其 active bind effect rows。
4. 若目前角色是 effect 的目標，且 encounter round 與到期快照吻合，將該 effect 正式標記為結束。
5. 再執行原本的下一位角色選擇、整輪 tick、AP 重置與 encounter 更新。
6. 對 bind 的到期處理不得呼叫 `resist_character_control`；也不得觸發第二次掙脫骰。
7. 專用掙脫 RPC 與回合推進必須採一致的鎖定順序（encounter → participant → effect），避免互相競態或死鎖。

### 需要測試的邊界案例

- 施法者先於目標行動：目標本輪回合結束才到期。
- 施法者晚於目標行動：目標下一輪回合結束才到期。
- 目標在到期前成功掙脫：回合推進不應再次結算。
- 同一目標同時存在兩個來源不同的束縛：解除其中一個不能解除另一個。
- 目標死亡、離開參戰名單或遭遇戰結束：不得留下可執行的束縛效果。
- GM 重複推進或兩個請求競爭：同一效果只能結束一次，且 AP 只能扣除一次。

本節是實作設計與風險盤點，並未修改 `advance_combat_turn` 或任何正式資料庫函式。水之鎖仍保持停用。


## 潮濕（wet）狀態與水之鎖條件效果盤點（2026-12-02）

### 正式資料庫查核結果

- `SPELL-WAT-002`（水之鎖）正式法術資料已發布，MP 成本 6；來源規格仍是 `needs_specification`，`execution_allowed=false`。
- `SPELL-WAT-004`（祈雨）正式法術資料已發布，來源敘述為半徑 5 公尺、持續 3 回合，範圍內生物獲得潮濕；其效果規格目前仍是 `needs_specification`，mechanics 尚未定義。
- `SPELL-WAT-010`（驅水）來源規格明確使用 `status_key='wet'`，但同樣標記 `needs_specification`、`execution_allowed=false`；其缺項包括目標距離／行動成本、wet 是否為 character_effects 的正式狀態鍵，以及解除狀態是否需要檢定。
- `SPELL-ICE-004`（結冰）也提及潮濕目標，但其規格仍未完成，並明確將 wet 狀態識別列為缺項。
- `combat_effect_definitions` 目前沒有 `wet` 對應的正式狀態定義；雖然資料列可在 JSON 中引用字串 `wet`，但這不代表系統已有可執行的 canonical wet registry。
- `character_effects` 是正式狀態效果資料表，但其通用欄位本身不會自動定義 `wet` 的狀態語義、來源合併、持續時間或清除規則。
- 唯讀掃描目前沒有找到已部署的函式以 `wet` 作為正式狀態鍵進行新增、查詢、移除或 MP 折扣判斷。不能把法術敘述中的「潮濕」視為後端已支援的狀態。

### 對水之鎖的直接影響

1. 目前不能安全判斷目標是否已潮濕，因此無法在施法前可靠套用 MP -3。
2. 目前不能在水之鎖命中時建立正式 wet 狀態，也不能保證該狀態會在正確時點到期。
3. 目前不能讓驅水可靠地只移除 wet，而不誤刪其他效果。
4. 祈雨與結冰也依賴相同的 wet 語義；若只為水之鎖臨時加入私有 metadata 判斷，會造成三個水系法術各自維護不同狀態來源。
5. 目前水之鎖「已有潮濕時 MP -3」應採施法伺服器端先檢查、再計算實際 MP 成本的方式；前端顯示折扣只能作提示，不能作扣款依據。折扣每次施放最多一次。

### 建議的共用狀態設計（尚未部署）

建議把 wet 建立為正式的來源型狀態效果，而非角色永久布林欄位：

- 使用 `character_effects` 作為唯一正式狀態儲存，不另建第二張平行狀態表。
- `effect_key='wet'`，`effect_type` 使用既有非控制型狀態類別；不得將 wet 當成 control，以免誤觸控制抵抗流程。
- 每個來源分開記錄，至少保留施加來源、遭遇戰／世界實例、建立時間、到期條件與清除原因。
- 同一目標可同時受到不同來源的 wet；來源效果到期或被驅水移除時，僅處理符合選擇規則的來源紀錄。
- 水之鎖、祈雨、結冰與驅水都透過共用狀態 helper 讀寫 wet，避免各法術自行解析 metadata。
- 祈雨的範圍與 3 回合持續時間，必須由其自身來源規格負責更新；不能直接推定水之鎖附加的 wet 也持續 3 回合。
- 水之鎖附加的 wet 持續時間目前沒有明確規則，必須在啟用前補齊；不得直接假設與 bind 同步到期。

### 下一階段需要補齊的規則欄位

- wet 的持續時間及不同來源同時施加時的合併／獨立策略。
- 水之鎖施加的 wet 是否與 bind 同時到期，或有獨立時長。
- 祈雨結束時是否移除由該次祈雨施加的 wet，或讓每個目標各自保留完整狀態時間。
- 驅水是移除一個來源、所有來源，還是由施法者選擇一個來源。
- 驅水是否需要檢定、距離、AP／非戰鬥行動成本。
- 潮濕是否可被免疫、抵抗，或被其他狀態覆蓋。
- 潮濕對火系效果降低 20% 的適用範圍、計算順序及刷新頻率。

### 本次實作狀態

本次完成正式法術資料、效果規格、狀態定義與資料庫函式的唯讀盤點，未新增狀態資料、未修改 RPC、未改變 MP 成本或啟用水之鎖。這項共用 wet 狀態基礎應先於水之鎖、祈雨、結冰及驅水的自動化實作。


## Wet 狀態定義註冊進度（2026-12-02）

### 已完成：canonical registry definition

已在 Supabase 的 `public.combat_effect_definitions` 新增 `effect_key='wet'`：
- 名稱：潮濕
- 分類：`utility`
- 儲存型態預定使用既有 `character_effects.effect_type='utility'`
- 來源策略：`independent_by_source`
- 持續時間：必須由施加來源定義，不提供通用預設
- 未定義完整來源參數時 fail-closed
- 不附帶傷害、行動封鎖、導電或未定義元素弱點等副作用

資料庫已查詢確認該定義存在且欄位符合預期。

### Patch

`supabase/patches/20261202_register_wet_effect_definition.sql`

Commit：`60d4470441b573f92214c4e441d993b58bda8171`

此 patch 使用 `ON CONFLICT DO NOTHING`，並在結尾驗證 canonical definition 存在。它只註冊效果字典，不會建立角色狀態，也不會啟用水系法術。

### 尚未完成

- wet 狀態新增／查詢／來源到期／清除 RPC。
- 對同一角色的多來源 wet 獨立管理。
- 祈雨範圍套用與三回合期限。
- 水之鎖施法時的伺服器端 MP -3 判斷。
- 驅水選擇並移除一個 wet 來源。
- 結冰對 wet 目標的移速／閃避效果。
- 水之鎖專用掙脫、打斷與友軍命中加成。

不得因為 canonical definition 已存在，就將任何來源規格改為 `implemented` 或 `execution_allowed=true`。


## Wet 狀態唯讀 RPC（2026-12-02）

### 已建立

- `public.has_active_wet_status(character_id)`：查詢指定角色是否有至少一筆有效的 `effect_key='wet'`、`effect_type='utility'` 狀態。
- `public.list_active_wet_status_sources(character_id)`：列出每筆有效潮濕來源的 effect ID、來源法術 ID、施法紀錄 ID、來源規格 ID、剩餘回合與建立時間，供後續驅水選擇單一來源。

### 安全設計

- 兩個函式均為 `SECURITY INVOKER`，不繞過 `character_effects` 的既有 RLS。
- 僅允許 authenticated 執行；撤銷 `PUBLIC` 與 `anon` 的 EXECUTE。
- 函式不寫入資料、不替玩家增加或清除狀態。
- 查詢只認定 `effect_key='wet'` 且 `effect_type='utility'`、`status='active'`，避免將水之鎖的 control 狀態誤判為潮濕。

### Patch 與驗證

Patch：`supabase/patches/20261202_add_wet_status_read_api.sql`

Commit：`e9dbfcbbd5eeaf62439c0013cf46a08fff6d97a8`

已在資料庫建立函式，未登入情境的來源清單查詢回傳 0 筆。尚未以真實玩家 JWT 驗證角色擁有者／GM 的正向 RLS 查詢，也沒有建立臨時狀態或測試角色。

Security advisors 本次回報既有項目：6 個 private schema 資料表啟用 RLS 但沒有 policy（符合僅由受控函式存取的既有設計，仍需另行審查），以及 Auth 的 leaked-password protection 尚未啟用；未回報本次新增 RPC 的專屬問題。

### 尚未提供的寫入能力

狀態新增、來源到期、刷新、清除仍未開放。必須等各來源法術明確定義持續時間、範圍、重複施加與移除規則，才能建立受規格約束的寫入入口。


## Wet 狀態生命週期與通用 Tick 相容性盤點（2026-12-02）

### 已確認的既有回合流程

- `private.advance_combat_turn(encounter_id)` 只在回合序列完成、進入新 round 時掃描有效效果。
- `effect_type='control'` 會呼叫 `private.resist_character_control`，因此 Wet 不得使用 control 類型。
- 其他效果類型會呼叫 `private.tick_character_effect`。
- `private.tick_character_effect` 對 dot/hot 執行 HP 結算；對其他類型不執行 HP 變動，但仍會更新 `last_tick_round`、遞減 `remaining_rounds`，並在剩餘回合到 0 時設為 `expired`。
- 該 tick 函式要求登入 GM/管理員，且若狀態帶有 `source_cast_log_id`，來源施法紀錄必須綁定有效遭遇；目標也必須仍是該遭遇的有效參戰者。

### 對 Wet 的結論

1. 戰鬥內、由已成功施法紀錄建立的 Wet utility 狀態，可以沿用既有 round tick 到期機制；不需要另造第二套計時器。
2. Wet 必須保持 `effect_type='utility'`，避免進入控制抵抗流程。
3. Wet 的 `remaining_rounds` 必須來自已核准的來源規格，不能自行給預設值。
4. 祈雨的「降雨區域持續三回合」不等於已定義「個別角色潮濕三回合」；兩者需在規格中明確關聯。
5. 非戰鬥場景沒有可直接沿用的遭遇 round tick；若未來要支援野外／探索狀態，需要獨立的世界時間到期設計，不能把 encounter rounds 當成現實時間。

### 寫入入口安全檢查

- `private.ir_apply_effect_component_trusted` 目前只允許 dot/hot resolver；Wet 不會因為有 canonical definition 就自動進入此入口。
- 一般 `create_character_effect` 可建立多種 effect_type，但不會自動寫入 canonical `effect_key='wet'`，不能拿它當 Wet 專用 API。
- 在四個水／冰來源規格補齊前，不建立通用 Wet 寫入 RPC、不開放前端直接 INSERT，也不修改通用 tick 函式。

### 下一步安全界線

先補齊來源法術的 duration、targeting、refresh、removal 與場景範圍，再新增受來源規格驗證的專用套用／清除入口。這可避免把探索場景、區域降雨與戰鬥個體狀態混成同一種計時語意。


## 祈雨／驅水來源規格補齊（2026-12-02）

本次將既有法術敘述中的明確規則寫入 `combat_effect_specs.mechanics`，沒有啟用任何法術執行器。

### SPELL-WAT-004 祈雨

已結構化記錄：
- 圓形範圍，半徑 5 公尺。
- 降雨持續 3 回合。
- 範圍內生物獲得 `wet`。
- 火系法術效果乘數 0.8，每回合更新一次。
- 可熄滅一般裸露火焰，但不直接驅散法術本體。

仍待定義：
- 個別角色 Wet 的持續時間，以及降雨結束後是否保留。
- Wet 是施法瞬間套用、進入區域時套用，還是週期性套用。
- 重複套用是刷新同一來源，還是新增獨立來源。
- 區域在回合邊界的精確存在時間。
- 火系多段／多元件法術的 -20% 計算方式。
- 區域放置、視線、遮蔽物與有效目標條件。

### SPELL-WAT-010 驅水

已結構化記錄：
- 目標為單一角色。
- 最多移除一個 `wet` 狀態來源。
- 不移除水之鎖、冰凍、泥沼等獨立狀態。
- 非戰鬥時可處理物件表面潮濕；但物件狀態尚無世界狀態資料模型。

仍待定義：
- 施法距離。
- AP 消耗。
- 同一角色有多個 Wet 來源時，選擇哪一個來源移除。
- 物件表面潮濕是否建立獨立於角色狀態的世界狀態系統。
- 移除是否需要判定。

### 執行狀態

兩個來源目前均維持 `implementation_status='needs_specification'`、`execution_allowed=false`。這次只補來源規格資料，沒有建立 Wet 寫入／清除 API，也沒有更動戰鬥回合結算。


## Wet 來源規格唯讀驗證器（2026-12-02）

### 已建立

- 私有函式：`private.ir_validate_wet_source_contract(text)`。
- 函式依來源 ID 讀取 `combat_effect_specs`，並確認 canonical `wet` 定義存在且分類為 `utility`。
- 回傳來源名稱、effect key、implementation status、missing_fields、execution_allowed、不可執行原因與 `can_execute`。
- `can_execute` 只有在 Wet 定義有效、缺項清單為空、來源狀態為 `ready`，且來源明確設定 `execution_allowed=true` 時才可能為 true。
- 查無來源時回傳 `source_spec_not_found`，並保持 `can_execute=false`。

### 權限與副作用

- 函式為 `STABLE SECURITY INVOKER`，固定空 `search_path`。
- 已撤銷 `PUBLIC`、`anon`、`authenticated` 的直接 EXECUTE；作為內部驗證 helper，不是公開 API。
- 函式只讀取規格與效果定義，不寫入角色狀態、不變更法術規格、不呼叫施法或效果套用流程。

### 驗證結果

已對水之鎖、祈雨、驅水、結冰及不存在的來源 ID 執行查詢：
- 四個正式來源均回傳 `valid=true`、`can_execute=false)。
- 四個來源均正確列出各自的 missing_fields，且原因包含規格未完成及未明確允許執行。
- 不存在的來源回傳 `source_spec_not_found`、`can_execute=false`。
- 查詢沒有建立測試角色、遭遇戰或 character_effects 資料。

Patch：`supabase/patches/20261202_add_wet_source_contract_validator.sql`

Commit：`baeb5f36aad67bda453cb1911bc10ab87c652137`

### 限制

這是唯讀規格檢查器，不會自動把來源改為 ready，也不代表法術 runtime 已完成。即使規格通過，仍須另行完成並測試可信施法入口、效果生命週期、權限及前端流程。


### 驗證器強化（2026-12-02）

後續複核發現初版檢查器只確認 Wet registry 存在，未確認來源規格本身是否真的引用 Wet；此外，初版以文字轉 boolean 的方式讀取 `execution_allowed`，對格式錯誤的 JSON 值可能拋出例外。

已修正正式資料庫函式及 GitHub patch：
- 確認 canonical definition 不只存在，還必須符合 `status_key='wet'`、`effect_type='utility'`、`source_scoped=true`。
- 增加來源規格是否引用 Wet 的檢查，避免不相關法術被當成 Wet 來源。
- 以 JSONB boolean 精確比較 `execution_allowed`，不再將任意字串轉型。
- 將未通過原因分別回傳，便於後續除錯。
- 仍要求缺項為空、狀態為 `ready` 且明確允許執行；任何一項不符都 fail-closed。

重新測試水之鎖、祈雨、驅水、結冰四個來源，均確認 registry 正確、來源確實引用 Wet、缺項仍存在、狀態未 ready、執行未獲允許，因此全部 `can_execute=false`。不存在的來源仍回傳 `source_spec_not_found`。

更新後 Patch commit：`cdc39963a98cecee3fb6b6956375fdb4664cf9c2`。

此修正未新增角色狀態、未啟用法術，也未開放驗證器給前端呼叫。


## Wet 狀態資料模型與非戰鬥時間盤點（2026-12-02）

本次直接檢查正式資料庫的 `character_effects` 欄位、限制、索引，以及四個 Wet 來源規格。只做讀取盤點，沒有建立測試狀態或修改資料表。

### 既有資料模型可用欄位

`public.character_effects` 已具備 Wet 所需的多數來源追蹤欄位：

- `effect_key`：外鍵連到 `combat_effect_definitions`，可使用 canonical `wet`。
- `effect_type`：允許 `utility`。
- `source_spell_id`、`source_cast_log_id`、`source_effect_spec_id`：追蹤來源法術、施法紀錄及來源規格。
- `source_character_id`、`source_instance_id`：可記錄來源角色與輪迴副本。
- `remaining_rounds`、`last_tick_round`、`last_tick_at`：支援戰鬥回合到期。
- `stack_policy`：已允許 `independent`，可表達不同來源各自存在；但實際寫入仍須由專用入口驗證。

目前沒有 `expires_at` 或等價的世界時間欄位；資料庫也沒有找到世界時鐘／遊戲時間表。另需注意 `remaining_rounds` 的資料庫預設值是 1，未來 Wet 寫入入口必須明確傳入已核准的持續時間，不能依賴此預設值。

### 通用 Tick 的邊界

- `advance_combat_turn` 只在進入下一個完整 round 時處理狀態；每次只對有效參戰者、仍存活角色的有效狀態執行一次。
- 非 `control` 狀態交給 `tick_character_effect`。對 `utility` 而言，它不改 HP，但會遞減 `remaining_rounds`，歸零時將狀態設為 `expired`。
- 若狀態帶有 `source_cast_log_id`，Tick 會要求該施法紀錄存在、具有非 NULL 的 `encounter_id`，遭遇戰仍為 active，且目標仍是該場有效參戰者。
- 因此，這條 Tick 路徑只適用於綁定有效遭遇戰的戰鬥狀態。不能直接拿它處理探索／非戰鬥 Wet；非戰鬥施法紀錄若沒有 encounter，會被既有 Tick 拒絕。
- 戰鬥結束後沒有由本次盤點證實的通用清理流程；未來需要明確定義狀態在遭遇戰結束時是立即失效、保留至指定時間，或轉成世界狀態，不能默認沿用回合計時。

### 對四個來源的實際影響

| 來源 | 已有資料 | 尚缺的關鍵決策 |
|---|---|---|
| 水之鎖 `SPELL-WAT-002` | 1 回合 bind；潮濕時 MP -3，每次施法最多一次；成功施加 wet 與 bound | Wet 本身持續多久；精確抵抗公式、距離、打斷定義、提前掙脫與重複施加 |
| 祈雨 `SPELL-WAT-004` | 半徑 5m、降雨 3 回合、範圍生物獲得 wet | 個體 Wet 持續時間；套用時機；離開／進入區域；刷新或獨立來源；雨停後是否保留 |
| 驅水 `SPELL-WAT-010` | 單一角色，最多移除一個 wet 來源 | 多來源時如何選擇；距離、AP、是否判定；物件表面潮濕的資料模型 |
| 結冰 `SPELL-ICE-004` | 水面結冰最多 5m²；Wet 目標移速與閃避修正 1 回合 | Wet 判定方式、減益適用範圍、抗性及地形期限 |

### 實作決策（尚未啟用）

1. 戰鬥 Wet 沿用 `character_effects`，每一來源各自一筆；只有在來源規格明確核准後，才選擇 `stack_policy='independent'` 或其他策略。
2. 戰鬥 Wet 使用 `effect_type='utility'`，不得進入控制抵抗流程。
3. 建立狀態時必須明確寫入來源 ID、施法紀錄、來源規格、目標、剩餘回合與場景；不能讓資料庫的 `remaining_rounds=1` 預設值替代規則。
4. 非戰鬥 Wet 暫不實作。若要支援，需先決定採用世界時間戳、世界時鐘序號，或場景事件驅動；再補足來源施法紀錄與到期清理的授權流程。
5. 在戰鬥結束、角色離場、死亡、來源施法紀錄刪除等情境下，必須明訂狀態如何終止或保留；目前不能把這些情境視為已完成。
6. 本次沒有新增寫入／清除 RPC、沒有調整 Tick、沒有修改四個法術的 `implementation_status` 或 `execution_allowed`。

### 本次資料庫盤點結果

- `character_effects` 已有來源追蹤欄位、回合計時欄位及 `independent` stack policy。
- `character_effects.remaining_rounds` 預設為 1，必須在未來寫入端避免誤用。
- `character_effects` 沒有世界時間到期欄位。
- 未找到世界時鐘／遊戲時間資料表。
- 目前有效狀態總數為 0，Wet 有效狀態數為 0；本次沒有建立測試資料。
- 四個來源仍為 `needs_specification`，且 `execution_allowed=false`。


## 水之鎖 Wet 持續時間規則（2026-12-02）

### 已核准規則

依使用者選擇 A，`SPELL-WAT-002` 水之鎖成功施加時，目標同時獲得的 Wet 狀態與水之鎖束縛同為 **1 回合**：

- 只有水之鎖成功套用時才新增 Wet。
- Wet 使用 `effect_key='wet'`、`effect_type='utility'`。
- Wet 來源綁定本次水之鎖施法紀錄。
- Wet 不會在束縛結束後額外保留；與束縛於同一回合結束時到期。
- 此規則只定義水之鎖施加的 Wet，不代表祈雨或其他來源的 Wet 也只有一回合。

### 資料庫規格更新

已更新 `combat_effect_specs` 中 `SPELL-WAT-002` 的 `mechanics.wet_status`：

- `duration_rounds=1`
- `application_timing=on_successful_water_lock_application`
- `expiry_rule=expires_with_water_lock_bind_at_end_of_same_round`
- `persists_after_bind=false`
- `effect_type=utility`
- `source_scoped=true`

仍維持 `implementation_status='needs_specification'`、`execution_allowed=false`。唯讀驗證器確認 `can_execute=false`；尚缺束縛對抗公式、施法距離、打斷定義、提前掙脫頻率與重複施加規則。

Patch：`supabase/patches/20261202_define_water_lock_wet_duration.sql`

Commit：`06429c9501a0ffd031f86f115efde18ce9297975`

本次只更新規則資料，沒有新增角色狀態、沒有啟用水之鎖，也沒有建立 Wet 寫入或清除 API。


## GM 直接攻擊路徑補上獨立閃避限制（2026-12-02）

### 盤點發現

- 玩家防禦 RPC `private.resolve_combat_player_defense` 已在 `reactions` 檢查之外，對 `p_reaction='dodge'` 額外檢查 `dodge`。
- 但 GM 直接攻擊判定所使用的 `private.resolve_combat_attack` 原本只檢查 `reactions`，沒有額外檢查 `dodge`。
- 因此，若角色只受到「封鎖 dodge」的控制效果，玩家防禦 RPC 會正確拒絕閃避，但 GM 直接攻擊路徑可能仍允許該角色選擇閃避。這是既有路徑不一致，不是新增水之鎖功能。

### 已修正

- 在 `private.resolve_combat_attack` 的 active defense 分支保留通用 `reactions` 檢查。
- 僅當 `p_reaction='dodge'` 時，額外呼叫 `private.ir_assert_character_action_allowed(target_character_id,'dodge')`。
- block 與 counter 仍只受 `reactions` 分類影響，不會因 dodge-only 限制而被連帶封鎖。
- 移動仍使用 `movement`；攻擊仍使用 `attack`；施法仍使用 `spellcasting`。沒有把 dodge 合併進 reactions。

### 驗證與限制

- Supabase migration 已成功套用。
- 回查函式定義：同時存在 reactions 與 dodge 兩層檢查。
- 函式仍為 SECURITY DEFINER、固定空 `search_path`；private 函式不允許 anon 或 authenticated 直接 EXECUTE，仍由既有公開 RPC 間接呼叫。
- Security Advisor 仍回報原有 6 個 private schema RLS no-policy INFO 與 Auth leaked-password protection WARN，未新增本次專屬項目。
- 尚無 active encounter，未進行真實 GM 攻擊／閃避／格擋／反擊 E2E；本次為資料庫函式部署及定義回查，不宣稱完成實戰測試。
- 本修正不啟用水之鎖；`SPELL-WAT-002` 仍維持 `needs_specification` 與 `execution_allowed=false`。

Patch：`supabase/patches/20261202_enforce_dodge_restriction_in_gm_attack_resolution.sql`


## 水之鎖接入前的回合生命週期盤點（2026-12-02）

### 實際資料庫流程

- `private.advance_combat_turn(encounter_id)` 只在最後一名有效參戰者結束行動、即將切回第一名角色時，才增加 `round_number`。
- 全場回合切換時，會掃描有效參戰角色身上的 active effects；`effect_type='control'` 一律呼叫 `private.resist_character_control`，其他類型呼叫 `private.tick_character_effect`。
- 一般控制抵抗解析器會在每次全場回合推進時擲伺服器 D20，成功即 cancelled，失敗則扣除一回合；它不是「到期時直接解除」流程。
- `private.ir_apply_control_effect_trusted` 目前只接受 `freezing`、`ice_nova_root`、`paralysis`、`stun`，而且新控制效果會將 `last_tick_round` 設為施放當前回合，`next_tick_round` 設為下一回合。
- 水之鎖來源規格目前以 `effect_type='bind'` 描述束縛，`effect_key='control'` 是來源規格層級的分類；實際狀態資料表另有獨立 `effect_key` 欄位。尚未有核准的水之鎖 runtime key 或可寫入狀態的 RPC。

### 對水之鎖的必要分流

1. 水之鎖束縛不能進入一般 `resist_character_control`，否則會被額外擲骰，與目前已定義的固定一回合持續時間衝突。
2. 水之鎖若以控制類狀態儲存，回合推進必須辨識其來源／專用 effect key，改走「到期」分支，而非一般抵抗分支。
3. 到期更新必須具備冪等條件（仍為 active、尚未在該回合更新），避免重複推進或重試造成重複解除。
4. 潮濕狀態仍是獨立的 `utility` 效果；必須與同一施法來源綁定，並與束縛使用相同的到期邊界。不能把所有 Wet 狀態一起清除。
5. 控制檢查器目前讀取 active `effect_type='control'` 並依 `metadata.blocked_actions` 判斷；水之鎖 runtime 必須明確寫入 `movement`、`dodge`，保留 attack、spellcasting 可用。

### 一回合到期的邊界限制

目前戰鬥引擎的「回合」推進點是全場 round rollover（最後一名角色結束後，切回第一名角色），不是目標角色自己的 turn-end hook。若在一個全場回合中途施放，現有引擎的 1-round tick 會在下一次全場 rollover 結算。這是目前最接近既有回合制的到期定義，但尚未驗證它是否完全符合「束縛持續一回合」的桌規意圖；不得將它誤稱為「目標行動結束立即解除」。

### 本次結論

- 本次只完成資料庫流程盤點與整合規格記錄，沒有新增 RPC、沒有更改回合推進、沒有建立狀態、沒有啟用技能。
- 水之鎖仍為 `implementation_status='needs_specification'`、`execution_allowed=false`。
- 下一步先確認「一回合」到期邊界，再實作專用到期分流；之後才處理對抗公式、施法距離、interrupt、提前掙脫次數與重複施放。


## 水之鎖目標下一次行動後到期（2026-12-02）

### 已核准的時間邊界

依使用者選擇 B，水之鎖束縛在目標完成施放成功後的下一次行動時解除；不等待整場遭遇戰 round rollover，也不在施法者回合結束時解除。與該次水之鎖來源綁定的 Wet 狀態同步解除，不會在 bind 結束後繼續存在。

這是「目標完成下一次行動」而不是「目標下一回合結束」：目標若在自己的回合中執行多個獨立行動，生命週期必須以第一個符合規則的已完成行動為觸發點，而不是等待回合結束。

### 規格資料已更新

- `mechanics.duration.expiry_rule=after_target_completes_next_action`
- `mechanics.wet_status.expiry_rule=expires_with_water_lock_bind_after_target_completes_next_action`
- 原有 Wet 規則仍保持：只在水之鎖成功套用時建立、來源綁定、utility 類型、不在 bind 後持續。
- `implementation_status` 仍為 `needs_specification`，`execution_allowed=false`。

Patch：`supabase/patches/20261202_define_water_lock_target_next_action_expiry.sql`

### 尚未實作的 runtime 工作

本次只更新規格與文件，尚未接上行動完成事件。正式 runtime 必須以目標角色為 actor，並以伺服器確認的「已完成行動」紀錄作為觸發；不得因待處理攻擊、被動承受攻擊、他人對目標施法或單純回合切換而提前解除。觸發需同時鎖定 encounter、目標角色與該來源 bind/Wet，採條件式更新確保冪等，且不得清除其他來源的 Wet。

現有 `combat_action_logs` 有多種行動紀錄路徑（攻擊、防禦、反擊、移動、施法與 GM 手動 AP 行動），各路徑的「完成」時點並不完全相同。下一階段需先統一可觸發的完成事件，尤其要處理攻擊待防禦／待傷害結算與反擊機會等中間狀態；不能只對任意 action log INSERT 設觸發器。

### 驗證與安全狀態

- Supabase migration 已成功套用；回查規格值與執行禁用條件通過。
- 未建立角色效果、未建立遭遇戰、未新增行動紀錄。
- 未新增 trigger／RPC，未變更回合推進或一般控制抵抗流程。
- 水之鎖仍不可自動施放；其他尚缺規則（對抗公式、距離、interrupt、提前掙脫頻率、重複施加）仍待核定。


## 水之鎖：目標行動完成事件盤點（2026-12-02）

本節依正式資料庫函式定義逐一追蹤目前戰鬥行動寫入點。目的在於找出可安全觸發「目標下一次行動後解除」的唯一完成邊界；本次不建立 trigger、不新增 runtime bind，也不更動既有戰鬥流程。

### 已確認的正式行動路徑

| 行動路徑 | 目前紀錄狀態／完成點 | 是否可直接視為完成 |
|---|---|---|
| 移動 `ir_move_combat_unit` | 寫入 `action_type=movement,result=completed`，座標與 AP 同一交易更新 | 是，函式成功返回前已完成 |
| GM 記錄 AP 行動 `spend_combat_action_points` | 寫入指定 action type，`result=completed` | 是，但 `other/item/technique` 的具體語意仍由 GM 備註提供 |
| 玩家／GM 攻擊 | 攻擊判定可能進入 `pending_defense`、`hit`、`miss`、`defended` 或 `counter_opportunity`；命中後可能另有傷害結算 | 否，必須等防禦與傷害／反擊分支收斂 |
| 玩家防禦反應 | `resolve_combat_player_defense` 成功後，寫入獨立 `action_type=defense` 紀錄，result 為 `success/failed`，並將原攻擊請求標記 resolved | 反應本身已完成；但若原攻擊仍待傷害或反擊處理，整個互動尚未完全收斂 |
| 反擊 | 反擊機會先以 `counter_opportunity` 保留；正式反擊另寫攻擊紀錄，原機會加上 `counter_resolved=true` | 反擊動作在反擊 RPC 成功時完成；若反擊命中，仍待傷害結算 |
| 玩家施法 | `cast_character_spell` 建立 `spellcasting/submitted` 與 spell_cast_logs；非傷害法術可能再由 GM 呼叫 `resolve_spell_cast`，直接傷害法術另走傷害結算 | 否，需依法術結果類型確認完成點；不能將 submitted 一律當完成 |
| NPC 施法 | `ir_cast_npc_combat_spell` 建立施法與戰鬥紀錄；後續效果依法術流程處理 | 否，需與玩家施法採相同的結果收斂規則 |

### 已排除的錯誤觸發方式

1. 不可對 `combat_action_logs` 任意 INSERT 設 trigger：攻擊、施法與反擊紀錄可能只是待處理中間狀態。
2. 不可只看 `action_type`：同一類型可能處於 submitted、pending_defense、hit 或已完成傷害等不同階段。
3. 不可在防禦請求建立時解除：那只是攻擊者提交攻擊，並非目標完成自己的反應。
4. 不可把被動承受攻擊、他人對目標施法或回合切換當成目標行動。
5. 不可依 AP 是否減少推定行動完成：AP 扣除通常發生在判定／提交階段，可能早於傷害或後續效果結算。

### 建議的統一完成事件契約（尚未部署）

後續應由各正式 RPC 在其交易內，於所有必要分支完成後呼叫同一個私有 helper；helper 不應監聽原始 INSERT，而應接收已驗證的 encounter、actor、action log 與完成類別。建議規則：

- `movement`：移動座標成功更新後立即完成。
- `spellcasting`：需確認該法術的施放行動何時完成；不得因單純建立 submitted 紀錄就將尚待必要處理的施法標成完成。
- `attack`：miss／defended 且無反擊待處理時完成；hit 必須等傷害結算；counter opportunity 必須等反擊機會明確解決或失效。
- `defense`：若使用者核准「防禦反應也算一次行動」，則在防禦 RPC 成功寫入防禦結果後，將該反應視為目標的一次已完成行動；但不能因此提前完成原攻擊者的攻擊。
- `counter`：反擊判定完成後算反擊者的一次行動；若命中仍須等反擊傷害結算。
- GM 手動 `other/item/technique`：只有明確寫入 completed 的動作才可觸發；需保留操作者及 actor 權限驗證。

helper 必須鎖定遭遇戰、目標參戰資料及符合來源的 bind/Wet 狀態；使用 effect row 的條件式 active → expired 更新，並只處理同一 `source_cast_log_id`／`source_effect_spec_id='SPELL-WAT-002'` 的狀態。多個 RPC 同時完成同一角色行動時，僅第一個符合條件的完成事件可消耗該束縛期限；重試不得重複解除或清除其他來源 Wet。

### 仍需使用者核准的行動定義

使用者已核准選擇 B：格擋、閃避、反擊等防禦反應不算目標完成下一個主動行動；只有移動、攻擊、施法等主動行動在正式結算完成後才符合期限條件。攻擊命中後若仍等待傷害結算或反擊處理，不得提前視為完成。

### 本次狀態

- 已唯讀檢查正式函式：`advance_combat_turn`、`ir_move_combat_unit`、`cast_character_spell`、`ir_cast_npc_combat_spell`、攻擊／反擊／防禦解析器、傷害結算器、`resolve_spell_cast`、`spend_combat_action_points`。
- 本次只更新技術設計文件；沒有套用資料庫 migration、沒有新增函式或 trigger、沒有建立測試狀態。
- 水之鎖仍為 `needs_specification`、`execution_allowed=false`，不可施放。


## 水之鎖提前掙脫：每次行動前重試（2026-12-02）

- 使用者選擇 B：目標每次準備採取行動前，都可進行一次 STR 對抗施法者 INT 的提前掙脫判定。
- 已寫入 `combat_effect_specs` 的 `mechanics.escape_attempts`：
  - `policy=before_each_target_action`、`attempt_frequency=once_per_action_start`。
  - 判定成功：立即解除本次水之鎖 bind，以及與該次施法來源綁定的 Wet 狀態。
  - 判定失敗：束縛維持；原本準備採取的行動仍可繼續，但仍受束縛的 blocked-action 規則限制（例如移動／閃避仍不可執行）。
  - 後續每次新的行動開始前可再次嘗試；同一行動開始點不得重複擲骰。
- 本次已將 `whether_early_escape_uses_repeated_check_or_one_attempt` 從 `missing_fields` 移除；規格版本由 2 升至 3。
- 對抗骰式與屬性修正公式仍未核定，因此不能執行 STR vs INT 判定。
- `implementation_status` 仍為 `needs_specification`；`execution_allowed` 仍維持 false。尚未新增掙脫 RPC、AP 扣除、狀態建立或回合流程修改。


## 水之鎖重複施加規則（2026-12-02）

- 使用者選擇 A：目標已存在有效的水之鎖束縛時，不允許再次施加水之鎖。
- 規則只檢查同一目標身上由 `SPELL-WAT-002` 產生的有效 bind；不允許疊加，也不刷新既有束縛期限。
- 再次施放的 MP／AP 是否扣除尚未定義；本規則不擅自決定施法成本處理。
- 已寫入 `combat_effect_specs.mechanics.reapplication`，並將 `whether_bind_can_be_reapplied` 從缺漏欄位移除；規格版本由 3 升至 4。
- `implementation_status` 仍為 `needs_specification`，`execution_allowed` 仍維持 false；尚未加入實際施法攔截程式或狀態寫入。
- 目前剩餘待定：STR／INT 對抗骰與修正公式、施法距離、中斷效果。


## 水之鎖掙脫判定公式：固定難度 D20（2026-12-02）

### 已核准規則

依使用者選擇 B，水之鎖的初始抵抗／每次行動前提前掙脫，統一採固定難度檢定：

- 目標擲骰：`D20 + 目標 STR 調整值`。
- 難度值：`DC = 10 + 施法者 INT 調整值`。
- 目標總值 **大於或等於 DC**：成功。
- 目標總值 **小於 DC**：失敗。
- 固定 DC 不存在雙方骰點平手情況，因此不另設平手判定。
- 提前掙脫仍遵守既有規則：每次新的目標行動開始前最多判定一次；成功立即解除本次水之鎖 bind 與同來源 Wet；失敗則束縛保留，原行動仍可繼續，但受 blocked-action 限制。

### 資料庫規格更新

- `mechanics.resistance.check_type=single_d20_vs_fixed_dc`
- `mechanics.resistance.target_roll=D20 + target.STR_modifier`
- `mechanics.resistance.difficulty_class=10 + caster.INT_modifier`
- `mechanics.escape_attempts` 同步採用相同公式與成功／失敗門檻。
- 規格版本由 4 升至 5。
- 已從 `missing_fields` 移除 `opposed_check_dice_and_modifier_formula`；目前剩餘 `cast_range`、`interrupt_definition`。

### 安全狀態與驗證

- Supabase 更新回傳 `rule_version=5`，公式欄位符合上述規則。
- `implementation_status` 仍為 `needs_specification`，`execution_allowed=false`。
- 本次只更新來源規格；沒有實作骰子 RPC、沒有新增或移除角色狀態、沒有啟用水之鎖。
- 在施法距離與中斷定義完成前，不得將水之鎖標記為可執行。

Patch：`supabase/patches/20261202_define_water_lock_fixed_dc_escape_check.sql`


## 水之鎖施法距離：固定 5 公尺（2026-12-02）

### 已核准規則

依使用者選擇 A，`SPELL-WAT-002` 水之鎖的最大施法距離為 **5 公尺**，以施法者與目標之間的距離計算。

- `range_type=fixed_distance`
- `distance_meters=5`
- `measurement=maximum_distance_between_caster_and_target`
- 本次決策只確認距離；沒有額外推定視線、遮蔽物或穿牆規則。

### 資料庫規格更新

- 已將 `mechanics.cast_range` 寫入上述 5 公尺規格。
- 已從 `missing_fields` 移除 `cast_range`。
- 規格版本由 v5 更新；目前資料庫回查為 **v7**（中間一次修正只移除未經核准的視線欄位）。
- 目前唯一剩餘缺漏：`interrupt_definition`。
- `implementation_status=needs_specification`、`execution_allowed=false) 仍維持不變。

### 驗證與限制

- Supabase 回查確認距離為 5 公尺，且 `missing_fields` 僅剩 `interrupt_definition`。
- 沒有新增視線限制；沒有啟用法術或建立 runtime 施法距離檢查。
- Patch：`supabase/patches/20261202_define_water_lock_cast_range_5m.sql`


## 水之鎖施法中斷條件：指定控制效果（2026-12-03）

### 已核准規則

依使用者選擇 C，水之鎖施法期間，只有指定的控制效果會中斷施法：

- 施法者在水之鎖施法進行中受到以下控制效果時，該次施法可被中斷：`stun`、`silence`、`bind`。
- 一般傷害本身不會中斷水之鎖施法。
- 未列入上述清單的其他效果不會因本規則而中斷施法。
- 此規則僅適用於水之鎖施法期間，不延伸為通用施法中斷規則。

### 資料庫規格更新

- 已寫入 `mechanics.interrupt_definition`，明確記錄觸發時機、控制效果清單與排除條件。
- 已從 `mechanics.missing_fields` 移除 `interrupt_definition`。
- 規格版本由 v7 升至 **v8**。
- Supabase 回查確認 `missing_fields=[]`，但 `implementation_status=needs_specification`、`execution_allowed=false) 仍維持不變。

### 實作界線

- 這是來源規格核定，不代表 `silence` 或 `bind` 已有正式 runtime 狀態鍵或中斷處理器。
- 尚未新增施法中斷 RPC、施法流程 hook、狀態效果寫入或自動取消施法。
- 水之鎖仍不可自動施放；需先完成 bind/Wet 狀態建立、施法距離驗證、施法中斷檢查及後續生命週期的伺服器端實作與測試。

Patch：`supabase/patches/20261203_define_water_lock_control_effect_interruptions.sql`


## 水之鎖：行動開始時提前掙脫判定入口（2026-12-03）

### 本次實作

- 新增私有函式 `private.ir_attempt_water_lock_escape_before_action(character_id, action_category)`。
- 將此判定接入共用 `private.ir_assert_character_action_allowed`，因此目前已呼叫該共用檢查的正式行動入口（移動、攻擊、角色施法、NPC 施法、玩家防禦／反擊等）會先檢查是否存在來源為 `SPELL-WAT-002` 的有效 `bind`。
- 判定使用伺服器 D20：`D20 + 目標 STR 調整值)，對抗 `DC = 10 + 施法者 INT 調整值)。
- 成功時只解除同一施法紀錄、同一來源規格的 Water Lock bind 與 Wet；失敗時保留束縛，後續仍由既有 blocked-actions 閘門決定該行動能否繼續。
- 函式會驗證施法紀錄、戰鬥參與者、來源規格完整性，並要求來源規格已標記 implemented 且 execution_allowed=true；目前規格未啟用，因此 fail-closed。
- 私有函式不授予 anon/authenticated 直接執行權限。

### 驗證結果與限制

- Supabase 函式建立成功；`search_path` 固定為空字串。
- 使用現有角色在交易中測試「沒有 Water Lock bind」的共用行動閘門，通過且已 rollback，沒有建立或修改角色狀態。
- ACL 回查：兩個私有函式對 anon/authenticated 的直接 EXECUTE 均為 false。
- 本次資料庫沒有有效 bind 或 Wet 狀態，因此尚未進行正向掙脫骰測試。
- 尚未完成 Water Lock bind/Wet 的正式建立函式，也尚未接入「目標完成下一個行動後」的解除事件；本次不代表水之鎖已可施放。

Patch：`supabase/patches/20261203_add_water_lock_escape_action_gate.sql`


## 架構簡化修正（2026-12-03）

為避免每個技能都產生專用 SQL，已調整方向：

- 已移除 `private.ir_attempt_water_lock_escape_before_action(uuid,text)`，並從共用行動限制檢查移除水之鎖專屬呼叫。一般控制效果的 blocked-actions 驗證保留。
- 水之鎖的掙脫、期限、潮濕與中斷規則保留在 `combat_effect_specs.mechanics` 作為 AI 可讀規格；目前不宣稱已可自動執行。
- 新增唯讀 RPC `public.get_skill_context(text)`，統一回傳技能基本資料、成本、目標、距離、持續時間、檢定、效果、條件、執行狀態及原始規則。
- 技能讀取與自動執行分離：已登入使用者可讀取已發布技能；只有實作狀態為 implemented、execution_allowed=true 且 missing_fields 為空時，回傳的 auto_executable 才會是 true。
- 沒有刪除歷史 patch 檔案，避免破壞部署與稽核軌跡；新增的後續 patch 會撤銷過早加入的水之鎖專用 runtime hook。

通用格式文件：`docs/skills/SKILL_DEFINITION_SCHEMA_V1.md`
後續修正 patch：`supabase/patches/20261203_unify_skill_context_and_remove_water_lock_hook.sql`
