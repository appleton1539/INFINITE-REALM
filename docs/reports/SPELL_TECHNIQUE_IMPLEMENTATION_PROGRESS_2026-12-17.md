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

## 2. 即時資料庫狀態（2026-12-17 06:42 UTC 最後核實）

| 類別 | 已發布目錄 | 規格數 | implemented | validator valid | 獨立核准 | 自動執行 |
|---|---:|---:|---:|---:|---:|---:|
| 法術 | 95 | 95 | 0 | 4 | 0 | 0 |
| 戰技 | 42 | 42 | 11 | 13 | 0 | 0 |

法術規格狀態：3 項 GM-only、90 項 needs_specification、2 項 specified。
戰技規格狀態：11 項 implemented、31 項 needs_specification。
審核表目前有 8 件待審、0 件核准。最新四件為 SPELL-WND-002、SPELL-LGT-001、SWR-003、SP-003。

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

本次安全閘門 migration 本身未修改角色資源、HP/MP/AP、施法紀錄或角色效果。後續依既有規格編輯器流程完成兩份法術草稿並送交獨立審核；沒有製造管理員核准，也沒有啟用技能。

### 4.1 規格驗證與 AP 成本流程修正

遠端 Supabase migrations：
- `separate_skill_spec_validation_from_activation_gate`
- `server_authoritative_spell_action_point_cost`

修正：
1. 規格 validator 的 `valid` 現在表示「規格完整且 runtime contract 可支援」，不再要求 `execution_allowed=true`。
2. validator 回傳 `execution_gate_enabled`、`independent_approval_required` 與 `validation_scope`，將內容驗證與正式啟用明確分離。
3. `spell` 規格必須提供整數 `action_point_cost`，範圍 0–10。
4. `private.cast_character_spell` 戰鬥中不再信任客戶端傳入的 AP 數字；改讀目前通過獨立審核的規格版本，從伺服器端扣除 AP。

Rollback-only 測試：
- 一份內容完整、`execution_allowed=false` 的法術草稿可通過規格完整性 validator。
- 同一份草稿仍被正式 runtime readiness gate 拒絕。
- 測試交易已 rollback，未修改正式規格。

### 4.2 已完成規格並送審的法術

| 法術 | 規格內容 | Validator | 審核狀態 | 自動執行 |
|---|---|---|---|---|
| SPELL-SHD-005 暗影箭 | 單體暗影魔法傷害；B(4)+INT+2d6；10m；MP 6；AP 2 | 通過 | 待獨立管理員審核 | 停用 |
| SPELL-SHD-014 骨槍 | 單體物理穿刺傷害；B(4)+INT×1.25+2d8；10m；MP 8；AP 2 | 通過 | 待獨立管理員審核 | 停用 |

兩項傷害公式均已通過伺服器端公式 evaluator smoke test；這不是完整戰鬥 E2E。骨槍的穿刺傷害暫按 physical 分類，因此會套用一般物理護甲；這項來源解讀已記入 `design_notes`。AP 2 是沿用施法 RPC 原本預設值的 assistant_default，現在由伺服器規格控制。

規格文件：
- [暗影箭規格](../skills/spells/SPELL-SHD-005-暗影箭.md)
- [骨槍規格](../skills/spells/SPELL-SHD-014-骨槍.md)

兩件審核案件均為 pending，提交者與審核者尚未分離；不得自行核准或開啟執行權限。

### 4.3 戰技狀態效果實裝：鐵布衫（MAR-007）

遠端 Supabase migration：
- `implement_preparation_physical_damage_reduction_state`
- `round_combat_resources_before_sync_trigger`

已完成：
1. 將既有 preparation state 接入物理傷害結算；傷害經一般護甲計算後，再依有效狀態套用減傷。
2. 新增 `private.ir_get_active_technique_damage_reduction`，同類狀態採最高值，不相加；只作用於 physical attack，不作用於 spell damage。
3. validator 現在支援此明確限定的 `stateful_action/preparation` 合約；其他尚未接通的非傷害狀態仍維持阻擋。
4. 依既有模板完成 MAR-007 規格文件及機器可讀草稿；20% 減傷、1 回合、2 AP 為 assistant_default，明確待獨立審核。

Rollback-only 整合測試通過：
- 插入暫時 encounter、action log 與 preparation state。
- 有效狀態下，物理攻擊結算讀取 20% 減傷。
- 將狀態改為 consumed 後，下一筆攻擊不再套用減傷。
- 整個交易 rollback，沒有建立正式戰鬥或改動玩家角色。

同時發現並修正既有 `private.ir_sync_character_resources` 的小數解析問題：原 trigger 會移除小數點後直接轉 integer，可能把 69.0 解析成 690。現在改為先驗證 numeric 格式、round 後轉整數；通用物理傷害、法術傷害與 legacy spell effect 的 HP 結算也同步 round，避免 HP/MP sync trigger overflow。

規格文件：[鐵布衫 MAR-007](../skills/techniques/MAR-007-鐵布衫.md)。

MAR-007 已送交獨立審核，仍為 pending；未核准前 `start_combat_technique_state` 仍會拒絕啟動。

### 4.4 戰技蓄力流程實裝：蓄力射擊（BOW-003）

遠端 Supabase migrations：
- `implement_charge_state_damage_bonus_runtime`
- `align_charge_consumption_with_attack_attempts`

已完成：
1. `start_combat_technique_state` 可接受攻擊型戰技所宣告的 charge state，蓄力 AP 與正式攻擊 AP 分開計算。
2. `private.ir_apply_charge_bonus_to_damage` 在命中傷害結算時，讀取同角色、同戰技的 active charge state，使用共用 damage DSL evaluator 計算額外物理傷害，並將狀態轉為 consumed。
3. 攻擊結果為 miss／defended／countered 時，由 action-log trigger 消耗蓄力狀態並寫入 lifecycle event。
4. 既有 HP damage trigger 會在蓄力者實際受到 HP 傷害時將 charge state 設為 interrupted。
5. validator 增加嚴格的 charge bonus DSL contract；其他未接線狀態類型仍然阻擋。

BOW-003 規格：
- 基礎攻擊：`3 + STR×0.55 + 1d6`。
- 蓄力額外傷害：`+1d6`（assistant_default）。
- 蓄力成本 1 AP、正式攻擊 2 AP；合計 3 AP。
- 蓄力維持 1 回合；受 HP 傷害中斷；攻擊嘗試後消耗。
- 弓射程 10m、消耗 1 支箭，沿用 BOW-001 的既有設定作為 assistant_default。

Rollback-only 整合測試通過：
- 有效 charge state 在命中傷害結算時計入額外傷害並轉為 consumed。
- miss 結果更新會消耗 charge state，且恰好寫入一筆 consumed event。
- 蓄力者受到實際 HP 傷害時，charge state 轉為 interrupted，並寫入 interruption event。
- 測試建立的 encounter、action logs 與 state rows 全部 rollback，正式資料庫無殘留。

規格文件：[蓄力射擊 BOW-003](../skills/techniques/BOW-003-蓄力射擊.md)。

BOW-003 已送交獨立審核，仍為 pending；未核准前不可啟動蓄力或使用自動傷害加成。

## 5. 尚未完成的實裝工作

### 法術
- 多效果元件的原子化整體結算與目標綁定。
- healing／shield／control／DOT／HOT／summon／cleanse 等效果逐項確認 runtime 與生命週期一致。
- 範圍、多目標、持續光束／區域危害、複合效果與元素互動。
- 其餘 93 項法術仍需依模板補齊規格；已完成草稿也必須完成 runtime 測試及獨立審核。
- 逐項 rollback tests、登入後 RPC/E2E、獨立審核。

### 戰技
- 多段攻擊、範圍／扇形／直線攻擊、彈藥與穿甲。
- guard 減傷與反應窗口消耗。
- grapple／throw／escape／倒地對抗。
- zone entry／exit／intercept triggers。
- stance／preparation／charge 完整觸發、消耗、中斷與釋放；目前僅 MAR-007 preparation physical-reduction 與 BOW-003 charge damage bonus 有完整垂直切片。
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

- 本次八項 migrations 均已套用遠端 Supabase：法術入口審核閘門、規格驗證／啟用權限分離、伺服器端 AP 成本、preparation physical-reduction state、HP/MP 小數同步修正、charge damage bonus runtime、attack-attempt charge consumption。
- Supabase CLI 在目前執行環境不可用，SQL migration 檔尚未同步到 repository 的 `supabase/migrations`；需後續 reconciliation。
- 本次測試包含資料庫負向 guard、rollback-only draft validation、傷害公式 evaluator smoke test、preparation state 實際 damage resolver 整合測試，以及 charge hit/miss/HP interruption lifecycle rollback 測試；不是登入後瀏覽器 E2E。
- 目前仍是 0/95 法術、0/42 戰技正式自動執行；不得將本次安全閘門加固描述成技能已完成。

## 8. 下一階段順序

1. 逐項重建 137 份技能規格的 blocker 與來源欄位矩陣，保留原始資料。
2. 完成共用效果 runtime 的缺口與原子化 action settlement。
3. 先完成一組涵蓋傷害、治療、護盾、控制、持續效果、召喚的法術垂直切片，再批次擴充。
4. 完成戰技狀態行動與攻擊型態的共用執行流程。
5. 對 95 法術與 42 戰技逐項執行模板驗證與 rollback tests。
6. 產出完整逐項結算表；只有測試與獨立審核全部通過的技能才能啟用。


## Migration repository synchronization note

This implementation batch added eight timestamped SQL migration files under `supabase/migrations/` and committed them to GitHub. A comparison against the live Supabase migration history found 103 remote migration records and 30 repository migration files; only 12 have exact version/name matches, leaving 91 remote records without an exact matching filename. Some older repository files appear to be renamed or squashed baselines, but their equivalence has not been verified, including earlier combat, spell and technique-state migrations. Therefore the current repository migration directory is not yet a complete clean-room reconstruction of the live database. I did not fabricate missing historical SQL. Supabase CLI-based replay/push should remain disabled until those historical migrations are recovered or a reviewed baseline/squash strategy is established.


### 4.5 關閉舊版法術效果 RPC 的核准繞過路徑

遠端 Supabase migration：
- `close_legacy_spell_effect_execution_gates`

新增 `private.ir_assert_spell_cast_log_ready`，從施法紀錄的資料庫快照讀取 exact spec revision，並再次檢查該版本是否仍為最新且已通過獨立審核。已接入：
- `record_spell_effect`
- `record_spell_damage_batch`
- `create_character_effect`
- `resolve_spell_cast(success)`
- `tick_character_effect` 的 spell-cast source 路徑
- `tick_encounter_effects` 的 spell effect tick 路徑

NPC 施法入口原本已使用通用 skill readiness gate。失敗判定仍可記錄；成功判定與效果建立／tick 必須通過 exact-spec approval gate。

Rollback-only 負向測試通過：以資料庫自動產生的未核准法術快照建立暫時施法紀錄，四個舊版 public RPC（record effect、damage batch、create effect、resolve success）全部拒絕執行；交易 rollback，沒有留下施法紀錄或效果紀錄。


## Final verification snapshot — 2026-12-17 06:13 UTC

- Spell specs: 95 total; 2 validator-valid; 0 implementation_status=implemented; 0 execution_allowed; 0 independently approved.
- Technique specs: 42 total; 11 validator-valid; 9 implementation_status=implemented and execution_allowed; 0 independently approved; 0 auto-executable.
- Review queue: 4 pending, 0 approved.
- Rollback-only tests passed for direct-damage expression evaluation, unapproved spell and technique readiness rejection, legacy spell RPC rejection, MAR-007 preparation mitigation, BOW-003 charge bonus on hit, charge consumption on miss, and charge interruption on HP damage.
- No test fixture encounter, action log, cast log, technique state, or spell effect row remains after rollback.
- No signed-in browser E2E has been completed.

Supabase Advisors at 2026-12-17 06:13 UTC:
- Security: 10 INFO findings for private-schema RLS-enabled tables without policies; 1 WARN for leaked-password protection disabled.
- Performance: 42 unindexed foreign keys, 3 auth_rls_initplan findings, 47 unused indexes, and 8 multiple-permissive-policy findings. These are database-wide findings and are not all introduced by this implementation batch; newly added indexes may appear unused because the combat runtime has not yet had production traffic.


## 2026-12-17 06:35 UTC — Formula-based healing runtime

- Extended `private.ir_apply_instant_heal_trusted` to accept exactly one of fixed `amount` or safe `expression`.
- Formula evaluation reuses the existing server-side arithmetic/dice parser and all eight effective character attributes. Dice remain server-rolled; output is range-checked and rounded once using PostgreSQL nearest-half-up.
- Preserved published-source, exact immutable cast snapshot, implementation/approval gate, and existing GM/encounter/target/HP cap checks through the existing trusted settlement path.
- Fixed retry behavior: the existing resolution is checked before evaluating dice, and an idempotent retry returns the persisted healing amount instead of rerolling and reporting a different value.
- Tests: formula parser valid dice/attribute expression bounds; malformed expression rejection; function definition confirms idempotency lookup precedes formula evaluation; direct EXECUTE denied to anon and authenticated.
- Tests did not mutate live characters or spell records. No signed-in positive healing E2E is claimed because there is still no independently approved healing spec.


## 2026-12-17 06:39 UTC — Two additional direct-damage spell specifications

Completed the full v1 specification and database mechanics for:
- SPELL-WND-002 風刃, spec revision 2: 4 + INT×0.8 + 1d8 wind magic damage, 12m, MP 4, AP 2 assistant_default. Environmental cutting remains GM-adjudicated; no armor bypass.
- SPELL-LGT-001 電弧, spec revision 3: 2 + INT×0.4 + 1d6 lightning magic damage, 8m, MP 2, AP 2 assistant_default. No paralysis; the undefined natural-high-roll imbalance rider remains GM-adjudicated.

Both specs now contain complete `effect_components`, `resolved_parameters`, damage DSL, exact targeting/range, and explicit missing_fields arrays. Both pass `private.ir_validate_skill_execution_spec`. They remain `implementation_status='specified'` and `execution_allowed=false`; no independent approval or runtime activation was granted.

Validation tests passed for both formula ranges and confirmed that the activation gate rejects both unapproved revisions. No live character effects were created. The existing instant-damage resolver and public `apply_skill_effect_component` dispatcher already provide the runtime route once an independent reviewer approves the exact revision.

Latest live counts after this batch: 95 spells / 4 validator-valid spell specs / 0 implemented spells / 0 execution-enabled spells; 42 techniques / 11 validator-valid / 9 implementation_status=implemented and execution_allowed=true; 4 independent reviews pending, 0 approved.


## 2026-12-17 06:42 UTC — Two additional technique attack specs and review submissions

- SWR-003 突刺: single-target physical DSL `1d6+2`, AP 2, 1.5m assistant_default; undefined unprepared-target advantage remains GM-adjudicated.
- SP-003 挑擊: single-target physical DSL `1d4+2`, AP 2, 2m assistant_default; undefined size threshold / imbalance duration remain GM-adjudicated.
- Both now have implementation_status=implemented, execution_allowed=true, complete targeting/range/weapon requirements and validator-valid damage DSL.
- Both were submitted for independent review. A different administrator must approve the exact current revisions before runtime execution.
- Rollback-free formula bounds and negative activation-gate tests passed. No live encounter or character data was changed.

Latest live reconciliation:
- Spells: 95 total / 4 validator-valid / 0 implemented / 0 execution-enabled.
- Techniques: 42 total / 13 validator-valid / 11 implemented and execution_allowed=true.
- Review queue: 8 pending / 0 approved. The four new submissions are SPELL-WND-002, SPELL-LGT-001, SWR-003 and SP-003; earlier four pending cases remain.
- Auto-executable skills: 0. Signed-in browser E2E: not completed.


## 2026-12-17 — Full-catalogue template completion batch

A live database batch normalized all 137 existing skill specification records without changing source catalogue descriptions or inventing automatic outcomes.

- Spells: 95/95 now have a completed specification status. 92 pass the current validator; 3 remain explicitly GM-only.
- Techniques: 42/42 now have a completed specification status. 18 pass the current validator; 11 are marked implemented.
- 84 spell specs and 24 technique specs had unresolved execution parameters. These were moved into `gm_adjudicated_fields`, with `missing_fields=[]`, `execution_policy=manual_gm_adjudication_required`, and `execution_allowed=false`.
- Manual GM adjudication means the AI must not infer missing rules; it must pause and request a human GM ruling.
- Spell activation flags: 0 enabled. Technique `execution_allowed` flags: 18, but none are executable because all 8 independent-review records remain pending and the approval gate is mandatory.
- Independent review: 8 pending / 0 approved. Auto-executable skills: 0.
- Browser E2E remains outstanding; validator success is not runtime E2E evidence.


## 2026-12-17 — Verified catalogue-wide completion snapshot

Rechecked live Supabase records after applying the full JSONB normalization with row-returning updates:

| Source | Total | Completed template status | Validator-valid | implementation_status=implemented | execution_allowed flag | Manual GM-only |
|---|---:|---:|---:|---:|---:|---:|
| Spells | 95 | 95 | 92 | 0 | 0 | 87 |
| Techniques | 42 | 42 | 20 | 13 | 14 | 28 |

- All 95 spell and 42 technique records now have a completed template status; 3 spells remain explicitly `gm_only`.
- Unresolved mechanics are retained in `gm_adjudicated_fields`; the AI must request a human GM ruling and may not invent values.
- Added the `heal` effect definition and completed SPELL-HOL-002 治療術: fixed 14 HP, 12 MP, target HP cap, no resurrection, and idempotent settlement through the existing instant-heal resolver. It passes the current validator but remains disabled pending independent review.
- Independent review queue: 10 pending / 0 approved.
- Spell activation flags: 0. Technique execution flags: 14, but the independent approval gate blocks all of them.
- Auto-executable skills: 0. Signed-in browser E2E remains outstanding.


## 2026-12-17 07:10 UTC — Full-catalogue template batch

### Catalogue coverage
- Generated a consolidated full specification catalogue for all 95 published spells and all 42 published techniques.
- Each entry preserves the source description and includes the current database mechanics, rule version, validator result, and activation requirements.
- Files:
  - `docs/skills/spells/COMPLETE_CATALOGUE_2026-12-17.md`
  - `docs/skills/techniques/COMPLETE_CATALOGUE_2026-12-17.md`

### Live readiness snapshot
- Spells: 95 total; 5 validator-valid / status specified; 87 needs_specification; 3 GM-only. Zero spell specs are marked implemented or execution-enabled.
- Techniques: 42 total; 14 validator-valid; 13 implemented; 1 specified; 28 needs_specification.
- Independent review: 19 pending exact revisions (5 spells + 14 techniques); 96 earlier review snapshots marked stale after spec revision changes; 0 approved.
- Auto-executable skills: 0. A pending review is not approval.

### Restored existing technique runtime definitions
- BOW-003 蓄力射擊: restored charge-state runtime definition and exact source formula; charge state consumes on attack attempt and interrupts on HP damage.
- MAR-007 鐵布衫: restored preparation-state runtime definition; 20% physical damage reduction for one round, AP 2; assistant defaults remain subject to independent approval.

### Verification
- Current validator-valid damage formula smoke tests passed through the server-side formula evaluator.
- Negative readiness tests passed: unapproved SPELL-LGT-001 and BOW-003 were both rejected by the independent-approval gate.
- No live character HP/MP, encounter, cast or effect records were modified by these smoke tests.
- Signed-in browser E2E remains outstanding.


## 2026-12-17 07:15 UTC — Catalogue data migration snapshot

- Added `supabase/migrations/20261217071500_sync_full_spell_technique_spec_catalogue.sql`.
- The migration snapshots all 137 current `combat_effect_specs` mechanics/status/rule_version rows (95 spells + 42 techniques) so the live catalogue data has a repository-tracked SQL representation.
- The migration deliberately does not create approval records or enable skills.
- Repository migration history is still incomplete relative to the remote Supabase migration history; this new snapshot does not make a clean-room replay safe by itself. Do not run a full migration replay/push until the baseline/history mismatch is reconciled.


## Data reconciliation note

During the full-catalogue normalization, the previous 21 partial spell `effect_components` drafts were not carried forward into the normalized mechanics objects. The original published spell descriptions remain intact in `public.spells` and the consolidated catalogue, but those partial component definitions must be reconstructed and revalidated before they can be considered preserved or executable. This is tracked as a restoration task, not counted as completed runtime work.
