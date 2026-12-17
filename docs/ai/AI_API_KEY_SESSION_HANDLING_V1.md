# AI API Key 工作階段管理 v1

## 設計決議

- 副本房間各自輸入自己的 API Key；金鑰只作用於該副本房間。
- 訓練場另有獨立 API Key 欄位，不與副本房間共用。
- 未輸入金鑰時維持手動模式，現有手動擲骰、判定、戰鬥與 GM 操作不受影響。
- 金鑰只保存在目前頁面的 JavaScript 記憶體（Map／變數），不寫入 localStorage、sessionStorage、Cookie、Supabase、GitHub、角色資料或聊天紀錄。
- 使用者退出該房間／訓練場 AI 模式時，立即清除該範圍的金鑰與模式旗標。
- 登出時清除所有副本及訓練場金鑰。重新整理、關閉頁面或更換裝置會自然失去記憶體內容，必須重新輸入。
- 輸入欄位使用 password type，並關閉 autocomplete；啟用後會清空輸入框，金鑰只留在記憶體。
- 不將金鑰寫入 console、錯誤訊息或持久化儲存。只有使用者在訓練中心明確傳送問題時，OpenAI-compatible 模式才會將金鑰放入 Bearer header，直接送到使用者設定的 endpoint；Ollama／LM Studio 不傳送此金鑰。

## 前端介面

- 進行中副本卡片：對該副本已核准玩家、該副本 GM／管理員顯示「AI GM｜本副本專用」區塊。
- 訓練中心：顯示獨立「AI 訓練助理」金鑰欄位。
- 每個區域均提供啟用與退出／清除按鈕。
- 金鑰欄位與模式狀態由 window.irAIKeys 管理；沒有提供讀取金鑰的 getter。

## 目前實作狀態與限制

【已實作】副本房間與訓練場的金鑰輸入 UI、頁面記憶體暫存、啟用／退出旗標、退出時清除、登出清除。訓練中心個人 AI 助理支援 OpenAI-compatible Chat Completions；金鑰只在使用者明確發送訊息時，送往設定的服務端。

【尚未實作】Anthropic、Gemini、自訂協定的推論 Adapter 與金鑰有效性預先驗證。AI GM Relay 不使用訓練中心的個人 Provider 設定。

OpenAI-compatible 服務須允許網站來源的 CORS；遠端 API 必須使用 HTTPS，只有 localhost／loopback 可使用 HTTP。啟用只保存目前頁面狀態，不代表服務已連線；第一次傳送訊息才會發出請求。訓練助理不讀取遊戲資料庫，也不執行副本動作。

## 後續串接要求

1. OpenAI-compatible API Key 僅能由使用者明確操作觸發的訓練助理請求使用；不可寫入資料庫或日誌。
2. 模型輸出必須轉為結構化行動，再由既有伺服器 RPC／規則引擎驗證權限、回合、AP、MP、位置、目標與技能。
3. AI 不得直接修改 HP、MP、AP、屬性、狀態或戰鬥紀錄。
4. 若未輸入金鑰、金鑰無效或模型服務中斷，必須回退至手動 GM／手動操作，不可阻擋既有遊戲流程。
