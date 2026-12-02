-- Record the approved one-round Wet duration for Water Lock.
-- This is a specification-only change: it does not enable spell execution.
begin;

update public.combat_effect_specs
set mechanics =
  jsonb_set(
    mechanics,
    '{wet_status}',
    jsonb_build_object(
      'status_key', 'wet',
      'duration_rounds', 1,
      'application_timing', 'on_successful_water_lock_application',
      'expiry_rule', 'expires_with_water_lock_bind_at_end_of_same_round',
      'persists_after_bind', false,
      'effect_type', 'utility',
      'source_scoped', true
    ),
    true
  )
  || jsonb_build_object(
    'missing_fields',
    coalesce((
      select jsonb_agg(value)
      from jsonb_array_elements(
        case when jsonb_typeof(mechanics->'missing_fields') = 'array'
          then mechanics->'missing_fields' else '[]'::jsonb end
      ) as fields(value)
      where value <> '"individual wet status duration"'::jsonb
    ), '[]'::jsonb)
  )
where source_id = 'SPELL-WAT-002';

do $$
declare
  v_spec public.combat_effect_specs%rowtype;
begin
  select * into v_spec
  from public.combat_effect_specs
  where source_id = 'SPELL-WAT-002';

  if not found
     or v_spec.mechanics->'wet_status'->>'duration_rounds' <> '1'
     or v_spec.mechanics->'wet_status'->>'persists_after_bind' <> 'false'
     or v_spec.mechanics->'execution_allowed' <> 'false'
     or v_spec.implementation_status <> 'needs_specification' then
    raise exception 'Water Lock Wet duration contract verification failed';
  end if;
end;
$$;

commit;
