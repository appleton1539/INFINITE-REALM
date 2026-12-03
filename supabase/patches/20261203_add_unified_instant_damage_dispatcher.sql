-- Unified instant damage v1.
-- Damage is resolved through the existing typed-damage, shield, HP/death and event pipeline.
-- This version intentionally accepts integer fixed damage only; formula rounding is not approved.

insert into public.combat_effect_definitions
(effect_key,effect_name,effect_family,definition,mechanics,required_parameters,prohibited_interpretations,definition_version)
values
('damage','瞬間傷害','offense',
 '瞬間傷害在成功施法後，對指定參戰目標套用一次傷害。傷害類別決定元素抗性、護甲與護盾是否適用。',
 jsonb_build_object(
   'storage','spell_effect_resolutions',
   'application','one_time_after_successful_cast',
   'damage_classes',jsonb_build_array('physical','magic','true'),
   'physical_armor','sum_of_active_equipped_item_armor_reduction',
   'magic_resistance','use_existing_elemental_resistance_rules',
   'true_damage','bypasses_armor_resistance_and_shields',
   'shield_order','oldest_active_shield_first',
   'hp_and_death','existing_character_hp_and_death_threshold_rules',
   'event_log','private.combat_damage_events'
 ),
 array['source_id','amount','damage_class','damage_element_for_magic'],
 array['AI_supplied_armor_reduction','unapproved_damage_class','implicit_element','direct_hp_mutation_without_damage_event','unapproved_rounding'],
 1)
on conflict (effect_key) do update set
 effect_name=excluded.effect_name,effect_family=excluded.effect_family,
 definition=excluded.definition,mechanics=excluded.mechanics,
 required_parameters=excluded.required_parameters,
 prohibited_interpretations=excluded.prohibited_interpretations,
 definition_version=public.combat_effect_definitions.definition_version+1,
 updated_at=now();

create or replace function private.ir_apply_instant_damage_trusted(
 p_source_effect_spec_id uuid,p_cast_log_id uuid,p_target_character_id uuid,p_component_key text
) returns jsonb language plpgsql security definer set search_path=''
as $function$
declare
 v_user uuid:=auth.uid(); v_role text;
 v_spec public.combat_effect_specs%rowtype; v_cast public.spell_cast_logs%rowtype;
 v_enc public.combat_encounters%rowtype; v_component jsonb; v_runtime jsonb;
 v_data jsonb; v_amount numeric; v_class text; v_element text; v_marker text;
 v_equipment_armor numeric:=0; v_typed jsonb; v_post_armor numeric;
 v_bypass_shield boolean; v_remaining numeric; v_absorbed numeric:=0;
 v_shield public.character_effects%rowtype; v_take numeric;
 v_hp_before numeric; v_hp_after numeric; v_con numeric; v_hp_damage numeric;
 v_event jsonb;
begin
 if v_user is null then raise exception '請先登入。'; end if;
 select role::text into v_role from public.profiles where id=v_user;
 if coalesce(v_role,'') not in ('gm','admin','super_admin') then
   raise exception '只有本場 GM 或管理員可以套用瞬間傷害。';
 end if;
 if p_source_effect_spec_id is null or p_cast_log_id is null or p_target_character_id is null
    or nullif(btrim(p_component_key),'') is null then raise exception '缺少必要參數。'; end if;
 select * into v_spec from public.combat_effect_specs where id=p_source_effect_spec_id;
 if not found or v_spec.source_kind<>'spell' or v_spec.implementation_status<>'implemented'
    or coalesce((v_spec.mechanics->>'execution_allowed')::boolean,false) is not true
    or jsonb_typeof(v_spec.mechanics->'missing_fields') is distinct from 'array'
    or jsonb_array_length(v_spec.mechanics->'missing_fields')<>0 then
   raise exception '傷害來源規格尚未完成實作審核。';
 end if;
 select e.value into v_component from jsonb_array_elements(coalesce(v_spec.mechanics->'effect_components','[]'::jsonb)) e(value)
 where e.value->>'component_key'=p_component_key
    or (e.value->>'component_key' is null and e.value->>'effect_key'=p_component_key) limit 1;
 if v_component is null then raise exception '來源規格不存在指定傷害元件。'; end if;
 v_runtime:=v_component->'runtime';
 if jsonb_typeof(v_runtime) is distinct from 'object'
    or v_runtime->>'effect_type' is distinct from 'damage'
    or v_runtime->>'source_id' is distinct from v_spec.source_id
    or jsonb_typeof(v_runtime->'amount') is distinct from 'number'
    or jsonb_typeof(v_runtime->'damage_class') is distinct from 'string' then
   raise exception '傷害元件 runtime 欄位不完整或格式錯誤。';
 end if;
 v_amount:=(v_runtime->>'amount')::numeric;
 v_class:=lower(btrim(v_runtime->>'damage_class'));
 v_element:=nullif(lower(btrim(coalesce(v_runtime->>'damage_element',''))),'');
 if v_amount<0 or v_amount>1000000 or v_amount<>trunc(v_amount) then
   raise exception '第一版瞬間傷害只接受 0 至 1000000 的整數固定傷害；小數及公式需先定義取整規則。';
 end if;
 if v_class not in ('physical','magic','true') then raise exception '不支援的傷害分類。'; end if;
 if v_class='magic' and v_element is null then raise exception '魔法傷害必須明確指定元素。'; end if;
 if v_class<>'magic' and v_element is not null then raise exception '只有魔法傷害可以指定 damage_element。'; end if;
 if v_class='magic' and v_element not in ('non_elemental','fire','ice','lightning','water','earth','wind','light','dark','holy','shadow') then
   raise exception '不支援的魔法傷害元素。';
 end if;
 v_marker:='skill_component:'||p_component_key;
 select * into v_cast from public.spell_cast_logs where id=p_cast_log_id for update;
 if not found or v_cast.resolution_status<>'success' or v_cast.spell_id<>v_spec.source_id then
   raise exception '施法紀錄未成功，或與目前技能來源不符。';
 end if;
 if jsonb_typeof(v_cast.spell_spec_snapshot) is distinct from 'object'
    or v_cast.spell_spec_snapshot->>'source_effect_spec_id' is distinct from v_spec.id::text
    or v_cast.spell_spec_snapshot->>'source_kind' is distinct from 'spell'
    or v_cast.spell_spec_snapshot->>'source_id' is distinct from v_spec.source_id
    or v_cast.spell_spec_snapshot->>'rule_version' is distinct from v_spec.rule_version::text
    or v_cast.spell_spec_snapshot->>'implementation_status' is distinct from v_spec.implementation_status
    or v_cast.spell_spec_snapshot->'mechanics' is distinct from v_spec.mechanics then
   raise exception '施法時技能規格快照與目前已審核規格不一致，拒絕套用。';
 end if;
 if not exists(select 1 from public.spells s where s.id=v_spec.source_id and s.status='published') then
   raise exception '來源法術未發布或已失效。';
 end if;
 if v_cast.encounter_id is null then raise exception '施法紀錄未綁定戰鬥遭遇。'; end if;
 select * into v_enc from public.combat_encounters where id=v_cast.encounter_id for update;
 if not found or v_enc.status<>'active' then raise exception '戰鬥不存在或已結束。'; end if;
 if coalesce(v_role,'') not in ('admin','super_admin') and v_enc.gm_id<>v_user then
   raise exception '只有本場 GM 可以套用此傷害。';
 end if;
 if not exists(select 1 from public.combat_participants cp where cp.encounter_id=v_enc.id and cp.character_id=v_cast.character_id and cp.is_active) then
   raise exception '施法者不是本場有效參戰角色。';
 end if;
 if not exists(select 1 from public.combat_participants cp where cp.encounter_id=v_enc.id and cp.character_id=p_target_character_id and cp.is_active) then
   raise exception '目標不是本場有效參戰角色。';
 end if;
 if exists(select 1 from public.spell_effect_resolutions r where r.cast_log_id=p_cast_log_id
   and r.target_character_id=p_target_character_id and r.effect_type='damage' and r.effect_note=v_marker) then
   return jsonb_build_object('success',true,'already_applied',true,'effect_type','damage',
     'target_character_id',p_target_character_id,'amount',v_amount,'component_key',p_component_key);
 end if;
 select character_data into v_data from public.characters where id=p_target_character_id for update;
 if not found or v_data#>'{derived_stats}' is null then raise exception '目標角色不存在或缺少 derived_stats。'; end if;
 if private.character_is_dead(p_target_character_id) then raise exception '正式死亡角色不能成為傷害目標。'; end if;
 v_hp_before:=coalesce((v_data#>>'{derived_stats,current_hp}')::numeric,(v_data#>>'{derived_stats,HP,value}')::numeric,0);
 v_con:=greatest(1,coalesce((v_data#>>'{attributes,CON,value}')::numeric,(v_data#>>'{attributes,CON}')::numeric,10));
 if v_class='physical' then
   select coalesce(sum(i.armor_reduction),0) into v_equipment_armor
   from public.character_equipment ce
   join public.character_inventory ci on ci.id=ce.inventory_item_id and ci.status='active'
   join public.items i on i.id=ci.item_id where ce.character_id=p_target_character_id;
 end if;
 v_typed:=private.ir_calculate_typed_damage(v_data,v_class,v_element,v_amount,v_equipment_armor);
 v_post_armor:=(v_typed->>'post_armor_damage')::numeric;
 v_bypass_shield:=coalesce((v_typed->>'bypass_shield')::boolean,false);
 v_remaining:=v_post_armor;
 if not v_bypass_shield then
   for v_shield in select * from public.character_effects
    where character_id=p_target_character_id and effect_type='shield' and status='active' and amount>0
    order by created_at,id for update
   loop
     exit when v_remaining<=0;
     v_take:=least(v_remaining,v_shield.amount);
     update public.character_effects set amount=amount-v_take,
       status=case when amount-v_take<=0 then 'expired' else 'active' end,updated_at=now()
       where id=v_shield.id;
     v_remaining:=v_remaining-v_take; v_absorbed:=v_absorbed+v_take;
   end loop;
 end if;
 v_hp_after:=greatest(-v_con,v_hp_before-v_remaining);
 perform set_config('ir.allow_character_resource_change','on',true);
 update public.characters set character_data=jsonb_set(
   jsonb_set(jsonb_set(jsonb_set(character_data,'{derived_stats,current_hp}',to_jsonb(v_hp_after),true),
     '{derived_stats,incapacitated}',to_jsonb(v_hp_after<=0 and v_hp_after> -v_con),true),
     '{derived_stats,dead}',to_jsonb(v_hp_after<= -v_con),true),
     '{derived_stats,death_threshold}',to_jsonb(-v_con),true)
 where id=p_target_character_id;
 if private.character_is_dead(p_target_character_id) then perform set_config('ir.allow_lethal_spell_resolution','on',true); end if;
 v_hp_damage:=greatest(0,v_hp_before-v_hp_after);
 v_event:=private.ir_record_damage_event_and_retest(
   p_target_character_id,v_enc.id,'spell',v_cast.combat_action_log_id,p_cast_log_id,null,
   v_amount,v_post_armor,v_absorbed,v_hp_damage,v_hp_before,v_hp_after);
 insert into public.spell_effect_resolutions(cast_log_id,spell_id,target_character_id,effect_type,amount,effect_note,applied_by)
 values(p_cast_log_id,v_cast.spell_id,p_target_character_id,'damage',v_amount,v_marker,v_user);
 return jsonb_build_object('success',true,'already_applied',false,'effect_type','damage',
   'component_key',p_component_key,'target_character_id',p_target_character_id,
   'damage_class',v_class,'damage_element',v_element,'raw_damage',v_amount,
   'typed_damage',v_typed,'post_armor_damage',v_post_armor,
   'shield_absorbed',v_absorbed,'hp_damage',v_hp_damage,
   'hp_before',v_hp_before,'hp_after',v_hp_after,'damage_event',v_event);
end;
$function$;
revoke all on function private.ir_apply_instant_damage_trusted(uuid,uuid,uuid,text) from public,anon;
grant execute on function private.ir_apply_instant_damage_trusted(uuid,uuid,uuid,text) to authenticated;

-- Heal and damage both require the immutable cast-time snapshot created by
-- private.ir_capture_spell_spec_snapshot().
create or replace function private.ir_apply_instant_heal_trusted(
 p_source_effect_spec_id uuid,p_cast_log_id uuid,p_target_character_id uuid,p_component_key text
) returns jsonb language plpgsql security definer set search_path=''
as $function$
declare
 v_user uuid:=auth.uid(); v_spec public.combat_effect_specs%rowtype;
 v_cast public.spell_cast_logs%rowtype; v_component jsonb; v_runtime jsonb;
 v_amount numeric; v_marker text; v_result jsonb;
begin
 if v_user is null then raise exception '請先登入。'; end if;
 if p_source_effect_spec_id is null or p_cast_log_id is null or p_target_character_id is null
    or nullif(btrim(p_component_key),'') is null then raise exception '缺少必要參數。'; end if;
 select * into v_spec from public.combat_effect_specs where id=p_source_effect_spec_id;
 if not found or v_spec.source_kind<>'spell' or v_spec.implementation_status<>'implemented'
    or coalesce((v_spec.mechanics->>'execution_allowed')::boolean,false) is not true
    or jsonb_typeof(v_spec.mechanics->'missing_fields') is distinct from 'array'
    or jsonb_array_length(v_spec.mechanics->'missing_fields')<>0 then
   raise exception '治療來源規格尚未完成實作審核。'; end if;
 select e.value into v_component from jsonb_array_elements(coalesce(v_spec.mechanics->'effect_components','[]'::jsonb)) e(value)
 where e.value->>'component_key'=p_component_key
    or (e.value->>'component_key' is null and e.value->>'effect_key'=p_component_key) limit 1;
 if v_component is null then raise exception '來源規格不存在指定治療元件。'; end if;
 v_runtime:=v_component->'runtime';
 if jsonb_typeof(v_runtime) is distinct from 'object' or v_runtime->>'effect_type' is distinct from 'heal'
    or v_runtime->>'source_id' is distinct from v_spec.source_id
    or jsonb_typeof(v_runtime->'amount') is distinct from 'number' then
   raise exception '治療元件 runtime 欄位不完整或格式錯誤。'; end if;
 v_amount:=(v_runtime->>'amount')::numeric;
 if v_amount<=0 or v_amount>10000 then raise exception '治療量必須大於 0 且不超過 10000。'; end if;
 v_marker:='skill_component:'||p_component_key;
 select * into v_cast from public.spell_cast_logs where id=p_cast_log_id for update;
 if not found or v_cast.resolution_status<>'success' or v_cast.spell_id<>v_spec.source_id then
   raise exception '施法紀錄未成功，或與目前技能來源不符。'; end if;
 if jsonb_typeof(v_cast.spell_spec_snapshot) is distinct from 'object'
    or v_cast.spell_spec_snapshot->>'source_effect_spec_id' is distinct from v_spec.id::text
    or v_cast.spell_spec_snapshot->>'source_kind' is distinct from 'spell'
    or v_cast.spell_spec_snapshot->>'source_id' is distinct from v_spec.source_id
    or v_cast.spell_spec_snapshot->>'rule_version' is distinct from v_spec.rule_version::text
    or v_cast.spell_spec_snapshot->>'implementation_status' is distinct from v_spec.implementation_status
    or v_cast.spell_spec_snapshot->'mechanics' is distinct from v_spec.mechanics then
   raise exception '施法時技能規格快照與目前已審核規格不一致，拒絕套用。';
 end if;
 if not exists(select 1 from public.spells s where s.id=v_spec.source_id and s.status='published') then
   raise exception '來源法術未發布或已失效。'; end if;
 if exists(select 1 from public.spell_effect_resolutions r where r.cast_log_id=p_cast_log_id
   and r.target_character_id=p_target_character_id and r.effect_type='heal' and r.effect_note=v_marker) then
   return jsonb_build_object('success',true,'already_applied',true,'effect_type','heal',
     'target_character_id',p_target_character_id,'amount',v_amount,'component_key',p_component_key);
 end if;
 v_result:=private.record_spell_effect(p_cast_log_id,p_target_character_id,'heal',v_amount,null,v_marker);
 return v_result||jsonb_build_object('already_applied',false,'component_key',p_component_key);
end;
$function$;
revoke all on function private.ir_apply_instant_heal_trusted(uuid,uuid,uuid,text) from public,anon;
grant execute on function private.ir_apply_instant_heal_trusted(uuid,uuid,uuid,text) to authenticated;

create or replace function public.apply_skill_effect_component(
 p_source_effect_spec_id uuid,p_cast_log_id uuid,p_target_character_id uuid,p_effect_key text
) returns jsonb language plpgsql security invoker set search_path=''
as $function$
declare
 v_spec public.combat_effect_specs%rowtype; v_component jsonb;
 v_effect_family text; v_runtime_type text; v_dispatch_effect_key text;
begin
 if auth.uid() is null then raise exception '請先登入才能執行技能效果。'; end if;
 if p_source_effect_spec_id is null or p_cast_log_id is null or p_target_character_id is null
    or p_effect_key is null or length(btrim(p_effect_key))=0 then raise exception '缺少必要參數。'; end if;
 select * into v_spec from public.combat_effect_specs where id=p_source_effect_spec_id;
 if not found then raise exception '找不到技能效果來源規格。'; end if;
 if v_spec.implementation_status is distinct from 'implemented'
    or v_spec.mechanics->>'execution_allowed' is distinct from 'true'
    or jsonb_typeof(v_spec.mechanics->'missing_fields') is distinct from 'array'
    or jsonb_array_length(v_spec.mechanics->'missing_fields')<>0 then
   raise exception '技能來源尚未完成實作審核，禁止執行。'; end if;
 if jsonb_typeof(v_spec.mechanics->'effect_components') is distinct from 'array' then raise exception '缺少效果元件陣列。'; end if;
 select e.value into v_component from jsonb_array_elements(v_spec.mechanics->'effect_components') e(value)
 where e.value->>'component_key'=p_effect_key
    or (e.value->>'component_key' is null and e.value->>'effect_key'=p_effect_key) limit 1;
 if v_component is null then raise exception '技能來源不包含指定效果元件。'; end if;
 v_dispatch_effect_key:=nullif(v_component->>'effect_key','');
 v_runtime_type:=coalesce(v_component#>>'{runtime,effect_type}',v_component->>'effect_type');
 select d.effect_family into v_effect_family from public.combat_effect_definitions d where d.effect_key=v_dispatch_effect_key;
 if v_dispatch_effect_key='shield' or v_runtime_type='shield' then
   return public.apply_combat_shield_effect(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,'shield');
 elsif v_runtime_type='heal' then
   return private.ir_apply_instant_heal_trusted(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,p_effect_key);
 elsif v_runtime_type='damage' then
   return private.ir_apply_instant_damage_trusted(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,p_effect_key);
 elsif v_effect_family='control' or v_runtime_type='control' then
   return public.apply_combat_control_effect(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,v_dispatch_effect_key);
 elsif v_runtime_type in ('dot','hot') then
   return public.apply_combat_effect_component(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,v_dispatch_effect_key);
 else
   raise exception '此效果類型尚未接入通用執行器：family=%, runtime_type=%',coalesce(v_effect_family,'未定義'),coalesce(v_runtime_type,'未定義');
 end if;
end;
$function$;
revoke all on function public.apply_skill_effect_component(uuid,uuid,uuid,text) from public,anon;
grant execute on function public.apply_skill_effect_component(uuid,uuid,uuid,text) to authenticated;

 
-- Rounding and formula support amendment (2026-12-03).
-- Formula evaluation remains unrounded in the parser; the damage resolver rounds
-- the final non-negative damage result once, after evaluating the complete expression.
update public.combat_effect_definitions
set required_parameters=array['source_id','amount_or_expression','damage_class','damage_element_for_magic'],
    prohibited_interpretations=array['AI_supplied_armor_reduction','unapproved_damage_class','implicit_element','direct_hp_mutation_without_damage_event'],
    mechanics=coalesce(mechanics,'{}'::jsonb)||jsonb_build_object(
      'formula_support','private.ir_evaluate_damage_expression using caster attributes',
      'rounding','nearest_half_up',
      'rounding_stage','once_after_full_expression_before_typed_damage',
      'negative_formula_result','rejected',
      'formula_limits','existing safe parser limits apply'
    ),
    definition_version=definition_version+1,updated_at=now()
where effect_key='damage';

create or replace function private.ir_apply_instant_damage_trusted(
 p_source_effect_spec_id uuid,p_cast_log_id uuid,p_target_character_id uuid,p_component_key text
) returns jsonb language plpgsql security definer set search_path=''
as $function$
declare
 v_user uuid:=auth.uid(); v_role text;
 v_spec public.combat_effect_specs%rowtype; v_cast public.spell_cast_logs%rowtype;
 v_enc public.combat_encounters%rowtype; v_component jsonb; v_runtime jsonb;
 v_data jsonb; v_caster_data jsonb; v_amount numeric; v_raw_amount numeric;
 v_class text; v_element text; v_marker text; v_expression text; v_eval jsonb; v_attributes jsonb;
 v_equipment_armor numeric:=0; v_typed jsonb; v_post_armor numeric;
 v_bypass_shield boolean; v_remaining numeric; v_absorbed numeric:=0;
 v_shield public.character_effects%rowtype; v_take numeric;
 v_hp_before numeric; v_hp_after numeric; v_con numeric; v_hp_damage numeric; v_event jsonb;
begin
 if v_user is null then raise exception '請先登入。'; end if;
 select role::text into v_role from public.profiles where id=v_user;
 if coalesce(v_role,'') not in ('gm','admin','super_admin') then raise exception '只有本場 GM 或管理員可以套用瞬間傷害。'; end if;
 if p_source_effect_spec_id is null or p_cast_log_id is null or p_target_character_id is null or nullif(btrim(p_component_key),'') is null then raise exception '缺少必要參數。'; end if;
 select * into v_spec from public.combat_effect_specs where id=p_source_effect_spec_id;
 if not found or v_spec.source_kind<>'spell' or v_spec.implementation_status<>'implemented'
    or coalesce((v_spec.mechanics->>'execution_allowed')::boolean,false) is not true
    or jsonb_typeof(v_spec.mechanics->'missing_fields') is distinct from 'array'
    or jsonb_array_length(v_spec.mechanics->'missing_fields')<>0 then raise exception '傷害來源規格尚未完成實作審核。'; end if;
 select e.value into v_component from jsonb_array_elements(coalesce(v_spec.mechanics->'effect_components','[]'::jsonb)) e(value)
 where e.value->>'component_key'=p_component_key or (e.value->>'component_key' is null and e.value->>'effect_key'=p_component_key) limit 1;
 if v_component is null then raise exception '來源規格不存在指定傷害元件。'; end if;
 v_runtime:=v_component->'runtime';
 if jsonb_typeof(v_runtime) is distinct from 'object' or v_runtime->>'effect_type' is distinct from 'damage'
    or v_runtime->>'source_id' is distinct from v_spec.source_id then raise exception '傷害元件 runtime 欄位不完整或格式錯誤。'; end if;
 if (jsonb_typeof(v_runtime->'amount')='number') = (jsonb_typeof(v_runtime->'expression')='string') then
   raise exception '傷害元件必須且只能提供 amount 或 expression 其中一種。'; end if;
 v_class:=lower(btrim(coalesce(v_runtime->>'damage_class','')));
 v_element:=nullif(lower(btrim(coalesce(v_runtime->>'damage_element',''))),'');
 if v_class not in ('physical','magic','true') then raise exception '不支援的傷害分類。'; end if;
 if v_class='magic' and v_element is null then raise exception '魔法傷害必須明確指定元素。'; end if;
 if v_class<>'magic' and v_element is not null then raise exception '只有魔法傷害可以指定 damage_element。'; end if;
 if v_class='magic' and v_element not in ('non_elemental','fire','ice','lightning','water','earth','wind','light','dark','holy','shadow') then raise exception '不支援的魔法傷害元素。'; end if;
 if jsonb_typeof(v_runtime->'amount')='number' then
   v_raw_amount:=(v_runtime->>'amount')::numeric;
 else
   v_expression:=btrim(v_runtime->>'expression');
   if v_expression='' then raise exception '傷害公式不可為空。'; end if;
   select character_data into v_caster_data from public.characters where id=(select character_id from public.spell_cast_logs where id=p_cast_log_id);
   if v_caster_data is null or jsonb_typeof(v_caster_data->'attributes') is distinct from 'object' then raise exception '施法者缺少有效屬性資料，無法計算傷害公式。'; end if;
   v_attributes:=jsonb_build_object('str',v_caster_data#>'{attributes,STR}','dex',v_caster_data#>'{attributes,DEX}',
     'con',v_caster_data#>'{attributes,CON}','int',v_caster_data#>'{attributes,INT}',
     'wis',v_caster_data#>'{attributes,WIS}','cha',v_caster_data#>'{attributes,CHA}',
     'wil',v_caster_data#>'{attributes,WIL}','luk',v_caster_data#>'{attributes,LUK}');
   v_eval:=private.ir_evaluate_damage_expression(v_expression,v_attributes);
   v_raw_amount:=(v_eval->>'result')::numeric;
 end if;
 if v_raw_amount<0 or v_raw_amount>1000000 then raise exception '計算後傷害必須介於 0 至 1000000。'; end if;
 -- PostgreSQL round(numeric) implements nearest-half-up for non-negative damage.
 v_amount:=round(v_raw_amount);
 if v_amount<0 or v_amount>1000000 then raise exception '四捨五入後傷害超出允許範圍。'; end if;
 v_marker:='skill_component:'||p_component_key;
 select * into v_cast from public.spell_cast_logs where id=p_cast_log_id for update;
 if not found or v_cast.resolution_status<>'success' or v_cast.spell_id<>v_spec.source_id then raise exception '施法紀錄未成功，或與目前技能來源不符。'; end if;
 if jsonb_typeof(v_cast.spell_spec_snapshot) is distinct from 'object'
    or v_cast.spell_spec_snapshot->>'source_effect_spec_id' is distinct from v_spec.id::text
    or v_cast.spell_spec_snapshot->>'source_kind' is distinct from 'spell'
    or v_cast.spell_spec_snapshot->>'source_id' is distinct from v_spec.source_id
    or v_cast.spell_spec_snapshot->>'rule_version' is distinct from v_spec.rule_version::text
    or v_cast.spell_spec_snapshot->>'implementation_status' is distinct from v_spec.implementation_status
    or v_cast.spell_spec_snapshot->'mechanics' is distinct from v_spec.mechanics then raise exception '施法時技能規格快照與目前已審核規格不一致，拒絕套用。'; end if;
 if not exists(select 1 from public.spells s where s.id=v_spec.source_id and s.status='published') then raise exception '來源法術未發布或已失效。'; end if;
 if v_cast.encounter_id is null then raise exception '施法紀錄未綁定戰鬥遭遇。'; end if;
 select * into v_enc from public.combat_encounters where id=v_cast.encounter_id for update;
 if not found or v_enc.status<>'active' then raise exception '戰鬥不存在或已結束。'; end if;
 if coalesce(v_role,'') not in ('admin','super_admin') and v_enc.gm_id<>v_user then raise exception '只有本場 GM 可以套用此傷害。'; end if;
 if not exists(select 1 from public.combat_participants cp where cp.encounter_id=v_enc.id and cp.character_id=v_cast.character_id and cp.is_active) then raise exception '施法者不是本場有效參戰角色。'; end if;
 if not exists(select 1 from public.combat_participants cp where cp.encounter_id=v_enc.id and cp.character_id=p_target_character_id and cp.is_active) then raise exception '目標不是本場有效參戰角色。'; end if;
 if exists(select 1 from public.spell_effect_resolutions r where r.cast_log_id=p_cast_log_id and r.target_character_id=p_target_character_id and r.effect_type='damage' and r.effect_note=v_marker) then
   return jsonb_build_object('success',true,'already_applied',true,'effect_type','damage','target_character_id',p_target_character_id,'amount',v_amount,'unrounded_amount',v_raw_amount,'component_key',p_component_key); end if;
 select character_data into v_data from public.characters where id=p_target_character_id for update;
 if not found or v_data#>'{derived_stats}' is null then raise exception '目標角色不存在或缺少 derived_stats。'; end if;
 if private.character_is_dead(p_target_character_id) then raise exception '正式死亡角色不能成為傷害目標。'; end if;
 v_hp_before:=coalesce((v_data#>>'{derived_stats,current_hp}')::numeric,(v_data#>>'{derived_stats,HP,value}')::numeric,0);
 v_con:=greatest(1,coalesce((v_data#>>'{attributes,CON,value}')::numeric,(v_data#>>'{attributes,CON}')::numeric,10));
 if v_class='physical' then
   select coalesce(sum(i.armor_reduction),0) into v_equipment_armor from public.character_equipment ce
   join public.character_inventory ci on ci.id=ce.inventory_item_id and ci.status='active'
   join public.items i on i.id=ci.item_id where ce.character_id=p_target_character_id;
 end if;
 v_typed:=private.ir_calculate_typed_damage(v_data,v_class,v_element,v_amount,v_equipment_armor);
 v_post_armor:=(v_typed->>'post_armor_damage')::numeric; v_bypass_shield:=coalesce((v_typed->>'bypass_shield')::boolean,false); v_remaining:=v_post_armor;
 if not v_bypass_shield then
   for v_shield in select * from public.character_effects where character_id=p_target_character_id and effect_type='shield' and status='active' and amount>0 order by created_at,id for update
   loop
     exit when v_remaining<=0; v_take:=least(v_remaining,v_shield.amount);
     update public.character_effects set amount=amount-v_take,status=case when amount-v_take<=0 then 'expired' else 'active' end,updated_at=now() where id=v_shield.id;
     v_remaining:=v_remaining-v_take; v_absorbed:=v_absorbed+v_take;
   end loop;
 end if;
 v_hp_after:=greatest(-v_con,v_hp_before-v_remaining);
 perform set_config('ir.allow_character_resource_change','on',true);
 update public.characters set character_data=jsonb_set(jsonb_set(jsonb_set(jsonb_set(character_data,'{derived_stats,current_hp}',to_jsonb(v_hp_after),true),
   '{derived_stats,incapacitated}',to_jsonb(v_hp_after<=0 and v_hp_after> -v_con),true),
   '{derived_stats,dead}',to_jsonb(v_hp_after<= -v_con),true),'{derived_stats,death_threshold}',to_jsonb(-v_con),true)
 where id=p_target_character_id;
 if private.character_is_dead(p_target_character_id) then perform set_config('ir.allow_lethal_spell_resolution','on',true); end if;
 v_hp_damage:=greatest(0,v_hp_before-v_hp_after);
 v_event:=private.ir_record_damage_event_and_retest(p_target_character_id,v_enc.id,'spell',v_cast.combat_action_log_id,p_cast_log_id,null,
   v_raw_amount,v_post_armor,v_absorbed,v_hp_damage,v_hp_before,v_hp_after);
 insert into public.spell_effect_resolutions(cast_log_id,spell_id,target_character_id,effect_type,amount,effect_note,applied_by)
 values(p_cast_log_id,v_cast.spell_id,p_target_character_id,'damage',v_amount,v_marker,v_user);
 return jsonb_build_object('success',true,'already_applied',false,'effect_type','damage','component_key',p_component_key,
   'target_character_id',p_target_character_id,'damage_class',v_class,'damage_element',v_element,
   'unrounded_amount',v_raw_amount,'rounded_damage',v_amount,'rounding','nearest_half_up',
   'typed_damage',v_typed,'post_armor_damage',v_post_armor,'shield_absorbed',v_absorbed,'hp_damage',v_hp_damage,
   'hp_before',v_hp_before,'hp_after',v_hp_after,'formula_evaluation',v_eval,'damage_event',v_event);
end;
$function$;
