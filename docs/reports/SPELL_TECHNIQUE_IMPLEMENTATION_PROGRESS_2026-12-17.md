# INFINITE REALM — 法術與戰技實裝進度紀錄
更新日期：2026-12-17

## 1. 本次重新盤點基準

本次以 GitHub 既有規格與執行設計為準，不重建已完成的系統：

- `docs/ai/SKILL_SPECIFICATION_EDITOR_V1.md`
- `docs/combat-effects/SPEC_TEMPLATE.md`
- `docs/ai/UNIFIED_SKILL_EXECUTION_REVIEW_WORKFLOW_V1.md`
- `docs/ai/SPELL_TECHNIQUE_RUNTIME_TEST_MATRIX.md`
- `docs/reports/TECHNIQUE_FULL_IMPLEMENTATION_MATRIX_2026-12-17.md`
- `docs/reports/SPELL_TECHNIQUE_ITEMIZED_VALIDATION_2026-12-16.md`

既有設計採用共用效果定義與版本化 `public.combat_effect_specs`，不為每項技能建立獨立 executor。規格編輯器儲存草稿時必須保持停用；只有完整驗證、runtime 支援、逐項測試與不同管理員獨立核准全部通過，才能進入正式執行狀態。

## 2. 即時資料庫狀態（本次重查）

| 類別 | 已發布目錄 | 規格數 | implemented | validator valid | 獨立核准 | 自動執行 |
|---|---:|---:|---:|---:|---:|---:|
| 法術 | 95 | 95 | 0 | 0 | 0 | 0 |
| 戰技 | 42 | 42 | 9 | 9 | 0 | 0 |

法術規格狀態：3 項 GM-only、92 項 needs_specification。
戰技規格狀態：9 項 implemented、33 項 needs_specification。
審核表目前 0 案件、0 核准。

以上是資料庫當下狀態。validator valid 不代表 runtime E2E 通過；implemented 或 execution_allowed=true 也不代表獨立審核已核准。

## 3. 已存在且保留的工程

### 法術
- 施法資源與 cast/action log 基礎流程。
- 施法時規格快照與版本比對。
- 單一直接傷害 DSL 的伺服器計算與結算基礎。
- 物理／魔法／真實傷害分類、物理護甲、元素抗性、護盾吸收、HP／失能／死亡及 damage event。
- 共用效果定義、控制、護盾、屬性修正、狀態移除、召喚、瞬間治療／傷害、DOT／HOT 等既有部分 executor。
- 回合 tick 與效果到期基礎流程。

### 戰技
- 單一目標直接物理傷害 DSL v1，讀取攻擊時規格快照。
- 戰技攻擊屬性係數、武器類別／射程／MP 等既有檢查。
- movement_restriction、defense_break、modify_attribute 的 technique-origin effect runtime。
- stance、charge、guard、grapple、zone_control、preparation 狀態資料表與生命週期事件。
- 回合到期與實際 HP 傷害觸發蓄力中斷。

## 4. 本次新增實裝：法術執行入口的獨立審核閘門

遠端 Supabase migration：
`enforce_independent_approval_on_spell_effect_entrypoints`

變更：
1. 將唯讀的 `private.ir_assert_skill_execution_ready(text,text)` 改為固定空 search_path 的 SECURITY DEFINER，僅授權 authenticated，anon/PUBLIC 不可執行。
2. 新增 `private.ir_assert_spell_spec_ready(uuid)`，確認指定 UUID 是該法術目前最新版本，且同時滿足：
   - implementation_status = implemented
   - mechanics.execution_allowed = true
   - missing_fields 明確為空陣列
   - 完整規格 validator 通過
   - 存在不同於提交者的管理員獨立核准，且核准對應目前規格版本
3. 將此閘門接入通用法術效果 dispatcher，以及直接控制、一般效果、護盾效果與法術傷害 public entrypoints。
4. 通用法術效果入口明確拒絕 technique-origin 規格，戰技繼續使用專用執行器。

### 測試
Rollback／負向 guard fixture 通過：
- 未核准法術被 readiness gate 拒絕。
- 戰技規格不能冒充法術規格通過法術入口。
- 通用法術效果 dispatcher 拒絕未核准法術。
- 直接效果 wrapper 拒絕未核准法術。

權限檢查：
- authenticated 可呼叫唯讀 readiness helper 與法術入口。
- anon 不可呼叫 readiness helper 或法術入口。

本次未建立或修改任何正式技能規格、審核紀錄、角色資源、HP/MP/AP、施法紀錄或角色效果；沒有製造管理員核准，也沒有啟用技能。

## 5. 尚未完成的實裝工作

### 法術
- 多效果元件的原子化整體結算與目標綁定。
- healing／shield／control／DOT／HOT／summon／cleanse 等效果逐項確認 runtime 與生命週期一致。
- 範圍、多目標、持續光束／區域危害、複合效果與元素互動。
- 逐項補齊 95 份規格模板，缺少數值以 assistant_default 明確標示並留下來源說明。
- 逐項 rollback tests、登入後 RPC/E2E、獨立審核。

### 戰技
- 多段攻擊、範圍／扇形／直線攻擊、彈藥與穿甲。
- guard 減傷與反應窗口消耗。
- grapple／throw／escape／倒地對抗。
- zone entry／exit／intercept triggers。
- stance／preparation／charge 完整觸發、消耗、中斷與釋放。
- 自身 buff 與更多攻擊後效果。
- 42 份規格逐項測試、登入後 RPC/E2E、獨立審核。

## 6. Advisor 與安全注意

本次 Security Advisor：
- 10 項 private schema tables 為 RLS enabled without policies（INFO）。
- Auth leaked-password protection disabled（WARN）。

本次 Performance Advisor：
- 42 項 unindexed foreign keys（INFO）。
- 3 項 RLS initplan（WARN）。
- 49 項 unused indexes（INFO）。
- 8 項 multiple permissive policies（WARN）。

另在資料表盤點時發現 `private.combat_technique_states` 與 `private.combat_technique_state_events` 的 RLS 目前未啟用。直接 privilege check 確認 anon 與 authenticated 均沒有這兩表的 SELECT/INSERT 權限；它們位於 private schema 且由受信任函式操作。這仍是 defense-in-depth 待處理項目，但本次不自動開啟 RLS，以免在未設計政策前破壞受信任執行流程。

## 7. Migration 與驗收界線

- 本次 migration 已套用遠端 Supabase。
- Supabase CLI 在目前執行環境不可用，SQL migration 檔尚未同步到 repository 的 `supabase/migrations`；需後續 reconciliation。
- 本次測試是資料庫負向 guard fixture，不是瀏覽器 E2E。
- 目前仍是 0/95 法術、0/42 戰技正式自動執行；不得將本次安全閘門加固描述成技能已完成。

## 8. 下一階段順序

1. 逐項重建 137 份技能規格的 blocker 與來源欄位矩陣，保留原始資料。
2. 完成共用效果 runtime 的缺口與原子化 action settlement。
3. 先完成一組涵蓋傷害、治療、護盾、控制、持續效果、召喚的法術垂直切片，再批次擴充。
4. 完成戰技狀態行動與攻擊型態的共用執行流程。
5. 對 95 法術與 42 戰技逐項執行模板驗證與 rollback tests。
6. 產出完整逐項結算表；只有測試與獨立審核全部通過的技能才能啟用。
