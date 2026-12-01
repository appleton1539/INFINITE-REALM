# Trusted combat effect executor — 2026-12-01

## Database entry points

- `public.apply_combat_effect_component(source_spec_id, cast_log_id, target_character_id, effect_key)`
- `public.tick_encounter_effects(encounter_id, phase)`

Public wrappers are SECURITY INVOKER and call SECURITY DEFINER implementations in the non-exposed `private` schema. Private functions pin `search_path = ''`, qualify relation names, check `auth.uid()`, and enforce GM/admin authorization. Anonymous and PUBLIC execution is revoked; authenticated execution is granted.

## Apply guardrails

The apply function does not accept player-supplied amount, duration, resistance roll, or arbitrary metadata. Runtime values are loaded from the exact source component and must pass all of these checks:

1. source kind is `spell`;
2. source is marked `implemented` and `mechanics.execution_allowed=true`;
3. source-level `missing_fields` is empty;
4. selected component exists and its `missing_fields` is empty;
5. matching shared `combat_effect_definitions` row exists;
6. every item in `required_parameters` is present as a key in component `runtime`;
7. runtime provides typed amount, integer duration, effect type, tick timing, stack policy, and an explicitly registered resolver;
8. cast log succeeded and `spell_id` matches the source specification;
9. cast log belongs to an active encounter; current user is that encounter's GM or an administrator; caster and target are active participants.

When runtime defines `resistance_attribute`, it must also define `resistance_dc`. The server rolls with `private.ir_secure_d20()`; no client-supplied roll or bonus is accepted. The attribute modifier uses the existing formula `floor((attribute - 10) / 2)`.

## Resolver scope (fail closed)

The first executor version intentionally accepts only:
- `generic_non_elemental_dot_v1` with `effect_type=dot` and `damage_type=non_elemental`;
- `generic_hot_v1` with `effect_type=hot`.

Control effects, elemental burning, fire zones, freezing, paralysis, armor break, penetration, defense bypass, shields, and other specialized effects are rejected until their dedicated mechanics are implemented. This prevents a generic HP tick from accidentally standing in for fire resistance, extinguishing, action restrictions, armor calculations, or defense rules.

A component must include a canonical `runtime` object, and all required parameters from the shared effect definition must appear in that object. The following is only a data-shape illustration, **not an approved Burning definition**:

```json
{
  "effect_key": "<approved_effect_key>",
  "missing_fields": [],
  "runtime": {
    "amount": 2,
    "damage_per_tick": 2,
    "tick_interval": "round",
    "duration_or_max_ticks": 2,
    "stack_policy": "refresh",
    "extinguish_conditions": [],
    "fire_resistance_interaction": "source-defined",
    "duration_rounds": 2,
    "effect_type": "dot",
    "tick_timing": "start_of_round",
    "resolver": "<registered_resolver>",
    "damage_type": "<approved_damage_type>"
  }
}
```

This is a placeholder data shape only. The resolver and damage type must match the approved effect's actual mechanics; Burning is fire damage and must not use a non-elemental resolver. A dedicated fire DOT resolver must be implemented before any burning source can be activated.

## Tick executor

- Phase is restricted to `start_of_round` or `end_of_round`.
- Encounter must be active; GM/admin authorization is checked.
- Round number is read from the database, not supplied by the caller.
- Each effect is row-locked and processed at most once per round (`last_tick_round`).
- Source kind/ID, implementation flag, component runtime, effect key, effect type, resolver, amount and tick phase are revalidated before ticking.
- DOT consumes active shields first, then reduces HP; HP is clamped at the established death threshold `-CON`.
- HOT restores HP up to max HP.
- Other effect types are rejected; no generic path applies control or defense mechanics.
- Expired, missing-target, or dead-target effects are not reactivated.

## Current activation state

No existing source specification is marked `implemented` with a supported canonical runtime. The new apply function therefore rejects the currently pending source specifications. This is intentional fail-closed behavior.

Target-turn timing, movement restrictions, frozen action blocks, paralysis action restrictions, armor reduction, armor/shield penetration, defense bypass, technique-source support, and full attack-pipeline integration remain future work.

## Verification performed

- Both private functions and public wrappers exist in the live database.
- ACL inspection: anonymous cannot execute; authenticated can call the public wrappers.
- Test call using an existing incomplete spell source was rejected by the incomplete-specification guard.
- Test call using a nonexistent encounter was rejected.
- Security Advisor continues to report the pre-existing leaked-password-protection warning only.
- Performance Advisor continues to report existing project-wide FK-index, unused-index and RLS-policy warnings. No browser or multiplayer E2E test is claimed.
