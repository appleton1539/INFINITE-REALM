# 元素抗性階級制與傷害計算契約

更新日期：2026-12-02

## 已裁定規則

元素抗性採固定階級百分比制：

| 階級 | 資料鍵 | 抵抗比例 | 抵抗後傷害 |
|---|---|---:|---:|
| 弱抗 | weak | 25% | 75% |
| 普通 | normal | 0% | 100% |
| 抗性 | resistant | 50% | 50% |
| 強抗 | strong | 75% | 25% |
| 免疫 | immune | 100% | 0% |

傷害計算順序：技能傷害 → 元素抗性 → 護甲 → 護盾 → HP。

DOT 每次 tick 都重新讀取目標角色當下的元素抗性，不採用施加效果時快照。角色裝備、被動或狀態改變抗性後，下一次 DOT tick 即依新階級計算。

## 角色 JSON 契約

標準欄位：

```json
{
  "resistances": {
    "elements": {
      "fire": "strong",
      "ice": "normal",
      "water": "weak",
      "lightning": "immune"
    }
  }
}
```

元素 key 使用小寫；階級只能是 weak、normal、resistant、strong、immune。未設定元素預設 normal（0%）。未知階級會拒絕計算，不靜默降級。

目前尚未批次寫入既有角色 JSON。種族／血脈、被動、裝備、狀態、環境等多來源抗性如何合併仍未裁定；不得自行推定加總、覆寫或優先順序。

## 資料庫實作

- `private.elemental_resistance_tiers`：保存五個固定階級、百分比及傷害倍率。
- `private.ir_calculate_elemental_resistance(jsonb,text,numeric)`：讀取角色 JSON 的指定元素抗性並回傳抵抗後傷害。
- helper 不扣 HP、不套護甲或護盾、不建立 damage event；僅為抗性計算基礎層。
- 表啟用 RLS，撤銷 public／anon／authenticated 直接存取權限；helper 亦未授權客戶端角色執行。

## 驗證

以 100 點傷害測試：
- 弱抗：抵抗 25，剩餘 75。
- 抗性：抵抗 50，剩餘 50。
- 強抗：抵抗 75，剩餘 25。
- 免疫：抵抗 100，剩餘 0。
- 未設定抗性：視為普通，剩餘 100。

權限測試確認 authenticated／anon 均無法直接讀取階級表，也無法直接執行計算 helper。

## 尚未完成

- 尚未將 helper 接入 `resolve_combat_damage`、法術直接傷害或 DOT tick。
- 現有傷害入口尚缺一致可信的 damage type 來源與共同 damage profile。
- 尚未定義抗性來源合併、傷害小數取整規則、弱點（負抗性）、吸收與反射。
- 尚未批次為既有角色新增抗性設定。
- 因此目前不可宣稱實戰傷害已套用元素抗性；frostbite 也尚未開放執行。

## SQL 補丁

`supabase/patches/20261202_add_elemental_resistance_tiers.sql`
