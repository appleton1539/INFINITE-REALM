# Trusted combat effect executor — 2026-12-01

## Database entry points

- `public.apply_combat_effect_component(source_spec_id, cast_log_id, target_character_id, effect_key)`
- `public.tick_encounter_effects(encounter_id, phase)`
- `public.apply_combat_control_effect(source_spec_id, cast_log_id, target_character_id, effect_key)`

The legacy `public.resist_character_control(effect_id, round_number, d20_roll)` endpoint retains its argument shape for front-end compatibility, but the database now ignores `d20_roll` and generates a fresh cryptographically secure D20 result server-side. The GM-only manual `create_character_effect` path is also hardened: it validates the blocked-action allowlist and ignores legacy `initial_roll` metadata, rolling on the server. A modified browser request therefore cannot choose either resistance result.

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

一般效果執行器仍拒絕 control effects、elemental burning、fire zones、armor break、penetration、defense bypass、shields 等專用效果。控制效果改由獨立的 `apply_combat_control_effect` 執行器處理，目前僅允許 `freezing`、`paralysis`、`stun`，且來源規格必須完整標記為 implemented。 This prevents a generic HP tick from accidentally standing in for fire resistance, extinguishing, action restrictions, armor calculations, or defense rules.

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

## Control effect executor

`apply_combat_control_effect` 不接受客戶端自填 blocked action、持續時間、抵抗結果或骰點。伺服器從來源元件 runtime 讀取設定，並驗證：

- effect key 僅允許 `freezing`、`paralysis`、`stun`；`bind`、`fear`、`slow`、`off_balance` 暫不支援。
- `blocked_actions`／`blocked_action_categories` 必須是非空陣列，只能包含 `all`、`movement`、`attack`、`spellcasting`、`reactions`。
- `duration_rounds` 必須是 1–100 的整數。
- 必須明確提供 `resistance_attribute`、`resistance_dc`，且公式只能是 `d20_plus_attribute_modifier_vs_dc`。
- `retest_rule` 必須明確指定 `each_round`，才能使用目前每回合抵抗流程。
- stack policy 僅支援 `no_stack`、`refresh`、`replace`。
- 施法紀錄、來源規格、active encounter、GM 權限與雙方參戰資格均由資料庫驗證。

抵抗骰由伺服器 `private.ir_secure_d20()` 產生，公式為 D20 + `floor((attribute - 10) / 2)` 對抗 DC。效果寫入 `character_effects.metadata.blocked_actions`；現有移動、攻擊、反應、施法與 AP 行動流程會在伺服器端檢查該欄位。回合推進時沿用 `resist_character_control`，成功抵抗或持續回合結束後解除效果。

這是有限支援範圍，不代表所有來源的冰凍、麻痺或暈眩都已可用；來源規格仍須逐筆補齊且明確選擇支援的 action categories 與每回合抵抗規則。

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

來源逐筆啟用測試、雙帳號瀏覽器 E2E、bind 的脫離檢定、fear 的強制行為、slow 的移動倍率、off_balance 的命中／防禦修正、armor reduction、armor/shield penetration、defense bypass、technique-source support remain future work.

## Verification performed

- Both private functions and public wrappers exist in the live database.
- ACL inspection: anonymous cannot execute; authenticated can call the public wrappers.
- Unauthenticated control-effect application was rejected by the login guard.
- ACL inspection confirmed `anon` cannot execute the new control RPC; `authenticated` can invoke the wrapper.
- The legacy client-provided resistance die is ignored; `private.resist_character_control` now calls `private.ir_secure_d20()` internally.
- The GM manual status creator now uses server-side D20 for initial control resistance, validates action categories, and strips the legacy `initial_roll` field.
- Test call using an existing incomplete spell source was rejected by the incomplete-specification guard.
- Test call using a nonexistent encounter was rejected.
- Security Advisor continues to report the pre-existing leaked-password-protection warning only.
- Performance Advisor continues to report existing project-wide FK-index, unused-index and RLS-policy warnings. No browser or multiplayer E2E test is claimed.

## GM frontend integration (2026-12-01)

The spell-resolution panel in `index.html` now queries only `combat_effect_specs` rows where `source_kind='spell'` and `implementation_status='implemented'`. For each successful spell cast it displays a source-bound control-effect selector only when the source spec explicitly has `execution_allowed=true`, an empty `missing_fields` array, and a complete component runtime for `freezing`, `paralysis`, or `stun`.

The GM enters the target character UUID and invokes `public.apply_combat_control_effect`. The browser does not submit duration, blocked actions, resistance DC, attribute, or a die result. If no source spec is enabled, the control selector and apply button remain disabled and the UI explains that no approved source is currently available. This is expected at present: 0 of 137 source specs are enabled.

The round-resistance UI also no longer generates a browser-side D20; it sends a compatibility placeholder while the database generates the actual secure roll.

The UI also includes `encounter_id` in its cast-log query and does not offer the apply action for a cast without an encounter. The RPC remains authoritative and rejects ended encounters even if a stale page still displays the cast.
