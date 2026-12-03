-- Unified skill effect dispatcher v1: add independent shield component support.
-- Shield amounts are separate absorption pools and are consumed oldest-first by
-- the existing combat damage resolvers. No new shield table or HP logic is added.

insert into public.combat_effect_definitions
(effect_key,effect_name,effect_family,definition,mechanics,required_parameters,prohibited_interpretations,definition_version,updated_at)
values
('shield','護盾','defense',
 '護盾是一個獨立的傷害吸收池。每次成功施加都建立自己的護盾紀錄；不同施法來源不合併、不覆蓋、不刷新。受到傷害時依護盾建立時間由舊至新吸收，護盾耗盡後立即失效。持續時間由來源技能規格決定。',
 jsonb_build_object('storage','character_effects','effect_type','shield',
   'amount_semantics','remaining_absorption_capacity','stack_policy','independent',
   'absorption_order','oldest_active_shield_first','depletion_rule','expire_when_amount_reaches_zero',
   'duration','source_defined_rounds','damage_resolution','existing_combat_damage_resolver'),
 array['source_id','amount','duration_rounds','effect_type','tick_timing','stack_policy','absorption_order'],
 array['does_not_restore_hp','does_not_reduce_damage_beyond_remaining_shield_amount',
   'does_not_merge_or_refresh_other_sources','does_not_apply_unspecified_resistances_or_damage_modifiers'],
 1,now())
on conflict (effect_key) do update set
 effect_name=excluded.effect_name,effect_family=excluded.effect_family,
 definition=excluded.definition,mechanics=excluded.mechanics,
 required_parameters=excluded.required_parameters,
 prohibited_interpretations=excluded.prohibited_interpretations,
 definition_version=greatest(public.combat_effect_definitions.definition_version,excluded.definition_version),
 updated_at=now();

create or replace function private.ir_apply_shield_effect_trusted(
 p_source_effect_spec_id uuid,p_cast_log_id uuid,p_target_character_id uuid,p_effect_key text
) returns jsonb
language plpgsql security definer set search_path=''
as $function$
declare
 v_user uuid:=auth.uid(); v_role text;
 v_spec public.combat_effect_specs%rowtype;
 v_definition public.combat_effect_definitions%rowtype;
 v_log public.spell_cast_logs%rowtype;
 v_enc public.combat_encounters%rowtype;
 v_target public.characters%rowtype;
 v_component jsonb; v_runtime jsonb;
 v_amount numeric; v_duration integer; v_tick text; v_effect_id uuid;
begin
 if v_user is null then raise exception '請先登入。'; end if;
 if p_effect_key is distinct from 'shield' then raise exception '護盾執行器只接受 shield 效果。'; end if;
 select p.role::text into v_role from public.profiles p where p.id=v_user;
 if coalesce(v_role,'') not in ('gm','admin','super_admin') then
   raise exception '只有本場 GM 或管理員可以套用護盾。';
 end if;
 select * into v_spec from public.combat_effect_specs where id=p_source_effect_spec_id for share;
 if not found or v_spec.source_kind<>'spell'
    or v_spec.implementation_status<>'implemented'
    or coalesce((v_spec.mechanics->>'execution_allowed')::boolean,false) is not true
    or jsonb_typeof(v_spec.mechanics->'missing_fields') is distinct from 'array'
    or jsonb_array_length(v_spec.mechanics->'missing_fields')<>0 then
   raise exception '護盾來源規格尚未完成實作審核。';
 end if;
 if jsonb_typeof(v_spec.mechanics->'effect_components') is distinct from 'array' then
   raise exception '來源規格缺少效果元件陣列。';
 end if;
 select e.value into v_component from jsonb_array_elements(v_spec.mechanics->'effect_components') e(value)
 where e.value->>'effect_key'='shield' limit 1;
 if v_component is null or private.ir_jsonb_array_has_items_or_missing(v_component->'missing_fields') then
   raise exception '來源規格未提供完整護盾元件。';
 end if;
 v_runtime:=v_component->'runtime';
 if jsonb_typeof(v_runtime) is distinct from 'object' then raise exception '護盾 runtime 格式錯誤。'; end if;
 select * into v_definition from public.combat_effect_definitions where effect_key='shield';
 if not found or exists (
   select 1 from unnest(v_definition.required_parameters) rp
   where not (v_runtime ? rp) or jsonb_typeof(v_runtime->rp) is null or jsonb_typeof(v_runtime->rp)='null'
 ) then raise exception '護盾 runtime 缺少共用定義要求的欄位。'; end if;
 if v_runtime->>'source_id' is distinct from v_spec.source_id
    or jsonb_typeof(v_runtime->'amount') is distinct from 'number'
    or jsonb_typeof(v_runtime->'duration_rounds') is distinct from 'number'
    or (v_runtime->>'duration_rounds')::numeric<>trunc((v_runtime->>'duration_rounds')::numeric)
    or v_runtime->>'effect_type' is distinct from 'shield'
    or v_runtime->>'tick_timing' not in ('start_of_round','end_of_round')
    or v_runtime->>'stack_policy' is distinct from 'independent'
    or v_runtime->>'absorption_order' is distinct from 'oldest_active_shield_first' then
   raise exception '護盾 runtime 欄位或策略不符合共用規格。';
 end if;
 v_amount:=(v_runtime->>'amount')::numeric; v_duration:=(v_runtime->>'duration_rounds')::integer;
 v_tick:=v_runtime->>'tick_timing';
 if v_amount<=0 or v_amount>100000 or v_duration<1 or v_duration>1000 then
   raise exception '護盾數值或持續回合超出允許範圍。';
 end if;
 select * into v_log from public.spell_cast_logs where id=p_cast_log_id for share;
 if not found or v_log.resolution_status<>'success' or v_log.spell_id<>v_spec.source_id or v_log.encounter_id is null then
   raise exception '只能從成功且與來源規格相符的施法紀錄建立護盾。';
 end if;
 select * into v_enc from public.combat_encounters where id=v_log.encounter_id for update;
 if not found or v_enc.status<>'active' then raise exception '戰鬥不存在或已結束。'; end if;
 if coalesce(v_role,'') not in ('admin','super_admin') and v_enc.gm_id<>v_user then
   raise exception '只有本場 GM 可以套用護盾。';
 end if;
 if not exists(select 1 from public.combat_participants cp where cp.encounter_id=v_enc.id and cp.character_id=v_log.character_id and cp.is_active)
    or not exists(select 1 from public.combat_participants cp where cp.encounter_id=v_enc.id and cp.character_id=p_target_character_id and cp.is_active) then
   raise exception '施法者與護盾目標都必須是本場有效參戰角色。';
 end if;
 select * into v_target from public.characters where id=p_target_character_id for update;
 if not found or coalesce((v_target.character_data#>>'{derived_stats,dead}')::boolean,false) then
   raise exception '目標角色不存在或已正式死亡。';
 end if;
 insert into public.character_effects(
   character_id,source_cast_log_id,source_spell_id,effect_name,effect_type,amount,
   remaining_rounds,metadata,status,created_by,effect_key,source_effect_spec_id,
   source_character_id,source_instance_id,stack_count,stack_policy,tick_timing,
   next_tick_round,resistance_attribute,resistance_dc,last_tick_round
 ) values (
   p_target_character_id,v_log.id,v_log.spell_id,v_spec.source_name,'shield',v_amount,
   v_duration,jsonb_build_object('trusted_source_spec_id',v_spec.id,'effect_key','shield','absorption_order','oldest_active_shield_first'),
   'active',v_user,'shield',v_spec.id,v_log.character_id,
   coalesce(v_log.combat_action_log_id,v_log.id),1,'independent',v_tick,
   v_enc.round_number,null,null,v_enc.round_number-1
 ) returning id into v_effect_id;
 return jsonb_build_object('success',true,'resisted',false,'effect_id',v_effect_id,
   'effect_key','shield','amount',v_amount,'duration_rounds',v_duration,
   'stack_policy','independent','tick_timing',v_tick);
end;
$function$;

revoke all on function private.ir_apply_shield_effect_trusted(uuid,uuid,uuid,text) from public,anon;
grant execute on function private.ir_apply_shield_effect_trusted(uuid,uuid,uuid,text) to authenticated;

create or replace function public.apply_combat_shield_effect(
 p_source_effect_spec_id uuid,p_cast_log_id uuid,p_target_character_id uuid,p_effect_key text
) returns jsonb language sql security invoker set search_path=''
as $function$
 select private.ir_apply_shield_effect_trusted(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,p_effect_key);
$function$;
revoke all on function public.apply_combat_shield_effect(uuid,uuid,uuid,text) from public,anon;
grant execute on function public.apply_combat_shield_effect(uuid,uuid,uuid,text) to authenticated;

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
    or p_effect_key is null or length(btrim(p_effect_key))=0 then
   raise exception '技能來源、施法紀錄、目標與效果識別碼皆為必要欄位。';
 end if;
 select * into v_spec from public.combat_effect_specs where id=p_source_effect_spec_id;
 if not found then raise exception '找不到技能效果來源規格。'; end if;
 if v_spec.implementation_status is distinct from 'implemented'
    or v_spec.mechanics->>'execution_allowed' is distinct from 'true'
    or jsonb_typeof(v_spec.mechanics->'missing_fields') is distinct from 'array'
    or jsonb_array_length(v_spec.mechanics->'missing_fields')<>0 then
   raise exception '技能來源尚未完成實作審核，禁止執行。';
 end if;
 if jsonb_typeof(v_spec.mechanics->'effect_components') is distinct from 'array' then
   raise exception '技能來源缺少效果元件陣列。';
 end if;
 select e.value into v_component from jsonb_array_elements(v_spec.mechanics->'effect_components') e(value)
 where e.value->>'component_key'=p_effect_key
    or (e.value->>'component_key' is null and e.value->>'effect_key'=p_effect_key) limit 1;
 if v_component is null then raise exception '技能來源不包含指定效果元件。'; end if;
 v_dispatch_effect_key:=nullif(v_component->>'effect_key','');
 if v_dispatch_effect_key is null then raise exception '效果元件尚未指定可執行的 effect_key。'; end if;
 select d.effect_family into v_effect_family from public.combat_effect_definitions d where d.effect_key=v_dispatch_effect_key;
 v_runtime_type:=coalesce(v_component#>>'{runtime,effect_type}',v_component->>'effect_type');
 if v_dispatch_effect_key='shield' or v_runtime_type='shield' then
   return public.apply_combat_shield_effect(p_source_effect_spec_id,p_cast_log_id,p_target_character_id,'shield');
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
