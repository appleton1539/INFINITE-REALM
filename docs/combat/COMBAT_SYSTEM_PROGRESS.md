# INFINITE REALM — 戰鬥系統需求與進度追蹤

最後盤點：2026-12-17  
追蹤原則：只以可重現的驗收證據更新狀態；新增資料表、RPC、欄位或規格文件，不等於玩家功能完成。

## 總進度

**可遊玩端到端里程碑：0 / 13 完成（0%）**

> 此百分比採嚴格口徑：一個子系統必須完成規則、前後端整合、權限／資源正確性、錯誤回滾，並通過登入玩家與 GM 的實際流程測試，才算完成。  
> 目前已建立多項後端基礎，但尚無已完成真實登入瀏覽器端到端驗收的戰鬥垂直切片，因此不能將資料庫函式數量當作遊戲完成度。

- 已有後端基礎、但未達端到端驗收：多項（見下方逐項狀態）。
- 完整端到端驗收：0 項。
- 獨立核准且可自動執行的技能：0 項。
- 最近一次現場規格驗證：42 個戰技 validator pass 為 0；獨立核准為 0。不得以 `implemented` 或 `execution_allowed` 單一欄位推定可用。

## 狀態定義

| 狀態 | 定義 |
|---|---|
| 未開始 | 尚未有可用實作 |
| 進行中 | 有部分程式／資料庫實作，但驗收條件未完成 |
| 待測試 | 主要程式已建立，等待指定測試或實戰驗證 |
| 已完成 | 規則、程式、權限、資源、回滾及端到端測試全部通過 |
| 待設計裁定 | 規則尚未定案；不得由 AI 自行補數值或開放執行 |

## 戰鬥規則基線

### 已確認規則

1. 正式戰鬥採回合制、2D 方格地圖；一般探索行動不必進入戰鬥回合流程。
2. 每回合長度為 6 秒。
3. 每回合 3 AP。
4. 移動使用動態格距，預設 1 格 = 1 公尺；地圖可設定其他格距。
5. 移動 AP：每 4 公尺消耗 1 AP，不足 4 公尺仍消耗 1 AP；公式為 `max(1, ceil(實際移動距離公尺 / 4))`。
6. 斜向移動按幾何距離計算，不以固定「斜走一格」取代距離。
7. 行動採混合制：主要／移動／附加／反應行動；特殊技能可突破一般限制，但必須在技能規格明定觸發、次數、限制與代價。
8. 行動順序採動態排序，不是固定先攻；加速、減速、眩暈、時間操控可影響排序。插隊或額外行動必須由技能明文授權，禁止無限連行。
9. 傷害、骰子、HP／MP／AP、物品及戰鬥狀態由伺服器規則引擎結算；AI GM 只能提出結構化行動提案，不能自行寫入數值。
10. 多目標：每個目標獨立命中／防禦判定與傷害結算；多段攻擊每一段獨立命中，不得由第一段命中推定後續命中。
11. 範圍形狀必須保留各自 footprint（直線、圓形、錐形、扇形、弧形等），不可全部轉成圓形。
12. 視線、射程、遮蔽物、地形與落點合法性在傷害／效果前檢查；地圖缺資料時交 GM 裁定，不得由 AI 虛構地形。
13. 持續效果依回合階段結算；需區分回合開始、行動、反應、回合結束 tick、持續時間遞減與到期清除。
14. 身體傷害不跨副本保留；靈魂、詛咒等靈魂相關效果保留。

### 尚待定案／不可自行補值

- 動態先攻的精確排程演算法、同速平手規則及插入行動的佇列處理。
- 主要／移動／附加／反應行動與 3 AP 的完整換算表；各技能 AP 必須依已核准規格，不得在通用入口硬編。
- 通用防禦公式、主動閃避／格擋／反擊的完整判定公式與 AP 成本（個別技能已明定者依技能原文）。
- 持續 N 回合是否包含建立效果當回合；來源未說明時保持 GM 裁定。
- 部分技能仍有公式衝突、範圍、抗性、抵抗、彈藥或中斷條件未定；以技能審核文件逐項列出的設計者裁定欄為準。
- 傷害抗性、護甲、護盾、元素互動的完整先後順序及各類特殊穿透規則，須由正式規則統一，不得由單一 resolver 推測。

## 13 個端到端里程碑

| # | 子系統 | 現況 | 完成驗收條件 |
|---:|---|---|---|
| 1 | 戰鬥建立／結束與回合流程 | 進行中 | 建立戰鬥、加入參戰者、開始、回合推進、結束、重連恢復均通過玩家／GM E2E |
| 2 | 6 秒回合、3 AP 與動態先攻 | 待設計裁定 | 定案排程演算法；回合計時、AP 重置、額外行動與狀態影響可重現測試 |
| 3 | 方格移動與地形 | 待測試 | 依格距、幾何距離計算 AP；障礙、佔格、合法路徑、移動紀錄及前端可達格均實測 |
| 4 | 射程、視線與攻擊 footprint | 進行中 | 單體／直線／圓形／扇形／弧形等各自有 fixture，測試牆、遮蔽、距離及樓層資料缺漏 |
| 5 | 普通攻擊、命中、防禦與反應 | 進行中 | 玩家與 NPC 的攻擊、固定防禦、閃避、格擋、反擊、反應 AP 與中斷流程完整測試 |
| 6 | 傷害、護甲、抗性、護盾與死亡 | 進行中 | 傷害公式、骰子、護甲／抗性／護盾順序、HP 歸零、瀕死／死亡與紀錄一致 |
| 7 | 戰技執行 | 進行中 | 學習狀態、武器、射程、AP／MP、快照版本、命中／未命中、效果與獨立審核整合 |
| 8 | 法術執行 | 進行中 | 施法時間、MP／AP、射程、命中、傷害與非傷害效果、取消／中斷／退款規則整合 |
| 9 | 狀態與持續效果 | 進行中 | 控制、增益／減益、DOT／HOT、疊加／刷新、抵抗、解除、tick、死亡清除及到期測試 |
| 10 | 多段、多目標、召喚與區域控制 | 進行中 | 每段／每目標獨立判定；召喚物生命週期、區域進出觸發、擊退落點及格子效果完整測試 |
| 11 | 蓄力、架勢、準備、擒拿與反擊 | 進行中 | 狀態建立、維持、消耗、中斷、掙脫、反應窗口、傷害觸發與事件紀錄完整測試 |
| 12 | NPC／AI GM 戰鬥接線 | 進行中 | NPC 使用同一規則引擎；AI 只提案；GM 覆核／否決；隱藏資訊與行動權限不越界 |
| 13 | 前端操作、即時同步、安全與 E2E | 進行中 | 點擊角色／移動／選技能／方向範圍／聊天區分流；雙帳號即時同步；權限、回滾、重送與瀏覽器 E2E 通過 |

## 已有實作證據（不代表端到端完成）

- 戰鬥 encounter、participant、action log、defense request、unit position、obstacle、effect、AI command 等資料表已存在。
- 已有戰鬥建立／開始／結束、回合推進、移動、普通攻擊、玩家防禦、反擊、傷害結算、效果 tick 等資料庫函式。
- 移動已建立動態格距與 AP 計算、位置紀錄及前端可達格顯示；尚欠實際登入瀏覽器移動驗收。
- 多目標幾何攻擊已有 line、circle、fan、arc、front_arc 目標解析與 GM-only 批次判定入口。另已部署 `public.resolve_combat_technique_attack_batch_geometry`，負責戰技學習／武器／射程／彈藥／MP 預檢、核准閘門、AP 與每目標攻擊紀錄快照；尚欠有效戰技獨立核准後的正向測試、各形狀 fixture、真實登入 GM E2E，以及逐目標傷害／效果整合。未登入呼叫新入口會正確拒絕。
- 法術已有部分傷害 DSL、治療、控制、護盾與效果入口；技能獨立核准閘門仍關閉，不能因為 resolver 存在而視為可施放。
- 戰技已有傷害 DSL、狀態 ledger、蓄力與準備狀態等基礎；多段、完整區域、格擋反擊、擒拿、區域控制仍未完整接通。
- 已有 rollback-only 測試覆蓋部分準備減傷、蓄力增傷、命中／未命中消耗與 HP 傷害中斷；尚無真實登入雙帳號瀏覽器 E2E。
- 目前無技能具備獨立核准並可自動執行的狀態。

## 私有戰技狀態資料表安全審查

2026-12-17 已完成唯讀權限與函式依賴審查：
- `private.combat_technique_states`、`private.combat_technique_state_events` 的 RLS 目前 disabled。
- 兩表 ACL 僅有 `postgres`；未授予 `anon` 或 `authenticated` 直接 SELECT／INSERT／UPDATE／DELETE。
- `anon` 沒有 `private` schema USAGE；`authenticated` 有 schema USAGE，但沒有兩表直接 ACL。
- 直接引用兩表的函式均由 `postgres` 擁有、使用 `SECURITY DEFINER` 與空 `search_path`；`postgres` 具 BYPASSRLS。玩家可呼叫的 `advance_combat_turn` 會先檢查登入身分與本場 GM／管理員權限；狀態建立／轉換入口亦有角色擁有者或本場 GM／管理員檢查。
- 因此目前沒有資料支持「玩家可直接存取這兩張表」的判斷。尚未查到 Data API 對 private schema 的專案設定，不能把 schema exposure 設定標示為已驗證。
- 本輪未啟用 RLS、未修改 ACL、未改動函式；避免在沒有政策設計與回歸測試前破壞受控的 SECURITY DEFINER 存取流程。
- 後續可評估以 RLS 作為 defense-in-depth，但需先確認 private schema API exposure 與所有 definer 函式依賴，再設計政策及測試；目前不是已確認的玩家直通漏洞。

## 每次任務更新規則

每個工作任務完成後，必須在本檔追加：
1. 任務名稱與日期。
2. 實際修改的檔案、migration、RPC 或資料表。
3. 驗收指令／測試案例與結果。
4. 未通過項目及原因。
5. 將上方 13 個里程碑狀態同步更新。
6. 只有完成全部驗收條件才能將里程碑改為「已完成」並增加 0/13 計數。

若只完成程式碼或資料庫部署，狀態維持「進行中」或「待測試」，不可提高端到端完成百分比。


## 2026-12-17 — 建立戰鬥系統驗收追蹤基線

- [x] 重新盤點 GDD、技能人工審核建議稿、先前已定案的移動／AP 規則與目前資料庫物件。
- [x] 建立本文件，定義 13 個端到端里程碑、狀態定義、規則基線與每次任務更新規則。
- [x] 將目前端到端完成數設為 0/13；此數字只統計通過登入玩家／GM E2E 的完整垂直切片，不抹除已存在的後端基礎。
- [x] 記錄新戰技批次幾何攻擊入口及其未登入拒絕測試。
- [ ] 真實登入 GM／玩家瀏覽器 E2E。
- [x] 完成 technique state ledger 兩張資料表的 ACL、schema USAGE 與函式權限審查；目前無直接玩家表權限，Data API schema exposure 設定仍待確認。

### 本次資料庫檢查
- 42 個戰技的完整 validator pass：0。
- 獨立核准戰技：0；可自動執行戰技：0。
- 新增 `resolve_combat_technique_attack_batch_geometry`：已部署；`SECURITY DEFINER`、空 `search_path`、authenticated 可呼叫、anon 不可呼叫。
- 未登入呼叫該 RPC：正確回傳「請先登入」並拒絕。
- `private.combat_technique_states` 與 `private.combat_technique_state_events` 的 RLS 目前為 disabled；Supabase schema audit 標記 critical。尚未確認 schema exposure 與正確政策，因此未自動啟用 RLS。


## 2026-12-17 — 第一輪程式碼盤點與前端重複項修正

- [x] 檢查目前 index.html 的 DOM ID 唯一性。
- [x] 移除法術資料庫區塊中重複的第二套法術試算器，保留原本較完整、可載入法術公式並編輯 B／INT／骰池的試算器。
- [x] 移除只服務於已刪除重複試算器的選單函式與事件處理器。
- [x] 將技能批次狀態篩選欄位改名為 skillBatchStatusFilter，保留 skillBatchStatus 作為狀態輸出區，修正篩選選單與驗證訊息共用同一 DOM ID 的問題。
- [x] 靜態檢查目前 HTML：所有 id 唯一；法術試算器容器、按鈕、結果區各 1 個；戰鬥管理容器 1 個；技能狀態篩選與輸出各 1 個。
- [x] 確認修改後仍保留正式戰鬥管理、角色規則書、副本大廳等原有頁面區塊。
- [ ] 尚未完成瀏覽器實際操作測試及 GitHub Pages 部署後檢查；此任務不提高 0/13 端到端完成數。

### 本次審查發現、尚待處理
- [ ] 追查 110 份歷史 patch 與 117 筆遠端 migration history 的版本差異；不可直接重播或刪除。
- [x] 已核對兩張私有表的直接讀寫函式、schema USAGE 與 ACL；RLS 尚未啟用，因目前透過受控 SECURITY DEFINER 存取，另待確認 Data API schema exposure。
- [ ] 逐一追蹤戰鬥攻擊、防禦、傷害、狀態與法術／戰技執行器的實際呼叫鏈，標記未呼叫、被 gate 阻擋及重複入口。
- [ ] 建立登入玩家與 GM 的瀏覽器端到端測試。

### 本次驗收結果
- 修改 commit：17c6fe1bd3497a4252e9095822e3a1dbb42d39f6。
- DOM ID 重複數：0。
- 重複法術試算器：由 2 套整理為 1 套。
- 重複事件綁定：移除一個失效的重複法術試算事件處理器。
- 殘留函式呼叫：移除已刪除的 renderSpellSelect() 呼叫，靜態搜尋確認引用數為 0。
- 技能批次狀態欄位：篩選與輸出分離。
- GitHub Actions：此 commit 未回傳 push workflow run；尚不能視為 CI 或瀏覽器測試通過。


## 2026-12-17 — 第二輪：私有狀態權限與普通攻擊呼叫鏈審查

### 已完成檢查
- [x] 重新讀取 Supabase 專用技能與 Postgres/RLS 最佳實務指引。
- [x] 查詢兩張 technique state ledger 資料表的 RLS、owner、ACL，以及 private schema USAGE 權限。
- [x] 查詢直接引用兩張資料表的 routines、SECURITY DEFINER、owner、search_path 與 anon/authenticated EXECUTE 權限。
- [x] 追查普通攻擊入口、玩家攻擊申請、GM／管理員 trusted attack resolver、玩家防禦回應與傷害結算入口。
- [x] 將舊的「RLS critical 必須先修」描述更新為實際權限審查結果；未盲目啟用 RLS。

### 普通攻擊目前可追蹤的資料庫路徑
1. 目前 `index.html` 的玩家操作介面不是呼叫 `public.submit_combat_attack_request`；它直接呼叫 `public.resolve_combat_attack_trusted`。該入口在資料庫內會檢查登入者、角色擁有權與行動限制，玩家對其他玩家角色的攻擊會轉交私有 PVP request 流程。資料庫函式 `submit_combat_attack_request` 在目前前端沒有直接呼叫點，列為「疑似舊入口／待確認是否可退役」，不可直接刪除。
2. GM 管理介面同樣呼叫 `public.resolve_combat_attack_trusted`，可選固定或主動防禦；玩家介面固定防禦，由目標玩家收到 pending defense request 後呼叫 `public.resolve_combat_player_defense`。
3. `public.resolve_combat_player_defense` 供防禦角色擁有者或本場 GM 回應 pending defense request；扣 1 AP、擲防禦骰、更新原攻擊 log，並建立防禦 log。
4. `public.resolve_combat_damage_roll` 由伺服器擲傷害骰，再呼叫私有傷害 resolver；傷害 resolver 會檢查本場 GM／管理員權限（或受控 AI attack 授權）、重複結算、目標存活，並依序處理裝備護甲、已實作的準備減傷、護盾吸收、HP／失能／死亡與 damage event。
5. 上述資料庫函式鏈存在，但尚未通過登入玩家與 GM 的真實瀏覽器流程，不能宣稱普通攻擊垂直切片已完成。

### 本輪發現、尚待處理
- [ ] 普通攻擊 trusted resolver 目前固定攻擊成本 2 AP、反應成本 1 AP；這與每回合 3 AP 基線相容，但尚無「普通攻擊必定 2 AP」的正式設計裁定，不應將此值擴散成通用規則。
- [ ] 舊版 `private.resolve_combat_attack` 及對應 public wrapper 目前 authenticated EXECUTE=false；需檢查前端是否仍呼叫舊 wrapper，避免無作用 UI。
- [ ] 傷害 resolver 對一般 attack log 使用 physical mitigation；武器傷害 resolver 需另行追蹤，確認武器規格與該入口的整合。
- [ ] 仍需檢查攻擊結果到傷害結算的 GM UI／前端事件串接、反擊機會後續攻擊流程，以及玩家攻擊申請由 GM 覆核的實際狀態轉換。
- [ ] 仍需建立登入雙角色的攻擊命中、未命中、主動防禦成功／失敗、傷害與回滾測試。

### 本輪驗收結果
- technique state tables direct ACL：只有 postgres；anon/authenticated 無直接表權限。
- private schema USAGE：anon=false、authenticated=true。
- 相關 definer routine owner：postgres；search_path 固定空字串；postgres BYPASSRLS=true。
- attack / defense / damage 函式與公開 wrapper 已查明簽章及 authenticated EXECUTE 狀態；未執行任何資料修改。
- 未執行 signed-in browser E2E；0/13 端到端完成數維持不變。


## 2026-12-17 — 第三輪：前端普通攻擊／傷害流程接線盤點

### 前端實際呼叫點
- [x] 玩家 HUD 的「擲骰並結算攻擊」呼叫 `resolve_combat_attack_trusted`，固定防禦模式；命中後顯示待結算提示並重新載入遭遇戰資料。
- [x] 玩家 HUD 的 pending defense 呼叫 `resolve_combat_player_defense`；防禦成功、失敗及反擊機會均重新載入資料。
- [x] 玩家 HUD 的反擊機會呼叫 `resolve_combat_counter_attack_trusted`；成功後顯示命中待傷害結算。
- [x] GM 管理面板呼叫 `resolve_combat_attack_trusted`，可選固定或主動防禦。
- [x] GM 管理面板的反擊機會呼叫 `resolve_combat_counter_attack_trusted`。
- [x] GM 的待結算命中傷害卡片有三條分支：已學戰技 `resolve_combat_technique_damage`、攻擊當下武器快照 `resolve_combat_weapon_damage`、GM 特殊裁定 `resolve_combat_damage_roll`。
- [x] 法術待結算另有 `resolve_combat_spell_damage` 分支，不與普通物理攻擊傷害卡片混用。
- [x] 前端呼叫的 public wrappers 均有 authenticated EXECUTE，anon EXECUTE=false；wrapper 為 SECURITY INVOKER，實際敏感操作交由 private SECURITY DEFINER 函式進行權限檢查。

### 發現的舊入口與文件不一致
- `public.submit_combat_attack_request` 在目前 `index.html` 沒有呼叫點；玩家 HUD 實際直接呼叫 `resolve_combat_attack_trusted`，PVP request 由該入口內部轉交。這個 RPC 暫列疑似舊入口，尚未確認其他用戶端是否使用，不刪除。
- 前一輪追蹤文件將玩家攻擊描述成直接呼叫 `submit_combat_attack_request`，已修正為與前端程式一致的呼叫鏈。
- 前端沒有直接呼叫舊版 `resolve_combat_attack`；目前只呼叫 trusted wrapper，故未發現舊版攻擊 RPC 的前端殘留引用。

### 尚未完成
- [ ] 目前 GM 傷害卡片允許手動輸入骰池、固定加值及額外護甲減傷，這是明確標示的 GM 特殊裁定分支；仍需測試其權限、數值邊界與重複結算保護。
- [ ] 確認 `resolve_combat_attack_trusted` 內部呼叫的舊版私有單目標 resolver 是否仍為必要核心依賴；不能因前端不直接呼叫就刪除。
- [ ] 實際驗證命中紀錄、傷害卡片、武器快照、戰技選擇與 HP 更新能在真實資料下完整串接。
- [ ] 驗證玩家對玩家攻擊會正確建立 request，防禦後命中傷害卡片能由 GM 正確結算；同時測試防禦成功後不顯示待傷害卡片。
- [ ] 瀏覽器登入 E2E 與兩帳號即時同步仍未執行。

### 本輪驗收
- 靜態檢查 `index.html`：玩家攻擊、防禦、反擊、GM 攻擊、GM 反擊、戰技／武器／自訂傷害與法術傷害呼叫點均存在。
- 搜尋 `index.html`：沒有 `submit_combat_attack_request` 或舊版 `resolve_combat_attack` 的呼叫；有 `resolve_combat_attack_trusted`、`resolve_combat_player_defense`、`resolve_combat_counter_attack_trusted`、`resolve_combat_technique_damage`、`resolve_combat_weapon_damage`、`resolve_combat_damage_roll`、`resolve_combat_spell_damage`。
- Supabase 查詢確認 6 個 public RPC wrapper 均 authenticated EXECUTE=true、anon EXECUTE=false；wrapper 為 SECURITY INVOKER，private resolver 負責權限驗證。
- 未修改前端或資料庫程式；本輪為接線盤點與文件更正。
- 未執行瀏覽器 E2E；端到端進度仍為 0/13。


## 2026-12-17 — 第三輪：前端普通攻擊／防禦／傷害接線盤點

### 檢查範圍
- 讀取目前 main 分支 `index.html`（414,044 字元），靜態搜尋所有 Supabase RPC 呼叫與戰鬥 UI 事件委派。
- 逐一核對玩家 HUD、GM 戰鬥面板、待防禦請求、反擊機會、待結算傷害與 GM 申請覆核的 UI 片段。
- 本輪是靜態程式碼盤點，沒有執行瀏覽器或真實帳號操作。

### 已確認前端接線
- 玩家 HUD 的攻擊按鈕呼叫 `resolve_combat_attack_trusted`；使用者只能選目標、攻擊屬性與已學戰技，攻擊值、裝備、彈藥、射程、AP 等交伺服器處理。
- GM 戰鬥面板亦呼叫同一 trusted attack RPC，並提供固定防禦／主動反應模式選項。
- 玩家防禦按鈕呼叫 `resolve_combat_player_defense`；玩家可回應待處理防禦請求，前端會依閃避／格擋自動選擇 DEX／STR。
- 玩家與 GM 面板均有反擊 UI，分別呼叫 `resolve_combat_counter_attack_trusted`。
- GM 面板會顯示命中但尚未結算的攻擊，並依選擇走向 `resolve_combat_weapon_damage`、`resolve_combat_technique_damage` 或 `resolve_combat_damage_roll`。武器傷害使用攻擊當下快照，戰技傷害讀取正式資料，通用骰池僅保留 GM 特殊裁定用途。
- 法術施放及待結算法術傷害另走獨立 RPC，不與普通攻擊傷害 UI 混用。
- GM 申請覆核 UI 使用 `complete_combat_attack_request` 核對攻擊紀錄，拒絕則呼叫 `review_combat_action_request`。

### 找到的未接線／待釐清項目
- [ ] `submit_combat_attack_request` 在目前 `index.html` 中沒有任何 RPC 呼叫；前端玩家攻擊按鈕直接呼叫 `resolve_combat_attack_trusted`。需追查此 RPC 是否只供其他入口使用，或已成為無前端呼叫者的舊 API；本輪不刪除資料庫函式。
- [ ] GM 申請覆核的「完成」流程要求人工貼上正式攻擊紀錄 ID；雖有資料庫核對，不過 UI 尚未自動關聯該申請對應的攻擊紀錄，容易貼錯或操作中斷。
- [ ] 玩家 HUD 攻擊採固定防禦參數；玩家目標的主動防禦由待處理防禦請求另行回應。仍需實測 NPC、玩家目標兩種情境，確認 server-side 分流與狀態更新。
- [ ] 傷害表單提供 GM 自訂骰池與固定加值；需再核對一般攻擊是否必須優先使用武器快照，以及無武器時的傷害規則，避免 GM 自訂欄位被誤當成玩家通用規則。
- [ ] 前端成功後重新載入 encounter，但沒有瀏覽器測試確認 realtime、重複點擊、網路失敗後重試與重複結算防護的實際體驗。

### 靜態驗收結果
- `index.html` 共找到 58 個 Supabase RPC 呼叫點。
- `resolve_combat_attack_trusted`：2 處（玩家 HUD、GM 面板）。
- `resolve_combat_player_defense`：1 處（玩家防禦）。
- `resolve_combat_counter_attack_trusted`：2 處（玩家 HUD、GM 面板）。
- `resolve_combat_damage_roll`：1 處（GM 通用傷害裁定分支）。
- `resolve_combat_weapon_damage`：1 處（GM 武器快照傷害分支）。
- `resolve_combat_technique_damage`：1 處（GM 戰技傷害分支）。
- `submit_combat_attack_request`：0 處；僅能確認前端沒有呼叫，不能據此判斷 DB 函式可刪除。
- 未執行瀏覽器 E2E；里程碑 5、6 仍為進行中，端到端完成度維持 0/13。


## 2026-12-17 — 第四輪：GM 攻擊申請自動關聯攻擊紀錄

### 查明原本已存在的資料庫能力
- `public.combat_action_requests` 已有 `resolved_action_log_id` 欄位，且有指向 `combat_action_logs.id` 的 foreign key。
- `private.ir_complete_combat_attack_request(uuid,uuid)` 已在資料庫端驗證申請狀態、GM／管理員權限、encounter、actor、target、action_type、執行者、建立時間與攻擊結果，再將正式 log id 寫入 `resolved_action_log_id`。
- 因此不需要新增 migration 或資料庫欄位；原本問題是前端沒有利用已存在的關聯欄位／紀錄資料，反而要求 GM 手動貼 ID。

### 已修改
- GM 戰鬥面板讀取 action logs 時增加 `performed_by` 欄位。
- 待處理申請會自動尋找同一 encounter、actor、target、由目前 GM 執行、時間不早於申請建立時間，且結果屬正式攻擊結果的紀錄。
- 若只有一筆符合，直接預選該紀錄；若有多筆，顯示下拉選單讓 GM 選擇；若沒有，停用「完成攻擊申請」按鈕並提示先完成正式攻擊判定。
- 移除手動輸入攻擊紀錄 UUID 的 prompt；仍呼叫既有 `complete_combat_attack_request`，保留資料庫端完整驗證。
- 沒有新增猜測式「最新一筆攻擊」自動關聯，避免同一角色對同一目標多次攻擊時誤綁紀錄。

### 驗收
- 靜態確認前端 query 已包含 `performed_by`，候選條件與 DB function 驗證條件一致。
- 靜態確認手動輸入 UUID 的 prompt 已移除，完成申請仍呼叫原有安全 RPC。
- 本次只修改前端 `index.html`，沒有資料庫 schema／RPC 變更。
- 尚未執行瀏覽器登入 E2E、GM 申請操作與即時同步測試；不能宣稱 UI 實際流程已通過。
- 戰鬥端到端里程碑仍維持 0 / 13（0%）。
