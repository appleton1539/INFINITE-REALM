# 夜班測試報告

基準為指定分支的工作快照。以下為本機離線執行結果。測試沒有連線正式 Supabase 或模型服務。

| 狀態 | 命令 | 結果 |
|---|---|---|
| PASS | `node --check` 逐一檢查 `scripts/*.js` 與 `scripts/*.mjs` | 全部語法通過 |
| PASS | `python scripts/validate_html.py index.html` | 8 個 script 區塊檢查通過 |
| PASS | `python scripts/validate_html.py play.html` | 2 個 script 區塊檢查通過 |
| PASS | `node scripts/check-play-page.mjs` | module 語法通過，158 個靜態 ID 無重複 |
| PASS | `node --test scripts/test_training_ai_api.mjs scripts/test_ai_endpoint.mjs scripts/test_ai_key_lifecycle.mjs scripts/test_instance_start.mjs scripts/test_story_flow.mjs` | 15 通過，0 失敗 |
| PASS | `python scripts/test_night_shift_database.py` | 7 項靜態測試通過 |
| PASS | `python scripts/check_night_shift_database.py` | 掃描完成，發現重複版本、缺少宣告與僅 patch 定義的 RPC |
| PASS | `python scripts/check_static_site.py` | 7 頁、7 個本機 script／stylesheet 參照及 version.json 通過 |
| BLOCKED | `python scripts/validate_redesign.py --base-ref origin/main` | 本機沒有 git 與 origin/main |
| PASS | 以 GitHub 讀取的 main 索引快照代替 `read_base_file` 執行同一驗證邏輯 | 18 個區段、376 個 ID、159 個函式保留，CSS 括號平衡 |
| BLOCKED | `psql -f supabase/tests/member_binding_isolation.sql` | 無 psql／隔離 Supabase 與合成 fixtures，未執行 |
| BLOCKED | 兩份 SQL 草案的 PostgreSQL 語法、RLS、RPC、trigger 與 migration 重建測試 | 缺少隔離 PostgreSQL／Supabase |
| NOT RUN | 真實登入、多帳號瀏覽器、手機版與多人同步 | 需要隔離環境及瀏覽器測試 |
| NOT RUN | Gemini、Ollama、LM Studio 真實連線 | 未取得模型服務／使用者憑證 |
| NOT RUN | 正式部署及正式資料庫操作 | 任務禁止 |

## 模擬測試涵蓋範圍

- 端點測試拒絕偽造 Gemini 網域、遠端 HTTP、含帳密或查詢參數的 URL。
- 金鑰測試檢查舊金鑰清除與新設定不含金鑰。
- 啟動測試使用模擬 RPC，涵蓋預檢失敗、有效初始化回應與無效回應。現行開發者啟動仍先更新 active，初始化失敗可留在 active。
- 劇情測試執行遊戲頁的 `askAi` 與解析器，以模擬模型和 RPC 驗證自由輸入、NPC 上下文、事件提案、下一輪場景快照與服務失敗。場景核准由測試 fixture 模擬，未執行資料庫事件觸發器。
- SQL 測試只比對草案結構。角色 A/B、GM 與跨副本授權須在隔離資料庫實測。

## 測試修正紀錄

首次 `test_story_flow.mjs` 的失敗案例為 FAIL。原因是 Node VM 與測試程式的 TypeError 來自不同執行環境，未符合頁面的 `instanceof` 判斷。注入相同 TypeError 建構子後重跑 PASS。初次前端變更腳本定位縮排失敗，修正定位後重跑成功。
