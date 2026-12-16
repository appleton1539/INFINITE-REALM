# Skill Specification Editor

## Purpose

Provide a reusable editor for the existing spell and combat-technique catalogue. The editor does not create a new custom executor per skill. It edits `public.combat_effect_specs` and selects reusable effect definitions from `public.combat_effect_definitions`.

## Website

Account → Administrator Review Center → **法術／戰技規格編輯器**.

The editor:
- Loads all spell and technique specs with their current mechanics and rule versions.
- Loads the shared effect definition catalogue, including each effect's family, description, required parameters, and prohibited interpretations.
- Allows editing the mechanics JSON and unresolved rule list.
- Offers an effect component builder which generates `component_key`, `effect_key`, `resolved_parameters`, `missing_fields`, optional trigger and executor route.
- Shows current components and allows removing a component.
- Saves a draft through a protected RPC.

## Draft save safety

`save_skill_spec_draft(spec_id, mechanics)`:
- Requires a signed-in GM, admin or super_admin profile.
- Only updates an existing spell/technique spec; source identity is immutable through this editor.
- Forces top-level `mechanics.execution_allowed=false`.
- Sets `implementation_status='needs_specification'`.
- Increments `rule_version`.
- Marks a pending review stale if the spec is edited after submission.
- Does not approve, publish or execute anything.

After editing, run the validator and submit a fresh review. A different administrator must independently approve it.

## Executor routing

The generic dispatcher currently supports:
- Control family → control effect executor.
- `shield` → shield executor.
- `modify_attribute` → attribute modifier executor.
- `remove_status` → status-removal executor.
- `summon` → summon executor.
- Explicit `effect_type`: `heal`, `damage`, `dot`, `hot`, `summon`, `remove_status`, or `shield`.

The validator now checks that a component declares a supported route (unless its effect definition is in the control family or uses one of the direct keys above), in addition to checking required parameters. It does not treat an effect definition as executable merely because it exists in the catalogue.

## Permissions and verification

- Public RPC wrappers are SECURITY INVOKER.
- Internal RPCs are SECURITY DEFINER with fixed empty search_path and role checks.
- Anonymous EXECUTE is revoked; authenticated EXECUTE is granted only to call wrappers.
- Direct EXECUTE on private helpers is revoked.
- The browser's three script blocks passed syntax parsing.
- Initial catalogue contains 95 spells and 42 techniques. None currently pass automatic execution validation; the editor intentionally does not auto-approve any of them.
- Live browser interaction and authenticated role-based save were not end-to-end tested in this turn.


## Local AI drafting assistant

The editor also provides an optional **AI 規格草稿助手**:
- Reuses the Training Center's currently configured local Ollama or LM Studio model.
- Requires the user to enable Training Center AI mode first.
- Sends the selected skill's source identity/description, current mechanics, and available effect definitions directly to the configured local endpoint.
- Uses a fresh, one-request prompt rather than the general training chat history.
- Requests a JSON proposal with `suggested_mechanics`, `unresolved_questions`, and `assumptions`.
- The proposal is displayed as raw text for inspection. The administrator must explicitly click **採用 AI 草稿至編輯欄位** before it is copied into the editor.
- Applying a proposal forces top-level `execution_allowed=false`. Component-level execution flags are only set true when the AI proposal lists no unresolved fields for that component; this does not activate the skill because the top-level flag and implementation status remain disabled.
- Effect keys outside the loaded shared catalogue are rejected when applying the proposal.
- Applying does not save to Supabase. The administrator must review, edit, and explicitly save.

The AI is instructed not to invent missing values and to place unknown rules in `missing_fields` / `unresolved_questions`. This is a drafting aid, not a rules authority. Local model quality is not guaranteed; every proposal must be checked against the original source before submission.

The inference request goes from the browser directly to the configured localhost model server. It does not call the shared GM Relay and does not persist the prompt or response to Supabase. The local model server receives the supplied skill description and mechanics.


## Batch processing and validation

The admin editor includes a batch panel:
- Search by skill name, source ID, or description.
- Filter by spell/technique and implementation status.
- Select visible results or clear the current selection.
- Run the existing `validate_skill_execution_spec` RPC sequentially for selected specs. Results show pass/fail and validator blockers. This validates spec completeness and supported routing; it is not a runtime combat simulation and does not approve the skill.
- Generate AI drafts sequentially for up to 20 selected skills per batch. Each request reuses the configured local Ollama/LM Studio model and the same source/effect-catalogue constraints as single-skill drafting.
- Batch proposals remain in browser memory only. Each can be loaded into the single-skill editor for review; none are automatically saved or submitted.
- If a batch generation fails partway through, already completed proposals remain available for loading.
- The batch panel does not bulk-save or bulk-approve.

Verification for this iteration:
- All three JavaScript script blocks passed syntax parsing after the batch UI and handlers were added.
- No live browser session, authenticated admin, or actual local model was available for end-to-end testing.
- Database schema and review workflow were not changed in this iteration.


## Isolated specification sandbox v1

The batch panel now offers **執行隔離規格測試**:
- Runs the existing database specification validator for each selected spec.
- Performs a browser-memory structural check against the loaded effect definition catalogue.
- Compares the local structural result with the database validator result.
- Runs negative safety fixtures by mutating copies in memory: disable the top-level execution gate, add unresolved fields, replace an effect key with an unknown key, remove a component key, disable a component, remove a required parameter, and (where applicable) inject an unsupported executor type.
- Displays each assertion and pass/fail result.

Safety boundary:
- Test fixtures are JSON copies in browser memory only.
- The test runner does not call spell casting, effect dispatchers, damage/healing functions, combat turn advancement, or character update RPCs.
- It does not create encounters, cast logs, effect rows, or modify character HP/MP/AP.
- This is a specification and fail-closed guard test, not an isolated combat simulation. It does not prove that a skill's actual runtime effect behaves correctly.
- No skill is saved, submitted, approved, or activated by the test runner.

Verification:
- All three JavaScript script blocks passed syntax parsing after the sandbox runner was added.
- Static inspection confirmed the sandbox handler has no database write RPC calls.
- Live browser/admin-role execution and actual model/runtime tests remain outstanding.


## Virtual target effect preview v1

A manual preview panel is available from the batch skill area. It accepts a JSON virtual target fixture (HP/maximum HP, MP, attributes, shields, and effects) and previews the currently selected skill's effect components against a deep copy of that fixture.

Supported preview routes are deliberately limited:
- Direct damage: subtracts the explicit resolved amount from HP, clamped at zero.
- Direct healing: adds the explicit resolved amount, capped at max HP.
- Shield: appends an independent virtual shield entry.
- Attribute modifier: applies explicit STR/DEX/CON/INT/WIS/CHA/WIL/LUK deltas to the virtual attributes.
- Status removal: removes virtual effects by exact effect_key.
- DOT/HOT: appends a virtual periodic-effect record; this version does not advance rounds or tick it.

The preview is fail-closed: the selected skill and every component must have explicit execution_allowed=true and empty missing_fields arrays; the required parameter list from the effect definition must be present; unsupported routes stop the preview. It never auto-enables incomplete specs.

Important fidelity boundary:
- This is a browser-memory deterministic preview interpreter, not a production combat simulation and not proof that the live executor produces identical results.
- It does not roll dice, resolve hit/defense, calculate armor/resistance, consume shields, advance turns, check control restrictions, calculate death thresholds, or charge AP/MP.
- It does not call production spell/effect RPCs and does not write to Supabase.
- A future parity phase should extract shared pure rule functions or add a server-side rollback-only harness before claiming production-rule equivalence.

Verification:
- All three JavaScript script blocks passed syntax parsing.
- Static inspection confirmed the preview handler contains no database RPC, table write, or fetch calls.
- No approved live skill was available for end-to-end preview validation; no browser session was run.


## Production damage-rule regression checks and expression resolver v1.2

A database regression pass was run against the existing pure rule functions before extending the browser preview. It confirmed these current server-side calculation behaviors:

| Case | Input | Verified result |
|---|---|---|
| Physical damage | Raw 25, armor reduction 8 | Post-armor damage 17 |
| Elemental magic | Fire raw 25, no fire resistance sources | Post-resistance damage 25; no physical armor applied |
| Non-elemental magic | Raw 25 | Post-resistance damage 25; no physical armor applied |
| True damage | Raw 25, armor reduction 8 | Damage remains 25; shield bypass flag true |
| Percentage damage | 25% of current HP 30 | Raw damage 7.5 |
| Percentage damage | 50% of max MP 20 | Raw damage 10 |
| Attribute formula | STR*2+CON/2 with STR 10 and CON 12 | Result 26 |
| Luck preview | 2d20 total 18, reserve 20, adjustment +3 | Total 21, cost 3, reserve after 17; preview only |

The test uncovered a real compatibility defect in `private.ir_evaluate_damage_expression`: persisted character sheets store attribute keys in uppercase (STR, DEX, CON, INT, WIS, CHA, WIL, LUK), while the expression parser normalizes formula identifiers to lowercase before reading JSON keys. The instant-damage executor already builds a lowercase effective-attribute object, but the instance expression-roll path passes the stored uppercase object directly.

Fix applied to the shared database parser:
- Normalize incoming attribute-object keys to lowercase once after input validation.
- Preserve scalar and nested `{"value": ...}` attribute representations.
- Bump the returned resolver marker from `damage_expr_v1.1` to `damage_expr_v1.2`.
- The parser remains server-side; random dice generation remains server-side and unchanged.

Post-fix verification:
- Uppercase scalar attributes, lowercase scalar attributes, and uppercase nested-value attributes all resolved `STR*2+CON/2` to 26.
- Both existing character records with an attributes object successfully resolved `STR+CON`; both returned resolver marker `damage_expr_v1.2`.
- No character, encounter, dice-roll record, cast log, or effect row was written by these regression SELECTs.
- Migration records applied in Supabase: `normalize_damage_expression_attribute_keys` and `bump_damage_expression_resolver_v1_2`.

Scope limitation:
- These are direct database-function regression checks, not an authenticated browser-to-PostgREST end-to-end test.
- No approved executable skill currently exists in the catalogue, so the full spell preview path still cannot demonstrate a live approved skill.
- Damage calculation output is not the same as full damage settlement: equipment armor aggregation, shield consumption, HP/death updates, event logging, and effect scheduling remain in the trusted runtime executor and were not invoked by these tests.


## First spell and technique calculation integration pass

The current catalogue and runtime were audited before implementing more skills.

Catalogue status at the time of this pass:
- Spell specifications: 95 total (3 GM-only, 92 needs specification).
- Technique specifications: 42 total (all needs specification).
- No spec currently has `execution_allowed=true`; none is marked implemented.
- The published legacy technique catalogue contains 36 entries, including both damage and non-damage techniques.

An important mismatch was found between the technique calculator UI and the trusted production resolver:
- The UI previously calculated `B + floor(A × M) + dice`.
- The trusted server resolver `private.resolve_combat_technique_damage` calls `private.resolve_combat_damage_roll` with the published damage dice and fixed bonus. Its source note explicitly states that the primary-attribute coefficient is used for the attack check, not the damage calculation.
- The preview calculator was corrected to match the server rule: `D = B + damage dice`. The attribute and coefficient remain displayed as attack-check information, but no longer inflate the damage preview.

A separate spell formula calculator was added:
- Reads published spell data already loaded from Supabase.
- Uses the published formula fields `base_damage_bonus + INT × int_coefficient + damage_dice`.
- Displays the spell type so a number representing healing or shield strength is not mislabeled as damage.
- Rejects spells with no directly calculable fixed value, coefficient, or dice pool.
- Clearly labels itself as a formula preview only. It does not cast spells, deduct MP/AP, resolve targets, apply elemental resistance, armor, shields, status effects, or write combat logs.

The actual technique damage settlement RPC already exists and is server-authoritative: it checks a successful hit log, learned technique, published technique record, MP, and duplicate settlement; it rolls the damage dice server-side and applies armor, shield absorption, HP loss, incapacitation/death thresholds, and a damage event. The frontend exposes this GM damage settlement flow. This pass aligned the calculator with that production behavior rather than creating a competing damage formula.

Spell execution is not yet equivalent to technique execution:
- `cast_character_spell` currently deducts fixed MP/AP and creates cast/action logs.
- The separate spell damage runtime currently only previews DSL calculations; it does not apply typed damage to targets.
- A trusted spell target-resolution and typed damage settlement path is still required before direct-damage spells can be called fully implemented.
- Complex multi-element, multi-target, continuous, shield, healing, control, summon, and utility spells need their own validated runtime components; no such skill is automatically approved by this pass.

Verification:
- The three JavaScript script blocks in `index.html` passed syntax parsing after these changes.
- The code was inspected against the actual database function definitions and catalogue records.
- No live browser, authenticated GM, or active encounter E2E test was run.
- No spell, technique, character, combat log, HP, MP, or AP records were modified by the calculator update.

## First production spell-damage settlement pass (2026-12-08)

The existing `private.resolve_combat_spell_damage` runtime was replaced with an approved-spec, typed-damage settlement path. The existing public RPC name and arguments are preserved, so the current GM frontend call does not need a new endpoint.

Execution contract:
- The cast must have a pending `spell_cast_logs` row linked to a submitted `spellcasting` action log in the same active encounter.
- Only the encounter GM or an admin/super_admin can resolve it, and the target must be an active participant.
- The cast-time `spell_spec_snapshot` must identify a live `combat_effect_specs` spell row. The current row must still be marked `implemented`, have `mechanics.execution_allowed=true`, have no missing fields, and exactly match the snapshot mechanics. A later edit/revocation blocks stale casts.
- The approved DSL must validate and contain exactly one direct component with `trigger=on_hit`. Multi-component, effect-origin, multi-target, and ongoing spells fail closed and remain GM-resolved.
- Amount modes supported in this first runtime: fixed, dice/attribute formula, and percentage. Attribute formulas use the caster's effective attributes; percentage bases resolve against the target.
- Damage classes supported: physical, magic (with an explicit element, including non_elemental), and true damage.
- Physical damage applies equipment and GM-supplied armor reduction. Magic damage applies the target's elemental resistance and does not apply physical armor. True damage bypasses resistance, armor, and shields.
- Non-true damage consumes active shield effects in creation order, then applies HP loss, incapacitation/death thresholds, and damage-event logging. Damage-triggered control retests continue through the existing damage-event helper.
- The cast log is marked successful and the action log is marked `hit_damage_applied` in the same database transaction. Duplicate settlement is rejected by the existing pending/submitted state checks and the action log transition.

Security:
- Internal resolver remains SECURITY DEFINER with an empty fixed search_path.
- EXECUTE on the private resolver is revoked from PUBLIC/anon and granted to authenticated.
- Existing public wrapper remains SECURITY INVOKER. Database privilege checks confirmed authenticated can execute the public/private functions and anon cannot.
- No new table or paid service was introduced.

Verification performed:
- Supabase migration applied: `upgrade_spell_damage_runtime_to_approved_typed_dsl`.
- Synthetic DSL contract test passed for a one-component fire-magic hit formula (`INT*2+2d6`).
- Server expression evaluator test passed with INT=12 and a server-generated 2d6 result of 11, producing 35.
- Typed-damage function checks returned fire magic 20 with no resistance, non-elemental magic 20, and true damage 20 with shield bypass enabled.
- Function security/EXECUTE checks passed: authenticated=true, anon=false for both public and private resolver.
- Existing security advisor output showed unrelated pre-existing notices: private tables with RLS but no policies (INFO) and leaked-password protection disabled (WARN).

Important current limitation:
- The live catalogue still has 95 spell specs and 42 technique specs, with zero approved executable specs. Therefore this resolver is installed but deliberately cannot execute any existing spell until a specification is completed and independently approved.
- No authenticated browser-to-database combat encounter E2E was run. The tests above verify the DSL, formula, typed-damage helpers, function privileges, and fail-closed configuration; they do not claim a live spell cast was completed.
- The first runtime intentionally does not auto-implement or approve any spell. The next implementation passes are multi-component/area targeting, periodic damage, healing, shields, control, summons, and non-damage techniques.


## Frontend integration and fail-closed verification (2026-12-08)

The GM combat panel now uses the cast-time specification snapshot when deciding whether to display automatic direct-spell settlement:
- The pending-cast query now loads `spell_spec_snapshot`.
- The automatic settlement button is shown only for a snapshot identified as a spell, marked `implemented`, with `mechanics.execution_allowed=true`, an explicitly empty `missing_fields` array, and a `damage_dsl` contract, and only when the published spell type is `直接傷害`.
- Pending spells without that complete approved contract remain visible as GM-only manual adjudication items. The UI explicitly states that it will not roll damage or change target HP.
- Area, multi-target, multi-component, continuous, and other unresolved spell categories are not exposed through this single-target automatic button.
- The result dialog now displays the typed-damage resolver's actual response fields (damage class/element, raw damage, shield absorption, HP damage, HP before/after, incapacitation/death) instead of legacy formula fields that the current resolver does not return.
- The confirmation text now describes the approved snapshot and server-side typed-damage pipeline.

Verification:
- All three JavaScript blocks in `index.html` passed syntax parsing after the UI integration.
- Live catalogue check: 95 spell specs / 42 technique specs; approved implemented specs remain 0 / 0.
- A deliberately invalid spell snapshot passed to the preview helper returned `preview_only=true`, `ready_for_execution=false`, and identity/implementation/mechanics/DSL blockers.
- Typed-damage helper check: fire magic with no resistance returned 20 damage; true damage returned 20 and `bypass_shield=true`.
- Security and performance advisors were checked. Existing notices remain: 10 private tables have RLS enabled without policies (INFO), leaked-password protection is disabled (WARN), and existing unindexed-FK / policy / unused-index findings remain. No unrelated advisor findings were changed in this pass.
- No live browser session, authenticated GM action, active encounter, character HP/MP/AP, or spell-cast record was used or modified. The automatic resolver remains unavailable for all current catalogue spells until an administrator completes and approves at least one specification.


GM hit adjudication UI clarification:
- The direct-spell settlement card now requires the GM to tick an explicit confirmation that the target has already been judged hit under the scenario's hit/dodge rules.
- The card and confirmation dialog state that this resolver only handles post-hit damage; it does not perform an attack roll or resolve dodge. The GM must still adjudicate hit success, while the database enforces cast-time range and checks the obstacle map for line of sight.
- The GM must not use the direct-damage button to bypass the scenario's hit/defense process. Individual spells remain locked until their own specifications are completed and independently approved.
- All three frontend script blocks passed syntax parsing after this change.


## First direct-spell candidate inspected: 暗影箭

A published single-target direct-damage spell was selected as the first candidate for the next approval cycle:
- Source ID: `SPELL-SHD-005`
- Published source: shadow attribute, D rank, MP 6, range 10 m, no additional control effect.
- Published damage formula: `B(4) + INT × 1 + 2d6`.
- Candidate DSL (draft only; not written to the live spec and not executable):

```json
{
  "schema_version": "1.0",
  "components": [
    {
      "component_key": "direct_shadow_arrow",
      "trigger": "on_hit",
      "origin": "direct",
      "damage_class": "magic",
      "damage_element": "shadow",
      "amount": {
        "mode": "attribute_formula",
        "expression": "4+INT+2d6"
      }
    }
  ]
}
```

A synthetic, non-persistent database test validated this DSL and previewed it with INT 12. The test produced a raw preview of 23 (4 + 12 + a server-generated 2d6 result of 7), and shadow resistance with no sources left it at 23. The preview returned `preview_only=true` and `ready_for_execution=false`; it did not bind a real target or modify any character/combat data.

Server-side range and obstacle-based line-of-sight checks have since been added, and the GM hit-adjudication gate is in place. The candidate DSL is now saved to the live spec as rule version 2, but remains a draft with `implementation_status='needs_specification'`, `execution_allowed=false`, and unresolved review/E2E fields. It has not been submitted for approval or enabled. This preserves the independent admin review workflow.


## Server-enforced spell range and GM adjudication gate (2026-12-08)

The first server-side range-validation pass is now active in Supabase:

- Added nullable `public.spells.range_meters` with a positive-value constraint.
- Backfilled explicit numeric ranges only where the published spell description contains a clear `射程 N 公尺` expression. 14 published spells now have structured range data; spells without a clear structured range remain blocked from automatic settlement.
- The spell cast-time snapshot trigger now records `range_meters` alongside the approved skill-spec snapshot. Existing historical casts are not rewritten; casts without the field fail closed.
- The spell damage resolver now requires both GM adjudication flags and checks that caster and target have map coordinates in the same encounter. It calculates Euclidean grid distance using `combat_encounters.grid_cell_meters` and rejects targets beyond the cast-time range.
- The old four-argument public RPC has had EXECUTE revoked for PUBLIC, anon, and authenticated. A six-argument checked RPC is now the only authenticated public route; it requires `p_gm_hit_confirmed=true` and `p_line_of_sight_confirmed=true`, then sets transaction-local gates consumed by the private resolver.
- Frontend settlement now requires one GM checkbox confirming both a successful hit adjudication and clear line of sight, and passes both explicit booleans to the checked RPC.

Important limitation:
- At the time of this initial range-validation pass, the map had no obstacle table, so LOS was only GM-confirmed. This limitation was superseded by the later server-calculated LOS and map-obstacle implementation documented below. Range remains server-calculated from authoritative map positions.
- The GM remains responsible for resolving attack/dodge rules before using the damage settlement control.
- Range is captured at cast time. Editing the published spell range later does not retroactively change an existing cast's snapshot.

Verification:
- Trigger test: created a temporary table inside a transaction, invoked the actual snapshot trigger for `SPELL-SHD-005`, asserted the captured range equals 10 m, and rolled back the entire test transaction.
- Resolver compile/guard test: invoked the checked RPC with both flags true in a SQL context without an authenticated user; it reached the expected `請先登入。` guard, confirming the patched PL/pgSQL body compiles.
- Checked RPC negative test: both flags false were rejected with the expected GM-confirmation error.
- Privilege test: legacy four-argument RPC EXECUTE is false for authenticated; checked six-argument RPC EXECUTE is true for authenticated and false for anon.
- Distance calculation test: a 3-4-5 grid displacement at 2 m per cell resolves to exactly 10 m and is within a 10 m range.
- The 3 frontend JavaScript blocks pass syntax parsing after the checked-RPC update.
- No real encounter, character, HP/MP/AP, cast log, or live combat record was changed. The trigger test used only a temporary table and rolled back.

Database note:
- The live database changes were applied and verified directly. A formal Supabase CLI migration file has not yet been generated or linked to migration history in this pass.


GM pending-cast display now also loads and displays the published spell's structured range in the settlement card. This is informational only; the resolver uses the immutable cast-time snapshot, not the display value. The three frontend script blocks passed syntax parsing after this UI update.


## Server-calculated spell line of sight and GM map obstacle editor (2026-12-10)

The live database and combat map UI now include the first tile-based line-of-sight obstacle layer:

- Added `public.combat_map_obstacles`, keyed by encounter and 10×8 grid coordinate. Each row stores obstacle kind, independent `blocks_los` and `blocks_movement` flags, optional GM note, creator and timestamps. Existing obstacles default to `blocks_movement=false` so the earlier line-of-sight-only behavior is preserved.
- RLS is enabled. Authenticated participants can read obstacles only for encounters they belong to; only the encounter GM or an admin/super-admin can insert, update or delete. Anonymous access is revoked. The table is also registered in the `supabase_realtime` publication so the existing encounter subscription refreshes both GM and player maps when an obstacle changes.
- Added private `private.ir_combat_has_line_of_sight(uuid,integer,integer,integer,integer)`. It traces the tile-center segment with an integer Bresenham traversal, ignores caster and target endpoint tiles, and returns false when an intermediate tile has `blocks_los=true`.
- The private spell damage resolver now checks this server-side function after its authoritative range check. A client-supplied LOS confirmation is still required as an explicit GM adjudication signal, but it is no longer sufficient by itself: a blocking obstacle causes the database resolver to reject settlement.
- The GM combat map has separate edit modes for walls and line-of-sight-only obstacles. Walls set both flags; line-of-sight obstacles set only `blocks_los`. Both GM and player tactical-map views display obstacle types, and realtime refresh subscribes to obstacle changes.
- Movement now uses a server-side straight-line Bresenham path check. A wall blocks the move if it occupies any traversed tile; another combat unit also blocks traversal. Diagonal movement cannot squeeze past a blocked orthogonal corner. The frontend previews the same restrictions, but the database remains authoritative. This is still direct straight-line movement, not pathfinding; the GM/player must choose a clear destination reachable along that straight segment.
- Obstacles still do not grant cover bonuses, model height/elevation, or represent partial cover. The LOS and movement path algorithms are tile-based, not a full geometric supercover/3D model; complex corner intersections and elevation rules remain future work.

Verification and limitations:
- Confirmed the obstacle table exists, RLS is enabled, authenticated has table SELECT privilege, anon does not, and the table has separate participant-read and GM/admin-write policies.
- Confirmed the resolver definition contains the server-side LOS guard.
- Transactional LOS fixture asserted clear path, blocked intermediate tile, target endpoint ignored, and out-of-bounds rejection; transaction rolled back.
- Transactional movement-path fixture asserted clear path, wall blocks movement, LOS-only obstacle does not block movement, another unit blocks traversal, diagonal corner squeeze is rejected, and out-of-bounds coordinates are rejected. Transaction rolled back; no production encounter, character, HP/MP/AP, or cast record was modified.
- A separate transactional call through the public `move_combat_unit` RPC verified that a wall causes the server RPC to reject movement and that removing the wall allows the same move and updates the temporary unit position. The entire fixture rolled back, including AP and action-log writes.
- Frontend JavaScript blocks passed syntax parsing after adding obstacle rendering, realtime loading, and GM editing controls. No authenticated browser interaction test was performed.
- Existing spell auto-execution remains locked until an individual spell specification is reviewed and approved. The obstacle feature does not approve or enable any spell.
- The schema change was applied directly to the live database; a formal CLI migration file has not yet been generated or linked to migration history.


## Wall-aware movement and 暗影箭 draft saved (2026-12-10)

Movement and the first spell candidate progressed in the live project:

- Added `combat_map_obstacles.blocks_movement boolean not null default false`; existing LOS-only obstacle rows retain their prior behavior.
- The GM map editor now has separate wall and LOS-only modes. Wall rows set `blocks_los=true` and `blocks_movement=true`; LOS-only rows set `blocks_los=true` and `blocks_movement=false`.
- `private.ir_combat_has_clear_movement_path` performs a server-side straight-line Bresenham check. It rejects blocking wall tiles, other combat units along the path, diagonal corner squeezing past an occupied/blocked orthogonal neighbor, and out-of-bounds coordinates.
- `private.ir_move_combat_unit` now calls the path guard before spending AP or updating position. The public `move_combat_unit` RPC remains available to authenticated callers; direct execution of the private path helper is revoked.
- The tactical-map frontend previews the same wall/unit/corner restrictions. This is not A* or free-form pathfinding: movement remains a direct straight-line segment and the server is authoritative.
- Saved a draft for `SPELL-SHD-005` (暗影箭), spec UUID `569286ed-9892-481b-926f-2a4ca3428245`, rule version 2. The saved DSL has one `on_hit` direct magic component, shadow element, formula `4+INT+2d6`. The source spell remains D rank, MP 6, 10 m range, and no control effect.
- The save RPC forcibly set `execution_allowed=false` and retained `implementation_status='needs_specification'`. Two explicit missing fields remain: authenticated browser E2E and independent eight-point administrator review. No review case was submitted and no spell execution was enabled.

Verification:
- The movement helper passed transactional fixtures for clear movement, wall rejection, LOS-only nonblocking behavior, unit collision, diagonal corner rejection, and out-of-bounds rejection.
- A transaction called the actual public `move_combat_unit` RPC: wall-blocked movement was rejected; after removing the temporary wall, the move succeeded and updated the temporary position. The whole transaction rolled back, including AP and action-log writes.
- The persisted 暗影箭 DSL passed `private.ir_validate_damage_dsl` with `valid=true` and no DSL blockers. The full skill validator correctly remains `valid=false` because the unresolved fields remain and execution is disabled.
- Frontend script blocks 1–3 passed JavaScript syntax parsing after wall/LOS editor and movement-preview changes. No authenticated browser interaction test was performed.
- All database schema/function changes in this pass were applied directly; a formal Supabase CLI migration file has not yet been generated or linked to migration history.


## Spell damage DSL validation integrated into the skill validator (2026-12-10)

The shared `private.ir_validate_skill_execution_spec(uuid)` validator now also detects `mechanics.damage_dsl` on spell specs and runs `private.ir_validate_damage_dsl` as part of the same validation result. It returns a `damage_dsl_validation` object and appends a structured blocker when the DSL is invalid. Existing technique specs and spell specs without a damage DSL retain their prior validation path.

Verification:
- The saved 暗影箭 draft reports `damage_dsl_validation.valid=true` with no DSL blockers, while the overall spec remains invalid because execution is disabled and the two explicit review/E2E fields remain unresolved.
- A transaction temporarily replaced the formula identifier `INT` with unsupported `BOGUS`; the integrated validator returned `damage_dsl_invalid` and `component_1_expression_identifier_not_allowed`. The transaction was rolled back.
- Security advisor was rerun. It reported the same pre-existing private-schema RLS-without-policy INFO notices and leaked-password-protection WARN; no new finding was attributed to this validator update.


## Structured spell damage: legacy resolver guard (2026-12-16)

For a spell whose latest `combat_effect_specs` record contains `mechanics.damage_dsl`, the legacy manual-success and manual-damage RPCs are no longer allowed to resolve damage:

- `resolve_spell_cast(..., 'success', ...)` is rejected for that spell. The GM must use `resolve_combat_spell_damage`, which performs the approved DSL, cast-time snapshot, range, map LOS, typed mitigation, shield, HP, and damage-event checks.
- `record_spell_damage_batch` is rejected for that spell.
- `record_spell_effect(..., 'damage', ...)` is rejected for that spell. Non-damage effect recording remains available for other effect types.
- Spells without a latest structured damage DSL retain the legacy GM adjudication path.
- Failure adjudication remains available through `resolve_spell_cast(..., 'failure', ...)`.

Implementation details:
- Added private helper `private.ir_spell_uses_damage_dsl(text)`, SECURITY DEFINER with an empty search path; direct execution is revoked from PUBLIC, anon, and authenticated.
- The three public RPC wrappers apply the guard before delegating to their existing private implementations. Existing authenticated RPC grants are preserved.
- This is a server-side consistency guard, not approval of the spell. A DSL spell still requires the independent review, implementation status, empty missing-fields list, and explicit execution gate before automatic damage can resolve.

Verification:
- Confirmed `SPELL-SHD-005` (暗影箭) is detected as DSL-backed.
- Confirmed a published legacy spell (`SPELL-ARC-001`) is not detected as DSL-backed.
- Confirmed authenticated can still execute the three public RPCs, while authenticated cannot execute the private helper.
- Confirmed the public wrappers contain the guard and delegate to the original private functions.
- A logged-in browser end-to-end test has not yet been performed. The branch behavior of the guards has been verified by catalog inspection and helper queries, not by invoking the RPCs as a live GM account.


## Technique damage DSL validation groundwork (2026-12-16)

The shared skill-spec validator now recognizes `mechanics.damage_dsl` for both spell and technique sources. Technique DSL validation is intentionally narrower than spell DSL validation:

- Technique damage components must use `origin='direct'`, `damage_class='physical'`, and `trigger='on_hit'`.
- The common damage DSL validator still checks schema version, component structure, expression token allow-list, dice bounds and component keys.
- A technique carrying a structurally valid DSL still receives the blocker `technique_damage_dsl_runtime_not_connected`. This is deliberate: the existing technique damage resolver still reads the authoritative `techniques.damage_dice` and `base_damage_bonus` columns and has not yet been migrated to consume a cast/attack-time DSL snapshot.
- This validator extension does not enable a technique, change its live mechanics, or bypass independent review.

Verification:
- A transaction temporarily supplied MAR-001 with a direct physical `on_hit` DSL expression `1d4+1`; nested `damage_dsl_validation.valid` returned true. The overall spec remained blocked by draft status, execution disabled, missing review field, and the disconnected technique runtime blocker. The transaction was rolled back.
- A second transaction replaced the expression with `BOGUS+1`; the validator rejected it with `component_1_expression_identifier_not_allowed`. The transaction was rolled back.
- The validator explicitly rejects non-direct, non-physical, or non-`on_hit` technique components.
- No technique spec data, character data, combat log, HP, MP, or AP was modified persistently.


## Technique attack-time spec snapshot (2026-12-16)

The trusted technique attack resolver now captures the latest technique execution spec into the newly created `combat_action_logs.roll_data.technique_spec_snapshot` at attack submission. The snapshot records spec ID, source ID/name, rule version, implementation status, mechanics and capture time. The snapshot is captured only when a technique ID is supplied; ordinary attacks are unchanged.

This is a foundation for making damage settlement consume the exact rules version that was used when the attack was submitted. **The current technique damage resolver has not yet been migrated to consume this snapshot or technique damage DSL**, so this change alone does not complete that lifecycle.

Verification:
- Confirmed the private trusted attack resolver definition contains the snapshot capture.
- Confirmed the public-facing trusted attack RPC remains executable by authenticated and not anon; private helper functions remain inaccessible directly.
- Confirmed there are still 95 spell specs and 42 technique specs, with zero enabled execution specs in either category.
- Security advisor returned the same existing private-schema RLS-without-policy INFO notices and leaked-password-protection WARN.
- No live combat actions were created; no character HP/MP/AP or skill specs were changed.


## Canonical status registry linkage and runtime gate (2026-12-16)

The live database audit confirmed that spell and technique effect components reference the shared `public.combat_effect_definitions` catalogue through `effect_key`, while active runtime state is stored in `public.character_effects`. The registry contains 40 definitions after adding the explicit `movement_restriction` archetype used by the 焚空 source spec; this definition describes movement-only restriction and explicitly does not imply attack, spellcasting, dodge or reaction lockout.

The shared validator `private.ir_validate_skill_execution_spec(uuid)` was strengthened with a fail-closed runtime linkage audit:
- Every spell component with an `effect_key` must resolve to a canonical registry definition.
- A registry definition alone is not treated as a working executor.
- Control components are only considered routable for the currently implemented keys `freezing`, `ice_nova_root`, `paralysis`, and `stun`, and require a complete runtime contract (blocked actions, duration, resistance attribute/DC/formula, retest rule and stacking policy).
- Periodic effects must declare the existing supported DOT/HOT resolver contract; unsupported elemental/compound/area hazards remain blocked.
- Unsupported families such as defense mitigation, defense-check modifiers, action disruption, resource drain, compound effects and environmental hazards are explicitly blocked until a dedicated runtime exists.
- Technique effect components remain blocked because the current generic effect executors are bound to `spell_cast_logs`; techniques need an action-log-origin effect executor rather than reusing the spell path.

Verification against the live catalogue:
- 95 spell specs and 42 technique specs.
- 28 non-empty effect components are present; 27 originally referenced a registry key. The missing `movement_restriction` definition was added, and all 28 now have a registry entry.
- Validator result: 0/95 spell specs and 0/42 technique specs are currently valid for execution.
- Example blockers were verified for paralysis (萬鈞聖雷), ice-root (冰霜新星), environmental fire (焚空), armor penetration (穿甲箭), armor break (破甲居合), and defense break (破勢斬).
- `character_effects` currently contains 0 rows, so no live character status was created or altered.

This update does not enable any skill, approve any review, alter player resources, or claim that every status runtime is complete. The effect catalogue is now fully referenced by existing effect components, but the missing executor families and technique action-log bridge remain implementation work.


## Technique damage DSL runtime v1

A server-side technique damage DSL execution path is now installed for a deliberately narrow contract: exactly one direct, physical, `on_hit` component. Supported amount modes are fixed values, dice expressions, and attribute formulas. The evaluator reads attributes from the actor's effective server-side character stats and uses the existing secure damage-expression evaluator.

The technique damage resolver now consumes the attack-time `technique_spec_snapshot`, checks that the snapshot spec ID and rule version still match the currently approved spec, verifies the learned technique and actor state, enforces GM/authorized AI resolution, charges the existing MP cost, and delegates mitigation/HP/shield/death/event handling to the canonical damage resolver. It no longer reads legacy `techniques.damage_dice` or `base_damage_bonus` for damage calculation. The internal evaluator is not directly executable by client roles; the private resolver is callable by authenticated only through the existing public wrapper, and anon is denied.

The validator was updated so a technique with legacy damage dice cannot pass without a DSL; non-damage techniques and technique effect components remain blocked until their own action-log-origin executor is implemented. Candidate MAR-001 (直拳) was tested in a rollback-only transaction using a DSL derived from its existing 1D4 and +1 source values; the validator passed in that fixture. The transaction was rolled back, so no live spec or approval was created.

**Important limits:** This is runtime infrastructure, not a declaration that any technique is ready. No independent skill review records exist; 0/42 techniques currently have implementation status `implemented`, execution enabled, or validator approval. There has been no signed-in public RPC/browser E2E. Multi-hit, area, counters, stance/preparation, armor penetration, control/status, buffs, shields as technique-origin effects, summons and non-damage techniques remain blocked. DDL was applied directly to the database and still needs a reconciled Supabase CLI migration.


## Technique runtime v1.2 — supported contract

The current technique attack runtime supports only a narrow, validated contract:

- One direct physical `on_hit` damage DSL component, with fixed, dice or attribute-formula amount.
- Single target; explicit positive `range_meters`; `ap_cost=2`; explicit `weapon_requirement` (`unarmed` or `equipped_weapon`).
- Attack check adds `floor(effective_primary_attribute × attribute_coefficient)` plus technique proficiency and the matching equipped weapon bonus. The attribute coefficient is not added to damage.
- MP is paid when the attack action is created, not after a successful hit. A miss does not refund the cost.
- Attack-time snapshot is mandatory and contains source kind, spec ID, source ID, rule version, implementation status and mechanics.
- Normal, PvP and counter entry points capture source snapshots and payment data; damage resolution checks the same snapshot and idempotency marker.
- Technique-origin `movement_restriction` is supported as an on-hit effect. It is applied through `character_effects.source_action_log_id`, reduces movement efficiency for a bounded number of rounds, and affects movement AP cost. Unsupported technique-origin effect keys remain blocked by the validator.
- The weapon requirement checks an active equipped item whose published `items.weapon_category` matches the technique's allowed category.

Six candidates currently meet this contract: MAR-001 直拳, MAR-002 低踢, MAR-003 肘擊, PSM-001 棍擊, SP-001 直刺 and SWR-001 斜斬. The first three are unarmed; the latter three require published matching weapon items. There are currently zero published weapon items, so those three cannot yet be used in a live encounter.

### Review and activation boundary

All six candidates are `implemented`, `execution_allowed=true`, and pass the full validator. They are **not auto-executable** until an independent admin approves the exact submitted spec version. The submitter cannot approve their own review. The technique catalog now exposes each spec UUID and a submit-for-review button; the review queue retains the eight-item reviewer checklist. No review records have been created by automated development.

### Verification

Rollback-only tests passed for full MAR-002 damage and movement effect application, movement AP adjustment and expiry; attack-time MP prepayment; attack coefficient; range rejection; and weapon-category rejection. No signed-in browser/public RPC E2E was performed. The direct SQL DDL still needs a reconciled Supabase CLI migration.
