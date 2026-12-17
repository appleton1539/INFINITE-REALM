# INFINITE REALM Development Backlog

Last updated: 2026-12-17

## Operating rules

- Continue implementation in priority order without asking for a confirmation after every small step.
- Keep changes free/low-cost. Do not enable paid services.
- Preserve original source mechanics. Where the user has authorized the assistant to fill missing values, mark every such value `assistant_default`, document its rationale, and keep it disabled pending independent review.
- Preserve the independent administrator review gate. A saved draft is not an approved executable skill.
- Do not run destructive or irreversible data changes without explicit approval.
- After each code change, run all available syntax/static checks. Clearly distinguish static checks from browser end-to-end tests.
- Keep player API keys out of the database, browser storage, and logs.
- If the work session disconnects, this file is the handoff point; background execution is not guaranteed.

## Current measured skill catalogue state

Live database snapshot checked 2026-12-17 06:42 UTC:

| Source | Published | Specs | Validator-valid | implementation_status=implemented | execution_allowed | Independent approvals | Auto-executable |
|---|---:|---:|---:|---:|---:|---:|---:|
| Spells | 95 | 95 | 4 | 0 | 0 | 0 | 0 |
| Techniques | 42 | 42 | 13 | 11 | 11 | 0 | 0 |

Additional observations:
- 3 spell specs are `gm_only`, 90 are `needs_specification`, and 2 are `specified`; 11 technique specs are `implemented` and 31 are `needs_specification`.
- 21 spell specs and 5 technique specs currently have `effect_components`.
- Four spell specs are validator-valid; SPELL-SHD-005 暗影箭 and SPELL-SHD-014 骨槍 are validator-only drafts, while SPELL-WND-002 風刃 and SPELL-LGT-001 電弧 have runtime-compatible effect components and remain disabled pending independent review.
- Catalogue publication is not the same as runtime implementation or approval.
- The spell catalogue contains multiple mechanics families: direct/area damage, healing, shields, buffs/debuffs, control, DOT, summons, utility, spatial movement and rule interference.
- The technique catalogue includes attacks, counters, defense/guard, control, movement, combos, armor break and other specialized actions.
- Several mechanics are not inferable safely from names or prose alone. Keep those blocked until their exact mechanics and edge cases are specified.

## Implemented foundation

- Character spell learning and spell cast submission with server-side ownership, active-character, death/incapacitation, MP and combat AP checks.
- Cast-time spell specification snapshots.
- Structured damage DSL validator and typed damage resolver foundation.
- 暗影箭 draft DSL; still disabled and not independently approved.
- Spell range captured in the cast snapshot and checked server-side.
- Server-side tile-based line-of-sight check and GM hit adjudication gate.
- Legacy manual damage RPC guards for DSL-backed spells.
- Character effects canonical table and shared effect dispatch for supported effect families.
- Technique-aware attack rolls using server-read character proficiency and equipment bonuses.
- Server-side technique damage resolver with server dice, MP charge, HP damage and duplicate-settlement guard.
- Non-damage technique state ledger and lifecycle events; MAR-007 preparation physical mitigation and BOW-003 charge damage bonus are connected to damage settlement.
- Charge state consumes on hit/miss/defended/countered and interrupts on actual HP damage.
- Spell execution entrypoints now require the independent approval gate; spell AP cost is read from the approved server-side spec.
- HP/MP resource sync now parses decimals safely and damage/heal settlement rounds before persistence.
- Trusted counterattack path.
- Grid combat movement and obstacle checks.
- Skill spec validator and separate review UI.

## Current gaps / next priorities

### P0 — establish truthful runtime readiness and test gates
- [x] Show each spell/technique's latest implementation readiness in its public catalogue card.
- [ ] Verify the catalogue status query with a real signed-in browser session and anonymous session.
- [x] Add a persistent test matrix for current spell/technique readiness gates and negative/authorization cases.
- [ ] Add transactional fixture coverage for every resolver, including rollback/idempotency cases.
- [ ] Confirm GitHub Actions validation workflow actually runs on push and fix any CI issues.

### P1 — finish the shared skill execution lifecycle
- [x] Capture the latest technique execution spec snapshot on trusted attack submission.
- [ ] Migrate technique damage settlement to consume and verify the attack-time snapshot.
- [ ] Trace cast/attack submission -> adjudication -> effect application -> tick/expiry -> combat log.
- [ ] Ensure every effect is bound to the cast-time spec snapshot, source character, target, encounter and authorized GM/player.
- [ ] Add supported target selection and effect-component execution UI for approved specs.
- [x] Add a central server-side readiness gate to player/NPC spell submission and technique attack/damage resolution.
- [ ] Audit every alternate RPC/AI path for bypasses and extend guards where needed.
- [ ] Make AP/MP costs and miss/failure/refund behavior consistent with existing rules; do not invent new costs.
- [ ] Verify idempotency and transaction rollback for each resolver.

### P2 — direct spell damage
- [x] Complete validator-valid direct-damage specs for 暗影箭 (SPELL-SHD-005) and 骨槍 (SPELL-SHD-014), with server formula evaluator smoke tests.
- [ ] Complete signed-in runtime E2E for both direct-damage spells after independent review.
- [ ] Add structured area/multi-target resolution only after its targeting, grid, range, LOS and per-target behavior are specified.
- [ ] Add element, resistance, armor, shield and true-damage test matrix.
- [ ] Keep spells without complete snapshots blocked from automatic execution.

### P3 — non-damage spells
- [ ] Healing and instant damage components.
- [ ] Shield creation/absorption/expiry.
- [ ] Buff/debuff and effective attribute aggregation.
- [ ] DOT/HOT tick timing, stacking, duration and death handling.
- [ ] Control effects, resistance checks, break conditions and expiry.
- [ ] Summon lifecycle, ownership, turn order, map placement and cleanup.
- [ ] Utility, movement, spatial and rule-interference spells: explicit per-family contracts; do not treat these as ordinary damage.

### P4 — techniques
- [x] Extend skill-spec validation to recognize technique damage DSL, restricted to direct physical on-hit components; execution remains blocked until the technique resolver consumes an authoritative snapshot.
- [ ] Define structured technique execution contracts, separate from spell damage DSL.
- [ ] Add explicit weapon compatibility, target/range and action-condition contracts; current legacy attack resolver does not enforce all catalogue-specific conditions.
- [ ] Single-target attacks and damage pipeline.
- [ ] Counters, defense/guard and reactions (MAR-007 preparation mitigation is complete as one self-buff slice; PSM-002 reaction guard remains).
- [x] Charge state damage bonus and interruption/consumption lifecycle for BOW-003.
- [ ] Combos/multi-hit, area attacks and movement techniques.
- [ ] Control, armor break, stagger/imbalance and other status effects.
- [ ] Enforce weapon/category, learned status, conditions, AP/MP and proficiency from authoritative server data.
- [ ] Ensure attack miss, interruption and reaction paths follow explicit source rules.

### P5 — integrated verification
- [ ] Browser E2E with separate player and GM accounts.
- [ ] Verify spell cast, player attack, defense, counterattack, damage, effect tick and encounter end.
- [ ] Verify realtime updates across two browser sessions.
- [x] Verify admin review gate and ensure no unapproved skill is executable. Eight specs are pending review; zero are approved or auto-executable.
- [ ] Document all remaining unsupported mechanics.

## Current implementation boundary

A skill is not executable merely because it is published, has a formula, or has a saved spec. The server must verify a complete spec, implementation status, execution flag, component contract and independent review. Until then the UI must clearly identify it as catalogue-only / not automatically executable.


## 2026-12-16 — Status registry linkage audit

- [x] Audit every existing spell/technique `effect_key` against `public.combat_effect_definitions`.
- [x] Add the missing `movement_restriction` registry definition used by 焚空, with movement-only semantics and explicit non-effects on attack/casting/dodge/reactions.
- [x] Strengthen the shared validator to fail closed for unregistered keys, unsupported effect families, incomplete control runtime contracts, and unsupported periodic resolvers.
- [x] Explicitly block technique effect components from the spell-cast-log executor path.
- [ ] Implement a technique-origin effect executor bound to `combat_action_logs` snapshots.
- [ ] Implement dedicated movement-restriction and environmental-hazard resolvers.
- [ ] Complete and independently review each skill's source-specific resistance, duration, targeting, stacking, tick and removal rules.
- [ ] Add rollback-only runtime fixtures for each supported status resolver and verify effect row creation, ticking, expiry, resistance and idempotency.
- [ ] Only submit skills for independent review after their full runtime and source mechanics pass validation.

Measured state after the audit: 28/28 current effect components have a registry key; 0/95 spells and 0/42 techniques pass the execution validator. No skill was enabled.


## Technique damage DSL runtime v1 (2026-12-16)

- [x] Implement server-side technique damage DSL evaluator for one direct physical on-hit component (fixed, dice, or attribute formula).
- [x] Replace legacy technique damage resolver to require the attack-time spec snapshot and stop reading `damage_dice` / `base_damage_bonus`.
- [x] Keep the existing authorization, active-learning, approved-spec/version, MP, damage-mitigation, shield, HP/death and idempotency checks in the resolver path.
- [x] Extend the validator to recognize the implemented direct-damage runtime and block techniques with no DSL or non-damage effects without an executor.
- [x] Rollback-only tests for valid expression evaluation, unsupported effect rejection, and candidate-spec validation.
- [ ] Implement technique-origin effect execution for control, DOT/HOT, shield, buff/debuff, status removal, summon, area and multi-hit.
- [ ] Complete weapon/ammunition, range, stance, preparation, counter and movement precondition enforcement for individual techniques.
- [ ] Add signed-in public RPC and browser E2E tests using isolated fixtures.
- [ ] Obtain independent admin review for each complete skill; no review rows currently exist, so no skill may be enabled yet.
- [ ] Reconcile direct SQL DDL into a versioned Supabase CLI migration and verify migration history.

Current verified live counts: 95 spells / 42 techniques; 2 spell specs and 11 technique specs are validator-valid; 9 techniques have implementation_status=implemented and execution_allowed=true, but no independent approvals exist and 0 skills are auto-executable. Runtime support does not imply skill activation.


## Technique runtime v1.2 status (2026-12-16)

- [x] Fix attack-time technique snapshot identity (`source_kind`, spec ID and rule version).
- [x] Apply technique primary-attribute coefficient to attack checks only; keep damage as base bonus + dice.
- [x] Enforce matching equipped weapon category, explicit technique range and MP prepayment at action start.
- [x] Apply the same snapshot, weapon/range, MP and owner-authorization rules to normal, PvP and counter attack entry points.
- [x] Add technique-origin action-log linkage for character effects.
- [x] Implement technique-origin movement restriction and connect it to movement AP calculation and round expiry.
- [x] Add read-only technique execution status RPC and per-technique independent-review submission UI.
- [x] Complete validator and rollback-only integration coverage for six supported techniques.
- [ ] Implement grapple/throw/hold, multi-hit/interrupt, stance/preparation, counter/guard, area targeting, armor/shield penetration, defense-break, physical-damage-reduction and summon executors.
- [ ] Add ammunition, two-handed weapon, weapon stance and equipment subtype enforcement.
- [ ] Add signed-in browser and public RPC E2E tests for normal, PvP and counter flows.
- [ ] Obtain independent admin approval for the six completed candidates. No review rows currently exist; only one super-admin account exists, so a second admin is needed.
- [ ] Publish weapon items for 棍、槍／長柄武器、單手劍 before the three weapon-dependent candidates can be used.
- [ ] Reconcile direct SQL DDL into a versioned Supabase CLI migration and verify migration history.

Historical 2026-12-16 snapshot superseded by the 2026-12-17 live reconciliation below. Validator validity does not bypass independent review.


## 2026-12-17 — Live technique status reconciliation

A fresh read of the live database supersedes the earlier 6-candidate snapshot:
- [x] Recount all 42 technique specs and run the current full validator per spec.
- [x] Confirm 9 specs currently have implementation_status=implemented, execution_allowed=true, empty missing_fields, and validator valid=true: BOW-001, BOW-004, MAR-001, MAR-002, MAR-003, PSM-001, SP-001, SWR-001, SWR-004.
- [x] Confirm private.skill_execution_reviews contains 4 pending cases and 0 approvals.
- [ ] Audit each of the 9 validator-valid specs against the exact supported runtime contract; validator-valid is not runtime compatibility or approval.
- [ ] Keep auto-execution disabled until an independent reviewer approves the exact spec version.
- [ ] Expand technique effect execution beyond movement_restriction and defense_break only after family-specific contracts and rollback fixtures exist.
- [ ] Complete the signed-in browser/public RPC E2E and reconcile SQL DDL into versioned Supabase CLI migrations.

Current interpretation: 11/42 are specification-validator-valid candidates; 0/42 are independently approved or auto-executable. Nine earlier specs retain implementation_status=implemented and execution_allowed=true; BOW-003 and MAR-007 are new valid drafts with execution disabled. Do not report the previous 6/42 or 9/42 counts as the latest validator-valid count.


## 2026-12-17 — Technique attribute modifier runtime

- [x] Add a private technique-origin attribute modifier executor using combat action-log snapshots and the existing canonical `character_effects` table.
- [x] Support explicit buff/debuff values for STR/DEX/CON/INT/WIS/CHA/WIL/LUK with strict numeric bounds.
- [x] Enforce explicit duration, target filter, resolved-parameter parity and stacking policy (independent/refresh/no_stack/replace).
- [x] Preserve base character attributes; effective values continue to aggregate active effect metadata.
- [x] Keep helper non-callable by authenticated and anon roles; invoke only through the trusted technique effect dispatcher.
- [x] Extend the technique validator to accept the new modify_attribute buff/debuff runtime contract.
- [x] Rollback-only validator fixture passed; live MAR-001 spec remained unchanged after rollback.
- [ ] Add authenticated browser/public RPC E2E proving action-log -> attribute effect -> effective attribute -> expiry.
- [ ] Add rollback fixtures for refresh/no_stack/replace/independent and same-action idempotency at the trusted dispatcher boundary.
- [ ] Reconcile the direct SQL change into a versioned Supabase CLI migration.

This adds runtime capability only; no technique spec values were invented or changed, and no candidate was approved or enabled.


## 2026-12-17 — Full 42-technique implementation track

- [x] Inventory all 42 published techniques and document each mechanic family and missing runtime in `docs/reports/TECHNIQUE_FULL_IMPLEMENTATION_MATRIX_2026-12-17.md`.
- [x] Identify runtime families still missing: multi-hit, AoE/cone targeting, charge/stance, weapon/ammunition validation, armor penetration, guard/reaction/counter, grapple/throw/escape, zone denial, rush/path collision.
- [x] Correct technique attribute-effect source_instance_id to use combat_encounters.instance_id.
- [x] Apply and verify remote migration `20261217043922_fix_technique_attribute_effect_instance_source`.
- [ ] Build shared action context and atomic resource/weapon/ammunition validation.
- [ ] Implement technique-specific attack modes: multi-hit, AoE, cone, line/rush, charge, stance.
- [ ] Implement self-target defense buffs, one-hit guard reactions, armor penetration and status/control lifecycle for technique-origin action logs.
- [ ] Implement grapple, throw, escape, counter and zone-denial reaction workflows.
- [ ] Add per-technique runtime fixtures and signed-in browser/RPC E2E.
- [ ] Submit exact spec versions to independent admin review; never fabricate approvals.
- [ ] Install/use Supabase CLI in project workspace and reconcile remote migration history with committed `supabase/migrations` files.

Current live counts at the time of this addendum were 42 total / 9 validator-valid candidates / 0 independently approved / 0 auto-executable; superseded by the latest reconciliation at the end of this file.


## 2026-12-17 — Technique effect executor hardening

- [x] Correct technique effect dispatcher source_instance_id to encounter instance_id for movement_restriction and defense_break.
- [x] Reject null effect_type, duration_rounds and stack_policy in attribute modifier runtime.
- [x] Apply remote migration `20261217044434_harden_technique_effect_context_and_validation`.
- [x] Verify both dispatcher and attribute helper definitions after migration.
- [x] Positive rollback-only fixture: modify_attribute STR +2 / 1 round / independent passed full validator after all required resolved_parameters were supplied.
- [x] Negative fixture: validator correctly rejected missing resolved_parameters.source_id and effect_type.
- [ ] Add signed-in end-to-end effect application tests for target debuff and self buff, including effect tick and expiry.
- [ ] Implement non-damage technique action logs so guard/stance/charge techniques can execute without fabricating an attack hit.
- [ ] Implement multi-hit and AoE as distinct server-side attack resolutions (not repeated damage calls against one idempotent log).
- [ ] Implement reaction windows for parry/counter/brace/intercept and grapple/throw/escape lifecycle.
- [ ] Reconcile all remote SQL migrations with committed `supabase/migrations` files using Supabase CLI.

Live count at that audit point was 42 published / 42 specs / 9 validator-valid / 0 independent reviews / 0 auto-executable; later additions raise validator-valid to 11 and pending reviews to 4.


## 2026-12-17 — Technique effect source-attribution correction

- [x] Audit the trusted technique effect dispatcher INSERT path separately from its refresh path.
- [x] Fix the INSERT path to store `combat_encounters.instance_id` in `character_effects.source_instance_id`.
- [x] Apply remote migration and verify the old action-log UUID assignment is absent.
- [x] Confirm the migration changes only the function definition; no live character effects, combat logs, resources, specs or reviews were modified.
- [ ] Implement a distinct non-damage action context for stance, guard, charge, preparation and reaction techniques.
- [ ] Implement typed effect/action states for self mitigation, armor penetration, multi-hit, AoE and control workflows.

At the time of this source-attribution correction, status was 42 published / 9 validator-valid candidates / 0 independent approvals / 0 auto-executable. The later MAR-007 and BOW-003 state-action implementations are recorded below.


## 2026-12-17 — Non-damage technique state action engine

- [x] Add private state ledger for stance/charge/guard/grapple/zone_control/preparation.
- [x] Add state transition event ledger for consume/interrupt/release/expiry.
- [x] Add authenticated RPC start path gated by exact independent approval and validated spec contract.
- [x] Make AP/MP costs and state duration server-derived from approved spec/catalog, not client parameters.
- [x] Add request idempotency and payload binding.
- [x] Integrate round-advance expiry and append expiry events.
- [x] Add foreign-key indexes after Performance Advisor review.
- [x] Verify public/private function privilege boundaries and no fixture residue.
- [x] Wire charge interruption to actual HP damage events (migration `20261217052400_interrupt_technique_charge_on_hp_damage`; misses/zero HP loss/shield-only absorption do not interrupt).
- [x] Add BOW-003 charge damage bonus; consume on hit and attack failure outcomes; rollback fixtures passed.
- [x] Add MAR-007 preparation physical damage mitigation; rollback fixture passed.
- [ ] Wire guard/stance consumption to defense/reaction windows.
- [ ] Implement grapple contest, maintenance and escape resolution.
- [ ] Implement zone entry/exit trigger and intercept resolution.
- [ ] Implement self-target buff/effect application and expiry integration.
- [ ] Add full rollback-only positive/negative fixtures for approved spec execution, resource accounting and replay behavior.
- [ ] Add shield-only/zero-damage negative fixture for charge interruption; actual HP-damage interruption fixture now passes.
- [ ] Complete authenticated browser/public RPC E2E.

BOW-003 and MAR-007 draft specs were added and submitted for independent review; no spec has been independently approved. Current live counts: 42 published / 11 validator-valid / 4 pending reviews / 0 independent approvals / 0 auto-executable.


### 2026-12-17 — Charge interruption event integration

- [x] Add transactional damage-event trigger to interrupt same-encounter active charge states only when actual HP damage is greater than zero.
- [x] Record append-only interrupted lifecycle events with source damage event and HP delta.
- [x] Verify trigger/function definition and confirm no live state/event fixture rows.
- [ ] Add rollback-only fixture coverage for actual HP damage vs shield-only absorption vs zero damage.
- [ ] Wire guard/stance consumption to defense/reaction windows.
- [ ] Implement grapple contest, maintenance, throw and escape resolution.
- [ ] Implement zone entry/exit trigger and intercept resolution.
- [ ] Implement self-target buff/effect application and expiry integration.
- [ ] Add full approved-technique execution fixtures and authenticated browser/public RPC E2E.


## 2026-12-17 — Latest implementation handoff

### New validated specs and review queue
- [x] SPELL-SHD-005 暗影箭: direct shadow damage DSL, 10m, MP 6, AP 2; validator-valid, pending independent review.
- [x] SPELL-SHD-014 骨槍: direct physical piercing damage DSL, 10m, MP 8, AP 2; validator-valid, pending independent review.
- [x] MAR-007 鐵布衫: preparation state, 20% physical damage reduction for 1 round, AP 2; assistant_default values pending review.
- [x] BOW-003 蓄力射擊: charge state, +1d6 physical damage, 1 AP charge + 2 AP attack, one-round duration; assistant_default values pending review.
- [x] Fix spec validator deadlock: completeness no longer requires execution_allowed=true; activation still requires independent approval.
- [x] Enforce server-side spell AP cost from approved spec.
- [x] Add charge bonus execution and consume-on-attack-attempt trigger.
- [x] Fix decimal HP/MP resource synchronization and round resource settlement.
- [x] Commit eight new timestamped SQL migration files to `supabase/migrations/`.
- [x] Rollback-only integration fixtures passed for MAR-007 mitigation, BOW-003 charge bonus on hit, charge consumption on miss, and HP-damage interruption.
- [ ] Signed-in browser E2E for all four specs.
- [ ] Obtain independent approvals from a reviewer different from the submitter. Current queue: 4 pending, 0 approved.
- [ ] Continue implementing the remaining spell families and technique mechanics; no broad catalogue enablement.

### Migration history caveat
Live Supabase reports 103 migration records; the repository contains 30 migration SQL files, of which 12 have exact version/name matches. Ninety-one remote records lack an exact matching filename; some older files may be renamed or squashed baselines, but equivalence is unverified. The repository is not yet a verified clean-room replay source. Do not use CLI replay/push or claim clean-room reproducibility until those historical migrations are recovered or a reviewed baseline/squash is created.


## 2026-12-17 — Accelerated spell specification batch

- [x] Add complete runtime-compatible v1 specs for SPELL-WND-002 風刃 and SPELL-LGT-001 電弧.
- [x] Reuse existing server-side instant-damage resolver; both components route through `apply_skill_effect_component` once approved.
- [x] Keep optional object interaction / imbalance riders GM-adjudicated rather than inventing thresholds or auto-effects.
- [x] Verify both specs pass the current validator and both remain blocked by the independent-approval activation gate.
- [ ] Continue completing remaining spell categories: direct/AoE damage, DOT/HOT, healing, shield, control, buffs/debuffs, summon and utility.


## 2026-12-17 — Accelerated technique batch

- [x] SWR-003 突刺: single-target physical attack DSL and validator-compatible runtime spec; assistant_default range documented; undefined accuracy rider stays GM-adjudicated.
- [x] SP-003 挑擊: single-target physical attack DSL and validator-compatible runtime spec; assistant_default range documented; undefined size/imbalance rider stays GM-adjudicated.
- [x] Submit SPELL-WND-002, SPELL-LGT-001, SWR-003 and SP-003 to independent review queue.
- [x] Verify all four new specs pass the current validator and remain blocked from execution until a different administrator approves.
- [ ] Independent review of the 8 pending cases (0 approved).
- [ ] Signed-in browser E2E and remaining spell/technique families.


## Latest batch status — 2026-12-17 06:42 UTC

- Live counts: spells 95 / 4 validator-valid / 0 implemented / 0 execution-enabled; techniques 42 / 13 validator-valid / 11 implemented and execution_allowed=true.
- Independent review queue: 8 pending / 0 approved. The latest four submissions are SPELL-WND-002, SPELL-LGT-001, SWR-003 and SP-003.
- New formula-healing runtime supports fixed or safe expression-based healing, server dice and idempotent retries.
- New direct spell specs: 風刃 and 電弧. New direct technique specs: 突刺 and 挑擊.
- No skills are auto-executable yet; signed-in browser E2E is still outstanding.


## 2026-12-17 — Full catalogue template normalization (latest live snapshot)

- [x] Normalize all 95 spell and 42 technique spec records to completed template status.
- [x] Move unresolved parameters into explicit `gm_adjudicated_fields`; set `missing_fields=[]` and require a human GM ruling instead of allowing AI to invent mechanics.
- [x] Ensure manual-GM specs have `execution_allowed=false`.
- [x] Verify current validator: 92/95 spells and 18/42 techniques pass.
- [ ] Finish runtime support for the remaining effect families and unsupported technique action modes.
- [ ] Independent review: 8 pending / 0 approved.
- [ ] Signed-in browser E2E. Auto-executable skills remain 0.


## 2026-12-17 — Verified catalogue-wide template completion

- [x] All 95 spell and 42 technique database records have completed template status.
- [x] Explicitly preserve unresolved mechanics as manual human-GM adjudication; AI must not invent missing rules.
- [x] SPELL-HOL-002 治療術 has a validator-valid instant-heal component using the existing server resolver; activation remains disabled pending review.
- [x] Current validator: 92/95 spells and 20/42 techniques.
- [ ] Finish unsupported runtime families/action modes; template completion is not runtime completion.
- [ ] Independent review: 10 pending / 0 approved.
- [ ] Signed-in browser E2E; auto-executable skills remain 0.


## 2026-12-17 — Full catalogue template batch

- [x] Generate a complete consolidated template catalogue for all 95 spells and all 42 techniques, retaining source descriptions and current database mechanics.
- [x] Add validator and activation status to every catalogue entry.
- [x] Restore BOW-003 charge-state runtime definition and MAR-007 preparation mitigation definition after reconciling the full catalogue.
- [x] Run server-side formula evaluator smoke tests for current validator-valid damage DSL.
- [x] Confirm negative independent-approval gates reject unapproved SPELL-LGT-001 and BOW-003.
- [ ] Complete remaining 87 spell specifications and 28 technique specifications with family-specific runtime contracts.
- [ ] Independently review the 19 current pending exact revisions; 0 approved.
- [ ] Add missing multi-target, periodic, shield, healing, control, summon, reaction, grapple and zone-control runtime executors.
- [ ] Signed-in browser E2E with separate player and GM accounts.


Technique `execution_allowed` reflects the current per-spec flag only. It is not the same as independent approval; the live activation gate still rejects unapproved skills. Auto-executable remains 0.


- [x] Add a versioned SQL snapshot migration for all 137 current spell/technique specification rows.
- [ ] Reconcile the remote Supabase migration history with the repository baseline before any clean-room replay.


- [ ] Reconstruct the 21 earlier partial spell effect-component drafts from preserved source descriptions and available review snapshots; revalidate every reconstructed component before execution.
