# 夜班第二輪修正紀錄

程式與草案提交 [b6e0d1ad](https://github.com/appleton1539/INFINITE-REALM/commit/b6e0d1addcd3c67b53b337c6b025bf27cfb23ec1)。

## 修正與證據

| 問題 | 根因與檔案 | 驗證 |
|---|---|---|
| 流程測試跳過 Runtime | `index.html:startInstance` 以 `!test_mode` 直接導向遊戲頁。改為三模式共用 `scripts/instance_start.js` 與原子 RPC 草案。 | PASS，`node --test scripts/test_instance_start.mjs scripts/test_instance_start_modes.mjs`，模擬三模式及失敗 |
| active 後初始化失敗 | 前端先更新狀態再呼叫初始化。新 `start_instance_with_runtime` 草案鎖列、建立 Runtime、更新狀態。重試回傳既有 revision。 | PASS，前端模擬及靜態檢查。BLOCKED，資料庫交易與併發 |
| 無劇本流程範本 | 現有 Runtime 要求非空 scenario_version_id。新建流程測試需選已發布劇本。既有未綁定副本拒絕啟動。 | PASS，未綁定路徑測試；實際建立頁互動 NOT RUN |
| 舊角色寫入路徑 | `ir_apply_to_flow_test_instance` 曾另建角色。草案改委派統一申請，所有席位 UPDATE 由 trigger 驗證。 | PASS，`python scripts/test_round2_contracts.py`。BLOCKED，RLS 與 RPC 實測 |
| 舊測試角色無所有權證據 | 對照表可能缺資料。`supabase/tests/inspect_test_character_ownership.sql` 提供唯讀核對。 | NOT RUN，未連線資料庫。須以稽核與授權紀錄人工核准 |
| NPC 上下文 | 玩家頁讀取不存在的狀態欄位。草案只投影明確公開且同場景的 NPC，前端讀取該投影。 | PASS，`node --test scripts/test_story_flow.mjs`，使用模擬資料 |
| AI 端點及失敗 | 檢查 Gemini、Ollama、LM Studio 請求與錯誤。 | PASS，模擬 fetch。真實連線 NOT RUN |

## 尚未完成

- SQL 草案尚未在 PostgreSQL 執行。舊角色回填、權限、鎖與回滾必須先完成隔離驗收。
- 新前端需要兩份草案的契約。未經審查與隔離驗證，不可直接部署。
- 一般副本的 AI 提案及部分檢定 RPC 仍有既有模式限制。玩家 NPC 公開清單缺失時保持空白。
- 完整命令與結果見 [測試報告](NIGHT_SHIFT_TEST_REPORT.md)。PR #32 保持未合併，等待 GPT 審查。
