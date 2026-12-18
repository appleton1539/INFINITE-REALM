# AI GM 場景裁定紀錄資料表

## 已部署結構

資料表：`public.ai_gm_adjudications`

| 欄位 | 用途 |
|---|---|
| instance_id | 限定裁定所屬副本 |
| encounter_id | 可選，關聯戰鬥 |
| created_by | 建立紀錄的登入使用者 |
| ruling_key | 可供同一副本比對的裁定識別鍵 |
| subject | 裁定事項 |
| missing_rule | 資料庫未記載的缺漏 |
| known_facts | 本次採用的已知事實陣列 |
| decision | 結構化最終裁定 |
| scope | 適用角色、目標、物件、區域或事件 |
| effective_until | 有效期間／終止條件 |
| source_context | 當時上下文快照 |
| rule_version_snapshot | 當時引用規則版本 |
| status | final／superseded／revoked |
| supersedes_id | 被本筆裁定取代的舊紀錄 |

## 安全政策

- RLS 已啟用。
- 只有副本 GM 可新增及更新裁定。
- 已核准／有效副本成員與該副本 GM 可讀取。
- anon 無任何權限。
- 不提供刪除政策，保留稽核軌跡。
- JSON 欄位有型別限制，避免把非陣列／非物件寫入相應欄位。

## Relay 讀取

AI GM Relay 在載入有效戰鬥上下文後，會以目前請求者 JWT 讀取同一副本最近 20 筆 `status=final` 的裁定，附加至 `context.ai_gm_prior_rulings`。

System prompt 指示模型：
- 相同適用範圍且沒有新事實時維持既有裁定一致。
- 不得跨副本套用。
- 既有場景裁定不能覆蓋明確資料庫規則。

## 尚未完成的寫入流程

目前資料表及讀取端已就緒，但 Relay 尚未將模型輸出解析成獨立的 ruling object，也未呼叫安全寫入 RPC。因此目前**不會自動保存新產生的 AI 場景裁定**。

此外，新增政策目前限副本 GM 建立紀錄；玩家提出場景裁定時，需由 GM 核准／記錄，或下一階段設計一個由 Relay 以受限 service credential 寫入、但必須驗證該副本有效成員與輸入上下文的安全 RPC。不得直接把 service-role key 放進前端。
