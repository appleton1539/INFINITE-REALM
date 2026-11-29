# INFINITE REALM｜無限輪迴

《INFINITE REALM／無限輪迴》TRPG 平台前端原型。

## 使用方式

本專案目前為靜態單頁網站，入口為 `index.html`。可透過 GitHub Pages 發布。

## 目前功能

- 世界背景與無限管理局設定摘要
- 角色資料表與八項屬性 27 點購點草案
- 角色草稿儲存於瀏覽器 localStorage
- 角色資料匯出 JSON
- 預設劇本資料庫
- 劇本投稿草稿（本機 localStorage）
- 依難度區間與類型隨機抽取劇本
- 法術書 Excel 外部連結（OneDrive）

## 重要限制

此版本尚未包含帳號登入、雲端資料庫、多玩家同步、線上投稿審核、GM 權限系統或 AI GM。角色規則中的購點表為目前可確認的原型草案；V1.4 戰鬥、HP／MP 與傷害公式尚未整合。請以正式規則文件為準。

## 法術書

[開啟法術書 Excel（OneDrive）](https://1drv.ms/x/c/c8ffc2ea8aa297f8/IQAQ3owOnTXRRaEpLBp2iKDpARYnNiKEdkhTfzjvTmjZQ14?e=tqNtRw)

## GitHub Pages

在 Repository 的 **Settings → Pages** 中，將 Build and deployment 設為 **Deploy from a branch**，Branch 選 `main`，資料夾選 `/(root)`，再按 Save。

## 中央資料庫（第一階段）

資料庫架構與設定說明：[docs/DATABASE_ARCHITECTURE.md](docs/DATABASE_ARCHITECTURE.md)

Supabase 初始資料庫 migration：[0001_initial_schema.sql](supabase/migrations/0001_initial_schema.sql)

本階段建立完整分類的知識項目／版本資料模型、管理員權限、投稿狀態、批次匯入紀錄、RAG 文件切片與稽核紀錄。SQL 尚待在實際 Supabase 專案執行與測試；目前網站尚未連接資料庫或 AI API。
