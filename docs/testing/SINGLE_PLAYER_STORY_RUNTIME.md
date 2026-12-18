# INFINITE REALM — 單人測試副本劇情 Runtime

版本：0.1  
日期：2026-12-18  
狀態：資料庫、Relay API、GM 劇情管理介面及 AI 提案審核介面已建立；Relay 尚未部署／啟動，尚未完成真實登入 E2E。

## 目的

讓「灰燼下的第七號觀測站」能以單一玩家角色運行，並使劇本版本、GM 隱藏資訊、場景狀態及對話紀錄可持久化。所有開發者測試副本均不得發放任何正式獎勵。

## 資料庫變更

Migration：
- `20261218170000_add_single_player_story_runtime_and_zero_reward_test_mode.sql`
- `20261218173000_add_ai_story_exchange_persistence.sql`
- `20261218174500_strengthen_zero_reward_currency_guard.sql`
- `20261218183000_make_story_initialization_non_destructive.sql`
- `20261218190000_isolate_gm_scenario_secrets_from_published_entries.sql`
- `20261218193000_allow_private_draft_scripts_in_developer_test_runtime.sql`
- `20261218210000_add_gm_reviewed_story_proposals.sql`
- `20261218211500_allow_player_ai_story_proposals.sql`
- `20261218213000_fix_story_proposal_json_validation.sql`
- `20261218214500_reject_empty_story_proposals.sql`

新增：
- `instances.test_mode`：開發者測試標記；測試副本必須 `max_players=1`，且只能在仍為 draft 時變更。
- `instance_story_runtime`：每個副本固定一個已發布劇本版本，保存當前場景、故事狀態、GM 私有上下文、revision 及狀態。
- `instance_story_events`：保存聊天交換、線索、場景轉換、GM 備註等事件。
- `developer_test_results`：保存結局與摘要，資料庫約束固定 `reward_awarded=false` 且獎勵 JSON 全為零。

安全邊界：
- 三張 runtime/result 表均啟用 RLS，沒有 anon/authenticated 直接讀寫權限，只授予 service_role。
- 相關 public RPC 只授予 service_role 執行權；前端不得直接持有 service-role key。
- Relay 先使用玩家自己的 Supabase JWT 驗證登入、Relay token 與副本成員資格，再以 server-only service-role credential 呼叫窄範圍 RPC。新的 `sb_secret_...` key 只放在 `apikey` header；舊式 `service_role` JWT 才同時放入 `Authorization`。
- Relay 不得把 service-role key 傳回瀏覽器或寫入 Git。
- 一般 `settle_instance` 會先插入 `instance_settlements`；測試副本會由資料庫 trigger 阻擋。任何帶有測試副本 instance_id 的貨幣交易亦會由第二道 trigger 阻擋。
- 測試結束只允許 `finish_developer_test_instance`，該流程只寫入測試結果並標記副本完成，不寫貨幣帳戶／交易、不發物品與成長。

## 劇本資料契約

`entries` 必須是 `category='scripts'`，並且有已發布的 `entry_versions`。

- `entry_versions.content_md`：只放玩家可見的劇情文字。
- `entry_versions.structured_data.player_visible`：玩家可見場景、互動、可公開目標。
- `scenario_gm_secrets.gm_context`：GM 隱藏真相、線索前置條件、NPC 私有知識、條件式揭露規則。此表沒有 anon/authenticated 權限，只能由可信 Relay server 透過 RPC 存取。
- `instance_story_runtime.gm_context`：副本執行期間 GM 私有資訊與當前場景特有事實。
- `instance_story_runtime.story_state`：目前場景、線索旗標、任務目標、NPC 狀態、分支旗標。
- `instance_story_events`：事件及對話交換；對話交換以單一 event 原子保存 user message 與 AI response。

建議的 `structured_data` 骨架：

```json
{
  "player_visible": {
    "opening": "玩家開場可見文字",
    "scenes": [
      {"key": "S0", "name": "外部對接口", "description": "玩家可見描述"}
    ],
    "objectives": ["確認求救訊號來源", "取回星核記錄匣"]
  }
}
```

GM 隱藏內容不可放入已發布的 `entry_versions.structured_data`，因該表的已發布版本可被一般使用者讀取。隱藏資料必須另存 `scenario_gm_secrets.gm_context`，並在劇本發布前完成設定；初始化副本時會複製到該 instance 的 `instance_story_runtime.gm_context`。這是建議契約，不代表目前已有正式劇本 entry 或 secrets row。

## Relay 設定與 API

GM Relay 主機環境需新增：
- `IR_SUPABASE_SERVICE_ROLE_KEY`：Supabase secret/service-role key，只能存放在 Relay 主機環境。
- `IR_RELAY_REQUIRE_STORY_CONTEXT=true`：開發者測試時若劇本 Runtime 未載入，Relay 會回傳錯誤並停止推進，不會退回無上下文的自由敘事。

GM 端點（需 GM JWT 與該副本 Relay session token）：
- `POST /v1/story/secrets`：劇本投稿者或管理員在版本尚未發布（draft/review）時設定 GM 隱藏資料。
- `POST /v1/story/initialize`：固定最新已發布劇本版本、複製對應 GM 隱藏資料並建立 S0 runtime。
- `POST /v1/story/state`：依 expected_revision 保存場景與狀態，避免覆蓋其他更新。
- `POST /v1/story/finish`：結束副本並寫入零獎勵測試結果。

玩家端：
- `POST /v1/chat/completions`：讀取已鎖定劇本版本、GM context、狀態及最近 20 筆事件；回應後將對話交換寫入資料庫。
- 若開啟 requireStoryContext 且 story context 未成功載入，Relay 回傳 409，不會讓 AI 假裝已讀取劇本。

## 目前已驗證

- 新增的四張資料表（runtime、events、test results、scenario GM secrets）均存在，RLS 均為 true。
- `authenticated` 無法直接 SELECT runtime 表，也無法執行 story-context RPC。
- `service_role` 可以讀取 runtime 表並執行 story-context RPC。
- 四張表目前都是空表；尚未建立測試副本或寫入測試劇本。
- Supabase Security Advisor 顯示新增三張表為「RLS enabled, no policy」資訊項；這是刻意採用 service_role-only 存取，並非漏設玩家政策。另有既存的三個 combat SECURITY DEFINER 警告及 Auth 洩漏密碼保護設定提醒，需另行評估。

## 尚未完成／阻擋

1. 尚未將劇本正式投稿／發布為 `scripts` entry，且需將 `content_md`／`structured_data` 僅整理為玩家可見資料，GM 隱藏內容另存 `scenario_gm_secrets`。
2. 尚未在網站建立測試副本 UI：draft 時需設定 `test_mode=true`、`max_players=1`、`scenario_entry_id`。
3. GM initialize/status/state/finish API 已接入副本大廳的 GM 專用管理介面；仍待實際部署 Relay 後進行瀏覽器驗收。
4. Relay server 已修改但尚未在實際 GM 主機部署；需安全設定 service-role secret，不能只用 publishable key。
5. 已新增 Node test 覆蓋 GM 狀態讀取不洩漏隱藏資料，以及保存玩家狀態時保留伺服器端 GM context；尚未取得 GitHub Actions 執行結果，也未進行真實模型／玩家 GM E2E 或 Relay 重啟恢復測試。
6. 尚未驗證測試結束 trigger 對真實副本的整合效果；目前僅完成結構、權限及函式定義檢查。
7. AI 劇情提案與 GM 審核路徑已建立；仍待真實 Relay／模型環境驗證，並補上線索前置條件的資料庫級自動檢查。
8. Relay 的共享對話目前以最近 20 筆事件回填；超出範圍的長期摘要／記憶尚未實作。

## AI 劇情更新提案與 GM 審核（2026-12-18）

新增 `instance_story_proposals`，保存 AI 提案、提出時的 Runtime revision、審核狀態、審核者與備註。資料表啟用 RLS，authenticated／anon 沒有直接存取權；只有 Relay server-side secret 可讀寫。

提案目前只允許三類狀態變更：
- `scene_key`：只能指向目前鎖定劇本中存在的場景。
- `clues`：只能列出 GM 私有線索登錄表中已存在的 clue key，值必須是 `true`。
- `objectives`：只能列出玩家可見劇本中已存在的 objective key，狀態只能是 `active`、`completed` 或 `failed`。
- `rationale`：GM 審核用簡短理由，不會放入玩家對話紀錄。

執行流程：
1. AI 回應可附帶 `story_update`；Relay 依鎖定劇本與 GM clue registry 驗證 key。
2. Relay 呼叫 `create_ai_story_proposal` 寫入 pending proposal，記錄當時 revision；不直接更新 Runtime。
3. 玩家聊天紀錄與回傳給前端的行動計畫會移除 `story_update`，避免把 GM 審核內容放入玩家可讀歷史。
4. GM 透過網站「載入 AI 劇情提案」查看內容，可選擇核准或拒絕。
5. 核准時由 `review_ai_story_proposal` 鎖定 Runtime 與提案資料列，在同一交易中重新驗證場景／線索／目標 key，套用允許的欄位並遞增 revision。
6. 若提案基礎 revision 已過期，資料庫將其標記為 stale，不套用任何變更；拒絕提案也不會修改 Runtime。

重要限制：
- AI 不具備直接寫入正式劇情狀態的權限；只有 GM 可呼叫審核流程。
- 資料庫會驗證 key 是否存在，但目前不會自動判斷每條線索的全部情境前置條件；GM 核准前仍必須檢查現場證據與 GM 隱藏規則。
- 目前尚未把 NPC 狀態變更列入 AI 提案白名單，避免過早讓模型改動 NPC 生死、合作或位置等關鍵狀態。

## 不可宣稱已完成

目前已建立私有單人測試 instance、四名角色範本、玩家 allowlist、GM 初始化／狀態／結束介面與 Relay API；但尚未完成真實玩家加入、Relay 部署、劇情遊玩或零獎勵結算 E2E。戰鬥端到端仍為 0/13。

## 首輪劇本草稿資料（2026-12-18）

已在資料庫建立開發者測試劇本草稿：
- Entry：`ash-under-observatory-07`（`35ada177-b456-424d-91db-6e5ed2ecbe3a`）
- Version：`v0.3-dev`（`c93364df-118b-438d-95f5-4d3040114306`）
- 狀態：`draft`，未發布。
- 公開內容已放入 `content_md` 與 `structured_data.player_visible`。
- GM 隱藏真相、4 條線索、1 名 NPC 與單人替代路徑已獨立放入 `scenario_gm_secrets`。
- 尚未建立 test-mode instance；由於版本未發布，`start_ai_story_runtime` 目前應拒絕初始化。

## 測試副本草稿（2026-12-18）

- Instance ID：`13b2168c-fd3f-45d8-9508-c75255b14a24`
- 狀態：`draft`，`visibility=private`，`test_mode=true`，`max_players=1`，時長 6 小時。
- 綁定劇本 Entry：`35ada177-b456-424d-91db-6e5ed2ecbe3a`。
- 目前沒有玩家成員、尚未啟動，故沒有 story runtime row。
- 開發者測試模式現在允許 Relay 固定 draft/review/published 版本；這些資料不會因測試用途而被公開發布。

## 單人測試角色範本與選擇流程（2026-12-18）

- `public.instance_test_character_templates` 保存劇本專屬測試角色範本；目前為四名角色，僅 authenticated 可讀，匿名不可讀。
- `get_developer_test_character_templates(instance_id)` 只允許一般 player 帳號讀取符合條件的私人、單人、test_mode、recruiting 副本範本；既有角色帳號不可讀取選擇清單。
- `create_developer_test_character(instance_id, template_key)` 會在同一交易中建立玩家自己的 active character row 與 pending player membership；GM／管理員審核核准後才能開始副本。函式鎖定 instance row，避免兩個帳號同時搶占單人席位。
- 只有 role=player 可使用；GM／管理員／最高管理員不可透過此流程成為玩家。
- 玩家必須是尚未建立任何角色的帳號，以維持平台既有的一帳號一角色限制。
- 前端在副本大廳顯示「開發者測試角色選擇」卡片，呼叫上述 RPC，不將 GM secrets 傳到瀏覽器。
- 目前角色無立繪、正式 inventory item、已核准技術執行規格或法術；不要把角色配置文字視為可執行能力。

## 審核流程修正（2026-12-18）

- 初次實測發現既有 `ir_validate_instance_member_insert` trigger 禁止玩家建立 approved membership，且原本也禁止 private instance 的玩家申請。
- 已修正測試角色 RPC：建立角色後只建立 `pending` membership，不會繞過 GM 審核。
- 已修正 membership trigger：允許符合 `test_mode=true`、`visibility=private`、`max_players=1` 的單人測試副本透過受控 RPC 建立待審核席位；一般私人副本仍不可公開申請。
- 已允許 super_admin 審核其所管理副本的玩家申請，且不允許 super_admin 以玩家身分加入。
- 前端會顯示待審核／已核准狀態；GM 核准後才能開始副本。
- 已以 rollback-only SQL 呼叫測試建立流程；資料庫沒有留下角色、membership 或 runtime row。

## 開發者測試玩家 Allowlist（2026-12-18）

- 新增 `developer_test_instance_access`，保存單人測試副本的授權玩家清單。RLS enabled；anon/authenticated 均無直接 SELECT／寫入權限，僅 service_role 可存取。
- `set_developer_test_instance_access(instance_id,user_id,enabled)` 只允許該副本 GM 或 admin/super_admin 授權／撤銷一般 player 帳號；目標帳號必須尚未建立角色。
- 範本讀取 RPC 先檢查授權；未授權帳號只收到 `available=false`，不會取得劇本或角色資料。
- 建立角色 RPC 再次檢查 allowlist，避免繞過前端直接呼叫。
- 前端 GM 管理區新增玩家 UUID 授權／撤銷欄位；一般玩家只有在獲得授權後才會看見角色選擇器。
- 目前 allowlist 為空；尚未授權實際測試玩家。
- 已用 rollback-only SQL 模擬授權→讀取四角色→建立 pending 角色／席位→super_admin 核准→玩家查詢 approved 狀態，整個流程通過，交易回滾後沒有留下任何角色、席位或授權資料。

## 2026-12-18 — 第十八輪：GM 劇情 Runtime 管理介面

- [x] 開始副本前檢查 `test_mode`、`max_players=1`，且必須恰有一名已核准 player；一般副本流程不變。
- [x] 修正 super_admin 在 GM 管理清單中看不到自己管理副本的篩選問題。
- [x] 單人測試副本啟動後，GM 可在副本大廳填入 Relay HTTPS URL 與自己的 Relay Session token，呼叫 `/v1/story/initialize` 初始化 S0。
- [x] 新增 GM-only `/v1/story/status`，回傳目前場景、story_state、revision 與劇本標題／版本；不回傳 `gm_context`。
- [x] 新增前端讀取／保存劇情狀態介面，使用 optimistic revision，避免覆蓋其他 GM 最新修改。
- [x] `/v1/story/state` 改為由 Relay 讀取現存 GM context 並保留；前端不需要也不會接觸隱藏真相資料。
- [x] 新增 GM-only 零獎勵結束介面，可選成功、部分成功、失敗、中止並記錄摘要。
- [x] Relay 支援新環境變數 `IR_SUPABASE_SECRET_KEY`；舊 `IR_SUPABASE_SERVICE_ROLE_KEY` 仍作為相容 fallback。新 opaque secret key 僅送 `apikey` header。
- [x] 新增 Node test：驗證 GM status 不會將私有 GM context 傳回瀏覽器，以及保存 story state 會保留伺服器端 GM context。
- [x] 前端四個 inline script blocks 靜態語法檢查通過，DOM ID 重複數 0；Relay server 靜態語法 parser 通過。
- [ ] Node test 尚未取得 GitHub Actions 執行結果；目前 Actions 只確認 Pages 最新 build 排隊中。
- [ ] 尚未完成真實瀏覽器操作；Relay 未部署，伺服器端 secret 尚未配置。
- [ ] 尚未測試 AI 生成線索／場景更新的提案→GM 核准→保存流程；目前狀態保存仍是 GM 手動編輯。
- [ ] 尚未完成劇情 E2E 與戰鬥 E2E；戰鬥端到端仍為 0/13。

### 第十八輪使用流程
1. 核准一名一般玩家的 pending membership。
2. GM 在管理清單開始副本（狀態切換為 active）。
3. 進入副本大廳的 GM Relay 區，設定 Relay HTTPS URL。
4. 核發 Relay 憑證時選「GM 自己」，把 64 位 token 填入個人 Relay 憑證欄。
5. 按「初始化／檢查劇情 Runtime」建立 S0。
6. 按「讀取目前狀態」後，GM 可編輯場景與 JSON flags 並保存；Revision 不符時必須重新讀取。
7. 結束時選擇測試結果與摘要，按「結束副本（零獎勵）」。
