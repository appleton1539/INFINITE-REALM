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


## 2026-12-02 追加稽核：舊入口仍被前端使用

本次重新讀取線上函式與目前 main 分支的 index.html，確認舊入口不是單純遺留資料庫函式：

- 前端 GM 狀態管理仍呼叫 tick_character_effect。
- 前端法術批次傷害結算仍呼叫 record_spell_damage_batch。
- 前端法術效果手動記錄仍呼叫 record_spell_effect。

因此，不能直接撤銷這三個 RPC 的 EXECUTE 權限，否則會破壞目前 GM 法術結算介面。必須先把前端流程遷移到安全的新 RPC，再淘汰舊入口。

### 舊版法術入口的授權缺口

重新檢查 private.record_spell_damage_batch 與 private.record_spell_effect 的線上定義，發現：

1. 兩者皆為 SECURITY DEFINER，authenticated 可直接執行 private 函式；public wrapper 也允許 authenticated 呼叫。
2. 兩者都以 if v_role not in ('gm','admin','super_admin') then ... 驗證角色。當查不到 profile、v_role 為 SQL NULL 時，NOT IN 結果也是 NULL，PL/pgSQL 的 IF 不會把 NULL 當 TRUE，因此檢查可能被跳過。應改成明確 fail-closed，例如 if coalesce(v_role,'') not in (...) then。
3. 兩者會鎖定施法紀錄並檢查 resolution_status='success'，但函式本身沒有確認呼叫者是該 spell_cast_logs.encounter_id 的 GM，也沒有在函式內確認施法者與目標屬於該遭遇戰的有效參戰者。若產品規則要求只有本場 GM 可結算，現有檢查不足。
4. 批次傷害有每個目標避免重複結算的檢查；單筆 record_spell_effect 則沒有等價的每目標 damage 唯一性檢查。

上述是根據線上函式定義進行的靜態安全稽核，尚未以低權限測試帳號實際驗證可否利用；在修正及負向測試前，應視為需要優先處理的風險。

### 資料模型確認

character_effects 已有 effect_key、source_effect_spec_id、source_cast_log_id、resistance_attribute、resistance_dc、last_tick_round 等欄位，可供控制效果與抵抗資料使用；但目前沒有可直接重用的傷害事件 ID 欄位。

傷害來源紀錄分散於：
- combat_action_logs：有 encounter、actor、target、action、roll_data。
- spell_cast_logs：有 encounter、caster、spell、對應 combat action log。
- spell_effect_resolutions：有 cast log、target、effect type、amount，但沒有實際 HP damage／護盾吸收欄位。

因此，共用傷害事件不應只以 action log ID 當唯一識別：一個批次施法可同時命中多個目標，同一來源動作需要為每個目標保留獨立事件。建議新增獨立 damage_event_id，並以唯一約束防止同一事件對同一控制效果重複執行 after-damage 抵抗。

### 鎖定與交易順序注意事項

目前一般傷害 resolver 先鎖 action log、encounter、target character，再鎖護盾；遭遇戰 DOT tick 先鎖 encounter，再逐一鎖 effect、character 與 shield；舊版法術批次路徑則先鎖 cast log，再逐目標鎖 character 與 shield。

未來共用 helper 應避免反向再鎖來源紀錄或 encounter，以免與現有流程形成循環等待。建議 helper 只在傷害交易已鎖定目標角色後，鎖定該角色仍有效的控制效果，記錄事件及抵抗結果；批次傷害按固定目標順序處理，並在整批交易失敗時一併回滾。

### 本輪實作界線

本輪只更新稽核文件，沒有修改線上資料庫、函式、權限或前端。共用傷害事件表及 helper 尚未建立。另有一項規則仍需 GM 裁定：若傷害被護盾完全吸收、HP 實際扣除為 0，是否仍算「受到任何傷害」並觸發冰霜新星重抵抗。未裁定前，不應啟用冰霜新星。


## 2026-12-02 共用傷害事件系統：第一階段已部署

### 事件判定契約

本專案已採用以下統一規則：

- 傷害在「護甲／減傷結算後、護盾吸收前」仍大於 0，即建立 damage event。
- 即使護盾完全吸收、實際 HP 損失為 0，仍屬有效受傷事件，符合 after-any-damage 觸發條件。
- 若護甲減免後傷害為 0，不建立事件、不觸發重抵抗。
- HP damage 欄位記錄實際 HP 下降量，不把超過死亡門檻的 overkill 誤記為實際 HP 損失。
- 治療、復活及 GM 資源調整不經過此傷害事件流程。

### 新增資料表

- `private.combat_damage_events`：每個目標每次傷害結算建立一筆事件，記錄遭遇戰、目標、傷害來源、原始傷害、護甲後傷害、護盾吸收、實際 HP 損失及 HP 前後值。
- `private.combat_damage_effect_retests`：記錄每個傷害事件對每個控制效果的重抵抗結果；唯一約束為 `(damage_event_id, effect_id)`。
- 兩表位於 private schema、啟用 RLS，且撤銷 public、anon、authenticated 的直接資料表權限。

### 伺服器端共用 helper

新增 `private.ir_record_damage_event_and_retest(...)`：

1. 只接受可信傷害結算函式傳入的事件數值，不接受客戶端骰點。
2. 以 `private.ir_secure_d20()` 產生 D20。
3. 只處理仍有效、剩餘回合大於 0 的控制效果。
4. 必須核對來源規格為已啟用的法術來源、施法紀錄與遭遇戰一致、runtime 的 `retest_rule = after_any_damage)，且 runtime 抵抗屬性／DC 與效果資料列一致。
5. 抵抗成功立即將效果設為 `cancelled`；失敗維持 `active`，不額外扣除持續回合。
6. 正式死亡角色或已結束遭遇戰不再執行重抵抗。
7. 每個效果的抵抗歷史會附上 `damage_event_id`，供稽核追蹤。

### 已接入的傷害入口

| 入口 | 狀態 |
|---|---|
| `private.resolve_combat_damage` | 已接入；武器、骰式與新版單體法術傷害共用 |
| `private.ir_tick_encounter_effects_trusted` | 已接入 DOT |
| `private.tick_character_effect` | 已接入 DOT，並對綁定施法紀錄的效果增加本場 GM、有效遭遇戰及有效參戰者檢查 |
| `private.record_spell_damage_batch` | 已接入，每個目標各自建立事件 |
| `private.record_spell_effect` | 已接入單筆 damage 效果 |

舊版批次及單筆法術結算入口另已補上本場 GM、遭遇戰 active 狀態、施法者與目標有效參戰檢查，並修正角色權限檢查的 NULL 三值邏輯漏洞。前端目前仍使用這些 RPC，因此保留相容入口，沒有直接撤銷其 EXECUTE 權限。

### SQL patch 與驗證狀態

- SQL patch：`supabase/patches/20261202_create_shared_damage_event_pipeline.sql`
- GitHub commit：`697ae493e0a90e723bfe6051f8ddc91933e1f033`
- 已在 Supabase 線上資料庫建立兩張表及 helper，並修改上述五個傷害入口。
- 靜態驗證已確認五個入口均包含 helper 呼叫，且 helper 不允許 authenticated／anon 直接執行。
- 尚未完成真實遭遇戰中的資料庫整合測試、護盾完全吸收測試、重複事件測試及雙帳號瀏覽器 E2E。
- 目前冰霜新星來源規格仍未完成，沒有任何來源因此自動啟用；本次只完成共用事件底層，不能宣稱冰霜新星已可實際施放或已通過完整測試。



### 追加：鎖定順序與交易 smoke test

- `private.resist_character_control` 已調整為先鎖目標角色，再鎖控制效果，與傷害 helper 的鎖定順序一致，降低受傷事件與手動抵抗並行時的死鎖風險。
- 已在交易內執行並回滾兩項資料庫 smoke test：
  1. 護甲後傷害 12、護盾吸收 12、HP damage 0：仍建立一筆 damage event。
  2. 護甲後傷害 0：不建立 damage event，回傳 `no_post_armor_damage`。
- 測試交易已 rollback，沒有留下測試角色、事件或資源異動。
- 尚未以實際 active encounter、有效 freezing effect 進行成功／失敗抵抗整合測試；也尚未進行雙帳號瀏覽器 E2E。這些測試仍是標記冰霜新星為 implemented 前的必要條件。
- Supabase Security Advisor 對兩張 private 表回報「RLS enabled but no policy」。這是刻意的封閉設計：兩表沒有 public／anon／authenticated 直接權限，資料只由受控 SECURITY DEFINER 流程存取。另有既存的 leaked-password-protection 警告，與本次傷害管線無關。


### 追加：直接 HP 更新路徑再次盤點

重新搜尋 private schema 中包含 current_hp 且直接更新 characters.character_data 的函式，目前找到七個入口：

- 已接入傷害事件：`resolve_combat_damage`、`ir_tick_encounter_effects_trusted`、`tick_character_effect`、`record_spell_damage_batch`、`record_spell_effect`。
- 刻意排除：`ir_apply_instance_resource_change`（GM 副本資源調整，不定義為攻擊傷害）與 `ir_revive_character_from_death`（復活，不是傷害）。

此盤點是以資料庫函式原始碼搜尋為基礎；未涵蓋未來新增的函式。新增任何會扣除 HP 的入口時，必須先接入共用 damage event helper，否則不得啟用依賴受傷觸發的效果。
