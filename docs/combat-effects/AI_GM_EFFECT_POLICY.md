# AI GM 特殊效果執行政策

## 唯一可信來源

AI 必須依照下列順序檢索：
1. 使用玩家／GM 提供的明確 spell_id 或 technique_id。
2. 查詢 `combat_effect_specs` 的 source_kind、source_id。
3. 讀取對應效果模組。
4. 檢查 implementation_status。
5. 驗證 mechanics 中執行所需欄位完整。


## 共用效果字典檢索（新增強制步驟）

來源規格若含 `mechanics.effect_components[]`，AI 必須逐一讀取每個元件的 `effect_key)，並查詢 `public.combat_effect_definitions`：
1. 精確比對 `effect_key)。
2. 讀取該效果的 `definition`、`mechanics)、`required_parameters) 與 `prohibited_interpretations)。
3. 將來源規格的參數與共用效果必要欄位逐項比對。
4. 任一必要欄位缺失時，整個該效果元件不得執行；不得用其他法術／戰技的參數補齊。
5. 多效果複合技能必須逐元件處理，例如焰湧同時含燃燒與破甲，兩者各自檢查抵抗、持續時間與結算條件。

### 防禦概念的強制區分

- `armor_break)：降低護甲減傷。
- `armor_penetration)：忽略部分護甲減傷。
- `armor_ignore)：指定傷害跳過護甲減免。
- `defense_break)：降低指定防禦方式的有效值。
- `defense_bypass)：只跳過明確列出的防禦判定。
- `shield_penetration)：只作用於護盾吸收。

這些 key 不得互相替代。一般效果不得突破無敵、EX或概念級防禦。

## 執行閘門

- implemented：可以提出 RPC 執行請求；仍由資料庫重新驗證所有條件。
- specified：規格存在，但執行器未完成，只能描述待執行提案。
- partially_implemented：不得執行完整效果；只允許已明確標示且經 RPC 支援的子效果。
- needs_specification：要求 GM 裁定，禁止自行解釋。
- gm_only：只能由 GM 明確裁定；AI 不可代替 GM 決定。
- deprecated：拒絕使用。

## 不可違反

AI 不得：
- 自行擲骰或宣稱隨機結果。
- 自行決定命中、抵抗成功、傷害、治療量或護盾容量。
- 自行補上缺少的 MP/AP 成本、距離、範圍、持續時間、抗性、觸發次數或疊加規則。
- 把不同狀態（恐懼、混亂、凍結、麻痺、失衡、束縛）混成同一效果。
- 把描述性詞語（輕微、較高、短暫、適當）轉成自創數值。
- 對 Boss、EX、世界級存在自行放寬或突破規則。
- 在資料庫沒有對應效果記錄時，憑語意相似度套用其他法術／戰技的機制。

## 缺資料時的回覆格式

```json
{
  "status": "needs_gm_adjudication",
  "source_kind": "spell",
  "source_id": "SPELL-ID",
  "missing_fields": ["resistance_attribute", "duration_rounds"],
  "proposed_action": null,
  "reason": "正式效果規格未提供必要欄位，禁止 AI 推測。"
}
```

## 執行責任分離

AI：解析意圖、檢索規則、產生結構化提案、說明結果。

伺服器：驗證擁有權／回合／AP／MP／距離／目標／骰點、執行效果、寫入紀錄。

GM：裁定未規格化效果、場景特殊條件、EX／劇情級例外。
