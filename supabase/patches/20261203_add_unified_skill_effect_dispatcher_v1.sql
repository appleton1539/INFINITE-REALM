-- Unified skill effect dispatcher v1.
-- It deliberately delegates to existing trusted resolvers; it does not duplicate
-- HP, shield, status, resistance, encounter, or GM authorization logic.
-- Currently supported: control (existing control resolver), dot, and hot.
-- Instant damage/heal, shield, status removal, and other families fail closed.


create or replace function public.apply_skill_effect_component(
  p_source_effect_spec_id uuid,
  p_cast_log_id uuid,
  p_target_character_id uuid,
  p_effect_key text
)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $function$
declare
  v_spec public.combat_effect_specs%rowtype;
  v_component jsonb;
  v_effect_family text;
  v_runtime_type text;
  v_dispatch_effect_key text;
begin
  if auth.uid() is null then
    raise exception '請先登入才能執行技能效果。';
  end if;
  if p_source_effect_spec_id is null
     or p_cast_log_id is null
     or p_target_character_id is null
     or p_effect_key is null
     or length(btrim(p_effect_key))=0 then
    raise exception '技能來源、施法紀錄、目標與效果識別碼皆為必要欄位。';
  end if;

  select * into v_spec
  from public.combat_effect_specs
  where id=p_source_effect_spec_id
  for share;
  if not found then
    raise exception '找不到技能效果來源規格。';
  end if;

  if v_spec.implementation_status is distinct from 'implemented'
     or v_spec.mechanics->>'execution_allowed' is distinct from 'true'
     or jsonb_typeof(v_spec.mechanics->'missing_fields') is distinct from 'array'
     or jsonb_array_length(v_spec.mechanics->'missing_fields')<>0 then
    raise exception '技能來源尚未完成實作審核，禁止執行。';
  end if;

  if jsonb_typeof(v_spec.mechanics->'effect_components') is distinct from 'array' then
    raise exception '技能來源缺少效果元件陣列。';
  end if;

  select e.value into v_component
  from jsonb_array_elements(v_spec.mechanics->'effect_components') e(value)
  where e.value->>'component_key'=p_effect_key
     or (e.value->>'component_key' is null and e.value->>'effect_key'=p_effect_key)
  limit 1;
  if v_component is null then
    raise exception '技能來源不包含指定效果元件。';
  end if;

  v_dispatch_effect_key := nullif(v_component->>'effect_key','');
  if v_dispatch_effect_key is null then
    raise exception '效果元件尚未指定可執行的 effect_key。';
  end if;

  select d.effect_family into v_effect_family
  from public.combat_effect_definitions d
  where d.effect_key=v_dispatch_effect_key
  limit 1;

  v_runtime_type := coalesce(
    v_component#>>'{runtime,effect_type}',
    v_component->>'effect_type'
  );

  if v_effect_family='control' or v_runtime_type='control' then
    return public.apply_combat_control_effect(
      p_source_effect_spec_id,p_cast_log_id,p_target_character_id,v_dispatch_effect_key
    );
  elsif v_runtime_type in ('dot','hot') then
    return public.apply_combat_effect_component(
      p_source_effect_spec_id,p_cast_log_id,p_target_character_id,v_dispatch_effect_key
    );
  else
    raise exception '此效果類型尚未接入通用執行器：family=%, runtime_type=%',
      coalesce(v_effect_family,'未定義'),coalesce(v_runtime_type,'未定義');
  end if;
end;
$function$;

revoke all on function public.apply_skill_effect_component(uuid,uuid,uuid,text) from public,anon;
grant execute on function public.apply_skill_effect_component(uuid,uuid,uuid,text) to authenticated;

