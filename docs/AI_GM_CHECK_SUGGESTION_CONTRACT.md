# AI GM 屬性檢定建議 Relay 契約

本文件定義外部 AI Relay 服務接入《INFINITE REALM》屬性檢定建議的介面。Relay 服務端原始碼目前不在此 repository；本文件是接線規格，不代表外部服務已完成整合。

## 設計原則

1. AI GM 先判斷玩家行動是否真的需要正式屬性檢定。
2. 可直接敘述且沒有不確定性的行動，不應建立檢定建議。
3. 若關鍵資訊不足，先提出澄清問題，不要猜測角色能力、場景條件或規則。
4. AI 只建議屬性、目標角色、檢定原因與判斷依據；**不得輸出或決定 DC、骰值、成功率、加值或結果**。
5. DC 由 GM 在遊戲頁檢定面板中設定。只有 GM 採納後，資料庫才會建立正式檢定要求。
6. AI 不得自行更改角色、NPC、線索、目標、地圖或時間；其他劇情狀態仍走既有提案審核流程。

## 模型輸出建議格式

Relay 的模型內部結構化輸出可包含：

```json
{
  "action_classification": "attribute_check",
  "check_suggestion": {
    "character_id": "approved-instance-character-uuid",
    "attribute": "DEX",
    "reason": "角色嘗試在狹窄平台間跳躍",
    "rationale": "行動結果受到角色敏捷與落腳精度影響，且失敗會造成有意義的後果。"
  }
}
```

`action_classification` 建議值：
- `narratable`：可以直接敘述，不需擲骰。
- `attribute_check`：需要屬性檢定，且有明確目標角色與理由。
- `clarification`：資訊不足，先詢問玩家或 GM。

`attribute` 僅允許 `STR`、`DEX`、`CON`、`INT`、`WIS`、`CHA`、`WIL`。角色必須是目前副本已核准玩家席位中的角色。

## Relay 伺服器端寫入

Relay 必須先驗證瀏覽器傳入的 Supabase access token，從已驗證 session 取得真正的 GM user ID；不可採信瀏覽器自帶的 user ID、角色清單、DC 或 base revision。

Relay 取得受信任的 GM 劇情上下文後，應讀取當前 Runtime revision，並驗證目標角色屬於目前副本。只有在模型輸出完整且通過驗證時，才使用 server-side Supabase service-role client 呼叫：

```ts
await supabase.schema('private').rpc('create_ai_instance_check_suggestion', {
  p_instance_id: instanceId,
  p_gm_user_id: verifiedGmUserId,
  p_base_revision: runtimeRevision,
  p_character_id: characterId,
  p_attribute: attribute,
  p_reason: reason,
  p_rationale: rationale
})
```

此函式只授權 `service_role`；`authenticated` 與 `anon` 無執行權限。Service-role key 只能留在 Relay 後端，絕不可放進網頁。

成功回應：
```json
{
  "suggestion_id": "uuid",
  "status": "pending",
  "base_revision": 7
}
```

Relay 將結果放在既有 Chat Completions HTTP response 的 `ir_check_suggestion` 欄位：

```json
{
  "ir_check_suggestion": {
    "status": "pending",
    "suggestion_id": "uuid"
  }
}
```

網頁收到 AI 回覆後會重新整理 GM 檢定建議清單。GM 可自行設定 DC、採納或拒絕。

## 不可做的事

- 不可讓模型提供 DC，亦不可把模型建議的 DC 寫入資料庫。
- 不可讓瀏覽器直接呼叫 private 建議建立函式。
- 不可由 AI 建議直接呼叫 `gm_create_instance_check_request`。
- 不可由 AI 自動擲骰或自動將檢定判定結果寫入劇情。
- 不可在 Runtime revision 不一致時重用舊建議；資料庫會在 GM 採納時將其標記為 `stale`。
- 不可把 GM 私有劇情上下文、隱藏線索或未發現地點放入玩家可見回應。

## 目前支援範圍與限制

- 資料庫目前只允許進行中的 `test_mode=true` 副本建立及審核 AI 檢定建議。
- 目前只支援七種屬性檢定，技能熟練度、情境加值與自動 DC 規則尚未接通。
- 此 repository 目前沒有外部 Relay server 原始碼，因此需在 Relay 專案依本契約實作，並完成 live integration test 後，才能宣稱 AI 已能實際建立建議。
