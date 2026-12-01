# Trusted combat effect executor — 2026-12-01

## Implemented database entry points

- `public.apply_combat_effect_component(source_spec_id, cast_log_id, target_character_id, effect_key)`
- `public.tick_encounter_effects(encounter_id, phase)`

The public wrappers are SECURITY INVOKER. They call SECURITY DEFINER implementations inside the non-exposed `private` schema. Both private implementations pin `search_path = ''`, explicitly qualify relations, verify `auth.uid()`, and enforce GM/admin authorization. Anonymous and PUBLIC execution is revoked; authenticated execution is granted.

## Application guardrails

The apply function does not accept player-supplied amount, duration, resistance roll, or arbitrary metadata. It resolves all runtime values from the selected source specification and requires:

1. source kind is `spell`;
2. source is marked `implemented` and `mechanics.execution_allowed=true`;
3. source-level `missing_fields` is empty;
4. the selected component exists and has no `missing_fields`;
5. a shared `combat_effect_definitions` row exists;
6. component `runtime` provides numeric `amount`, numeric `duration_rounds`, `effect_type`, `tick_timing`, and `stack_policy`;
7. cast log succeeded and its `spell_id` matches the source specification;
8. cast log belongs to an active encounter; the current user is that encounter's GM or an administrator; caster and target are active participants.

If runtime defines `resistance_attribute`, it must also define `resistance_dc`. The server rolls using `private.ir_secure_d20()`; no client-supplied roll or bonus is accepted. Attribute modifier follows the existing rule `floor((attribute - 10) / 2)`.

## Runtime component contract

A source component becomes executable only after all narrative and missing-field checks are completed and the component has a canonical `runtime` object, for example:

```json
{
  "effect_key": "burning",
  "missing_fields": [],
  "runtime": {
    "amount": 2,
    "duration_rounds": 2,
    "effect_type": "dot",
    "tick_timing": "start_of_round",
    "stack_policy": "refresh"
  }
}
```

This example describes the required data shape only; it does not activate or define any existing skill. Numeric values must be grounded in that skill's approved source rules. Do not copy the example values into a source unless they are explicitly supported.

## Tick executor

- Phase is restricted to `start_of_round` or `end_of_round`.
- Encounter must be active and its GM/admin authorization is checked.
- Round number is read from the database, not supplied by the caller.
- Each effect is row-locked and processed at most once per round (`last_tick_round`).
- Source spec, implementation flag, component runtime, effect key, effect type, tick phase, and amount are revalidated before ticking.
- DOT consumes active shields first, then reduces HP; HP is clamped at the established death threshold `-CON`.
- HOT restores HP up to max HP.
- Other supported effect types receive duration processing only; their mechanical restrictions are not yet wired into action validation.
- Expired, missing-target, or dead-target effects are not reactivated.

## Current limitation

No existing combat effect source is marked `implemented` with a canonical `runtime` object yet. The new apply function therefore rejects all currently pending source specifications. This is intentional fail-closed behavior.

The tick function currently processes only source-linked effects with canonical runtime definitions. It does not yet process target-turn timing, movement restrictions, frozen action blocks, paralysis action restrictions, armor reduction, penetration, or defense bypass. Technique-source support and full attack-pipeline integration remain future work.

## Verification performed

- Both functions and public wrappers were created in the live database.
- Function ACL inspection confirms `anon` cannot execute; `authenticated` can call the public wrappers.
- Test call using an existing incomplete spell source was rejected with the expected incomplete-specification guard.
- Test call using a nonexistent encounter was rejected.
- Security Advisor continues to report the pre-existing leaked-password-protection warning only.
- Performance Advisor still reports existing project-wide FK-index, unused-index and RLS-policy warnings. No claim is made that browser or multiplayer E2E tests have passed.
