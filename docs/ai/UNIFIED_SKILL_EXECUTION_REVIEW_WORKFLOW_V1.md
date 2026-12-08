# Unified Skill Execution Review Workflow

## Goal

Use one review and execution-readiness pipeline for both spells and combat techniques. Do not write one custom execution function per skill. Reuse the generic effect dispatcher and the existing trusted effect executors.

Supported source kinds:
- `spell`
- `technique`

## Architecture

1. **Skill specification** — `public.combat_effect_specs` stores source identity, rule version, mechanics, missing fields, execution flag and effect components.
2. **Shared effect catalogue** — `public.combat_effect_definitions` defines each reusable effect family and its required parameters.
3. **Generic validation** — `public.validate_skill_execution_spec(spec_id)` checks specification completeness and every declared component.
4. **Review queue** — `private.skill_execution_reviews` stores the submitted spec snapshot, checklist, decision, reviewer and validation report.
5. **Generic dispatcher** — `public.apply_skill_effect_component(...)` routes approved components to the existing damage, heal, shield, control, DOT/HOT, status-removal, attribute-modifier and summon executors.
6. **Trusted execution** — each existing executor rechecks cast/action log, encounter, participants, authorization, snapshot and idempotency.

## Review lifecycle

```text
Draft / needs_specification
        |
        v
GM or administrator submits review
        |
        v
Pending review (spec snapshot locked for comparison)
        |
        +---- changes_requested ---> edit spec ---> submit again
        |
        +---- rejected
        |
        +---- approved
                  |
                  v
       implementation_status=implemented
       mechanics.execution_allowed=true
       mechanics.missing_fields=[]
                  |
                  v
        Generic dispatcher may execute
```

A submitted spec changing before decision becomes `stale` and must be resubmitted. The submitter cannot approve their own submission. Only admin/super_admin can decide approval. GM/admin/super_admin may submit; GM may view the review queue.

## Required reviewer checklist

The reviewer must independently attest all eight fields as boolean true. These are stored separately from the submitter's checklist; the submitter cannot pre-check approval on the reviewer's behalf:

- `source_rules_confirmed`
- `action_costs_confirmed`
- `targeting_and_range_confirmed`
- `checks_and_resistance_confirmed`
- `effect_components_confirmed`
- `duration_and_stacking_confirmed`
- `edge_cases_tested`
- `rollback_and_idempotency_tested`

For an item that does not apply, the reviewer must still confirm that it is not applicable under the actual source rule; do not leave it blank.

## Automatic validation

The validator rejects:
- missing or null `missing_fields` (must be an empty JSON array)
- `execution_allowed` not explicitly true
- GM-only specs
- invalid component arrays
- component without a unique `component_key`
- component without explicit `effect_key`
- component not explicitly execution-enabled
- component with missing fields
- missing `resolved_parameters`
- effect key without a shared effect definition
- missing any parameter listed in `combat_effect_definitions.required_parameters`

A skill with no secondary effect components can still be reviewed when its base action is handled by an existing trusted combat resolver. A component with an unknown effect family cannot pass approval.

## RPC API

- `validate_skill_execution_spec(p_spec_id uuid)` — read-only validation report.
- `submit_skill_execution_review(p_spec_id uuid, p_checklist jsonb)` — create a pending review and snapshot.
- `list_skill_execution_reviews(p_status text)` — list queue; statuses: pending, approved, changes_requested, rejected, stale, all.
- `decide_skill_execution_review(p_review_id uuid, p_decision text, p_notes text, p_reviewer_checklist jsonb)` — approve, request changes, or reject. The independent reviewer checklist is mandatory for approval.

The review table is in the private schema, has RLS enabled, and has no direct grants to public roles. Submitter and reviewer checklists are stored separately. Public wrappers are SECURITY INVOKER. Private privileged functions use a fixed empty search_path and require authenticated profile roles.

## What this removes from future work

For a skill using an existing effect type, future work is data entry and review—not a new SQL function:
- Damage → existing typed damage resolver
- Healing → existing instant heal resolver
- Shield → existing shield resolver
- Control → existing control effect resolver
- DOT/HOT → existing periodic effect resolver
- Cleanse → existing status-removal resolver
- Attribute buff/debuff → existing attribute modifier resolver
- Summon → existing summon registration/runtime path

A genuinely new effect family still needs one shared executor and one effect definition. It is then reusable by any number of spells and techniques.

## Important limits

- The database review API, generic validator, and administrator review panel are implemented. The panel is under Account / Data Review; administrators can validate a spec UUID, submit it, inspect pending snapshots, complete the independent checklist, and approve/request changes/reject.
- Approval only enables specs that pass the generic validator. It does not magically implement unsupported mechanics.
- Some existing technique paths (for example direct weapon/technique damage) use their own trusted combat resolver; the review state still gates the general skill effect dispatcher.
- No existing spell or technique was automatically approved or modified during deployment.
- Live encounter execution tests remain unavailable while there are no active combat encounters.

## Initial database verification (2026-12-08)

- 95 spell specs and 42 technique specs were present.
- Existing sample specs correctly failed validation because `missing_fields` and/or `execution_allowed` were not explicitly complete.
- Anonymous EXECUTE: false for submit, decide and list RPCs.
- Authenticated EXECUTE: true; role checks run inside privileged functions.
- `private.skill_execution_reviews` has RLS enabled.
