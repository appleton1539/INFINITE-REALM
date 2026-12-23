# INFINITE REALM 測試策略

## 證據規則

每筆測試記錄版本、環境、命令、預期與實際結果。PASS 僅用於實際執行且通過，FAIL 表示執行失敗，BLOCKED 表示缺少環境或權限，NOT RUN 表示未執行。使用模擬資料、fetch 或 RPC 的測試須標明模擬範圍。禁止將靜態字串比對當成 SQL 執行證據。

## 分層驗證

| 層級 | 方法 | 門檻 |
| --- | --- | --- |
| 靜態 | HTML 內嵌 JS、腳本語法、重複 ID、SQL 版本與 RPC 簽章清單 | 無語法錯誤；所有不一致有明確處置 |
| 單元 | Node 測試供應商端點、金鑰生命週期、輸出格式與錯誤 | 無網路也可重現，敏感值不出現在錯誤或日誌 |
| SQL | 空隔離庫重播 migrations、升級演練、查詢實際函式與權限 | 無重複版本及缺失依賴，檢查 RLS、GRANT、search_path 與 trigger |
| 整合 | 隔離 Supabase Auth 或等效身分環境執行 RPC 與資料列測試 | A/B/GM 權限矩陣及三模式全部通過 |
| 端到端 | 多瀏覽器工作階段、桌面與手機、網路失敗注入 | 建立至恢復可完成，錯誤有可操作回饋 |
| 供應商 | 授權測試環境實連 Gemini、Ollama、LM Studio | 分別記錄成功、失敗與端點類型，遮蔽金鑰 |

## 安全與資料庫案例

1. 合成 A、B、GM 及未登入身分。A 可讀自己的角色，不能直接或經 roster、其他 SECURITY DEFINER RPC 取得 B 的私人欄位。
2. A 不可綁定 B 的角色；GM 不可直接更新成員角色。逐一測試審核、重新申請、角色選擇、成員移除與重入。
3. 正式角色與測試角色不得混用。兩個流程測試或開發者測試副本不可共用臨時角色；缺少所有權對照時應拒絕並回報。
4. 以 anon、authenticated、GM 身分驗證表權限、RLS、函式 EXECUTE 及 trigger。檢查函式擁有者、固定 search_path、所有公開寫入入口與參數型別。
5. 舊資料只用合成快照演練分類與回填。來源不明、重複或衝突的資料列出人工核對清單。正式資料檢查或修改須另行授權。

## 啟動與 Runtime

一般、流程測試、開發者測試各驗證建立、選角、審核、啟動、重連。測試初始化中途失敗時不留下 active 半成品，並行啟動只建立一份 Runtime，重試保留場景、事件與版本。覆蓋缺劇本、缺 S0、非法模式組合、角色不合規及網路回應遺失。現有 Runtime 與副本狀態衝突時應要求人工核對。

## 故事、AI 與多玩家

模擬自由輸入、NPC 回覆、條件觸發、GM 審核、場景更新與重連。測試重播及並行觸發，確認未授權資訊、虛構物品、數值覆寫與未驗證戰鬥結果不能寫入。測試錯誤 JSON、逾時、401、429、CORS 及本機服務離線。檢查場景、位置、時間、可見 NPC 與已發生事件的上下文。

本機測試分別確認 loopback、瀏覽器來源與 HTTPS 限制。真實供應商需使用獨立授權的測試金鑰及端點，金鑰不寫入檔案、截圖、測試輸出或 CI 日誌。

## 現有測試與缺口

- main 已執行 `node --test scripts/test_training_ai_api.mjs`，PASS 6 項，使用模擬 fetch。
- main 已執行 `node scripts/check-play-page.mjs`、`python scripts/validate_html.py index.html`、同命令的 play.html 與 create-instance.html，均 PASS。
- main 已對三個 scripts/*.js 檔執行 `node --check`，PASS。
- PR #32 已執行 `node --test scripts/test_ai_endpoint.mjs scripts/test_ai_key_lifecycle.mjs scripts/test_instance_start.mjs scripts/test_instance_start_modes.mjs scripts/test_story_flow.mjs scripts/test_training_ai_api.mjs`，PASS 26 項，包含模擬 RPC 或 fetch。
- PR #32 已執行 `python scripts/test_round2_contracts.py` 與 `python scripts/test_night_shift_database.py`，PASS 6 與 7 項，均為靜態契約。
- 隔離 PostgreSQL 與 Supabase 權限實測為 BLOCKED。此環境沒有可用資料庫或容器。SQL 語法、遷移與權限均未實際驗證。
- 真實 AI、雙人瀏覽器、部署與正式資料核對均為 NOT RUN。

## CI 與發佈門檻

先執行無秘密的靜態及單元測試，再以可拋棄環境執行 SQL 與整合測試。對資料庫部署採人工審核、備份及向前修復演練。測試失敗時保留去識別日誌與重現步驟。發佈檢查包含靜態路徑、版本相容、金鑰掃描、回退及恢復演練。正式部署與資料操作須獨立核准。
