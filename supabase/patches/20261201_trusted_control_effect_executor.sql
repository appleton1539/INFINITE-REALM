-- INFINITE REALM: trusted control effect executor
-- Applies only fully specified freezing, paralysis, and stun components.
-- All effect values and resistance rolls are derived server-side.

create or replace function private.ir_apply_control_effect_trusted(
  p_source_effect_spec_id uuid,
  p_cast_log_id uuid,
  p_target_character_id uuid,
  p_effect_key text
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_role text;
  v_spec public.combat_effect_specs%rowtype;
  v_definition public.combat_effect_definitions%rowtype;
  v_log public.spell_cast_logs%rowtype;
  v_enc public.combat_encounters%rowtype;
  v_target public.characters%rowtype;
  v_component jsonb;
  v_runtime jsonb;
  v_blocked jsonb;
  v_duration integer;
  v_dc integer;
  v_attribute text;
  v_formula text;
  v_retest text;
  v_attr numeric;
  v_roll integer;
  v_modifier integer;
  v_total integer;
  v_stack_policy text;
  v_existing public.character_effects%rowtype;
  v_effect_id uuid;
  v_action text;
begin
  if v_user is null then raise exception '請先登入。'; end if;
  select p.role::text into v_role from public.profiles p where p.id=v_user;
  if coalesce(v_role,'') not in ('gm','admin','super_admin') then
    raise exception '只有 GM 或管理員可以套用控制效果。';
  end if;

  if p_effect_key not in ('freezing','paralysis','stun') then
    raise exception '此控制執行器目前僅支援已定義的冰凍、麻痺與暈眩；束縛、恐懼、減速及失衡仍待專用規則。';
  end if;

  select * into v_spec
  from public.combat_effect_specs
  where id=p_source_effect_spec_id
  for share;
  if not found
     or v_spec.source_kind <> 'spell'
     or v_spec.implementation_status <> 'implemented'
     or coalesce((v_spec.mechanics->>'execution_allowed')::boolean,false) is not true
     or private.ir_jsonb_array_has_items_or_missing(v_spec.mechanics->'missing_fields') then
    raise exception '效果來源規格尚未完整實作。';
  end if;

  select e.value into v_component
  from jsonb_array_elements(v_spec.mechanics->'effect_components') e(value)
  where e.value->>'effect_key'=p_effect_key
  limit 1;
  if v_component is null
     or private.ir_jsonb_array_has_items_or_missing(v_component->'missing_fields') then
    raise exception '來源規格沒有可執行的完整控制效果元件。';
  end if;

  v_runtime := v_component->'runtime';
  if jsonb_typeof(v_runtime) is distinct from 'object' then
    raise exception '控制效果缺少標準 runtime。';
  end if;

  select * into v_definition
  from public.combat_effect_definitions
  where effect_key=p_effect_key;
  if not found then raise exception '找不到共用控制效果定義。'; end if;
  if exists (
    select 1 from unnest(v_definition.required_parameters) rp
    where not (v_runtime ? rp)
       or jsonb_typeof(v_runtime->rp) is null
       or jsonb_typeof(v_runtime->rp)='null'
  ) then
    raise exception '控制效果 runtime 尚未提供共用定義要求的參數。';
  end if;

  v_blocked := coalesce(v_runtime->'blocked_actions',v_runtime->'blocked_action_categories');
  if jsonb_typeof(v_blocked) is distinct from 'array'
     or jsonb_array_length(v_blocked)=0 then
    raise exception '控制效果必須明確指定 blocked_actions 陣列。';
  end if;
  for v_action in select jsonb_array_elements_text(v_blocked)
  loop
    if v_action not in ('all','movement','attack','spellcasting','reactions') then
      raise exception '不支援的控制行動類別：%',v_action;
    end if;
  end loop;

  if jsonb_typeof(v_runtime->'duration_rounds') is distinct from 'number'
     or (v_runtime->>'duration_rounds')::numeric <> trunc((v_runtime->>'duration_rounds')::numeric) then
    raise exception 'duration_rounds 必須是整數。';
  end if;
  v_duration := (v_runtime->>'duration_rounds')::integer;
  if v_duration < 1 or v_duration > 100 then
    raise exception '控制效果持續回合必須介於 1 至 100。';
  end if;

  v_attribute := v_runtime->>'resistance_attribute';
  v_formula := v_runtime->>'resistance_formula';
  v_retest := v_runtime->>'retest_rule';
  if v_attribute not in ('STR','DEX','CON','INT','WIS','CHA','LUK','WIL')
     or jsonb_typeof(v_runtime->'resistance_dc') is distinct from 'number'
     or (v_runtime->>'resistance_dc')::numeric <> trunc((v_runtime->>'resistance_dc')::numeric) then
    raise exception '控制效果必須明確定義抵抗屬性與整數 DC。';
  end if;
  v_dc := (v_runtime->>'resistance_dc')::integer;
  if v_dc < 1 or v_dc > 100 then raise exception '抵抗 DC 必須介於 1 至 100。'; end if;
  if v_formula <> 'd20_plus_attribute_modifier_vs_dc' then
    raise exception '目前僅支援 d20 + 屬性調整值對抗 DC 的抵抗公式。';
  end if;
  if v_retest <> 'each_round' then
    raise exception '目前控制效果只支援來源明確指定每回合抵抗的規格。';
  end if;

  v_stack_policy := coalesce(v_runtime->>'stack_policy','no_stack');
  if v_stack_policy not in ('no_stack','refresh','replace') then
    raise exception '控制效果 stack_policy 目前只支援 no_stack、refresh、replace。';
  end if;

  select * into v_log from public.spell_cast_logs
  where id=p_cast_log_id for share;
  if not found or v_log.resolution_status <> 'success'
     or v_log.spell_id <> v_spec.source_id
     or v_log.encounter_id is null then
    raise exception '施法紀錄不存在、未成功或與來源規格不符。';
  end if;

  select * into v_enc from public.combat_encounters
  where id=v_log.encounter_id for update;
  if not found or v_enc.status <> 'active' then raise exception '戰鬥不存在或已結束。'; end if;
  if coalesce(v_role,'') not in ('admin','super_admin') and v_enc.gm_id <> v_user then
    raise exception '只有本場 GM 可以套用控制效果。';
  end if;
  if not exists (
    select 1 from public.combat_participants cp
    where cp.encounter_id=v_enc.id and cp.character_id=v_log.character_id and cp.is_active
  ) or not exists (
    select 1 from public.combat_participants cp
    where cp.encounter_id=v_enc.id and cp.character_id=p_target_character_id and cp.is_active
  ) then
    raise exception '施法者與目標都必須是本場有效參戰角色。';
  end if;

  select * into v_target from public.characters
  where id=p_target_character_id for update;
  if not found or coalesce((v_target.character_data#>>'{derived_stats,dead}')::boolean,false) then
    raise exception '目標角色不存在或已正式死亡。';
  end if;

  if jsonb_typeof(v_target.character_data#>'{attributes}'->v_attribute)='object' then
    v_attr := (v_target.character_data#>'{attributes}'->v_attribute->>'value')::numeric;
  else
    v_attr := (v_target.character_data#>>array['attributes',v_attribute])::numeric;
  end if;
  if v_attr is null then raise exception '目標角色缺少抵抗屬性。'; end if;

  v_roll := private.ir_secure_d20();
  v_modifier := floor((v_attr-10)/2)::integer;
  v_total := v_roll+v_modifier;
  if v_total >= v_dc then
    return jsonb_build_object(
      'success',true,'resisted',true,'effect_key',p_effect_key,
      'resistance',jsonb_build_object('attribute',v_attribute,'d20',v_roll,
        'attribute_modifier',v_modifier,'total',v_total,'dc',v_dc)
    );
  end if;

  select * into v_existing from public.character_effects
  where character_id=p_target_character_id and effect_key=p_effect_key
    and status='active' order by created_at desc limit 1 for update;

  if found and v_stack_policy='no_stack' then
    return jsonb_build_object('success',true,'already_active',true,'effect_id',v_existing.id);
  elsif found and v_stack_policy='refresh' then
    update public.character_effects
    set remaining_rounds=v_duration, last_tick_round=v_enc.round_number,
        next_tick_round=v_enc.round_number+1, metadata=jsonb_build_object(
          'blocked_actions',v_blocked,'resistance_attribute',v_attribute,
          'resistance_dc',v_dc,'resistance_skill_bonus',0,'resistance_modifier',0,
          'resistance_formula',v_formula,'retest_rule',v_retest,
          'control_contract_version',1,'trusted_source_spec_id',v_spec.id,
          'source_runtime_snapshot',v_runtime
        ), source_cast_log_id=v_log.id,source_spell_id=v_log.spell_id,
        source_effect_spec_id=v_spec.id,source_character_id=v_log.character_id,
        source_instance_id=coalesce(v_log.combat_action_log_id,v_log.id),
        updated_at=now()
    where id=v_existing.id returning id into v_effect_id;
  elsif found and v_stack_policy='replace' then
    update public.character_effects set status='cancelled',updated_at=now()
    where character_id=p_target_character_id and effect_key=p_effect_key and status='active';
  end if;

  if v_effect_id is null then
    insert into public.character_effects(
      character_id,source_cast_log_id,source_spell_id,effect_name,effect_type,amount,
      remaining_rounds,metadata,status,created_by,effect_key,source_effect_spec_id,
      source_character_id,source_instance_id,stack_count,stack_policy,tick_timing,
      next_tick_round,resistance_attribute,resistance_dc,last_tick_round
    ) values (
      p_target_character_id,v_log.id,v_log.spell_id,v_spec.source_name,'control',0,
      v_duration,jsonb_build_object(
        'blocked_actions',v_blocked,'resistance_attribute',v_attribute,
        'resistance_dc',v_dc,'resistance_skill_bonus',0,'resistance_modifier',0,
        'resistance_formula',v_formula,'retest_rule',v_retest,
        'control_contract_version',1,'trusted_source_spec_id',v_spec.id,
        'source_runtime_snapshot',v_runtime
      ),'active',v_user,p_effect_key,v_spec.id,v_log.character_id,
      coalesce(v_log.combat_action_log_id,v_log.id),1,'no_stack','start_of_round',
      v_enc.round_number+1,v_attribute,v_dc,v_enc.round_number
    ) returning id into v_effect_id;
  end if;

  return jsonb_build_object('success',true,'resisted',false,'effect_id',v_effect_id,
    'effect_key',p_effect_key,'blocked_actions',v_blocked,'duration_rounds',v_duration,
    'resistance_dc',v_dc,'resistance_attribute',v_attribute);
end;
$$;

create or replace function public.apply_combat_control_effect(
  p_source_effect_spec_id uuid,
  p_cast_log_id uuid,
  p_target_character_id uuid,
  p_effect_key text
) returns jsonb
language sql
set search_path = ''
as $$
  select private.ir_apply_control_effect_trusted(
    p_source_effect_spec_id,p_cast_log_id,p_target_character_id,p_effect_key
  );
$$;

revoke all on function private.ir_apply_control_effect_trusted(uuid,uuid,uuid,text) from public, anon;
grant execute on function private.ir_apply_control_effect_trusted(uuid,uuid,uuid,text) to authenticated;
revoke all on function public.apply_combat_control_effect(uuid,uuid,uuid,text) from public, anon;
grant execute on function public.apply_combat_control_effect(uuid,uuid,uuid,text) to authenticated;
