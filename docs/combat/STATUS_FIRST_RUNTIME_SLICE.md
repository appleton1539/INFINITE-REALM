# 標準異常狀態第一條執行切片 — 寒冰箭移動限制

核對日期：2026-12-18

## 為何選這個切片

目前資料庫已有已發布法術 `SPELL-ICE-001`「寒冰箭」，來源效果文字明確記載：
- 命中造成冰屬性傷害（傷害元件已獨立定義）。
- 目標移動速度降低 20%。
- 持續 1 回合。
- 減速不疊加。

它可用來建立第一條相對單純的狀態執行流程，先驗證「施加 → 寫入 character_effects → 影響移動計算 → 到期／刷新 → UI 顯示」。

## 目前發現

- `SPELL-ICE-001` 的 effect_components 目前只有 damage 元件，沒有 movement_restriction 元件。
- `movement_restriction` 的標準定義要求 target_filter、movement_multiplier、duration_rounds、stack_policy。
- 現有 technique-origin movement_restriction 入口不適用於 spell-origin。
- 現有通用 spell effect component executor 目前只接受 DOT／HOT，不接受 movement restriction。
- 因此目前寒冰箭雖在文字上有減速效果，尚不能宣稱減速已被伺服器正式套用到角色移動距離。

## 建議的來源元件契約（待正式寫入）

```json
{
  "effect_key": "movement_restriction",
  "component_key": "spell_ice_001_movement_restriction",
  "runtime": {
    "effect_type": "debuff",
    "target_filter": "target",
    "movement_multiplier": 0.8,
    "duration_rounds": 1,
    "stack_policy": "no_stack"
  }
}
```

這些值只取自目前寒冰箭已發布效果文字（移動速度降低 20%、1 回合、不疊加），不是從《賽爾號》移植數值。

## 正式實作前仍須完成

1. 新增 spell-origin movement_restriction 專用安全 RPC；不可讓一般通用效果入口因放寬條件而接受任意狀態。
2. RPC 必須驗證登入、GM／管理員權限、本場 encounter、成功施法紀錄、來源 spell ID、施法快照、獨立技能審核版本、目標參戰資格、死亡狀態、來源元件完整性及重複施加。
3. 寫入 `character_effects` 時保留 source cast log、source effect spec、source character、instance、effect_key、stack policy、duration 與來源快照。
4. 將移動倍率接入伺服器端移動距離／AP 驗證。前端只顯示狀態，不可自行扣減或覆寫移動距離。
5. 定義同一回合施加的 1 回合效果何時到期，避免施加後立刻被 end-of-round tick 清除，也避免多持續一回合。
6. 完成 no_stack 行為、狀態到期、角色死亡、跨副本身體狀態清除、來源失效及 transaction rollback 測試。
7. 通過 signed-in 玩家與 GM E2E 後，才能把此狀態標記為端到端完成。

## 冰霜新星規格衝突警示

目前 `SPELL-ICE-002`「冰霜新星」已發布效果文字仍描述「凍結效果最多 1 回合、CON 抵抗、受傷後重抵抗」，但標準狀態規則已將 `ice_nova_root` 定義為只封鎖移動。兩者語意不一致。不得在沒有同步來源法術文字、狀態元件與抵抗／重抵抗規則前，直接把該 spell 接入控制執行器。

## 完成判準

- 寒冰箭命中後，移動距離依 0.8 倍倍率計算，AP 仍依最終實際移動距離計算。
- 不影響攻擊、施法、閃避或反應。
- 同一效果不可重複疊加；重複施加依明確 no_stack 規則處理。
- 持續 1 回合的到期邊界可重現且有測試。
- 所有移動驗證均在伺服器完成。
