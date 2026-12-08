# AI GM 指令解析與戰鬥執行 v1

## 目標與邊界

本文件定義 AI GM 取得即時遊戲資料、解析玩家自然語言指令、產生結構化動作，以及由伺服器安全執行的介面。

**重要現況：** Supabase 資料庫已提供上下文查詢與動作執行 RPC，但GM Relay 已連接 GM 主機的本地模型，且每次玩家傳訊前會以該請求者的 Supabase JWT 讀取最新有效戰鬥上下文，再將上下文作為本輪 system message 注入模型。自然語言解析與結構化動作提案已由模型負責；玩家確認後，Relay 會呼叫既有權威執行器。模型本身不能直接執行動作。

## 標準流程

1. 玩家送出自然語言指令。
2. AI 從目前戰鬥、角色與聊天訊息確認發話者及操作角色。
3. Relay 依副本 ID 找出進行中的遭遇；玩家使用自己的已核准角色，GM 優先使用該遭遇中當前回合的 NPC；若沒有 NPC，則可用有效參戰者取得敘事上下文，但 GM AI 不可對玩家角色提出行動，呼叫 `get_ai_combat_context(encounter_id, character_id)` 取得最新資料。
4. 模型只輸出固定 JSON：敘事、最多 5 個動作、是否需要澄清及澄清問題。
5. Relay 驗證 JSON schema、角色當前回合、地圖範圍、已知法術／戰技及有效存活目標；不合規的模型輸出會被拒絕。
6. 前端顯示待確認動作；玩家或 GM 必須明確按下「確認並執行」，也可取消提案。
7. Relay 重新確認遭遇屬於設定中的副本，再以同一使用者 JWT 呼叫 `execute_ai_combat_command(request_id, encounter_id, character_id, actions)`。
8. 資料庫逐項呼叫既有權威戰鬥邏輯，重新驗證角色權限、回合、控制狀態、AP、MP、技能學習狀態、目標及位置；整批成功或回滾。
9. 前端顯示伺服器回傳結果；模型不得把提案描述成已執行。

## 上下文 API

`public.get_ai_combat_context(uuid,uuid)`

回傳內容包括：

- 遭遇 ID、回合、當前行動序號、格距與地圖範圍
- 行動角色：名稱、陣營、是否 NPC、是否輪到行動、AP、HP、MP、八項有效屬性、座標
- 角色已知技能資料、被動能力、目前有效狀態效果
- 所有有效參戰者的名稱、陣營、座標與存活狀態；其他角色的 AP 與狀態效果僅對該場 GM／管理員或角色本人顯示
- 已學且已發布的法術、MP 消耗、固定 AP 成本、技能上下文及自動執行狀態
- 已學且已發布的戰技、適用屬性、熟練度、傷害骰與 AP 成本；以及角色當前已裝備的武器清單
- 動作成本規則及伺服器權威驗證說明

呼叫端必須是角色擁有者、該場 GM 或管理員；玩家不可讀取其他玩家角色或 NPC 的 GM 操作上下文。

## 結構化動作格式

一次提交最多 5 個動作，依陣列順序執行。

### 移動

```json
{ "type": "move", "x": 4, "y": 3 }
```

- x、y 必須為整數。
- 地圖目前範圍 x=0..9、y=0..7。
- AP 由伺服器依實際座標、格距與移動距離重新計算：`max(1, ceil(距離公尺 / 4))`。
- 目的格必須在地圖內且未被其他單位佔用。
- 現有移動規則以起點與終點的歐氏直線距離計算，尚未實作路徑尋路、障礙繞行或中途格碰撞。

### 施放法術

```json
{ "type": "cast_spell", "spell_id": "SPELL-XXX-001" }
```

- 角色必須已學會該法術，法術必須已發布。
- 戰鬥中固定消耗 2 AP；MP 依資料庫已發布法術資料扣除。
- MP 消耗待核對、未設定或非固定的法術會被拒絕自動施放。
- NPC 由該場 GM／管理員操作，玩家角色只能由角色擁有者操作。
- 此動作只建立施法紀錄並扣除 AP／MP；法術效果仍須依現有 GM 審核與技能效果執行流程處理，不代表傷害、控制或其他效果已自動套用。

### 攻擊／戰技

```json
{
  "type": "attack",
  "target_character_id": "目標角色 UUID",
  "attribute": "STR",
  "technique_id": "TECH-XXX-001"
}
```

- `technique_id` 可省略；提供時，資料庫會驗證角色已學會且戰技已發布。
- 攻擊固定消耗 2 AP；武器加值、戰技熟練度與目標防禦由伺服器計算。
- 目前此動作採固定防禦模式；玩家不能透過 AI 指令替目標選擇主動防禦。
- 命中後會自動結算直接傷害：若使用已學且具有效傷害骰的戰技，依戰技資料扣除 MP 並擲骰；若使用普通攻擊且僅裝備一把武器，伺服器自動選擇該武器。裝備多把武器時可指定上下文中的 `weapon_inventory_item_id`。沒有武器或戰技非直接傷害型時，回傳待人工處理原因，不會虛構徒手傷害或其他效果。

## AP／MP 安全規則

- AI 不得傳入或決定 AP 成本；執行器忽略任何模型自填的 AP 欄位。
- 移動成本由伺服器即時計算。
- 攻擊與戰鬥施法各固定 2 AP。
- 每個底層動作都會鎖定並檢查參戰者資料，再扣除資源。
- 連續動作在同一個資料庫交易中執行；任何一步失敗，整批回滾。
- 執行前的上下文只是 AI 的規劃依據；真正執行時必須重新驗證最新 AP／MP、回合、位置、效果與權限。
- `request_id` 對同一使用者具冪等性；同一成功請求再次送出時回傳先前結果，不重複扣除資源。

## AI 系統提示詞核心規則

可供未來 LLM 呼叫層使用：

1. 你是 AI GM，不是資料庫；不可自行捏造角色、技能、法術、AP、MP、座標、命中或傷害結果。
2. 每次規劃戰鬥動作前，先取得最新 `get_ai_combat_context`。
3. 只可使用上下文中存在且已學會的法術／戰技；不得使用未發布、停用或 `auto_executable=false` 的技能元件進行自動效果結算。
4. 若玩家的目標、方向、座標或技能不明確，先詢問，不得猜測。
5. 不得自填 AP 成本；只能規劃動作，成本由伺服器驗證。
6. 一次最多提交 5 個動作；需要更長的行動鏈時，先完成一批、重新取得上下文，再規劃下一批。
7. 只根據 `execute_ai_combat_command` 回傳結果敘述成功或失敗。攻擊命中後若 `damage_resolution` 顯示已結算，才能敘述實際傷害；若標示 `damage_pending`，必須告知尚待處理。施法紀錄建立不代表法術效果已結算。
8. 若整批動作因 AP／MP 不足、回合錯誤、狀態限制或其他驗證失敗，告知玩家整批未執行，重新取得上下文後再規劃。

## 已完成與未完成

### 已完成（資料庫與前端橋接）

- AI 戰鬥上下文讀取 RPC
- 結構化 AI 動作執行 RPC
- 移動、施法、攻擊三種動作路由
- 玩家角色與 GM NPC 權限分流
- 伺服器端 AP／MP／回合／控制效果／技能學習驗證
- 多動作交易式全成或全敗
- request_id 冪等紀錄
- 前端已暴露 `window.irAICombat.getContext(...)`、`window.irAICombat.execute(...)` 與 `createRequestId()`，供未來 AI 對話服務呼叫

### 已完成（Relay 與前端）

- 模型以 JSON mode 輸出固定動作提案格式：`narration`、`actions`、`needs_clarification`、`clarification_question`。
- Relay 嚴格檢查欄位、動作數量、座標範圍、角色回合、已知法術／戰技及有效存活目標。
- 前端將提案與敘事分開呈現；動作尚未執行前，使用者必須明確確認。
- 使用者可取消提案；執行失敗時提案保留，供檢查後重試或取消。
- `/v1/actions/execute` 只接受有效登入與個別 Relay Session；驗證遭遇屬於 Relay 設定的副本，再使用呼叫者 JWT 呼叫既有 `execute_ai_combat_command`。
- 執行端不依賴舊上下文判定成功；資料庫重新驗證最新權限、回合、AP／MP、控制狀態與動作規則。
- 使用相同 `request_id` 重試時，資料庫冪等紀錄避免重複扣除資源。

### 尚未完成

- 模型輸出格式失敗時的自動修復／重試策略。
- 法術施放後的效果自動分派、範圍目標展開與傷害／控制結算。
- 施法後的效果自動分派、範圍目標展開與傷害／控制結算；目前施法只建立施法紀錄並扣除 AP／MP。
- 完整有效戰鬥端到端測試（目前沒有 active encounter）。

因此，目前已完成「共用模型推論＋即時權限化戰鬥上下文＋結構化動作提案＋玩家確認＋權威資料庫執行」。AI 不能略過確認，也不能略過伺服器規則。


## 測試紀錄（2026-12-03）

以下測試使用交易內的臨時戰鬥資料，結束時全部 rollback，沒有留下測試遭遇或角色資源變更：

- **移動成功：** 從 (1,1) 移動至 (2,1)，距離 1 公尺，伺服器扣除 1 AP，剩餘 2 AP。
- **冪等性：** 使用相同 request_id 再送一次相同指令，回傳 already_executed，不會再次移動或扣除 AP。
- **AP 不足整批回滾：** 先提交需要 3 AP 的移動，再提交第二次移動；第二步因 AP 不足失敗後，第一步的位置與 AP 扣除均回滾，角色回到原座標且保留 3 AP。
- **玩家資料隔離：** 玩家可讀取自己角色 AP，但同場其他角色的 AP 與狀態效果會隱藏。
- **權限與函式設定：** anon EXECUTE=false、authenticated EXECUTE=true；公開 RPC 為 SECURITY INVOKER，內部資料存取／執行函式為 SECURITY DEFINER 且固定空 search_path。
- **前端橋接語法：** Node.js syntax check 通過。

目前沒有 active encounter，也沒有任何已學且已發布法術，因此尚未進行真實施法動作的端到端測試。Security Advisor 仍有 8 個 private schema 的 RLS 無 policy INFO（均為刻意不授權前端直接存取的內部資料表）及 1 個 Auth leaked-password protection WARN；沒有因本次 RPC 新增其他 Advisor 發現。


## Relay 上下文整合（2026-12-08）

- 每次 `/v1/chat/completions` 請求完成 Supabase Auth 與個別 Relay Session 驗證後，Relay 使用同一個呼叫者 JWT 查詢該副本的 active encounter。
- 玩家角色由唯一一筆 approved instance membership 的 character_id 決定，不接受玩家自行指定其他角色。
- GM 會優先使用當前回合的有效 NPC 作為上下文 actor；若沒有 NPC，才以其他有效參戰者提供敘事上下文，但 Relay 禁止 GM AI 對玩家角色提出動作。
- Relay 透過 `public.get_ai_combat_context` 取得上下文。該 RPC 仍執行既有角色擁有者／GM／參戰者驗證，且依呼叫者權限遮蔽其他玩家 AP 與效果資訊。
- 最新上下文只以本輪 system message 注入，不寫入共用聊天歷史，避免模型沿用過期 HP／MP／位置／回合資料。
- 沒有 active encounter、沒有可用 actor 或存在多場 active encounters 時，不會假裝已讀取戰鬥資料；模型會收到明確的「無可用上下文」說明。
- Relay response includes `ir_context_status` so the room UI can show whether live combat context was loaded.
- Relay 已整合結構化動作提案與使用者確認執行；目前攻擊命中可自動結算直接武器／戰技傷害，法術效果仍未自動套用。
- 測試使用 mock Supabase REST responses 覆蓋玩家角色、GM NPC、無 active encounter 三條路徑；目前資料庫沒有 active encounter，因此沒有真實遭遇 E2E。


## Structured action proposals and confirmed execution（2026-12-08）

Model response must be a single JSON object, with no Markdown fences:

```json
{
  "narration": "Traditional Chinese narration",
  "actions": [],
  "needs_clarification": false,
  "clarification_question": null
}
```

Allowed action objects are only:
- `{"type":"move","x":4,"y":3}`
- `{"type":"cast_spell","spell_id":"SPELL-XXX-001"}`
- `{"type":"attack","target_character_id":"UUID","attribute":"STR","technique_id":"TECH-XXX-001"}` (`technique_id` optional; direct-damage techniques only)
- `{"type":"attack","target_character_id":"UUID","attribute":"STR","weapon_inventory_item_id":"inventory-item-UUID"}` (optional when choosing among multiple equipped weapons)

The Relay requests JSON mode and rejects extra/missing top-level keys, unknown action fields/types, out-of-bounds coordinates, unlearned spells/techniques, unknown or dead targets, non-active-turn/dead actors, GM proposals for player characters, player proposals for NPCs, and actions when no valid combat context exists. One proposal contains at most five actions.

The proposal is never auto-executed. The room UI renders the actions and requires an explicit user click. Cancellation simply discards the pending proposal. On confirmation, the browser sends the proposal to `POST /v1/actions/execute`; the Relay checks that the encounter belongs to its configured instance and calls the existing database executor with the caller's JWT. The database is the final authority and performs its existing atomic/idempotent execution checks.

The UI retains the same request UUID when retrying a failed/uncertain confirmation request, so a lost response does not cause duplicate execution. If the encounter has changed or the actor is no longer authorized, the database rejects the action. The Relay's encounter scoping query intentionally does not require the encounter to remain active before an idempotent retry; the database executor checks active status for new commands and returns prior results for completed request IDs.

The database executor now automatically resolves successful direct-damage attacks using the selected learned technique or the equipped weapon snapshot. Weapon damage uses the existing server dice roller; technique damage uses its existing server dice and MP-cost resolver. Both reuse the established armor, resistance, shield, HP/death and damage-event pipeline. If no weapon is equipped, multiple weapons are equipped without a selected ID, or a non-damage technique is attempted, the response marks damage as pending instead of inventing a rule. Spell actions still create cast logs and deduct AP/MP only; spell effect application, target expansion and control/damage effects remain a separate unfinished stage.


## Structured action proposal tests（2026-12-08）

The Relay validator was exercised with mocked context data:

- Accepted move, cast-spell, attack, and mixed action batches.
- Rejected unknown spell IDs, out-of-bounds movement, dead/unknown targets, inactive-turn actors, absent combat context, clarification plans containing actions, GM proposals for player characters, and player proposals for NPCs.
- Mocked execution-route checks accepted a player-owned PC and GM-controlled NPC, rejected GM control of a PC through the AI route, rejected NPC actions from player sessions, and rejected encounters outside the configured Relay instance.
- The execution route forwards the caller JWT, original request UUID, encounter, actor, and action array to `execute_ai_combat_command`; it does not write game tables directly.
- Frontend and Relay syntax checks passed.

These are isolated parser/mock tests, not live local-model, browser, tunnel, or active-encounter end-to-end tests. The database currently has no active encounter, so no real action was executed in this stage.


## Automatic direct attack damage（2026-12-08）

The AI combat context now includes the actor's equipped, published weapons (inventory item ID, item ID, name, category and damage dice). The model may include `weapon_inventory_item_id` when choosing among multiple equipped weapons. The Relay validates this ID against the current actor context. A weapon ID cannot be combined with a technique ID.

After the authoritative attack roll reports a hit:
- A learned published direct-damage technique uses `private.resolve_combat_technique_damage`, including its server dice, fixed bonus and MP cost.
- A normal attack with exactly one equipped weapon automatically uses that weapon's inventory snapshot and `private.resolve_combat_weapon_damage`.
- When multiple weapons are equipped, the selected inventory item ID must match the attack-time snapshot.
- Unarmed attacks without a configured damage rule and non-damage techniques are marked `damage_pending`; no default formula or effect is invented.
- Misses and player-vs-player attacks awaiting a defender reaction do not apply damage.

The existing damage functions remain GM/admin-only for direct client calls. A narrow transaction-local flag is set only inside `private.ir_execute_ai_combat_command`; the damage functions permit the authenticated owner of the attack actor only when that flag is active and the log is an attack. The flag is restored before the executor returns. The AI executor is private SECURITY DEFINER with authenticated execution only through its existing public SECURITY INVOKER wrapper.

The trusted damage pipeline remains unchanged: server-side dice, equipment armor, damage mitigation, oldest-first shield absorption, HP update, CON death threshold, damage event and retest. The attack and damage are part of the same transaction and request ID, so a failed later action rolls the entire batch back.

Verification: database definitions and ACLs were inspected after deployment; private executor remains inaccessible to anon, public wrappers retain their prior permissions, and only the executor sets the transaction-local flag. Relay/frontend syntax and mocked parser tests passed. No active encounter exists, so live attack damage E2E remains untested.


## Post-execution AI narration and spell readiness audit（2026-12-08）

After the database confirms a user-approved action batch, the Relay now sends the authoritative result back to the same local model using a narration-only system instruction. This second model call may only return `{"narration":"..."}`; it cannot propose or execute another action. The instruction requires the model to distinguish hit/miss, applied damage, pending damage and cast-log-only results. If the narration model call fails or returns invalid JSON, the action remains committed and the API returns the result with `narration_status="unavailable"`; it never rolls back or repeats an already completed action. A cached narration is reused for an idempotent retry while the Relay process remains running.

The room UI appends the AI GM's post-execution narration and the authoritative structured result to its local transcript.

Database readiness audit: 95 spell effect specs currently exist; **0** meet all three auto-execution requirements (`implementation_status='implemented'`, `execution_allowed=true`, and an empty `missing_fields` array). Therefore, spell casting still only creates the cast/action logs and deducts AP/MP. No spell effect is automatically applied by the AI Relay. This is intentional fail-closed behavior, not a missing bypass.
