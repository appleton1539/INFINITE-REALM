# 夜班變更紀錄

## 第二輪修正紀錄

程式與草案提交 [b6e0d1ad](https://github.com/appleton1539/INFINITE-REALM/commit/b6e0d1addcd3c67b53b337c6b025bf27cfb23ec1)。文件另行提交，見 PR #32。

- `index.html`、`scripts/instance_start.js` 統一三模式啟動，移除直接 active 更新。
- `create-instance.html`、`scripts/create-instance.js` 讓新流程測試選擇已發布劇本。
- `supabase/drafts/20261222000001_preserve_story_runtime_forward.sql` 提出原子啟動、GM 預檢與最小 NPC 投影。未執行。
- `supabase/drafts/20261222000000_member_binding_forward.sql` 將舊流程申請 RPC 導向統一驗證，保留合法重加入。
- 新增 `supabase/tests/inspect_test_character_ownership.sql` 唯讀核對草案，擴充 `member_binding_isolation.sql` 合成角色測試。
- 新增 `scripts/test_instance_start_modes.mjs`、`scripts/test_round2_contracts.py`，更新啟動及 AI 模擬測試。

本輪提交 SHA 可由本檔 GitHub 歷史與 PR #32 提交清單查閱。所有變更只在指定工作分支。

## 第一輪歷史紀錄

工作分支 `docs/ai-collaboration-bootstrap`。基準 `38bc546805eb2c3d037e8e86ab9e3e4b0ddce04a`。歷史 migrations 未改動。

## 1. 成員與測試角色草案

提交 [44ca5ace](https://github.com/appleton1539/INFINITE-REALM/commit/44ca5ace57d353244bf545479104418539580043)

- `supabase/drafts/20261222000000_member_binding_forward.sql`
- `supabase/tests/member_binding_isolation.sql`
- `scripts/check_night_shift_database.py`
- `scripts/test_night_shift_database.py`

提出角色歸屬、名單投影及測試角色修復草案，新增 SQL 與靜態測試。尚未套用。

## 2. 遊戲頁與模型

提交 [486f5c52](https://github.com/appleton1539/INFINITE-REALM/commit/486f5c522e5c855d4447e83c544b86f03a985ea3)

- `index.html`、`play.html`
- `scripts/ai_endpoint.js`、`scripts/test_ai_endpoint.mjs`
- `scripts/test_story_flow.mjs`

統一端點驗證，移除遊戲頁自動錯綁修復，修正 GM Runtime 上下文來源。加入模擬自由行動與失敗測試。

## 3. 啟動回應

提交 [bb03d080](https://github.com/appleton1539/INFINITE-REALM/commit/bb03d0804556c388709e6e3f22d0f52fd8c7110e)

- `index.html`
- `supabase/drafts/20261222000001_preserve_story_runtime_forward.sql`
- `scripts/test_instance_start.mjs`

初始化前檢查既有 Runtime，確認回應後才導向遊戲頁。資料庫鎖定及防重置僅在草案中。

## 4. 金鑰生命週期

提交 [7a1e5132](https://github.com/appleton1539/INFINITE-REALM/commit/7a1e51322017c831fb8d7ed819e36cac987fc60c)

- `index.html`、`play.html`
- `scripts/test_ai_key_lifecycle.mjs`
- `scripts/check_static_site.py`

清除舊 sessionStorage 金鑰，僅保留非秘密設定。保持 HTML 原有 LF 換行。新增靜態資產檢查。

## 5. 測試角色歸屬補強

提交 [81803848](https://github.com/appleton1539/INFINITE-REALM/commit/818038481780fb888ab361e2cc1d9e3700ae0085)

- `supabase/drafts/20261222000000_member_binding_forward.sql`
- `scripts/test_night_shift_database.py`

草案新增使用者／副本／臨時角色對應表及讀取限制。既有資料需人工核對後另行設計回填。

## 6. 交付文件

本次文件提交包含本檔與 `NIGHT_SHIFT_REPORT.md`、`NIGHT_SHIFT_TEST_REPORT.md`、`NIGHT_SHIFT_DATABASE_REVIEW.md`。提交 SHA 可由本檔的 GitHub 歷史及 PR 提交清單查閱。
