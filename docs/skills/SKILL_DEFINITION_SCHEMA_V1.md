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

已建立通用讀取 envelope 與效果分派入口，並逐步將效果類型接入既有可信任結算流程。技能資料仍須逐一完成規格審核；沒有通過審核的技能不會因執行器存在而自動啟用。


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
| 瞬間傷害 | 已接入固定值與公式 v1 | `private.ir_apply_instant_damage_trusted`；共用 typed damage、裝備護甲、護盾、HP／死亡與傷害事件流程 |
| 瞬間治療 | 已接入固定數值模式 | `private.record_spell_effect`；有來源快照驗證與元件級重複呼叫防護 |
| 護盾 | 已接入通用執行器 | `apply_combat_shield_effect`；沿用 `character_effects` 與既有傷害吸收流程 |
| 狀態移除／淨化 | 已接入通用執行器 | `private.ir_remove_status_effects_trusted`；依明確 effect_key 清單及來源範圍移除同遭遇狀態 |
| 屬性修正、召喚、位移、資源轉移 | 尚未接入 | 需要各自明確的通用資料契約 |

執行入口會先檢查來源規格已標記為 `implemented`、`execution_allowed=true`、`missing_fields=[]`，並確認來源元件確實存在。未知或未支援的效果類型一律拒絕，不會由 AI 猜測後執行。

目前資料庫尚無 `implementation_status='implemented'` 且允許執行的技能規格，因此通用效果執行器仍無法進行任何技能的正向端到端測試。已完成的是執行入口、護盾、固定數值瞬間治療，以及支援公式與四捨五入的瞬間傷害分派；不得因此將尚未審核的技能標記為可執行。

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

目前支援固定數值與安全公式解析器的骰式／屬性公式；百分比模式尚未接入：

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

- `amount` 與 `expression` 必須且只能擇一。固定 amount 或公式結果必須大於 0 且不超過 10000。\n- `expression` 使用與傷害相同的安全公式解析器，支援骰式、四則運算、括號及八項有效屬性；伺服器擲骰並保存骰值紀錄。\n- 公式完整計算後使用 PostgreSQL `round(numeric)` 四捨五入，再送入既有 HP 上限與死亡保護流程。
- 只允許成功施法的伺服器快照與目前來源規格完全相符時執行。
- 目標、遭遇、GM 權限、死亡狀態、最大 HP 上限與 HP／瀕死狀態更新沿用既有 `private.record_spell_effect`。
- 治療不能復活正式死亡角色；復活仍須走獨立復活流程。
- 同一施法紀錄、目標與元件的重試會回傳 `already_applied`，不會重複增加 HP。
- 尚未支援骰式、屬性公式、百分比治療或非戰鬥場景。

瞬間傷害已接入既有 typed damage 管線，保留傷害類別、元素抗性、護甲、護盾吸收、死亡判定與傷害事件。


## 瞬間傷害效果契約（v1）

通用傷害元件接受固定數值，或使用安全公式解析器的骰式／屬性公式傷害。公式完整計算後，於進入護甲、元素抗性及護盾流程前統一四捨五入：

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

- `amount` 與 `expression` 必須且只能擇一。固定 `amount` 為 0 至 1,000,000 的數值；`expression` 使用安全傷害公式解析器，支援骰式、四則運算、括號及 STR／DEX／CON／INT／WIS／CHA／WIL／LUK 屬性。公式屬性值取施法者角色資料。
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
- 傷害公式解析器本身保留未取整的精確結果；傷害執行器在完整公式計算後統一取整。百分比傷害仍未接入。
- 目前沒有已標記 implemented 且 execution_allowed=true 的技能規格，因此尚未完成實際戰鬥中的正向施放／傷害 E2E；不得將此狀態描述為已完成實戰測試。


### 傷害四捨五入規則（已核准）

- 公式先完成全部骰值、屬性與四則運算，再進行一次四捨五入。
- 使用 PostgreSQL `round(numeric)`：對非負傷害，恰好 .5 時向上進位（例如 12.5 → 13）。
- 取整發生於護甲、元素抗性、護盾吸收之前。
- 固定數值 `amount` 也會經過同一個取整步驟；整數結果不變。
- 公式結果小於 0 或超過 1,000,000 時拒絕執行。
- 回傳資料保留 `unrounded_amount`、`rounded_damage`、`rounding='nearest_half_up'` 及公式骰值紀錄。


## 狀態移除／淨化效果契約（v1）

狀態移除使用 `effect_key='remove_status'`，不建立新的狀態資料表，也不讓 AI 直接更新 `character_effects`。

標準元件範例：

```json
{
  "component_key": "cleanse",
  "effect_key": "remove_status",
  "runtime": {
    "source_id": "SPELL-XXX-001",
    "effect_type": "remove_status",
    "effect_keys": ["poisoned", "burning"],
    "source_scope": "any_source"
  }
}
```

- `effect_keys` 必須明確列出 1 至 20 個不重複的小寫狀態鍵；只做完全相符，不使用模糊比對。
- `source_scope='any_source'`：移除同一場戰鬥中，目標身上所有來源所施加、且 effect_key 符合清單的有效狀態。
- `source_scope='same_caster'`：只移除同一施法者在本場戰鬥施加的符合狀態。
- 只處理同一遭遇內、具有有效施法來源紀錄的狀態，不跨遭遇清除，也不處理其他角色。
- 成功移除時，狀態由 `active` 轉為 `cancelled`，保留原紀錄並附加移除來源、施法紀錄與時間。
- 沒有符合狀態時，仍記錄一次成功的 0 移除結果，避免重試時改變結果。
- 同一施法紀錄、目標與元件只能執行一次；重試回傳 `already_applied`。
- 執行結果寫入 `spell_effect_resolutions.effect_type='status_removal'`，並保留實際移除數量；此值已加入資料表允許的效果類型。
- 執行器要求成功施法紀錄、不可變技能快照與目前規格一致、技能已發布、GM 權限及施法者／目標均為有效參戰角色。
- AI 不得自動推斷「負面狀態」；若技能沒有明確列出某個 effect_key，就不能移除該狀態。
- 這個通用版本不判斷狀態是否可被特定淨化技能移除；可移除清單必須由技能規格明確定義。後續若要加入不可驅散或抗驅散規則，應在狀態定義層建立正式欄位，再納入驗證。


目前狀態移除執行器已部署，但資料庫沒有任何符合 `implemented + execution_allowed=true + missing_fields=[]` 的技能規格，也沒有進行中的遭遇或有效狀態列。因此已完成函式建立、權限檢查、同遭遇與精確 effect_key 條件檢查，以及未核准來源的 fail-closed 測試；尚未完成實際狀態移除的正向端到端測試。不得將尚未審核的淨化法術標記為可執行。


## 臨時屬性修正契約（v1，第一階段）

屬性 Buff／Debuff 不得直接覆寫 `characters.character_data.attributes`。有效屬性由基礎屬性與所有有效臨時修正即時計算：

```json
{
  "component_key": "strength_up",
  "effect_key": "modify_attribute",
  "runtime": {
    "effect_type": "buff",
    "attribute_modifiers": {
      "STR": 2,
      "CON": 1
    },
    "stack_policy": "independent",
    "duration_rounds": 2
  }
}
```

### 計算規則

- 基礎值來源為 `characters.character_data.attributes`，不做寫入或反向還原。
- 目前資料計算器讀取 `character_effects` 中 `status='active'` 且 `effect_type` 為 `buff` 或 `debuff` 的列。
- 每列使用 `metadata.attribute_modifiers` 保存屬性修正；格式為屬性代碼對應數值，例如 `{"STR":2,"INT":-1}`。
- 有效屬性 = 基礎屬性 + 所有有效效果的同屬性修正總和。獨立效果因此自然相加；效果到期、取消或失效後即不再計入。
- 單一效果對單一屬性的修正絕對值不得超過 100；格式錯誤的有效修正會使計算拒絕執行，不會靜默忽略。
- 此階段不支援百分比、乘算、覆蓋基礎值、屬性上限或下限。公式採加法，最終屬性值在屬性檢定入口四捨五入為整數後計算調整值。

### 已接入與尚未接入

- 已建立內部計算器 `private.ir_get_effective_character_attribute(uuid,text)`，不授權客戶端直接呼叫。
- 已接入副本一般屬性檢定 `private.ir_resolve_instance_attribute_check`。
- 已接入一般副本屬性檢定、一般攻擊解析、GM／伺服器攻擊入口、玩家對玩家攻擊、反擊（含反擊目標固定防禦 DEX）、玩家主動防禦，以及主動防禦的攻擊者／防禦者屬性來源。
- 通用效果分派器已新增 `modify_attribute` 路由，並由 private schema 的可信任 resolver 建立效果紀錄。仍不得將未完成規格審核的 Buff／Debuff 技能標記為可自動執行。
- 資料庫目前沒有已核准可執行技能規格，故無法完成實際技能施加的正向端到端測試。

### 權限與安全

- 計算器位於 `private` schema，使用固定空 `search_path`，撤銷 PUBLIC、anon、authenticated 的直接 EXECUTE。
- 計算器只讀取角色與有效狀態，不修改基礎屬性，也不執行任何狀態施加。
- 目前 patch 僅改動一般副本屬性檢定的屬性來源；其他戰鬥入口須逐一遷移，不能只因計算器存在就視為已整合。


### 戰鬥攻防整合（第二階段）

- 六個既有戰鬥入口已改用同一個有效屬性計算器：`resolve_combat_attack`、`resolve_combat_attack_trusted`、`resolve_combat_counter_attack`、`resolve_combat_counter_attack_trusted`、`resolve_combat_player_defense`、`submit_combat_pvp_attack`。
- 攻擊者的攻擊屬性、主動防禦者的指定屬性、反擊者的攻擊屬性，以及計算固定防禦所需的目標 DEX，均會納入有效 Buff／Debuff。
- 有效屬性仍先以基礎值加上有效效果修正，再依既有公式 `floor((attribute - 10) / 2)` 計算屬性調整值；本次不更動戰技熟練度、武器攻擊加值、裝備防禦加值、AP、骰子、控制效果與閃避限制。
- 已部署至 Supabase，並以資料庫函式定義檢查六個入口均引用有效屬性計算器、未再直接從角色 JSON 讀取攻防基礎屬性；SECURITY DEFINER 與既有 EXECUTE 權限維持原狀，anon 均無直接執行權限。
- 尚未完成實際遭遇中的正向端到端攻擊／防禦測試；目前沒有足以安全執行完整戰鬥流程的測試遭遇與核准技能規格。法術傷害、控制抵抗、死亡門檻、DOT／HOT 尚未接入，故仍不可宣稱 Buff／Debuff 已全域生效。


### 法術傷害與控制抵抗整合（第三階段）

- 通用瞬間傷害執行器的公式輸入改為施法者的有效 STR／DEX／CON／INT／WIS／CHA／WIL／LUK，不再直接讀取施法者基礎屬性 JSON。
- 通用瞬間傷害的目標死亡門檻改讀目標有效 CON；基礎屬性仍不會被覆寫。
- 舊版直接法術傷害流程的 INT 加成改讀施法者有效 INT。
- 一般控制狀態抵抗依狀態 metadata 指定的 `resistance_attribute` 讀取目標有效屬性，保留伺服器端 D20、技能加值、情境修正、DC、持續回合及成功後取消狀態的原流程。
- 已部署並檢查上述三個函式均引用有效屬性計算器，仍為 SECURITY DEFINER、固定空 search_path，anon 無直接 EXECUTE 權限；Security Advisor 沒有新增項目。
- 尚未完成實際施法與控制抵抗的正向端到端測試；資料庫目前沒有核准可執行的技能規格與可用測試遭遇。預覽用法術傷害函式仍是 preview-only，不代表可執行；DOT／HOT 與其他控制專用抵抗流程尚未全部接入。


### DOT／HOT 與傷害死亡門檻整合（第四階段）

- 統一遭遇效果回合結算 `ir_tick_encounter_effects_trusted` 與舊版單一狀態結算 `tick_character_effect`，均改以目標有效 CON 計算 DOT 後的 HP 下限、失能狀態及死亡門檻；HOT 的 HP 上限與恢復規則不變。
- 一般攻擊傷害 `resolve_combat_damage`、舊版批次法術傷害 `record_spell_damage_batch`、舊版法術效果 `record_spell_effect`，均改用有效 CON。
- 角色死亡事件 trigger `ir_record_character_death` 在 AFTER UPDATE 階段讀取更新後角色的有效 CON，並將該值寫入死亡事件稽核紀錄。
- 已部署並確認函式替換成功；尚未進行真實遭遇中的 DOT／HOT、死亡及復活正向端到端測試。CON Buff／Debuff 到期後，HP 與死亡門檻的動態重算時機仍需另行規格化，不能只依賴本階段的傷害結算整合。


### 屬性修正執行器（第五階段）

- 新增共用定義 `combat_effect_definitions.effect_key='modify_attribute'`，family 為 `attribute_modifier`。
- 通用分派器 `apply_skill_effect_component` 已將 `modify_attribute` 導向 `private.ir_apply_attribute_modifier_trusted`。
- runtime 必須包含 `source_id`、`effect_type`（`buff`／`debuff`）、`attribute_modifiers`、`duration_rounds`、`stack_policy`；`source_id` 必須與來源規格一致。
- `attribute_modifiers` 必須是 1 至 8 項正式屬性（STR／DEX／CON／INT／WIS／CHA／WIL／LUK），每項為非零數值且絕對值不超過 100；不接受未知屬性、字串或空物件。
- `duration_rounds` 為 1 至 1000 的整數；第一版只接受 `stack_policy='independent'`。每次施加建立獨立 `character_effects` 紀錄，修正值寫入 `metadata.attribute_modifiers`。
- 執行器只接受已成功施放、來源規格已標記 implemented 且 execution_allowed、missing_fields 為空陣列的法術規格；只允許本場 GM／管理員，且施法者與目標均須為有效參戰角色。正式死亡目標拒絕套用。
- 效果持續時間沿用既有回合推進與 `tick_character_effect`；效果到期後狀態轉為 expired，既有有效屬性計算器便不再納入該修正。
- 基礎屬性不會被修改。沒有抵抗規則的技能不會由執行器自行推測抵抗；命中與抵抗仍需由技能規格及既有施法流程明確定義。
- 權限：public dispatcher 為 SECURITY INVOKER，authenticated 可執行、anon 不可；private resolver 為 SECURITY DEFINER、固定空 search_path，撤銷 PUBLIC／anon／authenticated 直接 EXECUTE，只能由受控分派器內部呼叫。
- 已完成資料庫函式與 ACL 檢查；目前沒有任何核准可執行的 Buff／Debuff 法術規格，因此尚未完成正向施加、回合到期與有效屬性變化的端到端測試。

### CON 修正到期後的 HP／死亡門檻同步（第六階段）

- `private.tick_character_effect` 在屬性 Buff／Debuff 因本次回合結算而到期時，若該效果包含 CON 修正，會先將效果標記為 `expired`，再讀取到期後的有效 CON。
- 重新同步 `derived_stats.death_threshold`、`incapacitated` 與 `dead`。HP 小於或等於新死亡門檻時標記死亡；HP 小於或等於 0 但高於死亡門檻時標記失能。
- 死亡採不可逆原則：若角色原本已標記 `dead=true`，此同步不會因 CON 修正到期而自動復活。復活仍須走獨立復活流程。
- 僅在 CON 修正效果真正到期時執行；STR／DEX／INT 等其他屬性到期不會觸碰 HP 狀態。
- 沿用既有角色資料與 `ir.allow_character_resource_change` 保護機制，不修改基礎屬性。
- 已部署並確認函式可正常建立，SECURITY DEFINER 與原 EXECUTE ACL 保留；Security Advisor 無新增項目。尚未有核准 Buff／Debuff 技能及可用測試遭遇，因此尚未完成正向回合推進 E2E。


### CON 修正取消／到期統一同步（第七階段）

- 新增 `private.ir_reconcile_con_after_effect_end()`，由 `character_effects` 的 AFTER UPDATE trigger 呼叫。
- 當 `buff`／`debuff` 效果由 `active` 轉為 `cancelled` 或 `expired`，且原效果包含 `metadata.attribute_modifiers.CON` 時，重新讀取效果結束後的有效 CON。
- 依新 CON 同步 `derived_stats.death_threshold`、`incapacitated` 與 `dead`。即使是淨化／解除效果造成的取消，也不會留下舊 CON 門檻。
- 正式死亡不可逆：原本 `dead=true` 會保持死亡；若目前 HP 已低於或等於新門檻，則標記死亡。
- 不影響其他屬性效果、不修改基礎屬性，也不新增狀態表。既有回合到期同步仍保留，trigger 同時涵蓋非回合流程的狀態取消。
- trigger function 位於 private schema、SECURITY DEFINER、固定空 `search_path`，並撤銷 PUBLIC／anon／authenticated 直接 EXECUTE；客戶端不能直接呼叫。
- 已部署並以交易內合成 CON Debuff 測試：將效果取消後，死亡門檻由效果期間的 -8 還原為基礎有效 CON 對應的 -11；測試最後 rollback，沒有留下測試效果或角色資料變更。
- 尚未有核准可執行技能與實際遭遇，故此為資料庫觸發器層級測試，不代表已完成遊戲中的淨化／回合端到端測試。


## 正式死亡的持續效果與召喚物處理（第八階段）

- 角色第一次進入 `derived_stats.dead=true` 時，既有死亡 trigger 立即將角色身上所有 active 持續效果改為 `expired`，包含 Buff、Debuff、DOT、HOT、控制、護盾及其他持續效果；保留歷史紀錄並寫入 `termination_reason='character_death'`。
- 若某個持續效果屬於召喚效果（`effect_type='summon'` 或其共用定義 family 為 `summon`），且明確宣告 `metadata.persist_after_source_death=true`（JSON boolean，不接受字串），則不因角色死亡而取消。
- 角色死亡時，另會尋找 `source_character_id` 指向該角色的 active 召喚效果。除非該召喚效果明確設定上述例外，否則立即改為 `expired`，寫入 `termination_reason='summoner_death'`，代表召喚物消失。
- 未設定例外時，召喚物一律隨召喚者死亡消失；只有技能規格明確記載「召喚者死亡後仍持續」並由可信任執行器將布林值寫入效果 metadata，才可保留。
- 角色死亡後，其 active encounter 的 AP 歸零，沿用既有行為。
- 本階段只處理既有 `character_effects` 中的召喚效果關係。召喚物實體生成／角色實體生命週期的通用執行器尚未完成，因此不宣稱已完成召喚 NPC 實體刪除或場景移除；未來召喚系統必須將召喚實體與此效果關係連結，並在召喚效果過期時同步移除實體。
- 已部署並以交易內測試驗證：一般持續效果死亡時過期、一般召喚效果死亡時過期、明確設置 `persist_after_source_death=true` 的召喚效果保留；測試交易已 rollback。
- 函式維持 SECURITY DEFINER、固定空 `search_path`，撤銷 PUBLIC／anon／authenticated 直接 EXECUTE。Security Advisor 未新增發現。


## 召喚效果結束時移除戰鬥中的召喚 NPC（第九階段）

- 新增 `private.ir_dismiss_summoned_npcs_on_effect_end()`，由 `character_effects` 的 AFTER UPDATE trigger 呼叫。
- 召喚效果從 `active` 轉為 `expired` 或 `cancelled` 時，讀取效果 metadata 的 `summoned_character_ids` UUID 陣列。
- 只會將同一個 active encounter 中、召喚者也在場且仍 active 的 NPC 參戰紀錄設為 `is_active=false`、AP 歸零；不會將玩家角色移出戰鬥。若效果有 `source_instance_id`，還要求 encounter 的 `instance_id` 相符。
- 召喚效果的可信任執行器未來必須將建立的 NPC character UUID 寫入 `metadata.summoned_character_ids`，並填妥 `source_character_id`／`source_instance_id`。目前尚未有通用召喚 NPC 生成器，不能只靠此 trigger 自動建立或刪除 NPC 資料列。
- 目前 schema 沒有獨立的世界場景 NPC 實體表，因此本階段能確實處理的是戰鬥參戰清單；非戰鬥場景的實體移除仍待場景實體系統建立後接通。
- 函式 SECURITY DEFINER、固定空 `search_path`，直接 EXECUTE 權限撤銷 PUBLIC／anon／authenticated。
- 測試：交易內建立合成召喚效果並結束效果，確認效果狀態正常更新；無效 UUID 被安全忽略，測試 rollback。資料庫目前 NPC character 數量為 0、active encounter 數量為 0、active summon effect 數量為 0，因此無法進行真實 NPC 參戰紀錄移除的正向 E2E。
- Security Advisor 沒有新增發現；既有 6 項 private schema RLS INFO 與 1 項 Auth leaked-password WARN 仍存在。


## 召喚物登記與戰鬥參戰管理（第十階段）

- 新增私有資料表 `private.summoned_entities`，保存來源效果、施法紀錄、技能規格、召喚者、召喚 NPC、遭遇戰、元件、陣營及生命週期狀態。
- 資料表啟用 RLS，沒有 authenticated／anon 存取權；僅由資料庫內部可信任函式操作。
- 新增 `private.ir_register_summoned_npc(...)`，作為未來召喚生成器的登記接口。它驗證有效召喚效果、成功施法紀錄、技能規格已實作且允許執行、施法時規格快照一致、GM 權限、召喚者仍在同一場戰鬥，以及目標為存活、active、無 owner 的 NPC。
- 登記成功後，NPC 自動加入同一場戰鬥，依最大 turn_order + 1 排序，AP 使用 encounter.action_points_per_turn；同時寫入私有召喚登記表及效果 metadata 的 summoned_character_ids。
- 同一效果重複登記同一 NPC 具冪等回應；同一 NPC 不可在同一戰鬥重複加入。
- 召喚效果結束時，另一個 trigger 將私有登記狀態更新為 dismissed；前一階段 trigger 會依 metadata 將 NPC 從戰鬥參戰清單停用。
- 目前尚未建立 NPC 生成器，也尚未將 `apply_skill_effect_component` 的 summon 分支接到此接口；因此本階段是已部署的資料關係與安全登記接口，不代表已能透過玩家施法直接生成 NPC。
- 目前資料庫 NPC 角色、active encounter、召喚登記皆為 0，無法做正向戰鬥 E2E。已確認函式 SECURITY DEFINER、空 search_path、anon/authenticated 不能直接 EXECUTE。
- Security Advisor 新增一項 private schema RLS no-policy INFO（summoned_entities），屬刻意封閉的內部資料表；既有六項 INFO 與 Auth leaked-password WARN 仍存在。


## NPC 模板與召喚實體建立（第一階段）

### NPC 模板資料契約 v1

NPC 模板使用既有內容資料庫，不新增第二套 NPC 模板表：

- `entries.category='npcs'`
- 至少一個 `entry_versions.status='published'`
- `entry_versions.structured_data.npc_template` 必須是以下格式：

```json
{
  "npc_template": {
    "version": 1,
    "character_data": {
      "cname": "守墓骷髏",
      "crace": "不死生物",
      "cclass": "近戰召喚物",
      "attributes": {
        "STR": 10,
        "DEX": 8,
        "CON": 10,
        "INT": 3,
        "WIS": 5,
        "CHA": 2,
        "WIL": 6,
        "LUK": 5
      },
      "known_skills": [],
      "spells": [],
      "passives": [],
      "known_techniques": []
    }
  }
}
```

八項基礎屬性都必須是 1 至 100 的 JSON 數字；HP／MP 不由模板覆寫，而由角色資料庫觸發器依 CON／INT 計算。NPC 建立時會初始化 LUK 儲備、設為存活、沒有玩家 owner，並以獨立的 entries／entry_versions 草稿記錄作為 characters.source_entry_id。模板來源與召喚來源會寫入角色資料及版本快照。

### 召喚元件契約

```json
{
  "component_key": "summon_guard",
  "effect_key": "summon",
  "runtime": {
    "effect_type": "summon",
    "effect_key": "summon",
    "source_id": "SPELL-XXX-001",
    "template_entry_id": "已發布 NPC 模板 entry UUID",
    "max_summons": 1,
    "duration_rounds": 3,
    "side": "ally"
  }
}
```

- 模板 UUID 必須與技能規格固定值相同，不接受 AI 或前端臨時替換模板。
- max_summons 必須明確為 1 至 20 的整數；duration_rounds 必須明確為 1 至 1000 的整數；side 必須明確為 ally、enemy 或 neutral。
- 每個 summon effect、component_key、spawn_index 只建立一個實體；重試回傳既有登記結果。
- 建立流程要求已成功施法、不可變技能快照相符、來源規格已核准執行、召喚者在 active encounter 參戰，且呼叫者是該場 GM 或管理員。
- NPC 加入 combat_participants 後沿用既有回合順序與 AP；召喚登記寫入 private.summoned_entities。
- NPC 不應出現在玩家公開角色清單；角色公開資料同步觸發器已排除 is_npc=true 的角色。

### 目前實作邊界

已部署 `private.ir_create_summoned_npc_from_template(...)`，負責驗證模板、建立獨立 NPC character、加入遭遇並登記召喚來源。 `summoned_entities.spawn_index` 已建立，供單次召喚多個實體時做冪等識別。

通用 `apply_skill_effect_component` 已新增 summon 分支，並由 `private.ir_apply_summon_component_trusted(...)` 建立召喚效果、按規格數量逐一建立 NPC、寫入召喚登記。召喚效果掛在施法者身上，依 `duration_rounds` 在回合輪替時遞減；效果到期或取消時，既有退場觸發器會將召喚 NPC 從參戰名單停用；召喚 NPC 正式死亡時，登記狀態會獨立標記為 dead，不會與 GM 主動解除召喚的 dismissed 混淆。施法紀錄、技能快照、模板發布狀態、GM 權限、參戰狀態與 spawn_index 冪等性均由資料庫驗證。

**尚未完成：** 目前沒有已發布 NPC 模板、已核准可執行的 summon 技能規格，也沒有 active encounter，因此尚未完成正向召喚 E2E。網站尚未提供 NPC 模板管理介面；需先建立並發布符合 v1 契約的 NPC 模板，再完成一個實際召喚技能規格，才能進行真實戰鬥測試。


### 2026-12-17：公式型瞬間治療支援

- `private.ir_apply_instant_heal_trusted` 已擴充為固定值與公式兩種互斥輸入。
- 公式使用既有伺服器端安全傷害公式解析器，取得施法者八項有效屬性並由伺服器 RNG 擲骰；結果先驗證範圍，再以 nearest-half-up 四捨五入。
- 保留 exact spec snapshot、獨立核准、成功施法、GM 權限、目標存活、HP 上限與每施法／目標／元件冪等檢查。
- rollback-free parser smoke tests passed for INT + dice formula and malicious/unsupported expression rejection; private function remains unavailable to anon/authenticated direct EXECUTE.
- No live spell or character data was changed by these tests. A signed-in positive heal E2E remains blocked until a healing spec is completed and independently approved.
