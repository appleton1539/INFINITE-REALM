# 異常狀態分類與凍結規則

更新日期：2026-12-02

## 設計原則

《賽爾號》只作為異常狀態種類、效果方向及複合／衍化關係的參考，不照搬數值、傷害比例、持續回合或能力階級。所有數值、公式、持續時間、觸發條件與疊加規則，均由《INFINITE REALM》施加該狀態的技能來源自行設計。

每個狀態先建立獨立 effect definition，再由技能來源提供完整 runtime。來源缺少必要欄位、尚未註冊專用 resolver 或 implementation gate 未開啟時，一律 fail-closed，不得推測執行。狀態定義存在不代表已具備戰鬥執行能力。

## 冰凍家族

| effect_key | 名稱 | 效果 | 數值來源 |
|---|---|---|---|
| ice_nova_root | 冰霜新星（移動封鎖） | 只封鎖移動；攻擊、施法、反應仍可使用；受傷後重抵抗 | 冰霜新星技能規格 |
| freezing | 完全凍結 | 封鎖所有行動；自然結束後轉化為凍傷 | 施加凍結的技能規格 |
| frostbite | 凍傷 | 每回合造成寒冷傷害並降低移動速度；不封鎖行動 | 施加凍傷的技能規格 |

### 冰霜新星

- 範圍半徑 12 公尺；CON 抵抗失敗後施加 ice_nova_root。
- 最長持續 1 回合；每目標每次施法最多套用一次。
- 只封鎖 movement，不封鎖 attack、spellcasting、reactions。
- 護甲後傷害大於 0 即觸發重抵抗；護盾完全吸收也會觸發。護甲後傷害為 0 不觸發。
- 重抵抗成功立即解除；失敗則保留效果。
- 尚缺 CON 抵抗 DC／公式、冰抗／免疫互動、重複施加政策；SPELL-ICE-002 維持 needs_specification，不可執行。

### 完全凍結與凍傷

- 完全凍結與冰霜新星的移動封鎖是不同 effect key，不得共用行動封鎖範圍。
- 完全凍結自然結束後轉化為凍傷。
- 凍傷傷害公式、tick 時點、持續回合、減速幅度、疊加政策、冰抗互動及解除方式，均由施加凍傷的技能來源設計。
- 不套用《賽爾號》的最大生命百分比、固定傷害、減速幅度或回合數。
- 目前已建立狀態定義及必要欄位；尚未實作完全凍結結束轉化排程或 frostbite tick resolver。

## 狀態登錄總表

### 已有定義（此前已存在）

| 家族 | effect_key | 名稱 | 定義層級 |
|---|---|---|---|
| 控制 | bind | 束縛 | 已登錄 |
| 控制 | fear | 恐懼 | 已登錄 |
| 控制 | freezing | 完全凍結 | 已登錄；轉化流程未實作 |
| 控制 | ice_nova_root | 冰霜新星移動封鎖 | 已登錄；來源規格未完成 |
| 控制 | off_balance | 失衡 | 已登錄 |
| 控制 | paralysis | 麻痺 | 已登錄 |
| 控制 | slow | 減速 | 已登錄 |
| 控制 | stun | 暈眩 | 已登錄 |
| 持續傷害 | burning | 燃燒／灼傷 | 已登錄 |
| 持續傷害 | frostbite | 凍傷 | 已登錄；技能數值待定 |
| 防禦判定 | defense_break | 破防 | 已登錄 |
| 防禦判定 | defense_bypass | 無視防禦判定 | 已登錄 |
| 防禦減傷 | armor_break | 破甲 | 已登錄 |
| 防禦減傷 | armor_ignore | 無視護甲 | 已登錄 |
| 防禦減傷 | armor_penetration | 護甲穿透 | 已登錄 |
| 防禦減傷 | shield_penetration | 護盾穿透 | 已登錄 |
| 環境 | fire_zone | 火焰危險區域 | 已登錄 |
| 狀態移除 | cleanse | 淨化／解除狀態 | 已登錄 |

### 本次新增定義（尚未接入專用執行器）

| 家族 | effect_key | 名稱 | 核心效果 |
|---|---|---|---|
| 控制 | sleep | 睡眠 | 依來源限制行動，並定義喚醒條件 |
| 控制 | petrification | 石化 | 身體硬化；行動限制及防禦變化依來源 |
| 控制 | unconsciousness | 失神／昏迷 | 失去意識與自主行動 |
| 行動干擾 | confusion | 混亂 | 干擾目標、方向或指令判斷 |
| 行動干擾 | blindness | 失明 | 限制視覺感知及相關判定 |
| 行動干擾 | silence | 沉默 | 封鎖來源指定的語言／聲音技能 |
| 持續傷害 | poison | 中毒 | 毒性持續傷害及來源指定附加效果 |
| 持續傷害 | bleeding | 流血 | 持續失血 |
| 資源轉移 | parasitic_drain | 寄生／生命汲取 | 依來源汲取指定資源 |
| 能力弱化 | weakness | 衰弱 | 降低指定能力、輸出或抗性 |
| 能力弱化 | fatigue | 疲憊 | 降低指定體能或行動表現 |
| 能力弱化 | flammable | 易燃 | 改變火焰效果互動，不自行造成傷害 |
| 複合／衍化 | infection | 感染 | 可依來源傳播或衍生其他狀態 |
| 複合／衍化 | scorch_mark | 焚灼印記 | 可依來源觸發燃燒或其他火焰衍生效果 |
| 能力弱化 | curse | 詛咒 | 來源指定的持續性負面效果 |

## 參考狀態與專案對應

- 麻痺、恐懼、束縛、減速、暈眩、燃燒等已有定義，不重複建立。
- 睡眠、石化、失神分開登錄；不得將三者直接等同暈眩。
- 瘫痪與麻痺可能在語義上重疊，先由 paralysis 承接；若未來要區分，需先明確定義兩者在行動限制上的差異。
- 寄生不等於單純 DOT；它涉及來源與目標間的資源轉移。
- 易燃本身不造成傷害，也不會自動點燃；它只改變來源明確指定的火焰互動。
- 感染、焚灼印記屬複合狀態，衍生鏈必須由技能來源明確列出。
- 中毒、流血、凍傷、燃燒雖同屬持續傷害，但傷害類型、抗性、解除方式及 tick 規則各自獨立。

## 控制狀態與行動限制執行

- 新增共用資料庫函式 `private.ir_assert_character_action_allowed(character_id, action_category)`，統一檢查角色目前所有 active control 效果的 `metadata.blocked_actions`。
- 支援行動分類：`movement`、`attack`、`spellcasting`、`reactions`；`all` 代表封鎖全部上述分類。
- 已接入伺服器端正式入口：角色移動、一般攻擊、反擊、玩家主動防禦反應、施放法術。
- 冰霜新星的 `blocked_actions=["movement"]` 因此只會限制移動，不會封鎖攻擊、施法或反應；完全凍結的 `["all"]` 則會封鎖上述四種行動。
- 此 helper 只統一執行已存在控制效果的封鎖欄位，不會自行推定睡眠、石化、失神等新狀態的 blocked_actions；新狀態仍需來源技能提供完整 runtime 並由對應套用流程建立 effect row。
- 已以 transaction rollback 測試：移動封鎖會被拒絕；同一效果未封鎖的攻擊分類仍可通過。五種正式入口已確認改為呼叫共用 gate；尚未進行雙帳號瀏覽器端到端測試。

## 執行器現況與限制

目前共用效果元件執行器只接受已完成來源規格、具有標準 runtime，且 resolver 已註冊的效果。現有週期執行器支援一般非元素 DOT 與 HOT；不能因此推定已支援毒、火、冰、流血等元素／物理傷害的完整抗性流程。控制類效果亦尚未由通用 effect component executor 完整支援。

本次新增的 15 個狀態僅完成 definition registry 登錄及必要參數／禁止解讀規則，沒有開啟 execution_allowed，也沒有宣稱實際戰鬥流程已完成。每個狀態都必須由來源技能填完 required_parameters，並有相符 resolver 與測試後，才可逐項開放。

## 參考來源

- 賽爾號手游 WIKI「異常狀態」：https://wiki.biligame.com/seerm/异常状态
- 賽爾號 WIKI「對戰機制」：https://wiki.biligame.com/seer/对战机制
- PVE 機制整理：https://jiangshibiao.github.io/Summary-of-Game-Mechanism-in-Seer/index.html
