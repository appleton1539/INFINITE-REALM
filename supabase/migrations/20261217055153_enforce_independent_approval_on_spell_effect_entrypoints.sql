-- Make the read-only readiness assertion usable by authenticated entrypoint wrappers.
alter function private.ir_assert_skill_execution_ready(text,text) security definer;
revoke all on function private.ir_assert_skill_execution_ready(text,text) from public, anon;
grant execute on function private.ir_assert_skill_execution_ready(text,text) to authenticated;

create or replace function private.ir_assert_spell_spec_ready(p_spec_id uuid)
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_source_kind text;
  v_source_id text;
  v_ready_spec_id uuid;
begin
  if p_spec_id is null then
    raise exception '法術規格識別碼不可為空。';
  end if;
  select s.source_kind, s.source_id into v_source_kind, v_source_id
  from public.combat_effect_specs s where s.id = p_spec_id;
  if not found or v_source_kind is distinct from 'spell' then
    raise exception '指定規格不是有效的法術規格。';
  end if;
  v_ready_spec_id := private.ir_assert_skill_execution_ready('spell', v_source_id);
  if v_ready_spec_id is distinct from p_spec_id then
    raise exception '法術規格不是目前已核准的最新版本。';
  end if;
  return v_ready_spec_id;
end;
$function$;

revoke all on function private.ir_assert_spell_spec_ready(uuid) from public, anon;
grant execute on function private.ir_assert_spell_spec_ready(uuid) to authenticated;

create or replace function public.apply_skill_effect_component(
  p_source_effect_spec_id uuid,
  p_cast_log_id uuid,
  p_target_character_id uuid,
  p_effect_key text
)
returns jsonb
language plpgsql
set search_path = ''
as $function$
declare
  v_spec public.combat_effect_specs%rowtype;
  v_component jsonb;
  v_effect_family text;
  v_runtime_type text;
  v_dispatch_effect_key text;
begin
  if auth.uid() is null then raise exception '請先登入才能執行技能效果。'; end if;
  if p_source_effect_spec_id is null or p_cast_log_id is null
     or p_target_character_id is null or p_effect_key is null
     or length(btrim(p_effect_key)) = 0 then
    raise exception '缺少必要參數。';
  end if;
  select * into v_spec from public.combat_effect_specs where id = p_source_effect_spec_id;
  if not found then raise exception '找不到技能效果來源規格。'; end if;
  if v_spec.source_kind is distinct from 'spell' then
    raise exception '此入口只接受法術來源；戰技請使用戰技專用執行器。';
  end if;
  perform private.ir_assert_spell_spec_ready(p_source_effect_spec_id);
  if jsonb_typeof(v_spec.mechanics->'effect_components') is distinct from 'array' then
    raise exception '缺少效果元件陣列。';
  end if;
  select e.value into v_component
  from jsonb_array_elements(v_spec.mechanics->'effect_components') e(value)
  where e.value->>'component_key' = p_effect_key
     or (e.value->>'component_key' is null and e.value->>'effect_key' = p_effect_key)
  limit 1;
  if v_component is null then raise exception '技能來源不包含指定效果元件。'; end if;
  v_dispatch_effect_key := nullif(v_component->>'effect_key','');
  v_runtime_type := coalesce(v_component#>>'{runtime,effect_type}',v_component->>'effect_type');
  select d.effect_family into v_effect_family
  from public.combat_effect_definitions d where d.effect_key = v_dispatch_effect_key;

  if v_dispatch_effect_key = 'modify_attribute' then
    return private.ir_apply_attribute_modifier_trusted(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,'modify_attribute');
  elsif v_dispatch_effect_key = 'shield' or v_runtime_type = 'shield' then
    return public.apply_combat_shield_effect(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,'shield');
  elsif v_runtime_type = 'heal' then
    return private.ir_apply_instant_heal_trusted(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,p_effect_key);
  elsif v_runtime_type = 'damage' then
    return private.ir_apply_instant_damage_trusted(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,p_effect_key);
  elsif v_runtime_type = 'remove_status' or v_dispatch_effect_key = 'remove_status' then
    return private.ir_remove_status_effects_trusted(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,p_effect_key);
  elsif v_effect_family = 'control' or v_runtime_type = 'control' then
    return public.apply_combat_control_effect(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,v_dispatch_effect_key);
  elsif v_runtime_type in ('dot','hot') then
    return public.apply_combat_effect_component(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,v_dispatch_effect_key);
  elsif v_runtime_type = 'summon' or v_dispatch_effect_key = 'summon' then
    return private.ir_apply_summon_component_trusted(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,p_effect_key);
  else
    raise exception '此效果類型尚未接入通用執行器：family=%, runtime_type=%',
      coalesce(v_effect_family,'未定義'),coalesce(v_runtime_type,'未定義');
  end if;
end;
$function$;

create or replace function public.apply_combat_control_effect(
  p_source_effect_spec_id uuid,p_cast_log_id uuid,p_target_character_id uuid,p_effect_key text
)
returns jsonb language plpgsql set search_path = ''
as $function$
begin
  perform private.ir_assert_spell_spec_ready(p_source_effect_spec_id);
  return private.ir_apply_control_effect_trusted(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,p_effect_key);
end;
$function$;

create or replace function public.apply_combat_effect_component(
  p_source_effect_spec_id uuid,p_cast_log_id uuid,p_target_character_id uuid,p_effect_key text
)
returns jsonb language plpgsql set search_path = ''
as $function$
begin
  perform private.ir_assert_spell_spec_ready(p_source_effect_spec_id);
  return private.ir_apply_effect_component_trusted(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,p_effect_key);
end;
$function$;

create or replace function public.apply_combat_shield_effect(
  p_source_effect_spec_id uuid,p_cast_log_id uuid,p_target_character_id uuid,p_effect_key text
)
returns jsonb language plpgsql set search_path = ''
as $function$
begin
  perform private.ir_assert_spell_spec_ready(p_source_effect_spec_id);
  return private.ir_apply_shield_effect_trusted(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,p_effect_key);
end;
$function$;

create or replace function public.resolve_combat_spell_damage(
  p_action_log_id uuid,p_target_character_id uuid,p_armor_reduction numeric default 0,p_damage_note text default null
)
returns jsonb language plpgsql set search_path = ''
as $function$
declare v_snapshot jsonb; v_spec_id uuid;
begin
  select scl.spell_spec_snapshot into v_snapshot
  from public.spell_cast_logs scl where scl.combat_action_log_id = p_action_log_id;
  if not found or nullif(v_snapshot->>'source_effect_spec_id','') is null then
    raise exception '施法紀錄缺少法術規格快照。';
  end if;
  begin v_spec_id := (v_snapshot->>'source_effect_spec_id')::uuid;
  exception when invalid_text_representation then raise exception '法術規格快照識別碼格式錯誤。'; end;
  perform private.ir_assert_spell_spec_ready(v_spec_id);
  return private.resolve_combat_spell_damage(p_action_log_id,p_target_character_id,p_armor_reduction,p_damage_note);
end;
$function$;

create or replace function public.resolve_combat_spell_damage(
  p_action_log_id uuid,p_target_character_id uuid,p_armor_reduction numeric,p_damage_note text,
  p_gm_hit_confirmed boolean,p_line_of_sight_confirmed boolean
)
returns jsonb language plpgsql set search_path = ''
as $function$
declare v_snapshot jsonb; v_spec_id uuid;
begin
  if p_gm_hit_confirmed is not true or p_line_of_sight_confirmed is not true then
    raise exception 'GM 必須確認命中與視線暢通，才能結算法術傷害。';
  end if;
  select scl.spell_spec_snapshot into v_snapshot
  from public.spell_cast_logs scl where scl.combat_action_log_id = p_action_log_id;
  if not found or nullif(v_snapshot->>'source_effect_spec_id','') is null then
    raise exception '施法紀錄缺少法術規格快照。';
  end if;
  begin v_spec_id := (v_snapshot->>'source_effect_spec_id')::uuid;
  exception when invalid_text_representation then raise exception '法術規格快照識別碼格式錯誤。'; end;
  perform private.ir_assert_spell_spec_ready(v_spec_id);
  perform set_config('ir.spell_gm_hit_confirmed','on',true);
  perform set_config('ir.spell_gm_los_confirmed','on',true);
  return private.resolve_combat_spell_damage(p_action_log_id,p_target_character_id,p_armor_reduction,p_damage_note);
end;
$function$;
