# INFINITE REALM V0.0.22 更新摘要

## 建立副本表單

- 登入狀態優先顯示帳號個人資料中的暱稱；未設定暱稱時再使用登入名稱。
- 選取已發布劇本後，將劇本資料庫的 `structured_data.intro` 或摘要帶入可編輯的「副本簡介」。
- 新增 GM 私人備註欄位，與公開副本簡介分開保存。
- 私人備註使用獨立資料表及 RLS，只有該副本 GM 可讀寫，不會出現在玩家可見副本資料。
- 建立遇到 RLS 拒絕時，頁面會提示應套用的 migration。

## 資料庫 migration

- 新增 `supabase/migrations/20261219173500_add_private_instance_gm_notes.sql`。
- Migration 允許登入使用者建立自己的公開副本草稿，並明確禁止一般建立流程設定 `test_mode`。
- Migration 建立 GM 私人備註表與 owner-only RLS policies。
- 此 migration 尚未部署到遠端 Supabase；請先套用後再測試建立副本和儲存私人備註。

## 版本

- 集中版本檔 `version.json` 更新為 `0.0.22`。
