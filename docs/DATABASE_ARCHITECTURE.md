# INFINITE REALM｜資料庫架構與第一階段

## 本階段目標
先建立可靠的正式規則資料來源，讓 AI 只能引用已發布版本；完整預留角色、法術、技能、裝備、劇本、世界、勢力、物品、NPC 與變更紀錄。

## 技術組合
- Supabase Auth：帳號登入。
- PostgreSQL：結構化資料。
- Supabase Storage：匯入文件與附件。
- pgvector：規則文件語意檢索。
- GitHub：程式碼、SQL migration、版本控制。

## 核心資料表
- profiles：使用者角色（admin / gm / player）。
- entries：知識項目主檔，category 覆蓋完整資料分類。
- entry_versions：不可覆寫的版本紀錄；draft / review / published / archived。
- import_jobs：批次匯入任務與錯誤報告。
- knowledge_chunks：文件切片、向量、來源版本。
- audit_logs：管理操作稽核紀錄。

## 權限原則
1. 新註冊使用者預設 player。
2. 使用者只能建立自己的 draft / review 投稿。
3. 只有 admin 能發布、修改正式版本、管理向量索引與匯入紀錄。
4. 未登入者只能讀取 published 資料。
5. 前端不得持有 service_role key。
6. 不直接覆寫正式版本；修正時建立新版本，保留舊版本。
7. GM 目前可參與遊戲與提出資料，沒有正式資料發布權。

## 第一階段執行順序
1. 建立 Supabase 專案。
2. 在 SQL Editor 執行 supabase/migrations/0001_initial_schema.sql。
3. 建立第一個帳號後，從 Supabase Auth 使用者頁面取得 UUID，再以 SQL 將該帳號設為 admin（SQL 範例已放在 migration 尾端註解）。
4. 建立 Storage bucket ir-knowledge，先設為 private；上傳原始規則文件。
5. 匯入規則資料時，先全部標記 draft，管理員核對來源與版本後才發布。
6. 建立 RAG 匯入程序：抽取文字 → 切片 → 產生 embedding → 寫入 knowledge_chunks，且每個 chunk 必須連回 entry_versions。
7. AI 查詢只檢索 published 版本；回答附上 entry title、version_label 與來源段落。

## RAG 查詢守則
- 一般規則問題：只查 published。
- 問草稿／投稿：才查 draft / review，並明確標記未確認。
- 問歷史版本：查詢指定版本，不混入現行規則。
- 查無資料：明確回報資料庫缺少正式依據，不可自行補規則。
- 相互矛盾：列出衝突版本與來源，停止自行裁定。

## 第一批建議匯入資料
1. 角色創建規則（必須確認最新版本）。
2. 屬性與檢定規則（STR / DEX / CON / INT / WIS / CHA / LUK / WIL）。
3. HP、MP、傷害與戰鬥規則（以最新正式版本為準）。
4. 運氣系統與骰子干涉倍率。
5. 死亡、復活與永久死亡規則。
6. 法術等級、法術欄位定義與法術清單。
7. 劇本規則、難度與任務結構。

注意：目前掌握的部分規則仍可能是草案或早期版本。不得將 27 點購點、HP/MP 暫定公式等未確認內容自動標記為 published。

## 本次 migration 的限制與待辦
- vector(1536) 是預設 embedding 維度；若日後改用其他模型維度，需同步調整欄位與索引。
- 尚未建立 embedding 產生器、文件解析器、前端管理介面或 AI API。
- profiles 的第一位 admin 必須由專案擁有者手動提升；不可允許使用者自行修改 role。
- 正式上線前需在測試專案驗證 RLS、權限提升流程與查詢效能。


## 角色資料模型（第二階段，已部署）

- `characters`：每個帳號最多一筆正式角色紀錄，以 `owner_id UNIQUE` 強制一人一角；完整角色 JSON、立繪路徑及審核狀態存放於此表。
- `character_public_profiles`：只保存允許公開的立繪路徑、副本名稱清單及參與次數，不保存姓名、屬性、技能、背包或背景。
- `characters` 啟用 RLS；本人及最高管理員可讀取，只有最高管理員可直接更新。一般玩家透過受限 RPC 投稿，不可直接寫入角色表；投稿 RPC 會檢查立繪物件確實存在於本人資料夾。
- `submit_character_with_version`：公開 Data API wrapper，僅 authenticated 可執行；內部呼叫 private schema 的安全提交程序，檢查登入身份、立繪路徑所有權及一人一角限制。
- 角色審核狀態由 `entry_versions` 同步至 `characters`；核准後由資料庫 trigger 更新安全公開資料投影。
- 一般公開查詢不得讀取 `entries`／`entry_versions` 中的角色完整內容；角色本人與管理員仍可依 RLS 讀取。公開角色圖鑑改查 `character_public_profiles`。
- 立繪 Storage 公開讀取政策只依安全公開資料投影判斷；一般玩家上傳仍限制在本人 UUID 資料夾。最高管理員可透過管理介面更換正式立繪，資料庫會驗證管理員身份、上傳物件所有權、必填原因，並寫入 audit_logs。
- 舊資料回填規則：每個帳號優先保留最新的已發布角色；若沒有已發布角色才採用待審核版本。其他草稿仍留在原投稿歷史，不刪除。

### 已部署 migration

- `0002_character_profiles_privacy.sql`
- `0003_character_submission_rpc.sql`
- `0004_fix_entry_rls_recursion.sql`
- `0005_character_policy_tuning.sql`
- `0006_validate_character_portrait.sql`
- `0007_admin_character_portrait.sql`
- `0008_returned_character_resubmission.sql`

### 已完成驗證

- 匿名角色完整資料查詢：0 筆。
- 匿名安全公開角色資料：2 筆。
- 一般玩家可讀自己的角色：1 筆；不可讀另一帳號角色：0 筆。
- 匿名無法執行角色投稿 RPC；authenticated 可執行。
- 角色與公開資料表均已啟用 RLS。


## 角色退回後重新投稿（第三階段，已部署）

- 玩家角色被退回時保留原角色列與原始投稿版本，不釋放一人一角名額。
- 玩家重新投稿透過 `public.resubmit_returned_character` RPC；只能操作本人且狀態為 `returned` 的角色。
- RPC 驗證立繪必須存在於本人 `character-images` Storage 資料夾，並確認同一角色沒有另一個待審核版本。
- 每次重投稿建立新的 `entry_versions` 版本（v2、v3…），不覆寫舊版；角色狀態回到 `pending`，正式公開投影仍不會提前開放。
- 重投稿寫入 `audit_logs`，保留前後狀態與版本識別。
- 公開 RPC 僅授權 authenticated；private 實作拒絕匿名、非本人、非退回狀態及不合法立繪。
