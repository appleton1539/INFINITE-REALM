-- Internal fail-closed gate for source-defined combat effect execution.
-- No client role may call this helper directly. Trusted server-side RPCs may
-- call it after their own actor/encounter authorization checks.
create or replace function private.ir_get_executable_effect_component(
  p_spec_id uuid,
  p_component_key text
)
returns jsonb
language plpgsql
stable
set search_path to ''
as $function$
declare
  v_spec public.combat_effect_specs%rowtype;
  v_component jsonb;
  v_definition public.combat_effect_definitions%rowtype;
  v_required text;
  v_params jsonb;
begin
  if p_spec_id is null or p_component_key is null or length(btrim(p_component_key))=0 then
    raise exception '效果規格 ID 與元件識別碼不可空白。';
  end if;

  select * into v_spec
  from public.combat_effect_specs
  where id=p_spec_id;

  if not found then
    raise exception '找不到效果來源規格。';
  end if;

  if v_spec.implementation_status is distinct from 'implemented'
     or v_spec.mechanics->>'execution_allowed' is distinct from 'true' then
    raise exception '效果來源尚未通過實作審核，禁止執行。';
  end if;

  if jsonb_typeof(v_spec.mechanics->'effect_components') is distinct from 'array' then
    raise exception '效果來源缺少 effect_components 陣列。';
  end if;

  select item into v_component
  from jsonb_array_elements(v_spec.mechanics->'effect_components') as item
  where item->>'component_key'=p_component_key
  limit 1;

  if v_component is null then
    raise exception '找不到指定的效果元件。';
  end if;

  if v_component->>'execution_allowed' is distinct from 'true' then
    raise exception '此效果元件尚未獲准執行。';
  end if;

  if jsonb_typeof(v_component->'missing_fields') is distinct from 'array'
     or jsonb_array_length(v_component->'missing_fields') <> 0 then
    raise exception '效果元件仍有未完成欄位。';
  end if;

  if jsonb_typeof(v_component->'resolved_parameters') is distinct from 'object' then
    raise exception '效果元件缺少標準化 resolved_parameters。';
  end if;

  if nullif(v_component->>'effect_key','') is null then
    raise exception '效果元件缺少明確 effect_key，不可由分類或名稱推測。';
  end if;

  select * into v_definition
  from public.combat_effect_definitions
  where effect_key=v_component->>'effect_key';

  if not found then
    raise exception '效果元件引用了不存在的共用效果定義。';
  end if;

  v_params:=v_component->'resolved_parameters';
  for v_required in
    select jsonb_array_elements_text(v_definition.required_parameters)
  loop
    if not (v_params ? v_required)
       or v_params->v_required = 'null'::jsonb
       or (jsonb_typeof(v_params->v_required)='string' and length(btrim(v_params->>v_required))=0) then
      raise exception '效果元件缺少必要參數：%',v_required;
    end if;
  end loop;

  return jsonb_build_object(
    'spec_id',v_spec.id,
    'source_id',v_spec.source_id,
    'source_kind',v_spec.source_kind,
    'source_name',v_spec.source_name,
    'effect_key',v_definition.effect_key,
    'component_key',p_component_key,
    'resolved_parameters',v_params,
    'definition_version',v_definition.definition_version,
    'definition',v_definition.definition,
    'definition_mechanics',v_definition.mechanics,
    'prohibited_interpretations',v_definition.prohibited_interpretations
  );
end;
$function$;

revoke all on function private.ir_get_executable_effect_component(uuid,text) from public, anon, authenticated;
