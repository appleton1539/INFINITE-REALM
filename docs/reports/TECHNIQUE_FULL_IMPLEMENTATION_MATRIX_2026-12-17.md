# INFINITE REALM — 42 項戰技完整實裝矩陣

更新日期：2026-12-17  
範圍：資料庫已發布的 42 項戰技。  
原則：本文件將「技能原始描述」、「AI/開發補充的執行預設」、「runtime 已支援」、「規格已驗證」與「獨立核准可執行」分開，不以單一 implemented 標籤混為一談。

## 實裝完成定義

每項戰技必須同時具備：
1. 來源規則：傷害、命中方式、射程、目標條件、AP/MP、武器／彈藥需求、準備或反應條件。
2. 可執行規格：版本化 DSL，所有數值、觸發點、目標選取及效果期限明確。
3. Server runtime：只讀攻擊時快照；伺服器驗證角色、武器、資源、目標、距離、視線、狀態與行動紀錄；交易內完成扣費、結算與記錄。
4. 效果生命週期：套用、刷新、堆疊、抵抗、解除、到期、死亡清理與副本結束清理。
5. 冪等：相同 action log 重送不可重複扣資源、傷害或效果。
6. 測試：正常、邊界、失敗、併發／重送、rollback fixture；登入後 RPC/E2E。
7. 獨立管理員審核目前規格版本。

## 現有 runtime 能力與限制

- 已有單一目標 direct physical on-hit damage DSL v1。
- 已有 movement_restriction、defense_break 的 technique-origin effect executor。
- 已新增 modify_attribute buff/debuff runtime；只支援明確列出的八項屬性修正。
- 已接通 MAR-007 preparation physical-damage reduction 狀態與 damage resolver。
- 已接通 BOW-003 charge damage bonus；命中時加成並消耗，miss／defended／countered 時消耗，實際 HP damage 會中斷蓄力。
- 法術系統已有控制、護盾、持續效果、移除狀態、召喚等部分基礎執行器，但不能直接視為戰技來源已接通；必須建立 combat_action_logs 專用安全 adapter。
- 現有戰技 resolver 不等於所有攻擊型態的完整處理器；多段、範圍、反應、架勢、蓄力、擒抱、摔投、迎擊與防禦反應仍需專用流程。
- 目前 14 項規格 validator-valid；其中 13 項 implementation_status=implemented，另 1 項 specified；獨立審核仍為 0 件，因此正式自動執行 0 項。

## 42 項逐項矩陣

| ID | 戰技 | 原始機制類型 | 目前狀態／待完成 runtime |
|---|---|---|---|
| BOW-001 | 穩定射擊 | 單體遠程傷害、箭矢 | 規格驗證通過；仍需完整武器／彈藥／射程 E2E 與獨立審核 |
| BOW-002 | 快速連射 | 兩段獨立命中、箭矢 | 多段攻擊、每段獨立命中與彈藥扣除 |
| BOW-003 | 蓄力射擊 | 準備／蓄力後單體傷害 | 蓄力 bonus DSL、命中消耗、miss／defended／countered 消耗、HP damage 中斷已接通；規格 validator-valid，待 E2E 與獨立審核 |
| BOW-004 | 牽制箭 | 傷害＋移動限制、箭矢 | 規格驗證通過；需確認移動限制與地圖移動整合及 E2E |
| BOW-005 | 穿甲箭 | 部分護甲穿透、箭矢 | 傷害 mitigation pipeline 的來源限定穿甲修正 |
| BOW-006 | 扇面散射 | 扇形多目標、每目標判定、多箭 | 區域幾何、掩體、目標逐一判定、彈藥原子扣除 |
| BOW-007 | 魔矢狙擊 | 蓄力、MP、穿透增傷 | 準備狀態、MP 支付、打斷、穿透結算 |
| KAT-001 | 拔刀斬 | 姿態條件、單體斬擊 | 武器收刀／拔刀姿態與條件分支 |
| KAT-002 | 回身斬 | 移動／閃避後反擊 | 反應窗口、前置行動關聯、反應 AP |
| KAT-003 | 斷筋斬 | 部位命中、移動弱化 | 命中部位、體型／護甲條件、移動弱化 |
| KAT-004 | 居合架勢 | 準備姿態、下次拔刀優勢 | 架勢狀態、觸發消耗、失效／被打斷 |
| KAT-005 | 月輪斬 | 近身弧形多目標 | 區域選取、每目標命中與傷害 |
| KAT-006 | 破甲居合 | 準備、局部護甲弱化 | 準備狀態、部位防護修正、持續時間 |
| KAT-007 | 影月斷 | MP 強化、近身蓄力 | MP 原子扣除、蓄力、打斷與傷害 |
| MAR-001 | 直拳 | 徒手單體傷害 | 規格驗證通過；需徒手條件與正式 E2E |
| MAR-002 | 低踢 | 傷害＋輕微失衡 | 規格驗證通過；需確認失衡效果執行與回合狀態 |
| MAR-003 | 肘擊 | 貼身單體傷害 | 規格驗證通過；需貼身距離檢查與正式 E2E |
| MAR-004 | 摔投 | 擒抱距離、對抗、倒地 | 擒抱狀態、力量／敏捷對抗、倒地狀態 |
| MAR-005 | 關節制壓 | 持續擒拿、掙脫對抗 | 維持／掙脫回合流程、肢體限制與解除 |
| MAR-006 | 連環拳 | 三段獨立攻擊 | 多段命中、受擊中斷、每段資源與紀錄 |
| MAR-007 | 鐵布衫 | 自身物理減傷 buff | preparation state 已接通物理攻擊 mitigation、最高值疊加與到期；規格 validator-valid，待 E2E 與獨立審核 |
| MAR-008 | 崩山肘 | MP、近身蓄力、高衝擊 | MP 支付、蓄力、打斷、衝擊效果 |
| PSM-001 | 棍擊 | 棍類單體傷害 | 規格驗證通過；需武器距離與正式 E2E |
| PSM-002 | 架棍格擋 | 反應格擋、降低本次物理傷害 | 受擊 reaction window、單次 damage pipeline 修正 |
| PSM-003 | 橫掃棍 | 近身範圍＋失衡 | 多目標選取、逐目標判定與失衡 |
| PSM-004 | 連環棍打 | 兩段獨立攻擊 | 多段命中、受擊中斷、逐段紀錄 |
| PSM-005 | 崩岳重棍 | 雙手武器、重擊／破勢 | 雙手裝備驗證、盾／架勢壓力結算 |
| PSM-006 | 震地棍 | MP、蓄力、近身範圍、失衡 | 區域傷害、MP、蓄力與失衡 |
| SP-001 | 直刺 | 槍類單體刺擊 | 規格驗證通過；需長柄距離與正式 E2E |
| SP-002 | 架槍 | 準備迎擊、反應攻擊 | 迎擊區域、觸發條件、反應 AP |
| SP-003 | 挑擊 | 傷害＋失衡 | 單體物理攻擊 DSL 已接通；體型門檻與失衡狀態未明確，保留 GM 裁定；待獨立審核 |
| SP-004 | 穿陣突刺 | 直線移動後攻擊 | 移動路徑驗證、突進鎖定與碰撞 |
| SP-005 | 掃腿槍 | 近身控制／失衡 | 控制狀態、持續時間與抵抗 |
| SP-006 | 封鎖戰線 | 維持姿態、區域接近限制 | 區域威脅／進入觸發、反應判定與解除 |
| SP-007 | 雷鳴貫穿 | MP、直線蓄力、高傷害 | 蓄力、MP、直線路徑、打斷與穿透 |
| SWR-001 | 斜斬 | 單體物理傷害 | 規格驗證通過；需武器條件與正式 E2E |
| SWR-002 | 格擋反擊 | 格擋成功後反應攻擊 | 格擋結果關聯、反應窗口與反擊攻擊 |
| SWR-003 | 突刺 | 直線近戰、未防備加成 | 單體物理攻擊 DSL 已接通；未防備加成條件未定義，保留 GM 裁定；待獨立審核 |
| SWR-004 | 破勢斬 | 傷害＋防禦效率弱化 | 規格驗證通過；需防禦計算整合及正式 E2E |
| SWR-005 | 連環劍擊 | 兩段獨立攻擊 | 多段命中與每段獨立防禦判定 |
| SWR-006 | 旋身斬 | 周圍多目標傷害 | 範圍幾何、逐目標命中與傷害 |
| SWR-007 | 流光斷空 | MP、蓄勢、強化斬擊 | MP、蓄勢、打斷與強化傷害 |

## 實裝順序

1. 共用基礎：行動上下文、武器／彈藥、射程／距離、資源原子扣除、攻擊快照與冪等。
2. 效果基礎：自身／目標效果、屬性修正、移動限制、失衡、護甲穿透、減傷、控制與期限。
3. 攻擊型態：多段、範圍、扇形、直線突進、蓄力與姿態。
4. 反應型態：格擋、反擊、迎擊、架勢觸發。
5. 控制型態：擒抱、摔投、掙脫、倒地與肢體限制。
6. 逐項產生 spec、執行 rollback tests、登入後 E2E、獨立審核。

## 數值來源政策

- 原始 techniques 欄位及 effect_description 是第一依據。
- 缺少 AP、射程、持續時間、命中修正、區域大小、減傷值等數值時，須在規格中標註 `assistant_default`，並在審核畫面顯示來源。
- 本次矩陣不自行替 33 項未完成技能寫入猜測數值。
- 獨立核准必須由不同於提交者的管理員完成，不可由開發流程自動製造審核紀錄。


## 2026-12-17 runtime audit addendum

A direct function-definition audit found and fixed a source-attribution defect in the technique effect dispatcher: the refresh path used encounter `instance_id`, but the INSERT path had incorrectly written the action-log UUID into `source_instance_id`. Remote migration was applied and verified; both paths now use `combat_encounters.instance_id`. This does not change any skill spec or approval state.

The live catalog descriptions also confirm that non-damage workflows are not edge cases: KAT-004 is a stance, PSM-002 is a reaction guard, SP-002 is an intercept stance, SP-006 is zone denial, MAR-004/005 are throw/grapple workflows, and MAR-007 is a self-target physical mitigation buff. The current effect dispatcher is explicitly attack-hit/target-oriented and therefore cannot execute these correctly yet. They require a distinct authenticated non-damage action context and typed action state, not an artificial hit log.


## 2026-12-17 — Non-damage state-action runtime foundation

Remote Supabase migrations added a dedicated private state ledger and authenticated RPC entry points for non-damage technique actions.

- Added `private.combat_technique_states` with typed states: stance, charge, guard, grapple, zone_control, preparation; statuses: active, consumed, interrupted, expired, released.
- Added `private.combat_technique_state_events` as an append-only transition ledger.
- Added authenticated `public.start_combat_technique_state` and `public.transition_combat_technique_state`; private SECURITY DEFINER executors are not directly executable by anon/authenticated.
- Start action validates current turn, active participant, character ownership, learned technique, latest technique spec, independent approved review, validator report, explicit action_mode/state_kind, AP cost and duration. Costs are read from approved spec and technique catalog, never from client input. AP and MP are deducted atomically with the action log and state snapshot.
- Request UUID is idempotent and bound to the original encounter/actor/technique/state kind; reuse for another action is rejected.
- `advance_combat_turn` now expires active technique states at their declared round and records expiry events.
- Added indexes for all newly introduced foreign keys after Performance Advisor flagged them.

Verification: table/function definitions exist; authenticated can execute only public wrappers; anon cannot execute; authenticated cannot execute private internals; unauthenticated private calls reject. All test encounter/action/state fixtures were transaction-scoped and rolled back; no persistent state/event fixture rows remain. Security Advisor continues to report existing private-schema RLS INFO findings and the leaked-password WARN. Performance Advisor still reports database-wide unindexed FK, auth_rls_initplan, unused-index and multiple-permissive-policy findings; these are not all attributable to the new state runtime.

Limitations: this is the generic state-action ledger plus two concrete state-action integrations, not complete gameplay integration for all states. Charge interruption on HP damage, charge damage bonus and MAR-007 physical mitigation are wired and rollback-tested. Reaction-window consumption for PSM-002, grapple contests/escape, zone entry triggers, other stance/preparation effects, and remaining self-buffs still need implementation. BOW-003 and MAR-007 specs were updated and submitted for independent review; 0/42 are independently approved and 0 auto-executable.


## 2026-12-17 — Charge interruption on actual HP damage

Applied remote migration `20261217052400_interrupt_technique_charge_on_hp_damage`.

- Added an AFTER INSERT trigger on `private.combat_damage_events`.
- Only an event with `hp_damage > 0` interrupts active `charge` states belonging to the damaged character in the same encounter.
- Fully shield-absorbed damage, zero damage, misses, and damage to another participant do not interrupt the charger's state.
- Each interrupted state receives an append-only `interrupted` lifecycle event with the damage event ID, source type, HP damage and before/after HP values.
- The trigger runs in the same transaction as damage-event insertion, so the state transition and event record roll back together if settlement fails.

Verification: trigger and function definitions confirmed installed; live state and state-event tables both remain empty (0 rows). This is database-definition verification, not a signed-in combat E2E test. The next slices remain guard/reaction mitigation, grapple/throw/escape, zone triggers and self-buff execution.


## 2026-12-17 — Preparation mitigation and charge damage runtime

- MAR-007 鐵布衫 now uses a `preparation` state. While active, it reduces physical attack damage after ordinary armor mitigation; spell and true damage are not affected. The current assistant_default is 20% for one round, max-stacking only; the spec is validator-valid and pending independent review.
- BOW-003 蓄力射擊 now uses a `charge` state. It adds a separate damage DSL bonus to the matching technique attack, consumes the state on hit, and also consumes it on miss/defended/countered. Actual HP damage interrupts the charge. Current assistant_default: +1d6, 1 AP to charge, 2 AP to attack, one-round duration. The spec is validator-valid and pending independent review.
- Rollback-only integration fixtures passed for preparation mitigation, charge bonus on hit, charge consumption on failed attack attempts, and charge interruption on HP damage.
- Fixed `private.ir_sync_character_resources` decimal parsing: resource values are now validated as numeric and rounded before integer conversion. Generic damage, spell damage and legacy spell effect HP changes also round before persisting, preventing decimal-to-integer overflow.
- Neither spec is enabled for player execution until a different administrator approves the exact current revision and signed-in E2E testing is completed.


## 2026-12-17 — Two additional direct attack technique specifications

- SWR-003 突刺: runtime-compatible single-target physical attack DSL `1d6+2`, AP 2, 1.5m assistant_default; undefined unprepared-target accuracy bonus remains GM-adjudicated.
- SP-003 挑擊: runtime-compatible single-target physical attack DSL `1d4+2`, AP 2, 2m assistant_default; undefined size threshold and imbalance duration remain GM-adjudicated.
- Both pass the current technique validator, use the existing direct-physical technique damage resolver, and are marked implementation_status=implemented / execution_allowed=true.
- Both were submitted to the independent review queue. The submitter is not permitted to approve their own revision; the activation gate continues to reject them until a different administrator reviews and approves.
- Formula bounds and negative activation-gate tests passed; no live combat encounter or character state was changed.


## 2026-12-17 — Technique catalogue template completion

All 42 technique records now have completed template status. 18 pass the current validator, including 11 marked implemented. The remaining 24 have their unresolved mechanics explicitly recorded in `gm_adjudicated_fields` and require a human GM ruling; they are not enabled for automatic resolution. Although 18 technique specs carry `execution_allowed=true`, all remain blocked by the independent approval gate (8 pending reviews, 0 approvals). No technique is currently auto-executable.


## 2026-12-17 — Catalogue-wide template normalization

All 42 technique records now have completed template status. 20 pass the current validator; 13 are marked implemented and 14 carry the execution_allowed flag. 28 explicitly require manual GM adjudication and remain disabled. The 10 pending independent reviews have not been approved; no technique is auto-executable.


## 2026-12-17 07:10 UTC — Full catalogue reconciliation

- All 42 technique records now have a complete per-entry catalogue section in `docs/skills/techniques/COMPLETE_CATALOGUE_2026-12-17.md`, including source description, weapon, action condition, current mechanics, rule version, validator result and approval requirement.
- Restored BOW-003 charge-state runtime and MAR-007 preparation mitigation runtime definitions after full-catalogue reconciliation. Both pass the current validator but remain pending independent review.
- Current live technique readiness: 42 total / 14 validator-valid / 13 implementation_status=implemented / 1 specified / 28 need additional runtime or rules / 0 approved.
- Current review queue contains 14 pending technique exact revisions (including the 13 implemented entries and KAT-001); all require a reviewer different from the submitter.
- Formula evaluator smoke tests passed for the current validator-valid damage DSL. Negative activation tests confirmed unapproved BOW-003 remains blocked.
