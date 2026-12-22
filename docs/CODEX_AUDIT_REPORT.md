# INFINITE REALM／無限輪迴 — Codex 第一次完整只讀審查報告

## 1. 執行摘要

**結論：已有可觀的前端與資料庫原型。正式多人遊玩與資料安全仍有阻斷風險，建議先處理 P0，再進行隔離環境驗收。**

### 審查基準與範圍

- Repository：[appleton1539/INFINITE-REALM](https://github.com/appleton1539/INFINITE-REALM)
- 審查分支：`docs/ai-collaboration-bootstrap`
- 快照：`e8eaab5df1a63c03f20a383ee9beadb640551892`
- 與當時 `main` 的比較基底：`bc75daceef1507ad94b82099b111827b53199432`
- GitHub 比較顯示兩者僅差 `AGENTS.md` 與 `docs/CODEX_READ_ONLY_AUDIT.md` 的新增。
- 已閱讀指定兩份文件，檢查主要 HTML、JavaScript、CSS、設定、測試、工作流程、117 個 migration 與 110 個 SQL patch。
- 審查使用 GitHub 唯讀原始碼與本機記憶體中的離線檢查。沒有連線正式 Supabase 或模型服務。

### 最重要的五項風險

| 優先度 | 嚴重度 | 風險 | 影響 |
|---|---|---|---|
| P0 | Critical | 成員 UPDATE 權限可能繞過角色歸屬驗證 | 房主可能藉房間角色投影讀取其他帳號的私有角色 |
| P0 | High | Migration 版本重複、動態替換與 patch 依賴 | 無法可靠重建資料庫 |
| P0 | High | 測試角色的建立、綁定與遊戲頁契約不一致 | 測試角色可能無法載入，角色隔離需加固 |
| P1 | High | 一般副本啟動依賴測試專用 RPC | 正式副本無完整劇情初始化路徑 |
| P1 | High | NPC 上下文與事件觸發不一致 | 自由對話及敘事可能偏離已核准狀態 |

本報告的安全風險為靜態程式與 SQL 推論。實際部署的 schema、權限與行為待查證，未使用真實帳號驗證越權。

## 2. 系統架構

```mermaid
flowchart TD
    U[玩家與 GM 瀏覽器] --> I[index.html 主站]
    U --> C[create-instance.html]
    U --> P[play.html 副本遊戲]
    I --> A[Supabase Auth]
    C --> A
    P --> A
    I --> D[Supabase PostgreSQL]
    C --> D
    P --> D
    D --> R[RLS / RPC / Trigger]
    R --> CH[角色與成員]
    R --> ST[劇情 Runtime 與提案]
    R --> MP[地圖 / 探索 / 時間]
    R --> EV[事件紀錄]
    R --> CB[戰鬥與結算]
    I --> T[訓練中心個人 AI]
    I --> G[副本 AI GM]
    P --> G
    T --> L[Ollama / LM Studio]
    T --> O[OpenAI-compatible]
    G --> L
    G --> O
    G --> GE[Gemini generateContent]
    G --> V[瀏覽器解析提案]
    V --> R
    H[歷史 Relay / Worker SQL] -. 歷史架構 .-> D
```

現行遊玩路徑採瀏覽器直連模型。Supabase 負責身份、授權與持久化狀態。舊 Relay／Worker 的資料庫物件仍有歷史 migration。已檢查範圍內未找到現行獨立 Relay server 或 Worker runtime 原始碼。

主要依據為 `docs/CLOUD_AI_ORCHESTRATOR_ARCHITECTURE.md`、`index.html:1774–1817`、`play.html:966–1128` 及 `supabase/migrations/20261219160000_add_browser_direct_ai_gm_rpcs.sql`。

## 3. 專案結構與功能盤點

### 3.1 主要結構

| 路徑 | 內容 |
|---|---|
| `index.html` | 主站、登入、角色、投稿、管理、房間、AI、戰鬥與經濟。約 588 KB |
| `create-instance.html`、`scripts/create-instance.js` | 建立副本 |
| `play.html` | 副本工作區、地圖、時間、事件、AI GM 與戰鬥。約 171 KB |
| `instance-game.html` | 舊遊戲入口相容頁 |
| `scripts/instance-character-details.js` | 房間角色資料視窗 |
| `scripts/training_ai_api.js` | 訓練助理 OpenAI-compatible adapter |
| `styles/redesign.css` | 主站樣式 |
| `terms.html`、`docs/index.html`、`ai-trpg-slides/index.html` | 條款、文件與展示頁 |
| `supabase/migrations/` | 117 個遷移檔案 |
| `supabase/patches/` | 110 個額外 SQL 修補檔案 |
| `docs/` | 架構、規則、技能、戰鬥、測試情境與歷史報告 |
| `.github/workflows/validate.yml` | 靜態驗證 CI |

技術為原生 HTML、CSS、JavaScript、Supabase Auth／PostgreSQL／Storage、GitHub Pages。README 記載 Pages 由 main 根目錄發布。實際站點設定未查證。

`index.html` 同時持有多種全域狀態，例如 `currentUser`、`currentRole`、`irMyMemberships`、`irAiRoomKeys`。其身份、房間、角色與 AI 模組高度耦合。`play.html` 另有一套模型請求與 JSON 解析，兩處的驗證行為已出現差異。

### 3.2 功能完成程度

「已實作」僅表示找到程式碼。除第 6 節列出的離線測試外，實際部署及 E2E 均待查證。

| 功能 | 程式位置 | 資料庫依賴 | 驗證程度 |
|---|---|---|---|
| 註冊、登入、登出、重設密碼 | `index.html:1009–1016, 4642–4673` | Auth、profiles | 靜態追蹤 |
| 正式角色建立與重投 | `index.html:1284, 4674` 起 | submit_character_with_version、resubmit_returned_character | 靜態追蹤 |
| 公開角色圖鑑 | `loadPublicCharacters()` | character_public_profiles | 有公開投影 |
| 一人一角 | `0002_character_profiles.sql` | characters.owner_id 唯一限制 | 靜態確認 |
| 建立一般副本 | `scripts/create-instance.js:createInstance()` | instances、instance_gm_notes | 多步寫入 |
| 加入、審核、退出 | `applyToInstance()`、`reviewInstanceMember()`、`leaveInstance()` | instance_members、相關 RPC | 有實作，權限待加固 |
| 流程測試 | `addFlowTestPlayer()` | add_flow_test_instance_player | 角色隔離存在落差 |
| 開發者測試 | `create_developer_test_instance`、`play.html` | 測試授權與角色範本 | 契約不一致 |
| 啟動 | `index.html:startInstance()` | instances、劇情 RPC | 一般副本路徑不完整 |
| AI GM | `askRoom()`、`askAi()` | 劇情與提案 RPC | 有直連、解析與提案流程 |
| Gemini | `callModel()`、`askAi()` | 瀏覽器呼叫 Google API | E2E 未驗證 |
| Ollama／LM Studio | `irCallLocalModel()`、`validateAiEndpoint()` | 本機服務 | E2E 未驗證 |
| 地圖移動 | `movePartyTo()`、`move_instance_party` | private.instance_world_states | 有伺服器驗證 |
| 時間 | `advanceGameTime()` | instance_game_clocks、instance_time_logs | 有持久化路徑 |
| 事件 | `evaluate_instance_event_triggers` | instance_story_events、firing 表 | 有觸發與去重機制 |
| NPC 自由對話 | `askAi()`、`on_instance_npc_dialogue_trigger` | 劇情 Runtime | 部分完成 |
| 戰鬥、資源、結算 | `index.html` 戰鬥區、`play.html:906` 起 | 多個 RPC、patches | 有程式碼，重建與 E2E 待驗證 |

## 4. 核心流程追蹤

### 4.1 身份與權限

1. `index.html:4642–4648` 呼叫 `signUp()`。
2. `index.html:1009–1016` 使用 `signInWithPassword()`。
3. `refreshAccount()` 以 `getSession()` 恢復登入，查詢 `profiles.display_name, role`。
4. `onAuthStateChange()` 觸發重新載入；登出清除 AI 設定。
5. 密碼重設使用 `resetPasswordForEmail()` 與 `updateUser()`。

資料庫以 `private.ir_handle_new_user()` 建立 profile，並以 `ir_is_admin()`、`ir_is_super_admin()`、`ir_protect_profile_role_changes()` 管控角色。主要來源為 `supabase/migrations/0001_initial_schema.sql` 與 `20261130000600_establish_account_role_hierarchy.sql`。

前端角色狀態控制介面可見性，授權仍須由 RLS／RPC 保證。快速切換帳號時，`refreshAccount()` 的多個非同步請求可能交錯，需以隔離帳號測試確認。

### 4.2 正式角色

```text
角色表單
  → submit_character_with_version
  → private.ir_submit_character_with_version
  → characters / entries / entry_versions
  → ir_sync_character_review_status
  → ir_sync_character_public_profile
```

`0002_character_profiles.sql` 建立 `characters` 與 `character_public_profiles`，以 `owner_id UNIQUE` 限制一人一角。`0003_character_submission_rpc.sql` 建立公開 RPC wrapper。`0004_fix_entry_rls_recursion.sql` 調整角色投稿的 RLS。`0006_validate_character_portrait.sql` 驗證立繪，`0007_admin_character_portrait.sql` 提供管理員換圖，`0008_returned_character_resubmission.sql` 處理退回重投。

`resubmit_returned_character()` 檢查本人及 returned 狀態，新增版本並重新送審。公開投影提供角色 ID、立繪路徑與副本經歷。房間角色詳情另由 SECURITY DEFINER RPC 回傳較完整資料，需一併審查，見 R1。

文件記載早期角色 RLS 驗證已完成，本次未驗證線上狀態。

### 4.3 建立副本

`scripts/create-instance.js:createInstance()` 先檢查登入、名稱、人數、時長與劇本。一般副本依序插入 `instances` 的 draft、可選的 `instance_gm_notes`，最後更新為 recruiting。若後兩步失敗，可能留下草稿，前端已有部分錯誤提示。

開發者測試呼叫 `create_developer_test_instance()`，由 `20261220200000_create_admin_developer_test_instances.sql` 檢查管理員，建立 private、test_mode=true、max_players=1 的副本及授權紀錄。

### 4.4 加入、審核、退出、重新加入

- `applyToInstance()` 呼叫 `apply_to_instance()`，內部 `private.ir_apply_to_instance()` 檢查身份、副本狀態、封鎖、角色與名額。
- `reviewInstanceMember()` 呼叫 `review_instance_member()`。審核使用資料庫鎖並檢查 GM／管理員權限。
- `leaveInstance()` 呼叫 `leave_instance()`，將席位改為 left。
- `remove_instance_member`、`block_instance_member`、`unblock_instance_member` 管理移除與封鎖。
- `20261219211000_instance_member_blocks_and_reapplication.sql` 處理封鎖及再申請。
- `20261219185233_instance_room_and_single_membership.sql` 以 `ir_assert_user_single_instance_room()`、advisory lock 與 triggers 限制同時參與／管理未結束房間。

`deleteInstance()` 僅允許房主刪除 recruiting 副本，對應 `instance owners delete recruiting instances` policy。外鍵級聯影響需在隔離資料庫驗證。

`instance_gm_notes` 雖名為 GM 備註，最新 policy 與建立頁文字明確允許可讀副本者查看。不得將它視為私密劇本資料；私密資料另有 `scenario_gm_secrets`。

### 4.5 角色綁定與模式隔離

| 模式 | test_mode | is_flow_test | 角色來源 |
|---|---|---|---|
| 一般副本 | false | false | 玩家正式角色 |
| 流程測試 | false | true | 部分加入路徑接受正式角色，部分建立臨時角色 |
| 開發者測試 | true | false | 授權帳號使用測試範本 |

`characters.is_test_character`、`test_instance_id` 與 `owner_id` 應共同決定角色歸屬。

`play.html:238–265` 要求測試角色具有本副本的 `test_instance_id`。`20261218230000_use_instance_scoped_temporary_test_characters.sql:197–209` 的建立函式未填該欄位。後續 `20261219183000_flow_test_player_and_roster.sql:22–28` 有一次性回填，無法替未來新增資料補值。

遊戲頁呼叫 `ensure_flow_test_instance_character`、`select_developer_test_character`，已檢查 migrations 與 patches 中未找到同名定義。已找到 `create_developer_test_character` 與 `add_flow_test_instance_player`。

`20261221190000_force_flow_test_temporary_character.sql` 讓房主建立流程測試玩家時使用臨時角色。`apply_to_instance` 對已有正式角色的流程測試玩家仍可採用正式角色，與遊戲頁的隔離要求衝突。

### 4.6 啟動與 Runtime

`index.html:2778–2845` 的 `startInstance()` 檢查 recruiting 與已核准玩家。非流程測試需呼叫 `previewRoomStory()`，進而呼叫 `get_gm_browser_story_preview_context`。後者只接受指定 GM 的 recruiting、test_mode=true、單人副本。

一般副本因此缺少可用的預檢路徑。流程測試略過預檢。前端先更新 `instances.status` 為 active，再於開發者測試路徑執行 `gm_start_ai_story_runtime`。初始化失敗可能留下 active 但 Runtime 未完成的副本。

`gms update own instances` policy 允許房主直接更新。`ir_guard_instance_test_mode()` 限制旗標變更時機，但未要求管理員身份。狀態轉換與測試旗標的授權應由資料庫完整驗證。

### 4.7 AI GM、Gemini 與本地模型

`index.html:1795` 的 `window.irAIKeys.callModel()` 與 `askRoom()` 負責房間模型呼叫。`play.html:1004` 的 `askAi()` 另有獨立流程。

- Gemini 使用 `models/{model}:generateContent`、`x-goog-api-key`、`systemInstruction` 與 `contents`。
- Ollama／LM Studio 使用本機 OpenAI-compatible `/chat/completions`。常用 Base URL 分別為 `http://127.0.0.1:11434/v1` 與 `http://localhost:1234/v1`。
- 模型請求有 AbortController 逾時，遊戲頁主要為 90 秒，連線測試另有較短逾時。
- `parseAiPlan()` 檢查 JSON、narration、actions 與數量上限。狀態提案交由 RPC 與 GM 審核。
- `append_browser_ai_story_exchange` 可保存由客戶端提供的敘事，不能證明內容確實來自模型。
- `submit_browser_ai_story_proposal`、`review_gm_ai_story_proposal`、`create_ai_story_proposal`、`review_ai_story_proposal` 為主要劇情提案鏈。伺服器需繼續檢查版本與允許的狀態轉移。

`play.html:1108` 呼叫 `submit_browser_ai_check_suggestion`，已檢查 SQL 中未找到同名 RPC。歷史 service-role RPC `create_ai_instance_check_suggestion` 不可直接替代瀏覽器授權。

訓練中心使用 `askTraining()` 與 `scripts/training_ai_api.js:callOpenAiCompatible()`，提供個人規則協助。`draftSkillSpecification()` 限制為本地模型草稿。訓練助理無副本權威寫入流程。

舊 Relay／Worker SQL 包含 `private.ai_workers`、`private.ai_worker_pairing_codes`、`private.ai_worker_instance_grants`、`private.ai_worker_jobs`、`private.ai_worker_job_results`、`private.ai_worker_events` 及 `private.ai_relay_sessions`。現行使用狀態與權限待遠端查證。

### 4.8 地圖、時間、事件

`loadScenarioMap()` 載入劇本地圖；`loadWorldState()` 載入副本狀態，GM 首次載入時可能自動呼叫 `gm_save_instance_world_state`。`get_instance_world_state()` 本身含建立 world state 與 clock 的 INSERT。

`move_instance_party()` 檢查登入、成員、座標、相鄰格、阻擋與戰鬥狀態，鎖定世界狀態。`gm_transition_instance_region()` 驗證出口、目的地與 travel_seconds，記錄地區及時間變化。

`gm_advance_instance_time()` 驗證秒數與原因；`ir_sync_combat_elapsed_time()` 將戰鬥時間增量同步至時鐘與紀錄。

`private.evaluate_instance_event_triggers()` 支援 location、npc_dialogue、elapsed_time、clue_acquired。`private.instance_event_trigger_firings` 的 (instance_id, trigger_id) 唯一限制用於去重。位置、時間、對話與線索觸發由資料庫 trigger 串接。

### 4.9 自由對話與 NPC

`submit_instance_player_action()` 儲存玩家行動後，`askAi()` 組裝上下文並呼叫模型。回覆先寫入共用劇情紀錄，狀態變更則應走提案與核准。

`get_player_instance_story_context()` 回傳目前場景與 revision，未回傳 `runtime.story_state`。`play.html:1034–1041` 卻由該欄位取得 NPC。GM 私有資料由 `get_ai_story_context()` 的 `runtime.gm_context` 與 `runtime.story_state` 提供，`play.html:1042–1055` 部分直接讀取頂層欄位。這會使 NPC 狀態與規則可能未進入模型上下文。

`20261220130000_npc_triggers_from_freeform_roleplay.sql` 依 NPC 名稱及說、問、喊或引號等文字觸發事件。自由對話可輸入，但關鍵字方法可能漏判或誤判。NPC 狀態變更應由已驗證且經 GM 核准的提案完成。

## 5. 安全與資料一致性風險

### R1 — 成員更新可能繞過角色歸屬驗證

**Critical，P0**

`20261130065551_create_instance_core.sql:143–164` 建立 `gms review instance membership` policy 並授予 authenticated UPDATE。該 policy 檢查 GM／管理員，未限制只能更新審核欄位。

`ir_validate_instance_member_insert` 是 BEFORE INSERT trigger。`ir_z_enforce_single_instance_membership` 主要限制房間數量。`20261219223000_private_gm_notes_and_character_details.sql:63–165` 的 `ir_get_instance_room_roster()` 以 SECURITY DEFINER 依 character_id 回傳姓名、背景、屬性、技能與裝備。`character_public_profiles` 公開 character_id。

若部署與此 SQL 一致，房主可能直接改變自己房間的席位角色 ID，再透過房間投影讀取不屬於該席位的角色資料。未利用真實帳號測試。

建議限制直接 UPDATE，將角色綁定及審核集中至受控 RPC，對 INSERT／UPDATE 都驗證歸屬、模式與副本範圍，依觀看身份縮減角色投影。

### R2 — Migration 版本重複

**High，P0**

以下兩個檔案同為版本 20261218210000。

- `supabase/migrations/20261218210000_add_gm_reviewed_npc_state_proposals.sql`
- `supabase/migrations/20261218210000_allow_private_single_player_test_membership.sql`

版本紀錄可能衝突，無法可靠判定已套用順序。先查核既有 migration history 與 schema，再制定向前修復方案。不可直接重跑或任意重新命名已部署檔案。

### R3 — 動態 migration 對空白敏感

**High，P0**

`20261218193000_allow_private_draft_scripts_in_developer_test_runtime.sql:14–20` 尋找 `ev.status = 'published'`。原始 `20261218170000_add_single_player_story_runtime_and_zero_reward_test_mode.sql:122` 使用 `ev.status='published'`。

若依現有函式 body 重建，精確比對可能找不到錨點並拋出例外。此為靜態比對結果，尚未執行 SQL。

### R4 — SQL patches 與正式遷移依賴分離

**High，P0**

`supabase/patches/20261202_add_gm_managed_npc_character_support.sql:8` 建立 `characters.is_npc`；正式 migrations 中未找到同欄位建立語句，但後續函式使用它。

`public.combat_effect_specs`、`public.combat_effect_definitions`、`public.combat_defense_requests`、`private.combat_damage_events`、`private.ai_combat_commands`、`private.skill_execution_reviews` 等物件也在 patches 定義。

前端至少 19 個具名字面值 RPC 的定義僅在 patches 找到，例如 `get_ai_combat_context`、`execute_ai_combat_command`、`resolve_instance_attribute_check`、`validate_skill_execution_spec`。已存在的遠端物件可能掩蓋缺口。

### R5 — 測試角色契約不一致

**High，P0**

`play.html:238–265, 293` 要求角色的 test_instance_id 與副本一致，並呼叫未找到定義的 `ensure_flow_test_instance_character`、`select_developer_test_character`。`20261218230000_use_instance_scoped_temporary_test_characters.sql:197–209` 建立角色時未寫入 test_instance_id。

建議統一角色建立、選擇與修復契約，測試多副本、重新進入及正式角色不受影響。

### R6 — 測試角色來源唯一限制

**High，P1**

`0002_character_profiles.sql:9` 將 `source_entry_id` 設為 UNIQUE。`20261219183000_flow_test_player_and_roster.sql:12` 僅移除 NOT NULL。`ir_create_developer_test_character()` 使用副本 scenario_entry_id 作為 source_entry_id。

已檢查 SQL 中未找到移除該唯一限制的語句。相同劇本建立多個測試角色可能衝突。

### R7 — 一般副本啟動依賴測試專用 RPC

**High，P1**

`startInstance()` 的預檢呼叫 `get_gm_browser_story_preview_context`，而 `20261219160000_add_browser_direct_ai_gm_rpcs.sql` 限定 test_mode=true。`gm_start_ai_story_runtime` 同樣限定測試副本。

需定義一般與測試模式的伺服器狀態機、初始化與安全重試。

### R8 — 狀態轉換依賴前端

**High，P1**

`gms update own instances`、`ir_guard_instance_test_mode()` 與 `startInstance()` 的直接 UPDATE 使預檢與席位條件主要由瀏覽器控制。房主可能跳過正常流程，並可能在 draft 階段變更測試旗標。

建議將模式設定與狀態轉換納入受控 RPC，檢查身份、角色、名額、劇本版本與初始化狀態。

### R9 — NPC 上下文欄位不一致

**High，P1**

`play.html:1034–1055` 與 `20261218235000_active_instance_player_workspace.sql:89–95`、`20261219000300_secure_gm_story_context.sql:77–92` 的回傳結構不一致。模型可能缺少 NPC 位置、關係及已核准狀態。

建議以明確 schema 分離玩家與 GM 上下文，測試 NPC 拒絕、移動、跟隨與位置連續性。

### R10 — 事件比對及 NULL 邊界

**Medium，P1**

`20261220130000_npc_triggers_from_freeform_roleplay.sql:35–50` 使用名稱與對話提示字詞。`20261220150000_add_clue_chained_story_triggers.sql:26–40` 使用 `if not v_match then continue`。缺少必要條件時，SQL NULL 可能使分支未跳過而建立事件。

建議驗證觸發 schema、明確要求比對結果為 true，並測試重複、缺欄位及不符合條件。

### R11 — 玩家取得完整可見場景集合

**Medium，P1**

`get_player_instance_story_context()` 回傳完整 `scenario.player_visible`，其中包含 scenes。若作者將未探索場景內容放入該欄位，玩家可在 API 回覆中提前取得。

依已核准進度與探索狀態投影場景。

### R12 — 玩家地圖回覆保留原始欄位

**Medium，P1**

`get_instance_world_state_player_view()` 在 `20261220055441_add_authoritative_player_fog_view_for_test_gm.sql:37–80` 直接聚合 `t.item`、`l.item`。與一般玩家地圖 RPC 的欄位白名單相比，已探索物件的額外欄位可能隨回覆傳出。

是否已有敏感資料受影響待查證。建議統一欄位白名單。

### R13 — Gemini 金鑰目的地驗證不一致

**Medium，P1**

`play.html:967–979` 限制 Gemini hostname 為 generativelanguage.googleapis.com。`index.html:1797` 對雲端主要要求 HTTPS，未在該處限制 Gemini hostname。

統一 provider 的目的地驗證，避免金鑰送往誤設的端點。

### R14 — 金鑰生命週期與文件不一致

**Medium，P1**

`index.html:1739–1745` 註解宣稱 memory-only，實際將含 key 的 JSON 存入 sessionStorage，並在載入時恢復。登出會清除，但同源程式碼可讀取。

明確定義保存期限、帳號切換清除與 UI 說明。避免將金鑰寫入共享資料庫。

### R15 — 地圖載入伴隨寫入

**Medium，P1**

`get_instance_world_state()` 包含 INSERT，`play.html:556–560` 於 GM 首次載入時自動呼叫 `gm_save_instance_world_state`。

區分查詢、初始化與明確儲存，避免頁面重整帶來意外狀態變更。

### R16 — 共用敘事的來源可信度

**Medium，P1**

`append_browser_ai_story_exchange()` 在 `20261219150000_add_browser_direct_ai_story_exchange.sql` 驗證身份、成員、長度與 request ID，但 `p_ai_response` 由客戶端提供。

共用敘事可能包含任意客戶端文字。需區分玩家輸入、模型草稿、核准敘事與權威事件，並保持狀態變更的獨立驗證。

### R17 — 非同步載入與維護成本

**Low 至 Medium，P2**

`refreshAccount()`、`loadInstanceLobby()`、`refreshAll()` 等函式跨多個全域狀態。快速切換帳號、並行載入與失敗重試的競態需測試。大型內嵌腳本增加修改與回歸成本。

## 6. 測試與部署

### 6.1 現有測試

| 路徑 | 範圍 |
|---|---|
| `scripts/test_training_ai_api.mjs` | OpenAI-compatible adapter 單元測試 |
| `scripts/check-play-page.mjs` | play.html module 語法與靜態 ID |
| `scripts/validate_html.py` | HTML inline JavaScript 語法 |
| `scripts/validate_redesign.py` | UI ID、函式、控制項與 CSS 結構 |
| `docs/testing/SINGLE_PLAYER_STORY_RUNTIME.md` | 單人劇情驗收規格 |
| `docs/testing/FIRST_STORY_AND_COMBAT_TEST_SCENARIO.md` | 劇情與戰鬥測試情境 |
| `docs/ai/SPELL_TECHNIQUE_RUNTIME_TEST_MATRIX.md` | 技能與法術測試矩陣 |

### 6.2 本次實際離線證據

將原始 adapter 與既有測試放入記憶體，僅調整測試的模組載入方式，經 Node stdin 執行。

```text
tests 6
pass 6
fail 0
```

涵蓋 Base URL 正規化、POST 格式、完整 endpoint、遠端 HTTP 拒絕、loopback HTTP、HTTP／JSON 錯誤及模擬網路與逾時。使用模擬 fetch，未呼叫模型。

首次 PowerShell 管線因預設編碼破壞中文正規表示式而失敗。改用 UTF-8 後通過。

以記憶體編譯檢查 inline scripts，對 import 宣告作適應性處理。

| 頁面 | 檢查數 | 結果 |
|---|---:|---|
| index.html | 5 | 未發現語法錯誤 |
| play.html | 1 | 未發現語法錯誤 |
| instance-game.html | 1 | 未發現語法錯誤 |

依 `check-play-page.mjs` 規則在記憶體比對，play.html 有 1 個 module、158 個靜態 ID、0 個重複 ID。此檢查未執行 DOM 或瀏覽器 API。

SQL 靜態掃描結果

- 117 個 migrations、110 個 patches。
- 1 組重複 migration 版本。
- 91 個具名字面值的前端 RPC 名稱。
- `ensure_flow_test_instance_character`、`select_developer_test_character`、`submit_browser_ai_check_suggestion`、`public.admin_set_profile_role` 未找到同名 public 定義。
- 19 個具名 RPC 只在 patches 找到 public 定義。動態 RPC 呼叫未完整納入計數。

### 6.3 CI 與 Pages

`.github/workflows/validate.yml` 在 push、pull_request、workflow_dispatch 觸發，使用 Python 3.12、Node 22，執行

```text
python scripts/validate_redesign.py --base-ref origin/main
python scripts/validate_html.py index.html
python scripts/validate_html.py play.html
```

`validate_html.py` 會建立暫存檔，本次未直接執行。`check-play-page.mjs` 與訓練 AI 測試未列入此 workflow。

README 記載 GitHub Pages 由 main 根目錄發布。未觸發部署，實際部署狀態待查證。CI 成功不能證明資料庫或瀏覽器 E2E 成功。

### 6.4 測試缺口

| 類型 | 必要案例 |
|---|---|
| RLS | anon、玩家 A/B、GM、admin、super_admin |
| 角色隔離 | 跨帳號 ID、跨副本臨時角色、正式角色不變 |
| 副本 | 建立、申請、審核、退出、封鎖、再加入、刪除 |
| 併發 | 最後名額、重複加入、同時啟動 |
| Runtime | 初始化失敗、重試、版本衝突、不重置 |
| Migration | 空環境重建、既有 schema 與 history 對照 |
| AI | Gemini／本地模型逾時、錯誤 JSON、CORS、端點驗證 |
| NPC | 自由對話、拒絕、位置與已核准狀態 |
| 地圖 | 越界、阻擋、迷霧、轉區與時間同步 |
| 事件 | NULL、條件不符、重複與線索鏈 |
| 瀏覽器 | 多帳號、重新整理、斷線、桌面與行動版 |

## 7. 文件與程式碼落差

| 文件 | 落差 |
|---|---|
| README.md | 早期功能限制描述未完整反映後續副本、戰鬥與 AI 程式碼 |
| docs/DATABASE_ARCHITECTURE.md | 主要涵蓋初期 schema 與角色流程 |
| docs/DATABASE_AUDIT.md | 2026-11-30 歷史觀察，無法代表目前線上 schema |
| docs/TEST_INSTANCE_RUNBOOK.md | 描述舊 Node.js Relay 與憑證流程 |
| docs/TEST_INSTANCE_QUICKSTART.md | 已描述 browser-direct，內含歷史測試副本狀態 |
| docs/CLOUD_AI_ORCHESTRATOR_ARCHITECTURE.md | 共享任務協調的完整實作程度待查證 |
| index.html:1740–1745 | memory-only 註解與 sessionStorage 實作不符 |
| index.html:1798–1815 | 預檢送給模型的主要為標題、版本、場景 key 與資料可用標記 |

## 8. 建議修復順序

### P0 — 安全與可重建性

1. 收斂 instance_members UPDATE 權限及角色歸屬驗證。
2. 限制房間角色投影，建立跨帳號隱私測試。
3. 盤點 migration history、重複版本、動態 SQL 與 patches 依賴。
4. 在隔離環境驗證可重建基準，提出既有環境向前修復計畫。
5. 統一測試角色建立、選擇、綁定與 RPC 契約。
6. 驗證所有模式的角色隔離與重試。

### P1 — 核心遊玩完整性

1. 定義三種副本模式的伺服器啟動狀態機。
2. 將啟動與 Runtime 初始化整合，保證失敗可恢復且不重置進度。
3. 解決 source_entry_id 唯一限制與測試角色來源衝突。
4. 統一 AI GM 上下文、NPC 狀態及自由對話流程。
5. 修正事件 NULL、缺欄位與重複判定。
6. 收斂玩家場景與地圖資料投影。
7. 統一 Gemini／本機端點驗證與金鑰生命週期。
8. 分離地圖查詢、初始化及儲存。
9. 補齊 AI 敘事、提案與權威狀態一致性測試。

P1 的正式啟動與整合測試應在 P0 權限及 schema 基準明確後進行。

### P2 — 維護與交付

- 拆分主站身份、房間、角色與 AI 模組。
- 共用 provider adapter 與錯誤處理。
- 增加請求取消及帳號切換競態保護。
- 將既有離線測試納入 CI。
- 更新架構文件、測試手冊及歷史 Relay／Worker 使用狀態清單。

## 9. 建議下一批 Codex 任務

### A. 角色與成員權限

**範圍**：instance_members RLS、角色歸屬與 ir_get_instance_room_roster。

**驗收**：隔離測試中跨帳號讀取與角色錯綁被拒絕，正常審核、退出、移除仍可運作。

**不觸碰**：正式玩家資料、Secrets、正式部署。

### B. Migration 基準

**範圍**：版本重複、動態 SQL、patch 依賴與 schema history 對照。

**驗收**：每個必要物件有來源，隔離空環境可重建，既有環境有經審查的向前處理計畫。

**不觸碰**：正式資料與未經授權的 migration history。

### C. 測試角色隔離

**範圍**：create_developer_test_character、add_flow_test_instance_player、apply_to_instance、play.html。

**驗收**：每個測試角色有正確副本範圍，正式角色保持不變，重複選擇與重新進入正常，RPC 名稱一致。

**不觸碰**：正式角色成長與獎勵資料。

### D. 副本啟動

**範圍**：startInstance、instances 狀態轉換、Runtime 初始化。

**驗收**：一般與測試副本均有明確條件，伺服器驗證身份與席位，初始化失敗可安全重試。

**不觸碰**：正式副本進度、模型金鑰與部署設定。

### E. AI GM 與 NPC

**範圍**：askAi、askRoom、玩家與 GM 上下文 RPC、提案與審核。

**驗收**：NPC 回覆符合已核准狀態，玩家無法取得私密資料，自由對話可持續，狀態變更經權威流程。

**不觸碰**：真實 API 金鑰、正式模型配額、正式劇本。

### F. 地圖與事件

**範圍**：move_instance_party、gm_transition_instance_region、gm_advance_instance_time、evaluate_instance_event_triggers。

**驗收**：不合法移動被拒絕，迷霧投影無私密欄位，NULL 與重複事件不誤觸發。

**不觸碰**：正式副本進度、真實玩家狀態。

## 10. 未驗證與限制

- 未查詢正式 Supabase schema、RLS、grants、migration history 或真實玩家資料。
- 未執行 migration、SQL 寫入或正式資料庫整合測試。
- 未呼叫 Gemini、Ollama、LM Studio 或其他模型 API。
- 未進行真實登入、多帳號瀏覽器 E2E、多人同步或壓力測試。
- 未驗證正式 Pages 站點與部署版本。
- 本次語法與 SQL 比對屬靜態檢查，無法替代完整執行驗證。

## 11. 審查操作紀錄

審查期間未修改專案程式碼、設定或資料庫，未修復問題，未修改玩家、副本、Secrets 或 API 金鑰，未合併或部署。本報告依使用者後續要求新增於既有文件分支。報告以審查快照為基準，後續程式變更需重新驗證。
