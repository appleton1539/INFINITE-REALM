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


## 文件整理紀錄
- 移除重複且已過時的第三輪接線紀錄。該段落錯誤記載 GM 申請仍需手動貼上攻擊紀錄 ID，與第四輪已完成的自動關聯功能矛盾。
- 保留較新的第三輪接線盤點（含 RPC 權限核對）及第四輪自動關聯實作紀錄。
- 本次僅整理文件，端到端完成度維持 0/13。


## 2026-12-17 — 第五輪：普通武器／戰技／GM 傷害 resolver 差異審查

### 審查範圍
- 重新讀取 Supabase 與 Postgres 最佳實務技能。
- 檢查 `public.resolve_combat_weapon_damage`、`public.resolve_combat_technique_damage`、`public.resolve_combat_damage_roll` 的 public wrapper 及 private SECURITY DEFINER 實作。
- 本輪只讀取函式定義，沒有修改資料庫、玩家資料或技能規格。

### 已確認共同防護
- 三種傷害入口都要求登入，並鎖定攻擊紀錄及遭遇戰資料列。
- 都只接受尚未結算的 `action_type='attack'` 且 `result='hit'`（GM 通用傷害另允許 spellcasting）。
- 都檢查 `damage_resolution`，避免同一攻擊重複扣 HP。
- 武器傷害從攻擊紀錄的 `weapon_snapshot` 讀骰式，不直接信任前端傳入骰式；並要求指定武器確實存在於該次攻擊快照。
- 戰技傷害核對攻擊時的 technique_id、spec snapshot、rule_version、獨立審核 readiness、角色已學會且啟用、MP 已在攻擊階段預扣，並由 server-side DSL 計算傷害。
- 三種入口最終都呼叫共同 `private.resolve_combat_damage`，由共同流程處理 mitigation、護盾、HP／死亡等結算；外層 resolver 寫回各自的 server roll／technique resolution 資料。

### 找到的差異與風險
- [ ] `private.resolve_combat_weapon_damage` 的授權條件目前只允許本場 GM、admin/super_admin，沒有戰技 resolver 已支援的玩家本人 PVP／counter attack 分支，也沒有 AI attack damage 授權分支。若設計預期玩家自行結算自己的 PVP／反擊武器傷害，該路徑會被拒絕；目前 GM 傷害卡片仍可代為結算。需要先確認實際遊戲流程及測試，不直接放寬權限。
- [ ] 武器 resolver 未像戰技 resolver 一樣檢查攻擊者在傷害結算當下是否死亡／失能；但攻擊 log 已先成立，是否應允許已發出的攻擊在攻擊者後續失能後繼續結算，屬規則語意，不應直接加上檢查。
- [ ] 武器與 GM 自訂傷害 resolver 都接受 GM 傳入額外護甲減傷；資料庫限制 0–100000，並非由角色裝備自動推導。需確認這個欄位是否純粹 GM 特殊裁定，避免一般玩家可控制。
- [ ] GM 通用傷害 resolver 允許 `spellcasting` log，但法術另有獨立傷害入口；需再確認這是特定 GM 補救路徑或重複執行面，不能單憑存在就刪除。

### 驗收結果
- [x] 查明三種 resolver 的精確簽章及 public wrapper 委派目標。
- [x] 確認武器骰式取自 server snapshot，戰技傷害取自攻擊時規格 snapshot 與 DSL。
- [x] 確認重複結算防護及共同 damage resolver 呼叫。
- [ ] 尚未執行 signed-in browser E2E、真實武器攻擊、PVP、反擊及 GM 傷害表單測試。
- [ ] 尚未執行 rollback fixtures 驗證 HP、護盾、action log 與 damage event 原子性。
- 本輪未修改程式或資料庫；0/13 端到端完成度維持不變。


## 2026-12-17 — 第六輪：共同傷害結算核心與交易原子性審查

### 已檢查的執行順序
`private.resolve_combat_damage(uuid,numeric,numeric,text)`：
1. 驗證登入、傷害數值範圍、命中攻擊／施法紀錄及本場 GM／管理員（或受控 AI attack damage）權限。
2. `combat_action_logs` 與 encounter 使用 `FOR UPDATE` 鎖定；拒絕已含 `damage_resolution` 的重複結算。
3. 目標角色列使用 `FOR UPDATE`，再檢查目標存活狀態。
4. 讀取有效裝備護甲，並呼叫 `ir_calculate_damage_mitigation`。
5. 物理攻擊套用 active technique physical damage reduction。
6. 依建立時間逐一鎖定護盾效果並扣除吸收量。
7. 計算 HP，寫回 current_hp／incapacitated／dead／death_threshold。
8. 更新 action log 為 `hit_damage_applied` 並寫入 `damage_resolution`。
9. 呼叫 `ir_record_damage_event_and_retest` 建立 damage event，並處理受傷後控制效果抵抗重擲。
10. 回傳完整傷害摘要。

### 已確認的安全與一致性機制
- 目標、攻擊紀錄、遭遇戰與護盾列有鎖定，能降低並發重複扣血／重複消耗護盾的競態。
- action log 在完成結算前不先標記成功；同一 SQL 函式呼叫中任一未捕捉例外會使整個 PostgreSQL statement transaction rollback，包含 HP、護盾、action log、damage event 與 retest 寫入。
- 角色死亡由 character_data 更新觸發效果取消、召喚 NPC 死亡標記及死亡紀錄等 trigger；若 trigger 失敗亦會使同一交易失敗回滾。
- damage event helper 在建立事件後會處理符合條件的 after_any_damage 抵抗重擲；若重擲資料缺失而 raise exception，前面的事件與傷害變更也在同一交易回滾。
- mitigation helper 目前明確支援 physical、non_elemental、fire、ice、lightning；元素抗性先於護甲計算，helper 將實際護甲套用上限限制為不超過抗性後傷害。

### 發現的程式碼品質問題／待驗證項目
- [ ] `resolve_combat_damage` 寫入 `damage_resolution` JSON 時，`damage_mitigation` key 重複出現；JSONB 會保留最後一個值，結果可能不變，但這是冗餘／易誤導程式碼，應在下一次函式整理時刪除重複 key。
- [ ] 同一函式的 JSON 組裝區有異常縮排／空白片段，雖然 SQL 函式已成功建立且可被呼叫，仍應整理並做輸出回歸測試。
- [ ] 目前共用 damage resolver 對 action_type='attack' 一律標記 physical，spellcasting 一律標記 non_elemental；元素法術必須確認其獨立法術傷害路徑是否會傳入正確元素 mitigation，不能假設這個共用入口已處理所有元素傷害。
- [ ] 目標 HP 以 `round(v_hp_before - v_remaining)` 計算；需確認系統所有傷害數值採整數 HP，若允許小數傷害則會四捨五入，與事件中 `hp_damage` 及 `hp_before-hp_after` 可能不同。
- [ ] 本輪沒有執行真實資料寫入測試或 rollback fixture；交易原子性是依 PostgreSQL 單一函式呼叫／例外語義與函式呼叫鏈檢查，尚非實測通過。
- [ ] 需要補測：多護盾依序吸收、護甲大於傷害、HP 降至 0、HP 降至 -CON、並發重複結算、damage event retest 例外回滾。

### 本輪驗收
- [x] 取得共同 damage resolver 完整函式定義。
- [x] 取得 mitigation helper 與 damage event/retest helper 函式定義。
- [x] 查明 character death 相關 triggers。
- [x] 確認 action log、encounter、target、shield row locks 與重複結算 guard。
- [ ] 未執行 signed-in browser E2E 或可寫入的 rollback fixtures。
- 0/13 端到端完成度維持不變；本輪沒有資料庫修改。


## 2026-12-17 — 第八輪：確立整數 HP 與傷害紀錄一致性

### 規則裁定
- 使用者明確裁定：HP 不允許小數，一律四捨五入。
- 傷害減免、護盾吸收及中間傷害計算仍可保留 numeric 小數；只有角色 HP 與對外 `hp_damage` 使用整數結果。

### 已部署修正
- Migration：`20261217182000_enforce_integer_hp_damage_rounding`
- `private.resolve_combat_damage` 讀取目標目前 HP 時先 `round()`，避免舊資料中的小數 HP 延續進入新計算。
- 傷害結算後仍以 `round(hp_before - post_shield_damage)` 計算整數 HP，並受 `-CON` 下限限制。
- `damage_resolution.hp_damage`、RPC 回傳 `hp_damage`、action log 顯示的 HP 扣除量，統一改為實際整數 HP 差值 `greatest(0,hp_before-hp_after)`。
- 新增 `post_shield_damage` 保留護盾吸收後的精確小數傷害，避免失去中間計算資訊。
- 移除 `damage_resolution` JSONB 內重複的 `damage_mitigation` key。
- damage event helper 原本已收到實際 HP 差值，本輪保留既有行為。

### 驗證
- [x] Migration 成功部署。
- [x] 重新讀取函式定義，確認 HP 輸入 round、HP 輸出 round、兩個 hp_damage 欄位使用實際整數差值，並保留 post_shield_damage。
- [x] 確認 duplicate damage_mitigation JSON key 已移除。
- [x] 純數值測試：10 HP 受 0.4 傷害 → 10 HP、扣除 0；受 0.6 → 9 HP、扣除 1；受 1.5 → 9 HP、扣除 1；1 HP 受 1.5 → -1 HP、扣除 2。
- [x] 舊小數 HP 10.7 在下一次傷害結算時先 round 成 11，再依整數 HP 規則處理。
- [ ] 尚未用真實角色資料執行 signed-in E2E；尚未執行完整 rollback fixtures、並發重複結算及多護盾測試。
- [ ] 尚未全庫盤點治療、資源同步、角色初始化等其他 HP 寫入入口；本次只修正共同傷害 resolver。
- 端到端完成度維持 0/13，沒有將單一函式修正誤報為戰鬥流程完成。


## 2026-12-17 — 訓練中心 AI 對話輸入欄位修正（非戰鬥里程碑）

### 問題與原因
- [x] 檢查訓練中心的 AI 對話 DOM 與事件綁定。
- [x] 確認 `trainingAiPrompt` 原本是獨立的原生 `textarea`，沒有包在 `.field` 容器內，因此未套用網站既有輸入欄位樣式，呈現瀏覽器預設窄小尺寸。
- [x] HTML 未設置 `disabled`／`readonly`；送出事件與 Enter／Shift+Enter 事件綁定存在。原始問題主要是輸入區未套用一致的版面樣式，單憑靜態檢查不能證明使用者瀏覽器當時的鍵盤輸入事件故障。

### 已修改
- [x] 將輸入框包入 `.field.wide` 容器，讓其佔滿訓練助理卡片寬度。
- [x] 新增 `#trainingAiPrompt` 專屬樣式：全寬、深色背景、明確邊框、可調整高度、focus 狀態及文字游標。
- [x] 更新 placeholder，說明 Enter 傳送、Shift+Enter 換行。

### 驗收與限制
- [x] GitHub 更新成功，commit：`8caa3c047177ad8743e629e1b50da9500fbfa890`。
- [x] 靜態確認輸入框仍使用原本 `trainingAiSendBtn` 送出事件及 `trainingAiPrompt` 鍵盤事件，不更動 AI API 呼叫邏輯。
- [ ] 尚未在使用者的 Chrome 實際點擊輸入、輸入文字並傳送測試；需部署快取更新後由瀏覽器驗收。
- 戰鬥端到端里程碑維持 **0 / 13（0%）**；此 UI 修正不屬於戰鬥子系統完成驗收。


## 2026-12-17 — 第九輪：整數 HP 全庫寫入入口盤點

### 盤點範圍
- [x] 查詢 public/private schema 中與 current_hp、max_hp、HP.value、HP 傷害／回復欄位相關的資料庫函式。
- [x] 檢查主要 HP 寫入函式、角色資源同步 trigger、復活與副本 GM 資源調整入口。
- [x] 統計目前角色 JSONB HP 欄位的小數資料筆數。
- [x] 確認 HP 相關資料表欄位型別及事件紀錄型別。

### 已確認符合整數規則的入口
- private.resolve_combat_damage：上一輪已修正，讀取及寫回 HP 均四捨五入。
- private.ir_sync_character_resources：角色建立／更新時將 current_hp、max_hp 正規化為 integer，並限制在 -CON 至 max HP；角色初始化預設滿 HP。
- private.ir_apply_instance_resource_change：HP 參數及結果變數為 integer，並限制 HP 範圍。
- private.ir_revive_character_from_death：明確拒絕非正整數的復活 HP。
- private.record_spell_effect：最終 HP 值已有 round()；但舊資料讀取基準值仍需先 round，避免事件前值帶小數。
- private.resolve_combat_spell_damage：寫回 HP 已 round；讀取前值仍需統一 round。
- private.ir_reconcile_con_after_effect_end：只依 HP 判斷死亡／失能並更新狀態，不改寫 HP 數值。

### 找到需要修正的 HP 寫入／事件一致性風險
- [ ] private.ir_apply_instant_damage_trusted：v_hp_before 與 v_hp_after 以 numeric 直接計算，沒有在函式本身明確 round。character trigger 會把最終儲存值 round，但 damage event／回傳摘要可能使用未正規化的中間值。
- [ ] private.ir_tick_encounter_effects_trusted：DOT／HOT 直接以 numeric current HP 計算，部分 v_next 未明確 round；雖有 character trigger 正規化儲存值，仍需確保事件、結果摘要與實際 HP 完全一致。
- [ ] private.tick_character_effect：DOT／HOT 同樣有未明確 round 的 HP 中間值及結果值。
- [ ] private.record_spell_damage_batch：批次傷害的 v_next 未明確 round；trigger 可能只正規化資料列，造成傷害事件／回傳的 hp_before、hp_after 與實際 HP 不一致。
- [ ] private.record_spell_effect：最終值已 round，但讀取的舊 current_hp 尚未在函式內正規化，需讓 damage event 的 hp_before 與實際 HP 一致。
- [ ] private.resolve_combat_spell_damage：最終 HP 已 round，但 hp_before 的來源值尚未在讀取時 round，需確認傷害事件與 log 使用的前值語意一致。

### 資料表與現況
- public.characters.character_data 為 JSONB；HP 主要儲存於 derived_stats.current_hp，舊路徑 derived_stats.HP.value 作為 fallback。
- private.combat_damage_events.hp_damage/hp_before/hp_after 與 public.character_life_events.hp_value 為 numeric 紀錄欄位，必須由寫入函式提供整數值。
- public.instance_resource_events.hp_delta/hp_before/hp_after 為 integer。
- 目前 public.characters 共 2 筆；current_hp 小數筆數 0、max_hp 小數筆數 0、舊版 HP.value 小數筆數 0。未修改任何玩家資料。

### 本輪驗收與限制
- [x] 取得 HP 相關函式清單及主要寫入函式定義。
- [x] 確認角色現有 HP 欄位沒有小數資料。
- [x] 確認角色資源同步 trigger 已具備整數 round 與範圍限制。
- [ ] 本輪尚未部署 migration；上述函式的中間值／事件一致性修正待下一輪以精確函式定義替換並逐項驗證。
- [ ] 尚未執行治療、復活、DOT／HOT、批次法術傷害的真實登入 E2E 或 rollback fixtures。
- 端到端完成度維持 **0 / 13（0%）**；本輪為資料庫盤點，沒有把既有 trigger 的正規化誤報為所有 HP 寫入路徑均已完成。


## 2026-12-17 — 第十輪：整數 HP 結算一致性補強＋標準異常狀態圖鑑

### A. HP 寫入路徑補強

#### 已部署 migration
- [x] Migration：`normalize_hp_rounding_across_effect_resolvers`。
- [x] `private.ir_apply_instant_damage_trusted`：HP 讀取先 round，HP 寫回 round；事件與 HP 前後值使用整數基準。
- [x] `private.ir_tick_encounter_effects_trusted`：DOT／HOT 讀取 HP 先 round，傷害／治療後 HP round，HOT 最大 HP 上限也 round。
- [x] `private.tick_character_effect`：DOT／HOT 讀取 HP 先 round，傷害／治療結果 round，HOT 最大 HP 上限也 round。
- [x] `private.record_spell_damage_batch`：批次傷害讀取 HP 先 round，結果 HP round。
- [x] `private.record_spell_effect`：HP 治療／傷害路徑讀取 HP 先 round，原本最終寫入 round 保留。
- [x] `private.resolve_combat_spell_damage`：HP 前值讀取 round，最終 HP round 保留。
- [x] 保留護盾吸收及傷害中間值的 numeric 精度；只對 HP 值與實際 HP 差值採整數規則。

#### 驗證
- [x] 重新查詢六個函式定義，確認對應 round 表達式已部署。
- [x] PostgreSQL numeric 四捨五入測試：0.4 → 0、0.5 → 1、0.6 → 1、1.5 → 2。
- [ ] 尚未以實際登入角色跑 DOT／HOT／法術批次傷害及 exception rollback fixtures；資料庫定義確認不等於 E2E 完成。
- [ ] 尚需確認所有事件欄位都使用實際 HP 差值，特別是複合效果與舊版 spell effect fallback。

### B. 標準異常狀態資料庫與網站圖鑑

#### 資料庫現況確認
- [x] 確認既有 `public.combat_effect_definitions` 已存在，RLS enabled，無須另建重複狀態資料表。
- [x] 確認既有標準效果定義共 42 筆，技能來源規格 `combat_effect_specs` 共 137 筆，active `character_effects` 當下為 0 筆。
- [x] 以 effect_family 篩選出 27 筆異常狀態類型：行動控制 12、感知／行動干擾 3、持續傷害 4、負面修正 5、複合／衍生 2、資源汲取 1。
- [x] 既有冰凍規則核對：`ice_nova_root` 只封鎖移動；`freezing` 為一般完全凍結，結束後衍生 `frostbite`；凍傷數值仍由來源技能提供。
- [x] 既有狀態定義保留 required_parameters、prohibited_interpretations 及來源技能缺欄 fail-closed 規則。

#### 已修改
- [x] 新增網站導覽「異常狀態圖鑑」與獨立頁面。
- [x] 圖鑑即時讀取 `combat_effect_definitions`，不建立第二套前端靜態資料來源。
- [x] 支援名稱／識別碼搜尋及分類篩選；顯示定義、必要規格欄位與禁止推定事項。
- [x] 將寄生／生命汲取納入資源汲取分類。
- [x] 新增文件 `docs/combat/STATUS_TAXONOMY.md`，記錄 27 種標準狀態及冰凍系列強制區分。

#### 權限與驗收
- [x] 資料表維持 RLS enabled。
- [x] 新增 anon SELECT grant 與 RLS SELECT policy；不授予匿名寫入。
- [x] 以 `SET LOCAL ROLE anon` 查詢，成功讀取 27 筆狀態定義。
- [x] 靜態檢查網站導覽、頁面 ID、載入 hook、資料庫查詢及分類清單均存在。
- [ ] 尚未在 Chrome 實際開啟圖鑑、逐項搜尋／篩選及檢查手機版排版。
- [ ] 圖鑑只展示規則定義，不代表 27 種狀態都已有可執行 runtime；技能規格 gate 與執行器仍各自獨立。

### 本輪檔案與 commits
- `index.html`：異常狀態圖鑑，commit `c7eedf2a25a8d66555af480ad661ac9564e9aca2`。
- `index.html`：補入寄生／生命汲取分類，commit `332910569e37d33d04af865b6edec0e563372c77`。
- `docs/combat/STATUS_TAXONOMY.md`：commit `e9814bd857d38bd0d684fe8a6be62a2e534548f6`。
- `supabase/migrations/20261217193000_expose_combat_effect_definitions_for_public_catalog.sql`：commit `b5b6856443e8d1270fe6341b629ddb6860343998`。
- `supabase/migrations/20261217194000_normalize_hp_rounding_across_effect_resolvers.sql`：commit `d6e6b139d6349082e7bf2383741c28959419ab36`。
- HP migration 已透過 Supabase apply_migration 成功部署；狀態目錄匿名讀取權限 migration 亦已部署。
- 端到端戰鬥完成度維持 **0 / 13（0%）**；本輪資料庫修正與圖鑑頁面尚未通過登入玩家／GM 的完整戰鬥 E2E。


## 2026-12-18 — 第十一輪：標準異常狀態執行器覆蓋盤點

### 資料庫來源元件統計
- [x] 重新盤點 137 筆 `combat_effect_specs` 的 `effect_components`：
  - damage：61（法術 23、戰技 38）。
  - text_rule：72（法術 68、戰技 4）；文字契約，不是 runtime。
  - heal：1（法術 1）。
  - movement_restriction：2（戰技 2）。
  - defense_break：1（戰技 1）。
- [x] 確認 movement_restriction 的 BOW-004、MAR-002 及 defense_break 的 SWR-004 都有 `independent_approval_and_runtime_integration` missing field，且 `execution_allowed=false`。
- [x] 確認目前標準異常狀態中，沒有任何一個具有已核准且完整的來源技能效果元件；不能將定義表存在或 generic tick 函式存在誤報為可執行。
- [x] 法術控制執行器 allowlist 僅有 freezing、ice_nova_root、paralysis、stun；這四種目前也沒有完整來源技能元件。
- [x] generic DOT/HOT 執行器存在，但目前標準 bleeding、burning、frostbite、poison 等均沒有可執行來源元件。
- [x] 確認 technique-origin executor 只允許 movement_restriction、defense_break（另有 modify_attribute 專用入口），並且來源規格仍未核准。

### 已修改網站
- [x] 異常狀態圖鑑每張卡片新增「系統執行狀態」。
- [x] 已有部分執行器入口但無已核准來源規格者，顯示「部分接線／待來源規格」。
- [x] 沒有專用執行器者，顯示「尚未支援自動執行」。
- [x] 不再讓圖鑑使用者將標準定義誤解為已可施加或自動結算。
- [x] 新增 `docs/combat/STATUS_RUNTIME_AUDIT.md`，列出元件統計、執行器 allowlist、不可執行原因及後續實作順序。

### 驗收
- [x] 靜態檢查網站狀態圖鑑、runtime 對照函式及卡片顯示欄位。
- [x] 重新查詢資料庫函式定義及效果元件，確認上述 allowlist 與規格狀態。
- [ ] 尚未執行登入玩家／GM 真實施加控制、DOT、解除及狀態 tick 的 E2E。
- [ ] 尚未建立狀態執行器 rollback fixtures。
- 本輪沒有修改既有技能的執行核准狀態，亦未新增不具來源規格的狀態數值。
- 戰鬥端到端完成度維持 **0 / 13（0%）**。

### 本輪 commits
- 網站狀態圖鑑顯示執行狀態：`b3dd50238e73c1433b1198f1418167050e3a6a40`。
- 狀態執行器覆蓋稽核文件：`c0d8532106ba7722d73bbb67ce7cfeb02b0dabaf`。


## 2026-12-18 — 第十二輪：選定首個異常狀態垂直切片

### 首個目標：寒冰箭（SPELL-ICE-001）的移動限制
- [x] 查詢已發布 SPELL-ICE-001 寒冰箭的來源效果文字與目前效果元件。
- [x] 確認來源文字：移動速度降低 20%、持續 1 回合、不疊加；目前只有 damage 元件，尚無 movement_restriction 元件。
- [x] 確認既有 technique-origin movement_restriction RPC 不能直接處理 spell-origin，通用 spell effect component executor 目前只接受 DOT／HOT。
- [x] 建立 `docs/combat/STATUS_FIRST_RUNTIME_SLICE.md`，列出來源元件契約、專用 RPC 驗證條件、伺服器端移動整合與 E2E 完成判準。
- [x] 發現並記錄 SPELL-ICE-002 冰霜新星目前已發布效果文字仍描述完全凍結及 CON 抵抗，但標準 `ice_nova_root` 定義為只封鎖移動；在來源文字與標準狀態規格同步前不得接線。
- [ ] 本輪尚未新增寒冰箭 movement_restriction 元件或部署執行器；先確保 1 回合到期邊界及伺服器移動/AP 計算有完整設計，避免做出施加後立刻到期或只在前端生效的假接線。
- [ ] 尚未執行寒冰箭施加、移動倍率、AP、到期、重複施加及 rollback E2E。
- 戰鬥端到端完成度維持 **0 / 13（0%）**。

### 本輪 commits
- 圖鑑顯示 runtime readiness：`b3dd50238e73c1433b1198f1418167050e3a6a40`。
- 狀態執行器覆蓋稽核：`c0d8532106ba7722d73bbb67ce7cfeb02b0dabaf`。
- 寒冰箭第一條狀態垂直切片規劃：本次新增文件。


## 2026-12-18 — 新增底層規則：資料庫優先與 AI GM 場景最終裁定

### 規則定案
- [x] 資料庫已明確記載的規則、數值、限制及效果一律優先，AI GM 不得自行覆蓋。
- [x] 資料庫未記載的事項，允許 AI GM 根據場景事實、劇本、世界觀、角色能力與既有規則精神作出最終場景裁定。
- [x] 場景裁定只補足當次場景缺漏，不自動成為永久通用規則。
- [x] 裁定需可追溯：記錄缺漏事項、已知依據、最終結果、適用範圍及有效期間。
- [x] 明確禁止藉場景裁定推翻資料庫規則、捏造隱藏事實、越權寫入數值或假裝執行器已支援。
- [x] 資料庫內部衝突與版本不明不等於未記載；受影響的自動數值結算需暫停並交既有 GM／管理流程處理。
- [x] 保留既有玩家否決／重新檢視指令、技能審核 gate、伺服器權威結算及最高管理者權限。

### 已修改
- [x] 新增 `docs/rules/AI_GM_ADJUDICATION_POLICY.md`，作為 AI GM 底層裁定政策。
- [x] 更新網站異常狀態圖鑑提示，將「資料缺漏一律交 GM」修正為「缺漏可由 AI GM 作場景裁定，但不可假裝自動執行」。
- [ ] AI GM 實際 system prompt／遊戲回合流程尚未接入此政策。
- [ ] 尚未新增裁定紀錄資料表或將場景裁定寫入副本紀錄。
- [ ] 尚未完成資料庫規則檢索、缺漏偵測與裁定流程 E2E。

### Commits
- 政策文件：本輪新增。
- 網站提示修正：`35f3c3cadba8cd6e168b21442b9b8b1400080319`.
- 戰鬥端到端完成度仍維持 **0 / 13（0%）**；此項為全平台底層規則，不計為戰鬥端到端里程碑完成。


## 2026-12-18 — AI GM 資料庫優先／場景裁定規則接入 Relay

### 已完成
- [x] 確認實際 AI GM 入口為 `gm-ai-relay/server.mjs`，不是單純網站提示文字。
- [x] 將資料庫優先原則寫入 Relay 的固定 system prompt。
- [x] 加入資料庫未記載時可依場景已知事實、劇本世界觀、角色能力及既有規則精神作最終場景裁定。
- [x] 加入裁定範圍限制：單次裁定不自動成為永久通用規則。
- [x] 加入衝突處理：資料庫規則互相矛盾或版本不明時，不可任意挑選。
- [x] 加入執行器邊界：不得宣稱伺服器未支援的狀態／數值已自動結算。
- [x] 將同一資料庫優先原則加入動作完成後的 narration-only prompt，避免敘事覆蓋伺服器已結算結果。
- [x] 更新 `gm-ai-relay/README.md` 說明新規則及目前整合邊界。

### 目前仍未完成
- [ ] Relay 目前只取得 `get_ai_combat_context` 回傳的本場戰鬥上下文；尚無通用副本／世界觀／全域規則檢索 RPC。AI 不得宣稱已查詢未注入的資料表或文件。
- [ ] 尚無持久化的場景裁定紀錄表，裁定目前只存在模型回應／記憶中，Relay 重啟後不保證留存。
- [ ] 尚未把場景裁定結構化成獨立 JSON 欄位；既有嚴格 action-plan JSON schema 保持不變。
- [ ] 尚未完成 Relay runtime 測試、模型實測與玩家／GM E2E。

### Commits
- Relay system prompt：`454d9a23431e163241348fcd40237ac0aa7d78ec`.
- Relay README：`5a9d9d6dadcc72ad26d585740e4006a531364ea7`.
- 本次 AI GM 政策文件：`46cc3db11378550b331f34f72261a4ad223acba2`.
- 戰鬥端到端完成度維持 **0 / 13（0%）**；本次屬 AI GM 規則層接線，尚未通過端到端驗收。


## 2026-12-18 — AI GM 場景裁定持久化基礎與副本記憶讀取

### 已完成
- [x] 部署 `public.ai_gm_adjudications`，關聯副本與可選戰鬥 encounter。
- [x] 建立裁定識別鍵、缺漏規則、已知事實、最終決定、適用範圍、有效期間、來源上下文快照、規則版本快照及狀態欄位。
- [x] 建立副本／戰鬥時間索引與副本裁定鍵索引。
- [x] 啟用 RLS：有效副本成員與 GM 可讀；只有該副本 GM 可新增／更新；anon 無權限。
- [x] Relay 載入有效戰鬥上下文後，以當前登入者 JWT 讀取同一副本最近 20 筆 final 裁定。
- [x] Relay 將歷史裁定放入 `context.ai_gm_prior_rulings`，system prompt 要求相同適用範圍維持一致、不跨副本套用、不得覆蓋資料庫明文規則。
- [x] 驗證資料表存在、RLS=true、3 條 policy、anon SELECT=false、authenticated SELECT/INSERT/UPDATE grants=true、目前資料列 0。
- [x] 驗證 Relay 已加入同副本裁定查詢及 context 注入，原有 action-plan JSON schema 未更動。

### 尚未完成
- [ ] Relay 尚未將模型產生的場景裁定解析成獨立結構化欄位並寫入資料表。
- [ ] 目前只有副本 GM 可新增／更新裁定；玩家發起的裁定需 GM 核准／記錄，或下一階段建立嚴格驗證副本成員與上下文的 Relay 專用寫入 RPC。
- [ ] 尚未完成一般探索（非戰鬥）情境的規則檢索與裁定記憶讀取。
- [ ] 尚未完成 signed-in 玩家／GM 真實 Relay 整合測試與跨副本隔離測試。

### Commits
- 裁定紀錄 migration：`f6f45f47bdfa020203bd1505f329ac86f1df553b`.
- Relay 載入同副本既有裁定：`12d35b80821b18a85494f4c89a3acaddd679405c`.
- 儲存結構與權限文件：`e7d390bcf26c2f804c7aa6e5a51d1582b8848410`.
- 本輪追蹤文件更新：本次提交。
- 戰鬥端到端完成度維持 **0 / 13（0%）**。


## 2026-12-18 — 首輪劇情＋戰鬥測試副本與雙角色設計

- [x] 新增 `docs/testing/FIRST_STORY_AND_COMBAT_TEST_SCENARIO.md`。
- [x] 設計「灰燼下的第七號觀測站」完整劇情流程：六個場景節點、NPC 情報邊界、分階段線索、中央觀測廳戰鬥與多種結局。
- [x] 提供兩名測試角色模板：沈曜（前線守衛）、許知夏（技術偵察員）。
- [x] 明確區分角色模板與已建立資料庫角色；未將測試稿誤報為已建立副本。
- [x] 加入劇情、NPC 隱藏資訊、場景裁定、戰鬥移動／攻擊／HP／AP、重連、結算及跨副本狀態驗收清單。
- [x] 明確列出首輪限制：Relay 對話記憶體保存、缺少通用劇本檢索、裁定自動保存未完成、可執行技能核准數 0、端到端 0/13。
- [ ] 尚未在網站建立副本、角色或地圖；尚未執行真實玩家測試。
- [ ] 敵方數值、攻擊規格、角色屬性尺度與獎勵須依正式資料庫設定確認，不能由測試文件自行冒充正式規則。
- 端到端完成度維持 **0 / 13（0%）**。

測試副本設計文件 commit：`1d89d1f335a3d72aee6e215d383624ae980cc693`。


## 2026-12-18 — 開發者測試副本零獎勵規格與平台開跑門檻盤點

- [x] 將「灰燼下的第七號觀測站」擴充為 v0.2 開發者測試劇本，明確限定 2 名測試角色、GM／觀察員及 S0–S5 六個節點。
- [x] 明確規定所有結局固定零獎勵：不發世界迴響、世界之心、裝備、道具、技能、經驗或角色成長資源。
- [x] 增補真相／線索解鎖條件、林澈 NPC 狀態、玩家推理與已證實資訊區分、任務目標狀態及多種結局。
- [x] 唯讀盤點資料庫，確認 entries／entry_versions／knowledge_chunks 可作為劇本內容基礎；characters 以 character_data JSONB 保存主要資料，裝備／技能／法術另有關聯表。
- [x] 確認 combat_encounters／participants／action logs、combat_map_obstacles、combat_unit_positions 及移動／攻擊相關 RPC 已存在；存在不等於前端與 E2E 已驗收。
- [x] 確認一般結算 public.settle_instance 會計算世界迴響、世界之心並寫入貨幣帳戶／交易；測試副本不得呼叫一般結算。
- [x] 列出 P0 劇情檢索／對話與場景狀態持久化／零獎勵結束流程／角色建立與雙帳號劇情 E2E；P1 戰鬥完整流程；P2 裁定與特殊效果完善順序。
- [ ] 尚未建立測試副本、兩名正式角色、NPC、地圖或 encounter。
- [ ] 尚未建立資料庫端強制零獎勵的 developer-test settlement；在此完成前不能把副本標記為已完成結算。
- [ ] 尚未完成 Relay 通用劇本檢索、探索對話持久化、NPC／線索狀態持久化及雙帳號 E2E。
- 戰鬥端到端完成度維持 **0 / 13（0%）**；本輪為劇本規格與唯讀盤點，沒有通過任何新的玩家／GM 端到端里程碑。

### 本輪修改
- `docs/testing/FIRST_STORY_AND_COMBAT_TEST_SCENARIO.md`：新增 v0.2 零獎勵正式規格、節點流程、隱藏真相、NPC 狀態、戰鬥條件、結算風險與開跑門檻。
- `docs/combat/COMBAT_SYSTEM_PROGRESS.md`：追加本輪盤點與待辦。
- 本輪未修改資料庫 schema、RPC、角色或正式玩家資料。

 
## 2026-12-18 — 第十三輪：首輪開發者測試副本改為單人模式

- [x] 將「灰燼下的第七號觀測站」修訂為單人副本；每次只操作一名玩家角色。
- [x] 提供四名可選測試角色：沈曜（前線守衛）、許知夏（技術偵察員）、顧明澤（調查分析員）、葉青禾（野外救護員）；每次擇一，仍是模板而非已建立資料庫角色。
- [x] 林澈明確定位為劇情 NPC，不是自動加入的可操作隊友。
- [x] 調整六個場景的單人流程，要求職能挑戰具合理替代路徑。
- [x] 增補單人測試矩陣及 P0 劇情／P1 戰鬥／P2 擴充門檻。
- [x] 保留所有結局零獎勵；禁止一般 `settle_instance`，需資料庫端強制零獎勵。
- [x] 唯讀重新盤點 public schema，確認角色、instance、combat、entry/version、障礙及裁定相關資料表存在。
- [ ] 尚未核對四名角色的正式屬性尺度、裝備與武器合法值；未寫入角色資料。
- [ ] 尚未完成劇本檢索、探索狀態持久化、單人副本／重連 E2E、測試專用零獎勵結束流程。
- [ ] 尚未建立 encounter、敵方 NPC、地圖或通過新的戰鬥端到端里程碑。
- 戰鬥端到端完成度維持 **0 / 13（0%）**。

### 本輪修改
- `docs/testing/FIRST_STORY_AND_COMBAT_TEST_SCENARIO.md`：新增 v0.3 單人模式修訂，覆蓋舊雙人設定。
- `docs/combat/COMBAT_SYSTEM_PROGRESS.md`：記錄單人副本、四名測試角色與阻礙。
- 本輪僅修改設計文件及唯讀 schema 盤點；未修改資料庫 schema、RPC、正式玩家資料或網站執行流程。

## 2026-12-18 — 第十四輪：P0 單人劇情 Runtime 與零獎勵底層

### 已完成
- [x] 新增 `instances.test_mode`；測試模式副本必須 `max_players=1`，且離開 draft 後不可切換測試模式。
- [x] 新增 `instance_story_runtime`，保存固定劇本版本、當前場景、線索／目標／NPC 狀態、GM 私有上下文及 revision。
- [x] 新增 `instance_story_events`，保存副本事件；新增原子對話交換 RPC，保存玩家輸入與 AI GM 回覆。
- [x] 新增 `developer_test_results`，資料庫約束保證 `reward_awarded=false`、獎勵資料全為零。
- [x] 新增初始化劇情、讀取 AI GM 劇情上下文、保存狀態、追加事件、結束測試副本 RPC。
- [x] 一般 `settle_instance` 所使用的 instance_settlements insert 受到 trigger 阻擋；測試副本的貨幣交易另有 trigger 阻擋。
- [x] 新增 Relay server-only service-role 呼叫流程；仍先以玩家 JWT 與個人 Relay token 驗證身分，再讀取 GM 隱藏劇情上下文。
- [x] Relay 增加單人劇情 initialize/state/finish endpoints；測試模式啟用 requireStoryContext 時，劇情上下文未成功載入則 fail-closed。
- [x] Relay 將最近 20 筆劇情事件回填上下文，玩家／AI GM 對話交換寫入資料庫。
- [x] 更新 `gm-ai-relay/README.md`、`.env.example`，說明 service-role key 僅能放在 Relay 主機端。
- [x] Supabase 驗證：runtime/events/results 三表存在、RLS=true；authenticated 不能讀取 runtime 或執行 story context RPC；service_role 權限正常；目前三表均為 0 rows。
- [x] 執行 Security Advisor：新三表回報 RLS enabled/no policy INFO，符合 service_role-only 設計；另有既存 combat SECURITY DEFINER WARN 及 Auth leaked-password protection WARN，未在本輪修改。

### 尚未完成
- [ ] 尚未建立／發布《灰燼下的第七號觀測站》正式 scripts entry/version 與公開／隱藏資料。
- [ ] 尚未把 test_mode 單人副本建立、GM initialize/state/finish API 接入網站 UI。
- [ ] Relay service-role secret 尚未設定到實際 GM 主機；Relay 尚未部署。
- [ ] 尚未執行 Node syntax/runtime、模型、登入玩家／GM E2E、重啟恢復及零獎勵 trigger 真實副本測試。
- [ ] AI 產生的場景／線索狀態尚未有提案→GM核准→保存流程；目前狀態更新由 GM API 控制。
- [ ] 尚未建立四名正式測試角色或測試 instance。
- 戰鬥端到端完成度仍為 **0 / 13（0%）**。

### 本輪修改
- DB migration：`20261218170000_add_single_player_story_runtime_and_zero_reward_test_mode.sql`。
- DB migration：`20261218173000_add_ai_story_exchange_persistence.sql`。
- Relay：`gm-ai-relay/server.mjs` 增加 service-role story context、對話持久化及 GM story endpoints。
- 文件：`gm-ai-relay/README.md`、`gm-ai-relay/.env.example`、`docs/testing/SINGLE_PLAYER_STORY_RUNTIME.md`。
- 本輪尚未修改網站前端，也未建立任何正式測試資料。


### 第十四輪追加修正與驗收
- [x] 修正貨幣保護 trigger：不只擋 `instance_reward`，而是擋所有帶有測試副本 `instance_id` 的貨幣交易。
- [x] 修正劇情初始化為非破壞性：若 runtime 已存在，重複 initialize 只回傳既有版本／場景／revision，不會重設線索、NPC 或任務狀態。
- [x] 對話交換 RPC 回傳已保存的 AI 回應，支援相同 request UUID 的冪等重試。
- [x] 驗證四組資料庫 migration 均已出現在遠端 migration history。
- [x] 再次驗證權限：authenticated 無法執行 initialize／append exchange／finish RPC，亦不能直接讀取 events/results；service_role 可執行必要 RPC。
- [x] 驗證目前 test_mode instances、runtime、events、results 都是 0 筆；本輪沒有建立正式測試資料。
- [x] 在 GitHub Actions 增加 `node --check gm-ai-relay/server.mjs` 步驟，讓後續 push 自動檢查 Relay 語法。
- [ ] GitHub API 尚未回傳該 commit 的 workflow run／status；不能宣稱 Node syntax CI 已通過。
- [ ] 尚未在實際 Relay 主機設定 service-role secret，故 service-role RPC 尚未由 Node Relay 真實呼叫。
- [ ] 尚未建立正式劇本 entry、測試 instance、玩家角色或實際結束測試。

- [x] 依 Supabase 2026-12-16 API key 文件修正 Relay：新的 `sb_secret_...` 只透過 `apikey` header 傳送；舊式 JWT `service_role` 才加入 Bearer Authorization。不可把新的 secret key 當 JWT。
- [x] 劇情 Runtime 技術文件新增：`docs/testing/SINGLE_PLAYER_STORY_RUNTIME.md`；補充資料契約、權限、API、設定與限制。
- [x] 已將 Relay syntax check 加入 GitHub Actions workflow；目前 GitHub 工具尚未回傳可確認的 workflow run/status，故仍待 CI 證據。

### 劇本隱藏資料隔離修正（P0 安全必要項）
- [x] 發現已發布的 `entry_versions` 對一般使用者可讀；因此不能把 `gm_only` 放在已發布的 `structured_data`，否則會直接洩漏劇本真相。
- [x] 新增 `scenario_gm_secrets`，獨立保存每個劇本版本的 GM 隱藏上下文；RLS=true，authenticated 無 SELECT／寫入權限，僅 service_role 可存取。
- [x] 新增 `save_scenario_gm_context`：只允許劇本投稿者或 admin/super_admin 在版本仍為 draft/review 時保存；發布後不可修改該版本秘密，需建立新版本。
- [x] 更新 `start_ai_story_runtime`：初始化時必須找到該 published version 對應的 secrets row，並複製到 instance runtime；缺少秘密資料時 fail-closed。
- [x] 新增 Relay `POST /v1/story/secrets` GM 端點；固定 system prompt 改為將 published content_md／structured_data 視為玩家可見，僅 runtime.gm_context 為 GM 隱藏資料。
- [x] 驗證 scenario_gm_secrets 存在、RLS=true、authenticated SELECT=false、authenticated 無 save RPC 權限、service_role 權限正常；目前 0 rows。
- [ ] 尚未正式建立 scripts entry、GM secrets row 或 published test script；尚未完成真實秘密隔離 E2E。

- [x] 追加 migration `20261218190000_isolate_gm_scenario_secrets_from_published_entries.sql`；遠端 migration history 已確認此項已套用。
- [x] 新增 Relay `/v1/story/secrets`，並將已發布的 `content_md`／`structured_data` 限定為玩家可見資料；GM 隱藏真相只放 `scenario_gm_secrets` 與 instance runtime 私有欄位。
- [x] 最新 Security Advisor：新增四張 public runtime/result/secrets 表均為 RLS enabled/no policy INFO（刻意 service_role-only）；既存三個戰鬥 SECURITY DEFINER WARN 與 Auth leaked-password protection WARN 仍待另案處理。
- [ ] Node syntax CI 尚未取得 GitHub Actions run/status 證據；Relay server 尚未實際部署及連線驗證。

## 2026-12-18 — 第十五輪：建立首輪單人測試劇本資料庫草稿

- [x] 建立 `scripts` entry：`ash-under-observatory-07`，標題「灰燼下的第七號觀測站」。
- [x] 建立 version `v0.3-dev`，目前狀態為 `draft`，未發布。
- [x] 將玩家可見的開場、S0–S5 場景、目標與零獎勵政策寫入 `content_md`／`structured_data`。
- [x] 將事故真相、四條線索解鎖條件、林澈 NPC 知識邊界、單人替代路徑、敵方規格 gate 及結局條件寫入獨立 `scenario_gm_secrets`。
- [x] 驗證 entry category=scripts、version status=draft、published_at=null、公開 structured_data 不含 gm_only、private GM context 存在、4 個 clue keys、1 個 NPC。
- [x] 本次建立的資料沒有新增正式角色、獎勵、貨幣交易或 encounter。
- [ ] 劇本尚未發布；需要完成劇本內容審核後才能讓單人測試 instance 固定該版本。
- [ ] 尚未建立 test_mode instance、單一玩家角色或網站建立流程。
- [ ] 尚未設定 Relay 主機 service-role secret，也未完成 Relay runtime／玩家與 GM E2E。
- 戰鬥端到端完成度仍為 **0 / 13（0%）**。

### 資料庫識別
- Entry ID：`35ada177-b456-424d-91db-6e5ed2ecbe3a`。
- Version ID：`c93364df-118b-438d-95f5-4d3040114306`。
- Scenario draft commit：`9ec2e05b4151a5c3506ccdfc1d2d6a53ca83eed9`。

## 2026-12-18 — 第十六輪：建立私有測試副本草稿與保留未發布劇本

- [x] 新增 migration `20261218193000_allow_private_draft_scripts_in_developer_test_runtime.sql`：developer test runtime 可使用 draft／review／published 版本；仍須有獨立 GM secrets row。
- [x] 驗證 initialize 與 story context RPC 均已允許 draft/review/published，且仍只對 service_role 開放。
- [x] 建立私有單人測試副本草稿：`13b2168c-fd3f-45d8-9508-c75255b14a24`。
- [x] 副本設定：`status=draft`、`visibility=private`、`test_mode=true`、`max_players=1`、`duration_hours=6`；綁定首輪劇本草稿。
- [x] 不公開發布測試劇本，避免開發者測試內容進入一般玩家公開劇本列表。
- [ ] 尚未加入唯一玩家成員，副本仍是 draft，未初始化 story runtime。
- [ ] 尚未接入網站 UI 建立／邀請／單人角色選擇流程。
- [ ] 尚未設定 Relay server secret 或執行 Node Relay 的真實 RPC 呼叫。
- 戰鬥端到端完成度仍為 **0 / 13（0%）**。

### 第十六輪驗收補充
- [x] 遠端 migration history 確認上述劇情基礎 migration 共 6 筆已套用。
- [x] 驗證測試劇本 version 仍為 draft、GM secrets row=1。
- [x] 驗證測試 instance 仍為 draft、test_mode=true、max_players=1、approved player=0、story runtime rows=0。
- [ ] 因尚未有唯一玩家成員，沒有啟動副本；這是刻意保留的安全狀態，不是測試通過。

## 2026-12-18 — 第十七輪：四名單人測試角色與前端選擇器

- [x] 新增 migration `20261218200000_add_developer_test_character_templates.sql`：建立劇本專屬角色範本表，RLS enabled，匿名不可讀。
- [x] 建立四名測試角色：沈曜（前線守衛）、許知夏（技術偵察員）、顧明澤（工程支援員）、葉青禾（醫療支援員）。
- [x] 四名角色屬性均通過目前網站 27 點購點成本驗證；HP／MP 依 20+CON×5、10+INT×5 驗證正確。
- [x] 新增 `get_developer_test_character_templates` 與 `create_developer_test_character` RPC。僅一般 player 帳號可使用；帳號已有角色時拒絕；鎖定 instance row，避免單人席位競態。
- [x] 選擇角色會建立玩家自己的 character row，並在同一交易中建立 pending player membership；由 GM／管理員審核核准後才能開始副本；角色範本不會被多名玩家共用。
- [x] 私人測試副本狀態改為 recruiting，但仍維持 `visibility=private`、`test_mode=true`、`max_players=1`，不會出現在一般公開招募清單。
- [x] 副本大廳新增開發者測試角色選擇卡片；不向瀏覽器提供 GM 隱藏劇情資料。
- [x] 驗證四筆範本存在、27 點成本、HP／MP 公式正確；anon 無法讀取範本表或呼叫 RPC，authenticated 可呼叫受限 RPC。
- [ ] 尚未以真實普通玩家測試帳號完成選擇、建立角色、加入副本的瀏覽器 E2E。
- [ ] 測試角色目前沒有立繪、正式背包物品、核准戰技或法術；實際戰鬥仍需先完成物品與敵方規格。
- [ ] Relay 未部署、劇情 runtime 未初始化、未開始遊玩。
- 戰鬥端到端完成度仍為 **0 / 13（0%）**。

### 第十七輪追加驗收與權限修正
- [x] 前端四個 inline script block 靜態語法檢查通過（module script 移除 import 宣告後以 async function parser 檢查）；HTML DOM ID 重複數為 0。
- [x] 以一個尚未建立角色的普通 player profile 呼叫範本清單 RPC，成功取得四名角色資料。
- [x] 首次測試發現既有 membership trigger 阻擋直接建立 approved membership；已改為建立 pending membership，保留原本 GM 審核流程。
- [x] 修正 membership trigger：只對 test_mode=true、private、max_players=1 的副本允許受控測試 RPC 建立 pending membership；一般私人副本規則不變。
- [x] 修正既有報名審核 RPC，允許 super_admin 審核其管理副本的報名；super_admin 仍不能以玩家身分加入。
- [x] 以 rollback-only SQL 呼叫 create RPC 與重新讀取 picker 狀態，未留下任何角色、membership 或 runtime 資料。
- [x] 驗證目前測試副本仍為 recruiting/private/test_mode=true，玩家席位 0、runtime 0。
- [ ] 尚未使用真實瀏覽器帳號點擊角色卡片；尚未完成實際 GM 核准與 start flow。
- [ ] Node/HTML 靜態解析通過不等於 GitHub Pages 已部署或瀏覽器 E2E 通過。

### 第十七輪 Allowlist 安全收尾
- [x] 新增 `developer_test_instance_access`，RLS enabled，anon/authenticated 無直接表格讀寫權限。
- [x] 新增 `set_developer_test_instance_access`，只有副本 GM 或 admin/super_admin 可授權／撤銷普通 player；目標帳號需無既有角色。
- [x] 範本清單 RPC 與角色建立 RPC 均檢查 allowlist；未授權帳號只取得 unavailable，不會讀到範本資料。
- [x] 前端 GM 管理區新增玩家 UUID 授權與撤銷介面；super_admin 可管理自己建立的測試副本，但不能作為玩家加入。
- [x] rollback-only SQL 完整模擬授權、讀取四名角色、建立 pending character/membership、super_admin 審核、玩家讀取 approved 狀態；結果全通過。
- [x] rollback 後驗證 access rows=0、test characters=0、memberships=0、runtime=0；未留下測試資料。
- [x] Security Advisor 未新增 authenticated SECURITY DEFINER 警告；allowlist 表為 RLS enabled/no policy，屬刻意 service_role-only 設計。
- [ ] 尚未由真實瀏覽器登入測試帳號進行授權與選角；尚未部署後驗收。

### 第十七輪最終狀態
- [x] 五筆角色範本／授權流程 migration 已確認存在於遠端 migration history。
- [x] 測試副本目前為 `recruiting`、`private`、`test_mode=true`、`max_players=1`。
- [x] 四個角色範本存在且通過 27 點購點、HP／MP 公式驗證。
- [x] allowlist 表 RLS enabled，匿名與 authenticated 均無直接 SELECT；未授權玩家呼叫清單 RPC 只收到 `available=false`。
- [x] 完整資料庫 rollback-only 流程：super_admin 授權 → player 取得四個範本 → 建立角色與 pending membership → super_admin 核准 → player 讀取 approved 狀態，全部通過；回滾後 access／character／membership／runtime 均為 0 rows。
- [x] 前端四個 inline script blocks 靜態語法檢查通過，DOM ID 重複數 0；已包含玩家授權、角色選擇、待審核狀態顯示。
- [x] 最新 Security Advisor：allowlist 表為 RLS enabled/no policy INFO（刻意 service_role-only）；未新增 authenticated SECURITY DEFINER WARN。既存三個戰鬥 SECURITY DEFINER WARN 與 Auth leaked-password protection WARN 仍存在。
- [ ] allowlist 目前為空，尚未指定實際測試玩家；尚未進行真實瀏覽器選角／GM 核准流程。
- [ ] 尚未確認 GitHub Pages 最新部署完成；GitHub Actions 未回傳本次 commit workflow run。
- [ ] Relay 尚未部署／設定 `IR_SUPABASE_SERVICE_ROLE_KEY`；尚未初始化劇情 Runtime、測試對話保存或結束副本。
- 戰鬥端到端完成度仍為 **0 / 13（0%）**。

## 2026-12-18 — 第十八輪：GM 劇情 Runtime 管理與測試

- [x] `startInstance()` 對 test_mode 副本檢查唯一已核准玩家與 max_players=1。
- [x] super_admin 可在管理清單看到自己管理的副本。
- [x] 前端新增 GM 專用初始化 S0、讀取狀態、保存 story_state、結束副本零獎勵控制。
- [x] Relay 新增 `/v1/story/status`，只回傳 GM 用場景狀態與 revision，不回傳 gm_context。
- [x] Relay `/v1/story/state` 會先讀取伺服器端既有 GM context，再將其保留給資料庫，不再要求瀏覽器提交隱藏資料。
- [x] 新增 Node test 檔，測試 GM status 隱私與 story state 保存時 GM context 保留。
- [x] 新增 validate workflow step：`node --test gm-ai-relay/story-runtime.test.mjs`。
- [x] 靜態解析前端四個 script blocks：無語法錯誤、無重複 DOM ID；Relay server parser 亦通過。
- [x] Supabase instance 狀態只讀確認：仍為 recruiting/private/test_mode=true/max_players=1、approved player=0、runtime=0；沒有啟動或建立角色。
- [ ] GitHub Pages 最新 build 尚在排隊；上一個 commit build success，但不代表最新前端已部署。
- [ ] GitHub Actions 尚未回傳 validate workflow 的 Node test 結果。
- [ ] Relay 未部署、`IR_SUPABASE_SECRET_KEY` 未配置於主機；未進行真實 Relay RPC。
- [ ] 真實玩家帳號未授權；尚未進行瀏覽器 E2E。
- [ ] AI 尚未自動產生可核准的 scene/clue state update proposal；GM 目前需手動保存狀態。
- 戰鬥端到端完成度仍為 **0 / 13（0%）**。


## 2026-12-18 — 第十九輪：AI 劇情更新提案與 GM 審核流程

### 已完成
- [x] 新增 `instance_story_proposals`，保存 AI 劇情提案、基礎 revision、狀態、審核者、時間與備註；啟用 RLS，authenticated／anon 無直接讀寫權限。
- [x] 新增 service_role-only `create_ai_story_proposal` 與 `review_ai_story_proposal` RPC。提案建立時確認副本為 active test-mode、Runtime revision 一致、提出者是副本 GM 或唯一核准玩家。
- [x] 限制提案欄位為既有場景 key、既有 clue key（僅允許解鎖 true）、既有 objective key（active/completed/failed）及 GM 審核理由。
- [x] GM 核准時以資料列鎖定保護 Runtime 與 proposal，在同一資料庫交易套用允許的場景／線索／目標變更並遞增 revision；過期提案標記 stale、不套用；拒絕提案不修改 Runtime。
- [x] Relay 新增 AI story_update schema 驗證、提案建立及 GM-only `POST /v1/story/proposals` list/approve/reject endpoint。
- [x] 玩家回應的 action plan 與持久化 chat exchange 均移除 `story_update`，避免 GM 審核資料進入玩家對話歷史。
- [x] 網站 GM 劇情面板新增待審核提案列表、核准並套用、拒絕及審核備註。
- [x] 新增 Node integration tests：AI 提案應被保存、但不得出現在玩家 chat history；GM proposal list/approve 使用 revision。
- [x] 更新 Relay README 與單人測試 Runtime 文件，明確說明目前只允許 scene/clue/objective 三類變更。
- [x] Supabase 權限查詢：proposal table RLS=true；authenticated SELECT=false；service_role SELECT=true；authenticated 無審核 RPC EXECUTE；service_role 可執行。
- [x] 以不存在的 instance UUID 呼叫提案 RPC，確認 SQL 函式已編譯並進入副本狀態檢查；未寫入任何 proposal。
- [x] Relay server 靜態 JS parser 通過；測試檔靜態 parser 通過；網站 4 個 inline script blocks 以 module-aware parser 檢查通過；321 個固定 DOM IDs 無重複。

### 尚未完成／風險
- [ ] 尚未取得 GitHub Actions 的 `node --test` 執行結果；目前只確認測試檔語法可解析。
- [ ] 尚未部署 Relay，也未設定主機端 `IR_SUPABASE_SECRET_KEY`；無法進行真實 AI 模型提案／GM 審核 E2E。
- [ ] 資料庫驗證提案 key 存在，但尚未自動檢查各 clue 的全部場景前置條件；GM 必須核對證據再核准。
- [ ] 目前不允許 AI 提案直接變更 NPC 狀態；後續須先定義救援、死亡、合作、位置等欄位與狀態機。
- [ ] 單人測試副本仍未啟動，無玩家核准席位、無 Runtime row、無 proposal row。
- [ ] 劇情 E2E 尚未執行；戰鬥端到端仍為 0/13。

### 本輪驗收結果
- DB migration 已成功套用，共新增 proposal table 與兩個審核 RPC；後續兩個修正 migration 修正提出者權限及 JSON 驗證邊界。
- DB 權限與 RLS 查詢結果符合 server-only 存取設計。
- 靜態語法驗證通過，但不能代替 Node test 執行或瀏覽器 E2E。
- 本輪沒有建立、核准或拒絕任何真實劇情提案，也沒有啟動測試副本或發放獎勵。


### 第十九輪補充驗收（2026-12-18）
- Node 測試檔已擴充為 5 個測試案例：包含 AI 提案不進入玩家 chat history、GM 可列出並核准提案、玩家不能列出／審核 GM 提案。
- 前端在玩家收到 AI 回覆時，若有劇情更新提案，會提示「已送交 GM 審核」；不顯示提案內容。
- 再次執行靜態 parser：Relay server、Node test file、網站 4 個 inline script blocks 均無語法錯誤；321 個固定 DOM IDs 無重複。
- 最新 Pages build 對應 commit `3823f5f`，查詢時仍在執行中；此 workflow 是 Pages 部署，不代表 `node --test` 已執行。Node tests 結果仍待取得。


## 2026-12-18 — 劇本設計 v0.6：場景、NPC、道具與敵方草案

### 本輪完成
- [x] 建立玩家安全版劇本文件 `docs/story/ASHES_OBSERVATORY_PLAYER_SAFE_DESIGN.md`，補足六個場景的玩家可見描述、可互動物件、任務目標、敘事基調與道具外觀。
- [x] 在 Supabase 私有 `scenario_gm_secrets` 擴充 GM 劇本至 v0.6；公開 GitHub 文件不保存事故真相、NPC 私有動機、怪物弱點或隱藏結局。
- [x] 重要 NPC 私有設定：林澈、站務 AI「穹燈」、值班主管羅文嶽、醫療官周以寧、天文觀測員陳雨川。包含個性、價值觀、恐懼／目標、說話方式、已知與未知資訊、關係變化及揭露條件。
- [x] 核心主線分成進站、追查、核心、撤離四幕；補充玩家可選擇的調查順序、救援分支、非戰鬥通關方式及證據強度限制。
- [x] 設計道具：星核記錄匣、醫療診斷資料匣、備用電力芯、維修權限識別牌、主管語音紀錄、緊急信標。尚未建立正式背包物品者明確標記為劇情道具，不得假裝取得正式 item。
- [x] 設計 D-07 環域防衛機與 M-04 維修微型機群，以及非生物異常「七脈訊號殘響」。本次單人測試只啟用一台 D-07；M-04 不加入 encounter。
- [x] D-07 初步屬性提案 STR12／DEX10／CON13／INT11／WIS10／CHA8／WIL12／LUK8，依角色公式估算 HP85、MP65；明確標示尚未建成正式敵方資料、尚未核准攻擊／命中／傷害規格，不可直接進入真實傷害結算。
- [x] Relay system prompt 加強防劇透限制：不描述未抵達場景、未登場 NPC、未觸發怪物能力／弱點、未取得道具內容或未解鎖結局；玩家猜中或要求劇透不構成解鎖；GM rationale 不可進入 narration。
- [x] Node 測試增加防劇透 prompt assertions。
- [x] DB 驗證：劇本版本仍為 draft；私有 GM context 已包含 v0.6、NPC／場景／道具／怪物資料；`scenario_gm_secrets` authenticated SELECT 權限仍為 false；公開劇本內容未包含 `private_truth` 或 `actual_truth` 欄位。
- [x] Supabase changelog 檢查：本輪只更新既有 draft JSON 資料，未新增 schema；未涉及 2026-12 的 CLI v3 遠端執行變更。

### 尚未完成／注意事項
- [ ] D-07 屬性只是依現有角色 HP／MP 公式推估的設計提案，仍需對照完整戰鬥 NPC schema、命中、防禦、武器與 AP 規則後才能正式建檔。
- [ ] M-04 與七脈訊號殘響是後續／環境設計，未加入目前 encounter。
- [ ] 劇情道具尚未轉成正式 inventory items；沒有正式 item definition 前不執行背包、消耗或效果結算。
- [ ] 目前防劇透主要由私有資料分層與 Relay system prompt 約束；仍須透過真實模型對話測試各種誘導劇透、NPC 越權知情與跳關情境。
- [ ] 劇本版本仍為 draft，未發布；測試 instance 未啟動，沒有建立 Runtime 或戰鬥 encounter。
- [ ] Relay 尚未部署及設定 server-side Supabase secret，故真實 AI E2E 尚未執行。

### 公開文件安全聲明
GitHub repository 為 public。所有公開文件只記錄玩家可見資料與開發狀態；任何可導致劇透的真相、NPC 私有動機、怪物數值／弱點與隱藏結局，必須留在受 RLS 保護的 Supabase 私有 GM 資料，不得提交至公開 repository。


## 2026-12-18 — 第二十輪：重要 NPC 對話樹與互動狀態 v0.7

### 已完成
- [x] 在 Supabase 私有 `scenario_gm_secrets.gm_context.npc_dialogue` 建立 v0.7 對話資料；劇本版本更新為 `v0.7-dev`，仍為 draft。
- [x] 林澈：初次接觸、救援成功／放棄、友善合作、威脅、謊言被察覺、主線提問，以及維修／控制室／醫療／主管錄音線索解鎖後的分支回應。
- [x] 穹燈：問候、未知請求、資料損毀、人員生死、玩家身分、主管動機與訊號查詢回應；醫療、維修、控制室、星核資料分別設置查詢前置條件。
- [x] 羅文嶽：語音紀錄拆成三段，必須由玩家實際取得並選擇播放；每段列出能證明與不能證明的事項。
- [x] 周以寧、陳雨川：建立醫療紀錄與觀測資料註記片段；不生成不存在的私人對話、死亡訊息或遺言。
- [x] 加入全域對話規則：角色知識範圍、信任不能瞬間變化、對話不會自動修改位置／道具／數值／線索、跨場景記憶只依已保存事件。
- [x] Relay system prompt 新增 `npc_dialogue` 執行要求：依 state_model、觸發條件、requires、information_ceiling 揭露；文件／錄音逐段解鎖；持久狀態只能提出審核提案。
- [x] Node 測試增加 NPC 對話門檻與狀態變更限制的 system prompt assertions。
- [x] 公開玩家安全版劇本補充 NPC 互動原則，不包含任何私有對話、錄音內容或隱藏動機。
- [x] DB 驗證：版本 `v0.7-dev`、狀態 draft、私有對話版本 v0.7；authenticated 對 `scenario_gm_secrets` 的 SELECT 仍為 false；測試副本 Runtime=0、proposal=0，沒有啟動遊戲。
- [x] 靜態 parser 驗證 Relay server 與 Node test file 無語法錯誤（此檢查不等同實際執行 Node tests）。

### 尚未完成／風險
- [ ] 尚未取得本輪 commit 對應 GitHub Actions 的 `node --test` 結果。
- [ ] Relay 尚未部署／設定 server-side Supabase secret，真實模型對話及對話揭露測試尚未執行。
- [ ] 林澈的救援、合作、敵對等狀態目前有設計規格，但 AI proposal RPC 仍只支援 scene/clue/objective，尚不能安全地核准 NPC 狀態變更。
- [ ] NPC 對話仍屬 GM 私有資料，尚未經正式 Runtime 載入後的模型行為驗證。
- [ ] 測試副本仍未啟動；沒有玩家授權、Runtime 或對話紀錄。
- 戰鬥端到端完成度仍為 **0 / 13（0%）**。

### 安全驗收
- 私有 NPC 對話沒有寫入公開 GitHub 文件。
- 對話不會直接改變正式遊戲狀態；林澈救援與信任分支只定義預期狀態，仍需 GM 審核及後續 NPC state schema 支援。
- 錄音與文件內容依 clue flags 分段揭露，未取得、未讀取或未選擇播放時不得輸出。


## 2026-12-18 — 第二十一輪：NPC 狀態提案與 GM 核准持久化 v0.8

### 已完成
- [x] 確認既有 Runtime 已包含 `story_state.npcs` JSONB 欄位，沿用原欄位保存 NPC 狀態，不另建重複資料表。
- [x] Supabase migration `20261218210000_add_gm_reviewed_npc_state_proposals` 已成功套用；擴充 `create_ai_story_proposal` 與 `review_ai_story_proposal`。
- [x] 提案格式新增 `npc_updates`，只接受 GM 私有 NPC registry 中已存在的 key。
- [x] NPC 狀態欄位：`status`（unknown/present/trapped/rescued/missing/deceased/inactive）、`relationship`（unknown/wary/neutral/cooperative/hostile/unavailable）、`location`（既有場景 key/offscreen/unknown）、`memory_note`（最多 300 字）。
- [x] 每次最多更新五名 NPC；記憶只在 GM 核准時追加，Runtime 最多保留每名 NPC 最近 20 筆已核准摘要。
- [x] GM 核准與既有 revision optimistic locking 整合；過期提案標記 stale，不會覆蓋新狀態；拒絕提案不修改 Runtime。
- [x] Relay validator 新增 NPC key、欄位、列舉值、場景位置與記憶長度驗證；System Prompt 已說明 NPC 更新需有可觀察行動或已保存事件依據。
- [x] Node 測試 fixture 加入私有 NPC registry，並擴充正常提案案例，驗證 NPC 狀態提案會傳入 service-only RPC。
- [x] README 更新提案／審核／NPC 狀態持久化規格。
- [x] 本輪未啟動測試副本，沒有新增 Runtime、提案或正式 NPC 狀態資料。

### 初步安全設計
- NPC 未建立狀態紀錄時，應視為未知，不代表已出現、已離開、已獲救或已死亡。
- AI 只能提出狀態，不可直接修改 Runtime；玩家聊天歷史不包含私有 `story_update`。
- GM 核准時再次驗證 NPC key 與狀態值；只允許 GM 執行審核 RPC。
- 記憶摘要只保存經 GM 核准的互動結果，不保存 AI 私有推理 rationale。

### 尚未完成／風險
- [ ] 本輪 Node `node --test` 尚未取得 GitHub Actions 實際執行結果；目前需等待 CI。
- [ ] SQL migration 已套用，但尚未在一個隔離的 active 測試副本內實際建立、提出、核准、拒絕及 stale NPC 提案。
- [ ] NPC 初始狀態仍需由 GM 初始化或首次核准提案建立；尚未自動把劇本初始狀態 seed 到 Runtime。
- [ ] 網站 GM 提案 UI 目前需確認是否能清楚顯示 NPC 狀態差異與 memory_note，若尚未支援，下一輪需補齊。
- [ ] Relay 尚未部署及設定 server-side Supabase secret，尚無真實模型 NPC 對話 E2E。
- [ ] 單人測試副本仍未啟動；沒有玩家席位、Runtime row 或提案資料。
- [ ] 戰鬥端到端仍為 0 / 13；本輪只完成劇情 NPC 狀態持久化基礎。

### 本輪驗收界線
- Migration 套用成功代表函式定義已被資料庫接受，不等於完整 RPC 行為已端到端測試。
- Relay 與測試檔尚待 GitHub Actions 執行；不得把靜態 parser 通過當成 Node tests 通過。


### 第二十一輪補充驗證
- [x] 兩份 Supabase migration SQL 已同步保存至 repository：`20261218210000_add_gm_reviewed_npc_state_proposals.sql`、`20261218211000_harden_npc_state_proposal_enum_validation.sql`。
- [x] 第二份 migration 額外修正 JSON null 防護：NPC 的 status／relationship 若明確提供，必須為合法字串 enum，不能用 JSON null 繞過檢查。
- [x] DB 函式檢查確認 create/review RPC 均包含 `npc_updates` 驗證，並拒絕 null status／relationship；EXECUTE ACL 僅 postgres 與 service_role。
- [x] Runtime 與 proposal RLS 均維持啟用；authenticated SELECT=false、service_role SELECT=true。
- [x] Relay server 與 Node 測試檔再做靜態 parser 檢查，兩者均無語法解析錯誤。
- [ ] GitHub Actions 目前只看到 Pages build/deployment，最新 build #1024 仍在執行；尚未取得 `Validate static site` workflow 的 Node test 結果。靜態 parser 不等同 `node --test`。
- [x] 再次確認私人測試副本 Runtime row=0、proposal row=0；沒有開始測試或改動副本狀態。


### 第二十一輪補充：GM 提案審核介面
- [x] 網站 GM 單人測試面板的待審核提案卡片，新增 NPC 狀態變更的中文摘要顯示：NPC 名稱、狀態、對玩家關係、位置、互動記憶。
- [x] 原始 JSON 仍保留在卡片內，方便 GM 核對完整提案；所有資料以 `textContent` 寫入 DOM，避免把 AI 產生內容當作 HTML 執行。
- [x] 網站 4 個 script blocks 以 module-aware 靜態 parser 檢查，無語法錯誤；327 個固定 DOM IDs 無重複。
- [ ] 最新 Pages build #1025（commit `52942d2`）仍在執行；尚未確認部署完成。


## 2026-12-18 — 第二十二輪：開局前 AI 金鑰與劇本預檢 v0.9

### 已完成
- [x] 新增資料庫 migration `20261218160000_prestart_ai_story_preview_and_relay_access.sql`。
- [x] 新增 service-role-only RPC `get_ai_story_preview_context`：允許副本 GM 在 `test_mode=true` 且狀態為 recruiting 時讀取目前可用劇本版本、公開劇本內容與獨立 GM 私有資料；不建立 Runtime、不改變副本狀態。
- [x] Relay session 權限調整：recruiting 階段只允許測試副本 GM 為自己核發／使用／撤銷 Relay 憑證；玩家憑證仍只能在副本 active 且玩家已核准後使用。
- [x] 新增 `POST /v1/story/preview`：Relay 伺服器以 service-role 取得完整劇本上下文，將內容交給選定模型預檢；模型必須精確回傳劇本標題、版本標籤與場景 key，才算預檢成功。
- [x] 預檢 API 回傳只包含劇本標題、版本標籤、公開場景 key 與成功狀態；GM 私有資料不會回到瀏覽器。
- [x] 網站 API Key 現在會經 HTTPS header `X-IR-Model-API-Key` 單次送至 Relay，供該次模型請求使用；不寫入資料庫、不保存到 Relay 對話或回應。刷新頁面／退出 AI 模式後即清除瀏覽器記憶體中的金鑰。
- [x] 共用 Relay 支援 OpenAI-compatible 雲端 API 的明確 HTTPS host/path allowlist（OpenAI、OpenRouter、DeepSeek、Groq、Together、Fireworks、Mistral、Perplexity、xAI）；任意 URL、非 HTTPS、非標準路徑與未核准 host 一律拒絕，避免 Relay 變成 SSRF 代理。
- [x] Ollama／LM Studio 使用 GM Relay 主機端設定的本地模型；Anthropic 原生、Gemini 原生與自訂協定尚未接入共用 Relay，介面已說明限制。
- [x] 後續 `/v1/chat/completions` 會沿用該房間選定的 Provider、模型與 API Key，確保預檢通過後正式 AI GM 對話使用同一模型。
- [x] 新增 Node 測試案例：預檢確實把完整 GM 私有上下文送到模型、瀏覽器回應不含私有真相、API Key 以 Bearer header 傳給模型供應商、未核准 host 會被拒絕；既有劇情聊天測試也驗證 API Key 與模型選擇有被沿用。
- [x] README 更新開局前流程及安全界線。
- [x] 資料庫實際驗證：目前 recruiting 的測試副本可取得 `story_preview_context_loaded`，版本為 `v0.7-dev`，GM 私有上下文存在；RPC ACL 確認 authenticated 無 EXECUTE、service_role 有 EXECUTE。
- [x] 靜態語法檢查：Relay、Node 測試檔及網站 4 個 script blocks 均通過 parser；網站固定 DOM ID 無重複（327 個）。
- [x] 本輪沒有建立 Runtime、加入玩家、開始副本或寫入劇情事件。

### 尚未完成／限制
- [ ] Relay 尚未部署到實際 GM 主機，`IR_SUPABASE_SECRET_KEY` 尚未配置；目前只驗證資料庫 RPC 與程式路徑，尚未真實連線雲端模型。
- [ ] 尚未取得 GitHub Actions 的 `node --test` 實際執行結果；靜態 parser 不等於測試通過。
- [ ] 尚未在瀏覽器實際輸入使用者 API Key、核發 recruiting GM Relay session 並完成真實預檢。
- [ ] 雲端 Provider 目前只支援列出的 OpenAI-compatible host/path；Anthropic/Gemini 原生協定需另做 adapter。
- [ ] 預檢選用最新符合條件的劇本版本；若預檢後作者更新劇本，開始時可能會選到更新版本，應在正式開局前重新預檢。
- [ ] NPC 自主行動與場景移動仍待下一輪完成：目前既有 NPC 狀態提案可保存狀態／位置，但尚未有 action enum、場景相鄰驗證、NPC 初始 Runtime 狀態 seed 與行動審核流程。
- [ ] 單人測試副本仍維持 recruiting/private/test_mode=true/max_players=1，沒有玩家席位，Runtime=0，proposal=0。
- [ ] 戰鬥端到端仍為 0 / 13；本輪聚焦開局前劇本／模型連線。

### 驗收界線
- 資料庫預覽 RPC 回傳正確，只能證明 Relay 具備取得劇本的安全資料來源；未部署 Relay、未實際使用 API Key 與模型之前，不宣稱「使用者的金鑰已在瀏覽器成功讀取劇本」。
- 真正驗收需：recruiting GM 核發自己 Relay session → 輸入雲端 API Key → 點選「開局前預檢」→ 模型回傳完全相符的 title/version/scene keys → 確認瀏覽器回應無 GM 私有資料 → 再開始副本及初始化 S0。


### 第二十二輪補充：GM 憑證介面說明
- [x] 網站 GM Relay 憑證管理文字已區分開局前 GM 自己的預檢憑證，以及開局後核發給已核准玩家的個別憑證，避免使用者誤以為 recruiting 階段也能核發玩家憑證。
- [x] API Key 設定區已移除「尚未接入共用 GM」的過時說明，改為說明雲端 Key 經 HTTPS header 單次送 Relay；本地模型由 Relay 主機設定。


## 2026-12-18 — 第二十三輪：NPC 自主行動與場景移動限制 v1.0

### 已完成
- [x] 私有劇本 GM context 新增 NPC Runtime 初始狀態、每名 NPC 可用行動清單，以及 S0–S5 場景相鄰表。
- [x] `start_ai_story_runtime` 首次建立 Runtime 時，會從私有劇本資料 seed NPC 狀態；重複初始化仍回傳既有 Runtime，不重設任何 NPC 狀態。
- [x] 本篇測試 NPC 初始狀態：林澈受困、戒備、位於 S2；穹燈為場外站務系統；只透過紀錄出現的人物保持未知／無法互動，不推定死亡或生還。
- [x] `npc_updates` 新增 `action` 與必填 `action_note`；支援 wait/move/investigate/assist/speak/interact/withdraw。
- [x] 每名 NPC 的行動必須符合私有 `npc_action_rules.actions_by_npc` allowlist。
- [x] 移動必須提出 `action=move`，從已知目前場景移動到相鄰表列出的一個場景；禁止跳場、禁止受困 NPC 移動、禁止非移動行動偷偷改位置。
- [x] 玩家切換場景不會自動帶動 NPC；NPC 行動與位置改變都必須經 GM 核准。
- [x] Postgres 的 create/review proposal RPC 雙重驗證行動類型、每名 NPC allowlist、行動摘要、目前位置、目前狀態與一跳相鄰關係。
- [x] GM 核准後會將 NPC 行動寫入 `story_state.npcs.<npc>.last_action`；拒絕或 stale 提案不會改變 NPC 狀態。
- [x] Relay validator 與 System Prompt 加入相同規則；新增受困角色移動／遠距跳場拒絕測試案例。
- [x] GM 提案 UI 會顯示自主行動及行動理由；玩家安全版劇本同步說明 NPC 會依自身目標提出行動，但不會瞬間移動或自動跟隨玩家。
- [x] 新 migration 已以唯一檔名保存：`20261218214000_seed_npc_runtime_and_gm_reviewed_actions.sql`；避免與既有 `20261218170000_add_single_player_story_runtime_and_zero_reward_test_mode.sql` 發生版本前綴衝突。

### 尚未完成／限制
- [ ] 尚未在真正 active 的測試副本中執行 NPC action proposal → GM approve → Runtime last_action/location 的完整流程。
- [ ] 尚未完成真實 AI 模型對 NPC 目標、個性、資訊來源與行動時機的長回合測試。
- [ ] NPC 行動目前是 GM 審核提案，不是背景排程自動執行；每回合行動頻率與觸發節奏仍待遊玩測試調整。
- [ ] API Key 預檢功能雖已接入程式與 DB，Relay 尚未部署、雲端模型金鑰尚未實際驗證；詳見第二十二輪驗收界線。
- [ ] GitHub Actions 的 Node `node --test` 尚未取得實際執行結果；本輪只完成靜態 parser 與資料庫函式定義檢查。
- [ ] 測試副本仍維持 recruiting/private/test_mode=true/max_players=1；Runtime=0、proposal=0、events=0，尚未開始遊戲。
- [ ] 戰鬥端到端仍為 0 / 13。

### 本輪驗收界線
- DB 函式定義檢查已確認 create/review 都包含一跳移動與 action_note 驗證，review 函式包含 last_action 寫入；這不是完整 NPC 遊戲流程 E2E。
- 真正驗收需在副本開始後測試：林澈受困時移動提案遭拒 → GM 核准救援 → 再提出 S2 到 S1 的相鄰移動 → GM 核准 → Runtime 更新 location 與 last_action；並測試 S2 直接移至 S4、非 allowlist NPC 行動、stale revision 等拒絕情境。
