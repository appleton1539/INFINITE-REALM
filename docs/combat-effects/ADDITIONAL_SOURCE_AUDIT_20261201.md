# Additional combat effect source audit — 2026-12-01

This update records seven additional source specifications in `combat_effect_specs`. It does not implement them. Every listed source remains `needs_specification` and has `execution_allowed=false`.

## Confirmed distinctions

- **BOW-005 穿甲箭**: reduces only part of armor benefit; does not bypass all defense. Reduction, scope, duration and affected armor location remain unspecified.
- **KAT-006 破甲居合**: on-hit localized protection reduction after one preparation round; not total armor negation. Hit location, reduction amount, duration, stacking and interruption remain unspecified.
- **SWR-004 破勢斬**: reduces defense and/or block efficiency on hit. Numeric reduction, duration, dodge interaction, stacking and resistance remain unspecified.
- **MAR-007 鐵布衫**: physical damage mitigation only. It does not mitigate spell damage or special penetration effects. Formula, duration, action cost and stacking remain unspecified.
- **SPELL-FIR-002 火焰射線**: continuous direct fire damage, not an individual burning status. Confirmed range 10m, width 0.5m, 5 MP per round, at most one damage event per target per round, formula `4 + INT + 2d6` rerolled each round, and cover blocks it. Channel duration, geometry and interruption remain unspecified.
- **SPELL-FIR-008 烽火連城**: persistent fire-wall hazard, not an individual burning status. Each wall is 5m long, 3m high, lasts 3 rounds, costs 18 MP, and crossing causes `INT × 4 + 5d10` fire damage, at most once per target per round. Trigger details and water/ice interaction remain unspecified.
- **SPELL-FIR-010 烈焰風暴**: persistent area fire damage, not an individual burning status. One-round casting, radius 4m, lasts 3 rounds, formula `INT × 4 + 5d10`, at most one damage event per target per round; losing concentration ends it at that round's end. Area geometry, tick timing and concentration procedure remain unspecified.

## Execution policy

Do not infer burning, freezing, paralysis, armor break, or defense bypass merely from an elemental damage type or descriptive flavor. A source may be executed only after all required fields are specified, its implementation status is explicitly changed through the approved implementation workflow, and the trusted server-side resolver has tests for its mechanics.
