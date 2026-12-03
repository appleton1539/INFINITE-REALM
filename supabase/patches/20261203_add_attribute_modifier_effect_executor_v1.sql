-- INFINITE REALM attribute modifier effect executor v1
-- Applied to project rblbxkupztphkehhzojr on 2026-12-03.
insert into public.combat_effect_definitions
(effect_key,effect_name,effect_family,definition,mechanics,required_parameters,prohibited_interpretations,definition_version,updated_at)
values ('modify_attribute','屬性修正','attribute_modifier',
'在指定目標身上建立有期限的屬性修正效果。每次施加建立獨立紀錄，所有有效修正加總；不得修改角色基礎屬性。',
'{"aggregation":"sum_active_effects","storage":"character_effects.metadata.attribute_modifiers","stacking":"independent","expiry":"character_effects.remaining_rounds"}'::jsonb,
array['source_id','effect_type','attribute_modifiers','duration_rounds','stack_policy'],
array['不得推斷未列出的屬性','不得修改 characters.character_data.attributes','不得自行決定命中或抵抗','不得合併不同施加紀錄'],1,now())
on conflict (effect_key) do update set effect_name=excluded.effect_name,effect_family=excluded.effect_family,
definition=excluded.definition,mechanics=excluded.mechanics,required_parameters=excluded.required_parameters,
prohibited_interpretations=excluded.prohibited_interpretations,definition_version=excluded.definition_version,updated_at=now();

CREATE OR REPLACE FUNCTION private.ir_apply_attribute_modifier_trusted(p_source_effect_spec_id uuid, p_cast_log_id uuid, p_target_character_id uuid, p_effect_key text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
 v_user uuid:=auth.uid(); v_role text;
 v_spec public.combat_effect_specs%rowtype; v_log public.spell_cast_logs%rowtype;
 v_enc public.combat_encounters%rowtype; v_target public.characters%rowtype;
 v_component jsonb; v_runtime jsonb; v_mods jsonb; v_item record;
 v_type text; v_duration integer; v_effect_id uuid; v_count integer:=0;
begin
 if v_user is null then raise exception '請先登入。'; end if;
 if p_effect_key is distinct from 'modify_attribute' then raise exception '屬性修正執行器只接受 modify_attribute。'; end if;
 select role::text into v_role from public.profiles where id=v_user;
 if coalesce(v_role,'') not in ('gm','admin','super_admin') then raise exception '只有 GM 或管理員可以套用屬性修正。'; end if;

 select * into v_spec from public.combat_effect_specs where id=p_source_effect_spec_id for share;
 if not found or v_spec.source_kind<>'spell'
    or v_spec.implementation_status<>'implemented'
    or coalesce((v_spec.mechanics->>'execution_allowed')::boolean,false) is not true
    or jsonb_typeof(v_spec.mechanics->'missing_fields') is distinct from 'array'
    or jsonb_array_length(v_spec.mechanics->'missing_fields')<>0 then
   raise exception '屬性修正來源規格尚未完成實作審核。';
 end if;
 if jsonb_typeof(v_spec.mechanics->'effect_components') is distinct from 'array' then raise exception '來源規格缺少效果元件陣列。'; end if;
 select e.value into v_component from jsonb_array_elements(v_spec.mechanics->'effect_components') e(value)
 where e.value->>'effect_key'='modify_attribute' limit 1;
 if v_component is null or private.ir_jsonb_array_has_items_or_missing(v_component->'missing_fields') then
   raise exception '來源規格未提供完整屬性修正元件。';
 end if;
 v_runtime:=v_component->'runtime';
 if jsonb_typeof(v_runtime) is distinct from 'object' then raise exception '屬性修正 runtime 格式錯誤。'; end if;
 select * into v_item from public.combat_effect_definitions where effect_key='modify_attribute';
 if not found or exists(select 1 from unnest(v_item.required_parameters) rp
   where not (v_runtime ? rp) or jsonb_typeof(v_runtime->rp) is null or jsonb_typeof(v_runtime->rp)='null') then
   raise exception '屬性修正 runtime 缺少必要欄位。';
 end if;
 if v_runtime->>'source_id' is distinct from v_spec.source_id
    or v_runtime->>'effect_type' not in ('buff','debuff')
    or v_runtime->>'stack_policy' is distinct from 'independent'
    or jsonb_typeof(v_runtime->'duration_rounds') is distinct from 'number'
    or (v_runtime->>'duration_rounds')::numeric<>trunc((v_runtime->>'duration_rounds')::numeric)
    or jsonb_typeof(v_runtime->'attribute_modifiers') is distinct from 'object' then
   raise exception '屬性修正 runtime 欄位或策略不符合規格。';
 end if;
 v_type:=v_runtime->>'effect_type'; v_duration:=(v_runtime->>'duration_rounds')::integer;
 if v_duration<1 or v_duration>1000 then raise exception '持續回合必須介於 1 至 1000。'; end if;
 v_mods:=v_runtime->'attribute_modifiers';
 if (select count(*) from jsonb_object_keys(v_mods))<1 or (select count(*) from jsonb_object_keys(v_mods))>8 then raise exception '必須指定 1 至 8 項屬性修正。'; end if;
 for v_item in select key,value from jsonb_each(v_mods) loop
   if v_item.key not in ('STR','DEX','CON','INT','WIS','CHA','WIL','LUK')
      or jsonb_typeof(v_item.value) is distinct from 'number'
      or abs((v_item.value#>>'{}')::numeric)>100
      or (v_item.value#>>'{}')::numeric=0 then
     raise exception '屬性修正只接受八項正式屬性，數值範圍為 -100 至 100 且不可為 0。';
   end if;
   v_count:=v_count+1;
 end loop;

 select * into v_log from public.spell_cast_logs where id=p_cast_log_id for share;
 if not found or v_log.resolution_status<>'success' or v_log.spell_id<>v_spec.source_id or v_log.encounter_id is null then
   raise exception '只能從成功且與來源規格相符的施法紀錄建立屬性修正。';
 end if;
 select * into v_enc from public.combat_encounters where id=v_log.encounter_id for update;
 if not found or v_enc.status<>'active' then raise exception '戰鬥不存在或已結束。'; end if;
 if coalesce(v_role,'') not in ('admin','super_admin') and v_enc.gm_id<>v_user then raise exception '只有本場 GM 可以套用屬性修正。'; end if;
 if not exists(select 1 from public.combat_participants cp where cp.encounter_id=v_enc.id and cp.character_id=v_log.character_id and cp.is_active)
    or not exists(select 1 from public.combat_participants cp where cp.encounter_id=v_enc.id and cp.character_id=p_target_character_id and cp.is_active) then
   raise exception '施法者與目標都必須是本場有效參戰角色。';
 end if;
 select * into v_target from public.characters where id=p_target_character_id for update;
 if not found or coalesce((v_target.character_data#>>'{derived_stats,dead}')::boolean,false) then raise exception '目標角色不存在或已正式死亡。'; end if;

 insert into public.character_effects(
  character_id,source_cast_log_id,source_spell_id,effect_name,effect_type,amount,remaining_rounds,
  metadata,status,created_by,effect_key,source_effect_spec_id,source_character_id,source_instance_id,
  stack_count,stack_policy,tick_timing,next_tick_round,last_tick_round
 ) values (
  p_target_character_id,v_log.id,v_log.spell_id,v_spec.source_name,v_type,0,v_duration,
  jsonb_build_object('trusted_source_spec_id',v_spec.id,'effect_key','modify_attribute','attribute_modifiers',v_mods),
  'active',v_user,'modify_attribute',v_spec.id,v_log.character_id,
  coalesce(v_log.combat_action_log_id,v_log.id),1,'independent','none',v_enc.round_number,v_enc.round_number-1
 ) returning id into v_effect_id;

 return jsonb_build_object('success',true,'effect_id',v_effect_id,'effect_key','modify_attribute',
   'effect_type',v_type,'attribute_modifiers',v_mods,'duration_rounds',v_duration,'stack_policy','independent');
end;
$function$

revoke all on function private.ir_apply_attribute_modifier_trusted(uuid,uuid,uuid,text) from public,anon,authenticated;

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
 else raise exception '此效果類型尚未接入通用執行器：family=%, runtime_type=%',coalesce(v_effect_family,'未定義'),coalesce(v_runtime_type,'未定義');
 end if;
end;
$function$

revoke all on function public.apply_skill_effect_component(uuid,uuid,uuid,text) from public,anon;
grant execute on function public.apply_skill_effect_component(uuid,uuid,uuid,text) to authenticated;
