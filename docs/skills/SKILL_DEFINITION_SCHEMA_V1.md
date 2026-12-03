# INFINITE REALM：通用技能定義格式 v1

## 目標

技能只需要一份可讀取的規則資料。AI 讀取規則並提出裁定；伺服器驗證權限、資源、骰子與狀態變更。不得讓 AI 直接修改角色或戰鬥資料。

## 現有資料來源

不另建重複技能資料表：

- `public.spells`：法術目錄與施法所需基本欄位（名稱、屬性、階級、MP、描述、發布狀態）。
- `public.combat_effect_specs`：技能／效果的詳細規則（JSONB mechanics、效果 key、缺漏欄位、實作狀態與 AI policy）。
- `public.character_spells`：角色已學會哪些法術。
- `public.combat_effect_definitions`：共用狀態效果定義。

`spells` 與 `combat_effect_specs` 目前各自承擔不同用途，為維持既有施法流程與相容性，v1 不刪除這些表，也不搬移既有資料。

## 統一讀取介面

Authenticated 使用者呼叫：

```ts
supabase.rpc('get_skill_context', { p_skill_id: 'SPELL-WAT-002' })
```

回傳固定 envelope：

```json
{
  "schema_version": 1,
  "id": "SPELL-WAT-002",
  "name": "水之鎖",
  "kind": "spell",
  "category": "控制",
  "rank": "D-",
  "attribute": "水",
  "description": "...",
  "costs": { "mp": 6 },
  "targeting": { "shape": "single_target" },
  "range": { "range_type": "fixed_distance", "distance_meters": 5 },
  "duration": { "rounds": 1 },
  "checks": {
    "resistance": {},
    "escape": {}
  },
  "effects": {
    "type": "bind",
    "key": "control",
    "components": [],
    "statuses_applied": ["wet", "bound"],
    "allowed_actions": ["attack", "spellcasting"],
    "blocked_actions": ["movement", "dodge"]
  },
  "conditions": {},
  "execution": {
    "ai_readable": true,
    "implementation_status": "needs_specification",
    "auto_executable": false,
    "missing_fields": []
  },
  "rules": {}
}
```

範例中的省略值僅示意；實際回傳只會包含資料庫已存在的欄位，不會替缺漏欄位補值。完整原始規則保留在 `rules`，方便 AI 讀取尚未被 v1 標準欄位涵蓋的特殊條件。

## 標準欄位

| 欄位 | 說明 |
|---|---|
| `schema_version` | 回傳格式版本 |
| `id`、`name` | 穩定 ID 與顯示名稱 |
| `kind` | spell、skill、technique 等來源類型 |
| `category`、`rank`、`attribute` | 分類、階級、屬性 |
| `description` | 原始技能描述 |
| `costs` | 已定義的 MP、AP 等消耗；未定義不推測 |
| `targeting`、`range` | 目標與距離 |
| `duration` | 持續時間與結束條件 |
| `checks` | 抵抗、命中、掙脫等檢定 |
| `effects` | 效果類型、組件、狀態與行動限制 |
| `conditions` | 條件觸發、重複施加、中斷、完成條件 |
| `execution` | AI 可讀取、實作狀態、是否允許自動執行、缺漏欄位 |
| `rules` | 完整原始 mechanics，不遺失特殊規則 |

## AI 讀取與自動執行分離

- `execution.ai_readable=true)：表示已登入使用者可讀取已發布技能的規則。
- `execution.auto_executable=true)：只有在 `implementation_status='implemented'`、`mechanics.execution_allowed=true)，且 `missing_fields=[]` 時才成立。
- 若 `missing_fields` 欄位不存在或不是陣列，讀取介面會以 `missing_fields_not_declared` 視為缺漏，採 fail-closed，不會誤判為可執行。
- AI 不能因為規則看起來完整，就自行把技能標記為可執行。
- 實際施放仍由既有伺服器 RPC 驗證角色所有權、學習狀態、回合、MP、AP、目標與狀態變更。
- 讀取介面只回傳規則，不會施放技能或修改任何遊戲資料。

## 通用效果類型建議

先重用既有 `effect_type` 與 `effect_components`，逐步收斂至下列詞彙；不為每個技能新增專用 SQL：

- `damage`、`heal`、`shield`
- `apply_status`、`remove_status`
- `modify_attribute`、`restrict_action`
- `summon`、`movement`、`resource_change`
- `utility`

特殊技能仍可使用 `rules` 描述，但只有通用執行器無法安全表達時才新增專用後端程式。

## 權限

`public.get_skill_context(text)` 為 SECURITY INVOKER，固定空 search_path，只授權 authenticated，拒絕未登入呼叫。法術只回傳 `spells.status='published'` 的資料。此 RPC 不提供角色學習狀態；施法時仍由既有施法 RPC 驗證。

## v1 範圍與非目標

已建立通用讀取 envelope；尚未建立通用效果執行器，也沒有將既有技能逐一改寫成完全一致的 JSON。v1 不變更既有傷害、治療、狀態效果或施法結算流程。


## 通用效果執行器 v1（第一階段）

新增統一 RPC：

```ts
supabase.rpc('apply_skill_effect_component', {
  p_source_effect_spec_id: '<combat_effect_specs.id>',
  p_cast_log_id: '<spell_cast_logs.id>',
  p_target_character_id: '<characters.id>',
  p_effect_key: 'burning'
})
```

此 RPC 是效果分派入口，不重寫既有結算邏輯，而是呼叫既有可信任執行器：

| 效果類型 | v1 狀態 | 後端 |
|---|---|---|
| 控制效果 | 已接上既有控制執行器 | `apply_combat_control_effect` |
| 持續傷害 DOT | 已接上既有週期效果執行器 | `apply_combat_effect_component` |
| 持續治療 HOT | 已接上既有週期效果執行器 | `apply_combat_effect_component` |
| 瞬間傷害 | 尚未接入 | 保留既有傷害結算 RPC |
| 瞬間治療 | 尚未接入 | 尚無統一通用結算器 |
| 護盾 | 尚未接入 | 保留既有護盾吸收與狀態流程 |
| 狀態移除／淨化 | 尚未接入 | 保留 GM 狀態解除流程 |
| 屬性修正、召喚、位移、資源轉移 | 尚未接入 | 需要各自明確的通用資料契約 |

執行入口會先檢查來源規格已標記為 `implemented`、`execution_allowed=true)、`missing_fields=[])，並確認來源元件確實存在。未知或未支援的效果類型一律拒絕，不會由 AI 猜測後執行。

此版本尚未有可正向執行的技能資料：目前資料庫尚無 `implementation_status='implemented'` 的技能規格，因此只能驗證拒絕路徑與權限，不能宣稱 DOT／HOT／控制效果已完成端到端遊戲測試。

### 安全與權限

- RPC 使用 `SECURITY INVOKER`、空 `search_path`。
- 只授權 authenticated，撤銷 PUBLIC 與 anon。
- 實際效果仍由既有後端檢查 GM 身分、遭遇、施法紀錄、目標參戰狀態與來源規格。
- 不接受 AI 直接提交 HP、MP、傷害總值或任意狀態欄位。
