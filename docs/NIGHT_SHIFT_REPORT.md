# INFINITE REALM 夜班工程報告

## 第二輪修正與交付

**部分完成，等待 GPT 獨立審查。** 本輪保留 SQL 草案狀態，隔離 PostgreSQL 尚未驗證。

- `index.html:startInstance` 不再直接更新 active。三種模式均呼叫 `start_instance_with_runtime`。RPC 草案鎖定副本、驗證席位、寫入 Runtime 後於同一交易更新狀態。重試保留既有場景與 revision。
- 流程測試先前會跳過 Runtime，且舊範本沒有劇本。新建流程測試需選已發布劇本。既有未綁定副本會明確拒絕啟動，需人工決策處理。沒有改動既有副本。
- `play.html` 修正玩家 NPC 投影讀取。SQL 草案僅投影場景明確列出的 NPC 位置與狀態；缺少公開清單時保持空白。GM 私有上下文仍限房主。
- 新版前端依賴兩份草案的契約。未套用草案前，啟動 RPC 不可用。草案尚不可上線，應先完成 schema、權限與資料回填驗收。
- 一般副本的 AI 提案與部分檢定 RPC 仍有既有 test_mode 限制／缺口，完整遊玩 E2E 待驗證。未擴大修改戰鬥與事件引擎。
- 未執行正式 Supabase 查詢或寫入、migration、真實模型連線、部署或合併。

第二輪問題清單見 [第二輪修正紀錄](NIGHT_SHIFT_ROUND_2.md)。命令與結果見 [測試報告](NIGHT_SHIFT_TEST_REPORT.md)，逐一 RPC 審查見 [資料庫審查](NIGHT_SHIFT_DATABASE_REVIEW.md)。下一步由 GPT 審查草案與合成資料隔離驗證。

## 第一輪歷史紀錄

## 結論

**部分完成。** 已提交前端安全修正、離線測試、資料庫修復草案與驗證方案。P0 的資料庫修復尚未在 PostgreSQL 驗證，不能視為完成或上線。所有工作留在 `docs/ai-collaboration-bootstrap`，未合併或部署。

## 根因與完成範圍

| 任務 | 狀態 | 結果 |
|---|---|---|
| A 角色安全 | 部分完成 | 草案驗證席位、角色、使用者與副本，限制名單投影。既有 migration 已撤銷 authenticated 的直接 UPDATE，先前 R1 對直接更新的推論需據此修正。正式 grants 待查。 |
| B Migration | 部分完成 | 掃描 117 份 migration、110 份 patch。確認重複版本、動態字串修改與 RPC 缺口。未改寫歷史。向前草案尚待隔離驗證。 |
| C 測試隔離 | 部分完成 | 草案新增測試角色所有權對照、建立時寫入副本 ID，並限制流程測試使用專屬角色。遊戲頁移除自動錯綁修復，改為明確拒絕。舊資料需審核回填。 |
| D 啟動 | 部分完成 | 前端檢查 Runtime 回應，失敗時停止導向。初始化前讀取既有狀態，避免重設。草案加入資料庫鎖定與冪等檢查。一般副本仍缺完整伺服器啟動契約。 |
| E AI GM | 部分完成 | 修正 GM Runtime 上下文來源及 NPC 篩選，統一 Gemini／本地端點驗證。模擬自由輸入、對話、場景提案與失敗。實際事件觸發、戰鬥及玩家可見 NPC 投影未完成驗證。 |
| F 網頁 | 部分完成 | 金鑰只留在頁面記憶體，舊 sessionStorage 金鑰在讀取時清除。頁面語法與靜態資產通過。手機與桌面實際互動未測。 |
| G 品質 | 部分完成 | 執行離線語法、單元、模擬啟動／劇情、SQL 靜態與靜態網站檢查。詳細狀態見 [測試報告](NIGHT_SHIFT_TEST_REPORT.md)。 |

## 修改與交付

- `index.html`、`play.html` 的角色驗證、AI 設定、上下文與啟動回應處理。
- `scripts/ai_endpoint.js` 與各 `scripts/test_*.mjs`、資料庫掃描及靜態網站檢查。
- `supabase/drafts/20261222000000_member_binding_forward.sql` 與 `20261222000001_preserve_story_runtime_forward.sql`。兩份草案均未套用。
- `supabase/tests/member_binding_isolation.sql` 為限定隔離環境的測試草案。
- 本報告、[變更紀錄](NIGHT_SHIFT_CHANGELOG.md)、[測試報告](NIGHT_SHIFT_TEST_REPORT.md)、[資料庫審查](NIGHT_SHIFT_DATABASE_REVIEW.md)。

各階段 commit SHA 與檔案見變更紀錄。文件提交與後續修訂可由 GitHub 提交歷史查閱。

## 未完成與風險

1. **P0** 取得遠端 schema／grants／history 的唯讀證據，先在隔離環境驗證 SQL 草案與回填方案。既有資料可能缺少測試角色所有權，直接套用會阻止合法席位操作。
2. **P0** 解決重複 migration 版本、patch 依賴與動態 SQL 錨點，建立可重建的基準。現有草案無法修正歷史 migration runner 的版本衝突。
3. **P1** 設計一般副本的授權啟動 RPC 與原子 Runtime 初始化。現行開發者流程仍可能先標記 active，後續初始化失敗。前端預檢也仍依賴測試專用契約。
4. **P1** 補齊玩家可見 NPC／場景投影、事件 NULL 邊界與去重測試、地圖時間一致性、檢定 RPC 與戰鬥 patch 契約。模型提案仍須由伺服器驗證及 GM 核准。
5. **P2** 執行實際瀏覽器、不同螢幕尺寸、帳號切換與網路中斷測試。模型連線及 CORS 尚未驗證。

## 需要 GPT 決策

- 確認既有測試角色的可信歸屬來源、回填與不一致資料的處置流程。未核准前不修改既有角色。
- 決定重複版本與 patches 的基準策略，依實際部署歷史制定方案。
- 審查一般副本啟動狀態機、玩家可見 NPC 欄位與模型提案的授權邊界。
- 核准隔離資料庫環境後，驗證兩份 SQL 草案及回滾計畫，再決定是否建立正式 migration。

## 操作邊界

未修改 main、Secrets、API 金鑰或正式資料。未執行 SQL 寫入、migration、模型 API 或正式部署。沒有真實 Supabase、Gemini、Ollama 或 LM Studio 成功連線的證據。
