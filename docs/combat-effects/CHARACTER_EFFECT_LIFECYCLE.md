# Character effect lifecycle data model — 2026-12-01

## Purpose

Add typed columns to `public.character_effects` so a future trusted server-side resolver can track where an effect came from, how it stacks, when it ticks, and how resistance is resolved. This is schema groundwork, not an active effect engine.

## Added fields

| Field | Purpose |
|---|---|
| `effect_key` | FK to the shared `combat_effect_definitions` vocabulary |
| `source_effect_spec_id` | FK to the exact spell/technique source specification |
| `source_character_id` | Character that caused/applied the effect; nullable for environmental sources |
| `source_instance_id` | Correlates several effect components created by one cast/attack instance |
| `stack_count` | Bounded stack count (1–99) |
| `stack_policy` | `no_stack`, `refresh`, `replace`, `stack`, or `independent` |
| `tick_timing` | Explicit lifecycle point: target turn, round boundary, trigger, or none |
| `next_tick_round` | Next eligible round for periodic processing |
| `resistance_attribute` | One of STR/DEX/CON/INT/WIS/CHA/LUK/WIL |
| `resistance_dc` | Optional bounded resistance target |

## Security and compatibility

- All new source references are nullable so existing legacy effect rows remain valid.
- Existing RLS is unchanged: authenticated users have read access only through the existing owner/GM SELECT policy; no direct player INSERT/UPDATE/DELETE policy is added.
- These columns do not authorize the browser or AI to create effects. Only a future trusted resolver may populate them after validating the exact source specification.
- Existing `remaining_rounds`, `last_tick_round`, and `last_tick_at` remain in place for compatibility.
- A row is not executable merely because it has an `effect_key`; its source record must be fully specified, marked implemented, and supported by tested server logic.

## Not implemented yet

No apply/tick/resist/expire RPC was added in this change. No combat damage pipeline was changed. Existing effect rows were not rewritten or backfilled.
