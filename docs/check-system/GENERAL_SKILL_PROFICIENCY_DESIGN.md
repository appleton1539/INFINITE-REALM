# 一般技能熟練度系統（已取消）

> 狀態：已由專案規則決議取消；本文件保留作為決策紀錄，不代表待實作設計。
> 決議日期：2026-12-02
> 範圍：一般技能與通用技能檢定。
> 注意：本決議不等於移除既有戰技熟練度。

## 1. 決議

《INFINITE REALM／無限輪迴》不採用一般技能熟練度系統。

因此不建立或導入下列機制：

- 一般技能熟練度數值。
- 一般技能熟練度換算表、級距與檢定加值。
- 一般技能熟練度成長、訓練進度及成長紀錄。
- 以一般技能熟練度作為 Check DSL modifier source 的計算來源。
- 一般技能熟練度 preview、執行快照及版本管理。

不得因舊版設計草案、前端欄位或歷史資料而自行恢復上述機制。

## 2. 一般技能檢定的替代原則

一般技能檢定不使用熟練度加值。檢定結果依下列正式規則與可信資料決定：

1. 檢定合約指定的角色屬性。
2. 檢定合約或 GM 核准的 DC。
3. 經伺服器驗證的狀態、條件與環境因素（僅限相關解析器已實作且允許執行者）。
4. 專案既有的骰子與 Luck 規則。

玩家不得自行提交角色屬性值、技能加值或情境修正值。尚未有可信解析器的條件／環境來源，不得以客戶端數值代替，也不得假裝已支援。

## 3. 技能資料的定位

角色的 `known_skills`（或舊欄位 `cskills`）可繼續作為角色卡上的技能名稱／能力清單，用於展示或敘事參考；它不是熟練度表，也不自動產生檢定加值。

技能是否能使用、是否需要特定資格，應由技能本身的規則、角色能力、劇情條件或 GM 判定處理；不得另行暗中建立熟練度等級。

## 4. 與戰技熟練度的界線

既有 `public.character_techniques.proficiency` 屬於戰技系統，與一般技能熟練度不同。本次決議不移除、不遷移、不改名、不修改其既有數值或戰鬥規則。

既有可信戰技攻擊／反擊流程仍依其目前規則處理：戰技熟練度直接加入相應攻擊檢定加值，並與已裝備武器攻擊加值相加。此規則僅限既有戰技攻擊／反擊，不得泛化到一般技能檢定。

## 5. 對既有 Check DSL 與 Preview 的影響

- 一般技能檢定合約不應要求 `proficiency` modifier source。
- 一般技能檢定不得因角色有 `character_techniques` 資料而取得熟練度加值。
- 既有 Check DSL validator、trusted input preview 目前是否仍接受一般化的 `proficiency` source，屬於待清理的實作項目；在完成相應程式與資料庫調整前，不得宣稱已全面移除。
- 若通用 DSL 的 `proficiency` source 僅為舊版介面而保留，應在後續版本中移除或限制其適用範圍，並確保不影響戰技既有攻擊／反擊路徑。
- 任何清理都必須維持既有安全邊界：玩家不可提交最終加值，preview 不得被誤當成正式擲骰。

## 6. 實作狀態與後續清理

本決議先確立遊戲規則與資料模型方向。文件更新不等於資料庫／前端程式碼已同步修改。

後續實作清理需逐項盤點並處理：
1. 移除一般技能熟練度設計草案中的待建資料表與轉換規則。
2. 檢查 Check DSL validator 對 `proficiency` modifier source 的接受條件。
3. 檢查 `private.ir_preview_check_inputs` 對 `technique_id`、戰技熟練度與 blocker 的處理，確保一般技能檢定不會錯誤依賴戰技熟練度。
4. 檢查前端一般技能檢定介面，不顯示或傳送一般技能熟練度欄位。
5. 以回歸測試確認既有戰技攻擊／反擊熟練度加值完全不受影響。

在上述清理與測試完成前，系統狀態應標示為「規則已取消；相關舊實作待清理」，不可宣稱已從程式與資料庫全面移除。


## 7. 實際清理紀錄（2026-12-02）

### 已同步至正式資料庫

- `private.ir_validate_check_dsl(jsonb)` 不再接受 `proficiency` modifier source；使用時回傳 `proficiency_system_removed`。
- `condition` 與 `environment` 仍可通過 DSL 結構驗證，但這不代表其可信修正值 resolver 已完成。
- `private.ir_preview_check_inputs(...)` 保留原函式簽章以避免破壞相依呼叫，但一般檢定不再 JOIN `character_techniques`／`techniques`，不載入戰技熟練度；若傳入 `p_technique_id`，回傳 `technique_proficiency_not_used_by_general_checks` blocker。
- Preview 繼續保持唯讀，固定 `ready_for_execution=false`、`preview_only=true`。
- 兩個 private 函式維持不對 `public`、`anon`、`authenticated` 開放 EXECUTE。

### 已同步至前端

- 正式副本屬性檢定表單移除「技能／熟練加值」欄位。
- 前端呼叫 `resolve_instance_attribute_check` 時固定傳送 `p_skill_bonus: 0`。
- 檢定結果與近期紀錄不再顯示一般技能加值。
- 保留情境修正欄位；玩家端是否可使用仍由資料庫既有權限規則限制。
- 保留戰鬥測試器中的攻擊／防禦技能加值欄位及戰技熟練度相關顯示，因其不屬於一般技能熟練度系統。

### 驗證結果

- DSL 基本屬性檢定合約：`valid=true`。
- DSL 使用 `proficiency` source：`valid=false`，blocker 為 `proficiency_system_removed`。
- DSL 使用 `condition` source：結構驗證通過；實際可信來源解析仍未完成。
- Validator 的 anon/authenticated EXECUTE 權限均為 false。
- 前端檢查：一般屬性檢定欄位 `instanceCheckSkill` 已不存在；RPC 固定傳送零技能加值；戰鬥測試器仍保留原欄位。
- Preview 尚未以登入玩家及 active instance 執行正向權限測試；目前沒有 active instance／approved member 可供正向測試。

### 相容性與保留事項

- 不刪除 `instance_check_rolls.skill_bonus` 歷史欄位，以免破壞舊紀錄及相容性；新的一般屬性檢定固定使用 0。
- 不刪除 `character_techniques.proficiency`，不修改戰技攻擊／反擊函式。
- 本次只清理一般屬性檢定／Check DSL 的熟練度依賴，沒有清除角色卡歷史 `known_skills`／`cskills` 展示資料。
- 仍需以真實帳號做一次 GM／玩家正反向 RPC 測試，並做戰技攻擊／反擊回歸測試；在完成前不宣稱端到端測試通過。


## 8. 正式屬性檢定執行器補強（2026-12-02）

- 正式入口仍使用既有 `public.resolve_instance_attribute_check`，沒有另建第二套骰子執行器。
- `private.ir_resolve_instance_attribute_check` 現在對所有檢定類型強制 `p_skill_bonus=0)，不再只限制玩家檢定；GM 也不能把一般技能熟練度當作加值。
- GM 仍可使用既有 -100 至 +100 情境修正；玩家端仍不能自行指定非零情境修正。
- 屬性修正公式維持 `floor((attribute_value-10)/2)`，以既有安全公式 Runtime 擲 D20 並記錄正式結果。
- 檢定完成後前端已呼叫既有 Luck 調整介面；Luck 結算由資料庫函式驗證擲骰所有權、角色權限與單次調整限制。
- ACL 查核：anon 無法呼叫 public RPC；authenticated 可呼叫 public RPC。private resolver 的 authenticated EXECUTE 仍存在，但 private schema 不作為一般 API schema 暴露；本次未更動其既有 ACL。
- 靜態檢查確認強制零熟練度防護已部署。
- 尚無 active instance、approved member 或檢定紀錄，故無法完成真實玩家／GM 正向 RPC 測試、Luck 扣點與戰技攻擊回歸測試。

- 前端正式屬性檢定歷史查詢已不再 SELECT 舊欄位 `skill_bonus`；資料庫歷史欄位仍保留供舊紀錄相容。
- 以模擬 authenticated JWT 的唯讀驗證區塊確認：GM 檢定傳入非零熟練度時被拒絕；GM 情境修正超出 -100 至 +100 時仍被拒絕。未建立副本或寫入擲骰資料。
