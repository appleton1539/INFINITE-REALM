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

## 五種傷害分類（最新裁定）

| 分類 | 規則 | 防禦處理 |
|---|---|---|
| 物理傷害 `physical` | 由物理攻擊造成 | 只套用平面護甲減傷，不套元素抗性 |
| 魔法傷害 `magic` | 由魔法造成，必須指定元素或 `non_elemental` | 套用相應元素抗性百分比，不套物理護甲 |
| 真實傷害 `true` | 無視防禦 | 無視護甲、抗性、護盾，直接扣 HP |
| 百分比傷害 `percentage` | 依技能指定的目標數值基準及百分比計算 | 先由技能規格算出原始傷害，再依技能指定的底層傷害分類結算 |
| 效果傷害 `effect` | 由異常狀態、持續區域或其他效果造成 | 必須指定底層傷害分類；例如燃燒可指定為魔法／火焰，之後套用相應防禦 |

「傷害分類」與「元素」是兩個維度。魔法傷害可為 fire、ice、lightning 等元素，也可為 non_elemental。效果傷害是傷害來源／觸發方式分類，不可因此繞過底層傷害的防禦規則。

### 百分比傷害基準

使用者選擇由技能自行指定基準。已建立的計算 helper 目前允許：
- `current_hp`
- `max_hp`
- `current_mp`
- `max_mp`
- `STR`、`DEX`、`CON`、`INT`、`WIS`、`CHA`、`WIL`、`LUK`

每個技能必須在可信技能規格中明確指定基準與百分比；不可由客戶端任意傳入。尚未定義小數傷害取整規則，因此 helper 保留 numeric 精度並標記 `rounding=unresolved`。

## 元素抗性來源資料

角色 JSON 使用來源陣列，例如：

```json
{
  "resistances": {
    "elements": {
      "fire": [
        {"source": "race", "tier": "weak"},
        {"source": "equipment", "tier": "strong"}
      ]
    }
  }
}
```

各來源倍率相乘。未知階級或格式錯誤拒絕計算。

## 資料庫計算核心

- `private.elemental_resistance_tiers` 保存五種固定階級。
- `private.ir_calculate_elemental_resistance(jsonb,text,numeric)` 計算多來源元素抗性。
- 舊版 `private.ir_calculate_damage_mitigation` 保留相容舊入口，仍按舊 damage type 處理。
- 新增 `private.ir_calculate_typed_damage(jsonb,text,text,numeric,numeric)`：
  - physical：只套護甲。
  - magic：只套元素抗性；non_elemental 不套元素抗性。
  - true：回傳 `bypass_shield=true`，提示後續結算必須跳過護盾。
  - effect 與 percentage 不允許直接以此 helper 結算，必須先解析底層分類或百分比基準。
- 新增 `private.ir_resolve_percentage_damage(jsonb,text,numeric)`，依指定基準計算百分比原始傷害。
- 兩個新 helper 均為 private SECURITY DEFINER，固定空 search_path，撤銷 public／anon／authenticated EXECUTE 權限。

## 已執行測試

- 物理 100、護甲 20 → 80。
- 火焰魔法 100、弱抗 × 強抗 → 18.75；不套護甲。
- 真實傷害 100 → 100，回傳 bypass_shield=true。
- 最大 HP 120 的 25% → 30。
- authenticated／anon 均無法直接執行新 helper。

## 尚未完成與限制

- 新 typed helper 尚未接入一般攻擊、法術直接傷害、DOT／效果傷害的正式扣血流程。
- 真實傷害雖已標記必須跳過護盾，但尚未修改各結算入口實際跳過護盾。
- 百分比傷害 helper 目前只計算原始傷害；技能可信規格解析、底層防禦類型、上限／最低值及取整規則尚未完成。
- 效果傷害目前要求指定底層分類，尚未有完整效果 resolver 將 DOT、區域傷害接入 typed core。
- 目前技能規格 137 筆：3 筆 gm_only、134 筆 needs_specification；沒有可直接開放執行的 implemented 規格。因此法術傷害入口仍保持 fail-closed。
- 尚未完成真實遭遇 E2E、雙帳號及瀏覽器測試。

## SQL 補丁

- `supabase/patches/20261202_add_typed_damage_calculation.sql`
