-- Read-only validator for Wet-related source contracts.
-- It never writes character effects, changes spell readiness, or enables a spell.
create or replace function private.ir_validate_wet_source_contract(p_source_id text)
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare
  v_spec public.combat_effect_specs%rowtype;
  v_wet_definition_exists boolean;
  v_references_wet boolean;
  v_missing jsonb;
  v_declared_execution_allowed boolean;
  v_ready boolean;
  v_reasons text[] := array[]::text[];
begin
  if p_source_id is null or btrim(p_source_id) = '' then
    return jsonb_build_object('valid', false, 'source_id', p_source_id, 'error', 'source_id_required', 'can_execute', false);
  end if;

  select * into v_spec
    from public.combat_effect_specs
   where source_id = p_source_id;

  if not found then
    return jsonb_build_object('valid', false, 'source_id', p_source_id, 'error', 'source_spec_not_found', 'can_execute', false);
  end if;

  select exists (
    select 1 from public.combat_effect_definitions d
     where d.effect_key = 'wet'
       and d.effect_family = 'utility'
       and d.mechanics->>'status_key' = 'wet'
       and d.mechanics->>'effect_type' = 'utility'
       and d.mechanics->>'source_scoped' = 'true'
  ) into v_wet_definition_exists;

  v_references_wet := coalesce(v_spec.mechanics::text ilike '%wet%', false);
  v_missing := case
    when jsonb_typeof(v_spec.mechanics->'missing_fields') = 'array' then v_spec.mechanics->'missing_fields'
    else '[]'::jsonb
  end;

  -- Compare JSONB directly to avoid exceptions from malformed boolean-like strings.
  v_declared_execution_allowed := v_spec.mechanics->'execution_allowed' = 'true'::jsonb;

  if not v_wet_definition_exists then
    v_reasons := array_append(v_reasons, 'wet_effect_definition_missing_or_invalid');
  end if;
  if not v_references_wet then
    v_reasons := array_append(v_reasons, 'source_spec_does_not_reference_wet');
  end if;
  if jsonb_array_length(v_missing) > 0 then
    v_reasons := array_append(v_reasons, 'source_spec_has_missing_fields');
  end if;
  if v_spec.implementation_status is distinct from 'ready' then
    v_reasons := array_append(v_reasons, 'implementation_status_not_ready');
  end if;
  if not v_declared_execution_allowed then
    v_reasons := array_append(v_reasons, 'execution_not_explicitly_allowed');
  end if;

  v_ready := v_wet_definition_exists
    and v_references_wet
    and jsonb_array_length(v_missing) = 0
    and v_spec.implementation_status = 'ready'
    and v_declared_execution_allowed;

  return jsonb_build_object(
    'valid', true,
    'source_id', v_spec.source_id,
    'source_name', v_spec.source_name,
    'effect_key', v_spec.effect_key,
    'implementation_status', v_spec.implementation_status,
    'wet_definition_exists', v_wet_definition_exists,
    'references_wet_contract', v_references_wet,
    'missing_fields', v_missing,
    'declared_execution_allowed', v_declared_execution_allowed,
    'can_execute', v_ready,
    'reasons', to_jsonb(v_reasons)
  );
end;
$$;

revoke all on function private.ir_validate_wet_source_contract(text) from public, anon, authenticated;
