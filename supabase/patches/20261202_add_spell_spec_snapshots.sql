-- Server-captured immutable spell specification snapshot.
-- Snapshot capture is independent of the client and happens on INSERT.
alter table public.spell_cast_logs
  add column if not exists spell_spec_snapshot jsonb;

create or replace function private.ir_capture_spell_spec_snapshot()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare v_spec public.combat_effect_specs%rowtype;
begin
  if new.spell_spec_snapshot is not null then
    raise exception '施法規格快照由資料庫產生，不接受外部指定。';
  end if;
  select * into v_spec
  from public.combat_effect_specs
  where source_kind='spell' and source_id=new.spell_id
  order by updated_at desc limit 1;
  if found then
    new.spell_spec_snapshot := jsonb_build_object(
      'source_effect_spec_id',v_spec.id,'source_kind',v_spec.source_kind,
      'source_id',v_spec.source_id,'source_name',v_spec.source_name,
      'source_rank',v_spec.source_rank,'effect_key',v_spec.effect_key,
      'rule_version',v_spec.rule_version,'implementation_status',v_spec.implementation_status,
      'mechanics',v_spec.mechanics,'spec_updated_at',v_spec.updated_at,'captured_at',now()
    );
  end if;
  return new;
end;
$function$;

create or replace function private.ir_prevent_spell_snapshot_mutation()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if new.spell_spec_snapshot is distinct from old.spell_spec_snapshot then
    raise exception '施法規格快照建立後不可修改。';
  end if;
  return new;
end;
$function$;

drop trigger if exists trg_capture_spell_spec_snapshot on public.spell_cast_logs;
create trigger trg_capture_spell_spec_snapshot
before insert on public.spell_cast_logs
for each row execute function private.ir_capture_spell_spec_snapshot();

drop trigger if exists trg_prevent_spell_snapshot_mutation on public.spell_cast_logs;
create trigger trg_prevent_spell_snapshot_mutation
before update on public.spell_cast_logs
for each row execute function private.ir_prevent_spell_snapshot_mutation();

revoke all on function private.ir_capture_spell_spec_snapshot() from public, anon, authenticated;
revoke all on function private.ir_prevent_spell_snapshot_mutation() from public, anon, authenticated;

create or replace function private.ir_get_trusted_spell_damage_contract(p_cast_log_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_log public.spell_cast_logs%rowtype;
  v_snapshot jsonb;
  v_mechanics jsonb;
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
  if not found then return jsonb_build_object('ready_for_execution',false,'blockers',jsonb_build_array('cast_log_not_found')); end if;
  if v_log.resolution_status <> 'success' then return jsonb_build_object('ready_for_execution',false,'blockers',jsonb_build_array('cast_not_successful')); end if;
  v_snapshot := v_log.spell_spec_snapshot;
  if jsonb_typeof(v_snapshot) is distinct from 'object' then
    return jsonb_build_object('ready_for_execution',false,'blockers',jsonb_build_array('server_spell_spec_snapshot_missing'));
  end if;
  if v_snapshot->>'source_kind' <> 'spell' or v_snapshot->>'source_id' <> v_log.spell_id then
    return jsonb_build_object('ready_for_execution',false,'blockers',jsonb_build_array('spell_spec_snapshot_source_mismatch'));
  end if;
  v_mechanics := v_snapshot->'mechanics';
  if v_snapshot->>'implementation_status' <> 'implemented' then v_blockers := v_blockers || jsonb_build_array('spell_spec_not_implemented'); end if;
  if coalesce((v_mechanics->>'execution_allowed')::boolean,false) is not true then v_blockers := v_blockers || jsonb_build_array('spell_execution_gate_closed'); end if;
  if jsonb_typeof(v_mechanics->'missing_fields') is distinct from 'array'
     or jsonb_array_length(coalesce(v_mechanics->'missing_fields','[]'::jsonb)) > 0 then
    v_blockers := v_blockers || jsonb_build_array('spell_missing_fields');
  end if;
  v_components := v_mechanics->'effect_components';
  if jsonb_typeof(v_components) is distinct from 'array' then
    v_blockers := v_blockers || jsonb_build_array('effect_components_missing'); v_components := '[]'::jsonb;
  end if;
  for v_component in select value from jsonb_array_elements(v_components)
  loop
    if coalesce(v_component->>'damage_type','') = '' and coalesce(v_component->>'damage_class','') = '' then continue; end if;
    if jsonb_typeof(v_component->'missing_fields') = 'array' and jsonb_array_length(v_component->'missing_fields') > 0 then
      v_blockers := v_blockers || jsonb_build_array('component_missing_fields'); continue;
    end if;
    if coalesce((v_component->>'execution_allowed')::boolean,true) is not true then
      v_blockers := v_blockers || jsonb_build_array('component_execution_gate_closed'); continue;
    end if;
    v_class := lower(coalesce(v_component->>'damage_class','magic'));
    v_element := nullif(lower(coalesce(v_component->>'damage_element',v_component->>'damage_type')),'');
    if v_class not in ('physical','magic','true','percentage','effect') then v_blockers := v_blockers || jsonb_build_array('unsupported_damage_class'); continue; end if;
    if v_class='magic' and v_element is null then v_blockers := v_blockers || jsonb_build_array('magic_damage_element_missing'); continue; end if;
    if v_class='percentage' and (nullif(v_component->>'percentage_basis','') is null or nullif(v_component->>'percentage','') is null) then
      v_blockers := v_blockers || jsonb_build_array('percentage_damage_contract_incomplete'); continue;
    end if;
    if v_class='effect' and nullif(v_component->>'base_damage_class','') is null then
      v_blockers := v_blockers || jsonb_build_array('effect_base_damage_class_missing'); continue;
    end if;
    v_runtime := coalesce(v_component->'resolved_parameters',v_component->'runtime','{}'::jsonb);
    if jsonb_typeof(v_runtime) is distinct from 'object' then v_blockers := v_blockers || jsonb_build_array('component_runtime_not_object'); continue; end if;
    v_profiles := v_profiles || jsonb_build_array(jsonb_build_object(
      'component_key',coalesce(v_component->>'component_key',v_component->>'effect_key'),
      'damage_class',v_class,'damage_element',v_element,'runtime',v_runtime
    ));
  end loop;
  if jsonb_array_length(v_profiles)=0 then v_blockers := v_blockers || jsonb_build_array('no_executable_damage_components'); end if;
  return jsonb_build_object('ready_for_execution',jsonb_array_length(v_blockers)=0,
    'cast_log_id',p_cast_log_id,'spell_id',v_log.spell_id,
    'source_effect_spec_id',v_snapshot->>'source_effect_spec_id',
    'spec_rule_version',v_snapshot->'rule_version','snapshot_captured_at',v_snapshot->>'captured_at',
    'implementation_status',v_snapshot->>'implementation_status','profiles',v_profiles,'blockers',v_blockers,
    'note','Uses immutable server-captured spell spec snapshot; does not itself resolve runtime values or apply damage.');
end;
$function$;
revoke all on function private.ir_get_trusted_spell_damage_contract(uuid) from public, anon, authenticated;
