-- Applied to Supabase project rblbxkupztphkehhzojr on 2026-12-08.
-- Reproducible definition of the approved typed spell-damage runtime.
CREATE OR REPLACE FUNCTION private.resolve_combat_spell_damage(p_action_log_id uuid, p_target_character_id uuid, p_armor_reduction numeric DEFAULT 0, p_damage_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid := auth.uid();
  v_role text;
  v_log public.combat_action_logs%rowtype;
  v_enc public.combat_encounters%rowtype;
  v_cast public.spell_cast_logs%rowtype;
  v_spell public.spells%rowtype;
  v_caster public.characters%rowtype;
  v_target public.characters%rowtype;
  v_spec public.combat_effect_specs%rowtype;
  v_snapshot jsonb;
  v_contract jsonb;
  v_validation jsonb;
  v_component jsonb;
  v_amount jsonb;
  v_amount_mode text;
  v_raw numeric;
  v_expression jsonb;
  v_percentage jsonb;
  v_typed jsonb;
  v_damage_class text;
  v_damage_element text;
  v_armor numeric := 0;
  v_hp_before numeric;
  v_hp_after numeric;
  v_con numeric;
  v_remaining numeric;
  v_absorbed numeric := 0;
  v_take numeric;
  v_shield public.character_effects%rowtype;
  v_event jsonb;
  v_note text;
  v_attrs jsonb;
  v_dice jsonb := '[]'::jsonb;
  v_bypass_shield boolean := false;
begin
  if v_user is null then
    raise exception '請先登入。';
  end if;

  select p.role::text into v_role
  from public.profiles p
  where p.id = v_user;

  if p_action_log_id is null or p_target_character_id is null then
    raise exception '施法紀錄與目標角色不可為空。';
  end if;
  if p_armor_reduction is null or p_armor_reduction < 0 or p_armor_reduction > 100000 then
    raise exception '額外護甲減傷必須介於 0 至 100000。';
  end if;

  select * into v_log
  from public.combat_action_logs
  where id = p_action_log_id
  for update;

  if not found or v_log.action_type <> 'spellcasting' or v_log.result <> 'submitted' then
    raise exception '找不到待結算的施法紀錄，或該法術已經處理。';
  end if;

  select * into v_enc
  from public.combat_encounters
  where id = v_log.encounter_id
  for update;

  if not found or v_enc.status <> 'active'
     or not (v_enc.gm_id = v_user or v_role in ('admin','super_admin')) then
    raise exception '只有此場進行中戰鬥的 GM 或管理員可以結算法術。';
  end if;

  select * into v_cast
  from public.spell_cast_logs
  where combat_action_log_id = p_action_log_id
  for update;

  if not found or v_cast.resolution_status <> 'pending' then
    raise exception '找不到待處理的法術施放紀錄，或該法術已結算。';
  end if;
  if v_cast.encounter_id is distinct from v_enc.id
     or v_cast.character_id is distinct from v_log.actor_character_id then
    raise exception '法術施放紀錄與戰鬥行動紀錄不一致。';
  end if;

  if not exists (
    select 1 from public.combat_participants cp
    where cp.encounter_id = v_enc.id
      and cp.character_id = p_target_character_id
      and cp.is_active
  ) then
    raise exception '目標不是此場戰鬥的有效參戰者。';
  end if;

  select * into v_caster
  from public.characters
  where id = v_cast.character_id
  for update;
  if not found or private.character_is_dead(v_cast.character_id)
     or private.character_is_incapacitated(v_cast.character_id) then
    raise exception '施法者不存在、已正式死亡或目前失能。';
  end if;

  select * into v_target
  from public.characters
  where id = p_target_character_id
  for update;
  if not found or private.character_is_dead(p_target_character_id) then
    raise exception '目標不存在或已正式死亡。';
  end if;

  select * into v_spell
  from public.spells
  where id = v_cast.spell_id and status = 'published';
  if not found then
    raise exception '法術不存在或尚未正式發布。';
  end if;

  if v_spell.mp_cost_review_required or v_spell.mp_cost is null then
    raise exception '法術 MP 消耗資料待核對，不能自動結算。';
  end if;

  -- The cast-time snapshot is authoritative, but it must still match the
  -- currently approved specification. Revoked or edited specs cannot execute.
  v_snapshot := v_cast.spell_spec_snapshot;
  if v_snapshot is null
     or v_snapshot->>'source_kind' is distinct from 'spell'
     or v_snapshot->>'source_id' is distinct from v_cast.spell_id
     or nullif(v_snapshot->>'source_effect_spec_id','') is null then
    raise exception '此施法紀錄沒有有效的法術規格快照，請交由 GM 個別裁定。';
  end if;

  begin
    select * into v_spec
    from public.combat_effect_specs
    where id = (v_snapshot->>'source_effect_spec_id')::uuid
      and source_kind = 'spell'
      and source_id = v_cast.spell_id
    for share;
  exception when invalid_text_representation then
    raise exception '法術規格快照識別碼格式錯誤。';
  end;

  if not found
     or v_spec.implementation_status <> 'implemented'
     or coalesce((v_spec.mechanics->>'execution_allowed')::boolean,false) is not true
     or private.ir_jsonb_array_has_items_or_missing(v_spec.mechanics->'missing_fields')
     or v_spec.rule_version is distinct from nullif(v_snapshot->>'rule_version','')::integer
     or v_spec.mechanics is distinct from v_snapshot->'mechanics' then
    raise exception '法術規格尚未核准、已被修改或已撤銷執行權限。';
  end if;

  v_contract := private.ir_extract_spell_damage_dsl_contract(v_snapshot);
  if coalesce((v_contract->>'contract_valid')::boolean,false) is not true then
    raise exception '法術傷害規格未通過 DSL 驗證： %', coalesce(v_contract->'blockers','[]'::jsonb);
  end if;

  v_validation := v_contract->'damage_dsl_validation';
  if jsonb_array_length(coalesce(v_validation->'components','[]'::jsonb)) <> 1 then
    raise exception '目前第一階段只支援單一直接傷害元件；複合與多段法術暫由 GM 結算。';
  end if;

  v_component := v_validation->'components'->0;
  if v_component->>'origin' <> 'direct'
     or v_component->>'trigger' <> 'on_hit'
     or v_component->>'effect_key' is not null then
    raise exception '目前只支援命中後觸發的單一直接傷害元件。';
  end if;

  v_damage_class := v_component->>'damage_class';
  v_damage_element := nullif(v_component->>'damage_element','');
  if v_damage_class not in ('physical','magic','true') then
    raise exception '法術傷害分類不受支援。';
  end if;
  if v_damage_class = 'magic' and v_damage_element is null then
    raise exception '魔法傷害必須指定元素。';
  end if;

  v_amount := v_component->'amount';
  v_amount_mode := v_amount->>'mode';

  if v_amount_mode = 'fixed' then
    v_raw := (v_amount->>'value')::numeric;
  elsif v_amount_mode in ('dice','attribute_formula') then
    v_attrs := jsonb_build_object(
      'STR', private.ir_get_effective_character_attribute(v_cast.character_id,'STR'),
      'DEX', private.ir_get_effective_character_attribute(v_cast.character_id,'DEX'),
      'CON', private.ir_get_effective_character_attribute(v_cast.character_id,'CON'),
      'INT', private.ir_get_effective_character_attribute(v_cast.character_id,'INT'),
      'WIS', private.ir_get_effective_character_attribute(v_cast.character_id,'WIS'),
      'CHA', private.ir_get_effective_character_attribute(v_cast.character_id,'CHA'),
      'WIL', private.ir_get_effective_character_attribute(v_cast.character_id,'WIL'),
      'LUK', private.ir_get_effective_character_attribute(v_cast.character_id,'LUK')
    );
    v_expression := private.ir_evaluate_damage_expression(v_amount->>'expression',v_attrs);
    v_raw := (v_expression->>'result')::numeric;
    v_dice := coalesce(v_expression->'rolls','[]'::jsonb);
  elsif v_amount_mode = 'percentage' then
    v_percentage := private.ir_resolve_percentage_damage(
      v_target.character_data,
      v_amount->>'basis_key',
      (v_amount->>'percentage')::numeric
    );
    v_raw := (v_percentage->>'raw_damage')::numeric;
  else
    raise exception '法術傷害數值模式不受支援。';
  end if;

  if v_raw is null or v_raw < 0 or v_raw > 100000 then
    raise exception '法術原始傷害超出允許範圍。';
  end if;

  if v_damage_class = 'physical' then
    select coalesce(sum(i.armor_reduction),0)
      into v_armor
    from public.character_equipment ce
    join public.character_inventory ci
      on ci.id = ce.inventory_item_id and ci.status = 'active'
    join public.items i on i.id = ci.item_id
    where ce.character_id = p_target_character_id;
    v_armor := v_armor + p_armor_reduction;
  else
    v_armor := 0;
  end if;

  v_typed := private.ir_calculate_typed_damage(
    v_target.character_data,
    v_damage_class,
    v_damage_element,
    v_raw,
    v_armor
  );
  v_remaining := (v_typed->>'post_armor_damage')::numeric;
  v_bypass_shield := coalesce((v_typed->>'bypass_shield')::boolean,false);

  if not v_bypass_shield then
    for v_shield in
      select *
      from public.character_effects
      where character_id = p_target_character_id
        and effect_type = 'shield'
        and status = 'active'
        and amount > 0
      order by created_at,id
      for update
    loop
      exit when v_remaining <= 0;
      v_take := least(v_remaining,v_shield.amount);
      update public.character_effects
      set amount = amount - v_take,
          status = case when amount - v_take <= 0 then 'expired' else 'active' end,
          updated_at = now()
      where id = v_shield.id;
      v_remaining := v_remaining - v_take;
      v_absorbed := v_absorbed + v_take;
    end loop;
  end if;

  v_hp_before := coalesce(
    nullif(v_target.character_data#>>'{derived_stats,current_hp}','')::numeric,
    nullif(v_target.character_data#>>'{derived_stats,HP,value}','')::numeric,
    0
  );
  v_con := greatest(1,private.ir_get_effective_character_attribute(p_target_character_id,'CON'));
  v_hp_after := greatest(-v_con,v_hp_before-v_remaining);

  perform set_config('ir.allow_character_resource_change','on',true);
  if v_hp_after <= -v_con then
    perform set_config('ir.allow_dead_target_damage_settlement','on',true);
  end if;

  update public.characters
  set character_data = jsonb_set(
    jsonb_set(
      jsonb_set(
        jsonb_set(coalesce(character_data,'{}'::jsonb),'{derived_stats,current_hp}',to_jsonb(v_hp_after),true),
        '{derived_stats,incapacitated}',to_jsonb(v_hp_after <= 0 and v_hp_after > -v_con),true
      ),
      '{derived_stats,dead}',to_jsonb(v_hp_after <= -v_con),true
    ),
    '{derived_stats,death_threshold}',to_jsonb(-v_con),true
  ),
  updated_at = now()
  where id = p_target_character_id;

  v_note := nullif(left(btrim(coalesce(p_damage_note,'')),1000),'');
  update public.combat_action_logs
  set target_character_id = p_target_character_id,
      result = 'hit_damage_applied',
      detail = concat_ws(
        '；',nullif(detail,''),
        '法術傷害結算：原始 ',v_raw,
        '；分類 ',v_damage_class,
        case when v_damage_element is not null then '／元素 '||v_damage_element else '' end,
        '；護甲減傷 ',coalesce((v_typed->>'armor_reduction_applied')::numeric,0),
        '；護盾吸收 ',v_absorbed,
        '；HP 扣除 ',v_remaining,
        '；HP ',v_hp_before,' → ',v_hp_after,
        case when v_note is not null then '；'||v_note else '' end
      ),
      roll_data = coalesce(roll_data,'{}'::jsonb) || jsonb_build_object(
        'server_spell_damage',jsonb_build_object(
          'spell_id',v_spell.id,'spell_name',v_spell.name,
          'component_key',v_component->>'component_key',
          'damage_class',v_damage_class,'damage_element',v_damage_element,
          'amount_mode',v_amount_mode,'raw_damage',v_raw,
          'expression_runtime',v_expression,'percentage_runtime',v_percentage,
          'typed_damage',v_typed,'dice_rolls',v_dice,
          'source_effect_spec_id',v_spec.id,'rule_version',v_spec.rule_version,
          'rolled_by_server',true,'resolved_at',now()
        ),
        'damage_resolution',jsonb_build_object(
          'raw_damage',v_raw,'damage_mitigation',v_typed,
          'post_armor_damage',(v_typed->>'post_armor_damage')::numeric,
          'shield_absorbed',v_absorbed,'hp_damage',v_remaining,
          'hp_before',v_hp_before,'hp_after',v_hp_after,
          'incapacitated',v_hp_after <= 0 and v_hp_after > -v_con,
          'dead',v_hp_after <= -v_con,'death_threshold',-v_con,
          'resolved_by',v_user,'resolved_at',now()
        )
      )
  where id = p_action_log_id;

  v_event := private.ir_record_damage_event_and_retest(
    p_target_character_id,v_enc.id,'spell',
    p_action_log_id,v_cast.id,null,
    v_raw,(v_typed->>'post_armor_damage')::numeric,
    v_absorbed,greatest(0,v_hp_before-v_hp_after),
    v_hp_before,v_hp_after
  );

  update public.spell_cast_logs
  set resolution_status = 'success',
      resolved_by = v_user,
      resolved_at = now(),
      resolution_note = '已依核准法術規格完成伺服器傷害結算；目標：'||p_target_character_id::text
  where id = v_cast.id;

  return jsonb_build_object(
    'success',true,
    'spell_id',v_spell.id,'spell_name',v_spell.name,
    'action_log_id',p_action_log_id,'cast_log_id',v_cast.id,
    'target_character_id',p_target_character_id,
    'damage_class',v_damage_class,'damage_element',v_damage_element,
    'raw_damage',v_raw,'typed_damage',v_typed,
    'shield_absorbed',v_absorbed,'hp_damage',greatest(0,v_hp_before-v_hp_after),
    'hp_before',v_hp_before,'hp_after',v_hp_after,
    'incapacitated',v_hp_after <= 0 and v_hp_after > -v_con,
    'dead',v_hp_after <= -v_con,'damage_event',v_event,
    'source_effect_spec_id',v_spec.id,
    'resolved_by_server',true
  );
end;
$function$;

revoke all on function private.resolve_combat_spell_damage(uuid,uuid,numeric,text) from public, anon;
grant execute on function private.resolve_combat_spell_damage(uuid,uuid,numeric,text) to authenticated;
