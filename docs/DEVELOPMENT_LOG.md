# INFINITE REALM Development Log

## 2026-12-16 — Autonomous development handoff and skill readiness visibility

### Work completed
- Added `scripts/validate_html.py` to extract inline JavaScript blocks from `index.html` and run Node.js syntax checks.
- Added `.github/workflows/validate.yml` to run the syntax validator on push, pull request and manual dispatch.
- Updated the spell and technique catalogues to display per-skill execution readiness based on the latest `combat_effect_specs` record.
- Added catalogue disclaimers clarifying that published data is not the same as an executable skill.
- The readiness lookup sorts by rule version descending and uses the latest spec per source ID. If the user cannot read specs (for example, while signed out), the UI reports that login is required to inspect readiness rather than claiming that a skill is unimplemented.

### GitHub commits
- `c2c4ec487b7fd48473d1ad3b327de61be123ee1f` — Add static-site JavaScript syntax validator and GitHub Actions workflow (script and workflow were committed in separate commits).
- `6e8437e6d857fc427e8f132c0e0a17b41ca2e28b` — Show implementation readiness for spells and techniques.

### Live database audit
- 95 spell specs; 42 technique specs.
- 0 spell specs and 0 technique specs are currently marked implemented with execution allowed.
- 3 spell specs are GM-only; 92 spells and all 42 techniques still need specification.
- 21 spell specs and 5 technique specs have effect components; one spell (暗影箭) has a structured damage DSL draft.
- No spell or technique was approved or enabled in this pass.

### Verification status
- Database counts and schemas were read-only queries.
- Existing server resolver definitions were inspected.
- No real signed-in browser E2E was run.
- The new workflow run was not yet visible when checked; CI success must not be claimed until a run result is retrieved.
- The newly added frontend readiness query has not yet been tested in a real browser.
- No production character, encounter, HP/MP/AP or skill execution data was changed in this pass.

### Next work
Follow `docs/DEVELOPMENT_BACKLOG.md`, beginning with a real review of the cast/attack-to-effect lifecycle and tests for the existing shared effect executor. Do not activate specs just to make the counts look complete.


## 2026-12-16 — Central skill readiness gate (spell and technique execution)

### Database changes
- Added private `ir_assert_skill_execution_ready(source_kind, source_id)`. It selects the latest spec version, requires `implementation_status='implemented'`, `execution_allowed=true`, an explicit empty `missing_fields` array, a passing full spec validator, and a matching independent administrator approval record.
- The independent approval match requires an approved review by someone other than the submitter, a review timestamp, and a submitted snapshot version immediately preceding the approved live spec version. This matches the existing review function's behavior of incrementing the live spec version after approval.
- Added the readiness guard to player spell submission, NPC spell submission, trusted technique attack resolution, and trusted technique damage resolution. This prevents MP/AP spending or technique resolution through these four paths when the skill is still a draft or lacks its corresponding independent approval.
- The helper is in the private schema and direct execution is revoked from PUBLIC, anon and authenticated. Existing authenticated access to the four public RPC paths is preserved.

### Verification
- Confirmed all four private execution functions contain the readiness guard.
- Confirmed authenticated and anon cannot directly execute the private readiness helper.
- Live catalogue still contains 95 spell sources and 42 technique sources; none currently has an implemented, execution-enabled spec. No skill was enabled or approved by this change.
- A readiness-gate loop attempted all 137 current source specs and completed without unexpected successful returns; the live aggregate still reports 0 superficially-ready spell specs and 0 superficially-ready technique specs.
- Security advisor returned the known private-schema RLS-without-policy INFO notices and leaked-password-protection WARN. Performance advisor still reports existing FK-index, unused-index, RLS initplan and multiple permissive policy findings.
- No real signed-in browser E2E or real player/GM RPC invocation was performed. This pass verifies DB function definitions, grants and readiness-gate behavior, not the complete play loop.
- Changes were applied directly to the live database using SQL execution. A formal Supabase CLI migration has not yet been generated or recorded in migration history.

### Remaining blockers
- Technique effect execution still needs a dedicated technique-origin action/effect contract; current generic spell effect executors are bound to `spell_cast_logs` and reject non-spell source specs.
- Catalogue prose is not enough to infer range, target shape, reaction timing, weapon compatibility, interruption, multi-hit ordering, or resistance behavior for all skills. These must be explicitly specified and independently reviewed before activation.
- No approved skill was activated during this pass.


## 2026-12-16 — Technique damage DSL validation foundation

### Database change
- Extended `private.ir_validate_skill_execution_spec(uuid)` so technique specs containing `mechanics.damage_dsl` are checked by the common damage DSL validator.
- Added technique-specific restrictions: every technique DSL component must be direct, physical, and triggered on hit.
- Added a hard blocker `technique_damage_dsl_runtime_not_connected`. The existing technique damage resolver still reads legacy `damage_dice` and `base_damage_bonus`; the new DSL is not yet consumed by the runtime. This prevents a structurally valid draft from being misreported as executable.

### Verification
- Transactional positive fixture: MAR-001 with `1d4+1` direct physical on-hit DSL produced nested DSL validation `valid=true`; full spec correctly remained blocked. Transaction rolled back.
- Transactional negative fixture: `BOGUS+1` was rejected with `component_1_expression_identifier_not_allowed`. Transaction rolled back.
- Confirmed trigger restriction requires exactly `on_hit`.
- Security advisor: same pre-existing private-schema RLS-without-policy INFO notices and leaked-password-protection WARN; no new finding attributed to this change.
- No live skill specs were changed, approved or enabled. No character/combat resources were changed.
- Real signed-in browser E2E and resolver execution tests remain outstanding.

### Next step
Migrate the single-target physical technique damage resolver to read a validated attack-time DSL snapshot, then build transactional resolver fixtures before preparing independent-review drafts for the four catalogue techniques explicitly labeled `單體攻擊`.


## 2026-12-16 — Technique attack-time specification snapshot

### Database change
- Extended `private.resolve_combat_attack_trusted` to capture the latest technique spec into `combat_action_logs.roll_data.technique_spec_snapshot` at attack submission.
- Snapshot fields: spec UUID, source ID/name, rule version, implementation status, mechanics and capture timestamp.
- Ordinary attacks without a technique ID retain their prior behavior.

### Verification and boundary
- Confirmed the updated private function definition contains the snapshot capture.
- Confirmed authenticated can execute the trusted public attack resolver while anon cannot; the private readiness validator remains inaccessible directly.
- Live counts remain 95 spell specs and 42 technique specs, with 0 execution-enabled specs in either category.
- Security advisor returned the same pre-existing private-schema RLS-without-policy INFO notices and leaked-password-protection WARN.
- No live combat log, character resource or skill spec was modified. No real attack action was submitted.
- Technique damage settlement still uses legacy source-table dice and flat bonus; consuming the captured DSL snapshot is the next required runtime change.


## 2026-12-16 — Canonical status registry linkage and fail-closed runtime audit

### Database changes
- Audited `public.combat_effect_specs.mechanics.effect_components` against `public.combat_effect_definitions`.
- Found one unregistered key: `movement_restriction` in 焚空 (SPELL-FIR-013). Added a canonical definition in the control family with explicit movement-only semantics and required parameters: target_filter, movement_multiplier, duration_rounds and stack_policy. This does not create a character status or activate the source spell.
- Extended `private.ir_validate_skill_execution_spec(uuid)` in place. The validator now distinguishes registry linkage from runtime availability, limits control routing to the four control keys supported by the current control executor, checks the runtime contract expected by that executor, checks supported DOT/HOT resolver contracts, and blocks effect families that do not yet have a production executor.
- Added an explicit blocker for technique effect components because the current shared effect runtime is based on `spell_cast_logs` and rejects technique sources. Techniques require a separate `combat_action_logs`-origin execution lifecycle.

### Verification
- Live catalogue: 95 spells, 42 techniques, 39 original shared effect definitions plus the newly added movement-restriction definition.
- Existing non-empty effect components: 28; registry linkage after the addition: 28/28; unknown keys: 0.
- Full validator: 0/95 spell specs and 0/42 technique specs pass. This is expected because all remain drafts/GM-only or have unresolved source mechanics/runtime requirements.
- Targeted validation confirmed that paralysis, ice-nova root, fire environmental zones, movement restriction, armor penetration, armor break and defense break remain blocked with explicit reasons.
- `character_effects` contained 0 rows before and after this work; no character status, HP, MP, AP, encounter, cast log or combat action was changed.
- No skill was marked implemented, execution-enabled, submitted for review or approved.
- This was direct database SQL execution; a formal Supabase CLI migration has not yet been generated. No live signed-in browser E2E was performed.

### Next work
1. Build the technique-origin effect executor on top of the captured `combat_action_logs.roll_data.technique_spec_snapshot`.
2. Complete dedicated resolvers for movement restriction, environmental hazards and remaining unsupported status families.
3. Add transactional rollback-only fixtures for effect application, resistance, ticking, stacking, expiry, removal and duplicate requests.
4. Complete and independently review a first fully specified reference spell and technique before enabling either.


## 2026-12-16 — Full spell/technique enablement settlement baseline

- Created `docs/reports/SPELL_TECHNIQUE_ENABLEMENT_SETTLEMENT_2026-12-16.md` from live Supabase queries.
- Current live totals: 95 spell specs, 42 technique specs, 40 shared effect definitions; 21 spell and 5 technique specs contain effect components; one spell contains a structured damage DSL draft.
- Full validator pass count remains 0/95 spells and 0/42 techniques. No spec is marked implemented or execution-enabled.
- Validator blocker frequency confirms 137 specs lack explicit execution approval, 100 lack explicit empty `missing_fields`, and 36 retain unresolved source-specification fields. Counts overlap.
- Inspected the current technique damage resolver: it still reads legacy `techniques.damage_dice` and `base_damage_bonus`, even though attack-time technique spec snapshots are captured. A DSL-backed resolver integration is still required.
- Existing generic effect dispatch and effect application paths are spell-cast-log-origin; a technique-origin executor must use `combat_action_logs` and its attack-time snapshot.
- Security Advisor reports existing private-schema RLS-without-policy INFO findings and leaked-password-protection WARN; no security settings were changed.
- No live skill activation, approval, combat action, character resource or active character effect was changed. No signed-in browser E2E was performed.
- This is the baseline settlement only; do not describe the skill system as complete or enabled.


## 2026-12-16 — Technique damage DSL runtime v1

- Added private `ir_evaluate_technique_damage_dsl(snapshot, attributes)`: it validates the captured technique snapshot and DSL, accepts exactly one direct physical `on_hit` component, evaluates fixed/dice/attribute-formula amounts server-side, and rejects effect-origin, multi-component, elemental, unsupported amount modes, missing gates, and invalid values.
- Replaced `private.resolve_combat_technique_damage(uuid,text,numeric)` to use only `combat_action_logs.roll_data.technique_spec_snapshot` and the DSL evaluator. It verifies the attack log's technique identity, current approved spec ID/version, active learned technique, actor state, GM/AI authorization, MP availability, and prior damage-resolution marker before spending MP and passing raw damage to the canonical damage resolver.
- The resolver no longer reads legacy `techniques.damage_dice` or `base_damage_bonus`. It retains server-side damage mitigation, shield absorption, HP/death handling, and damage-event recording through `private.resolve_combat_damage`.
- Updated `ir_validate_skill_execution_spec`: technique DSL must be a single direct physical hit component; techniques with legacy damage dice but no DSL are blocked; non-damage techniques remain blocked until their action-log effect executor exists.
- Permissions: authenticated may invoke the private resolver only through the existing public wrapper; anon cannot. The internal DSL evaluator remains non-executable by authenticated/anon.
- Rollback-only tests: valid DSL evaluation passed (e.g. 4 + STR 12 + 2d6); effect-origin component rejection passed; candidate MAR-001 spec validated in a transaction and rolled back. No character HP/MP/AP, combat logs, specs, or review rows were persistently changed by tests.
- Not completed: no signed-in combat RPC E2E; no independent skill reviews exist; 0/42 techniques are currently implemented/enabled/validator-valid. The runtime currently supports direct physical damage only, not technique-origin status/effect components, multi-hit, area, counters, stances, armor penetration, or non-damage techniques.
- DDL was applied directly through the database SQL tool; no Supabase CLI migration file/history entry was created. A migration reconciliation remains required.


## 2026-12-16 — Technique runtime v1.2: attack preflight, movement effect, review visibility

- Fixed attack-time technique snapshots to include `source_kind='technique'`; the DSL evaluator and resolver now agree on snapshot identity.
- Unified normal, PvP, and counter attack entry points: each technique path captures the approved spec/version, verifies weapon category and map range where specified, charges MP at action start (including a miss), and records the MP receipt. PvP/counter logs now carry the correct source snapshot and owner-authorized damage settlement markers.
- Added technique attribute-coefficient attack bonus: `floor(effective_primary_attribute × attribute_coefficient)`. It applies to attack checks only; direct damage remains base bonus + damage dice, matching the existing technique editor's intended formula.
- Weapon attack bonuses are filtered to the equipped weapon category required by the selected technique. A technique marked unarmed does not inherit bonuses from an unrelated equipped weapon.
- Added `character_effects.source_action_log_id` and an indexed FK so technique-origin effects have an auditable action-log source.
- Added technique-origin `movement_restriction` effect executor. On a hit, the low-kick component applies a 50% movement multiplier for one round; repeated application refreshes rather than multiplies the penalty. `ir_move_combat_unit` converts the movement multiplier into AP cost; the effect expires through the existing round tick pipeline.
- Extended the technique validator to accept only the supported direct physical attack contract (single target, explicit range, AP 2, explicit weapon requirement) and the supported movement-restriction effect contract. Other effect families remain blocked.
- Added `public.get_technique_execution_status()` (authenticated-only, read-only, fixed empty search path) and technique-catalog review submission buttons. The status RPC returns only the latest technique status, pending-review flag, approval flag and auto-executable flag.
- Six technique specs now pass the complete validator: MAR-001 直拳, MAR-002 低踢, MAR-003 肘擊, PSM-001 棍擊, SP-001 直刺, SWR-001 斜斬.
- Rollback-only integration tests passed: full MAR-002 hit → DSL damage → movement debuff → AP cost adjustment → round expiry; attack-time MP payment and spec snapshot; coefficient bonus; out-of-range rejection without AP consumption; weaponless staff-technique rejection without AP consumption. All fixtures rolled back; no persistent combat or character state changed.
- Current state: 6/42 techniques are implemented and validator-valid; 0 have independent approval and 0 are auto-executable. The three weapon-dependent candidates cannot be used until matching published weapon items exist. Only one super-admin and one player account currently exist; the submitter cannot approve their own review, so a second admin is required.
- Security Advisor now reports one intentional warning for the authenticated SECURITY DEFINER status RPC; it checks `auth.uid()`, uses `search_path=''`, exposes only boolean/status metadata, and denies anon. Existing private-schema RLS INFO and leaked-password-protection WARN remain.
- DDL was applied directly through SQL tooling; no Supabase CLI migration was generated. Migration reconciliation and signed-in browser/public-RPC E2E remain outstanding.
