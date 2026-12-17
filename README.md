# INFINITE REALM｜無限輪迴

《INFINITE REALM／無限輪迴》TRPG 平台前端原型。

## 使用方式

本專案目前為靜態單頁網站，入口為 `index.html`。可透過 GitHub Pages 發布。

## 前端介面更新（2026-11）

- 首頁採用星際主視覺與明確的主要行動入口。
- 導覽依探索、角色、管理分組；窄螢幕使用可橫向滑動的導覽列。
- 統一卡片、表單、按鈕、標籤、提示框與資料表的視覺樣式。
- 目前所在頁面會在導覽列標示；加入鍵盤焦點樣式、跳至主要內容連結與減少動態效果偏好支援。
- 規則書新增全文關鍵字搜尋、自動章節索引與搜尋結果定位，規則內容仍由資料庫已發布版本提供。
- 這次只調整前端版面與互動呈現，不更動既有 Supabase 資料模型、RLS 或投稿流程。

## 目前功能

- 世界背景與無限管理局設定摘要
- 角色資料表與八項屬性 27 點購點草案
- Supabase Auth 帳號註冊、登入、登出與忘記密碼／重設密碼流程
- 角色創建直接寫入 Supabase（一般玩家送交審核，管理員直接發布）
- 劇本投稿直接寫入 Supabase（一般玩家送交審核，管理員直接發布）
- 管理員審核中心：核准發布或退回草稿
- 個人提交紀錄與狀態查詢
- 正式發布劇本從 Supabase 載入至劇本資料庫與隨機抽取
- 角色資料匯出 JSON
- 預設劇本資料庫
- 預設劇本與未登入前的本機草稿仍由前端保留
- 依難度區間與類型隨機抽取劇本
- 法術書 Excel 外部連結（OneDrive）

## AI 功能主流程

訓練中心的個人助理與副本 GM Relay 是兩條獨立流程；個人 API 設定不會提供給 GM Relay。

```mermaid
flowchart TD
    U[使用者在訓練中心輸入問題] --> P{個人 Provider}
    P -->|OpenAI-compatible| O[瀏覽器以 Bearer key 呼叫設定的 Chat Completions endpoint]
    O --> T[遠端 HTTPS；HTTP 僅限 localhost／loopback，服務需允許網站來源 CORS]
    P -->|Ollama／LM Studio| L[瀏覽器呼叫使用者本機模型服務]
    T --> R[訓練助理顯示文字回覆]
    L --> R
    R --> N[不讀取遊戲資料庫，不執行副本動作]

    G[副本 AI GM 請求] --> A[驗證登入與副本授權的 GM Relay]
    A --> M[GM 主機的本地模型]
    M --> C[Relay 驗證提案並交由既有權威執行流程]
```

## 重要限制

目前已完成網站與 Supabase 的第一階段連線：帳號登入、角色／劇本提交、審核佇列與正式劇本讀取。尚未完成角色正式卡片查詢／編輯、GM 權限介面、完整規則瀏覽、AI RAG 與 AI GM。角色規則中的購點表為目前可確認的原型草案；V1.4 戰鬥、HP／MP 與傷害公式尚未整合。請以正式規則文件為準。

## 法術書

[開啟法術書 Excel（OneDrive）](https://1drv.ms/x/c/c8ffc2ea8aa297f8/IQAQ3owOnTXRRaEpLBp2iKDpARYnNiKEdkhTfzjvTmjZQ14?e=tqNtRw)

## GitHub Pages

在 Repository 的 **Settings → Pages** 中，將 Build and deployment 設為 **Deploy from a branch**，Branch 選 `main`，資料夾選 `/(root)`，再按 Save。

## 免費營運政策

本專案採用免費額度優先與混合式降級策略，不自動升級付費方案。詳見[免費營運與額度不足降級政策](docs/FREE_OPERATION_POLICY.md)。

## 中央資料庫（第一階段）

資料庫架構與設定說明：[docs/DATABASE_ARCHITECTURE.md](docs/DATABASE_ARCHITECTURE.md)

Supabase 初始資料庫 migration：[0001_initial_schema.sql](supabase/migrations/0001_initial_schema.sql)

本階段建立完整分類的知識項目／版本資料模型、管理員權限、投稿狀態、批次匯入紀錄、RAG 文件切片與稽核紀錄。SQL 已在 Supabase 專案執行；網站使用 Supabase publishable key 與 RLS，未將 service_role key 放入前端。網站需部署至 HTTPS 網域並在 Supabase Auth 設定允許的 Redirect URLs；密碼重設信會返回目前網站網址。


## 第二階段：角色資料與隱私

- 每個帳號限一名角色，投稿必須附角色立繪。
- 已建立專用角色資料表、角色投稿 RPC、審核狀態同步與安全公開資料投影。
- 新增「我的角色資料」頁面；角色本人可查閱完整資料，其他玩家只可取得公開立繪及允許公開的副本經歷欄位。
- 最高管理員可在審核中心管理正式角色立繪；更換時必須填寫原因，資料庫會寫入稽核紀錄。
- 公開角色圖鑑不再傳送角色姓名、屬性、技能、裝備、背景等完整資料。
- 資料庫遷移與驗證細節見 [資料庫架構](docs/DATABASE_ARCHITECTURE.md)。


### 主神空間控制台
- 新增主神空間控制台首頁，以輪迴者識別卡為核心，呈現帳號權限、角色狀態與連線狀態。
- 周圍設施入口連結至既有劇本、隨機抽選、角色圖鑑與世界情報頁面。
- 交易市場、個人空間、組織中心、醫療與訓練中心先以未開放狀態呈現，待資料模型與權限流程完成後再啟用。
- 已加入行動版響應式配置；角色與帳號狀態由現有 Supabase 資料載入，不虛構尚未存在的資產數值。


## 第三階段：角色退回修正與重新投稿

- 「我的角色」頁面在角色狀態為 returned 時，顯示管理員退回原因與角色 JSON 編輯區。
- 玩家可修改角色姓名及完整 JSON 角色資料；立繪可沿用原圖或上傳新圖。
- 重新投稿呼叫受限 RPC，建立下一個不可覆寫的版本並重新送交審核。
- 提交成功後角色狀態回到待審核；不會建立第二名角色，也不會提前公開。
- 需在已部署的 HTTPS 網站登入後，使用實際退回角色帳號測試完整流程。
