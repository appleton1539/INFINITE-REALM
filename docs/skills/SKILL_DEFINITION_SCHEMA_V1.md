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
| 瞬間傷害 | 已接入整數固定值 v1 | `private.ir_apply_instant_damage_trusted`；共用 typed damage、裝備護甲、護盾、HP／死亡與傷害事件流程 |
| 瞬間治療 | 已接入固定數值模式 | `private.record_spell_effect`；有來源快照驗證與元件級重複呼叫防護 |
| 護盾 | 已接入通用執行器 | `apply_combat_shield_effect`；沿用 `character_effects` 與既有傷害吸收流程 |
| 狀態移除／淨化 | 尚未接入 | 保留 GM 狀態解除流程 |
| 屬性修正、召喚、位移、資源轉移 | 尚未接入 | 需要各自明確的通用資料契約 |

執行入口會先檢查來源規格已標記為 `implemented`、`execution_allowed=true)、`missing_fields=[])，並確認來源元件確實存在。未知或未支援的效果類型一律拒絕，不會由 AI 猜測後執行。

目前資料庫尚無 `implementation_status='implemented'` 且允許執行的技能規格，因此通用效果執行器仍無法進行任何技能的正向端到端測試。已完成的是執行入口、護盾、固定數值瞬間治療與整數固定值瞬間傷害分派；不得因此將尚未審核的技能標記為可執行。

### 安全與權限

- 通用分派入口 `apply_skill_effect_component` 使用 `SECURITY INVOKER`、空 `search_path`，並強制 `auth.uid()`。
- `combat_effect_specs` 與 `combat_effect_definitions` 僅授予 authenticated SELECT，沿用既有 RLS read policy；分派器不使用 `FOR SHARE`，避免要求額外 UPDATE 權限。
- 護盾專用 public wrapper 使用 `SECURITY INVOKER`；內部可信任護盾 resolver 位於 private schema，並限制 authenticated EXECUTE。
- 所有公開入口只授權 authenticated，撤銷 PUBLIC 與 anon。
- 實際效果仍由既有後端檢查 GM 身分、遭遇、施法紀錄、目標參戰狀態與來源規格。
- 不接受 AI 直接提交 HP、MP、傷害總值或任意狀態欄位。


## 護盾效果契約（v1）

共用效果定義使用 `effect_key='shield'`，資料仍儲存在既有 `public.character_effects`，不另建護盾表。

標準元件範例：

```json
{
  "effect_key": "shield",
  "runtime": {
    "source_id": "SPELL-XXX-001",
    "effect_type": "shield",
    "amount": 20,
    "duration_rounds": 2,
    "tick_timing": "end_of_round",
    "stack_policy": "independent",
    "absorption_order": "oldest_active_shield_first"
  }
}
```

- `amount` 是護盾目前可吸收的傷害容量，不是 HP 治療量。
- 每次成功施加都建立獨立護盾列；不同來源不合併、不覆蓋、不刷新。
- 受到傷害時沿用既有傷害結算器，依 `created_at, id` 由舊至新消耗護盾。
- 容量歸零即失效；持續時間由既有回合效果排程器遞減。
- runtime 必須明確提供 source_id、amount、duration_rounds、effect_type、tick_timing、stack_policy、absorption_order；不完整即拒絕執行。
- 目前僅支援戰鬥遭遇內、成功施法後由本場 GM 套用；目標與施法者都必須是有效參戰角色。
- 執行器不修改 HP、不自行計算傷害、不提供未定義的抗性或元素效果。
- `stack_policy` 目前只接受 `independent`；refresh、replace 與 stack 不允許由 AI 自行選擇。

新增資料庫介面：
- `apply_combat_shield_effect`：護盾專用可信任執行器入口。
- `apply_skill_effect_component`：將 shield 元件分派至上述入口。

此功能已部署資料庫並提交 patch；尚無任何已啟用的技能規格可供正向測試，因此不宣稱已完成實際戰鬥中的施加／吸收 E2E。


## 瞬間治療效果契約（v1）

目前只接受固定數值，避免混入尚未定義的治療骰式或百分比取整規則：

```json
{
  "component_key": "restore_hp",
  "effect_key": "heal",
  "runtime": {
    "source_id": "SPELL-XXX-001",
    "effect_type": "heal",
    "amount": 12
  }
}
```

- amount 必須大於 0 且不超過 10000。
- 只允許成功施法的伺服器快照與目前來源規格完全相符時執行。
- 目標、遭遇、GM 權限、死亡狀態、最大 HP 上限與 HP／瀕死狀態更新沿用既有 `private.record_spell_effect`。
- 治療不能復活正式死亡角色；復活仍須走獨立復活流程。
- 同一施法紀錄、目標與元件的重試會回傳 `already_applied`，不會重複增加 HP。
- 尚未支援骰式、屬性公式、百分比治療或非戰鬥場景。

瞬間傷害目前不會被錯誤地轉接至舊版直接扣 HP 路徑。下一步必須將通用 damage 元件接到既有 typed damage 管線，完整保留傷害類別、元素抗性、護甲、護盾吸收、死亡判定與傷害事件；在完成前保持未支援。


## 瞬間傷害效果契約（v1）

目前的通用傷害元件接受整數固定傷害，或使用安全公式解析器的骰式／屬性公式傷害。公式完整計算後，於進入護甲、元素抗性及護盾流程前統一四捨五入：

```json
{
  "component_key": "direct_damage",
  "effect_key": "damage",
  "runtime": {
    "source_id": "SPELL-XXX-001",
    "effect_type": "damage",
    "expression": "2d6 + INT",
    "damage_class": "magic",
    "damage_element": "fire"
  }
}
```

- `amount` 與 `expression` 必須且只能擇一。固定 `amount` 為 0 至 1,000,000 的數值；`expression` 使用安全傷害公式解析器，支援骰式、四則運算、括號及 STR／DEX／CON／INT／WIS／CHA／WIL／LUK 屬性。
- `damage_class` 只接受 `physical`、`magic`、`true`。
- `magic` 必須明確提供元素；非魔法傷害不得附帶元素。
- 物理傷害沿用已裝備且有效物品的 `armor_reduction` 總和。
- 魔法傷害沿用既有元素抗性表；此版本不額外套用物理護甲。
- 真實傷害沿用 typed damage 定義，忽略元素抗性、護甲與護盾。
- 非真實傷害沿用舊至新的獨立護盾吸收順序。
- HP、瀕死、死亡門檻與傷害後控制效果抵抗，沿用既有角色資料及 `private.combat_damage_events` 流程。
- 每個施法紀錄、目標與元件只會套用一次；重試回傳 `already_applied`。
- AI 不得提交護甲減傷值，也不能自行指定忽略護甲／護盾；只有 `true` 傷害類別依既有規則略過。

### 目前限制與後續工作

- `spell_cast_logs` 的 BEFORE INSERT trigger `private.ir_capture_spell_spec_snapshot()` 會自動保存施法當下的技能規格快照；傷害與治療執行器會比對來源規格 ID、source_id、rule_version、implementation_status 與 mechanics。若施法後規格遭修改，快照不一致即拒絕執行。快照建立後另有 trigger 禁止修改。
- 既有傷害公式解析器會回傳 `rounding='unresolved'`；在正式決定小數傷害取整方式前，不開放骰式、屬性公式與百分比傷害。
- 目前沒有已標記 implemented 且 execution_allowed=true 的技能規格，因此只完成資料庫執行器、純函式 typed damage 測試及未核准來源拒絕測試；尚未完成實際戰鬥中的正向施放／傷害 E2E。


### 傷害四捨五入規則（已核准）

- 公式先完成全部骰值、屬性與四則運算，再進行一次四捨五入。
- 使用 PostgreSQL `round(numeric)`：對非負傷害，恰好 .5 時向上進位（例如 12.5 → 13）。
- 取整發生於護甲、元素抗性、護盾吸收之前。
- 固定數值 `amount` 也會經過同一個取整步驟；整數結果不變。
- 公式結果小於 0 或超過 1,000,000 時拒絕執行。
- 回傳資料保留 `unrounded_amount`、`rounded_damage`、`rounding='nearest_half_up'` 及公式骰值紀錄。
