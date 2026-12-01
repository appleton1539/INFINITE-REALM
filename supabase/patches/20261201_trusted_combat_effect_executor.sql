CREATE OR REPLACE FUNCTION private.ir_jsonb_array_has_items_or_missing(p_value jsonb)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
  select case
    when jsonb_typeof(p_value)='array' then jsonb_array_length(p_value)>0
    else true
  end;
$function$


CREATE OR REPLACE FUNCTION private.ir_apply_effect_component_trusted(p_source_effect_spec_id uuid, p_cast_log_id uuid, p_target_character_id uuid, p_effect_key text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid := auth.uid();
  v_role text;
  v_spec public.combat_effect_specs%rowtype;
  v_definition public.combat_effect_definitions%rowtype;
  v_log public.spell_cast_logs%rowtype;
  v_encounter public.combat_encounters%rowtype;
  v_target public.characters%rowtype;
  v_component jsonb;
  v_runtime jsonb;
  v_effect_type text;
  v_amount numeric;
  v_duration integer;
  v_tick_timing text;
  v_stack_policy text;
  v_resistance_attribute text;
  v_resistance_dc integer;
  v_attribute_value numeric;
  v_roll integer;
  v_total integer;
  v_existing public.character_effects%rowtype;
  v_effect_id uuid;
begin
  if v_user is null then raise exception '請先登入。'; end if;
  select p.role::text into v_role from public.profiles p where p.id=v_user;
  if coalesce(v_role,'') not in ('gm','admin','super_admin') then
    raise exception '只有本場 GM 或管理員可以套用效果。';
  end if;

  select * into v_spec
  from public.combat_effect_specs
  where id=p_source_effect_spec_id
  for share;
  if not found then raise exception '找不到效果來源規格。'; end if;
  if v_spec.source_kind <> 'spell' then raise exception '此執行器目前只接受法術來源。'; end if;
  if v_spec.implementation_status <> 'implemented'
     or coalesce((v_spec.mechanics->>'execution_allowed')::boolean,false) is not true
     or private.ir_jsonb_array_has_items_or_missing(v_spec.mechanics->'missing_fields') then
    raise exception '此來源規格尚未完成實作，不允許執行。';
  end if;
  if jsonb_typeof(v_spec.mechanics->'effect_components') is distinct from 'array' then
    raise exception '來源規格缺少效果元件。';
  end if;

  select e.value into v_component
  from jsonb_array_elements(v_spec.mechanics->'effect_components') e(value)
  where e.value->>'effect_key'=p_effect_key
  limit 1;
  if v_component is null then raise exception '來源規格不包含指定效果。'; end if;
  if private.ir_jsonb_array_has_items_or_missing(v_component->'missing_fields') then
    raise exception '此效果元件仍有未補齊欄位。';
  end if;
  v_runtime := v_component->'runtime';
  if jsonb_typeof(v_runtime) is distinct from 'object' then
    raise exception '效果元件尚未提供標準 runtime 定義。';
  end if;

  select * into v_definition from public.combat_effect_definitions d where d.effect_key=p_effect_key;
  if not found then raise exception '找不到共用效果定義。'; end if;
  if exists (select 1 from unnest(v_definition.required_parameters) rp where not (v_runtime ? rp) or jsonb_typeof(v_runtime->rp) is null or jsonb_typeof(v_runtime->rp)='null') then
    raise exception 'runtime 尚未提供共用效果定義要求的全部參數。';
  end if;

  if jsonb_typeof(v_runtime->'amount') is distinct from 'number'
     or jsonb_typeof(v_runtime->'duration_rounds') is distinct from 'number'
     or jsonb_typeof(v_runtime->'effect_type') is distinct from 'string'
     or jsonb_typeof(v_runtime->'tick_timing') is distinct from 'string'
     or jsonb_typeof(v_runtime->'stack_policy') is distinct from 'string' then
    raise exception 'runtime 必須明確提供 amount、duration_rounds、effect_type、tick_timing 與 stack_policy。';
  end if;

  v_amount := (v_runtime->>'amount')::numeric;
  if (v_runtime->>'duration_rounds')::numeric <> trunc((v_runtime->>'duration_rounds')::numeric) then
    raise exception 'duration_rounds 必須是整數。';
  end if;
  v_duration := (v_runtime->>'duration_rounds')::integer;
  v_effect_type := v_runtime->>'effect_type';
  v_tick_timing := v_runtime->>'tick_timing';
  v_stack_policy := v_runtime->>'stack_policy';
  if v_amount < 0 or v_amount > 100000 or v_duration < 1 or v_duration > 1000 then
    raise exception 'runtime 數值超出允許範圍。';
  end if;
  if v_effect_type not in ('dot','hot') then
    raise exception '目前只開放一般週期傷害／治療；控制、元素、護甲與防禦效果尚未接入專用執行器。';
  end if;
  if coalesce(v_runtime->>'resolver','') not in ('generic_non_elemental_dot_v1','generic_hot_v1') then
    raise exception '此效果尚未註冊可用的專用 resolver。';
  end if;
  if (v_effect_type='dot' and (coalesce(v_runtime->>'resolver','')<>'generic_non_elemental_dot_v1' or coalesce(v_runtime->>'damage_type','')<>'non_elemental'))
     or (v_effect_type='hot' and coalesce(v_runtime->>'resolver','')<>'generic_hot_v1') then
    raise exception 'runtime resolver 與效果類型不相符。';
  end if;
  if v_tick_timing not in ('start_of_round','end_of_round') then
    raise exception '目前執行器只支援回合開始或回合結束結算。';
  end if;
  if v_stack_policy not in ('no_stack','refresh','replace','stack','independent') then
    raise exception 'runtime stack_policy 不受支援。';
  end if;

  select * into v_log
  from public.spell_cast_logs
  where id=p_cast_log_id
  for share;
  if not found or v_log.resolution_status <> 'success' then
    raise exception '只能使用已成功判定的施法紀錄。';
  end if;
  if v_log.spell_id <> v_spec.source_id then
    raise exception '施法紀錄與效果來源規格不相符。';
  end if;
  if v_log.encounter_id is null then
    raise exception '效果執行目前必須綁定有效戰鬥遭遇。';
  end if;

  select * into v_encounter
  from public.combat_encounters
  where id=v_log.encounter_id
  for update;
  if not found or v_encounter.status <> 'active' then
    raise exception '戰鬥遭遇不存在或已結束。';
  end if;
  if coalesce(v_role,'') not in ('admin','super_admin') and v_encounter.gm_id <> v_user then
    raise exception '只有本場 GM 可以套用此效果。';
  end if;
  if not exists (
    select 1 from public.combat_participants cp
    where cp.encounter_id=v_encounter.id
      and cp.character_id=v_log.character_id
      and cp.is_active
  ) then raise exception '施法者不是本場有效參戰角色。'; end if;
  if not exists (
    select 1 from public.combat_participants cp
    where cp.encounter_id=v_encounter.id
      and cp.character_id=p_target_character_id
      and cp.is_active
  ) then raise exception '目標不是本場有效參戰角色。'; end if;

  select * into v_target
  from public.characters
  where id=p_target_character_id
  for update;
  if not found then raise exception '找不到目標角色。'; end if;
  if coalesce((v_target.character_data#>>'{derived_stats,dead}')::boolean,false) then
    raise exception '正式死亡角色不能承受新的效果。';
  end if;

  v_resistance_attribute := v_runtime->>'resistance_attribute';
  if v_resistance_attribute is not null then
    if v_resistance_attribute not in ('STR','DEX','CON','INT','WIS','CHA','LUK','WIL')
       or jsonb_typeof(v_runtime->'resistance_dc') is distinct from 'number' then
      raise exception '抵抗效果必須在 runtime 明確定義有效屬性與 DC。';
    end if;
    if (v_runtime->>'resistance_dc')::numeric <> trunc((v_runtime->>'resistance_dc')::numeric) then raise exception 'resistance_dc 必須是整數。'; end if;
    v_resistance_dc := (v_runtime->>'resistance_dc')::integer;
    if v_resistance_dc < 1 or v_resistance_dc > 1000 then
      raise exception '抵抗 DC 超出允許範圍。';
    end if;
    if jsonb_typeof(v_target.character_data#>'{attributes}')='object'
       and jsonb_typeof(v_target.character_data#>'{attributes}') is not null then
      if jsonb_typeof(v_target.character_data#>'{attributes}'->v_resistance_attribute)='object' then
        v_attribute_value := (v_target.character_data#>'{attributes}'->v_resistance_attribute->>'value')::numeric;
      else
        v_attribute_value := (v_target.character_data#>>array['attributes',v_resistance_attribute])::numeric;
      end if;
    end if;
    if v_attribute_value is null then raise exception '目標角色缺少抵抗屬性。'; end if;
    v_roll := private.ir_secure_d20();
    v_total := v_roll + floor((v_attribute_value-10)/2)::integer;
    if v_total >= v_resistance_dc then
      return jsonb_build_object(
        'success',true,'resisted',true,'effect_key',p_effect_key,
        'resistance',jsonb_build_object('attribute',v_resistance_attribute,'d20',v_roll,'modifier',floor((v_attribute_value-10)/2)::integer,'total',v_total,'dc',v_resistance_dc)
      );
    end if;
  end if;

  select * into v_existing
  from public.character_effects ce
  where ce.character_id=p_target_character_id
    and ce.effect_key=p_effect_key
    and ce.source_effect_spec_id=p_source_effect_spec_id
    and ce.status='active'
  order by ce.created_at desc
  limit 1
  for update;

  if found and v_stack_policy='no_stack' then
    return jsonb_build_object('success',true,'already_active',true,'effect_id',v_existing.id);
  elsif found and v_stack_policy='refresh' then
    update public.character_effects
    set amount=v_amount,remaining_rounds=v_duration,last_tick_round=v_encounter.round_number-1,
        next_tick_round=v_encounter.round_number,stack_count=1,
        tick_timing=v_tick_timing,stack_policy=v_stack_policy,
        resistance_attribute=v_resistance_attribute,resistance_dc=v_resistance_dc,
        source_cast_log_id=v_log.id,source_spell_id=v_log.spell_id,
        source_character_id=v_log.character_id,
        source_instance_id=coalesce(v_log.combat_action_log_id,v_log.id),
        updated_at=now()
    where id=v_existing.id
    returning id into v_effect_id;
  elsif found and v_stack_policy='replace' then
    update public.character_effects set status='cancelled',updated_at=now()
    where character_id=p_target_character_id and effect_key=p_effect_key and status='active';
  elsif found and v_stack_policy='stack' then
    update public.character_effects
    set stack_count=least(99,stack_count+1),remaining_rounds=greatest(remaining_rounds,v_duration),
        amount=v_amount,updated_at=now()
    where id=v_existing.id
    returning id into v_effect_id;
  end if;

  if v_effect_id is null then
    insert into public.character_effects(
      character_id,source_cast_log_id,source_spell_id,effect_name,effect_type,amount,
      remaining_rounds,metadata,status,created_by,effect_key,source_effect_spec_id,
      source_character_id,source_instance_id,stack_count,stack_policy,tick_timing,
      next_tick_round,resistance_attribute,resistance_dc,last_tick_round
    )
    values(
      p_target_character_id,v_log.id,v_log.spell_id,v_spec.source_name,v_effect_type,v_amount,
      v_duration,jsonb_build_object('trusted_source_spec_id',v_spec.id,'effect_key',p_effect_key),
      'active',v_user,p_effect_key,v_spec.id,v_log.character_id,
      coalesce(v_log.combat_action_log_id,v_log.id),1,v_stack_policy,v_tick_timing,
      v_encounter.round_number,v_resistance_attribute,v_resistance_dc,v_encounter.round_number-1
    )
    returning id into v_effect_id;
  end if;

  return jsonb_build_object('success',true,'resisted',false,'effect_id',v_effect_id,
    'effect_key',p_effect_key,'duration_rounds',v_duration,'tick_timing',v_tick_timing);
end;
$function$


CREATE OR REPLACE FUNCTION private.ir_tick_encounter_effects_trusted(p_encounter_id uuid, p_phase text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid := auth.uid();
  v_role text;
  v_encounter public.combat_encounters%rowtype;
  v_effect public.character_effects%rowtype;
  v_spec public.combat_effect_specs%rowtype;
  v_definition public.combat_effect_definitions%rowtype;
  v_component jsonb;
  v_runtime jsonb;
  v_character public.characters%rowtype;
  v_current numeric;
  v_max numeric;
  v_con numeric;
  v_damage numeric;
  v_remaining numeric;
  v_absorbed numeric;
  v_shield public.character_effects%rowtype;
  v_shield_take numeric;
  v_next numeric;
  v_processed integer := 0;
  v_results jsonb := '[]'::jsonb;
begin
  if v_user is null then raise exception '請先登入。'; end if;
  if p_phase is null or p_phase not in ('start_of_round','end_of_round') then
    raise exception '結算階段不合法。';
  end if;
  select p.role::text into v_role from public.profiles p where p.id=v_user;
  if coalesce(v_role,'') not in ('gm','admin','super_admin') then
    raise exception '只有 GM 或管理員可以結算效果。';
  end if;

  select * into v_encounter
  from public.combat_encounters
  where id=p_encounter_id
  for update;
  if not found or v_encounter.status <> 'active' then
    raise exception '戰鬥不存在或已結束。';
  end if;
  if coalesce(v_role,'') not in ('admin','super_admin') and v_encounter.gm_id <> v_user then
    raise exception '只有本場 GM 可以結算效果。';
  end if;

  for v_effect in
    select ce.*
    from public.character_effects ce
    join public.spell_cast_logs scl on scl.id=ce.source_cast_log_id
    where scl.encounter_id=v_encounter.id
      and ce.status='active'
      and ce.effect_key is not null
      and ce.source_effect_spec_id is not null
      and ce.tick_timing=p_phase
      and ce.last_tick_round < v_encounter.round_number
      and ce.remaining_rounds > 0
    order by ce.created_at,ce.id
    for update of ce
  loop
    if not exists (
      select 1 from public.character_effects ce2
      where ce2.id=v_effect.id and ce2.status='active'
    ) then
      continue;
    end if;

    select * into v_spec
    from public.combat_effect_specs
    where id=v_effect.source_effect_spec_id;
    if not found
       or v_spec.source_kind <> 'spell'
       or v_spec.source_id <> (select scl.spell_id from public.spell_cast_logs scl where scl.id=v_effect.source_cast_log_id)
       or v_spec.implementation_status <> 'implemented'
       or coalesce((v_spec.mechanics->>'execution_allowed')::boolean,false) is not true
       or (private.ir_jsonb_array_has_items_or_missing(v_spec.mechanics->'missing_fields'))
       or jsonb_typeof(v_spec.mechanics->'effect_components') <> 'array' then
      continue;
    end if;

    select e.value into v_component
    from jsonb_array_elements(v_spec.mechanics->'effect_components') e(value)
    where e.value->>'effect_key'=v_effect.effect_key
    limit 1;
    if v_component is null
       or (private.ir_jsonb_array_has_items_or_missing(v_component->'missing_fields')) then
      continue;
    end if;
    v_runtime := v_component->'runtime';
    if jsonb_typeof(v_runtime) is distinct from 'object'
       or v_runtime->>'tick_timing' is distinct from p_phase
       or v_runtime->>'effect_type' is distinct from v_effect.effect_type
       or jsonb_typeof(v_runtime->'amount') is distinct from 'number'
       or (v_runtime->>'amount')::numeric <> v_effect.amount
       or (v_effect.effect_type='dot' and (coalesce(v_runtime->>'resolver','')<>'generic_non_elemental_dot_v1' or coalesce(v_runtime->>'damage_type','')<>'non_elemental'))
       or (v_effect.effect_type='hot' and coalesce(v_runtime->>'resolver','')<>'generic_hot_v1') then
      continue;
    end if;
    select * into v_definition from public.combat_effect_definitions d where d.effect_key=v_effect.effect_key;
    if not found or exists (select 1 from unnest(v_definition.required_parameters) rp where not (v_runtime ? rp) or jsonb_typeof(v_runtime->rp) is null or jsonb_typeof(v_runtime->rp)='null') then
      continue;
    end if;

    select * into v_character
    from public.characters
    where id=v_effect.character_id
    for update;
    if not found then
      update public.character_effects set status='cancelled',updated_at=now()
      where id=v_effect.id;
      continue;
    end if;
    if coalesce((v_character.character_data#>>'{derived_stats,dead}')::boolean,false) then
      update public.character_effects set status='cancelled',updated_at=now()
      where id=v_effect.id and status='active';
      continue;
    end if;

    v_current := coalesce(
      (v_character.character_data#>>'{derived_stats,current_hp}')::numeric,
      (v_character.character_data#>>'{derived_stats,HP,value}')::numeric,0
    );
    v_max := coalesce(
      (v_character.character_data#>>'{derived_stats,max_hp}')::numeric,
      (v_character.character_data#>>'{derived_stats,HP,max}')::numeric,v_current
    );
    v_con := greatest(1,coalesce(
      (v_character.character_data#>>'{attributes,CON,value}')::numeric,
      (v_character.character_data#>>'{attributes,CON}')::numeric,10
    ));
    v_next := v_current;
    v_absorbed := 0;

    if v_effect.effect_type='dot' then
      v_damage := v_effect.amount * v_effect.stack_count;
      v_remaining := v_damage;
      for v_shield in
        select * from public.character_effects
        where character_id=v_effect.character_id
          and effect_type='shield' and status='active' and amount>0
        order by created_at,id
        for update
      loop
        exit when v_remaining<=0;
        v_shield_take := least(v_remaining,v_shield.amount);
        update public.character_effects
        set amount=amount-v_shield_take,
            status=case when amount-v_shield_take<=0 then 'expired' else 'active' end,
            updated_at=now()
        where id=v_shield.id;
        v_remaining := v_remaining-v_shield_take;
        v_absorbed := v_absorbed+v_shield_take;
      end loop;
      v_next := greatest(-v_con,v_current-v_remaining);
    elsif v_effect.effect_type='hot' then
      v_next := least(v_max,v_current+v_effect.amount*v_effect.stack_count);
    end if;

    if v_effect.effect_type in ('dot','hot') then
      perform set_config('ir.allow_character_resource_change','on',true);
      update public.characters
      set character_data=jsonb_set(
        jsonb_set(
          jsonb_set(
            jsonb_set(character_data,'{derived_stats,current_hp}',to_jsonb(v_next),true),
            '{derived_stats,incapacitated}',to_jsonb(v_next<=0 and v_next> -v_con),true
          ),
          '{derived_stats,dead}',to_jsonb(v_next<= -v_con),true
        ),
        '{derived_stats,death_threshold}',to_jsonb(-v_con),true
      )
      where id=v_effect.character_id;
    end if;

    update public.character_effects
    set last_tick_round=v_encounter.round_number,
        next_tick_round=v_encounter.round_number+1,
        remaining_rounds=greatest(0,remaining_rounds-1),
        status=case when status='active' and remaining_rounds<=1 then 'expired' else status end,
        last_tick_at=now(),updated_at=now()
    where id=v_effect.id;

    v_processed := v_processed+1;
    v_results := v_results || jsonb_build_array(jsonb_build_object(
      'effect_id',v_effect.id,'effect_key',v_effect.effect_key,
      'target_character_id',v_effect.character_id,'effect_type',v_effect.effect_type,
      'hp_before',v_current,'hp_after',v_next,'shield_absorbed',v_absorbed,
      'remaining_rounds',greatest(0,v_effect.remaining_rounds-1)
    ));
  end loop;

  return jsonb_build_object('success',true,'encounter_id',v_encounter.id,
    'round_number',v_encounter.round_number,'phase',p_phase,
    'processed',v_processed,'results',v_results);
end;
$function$


CREATE OR REPLACE FUNCTION public.apply_combat_effect_component(p_source_effect_spec_id uuid, p_cast_log_id uuid, p_target_character_id uuid, p_effect_key text)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$
  select private.ir_apply_effect_component_trusted(
    p_source_effect_spec_id,p_cast_log_id,p_target_character_id,p_effect_key
  );
$function$


CREATE OR REPLACE FUNCTION public.tick_encounter_effects(p_encounter_id uuid, p_phase text)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$
  select private.ir_tick_encounter_effects_trusted(p_encounter_id,p_phase);
$function$


revoke all on function private.ir_jsonb_array_has_items_or_missing(jsonb) from public, anon;
grant execute on function private.ir_jsonb_array_has_items_or_missing(jsonb) to authenticated;

revoke all on function private.ir_apply_effect_component_trusted(uuid,uuid,uuid,text) from public, anon;
revoke all on function private.ir_tick_encounter_effects_trusted(uuid,text) from public, anon;
grant usage on schema private to authenticated;
grant execute on function private.ir_apply_effect_component_trusted(uuid,uuid,uuid,text) to authenticated;
grant execute on function private.ir_tick_encounter_effects_trusted(uuid,text) to authenticated;

revoke all on function public.apply_combat_effect_component(uuid,uuid,uuid,text) from public, anon;
revoke all on function public.tick_encounter_effects(uuid,text) from public, anon;
grant execute on function public.apply_combat_effect_component(uuid,uuid,uuid,text) to authenticated;
grant execute on function public.tick_encounter_effects(uuid,text) to authenticated;
