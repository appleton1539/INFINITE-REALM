create or replace function private.ir_apply_instant_heal_trusted(
 p_source_effect_spec_id uuid,
 p_cast_log_id uuid,
 p_target_character_id uuid,
 p_component_key text
)
returns jsonb
language plpgsql
security definer
set search_path=''
as $function$
declare
 v_user uuid:=auth.uid();
 v_spec public.combat_effect_specs%rowtype;
 v_cast public.spell_cast_logs%rowtype;
 v_component jsonb;
 v_runtime jsonb;
 v_amount numeric;
 v_raw_amount numeric;
 v_existing_amount numeric;
 v_eval jsonb;
 v_attributes jsonb;
 v_caster_id uuid;
 v_marker text;
 v_result jsonb;
begin
 if v_user is null then raise exception '請先登入。'; end if;
 if p_source_effect_spec_id is null or p_cast_log_id is null
    or p_target_character_id is null or nullif(btrim(p_component_key),'') is null then
   raise exception '缺少必要參數。';
 end if;
 select * into v_spec from public.combat_effect_specs where id=p_source_effect_spec_id;
 if not found or v_spec.source_kind<>'spell'
    or v_spec.implementation_status<>'implemented'
    or coalesce((v_spec.mechanics->>'execution_allowed')::boolean,false) is not true
    or jsonb_typeof(v_spec.mechanics->'missing_fields') is distinct from 'array'
    or jsonb_array_length(v_spec.mechanics->'missing_fields')<>0 then
   raise exception '治療來源規格尚未完成實作審核。';
 end if;
 select e.value into v_component
 from jsonb_array_elements(coalesce(v_spec.mechanics->'effect_components','[]'::jsonb)) e(value)
 where e.value->>'component_key'=p_component_key
    or (e.value->>'component_key' is null and e.value->>'effect_key'=p_component_key)
 limit 1;
 if v_component is null then raise exception '來源規格不存在指定治療元件。'; end if;
 v_runtime:=v_component->'runtime';
 if jsonb_typeof(v_runtime) is distinct from 'object'
    or v_runtime->>'effect_type' is distinct from 'heal'
    or v_runtime->>'source_id' is distinct from v_spec.source_id then
   raise exception '治療元件 runtime 欄位不完整或來源不符。';
 end if;
 if (jsonb_typeof(v_runtime->'amount')='number') = (jsonb_typeof(v_runtime->'expression')='string') then
   raise exception '治療元件必須且只能提供 amount 或 expression 其中一種。';
 end if;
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
 v_marker:='skill_component:'||p_component_key;
 select r.amount into v_existing_amount
 from public.spell_effect_resolutions r
 where r.cast_log_id=p_cast_log_id and r.target_character_id=p_target_character_id
   and r.effect_type='heal' and r.effect_note=v_marker
 limit 1;
 if found then
   return jsonb_build_object('success',true,'already_applied',true,
     'effect_type','heal','target_character_id',p_target_character_id,
     'amount',v_existing_amount,'rounded_healing',v_existing_amount,
     'component_key',p_component_key,'rounding','nearest_half_up');
 end if;
 v_caster_id:=v_cast.character_id;
 if jsonb_typeof(v_runtime->'amount')='number' then
   v_raw_amount:=(v_runtime->>'amount')::numeric;
 else
   select jsonb_build_object(
     'str',to_jsonb(private.ir_get_effective_character_attribute(v_caster_id,'STR')),
     'dex',to_jsonb(private.ir_get_effective_character_attribute(v_caster_id,'DEX')),
     'con',to_jsonb(private.ir_get_effective_character_attribute(v_caster_id,'CON')),
     'int',to_jsonb(private.ir_get_effective_character_attribute(v_caster_id,'INT')),
     'wis',to_jsonb(private.ir_get_effective_character_attribute(v_caster_id,'WIS')),
     'cha',to_jsonb(private.ir_get_effective_character_attribute(v_caster_id,'CHA')),
     'wil',to_jsonb(private.ir_get_effective_character_attribute(v_caster_id,'WIL')),
     'luk',to_jsonb(private.ir_get_effective_character_attribute(v_caster_id,'LUK'))
   ) into v_attributes;
   v_eval:=private.ir_evaluate_damage_expression(v_runtime->>'expression',v_attributes);
   v_raw_amount:=(v_eval->>'result')::numeric;
 end if;
 if v_raw_amount<=0 or v_raw_amount>10000 then
   raise exception '治療量計算結果必須大於 0 且不超過 10000。';
 end if;
 v_amount:=round(v_raw_amount);
 if v_amount<=0 or v_amount>10000 then
   raise exception '四捨五入後治療量必須大於 0 且不超過 10000。';
 end if;
 v_result:=private.record_spell_effect(p_cast_log_id,p_target_character_id,'heal',v_amount,null,v_marker);
 return v_result||jsonb_build_object('already_applied',false,'component_key',p_component_key,
   'unrounded_amount',v_raw_amount,'rounded_healing',v_amount,
   'rounding','nearest_half_up','formula_evaluation',v_eval);
end;
$function$;
revoke all on function private.ir_apply_instant_heal_trusted(uuid,uuid,uuid,text) from public,anon,authenticated;
