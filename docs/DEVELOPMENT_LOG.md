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
