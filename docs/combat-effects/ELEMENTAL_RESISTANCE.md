# 元素抗性階級制與傷害計算契約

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

傷害計算順序：技能傷害 → 元素抗性 → 護甲 → 護盾 → HP。

DOT 每次 tick 都重新讀取目標角色當下的元素抗性，不採用施加效果時快照。

## 多來源抗性合併：相乘制

種族／血脈、被動、裝備、狀態等來源分別提供抗性階級。每個來源先轉換為傷害承受倍率，再將倍率相乘：

`最終傷害 = 原始傷害 × M₁ × M₂ × … × Mₙ`

其中 `M = 1 - 抵抗比例`。

例：種族弱抗與裝備強抗同時作用：
`100 × 0.75 × 0.25 = 18.75`
等效總抵抗為 81.25%。

相乘後的等效抵抗百分比只用於顯示／紀錄，不再拿去和其他來源重複計算。普通階級倍率為 1，不改變結果；免疫倍率為 0，乘積結果為 0。

## 角色 JSON 契約

每個元素以來源陣列保存：

```json
{
  "resistances": {
    "elements": {
      "fire": [
        {"source": "race", "tier": "weak"},
        {"source": "equipment", "tier": "strong"},
        {"source": "passive:fire_ward", "tier": "resistant"}
      ],
      "ice": [
        {"source": "race", "tier": "normal"}
      ]
    }
  }
}
```

每筆來源必須包含非空 `source` 與有效 `tier`。未設定元素代表沒有額外抗性，等同承受倍率 1。未知階級或格式錯誤會拒絕計算。舊版單一字串格式暫時相容，會視為一個 legacy source；新資料一律使用來源陣列。

## 資料庫實作與驗證

- `private.elemental_resistance_tiers` 保存五種階級、固定百分比及傷害承受倍率。
- `private.ir_calculate_elemental_resistance(jsonb,text,numeric)` 已更新為解析多個來源並相乘，回傳來源明細、總倍率、等效抵抗比例及抵抗後傷害。
- 測試：100 點傷害，弱抗 × 強抗 → 18.75；弱抗 × 抗性 × 強抗 → 9.375；單一強抗相容舊格式 → 25。
- 已確認 authenticated／anon 無法直接讀取階級表或執行 helper。

## 共用傷害減免計算核心（已建立，尚未接入正式結算）

新增 `private.ir_calculate_damage_mitigation(jsonb,text,numeric,numeric)`，將傷害減免順序統一為：

1. 元素傷害先套用角色當下的多來源元素抗性；物理／非元素傷害跳過元素抗性。
2. 對抗性後傷害套用平面護甲減傷，最低為 0。
3. 回傳各階段明細與 `post_armor_damage`，不直接扣除護盾或 HP。

目前接受的傷害類型為 `physical`、`non_elemental`、`fire`、`ice`、`lightning`。其他類型會拒絕計算，待對應傷害類型正式定義後再擴充。

此 helper 是純計算核心：不消耗護盾、不更新 HP、不建立 damage event，也不執行受傷後控制效果抵抗。已測試火焰 100 點、弱抗 × 強抗、護甲減傷 10，依序得到抗性後 18.75、護甲後 8.75；物理 100 點、護甲 10 得到 90。authenticated／anon 無直接 EXECUTE 權限。

## 一般戰鬥傷害入口整合（已接入，尚未完成 E2E）

`private.resolve_combat_damage` 已改為呼叫共用計算核心，並將 `damage_mitigation` 明細寫入 action log 的 `roll_data.damage_resolution` 與函式回傳值。

- 一般攻擊目前按 `physical` 傷害類型進入共用核心。
- 此入口的舊 `spellcasting` 分支暫以 `non_elemental` 進入共用核心，保留舊有護甲處理；真正法術元素類型仍須由來源法術規格決定，不能在此猜測。
- 共用核心回傳的 `post_armor_damage` 仍交給原有護盾吸收、HP／死亡判定及 damage event／受傷後抵抗流程；這些後段流程未改寫。
- 正式資料庫已驗證 `resolve_combat_damage` 內含共用核心呼叫及明細記錄，且仍為 SECURITY DEFINER。authenticated 可呼叫原本的結算入口（入口本身執行 GM／管理權限檢查），anon 不可呼叫。

目前沒有可用的 `hit`／`hit_damage_applied` 戰鬥紀錄，因此尚未能做真實遭遇中的端到端扣血、護盾及重抵抗測試。

## 尚未完成

- 法術直接傷害與 DOT tick 尚未接入共用核心。
- 尚未將現有種族、被動、裝備與效果資料自動轉換成來源陣列；來源蒐集與衝突處理尚未完成。
- 尚未定義小數傷害最終取整規則、負抗性／弱點、吸收與反射。
- 因此目前是資料契約與計算 helper 完成，實戰傷害仍未套用抗性。

## SQL 補丁

- `supabase/patches/20261202_add_elemental_resistance_tiers.sql`
- `supabase/patches/20261202_multiplicative_elemental_resistance_sources.sql`
- `supabase/patches/20261202_add_shared_damage_mitigation_core.sql`
- `supabase/patches/20261202_route_combat_damage_through_shared_core.sql`
