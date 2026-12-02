# 一般技能熟練度系統設計草案

> 狀態：設計草案，尚未建立資料表、尚未啟用檢定加值。
> 日期：2026-12-02
> 範圍：一般非戰鬥技能與通用技能檢定；不修改既有戰技攻擊／反擊規則。

## 1. 現況盤點

### 1.1 角色技能資料

目前前端 index.html 的角色資料使用 known_skills（或舊欄位 cskills）保存技能清單，主要用途是角色卡展示。資料可包含字串或物件，但尚未形成可供伺服器可信計算的標準技能識別碼、熟練度值與成長紀錄。

### 1.2 戰技熟練度

public.character_techniques.proficiency 是戰技專屬整數。既有可信攻擊與反擊函式將該值直接加入攻擊檢定加值，並與武器攻擊加值相加。此規則只適用於既有戰技攻擊／反擊，不得自動套用到一般技能檢定。

### 1.3 通用檢定

Check DSL v1 支援 proficiency modifier source，但 trusted preview 在一般技能換算規則未定時會回傳 blocker。這是正確的保護行為；在規則決議前不得將原始熟練度整數直接當成加值。

## 2. 建議資料模型（尚未實作）

### 2.1 public.skills：一般技能目錄

| 欄位 | 用途 |
|---|---|
| id | 穩定技能識別碼，snake_case |
| name | 顯示名稱 |
| category | 技能分類 |
| description | 技能用途說明 |
| default_attribute | 建議關聯屬性；允許 NULL，最終以檢定合約為準 |
| status | draft / published / archived |
| created_at, updated_at | 時間戳 |

技能目錄只定義技能是什麼，不應將技能等級或角色數值放在目錄中。

### 2.2 public.character_skills：角色技能熟練度

| 欄位 | 用途 |
|---|---|
| character_id | 角色 |
| skill_id | 一般技能 |
| proficiency | 非負整數原始熟練度 |
| status | active / forgotten |
| acquisition_method | 初始、訓練、任務、GM授予等來源 |
| learned_at | 學習時間 |
| granted_by | 授予者 |
| notes | 備註 |

建議以 (character_id, skill_id) 作為唯一鍵。此表不應存放可由客戶端任意指定的最終檢定加值。

### 2.3 熟練度成長紀錄（可選，第二階段）

若未來需要追蹤訓練與成長，可新增 character_skill_progress 或等效事件紀錄，保存成長來源、變動前後值、操作者與時間。第一階段不必先建立，以免在成長規則未決時增加無用資料模型。

## 3. 熟練度換算方案

目前沒有正式規則足以決定一般技能熟練度如何換算。以下列為待選方案，不視為已採用規則。

### A. 直接加值

檢定加值 = proficiency

優點：簡單、容易理解。缺點：若熟練度可成長到 100，會讓一般技能檢定數值膨脹；也會錯誤沿用戰技專屬規則。不建議直接採用。

### B. 固定級距

將熟練度區間映射成有限的檢定加值，例如未受訓、入門、熟練、專精等級距。

優點：容易控制數值上限。缺點：必須先決定每個級距邊界、加值與升級成本；現有規則沒有足夠依據填入這些數值。

### C. 可配置轉換表（建議架構）

建立版本化的熟練度轉換設定，例如 skill_proficiency_rules，由伺服器根據規則版本與熟練度區間取得加值。轉換設定需包含最低／最高熟練度、對應 modifier、適用技能分類、啟用狀態與版本。實際數值由規則制定者確認後才發布。

優點：可調整平衡、保留歷史版本、不同技能類型可採不同曲線。缺點：需要管理規則版本與發布流程。

建議採用 C 作為系統架構，但不預設任何級距或數值。在使用者確認換算表前，檢定仍回傳 proficiency_conversion_rule_not_defined blocker。

## 4. 檢定執行流程

1. 玩家提出技能檢定，傳入 skill_id 與檢定合約識別碼；不得傳入角色屬性值或熟練度加值。
2. 伺服器驗證登入者、active instance、approved member、角色所有權與角色狀態。
3. 伺服器讀取已發布技能目錄與角色 active skill row。
4. 若角色未學會技能，依合約明確定義的未受訓是否可嘗試政策處理；不得自行假設。
5. 伺服器依已發布的熟練度規則版本換算 modifier。
6. condition 與 environment 必須各自通過可信來源解析；任一必要來源未完成時，不得執行擲骰。
7. 由安全公式 Runtime 執行擲骰、計算總值與 DC，寫入正式檢定紀錄。
8. 檢定紀錄保存 skill_id、原始 proficiency、轉換規則版本、轉換後 modifier 與來源快照，確保日後可稽核。

第一階段只建立技能目錄、角色技能資料與只讀 preview；真正擲骰接入必須等轉換規則及未受訓政策定案。

## 5. Check DSL v1 接入規範

建議在合約中將 skill_id 作為明確識別欄位，modifier_sources 的 proficiency 只代表要求可信技能熟練度來源，不代表客戶端可傳入數值。

preview 回傳建議欄位：
- skill_id
- skill_learned
- raw_proficiency
- proficiency_rule_version
- proficiency_modifier
- blockers

任何必要資料缺失或規則版本未發布時：
- ready_for_execution = false
- preview_only = true
- 不擲骰、不扣資源、不寫入檢定紀錄、不套用效果。

## 6. 與既有系統的邊界

- character_techniques：維持戰技熟練度，不遷移、不改名、不改值。
- character_skills：只管理一般技能，不與戰技混表。
- known_skills：短期保留為角色卡相容／展示資料；新系統穩定後再規劃遷移，不應立即刪除。
- condition：從正式角色效果／狀態來源解析，不能直接把任意 amount 當檢定修正。
- environment：未來應由可信場景／地形資料提供，不接受玩家自行提交修正值。
- luck：維持獨立 Luck Runtime，不併入 proficiency modifier。

## 7. 尚待規則制定者決議

1. 一般技能熟練度採用何種數值範圍與成長方式？
2. 熟練度如何轉換為檢定加值？是否所有技能共用一套轉換表？
3. 未學會技能能否嘗試？若可，是否有固定懲罰？
4. 技能與屬性的關聯由技能目錄預設，還是每次檢定合約決定？
5. 熟練度上限、訓練成本、任務成長與 GM 授予權限如何定義？

## 8. 本階段驗收條件

- 不修改既有戰技攻擊／反擊流程。
- 不將 known_skills 字串直接當作可信熟練度。
- 不在規則未定時建立虛構的級距或換算數值。
- 一般技能 preview 在缺少轉換規則時必須保持 blocker。
- 資料表採最小權限；玩家不得自行提高熟練度或修改規則版本。
- 真正啟用擲骰前，需完成 ACL、RLS、權限與真實帳號正反向測試。
