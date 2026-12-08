# Skill Specification Editor

## Purpose

Provide a reusable editor for the existing spell and combat-technique catalogue. The editor does not create a new custom executor per skill. It edits `public.combat_effect_specs` and selects reusable effect definitions from `public.combat_effect_definitions`.

## Website

Account → Administrator Review Center → **法術／戰技規格編輯器**.

The editor:
- Loads all spell and technique specs with their current mechanics and rule versions.
- Loads the shared effect definition catalogue, including each effect's family, description, required parameters, and prohibited interpretations.
- Allows editing the mechanics JSON and unresolved rule list.
- Offers an effect component builder which generates `component_key`, `effect_key`, `resolved_parameters`, `missing_fields`, optional trigger and executor route.
- Shows current components and allows removing a component.
- Saves a draft through a protected RPC.

## Draft save safety

`save_skill_spec_draft(spec_id, mechanics)`:
- Requires a signed-in GM, admin or super_admin profile.
- Only updates an existing spell/technique spec; source identity is immutable through this editor.
- Forces top-level `mechanics.execution_allowed=false`.
- Sets `implementation_status='needs_specification'`.
- Increments `rule_version`.
- Marks a pending review stale if the spec is edited after submission.
- Does not approve, publish or execute anything.

After editing, run the validator and submit a fresh review. A different administrator must independently approve it.

## Executor routing

The generic dispatcher currently supports:
- Control family → control effect executor.
- `shield` → shield executor.
- `modify_attribute` → attribute modifier executor.
- `remove_status` → status-removal executor.
- `summon` → summon executor.
- Explicit `effect_type`: `heal`, `damage`, `dot`, `hot`, `summon`, `remove_status`, or `shield`.

The validator now checks that a component declares a supported route (unless its effect definition is in the control family or uses one of the direct keys above), in addition to checking required parameters. It does not treat an effect definition as executable merely because it exists in the catalogue.

## Permissions and verification

- Public RPC wrappers are SECURITY INVOKER.
- Internal RPCs are SECURITY DEFINER with fixed empty search_path and role checks.
- Anonymous EXECUTE is revoked; authenticated EXECUTE is granted only to call wrappers.
- Direct EXECUTE on private helpers is revoked.
- The browser's three script blocks passed syntax parsing.
- Initial catalogue contains 95 spells and 42 techniques. None currently pass automatic execution validation; the editor intentionally does not auto-approve any of them.
- Live browser interaction and authenticated role-based save were not end-to-end tested in this turn.
