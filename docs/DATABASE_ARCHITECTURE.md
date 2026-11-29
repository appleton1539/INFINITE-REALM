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
