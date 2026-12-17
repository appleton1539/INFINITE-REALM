# 治療術（SPELL-HOL-002）

- 來源種類：spell
- 來源 ID：SPELL-HOL-002
- 正式名稱：治療術
- 階級：C
- 類型：即時治療
- 規格版本：database rule revision 2
- 實作狀態：specified（validator-valid；待獨立審核；尚未開放執行）

## 原始描述

C 級基準消耗 12 MP，單體回復 14 HP；若需治療更多 HP，應使用更高階法術或延長施法時間。不可超過目標最大 HP。

## 執行規格

- 消耗：MP 12；戰鬥 AP 2（沿用施法入口預設，待獨立審核）。
- 目標：由本場 GM 選擇一名有效、存活的參戰角色。
- 距離／視線：原始描述未提供數值，由 GM 確認目標合法性；AI 不得自行推測距離。
- 治療量：固定 14 HP。原文直接指定 14 HP，故不使用資料表中的通用屬性公式替換。
- 上限：實際回復量不得超過目標最大 HP。
- 死亡：不得復活正式死亡角色。
- 重複請求：同一施法紀錄、目標及元件只結算一次；重試回傳既有結果，不重複治療。
- 執行者：沿用既有 `apply_skill_effect_component` → instant heal resolver。
- 啟用條件：必須由不同於提交者的管理員核准 exact spec revision；核准前 `execution_allowed=false`。

## 機器可讀元件

- `effect_key: heal`
- `component_key: healing`
- `runtime.effect_type: heal`
- `runtime.amount: 14`
- `resolved_parameters.source_id: SPELL-HOL-002`
- `missing_fields: []`
- `execution_allowed: false`

## 驗收案例

1. 有效目標目前 HP 低於最大 HP：最多回復 14 HP。
2. 目標剩餘缺失 HP 少於 14：只回復至最大 HP。
3. 目標已正式死亡：拒絕施加治療。
4. 同一施法元件重試：不重複治療。
5. 未經獨立審核：啟用閘門拒絕執行。
