# 效果執行前規格驗證器

## 目的

建立共用效果執行器的 fail-closed 前置關卡。此函式只讀取並驗證來源規格，不建立或套用角色狀態。

## 允許執行的必要條件

來源規格必須同時符合：

1. `combat_effect_specs.implementation_status = 'implemented'`
2. 來源 `mechanics.execution_allowed = true)
3. 存在指定的 `effect_components[].component_key`
4. 元件 `execution_allowed = true)
5. 元件明確提供空陣列 `missing_fields: [])
6. 元件明確提供 `effect_key)，且對應 `combat_effect_definitions`
7. 元件提供 `resolved_parameters` 物件
8. `resolved_parameters` 必須包含共用效果定義的全部 `required_parameters`，且值不可為 null 或空字串

不得從技能名稱、分類或敘述推測缺失的 effect_key 或參數。

## 函式與權限

- 函式：`private.ir_get_executable_effect_component(uuid, text)`
- 使用 `SECURITY INVOKER`（未宣告 SECURITY DEFINER）
- `search_path` 固定為空，所有資料表均使用完整 schema 名稱
- 撤銷 `PUBLIC`、`anon`、`authenticated` 的 EXECUTE 權限
- 僅供後續可信伺服器端 RPC 內部呼叫；呼叫端仍必須自行驗證 GM／遭遇／角色權限

## 本次測試

對下列七筆來源執行驗證，全部因 `implementation_status = needs_specification` 被拒絕：

- BOW-005 穿甲箭
- KAT-006 破甲居合
- SWR-004 破勢斬
- MAR-007 鐵布衫
- SPELL-FIR-002 火焰射線
- SPELL-FIR-008 烽火連城
- SPELL-FIR-010 烈焰風暴

額外測試：

- 建立暫時測試規格（交易內建立後立即刪除），完整的 burning 測試元件可通過驗證。
- 同一測試規格中缺少任一 required_parameters 的元件被拒絕。
- 測試資料已刪除，正式規格資料未被修改。

權限驗證：

- anon：無 EXECUTE
- authenticated：無 EXECUTE
- postgres：可供可信內部函式呼叫

## 尚未完成

這個驗證器不是效果套用器。尚未將其接入 `cast_character_spell`、武器傷害或戰技流程；目前沒有任何上述來源因本次變更而變成可執行。下一步需先把各來源的 `resolved_parameters` 填齊並經規則審核，再開發依 effect_key 分派的套用 RPC。
