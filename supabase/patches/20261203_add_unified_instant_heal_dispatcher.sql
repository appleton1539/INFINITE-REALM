-- Add generic instant-heal dispatch using the existing spell effect resolver.
-- No duplicate HP mutation logic is introduced.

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
   raise exception '治療來源規格尚未完成實作審核。';
 end if;
 select e.value into v_component from jsonb_array_elements(coalesce(v_spec.mechanics->'effect_components','[]'::jsonb)) e(value)
 where e.value->>'component_key'=p_component_key
    or (e.value->>'component_key' is null and e.value->>'effect_key'=p_component_key) limit 1;
 if v_component is null then raise exception '來源規格不存在指定治療元件。'; end if;
 v_runtime:=v_component->'runtime';
 if jsonb_typeof(v_runtime) is distinct from 'object'
    or v_runtime->>'effect_type' is distinct from 'heal'
    or v_runtime->>'source_id' is distinct from v_spec.source_id
    or jsonb_typeof(v_runtime->'amount') is distinct from 'number' then
   raise exception '治療元件 runtime 欄位不完整或格式錯誤。';
 end if;
 v_amount:=(v_runtime->>'amount')::numeric;
 if v_amount<=0 or v_amount>10000 then raise exception '治療量必須介於 0 至 10000。'; end if;
 v_marker:='skill_component:'||p_component_key;
 select * into v_cast from public.spell_cast_logs where id=p_cast_log_id for update;
 if not found or v_cast.resolution_status<>'success' or v_cast.spell_id<>v_spec.source_id
    or v_cast.spell_spec_snapshot->>'source_effect_spec_id'<>v_spec.id::text
    or v_cast.spell_spec_snapshot->>'implementation_status'<>'implemented'
    or coalesce((v_cast.spell_spec_snapshot#>>'{mechanics,execution_allowed}')::boolean,false) is not true
    or jsonb_typeof(v_cast.spell_spec_snapshot#>'{mechanics,missing_fields}') is distinct from 'array'
    or jsonb_array_length(v_cast.spell_spec_snapshot#>'{mechanics,missing_fields}')<>0 then
   raise exception '施法紀錄未成功，或其伺服器快照與目前技能來源不一致。';
 end if;
 if exists(select 1 from public.spell_effect_resolutions r
   where r.cast_log_id=p_cast_log_id and r.target_character_id=p_target_character_id
     and r.effect_type='heal' and r.effect_note=v_marker) then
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
