# Spell Effect Execution Readiness Audit — 2026-12-08

## Purpose

This audit records why AI GM spell actions currently stop after a successful cast log and AP/MP deduction. It is not approval to enable any spell. A spell becomes executable only when its reviewed specification is complete and explicitly marked executable.

## Live database snapshot

Project: `rblbxkupztphkehhzojr`

Source: `public.combat_effect_specs`, filtered to `source_kind = 'spell'`.

| Current specification state | Count | Interpretation |
|---|---:|---|
| `needs_specification`, execution flag absent | 63 | Not reviewed to an executable standard; do not infer missing mechanics |
| `needs_specification`, `execution_allowed=false` | 29 | Explicitly blocked pending unresolved rules |
| `gm_only` | 3 | Requires GM adjudication; never auto-execute |
| **Total** | **95** | **0 executable** |

The executable predicate is all of:
- `implementation_status = 'implemented'`
- `mechanics.execution_allowed = true`
- `mechanics.missing_fields` is a JSON array with length zero

A null `missing_fields` value is not equivalent to an empty array.

## Runtime status

The generic dispatcher `public.apply_skill_effect_component` already routes reviewed effect components to existing trusted executors for damage, healing, shields, control, DOT/HOT, status removal and attribute modifiers. Those executors validate the immutable cast-time spec snapshot, cast log, encounter, participants, GM authorization, and idempotency.

However, no current spell spec satisfies the execution predicate. Therefore:
- A successful cast writes the spell and combat action logs and deducts the configured AP/MP.
- The AI Relay must not invent target selection, area geometry, resistance formulas, durations, damage, or status behavior.
- The AI GM may narrate the cast but must not claim that an unexecuted effect has been applied.
- A future automatic dispatcher must only process explicitly reviewed components and must preserve per-component idempotency.

## Examples of blocked mechanics

These examples illustrate why the system remains fail-closed; they are not recommendations to fill in the rules automatically.

| Spell | Existing unresolved details |
|---|---|
| 萬鈞聖雷 | Paralysis restrictions, CON resistance formula/DC, area geometry/LOS, and whether resistance affects damage |
| 熾雷光刃 | Burning resistance, paralysis duration, separate resistance interactions, and tick order |
| 火焰射線 | Concentration/interruption, per-round action, hit geometry, channel termination, multi-target rules |
| 冰霜新星 | CON resistance/DC, cold resistance interaction, and stacking |
| 水之鎖 | Runtime bind/Wet behavior is not implemented; despite an empty missing-fields array in its current row, its implementation status remains `needs_specification` and execution is not approved |
| 天國神判、萬咒皆終、三十又十九之死 | GM-only adjudication; no autonomous effect execution |

## Safe implementation sequence

1. Select one spell whose source rules are sufficiently explicit.
2. Record exact targeting, range, geometry/LOS, checks, resistance, duration, stacking, interruption, and tick timing. Mark unknown fields explicitly.
3. Implement or reuse the canonical effect runtime; do not add parallel status tables.
4. Add transactional and idempotency tests, including invalid target, unauthorized caster, missing snapshot, duplicate application, and rollback.
5. Only then set `implementation_status='implemented'`, `execution_allowed=true`, and an empty `missing_fields` array.
6. Verify the spell through a real active encounter before enabling it for normal play.

## Reproducible audit query

```sql
select
  implementation_status,
  coalesce(mechanics->>'execution_allowed', '(missing)') as execution_allowed,
  count(*) as spell_count
from public.combat_effect_specs
where source_kind = 'spell'
group by 1, 2
order by 1, 2;

select count(*) as executable_spell_count
from public.combat_effect_specs
where source_kind = 'spell'
  and implementation_status = 'implemented'
  and coalesce((mechanics->>'execution_allowed')::boolean, false)
  and jsonb_typeof(mechanics->'missing_fields') = 'array'
  and jsonb_array_length(mechanics->'missing_fields') = 0;
```

## Verification limits

This is a live metadata audit, not an end-to-end combat test. The database had no active combat encounter at audit time. No spell was enabled or modified by this audit.
