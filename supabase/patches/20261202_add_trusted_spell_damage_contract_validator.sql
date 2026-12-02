-- Read-only trusted spell damage contract validator.
-- Does not mutate combat state or apply damage. Execution remains fail-closed.
create or replace function private.ir_get_trusted_spell_damage_contract(p_cast_log_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_log public.spell_cast_logs%rowtype;
  v_spec public.combat_effect_specs%rowtype;
  v_components jsonb;
  v_component jsonb;
  v_profiles jsonb := '[]'::jsonb;
  v_blockers jsonb := '[]'::jsonb;
  v_class text;
  v_element text;
  v_runtime jsonb;
begin
  if auth.uid() is null then raise exception '請先登入。'; end if;

  select * into v_log from public.spell_cast_logs where id=p_cast_log_id;
  if not found then
    return jsonb_build_object('ready_for_execution',false,'blockers',jsonb_build_array('cast_log_not_found'));
  end if;
  if v_log.resolution_status <> 'success' then
    return jsonb_build_object('ready_for_execution',false,'blockers',jsonb_build_array('cast_not_successful'));
  end if;

  select * into v_spec from public.combat_effect_specs
  where source_kind='spell' and source_id=v_log.spell_id
  order by updated_at desc limit 1;
  if not found then
    return jsonb_build_object('ready_for_execution',false,'blockers',jsonb_build_array('trusted_spell_spec_not_found'));
  end if;

  v_blockers := v_blockers || jsonb_build_array('server_runtime_snapshot_missing');
  if v_spec.implementation_status <> 'implemented' then
    v_blockers := v_blockers || jsonb_build_array('spell_spec_not_implemented');
  end if;
  if coalesce((v_spec.mechanics->>'execution_allowed')::boolean,false) is not true then
    v_blockers := v_blockers || jsonb_build_array('spell_execution_gate_closed');
  end if;
  if jsonb_typeof(v_spec.mechanics->'missing_fields') is distinct from 'array'
     or jsonb_array_length(coalesce(v_spec.mechanics->'missing_fields','[]'::jsonb)) > 0 then
    v_blockers := v_blockers || jsonb_build_array('spell_missing_fields');
  end if;

  v_components := v_spec.mechanics->'effect_components';
  if jsonb_typeof(v_components) is distinct from 'array' then
    v_blockers := v_blockers || jsonb_build_array('effect_components_missing');
    v_components := '[]'::jsonb;
  end if;

  for v_component in select value from jsonb_array_elements(v_components)
  loop
    if coalesce(v_component->>'damage_type','') = ''
       and coalesce(v_component->>'damage_class','') = '' then continue; end if;

    if jsonb_typeof(v_component->'missing_fields') = 'array'
       and jsonb_array_length(v_component->'missing_fields') > 0 then
      v_blockers := v_blockers || jsonb_build_array('component_missing_fields'); continue;
    end if;
    if coalesce((v_component->>'execution_allowed')::boolean,true) is not true then
      v_blockers := v_blockers || jsonb_build_array('component_execution_gate_closed'); continue;
    end if;

    v_class := lower(coalesce(v_component->>'damage_class','magic'));
    v_element := nullif(lower(coalesce(v_component->>'damage_element',v_component->>'damage_type')),'');
    if v_class not in ('physical','magic','true','percentage','effect') then
      v_blockers := v_blockers || jsonb_build_array('unsupported_damage_class'); continue;
    end if;
    if v_class='magic' and v_element is null then
      v_blockers := v_blockers || jsonb_build_array('magic_damage_element_missing'); continue;
    end if;
    if v_class='percentage' and
       (nullif(v_component->>'percentage_basis','') is null or nullif(v_component->>'percentage','') is null) then
      v_blockers := v_blockers || jsonb_build_array('percentage_damage_contract_incomplete'); continue;
    end if;
    if v_class='effect' and nullif(v_component->>'base_damage_class','') is null then
      v_blockers := v_blockers || jsonb_build_array('effect_base_damage_class_missing'); continue;
    end if;

    v_runtime := coalesce(v_component->'resolved_parameters',v_component->'runtime','{}'::jsonb);
    if jsonb_typeof(v_runtime) is distinct from 'object' then
      v_blockers := v_blockers || jsonb_build_array('component_runtime_not_object'); continue;
    end if;

    v_profiles := v_profiles || jsonb_build_array(jsonb_build_object(
      'component_key',coalesce(v_component->>'component_key',v_component->>'effect_key'),
      'damage_class',v_class,'damage_element',v_element,'runtime',v_runtime
    ));
  end loop;

  if jsonb_array_length(v_profiles)=0 then
    v_blockers := v_blockers || jsonb_build_array('no_executable_damage_components');
  end if;
  return jsonb_build_object(
    'ready_for_execution',jsonb_array_length(v_blockers)=0,
    'cast_log_id',p_cast_log_id,'spell_id',v_log.spell_id,
    'source_effect_spec_id',v_spec.id,'implementation_status',v_spec.implementation_status,
    'profiles',v_profiles,'blockers',v_blockers,
    'note','Read-only validation only. Server-side cast runtime snapshot is currently absent, so execution is blocked.'
  );
end;
$function$;
revoke all on function private.ir_get_trusted_spell_damage_contract(uuid) from public, anon, authenticated;
