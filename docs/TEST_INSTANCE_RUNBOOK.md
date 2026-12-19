# 開發者測試副本啟動手冊

本手冊用於啟動「灰燼下的第七號觀測站｜開發者單人測試」。目前測試路徑使用 GM 主機上的 Node.js Relay 與 Ollama；AI Worker 是可選擴充，**不需要先部署 AI Worker Edge Function** 才能進行第一場測試。

## 目前測試資料檢查

- 副本 ID：`13b2168c-fd3f-45d8-9508-c75255b14a24`
- 模式：`test_mode=true`
- 名額：1
- 啟動條件：恰有一名已核准玩家
- 劇本：`灰燼下的第七號觀測站`，目前版本 `v0.7-dev`
- 起始場景：`S0`
- 劇本 GM 私有資料：已建立獨立資料列
- 啟動前狀態：招募中；尚未建立 Runtime

## 1. 啟動 Ollama

在 Windows PowerShell 確認 Ollama 服務及模型：

```powershell
ollama list
Invoke-RestMethod http://localhost:11434/api/tags
```

目前測試模型 ID：

```text
hf.co/gguf/Qwen3.5-2B-GGUF:Q4_K_M
```

若模型尚未下載：

```powershell
ollama pull hf.co/gguf/Qwen3.5-2B-GGUF:Q4_K_M
```

## 2. 設定並啟動 GM Relay

需要 Node.js 20 或更新版本。請在 repository 根目錄開啟另一個 PowerShell 視窗，設定本次終端機環境變數。下列 Supabase publishable key 與 secret key 請從 Supabase 專案設定自行取得；**不要貼到聊天、GitHub、網站前端或任何公開位置**。

```powershell
$env:IR_RELAY_INSTANCE_ID = "13b2168c-fd3f-45d8-9508-c75255b14a24"
$env:IR_SUPABASE_URL = "https://rblbxkupztphkehhzojr.supabase.co"
$env:IR_SUPABASE_PUBLISHABLE_KEY = "<你的 Supabase publishable key>"
$env:IR_SUPABASE_SECRET_KEY = "<你的 Supabase secret/service-role key>"
$env:IR_MODEL_BASE_URL = "http://127.0.0.1:11434/v1"
$env:IR_MODEL_ID = "hf.co/gguf/Qwen3.5-2B-GGUF:Q4_K_M"
$env:IR_ALLOWED_ORIGINS = "https://appleton1539.github.io"
$env:IR_RELAY_REQUIRE_STORY_CONTEXT = "true"
$env:IR_AI_WORKER_MODE = "disabled"
node .\gm-ai-relay\server.mjs
```

Relay 預設監聽 `127.0.0.1:8787`。在另一個 PowerShell 視窗確認：

```powershell
Invoke-RestMethod http://127.0.0.1:8787/health
```

回應中的 `instance_id` 必須是上面的測試副本 ID。Relay 只應綁定 loopback；不要把 Ollama 的 11434 port 對外公開。

## 3. 在網站設定 GM Relay 與模型

以測試副本指定 GM 帳號登入網站，開啟副本大廳，在該測試副本的「AI GM｜本副本專用」區：

1. API 協定選擇「Ollama 本地模型」。
2. Base URL 設為 `http://127.0.0.1:11434/v1`。
3. 模型 ID 設為 `hf.co/gguf/Qwen3.5-2B-GGUF:Q4_K_M`。
4. 按「暫存金鑰並啟用 AI 模式」（本地模型不需要 API Key）。
5. GM Relay 網址設為 `http://127.0.0.1:8787`。
6. 在「GM｜個別 Relay 憑證管理」選擇 GM 自己，核發 GM 憑證，複製一次性顯示的 64 位憑證。
7. 將該憑證貼入「個人 Relay 憑證」欄位。

Relay 憑證與模型 API Key 都不應提交到資料庫或 repository。Relay 的 Supabase secret key 只留在執行 Relay 的 PowerShell 環境。

## 4. 預檢並啟動

點擊「預檢 AI 並啟動測試副本」。網站會依序：

1. 以 GM 身分呼叫 Relay，讀取劇本與獨立 GM 私有資料。
2. 要求模型回報完全一致的劇本標題、版本與場景 key。
3. 確認劇本包含 S0 起始場景。
4. 預檢通過後才把副本狀態改為 active。
5. 呼叫 Relay 初始化 S0 Runtime，然後讀回 Runtime 狀態確認成功。

若第 1–3 步失敗，副本會保持招募中，不會留下半啟動狀態。若副本已 active 但 Relay 在第 5 步中斷，請恢復 Relay 後按「初始化／檢查劇情 Runtime」重試；初始化為冪等操作，不會重置既有進度。

## 5. 進入遊戲並完成第一輪測試

1. 由 GM 開啟「副本進行中」頁面，確認場景顯示 S0。
2. 確認角色資料、地圖、探索迷霧與遊戲時間載入正常。
3. 在 GM AI GM 區送出一段不涉及戰鬥的簡單行動，例如「我觀察外部對接口周圍是否有人活動，並留意任何異常聲響。」
4. 確認 Relay 回傳敘事，且對話交換保存到資料庫。
5. 若 AI 提出劇情狀態更新，確認它先進入 GM 提案審核，不會自行改寫 Runtime。
6. 確認重新整理頁面後，場景與對話仍存在。

## 已知限制

- 此啟動流程驗證直接 Relay + Ollama 的第一場測試，不代表多 Worker 已連線。
- AI Worker Edge Function 目前尚未部署；Worker 配對與分工可在基本遊戲循環成功後再測。
- 戰鬥、多人同步、長時間斷線恢復仍需獨立 E2E 測試。
- 測試副本固定零獎勵，不應使用正式副本結算流程。
