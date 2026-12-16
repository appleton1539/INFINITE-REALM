# Spell and Technique Runtime Test Matrix

Last updated: 2026-12-16

## Readiness and authorization

| Case | Expected | Verification |
|---|---|---|
| Latest spec missing | Reject execution | Central readiness helper |
| implementation_status is not implemented | Reject execution | Central readiness helper |
| execution_allowed is false or missing | Reject execution | Central readiness helper |
| missing_fields missing or non-empty | Reject execution | Central readiness helper |
| Full spec validator returns invalid | Reject execution | Central readiness helper |
| No approved review record | Reject execution | Independent approval predicate |
| Reviewer is submitter | Reject execution | Independent approval predicate |
| Approved snapshot is not immediately previous version | Reject execution | Independent approval predicate |
| Authenticated directly calls private helper | Deny | Function privilege inspection |
| Anonymous directly calls private helper | Deny | Function privilege inspection |

## Guarded execution entry points

| Entry point | Guard present | Authenticated RPC grant | Browser E2E |
|---|---:|---:|---:|
| Player spell submission | Yes | Yes | Not run |
| NPC spell submission | Yes | Yes | Not run |
| Trusted technique attack | Yes | Yes | Not run |
| Trusted technique damage | Yes | Yes | Not run |

## Existing spell effect runtime families

| Family | Existing server foundation | Current limitation |
|---|---|---|
| Direct damage | Structured damage DSL resolver | 暗影箭 remains draft and unapproved |
| Shield | Dedicated shield executor | Requires approved complete runtime component |
| Control | Dedicated control executor | Only explicitly supported control keys and resistance contracts |
| DOT/HOT | Character effect rows and encounter tick executor | Only explicit generic non-elemental DOT / HOT runtime contracts |
| Attribute changes | Effective-attribute aggregation exists | Each modifier needs a complete, validated component contract |
| Remove status | Dedicated removal helper exists | Requires explicit component parameters and authorization |
| Summon | Summon registry/lifecycle foundation exists | Full skill-to-summon lifecycle and targeting still require verification |
| Spatial / utility / rule interference | No generic safe executor | Must use dedicated, explicit per-family contracts |

## Technique runtime gaps

- The existing trusted attack resolver reads learned status, proficiency and equipment bonuses, but does not yet enforce every technique's weapon category, reach/range, stance, charge, interruption, area shape, multi-hit sequence or reaction trigger.
- The existing direct damage resolver uses legacy technique catalogue fields and is not a substitute for a complete technique effect contract.
- Generic spell effect executors are tied to spell cast logs and reject technique source specs. A separate technique-origin effect pipeline is required.
- No test should activate a technique based only on its display name or free-text description.

## Test status

This matrix records verified database guard presence and privilege boundaries. It does not claim browser E2E, two-player realtime testing, or complete end-to-end skill execution.
