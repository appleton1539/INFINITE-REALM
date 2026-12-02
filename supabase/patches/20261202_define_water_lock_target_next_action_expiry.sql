-- Record the approved Water Lock expiry boundary.
-- Specification only: this does not create effects or enable spell execution.
begin;

update public.combat_effect_specs
set mechanics =
  jsonb_set(
    jsonb_set(
      mechanics,
      '{duration,expiry_rule}',
      '"after_target_completes_next_action"'::jsonb,
      true
    ),
    '{wet_status,expiry_rule}',
    '"expires_with_water_lock_bind_after_target_completes_next_action"'::jsonb,
    true
  )
where source_id='SPELL-WAT-002'
  and mechanics->'execution_allowed'='false'::jsonb
  and implementation_status='needs_specification';

do $$
declare v public.combat_effect_specs%rowtype;
begin
  select * into v from public.combat_effect_specs where source_id='SPELL-WAT-002';
  if not found
     or v.mechanics#>>'{duration,expiry_rule}' <> 'after_target_completes_next_action'
     or v.mechanics#>>'{wet_status,expiry_rule}' <> 'expires_with_water_lock_bind_after_target_completes_next_action'
     or v.mechanics->'execution_allowed' <> 'false'::jsonb
     or v.implementation_status <> 'needs_specification' then
    raise exception 'Water Lock target-next-action expiry contract verification failed';
  end if;
end $$;

commit;
