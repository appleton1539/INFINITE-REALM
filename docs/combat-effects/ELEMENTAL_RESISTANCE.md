# 元素抗性與傷害分類計算契約

更新日期：2026-12-02

## 已裁定規則

元素抗性採固定階級百分比制：

| 階級 | 資料鍵 | 抵抗比例 | 傷害承受倍率 |
|---|---|---:|---:|
| 弱抗 | weak | 25% | 0.75 |
| 普通 | normal | 0% | 1.00 |
| 抗性 | resistant | 50% | 0.50 |
| 強抗 | strong | 75% | 0.25 |
| 免疫 | immune | 100% | 0.00 |

多來源抗性採相乘制：最終傷害 = 原始傷害 × 各來源承受倍率。DOT 每次 tick 重新讀取當前抗性。

## 五種傷害分類

| 分類 | 規則 | 防禦處理 |
|---|---|---|
| 物理傷害 `physical` | 由物理攻擊造成 | 只套用平面護甲減傷，不套元素抗性 |
| 魔法傷害 `magic` | 由魔法造成，必須指定元素或 `non_elemental` | 套用相應元素抗性百分比，不套物理護甲 |
| 真實傷害 `true` | 無視防禦 | 無視護甲、抗性、護盾，直接扣 HP |
| 百分比傷害 `percentage` | 依技能指定的目標數值基準及百分比計算 | 先算出原始傷害，再依技能指定的底層分類結算 |
| 效果傷害 `effect` | 由異常狀態、持續區域或其他效果造成 | 必須指定底層傷害分類；燃燒等仍套用其對應防禦 |

傷害分類與元素是兩個維度。效果傷害是傷害來源／觸發方式分類，必須保留底層分類，不可藉此繞過防禦。

## 百分比傷害基準

使用者裁定由技能自行指定基準。計算 helper 目前支援 `current_hp`、`max_hp`、`current_mp`、`max_mp` 及 STR／DEX／CON／INT／WIS／CHA／WIL／LUK。每個技能必須在可信技能規格中指定基準與百分比。小數傷害取整規則尚未裁定，helper 暫保留 numeric 精度。

## 資料庫計算核心

- `private.elemental_resistance_tiers` 保存五種固定階級。
- `private.ir_calculate_elemental_resistance(jsonb,text,numeric)` 計算多來源元素抗性。
- `private.ir_calculate_typed_damage(jsonb,text,text,numeric,numeric)`：
  - physical：只套護甲。
  - magic：只套元素抗性；non_elemental 不套元素抗性。
  - true：回傳 `bypass_shield=true`。
  - effect／percentage：必須先解析底層分類或百分比基準。
- `private.ir_resolve_percentage_damage(jsonb,text,numeric)` 依指定基準計算百分比原始傷害。
- `spell_cast_logs.spell_spec_snapshot`：由 INSERT trigger 在資料庫端擷取當時最新的技能規格快照，包含 spec ID、來源、階級、規則版本、implementation 狀態、mechanics 與時間戳；客戶端不能指定快照，建立後不可修改。沒有對應技能規格時保留 NULL。
- 新增唯讀驗證器 `private.ir_get_trusted_spell_damage_contract(uuid)`：依成功施法紀錄讀取不可變的伺服器端技能規格快照，檢查來源、implementation_status、execution_allowed、missing_fields、元件狀態、傷害分類、元素、百分比基準及 runtime 格式。它不接受客戶端傷害值、不扣血、不消耗護盾、不建立傷害事件。這是技能規格快照，尚不是已解析的動態傷害 runtime。
- 新增驗證器與計算 helper 均位於 private schema，撤銷 public／anon／authenticated EXECUTE 權限，供受信任伺服器端函式內部呼叫。

## 已執行測試

- 物理 100、護甲 20 → 80。
- 火焰魔法 100、弱抗 × 強抗 → 18.75；不套護甲。
- 真實傷害 100 → 100，回傳 bypass_shield=true。
- 最大 HP 120 的 25% → 30。
- authenticated／anon 無法直接執行新 helper。
- 目前資料庫 0 筆 spell_cast_logs，且 0 筆 combat_effect_specs 為 implemented；因此尚無實際成功施法可供驗證器做真實資料測試。這是預期 fail-closed 狀態。

## 尚未完成與限制

- 新 typed helper 尚未接入一般攻擊、法術直接傷害、DOT／效果傷害的正式扣血流程。
- 真實傷害尚未在正式入口實際跳過護盾。
- 百分比傷害尚未接入可信技能規格的正式執行器；上限／最低值及取整規則未定。
- 效果傷害尚未接入完整效果 resolver。
- 法術傷害入口目前仍未開放新 typed damage 執行：目前 0 筆已實裝法術規格，且尚未建立每次施法的動態數值解析器。快照只凍結施法當下的技能規格版本，不代表已算出本次傷害。不得以 client input 代替。
- 尚未完成真實遭遇 E2E、雙帳號及瀏覽器測試。

## 動態傷害 Runtime 盤點

已另行盤點 95 筆法術 mechanics、施法紀錄欄位及 GM 結算入口。現況是施法紀錄沒有目標欄位，目標目前由 GM 結算階段提供；技能傷害 JSON 也存在多種不同格式。現有 GM 傷害批次入口仍接收 GM 提供的 amount，尚未從技能快照自動計算。基於此，本輪沒有建立 runtime table 或修改扣血入口。

詳見 [法術動態傷害 Runtime：現況盤點與設計限制](./SPELL_DAMAGE_RUNTIME_DESIGN.md)。

## SQL 補丁

- `supabase/patches/20261202_add_typed_damage_calculation.sql`
- `supabase/patches/20261202_add_trusted_spell_damage_contract_validator.sql`
- `supabase/patches/20261202_add_spell_spec_snapshots.sql`
- `supabase/patches/20261202_add_trusted_spell_damage_contract_validator.sql`


## 2026-12-02：傷害 DSL v1.0 驗證器狀態

已正式建立 private.ir_validate_damage_dsl(jsonb)，採用 schema_version: "1.0"／components[] 格式，驗證 fixed、dice、attribute_formula、percentage 四種 amount mode。驗證器只檢查結構，ready_for_execution 永遠為 false；不會評估公式、擲骰、選擇目標或套用傷害。

測試結果：合法雙元件 fixture 通過；未知元素、client_value 百分比基準與 150% 的錯誤 fixture 被拒絕。函式為 SECURITY INVOKER，authenticated／anon 無 EXECUTE 權限。正式技能資料尚未遷移，亦未接入扣血入口。

SQL patch：supabase/patches/20261202_add_damage_dsl_v1_validator.sql。
