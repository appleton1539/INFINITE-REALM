# 傷害結算入口與受傷觸發稽核

檢查日期：2026-12-01  
目的：在實作「受到任何傷害後立即重抵抗」前，找出所有可能造成 HP 損失的資料庫入口，避免只在單一 RPC 加入觸發而留下繞過路徑。

## 稽核結論

目前傷害並非完全集中於 `private.resolve_combat_damage`。至少存在以下直接或間接更新 HP 的路徑：

| 函式 | 路徑類型 | HP 更新方式 | 是否經過共同傷害 resolver | 後續處理 |
|---|---|---|---|---|
| `private.resolve_combat_damage` | 戰鬥直接傷害 | 扣護甲、護盾後更新 HP | 本身是共同 resolver | 可作為一般戰鬥傷害 hook |
| `private.resolve_combat_weapon_damage` | 武器傷害 | 呼叫 `private.resolve_combat_damage` | 是 | 不應重複觸發；由共同 resolver 處理 |
| `private.resolve_combat_damage_roll` | 骰式傷害 | 呼叫 `private.resolve_combat_damage` | 是 | 不應重複觸發；由共同 resolver 處理 |
| `private.resolve_combat_spell_damage` | 新版單體法術傷害 | 呼叫 `private.resolve_combat_damage` | 是 | 不應重複觸發；由共同 resolver 處理 |
| `private.ir_tick_encounter_effects_trusted` | 可信效果 DOT/HOT tick | DOT 分支直接扣 HP，先扣護盾 | 否 | 必須在此路徑加入相同的受傷事件處理，或重構成共用內部傷害函式 |
| `private.tick_character_effect` | 舊版角色 DOT/HOT tick | DOT 分支直接扣 HP，先扣護盾 | 否 | 舊入口須封鎖、轉呼叫可信共用函式，或同步加入受傷事件處理 |
| `private.record_spell_damage_batch` | 舊版／批次法術傷害 | 逐目標直接扣 HP，先扣護盾 | 否 | 必須整合，並保留每目標各自的傷害事件識別 |
| `private.record_spell_effect` | 舊版單筆法術效果 | `effect_type='damage'` 分支直接扣 HP | 否 | 必須整合；同時檢查是否仍需保留此相容入口 |

## 權限觀察

本次查詢確認上述 private 函式對 authenticated 有 EXECUTE 權限、anon 無 EXECUTE 權限。這不代表一般玩家可任意造成傷害：各函式內部仍有不同程度的 GM／管理員或遭遇戰驗證。但 private schema 函式本身可由 authenticated 直接呼叫，因此不可把「前端不顯示按鈕」當作安全邊界。

特別注意：

- `private.record_spell_damage_batch`、`private.record_spell_effect` 都是 SECURITY DEFINER，且 authenticated 可執行；需檢查其內部 GM 權限、施法紀錄與遭遇戰關聯驗證，並規劃淘汰或轉接。
- `private.tick_character_effect` 仍可直接執行舊版 DOT/HOT tick；必須確認它不會與新的遭遇戰 tick 產生雙重結算。
- `private.ir_apply_instance_resource_change` 可修改副本角色 HP，但語義是 GM 資源調整，不是已分類的戰鬥傷害。除非產品規則明確將此操作視為傷害，否則不應自動觸發冰霜新星的「受到傷害」重抵抗；應保留獨立的資源調整事件語義。
- `private.ir_revive_character_from_death` 是復活流程，不是傷害，不應觸發受傷重抵抗。

## 建議的共用事件設計

不要把「受傷後重抵抗」只綁在單一 action log 或單一 RPC。應建立明確的伺服器端傷害事件契約：

1. 每次實際造成正數 HP 傷害時，產生唯一的 `damage_event_id`。
2. 事件至少記錄 target、encounter、source/action、raw damage、護甲後傷害、護盾吸收、實際 HP damage、時間與結算入口。
3. 只有實際 HP damage 大於 0 時才符合「受到傷害」；若全部被護盾吸收，是否也觸發必須由 GM 規則確認，不能自行推定。
4. 若來源規格要求 `after_any_damage`，在同一資料庫交易內對該目標仍有效的效果逐筆鎖定，並以 `damage_event_id + effect_id` 建立唯一處理紀錄，確保同一事件不會重複抵抗。
5. 由資料庫安全骰產生抵抗骰，前端不得提供骰點。
6. 抵抗成功時由資料庫立即解除效果；失敗時保留效果並依來源規格更新資料。所有結果均需可追溯。
7. 明確定義同一個傷害事件觸發多個不同控制效果時的排序與錯誤處理。
8. 死亡、遭遇戰結束、效果已到期、效果已解除或目標不再參戰時，不得再進行重抵抗。
9. DOT tick、批次法術傷害與一般傷害都必須使用同一事件契約；批次傷害必須每個目標各有獨立事件。

## 建議實作策略

優先建立一個不對外公開的共用內部 helper，例如 `private.ir_process_after_damage_retests(...)`，只由可信傷害結算函式呼叫。它必須接收由資料庫內部產生的事件資料，不接受客戶端任意指定抵抗骰或效果狀態。

接著分階段遷移：

1. 一般傷害、武器傷害、骰式傷害與新版法術傷害：沿用 `private.resolve_combat_damage`，在完成 HP 更新後呼叫 helper。
2. 可信 DOT tick：在每次實際扣 HP 後呼叫 helper。
3. 舊版 `tick_character_effect`：改為安全相容 wrapper 或撤銷 authenticated EXECUTE；不可與新 tick 並存造成雙重處理。
4. 舊版 `record_spell_damage_batch` 與 `record_spell_effect`：改為呼叫共用傷害函式，或撤銷直接扣 HP 的舊實作入口。
5. 做完整權限測試與資料庫整合測試，再進行瀏覽器雙帳號 E2E。

## 本輪限制

本輪僅完成函式定義、呼叫關係與 EXECUTE 權限稽核，尚未修改資料庫函式或權限。原因是舊版法術結算入口與 DOT tick 仍直接扣 HP，若現在只修改 `private.resolve_combat_damage`，會產生不完整的規則行為。

在共用事件 helper、舊入口遷移、重複事件防護及測試完成前，冰霜新星仍不得標記為 `implemented`，其來源規格保持停用。
