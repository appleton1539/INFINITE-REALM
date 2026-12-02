-- Record only source-backed facts for Rain and Dispel Water.
-- Deliberately keep both spell specs disabled until all listed gaps are resolved.
update public.combat_effect_specs
set mechanics = jsonb_build_object(
  'mp_cost', 5,
  'effect_type', 'area_weather_and_wet_application',
  'execution_allowed', false,
  'source_contract', jsonb_build_object(
    'area', jsonb_build_object('shape', 'circle', 'radius_m', 5),
    'rain_duration_rounds', 3,
    'wet_application', jsonb_build_object(
      'target', 'creatures_within_area',
      'status_key', 'wet',
      'trigger_detail', 'Source text says creatures in the area gain wet; exact entry and refresh timing is unspecified.'
    ),
    'fire_interaction', jsonb_build_object(
      'spell_effect_multiplier', 0.8,
      'update_frequency', 'once_per_round'
    ),
    'ordinary_flame_interaction', jsonb_build_object(
      'extinguish_exposed_nonmagical_flames', true,
      'dispel_spell_itself', false
    )
  ),
  'missing_fields', jsonb_build_array(
    'individual wet status duration and expiry relative to rain ending',
    'whether wet applies immediately on cast, on entering area, or at a periodic area tick',
    'whether reapplication refreshes or creates an independent source record',
    'area persistence and exact round boundary semantics',
    'how fire spell effect reduction is calculated and applied across multi-component spells',
    'area placement, line of sight, obstruction, and target eligibility'
  )
),
updated_at = now()
where source_id = 'SPELL-WAT-004';

update public.combat_effect_specs
set mechanics = jsonb_set(
  mechanics || jsonb_build_object(
    'source_contract', jsonb_build_object(
      'targeting', jsonb_build_object(
        'shape', 'single_target',
        'status_scope', 'Character wet status only; does not remove water lock, freezing, or swamp states.'
      ),
      'removal', jsonb_build_object(
        'status_key', 'wet',
        'maximum_statuses_removed', 1,
        'out_of_combat_object_surface_wetness', true,
        'source_selection', 'not specified'
      )
    )
  ),
  '{missing_fields}',
  '[
    "spell range",
    "action point cost",
    "whether one wet source is selected deterministically when multiple independent wet sources exist",
    "whether object surface wetness uses a separate non-character world-state system",
    "whether status removal requires a check"
  ]'::jsonb
),
updated_at = now()
where source_id = 'SPELL-WAT-010';

-- Verify these source specs remain fail-closed.
do $$
begin
  if exists (
    select 1 from public.combat_effect_specs
    where source_id in ('SPELL-WAT-004', 'SPELL-WAT-010')
      and (implementation_status <> 'needs_specification'
        or coalesce((mechanics->>'execution_allowed')::boolean, false) is true)
  ) then
    raise exception 'Rain/Dispel Water source specs must remain disabled';
  end if;
end $$;
