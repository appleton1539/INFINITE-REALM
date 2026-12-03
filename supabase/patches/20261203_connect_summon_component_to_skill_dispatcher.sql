-- Connect the summon component to the generic skill effect dispatcher.
insert into public.combat_effect_definitions(
  effect_key,effect_name,effect_family,definition,mechanics,
  required_parameters,prohibited_interpretations,definition_version,updated_at
) values (
  'summon','召喚','summon',
  '建立受技能規格限制的 NPC 實體，並將其登記到來源召喚效果與目前戰鬥。',
  '{"lifecycle":"source_effect","registration":"summoned_entities","npc_template":"published_npc_template_v1"}'::jsonb,
  array['source_cast_log_id','source_effect_spec_id','template_entry_id','max_summons','side','duration_rounds']::text[],
  array['AI_generated_character_json','unpublished_template','ownerless_arbitrary_character','unbounded_summon_count']::text[],
  1,now()
) on conflict(effect_key) do nothing;

CREATE OR REPLACE FUNCTION private.ir_apply_summon_component_trusted(p_source_effect_spec_id uuid, p_cast_log_id uuid, p_target_character_id uuid, p_component_key text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid:=auth.uid(); v_role text;
  v_cast public.spell_cast_logs%rowtype; v_spec public.combat_effect_specs%rowtype;
  v_enc public.combat_encounters%rowtype; v_component jsonb; v_runtime jsonb;
  v_template_entry_id uuid; v_max_summons integer; v_duration_rounds integer; v_side text;
  v_effect_id uuid; v_existing public.character_effects%rowtype;
  v_results jsonb:='[]'::jsonb; v_result jsonb; i integer;
begin
  if v_user is null then raise exception '請先登入才能執行召喚。'; end if;
  if p_source_effect_spec_id is null or p_cast_log_id is null or p_target_character_id is null or nullif(btrim(p_component_key),'') is null then
    raise exception '召喚元件參數不完整。';
  end if;
  select role::text into v_role from public.profiles where id=v_user;
  select * into v_cast from public.spell_cast_logs where id=p_cast_log_id for update;
  if not found or v_cast.resolution_status<>'success' or v_cast.encounter_id is null then
    raise exception '來源施法尚未成功或未綁定戰鬥。';
  end if;
  if v_cast.character_id<>p_target_character_id then raise exception '召喚效果必須附著在施法者本身。'; end if;
  select * into v_spec from public.combat_effect_specs where id=p_source_effect_spec_id;
  if not found or v_spec.source_kind<>'spell' or v_spec.implementation_status<>'implemented'
     or coalesce((v_spec.mechanics->>'execution_allowed')::boolean,false) is not true
     or jsonb_typeof(v_spec.mechanics->'missing_fields') is distinct from 'array'
     or jsonb_array_length(v_spec.mechanics->'missing_fields')<>0 then
    raise exception '召喚技能規格尚未通過執行審核。';
  end if;
  select e.value into v_component
  from jsonb_array_elements(coalesce(v_spec.mechanics->'effect_components','[]'::jsonb)) e(value)
  where e.value->>'component_key'=p_component_key limit 1;
  if v_component is null
     or coalesce(v_component#>>'{runtime,effect_type}',v_component->>'effect_type')<>'summon'
     or coalesce(v_component->>'effect_key',v_component#>>'{runtime,effect_key}') is distinct from 'summon' then
    raise exception '技能規格中找不到對應的 summon 元件。';
  end if;
  v_runtime:=coalesce(v_component->'runtime','{}'::jsonb);
  if v_runtime->>'source_id' is distinct from v_spec.source_id then raise exception '召喚元件 source_id 與技能規格不符。'; end if;
  if nullif(v_runtime->>'template_entry_id','') is null then raise exception '召喚元件必須指定已發布 NPC 模板。'; end if;
  v_template_entry_id:=(v_runtime->>'template_entry_id')::uuid;
  if jsonb_typeof(v_runtime->'max_summons') is distinct from 'number'
     or (v_runtime->>'max_summons')::numeric<>trunc((v_runtime->>'max_summons')::numeric)
     or (v_runtime->>'max_summons')::integer not between 1 and 20 then
    raise exception '召喚元件 max_summons 必須是 1 至 20 的整數。';
  end if;
  v_max_summons:=(v_runtime->>'max_summons')::integer;
  if jsonb_typeof(v_runtime->'duration_rounds') is distinct from 'number'
     or (v_runtime->>'duration_rounds')::numeric<>trunc((v_runtime->>'duration_rounds')::numeric)
     or (v_runtime->>'duration_rounds')::integer not between 1 and 1000 then
    raise exception '召喚元件 duration_rounds 必須是 1 至 1000 的整數。';
  end if;
  v_duration_rounds:=(v_runtime->>'duration_rounds')::integer;
  v_side:=v_runtime->>'side';
  if v_side is null or v_side not in ('ally','enemy','neutral') then raise exception '召喚元件 side 必須是 ally、enemy 或 neutral。'; end if;
  if jsonb_typeof(v_cast.spell_spec_snapshot) is distinct from 'object'
     or v_cast.spell_spec_snapshot->>'source_effect_spec_id' is distinct from v_spec.id::text
     or v_cast.spell_spec_snapshot->>'source_id' is distinct from v_spec.source_id
     or v_cast.spell_spec_snapshot->>'rule_version' is distinct from v_spec.rule_version::text
     or v_cast.spell_spec_snapshot->'mechanics' is distinct from v_spec.mechanics then
    raise exception '施法時技能快照與目前召喚規格不一致。';
  end if;
  select * into v_enc from public.combat_encounters where id=v_cast.encounter_id for update;
  if not found or v_enc.status<>'active' or not (v_enc.gm_id=v_user or v_role in ('admin','super_admin')) then
    raise exception '只有該場戰鬥 GM 或管理員能結算召喚。';
  end if;
  if not exists(select 1 from public.combat_participants cp where cp.encounter_id=v_enc.id and cp.character_id=p_target_character_id and cp.is_active) then
    raise exception '召喚者不在目前戰鬥的有效參戰名單。';
  end if;
  select * into v_existing from public.character_effects
  where source_cast_log_id=v_cast.id and source_effect_spec_id=v_spec.id
    and character_id=p_target_character_id and effect_key='summon'
    and metadata->>'component_key'=p_component_key
  order by created_at,id limit 1 for update;
  if found then
    select coalesce(jsonb_agg(jsonb_build_object('summon_id',se.id,'summoned_character_id',se.summoned_character_id,'spawn_index',se.spawn_index,'side',se.side,'status',se.status) order by se.spawn_index),'[]'::jsonb)
    into v_results from private.summoned_entities se where se.source_effect_id=v_existing.id;
    return jsonb_build_object('success',true,'already_applied',true,'effect_id',v_existing.id,'effect_status',v_existing.status,'summons',v_results);
  end if;
  insert into public.character_effects(
    character_id,source_cast_log_id,source_spell_id,effect_name,effect_type,amount,remaining_rounds,
    metadata,status,created_by,last_tick_round,effect_key,source_effect_spec_id,source_character_id,
    source_instance_id,stack_count,stack_policy,tick_timing
  ) values(
    p_target_character_id,v_cast.id,v_cast.spell_id,v_spec.source_name,'summon',0,v_duration_rounds,
    jsonb_build_object('component_key',p_component_key,'template_entry_id',v_template_entry_id,'max_summons',v_max_summons,'side',v_side,'duration_rounds',v_duration_rounds,'termination_policy','dismiss_on_effect_end'),
    'active',v_user,v_enc.round_number,'summon',v_spec.id,p_target_character_id,v_enc.instance_id,1,'no_stack','end_of_round'
  ) returning id into v_effect_id;
  for i in 1..v_max_summons loop
    v_result:=private.ir_create_summoned_npc_from_template(v_effect_id,v_template_entry_id,p_component_key,i);
    v_results:=v_results||jsonb_build_array(v_result);
  end loop;
  return jsonb_build_object('success',true,'already_applied',false,'effect_id',v_effect_id,'effect_status','active','duration_rounds',v_duration_rounds,'summons',v_results);
end;
$function$
;

revoke all on function private.ir_apply_summon_component_trusted(uuid,uuid,uuid,text) from public,anon,authenticated;
grant execute on function private.ir_apply_summon_component_trusted(uuid,uuid,uuid,text) to authenticated;

CREATE OR REPLACE FUNCTION public.apply_skill_effect_component(p_source_effect_spec_id uuid, p_cast_log_id uuid, p_target_character_id uuid, p_effect_key text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_spec public.combat_effect_specs%rowtype; v_component jsonb; v_effect_family text; v_runtime_type text; v_dispatch_effect_key text;
begin
 if auth.uid() is null then raise exception '請先登入才能執行技能效果。'; end if;
 if p_source_effect_spec_id is null or p_cast_log_id is null or p_target_character_id is null or p_effect_key is null or length(btrim(p_effect_key))=0 then raise exception '缺少必要參數。'; end if;
 select * into v_spec from public.combat_effect_specs where id=p_source_effect_spec_id;
 if not found then raise exception '找不到技能效果來源規格。'; end if;
 if v_spec.implementation_status is distinct from 'implemented' or v_spec.mechanics->>'execution_allowed' is distinct from 'true'
  or jsonb_typeof(v_spec.mechanics->'missing_fields') is distinct from 'array' or jsonb_array_length(v_spec.mechanics->'missing_fields')<>0 then raise exception '技能來源尚未完成實作審核，禁止執行。'; end if;
 if jsonb_typeof(v_spec.mechanics->'effect_components') is distinct from 'array' then raise exception '缺少效果元件陣列。'; end if;
 select e.value into v_component from jsonb_array_elements(v_spec.mechanics->'effect_components') e(value)
 where e.value->>'component_key'=p_effect_key or (e.value->>'component_key' is null and e.value->>'effect_key'=p_effect_key) limit 1;
 if v_component is null then raise exception '技能來源不包含指定效果元件。'; end if;
 v_dispatch_effect_key:=nullif(v_component->>'effect_key','');
 v_runtime_type:=coalesce(v_component#>>'{runtime,effect_type}',v_component->>'effect_type');
 select d.effect_family into v_effect_family from public.combat_effect_definitions d where d.effect_key=v_dispatch_effect_key;
 if v_dispatch_effect_key='modify_attribute' then return private.ir_apply_attribute_modifier_trusted(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,'modify_attribute');
 elsif v_dispatch_effect_key='shield' or v_runtime_type='shield' then return public.apply_combat_shield_effect(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,'shield');
 elsif v_runtime_type='heal' then return private.ir_apply_instant_heal_trusted(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,p_effect_key);
 elsif v_runtime_type='damage' then return private.ir_apply_instant_damage_trusted(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,p_effect_key);
 elsif v_runtime_type='remove_status' or v_dispatch_effect_key='remove_status' then return private.ir_remove_status_effects_trusted(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,p_effect_key);
 elsif v_effect_family='control' or v_runtime_type='control' then return public.apply_combat_control_effect(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,v_dispatch_effect_key);
 elsif v_runtime_type in ('dot','hot') then return public.apply_combat_effect_component(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,v_dispatch_effect_key);
 elsif v_runtime_type='summon' or v_dispatch_effect_key='summon' then return private.ir_apply_summon_component_trusted(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,p_effect_key);
 else raise exception '此效果類型尚未接入通用執行器：family=%, runtime_type=%',coalesce(v_effect_family,'未定義'),coalesce(v_runtime_type,'未定義');
 end if;
end;
$function$
;

revoke all on function public.apply_skill_effect_component(uuid,uuid,uuid,text) from public,anon;
grant execute on function public.apply_skill_effect_component(uuid,uuid,uuid,text) to authenticated;
