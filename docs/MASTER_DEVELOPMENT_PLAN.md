# INFINITE REALM 主開發藍圖

## 目的與基準

目標是多人可共同遊玩、可恢復進度、由不同 AI 協助敘事的無限流 TRPG 平台。這份文件定義工作順序與驗收門檻。程式現況與證據見 [系統盤點](MASTER_SYSTEM_AUDIT.md)，測試見 [測試策略](MASTER_TEST_STRATEGY.md)，風險見 [風險登錄](MASTER_RISK_REGISTER.md)。

基準為 main `bc75daceef1507ad94b82099b111827b53199432`，PR #32 頭為 `55e3ee536cf1f1e5521c79c870a44574339886d6`。PR 尚未合併，應先完成隔離環境驗證。AGENTS.md 位於 PR 分支，main 該路徑未找到。本規劃沿用其中分支隔離、測試誠實及保護資料原則。所有 SQL 修正採新的向前 migration，先盤點部署紀錄及備份，禁止改寫已部署歷史。

## A. 安全與資料庫架構

- 現況：已有 Supabase RLS、RPC、trigger 及多層修補。PR #32 提出成員綁定與 Runtime SQL 草案。
- 問題：角色讀取投影、SECURITY DEFINER 權限與不同來源的遷移順序仍需驗證。舊測試角色未必有可信所有權對照。
- 檔案：`supabase/migrations/20261130065551_create_instance_core.sql`、`20261219223000_private_gm_notes_and_character_details.sql`、`supabase/drafts/20261222000000_member_binding_forward.sql`、`supabase/drafts/20261222000001_preserve_story_runtime_forward.sql`（後兩者屬 PR）。
- 依賴：部署版本清單、現有角色資料來源證據、隔離 PostgreSQL 與 Supabase Auth 模擬環境。
- 風險：跨帳號讀寫、過度授權、舊資料錯誤回填。拒絕來源不明的綁定並保留人工核對。
- 驗收：A/B/GM 身分矩陣通過，拒絕未授權讀寫，所有公開 RPC 及 trigger 的權限、search_path、角色歸屬均經實測；合法審核與重入仍可用。
- 測試：隔離 SQL 權限測試、RPC 契約比對、舊資料唯讀核對與回填演練。
- 前置：取得可信 schema 版本與已部署 migration 清單；正式資料核對需另行授權，禁止自動修正玩家資料。

## B. 玩家、角色及副本管理

- 現況：已有登入、角色建立、審核、邀請、加入、退出及測試角色選擇介面。
- 問題：一般、流程測試、開發者測試的角色生命週期分散，缺少完整的跨模式重入與刪除驗證。
- 檔案：`index.html` 的角色及副本管理、`scripts/create-instance.js`、`scripts/instance-character-details.js`、`play.html` 的 `renderTestCharacterPicker`、`supabase/migrations/20261218230000_use_instance_scoped_temporary_test_characters.sql`。
- 依賴：A 的所有權及成員契約，角色狀態與副本模式定義。
- 風險：測試角色誤綁正式副本、跨副本共用、GM 代換他人角色。
- 驗收：三模式各自建立、選擇、審核、退出及重入均恢復正確角色；不合規選擇明確拒絕。
- 測試：A/B/GM 角色矩陣、雙副本並行、移除後重新申請與刪除保護。
- 前置：A 通過，舊測試角色分類與來源有核對結論。

## C. 副本啟動、運行、存檔及恢復

- 現況：main 有啟動與故事 Runtime 呼叫；PR 提議統一啟動 RPC 與前端模式判斷。
- 問題：main 的 active 更新與初始化分離，流程測試可能跳過初始化；失敗或重試可能造成狀態不一致。
- 檔案：`index.html` 的 `startInstance`、`play.html` 的 `openInstance`、`scripts/instance_start.js`（PR）、上述 Runtime 草案。
- 依賴：A/B 的身分及角色綁定、劇本版本及已存在的 Runtime 狀態。
- 風險：重複啟動覆寫進度、半完成狀態、重複事件。
- 驗收：三模式啟動原子完成或明確失敗；並行與重試保留既有場景、事件及進度；重連可恢復。
- 測試：隔離交易、併發啟動、失敗注入、已有 Runtime 重試、重新登入。
- 前置：確認實際 Runtime schema、劇本版本契約與舊資料相容策略。

## D. AI GM 核心及多 AI 串接

- 現況：瀏覽器具 Gemini 與 OpenAI 相容端點呼叫，含 Ollama、LM Studio 使用途徑。舊 Relay 有資料庫契約，尚需確認可運作的 worker。
- 問題：提示組裝與供應商呼叫分散；端點、金鑰、逾時及回應驗證須統一。瀏覽器本機連線受 CORS 與安全來源限制。
- 檔案：`index.html` 的 `previewRoomStory`、`play.html` 的 `askAi`、`scripts/training_ai_api.js`、`scripts/ai_endpoint.js`（PR）。
- 依賴：C 的場景狀態、角色可見性、供應商設定與使用者授權。
- 風險：金鑰外洩、提示注入、私人資料傳送至供應商、偽造模型回覆。
- 驗收：統一介面可替換供應商；錯誤可見、逾時可控、金鑰不落日誌或持久儲存；輸出僅作建議並經伺服器驗證。
- 測試：離線契約、惡意輸入、失敗與逾時；另以授權測試帳號進行各供應商實連並保存去識別證據。
- 前置：C 狀態契約固定，使用者提供獨立測試端點及金鑰才可實連。

## E. NPC、事件、探索、戰鬥及劇本

- 現況：已有劇本編輯、觸發器、NPC 狀態提案及大量戰鬥相關 SQL 與 UI。
- 問題：部分 RPC 僅存在 patches 或靜態搜尋未找到定義；觸發與 AI 提案的權威邊界需整合驗證。
- 檔案：`play.html` 的 `renderGmProposals`、`renderActiveEventHub`，`supabase/migrations/20261220120000_add_authoritative_script_event_triggers.sql`、`supabase/patches/20261203_add_ai_combat_context_and_command_executor.sql`。
- 依賴：A 的授權、C 的 Runtime、D 的結構化提案。
- 風險：AI 虛構獎勵、重複觸發、越權變更角色或戰鬥結果。
- 驗收：事件依明確條件且只觸發一次；NPC 對話遵循可見記憶與關係；檢定及戰鬥結果由可信規則決定。
- 測試：自由行動到 NPC 對話、事件觸發、GM 審核及狀態更新的合成流程；拒絕不存在的物品與數值修改。
- 前置：確認 patches 的部署定位及完整 RPC 簽章，再逐步啟用功能。

## F. 地圖、時間、物品、角色成長

- 現況：地圖、區域移動、遊戲時間與角色資源已有介面及 SQL 支援。
- 問題：地圖投影、探索狀態、時間及道具變更需確認在重連與多玩家下保持一致。
- 檔案：`play.html` 的 `movePartyTo`、`transitionRegion`、`advanceGameTime`、`loadWorldState`，`supabase/migrations/20261220054821_expose_discovered_scene_keys_in_world_state.sql`。
- 依賴：C 的持久狀態、E 的事件條件、角色資源的權威更新契約。
- 風險：隱藏區域洩漏、重複領取、競爭更新造成進度遺失。
- 驗收：可見地圖符合身分；移動、時間與道具變更經伺服器驗證並能恢復；成長需有可追溯規則。
- 測試：探索權限、同時移動、重播請求、資源上下界、重載比對。
- 前置：定義狀態版本與交易邊界，確認成長規則。

## G. UI、手機版及沉浸感

- 現況：有首頁、遊戲頁、建立副本頁、角色明細及響應式樣式。
- 問題：大型內嵌腳本使載入與錯誤處理難以追蹤，手機與雙人同步缺少自動化證據。
- 檔案：`index.html`、`play.html`、`create-instance.html`、`styles/redesign.css`、`scripts/instance-character-details.js`。
- 依賴：B/C 的狀態契約與 D/E/F 的可用資料。
- 風險：假載入、重複提交、金鑰顯示與無障礙操作問題。
- 驗收：桌面與手機可完成完整流程，載入階段與真實結果一致，失敗可重試，鍵盤可操作。
- 測試：瀏覽器跨尺寸與雙帳號流程、網路中斷、重複點擊及鍵盤操作。
- 前置：先固定核心流程，保留現有正常版面，逐頁改善。

## H. 自動化測試、整合與部署

- 現況：已有 HTML/JS 檢查及 GitHub Actions；PR 增加離線契約測試。
- 問題：現有 CI 無法證明真實 RLS、migration 重播、瀏覽器與模型連線。
- 檔案：`.github/workflows/validate.yml`、`scripts/validate_redesign.py`、`scripts/check-play-page.mjs`、PR 的 `scripts/test_*.mjs` 與 SQL 草案檢查。
- 依賴：隔離資料庫、測試身分、測試環境與獨立的發佈權限。
- 風險：測試假陽性、部署使用錯誤 schema、測試憑證進入前端。
- 驗收：分層 CI 記錄實際結果；migration 可從空庫重播並驗證升級路徑；部署前可回退且不含秘密。
- 測試：參照測試策略的單元、SQL、整合、E2E 與部署前清單。
- 前置：建立可拋棄的隔離環境及 CI 權限，正式部署由另行核准的流程處理。

## 優先任務與階段門檻

1. G0 固定基準，盤點已部署 migration、RPC 與 PR #32 差異，建立隔離測試環境。輸出版本與未知項目清單。
2. G1 先處理 A/B。驗證所有權、RLS、RPC、舊資料來源及重入。未通過不得進入正式資料變更。
3. G2 處理 C。驗證三模式、原子啟動、冪等與恢復，通過後固定 Runtime 契約。
4. G3 處理 D/E。建立供應商介面、提示與提案驗證、事件及 NPC 流程。真人模型測試另列證據。
5. G4 處理 F/G。補足多人狀態一致性、手機與可及性測試，逐頁改善。
6. G5 完成 H 的整合門檻與發佈演練。每階段獨立 PR、測試報告與回退方案，人工審查後才進入下一階段。

每階段遵守功能分支、不得合併或部署的任務限制。遇到既有資料來源不明、RPC 契約不明或需要正式寫入時，記錄 BLOCKED 並繼續獨立工作。
