-- Read-only validator for the Wet status source contracts.
-- This function never writes character effects and never enables a spell.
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
  v_missing jsonb;
  v_declared_execution_allowed boolean;
  v_ready boolean;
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
     where d.effect_key = 'wet' and d.effect_family = 'utility'
  ) into v_wet_definition_exists;

  v_missing := case
    when jsonb_typeof(v_spec.mechanics->'missing_fields') = 'array' then v_spec.mechanics->'missing_fields'
    else '[]'::jsonb
  end;
  v_declared_execution_allowed := coalesce((v_spec.mechanics->>'execution_allowed')::boolean, false);

  v_ready := v_wet_definition_exists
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
    'wet_definition_family_valid', v_wet_definition_exists,
    'missing_fields', v_missing,
    'declared_execution_allowed', v_declared_execution_allowed,
    'can_execute', v_ready,
    'reasons', to_jsonb(array_remove(array[
      case when not v_wet_definition_exists then 'wet_effect_definition_missing_or_invalid' end,
      case when jsonb_array_length(v_missing) > 0 then 'source_spec_has_missing_fields' end,
      case when v_spec.implementation_status <> 'ready' then 'implementation_status_not_ready' end,
      case when not v_declared_execution_allowed then 'execution_not_explicitly_allowed' end
    ], null))
  );
end;
$$;

revoke all on function private.ir_validate_wet_source_contract(text) from public, anon, authenticated;
