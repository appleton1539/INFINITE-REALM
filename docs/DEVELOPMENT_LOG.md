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
