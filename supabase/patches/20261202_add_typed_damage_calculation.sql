-- 2026-12-02: typed damage calculation and skill-selected percentage bases
-- Private calculation helpers only. They do not apply damage, consume shields,
-- update HP, or create damage events.

create or replace function private.ir_calculate_typed_damage(
  p_character_data jsonb,
  p_damage_class text,
  p_damage_element text,
  p_raw_damage numeric,
  p_armor_reduction numeric default 0
) returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_class text := lower(btrim(coalesce(p_damage_class,'')));
  v_element text := nullif(lower(btrim(coalesce(p_damage_element,''))),'');
  v_after numeric;
  v_armor numeric := 0;
  v_resistance jsonb := null;
  v_pipeline jsonb := '[]'::jsonb;
begin
  if p_character_data is null or jsonb_typeof(p_character_data) is distinct from 'object' then
    raise exception '角色資料必須是 JSON object。';
  end if;
  if p_raw_damage is null or p_raw_damage < 0 or p_raw_damage > 1000000 then
    raise exception '原始傷害必須介於 0 至 1000000。';
  end if;
  if p_armor_reduction is null or p_armor_reduction < 0 or p_armor_reduction > 1000000 then
    raise exception '護甲減傷必須介於 0 至 1000000。';
  end if;

  if v_class = 'physical' then
    v_after := p_raw_damage;
    v_armor := least(v_after,p_armor_reduction);
    v_pipeline := jsonb_build_array('physical_armor');
  elsif v_class = 'magic' then
    if v_element is null then
      raise exception '魔法傷害必須指定元素或 non_elemental。';
    end if;
    if v_element = 'non_elemental' then
      v_after := p_raw_damage;
    else
      v_resistance := private.ir_calculate_elemental_resistance(p_character_data,v_element,p_raw_damage);
      v_after := (v_resistance->>'post_resistance_damage')::numeric;
    end if;
    v_pipeline := jsonb_build_array('magic_resistance');
  elsif v_class = 'true' then
    v_after := p_raw_damage;
    v_pipeline := jsonb_build_array('bypass_resistance_armor_shield');
  elsif v_class = 'effect' then
    raise exception '效果傷害必須提供底層 damage_class（physical、magic 或 true），不可直接結算。';
  elsif v_class = 'percentage' then
    raise exception '百分比傷害必須先由技能指定基準解析為原始傷害，再進入 typed damage。';
  else
    raise exception '不支援的傷害分類：%',p_damage_class;
  end if;

  return jsonb_build_object(
    'damage_class',v_class,
    'damage_element',v_element,
    'raw_damage',p_raw_damage,
    'resistance',v_resistance,
    'post_resistance_damage',v_after,
    'armor_reduction_requested',case when v_class='physical' then p_armor_reduction else 0 end,
    'armor_reduction_applied',v_armor,
    'post_armor_damage',greatest(0,v_after-v_armor),
    'bypass_shield',v_class='true',
    'pipeline',v_pipeline || case when v_class='physical' then jsonb_build_array('armor') else '[]'::jsonb end
  );
end;
$function$;

create or replace function private.ir_resolve_percentage_damage(
  p_target_character_data jsonb,
  p_basis_key text,
  p_percentage numeric
) returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_basis_key text := lower(btrim(coalesce(p_basis_key,'')));
  v_basis numeric;
  v_damage numeric;
begin
  if p_target_character_data is null or jsonb_typeof(p_target_character_data) is distinct from 'object' then
    raise exception '目標角色資料必須是 JSON object。';
  end if;
  if p_percentage is null or p_percentage < 0 or p_percentage > 100 then
    raise exception '百分比傷害比例必須介於 0 至 100。';
  end if;

  case v_basis_key
    when 'current_hp' then
      v_basis := coalesce((p_target_character_data#>>'{derived_stats,current_hp}')::numeric,
                          (p_target_character_data#>>'{derived_stats,HP,value}')::numeric);
    when 'max_hp' then
      v_basis := coalesce((p_target_character_data#>>'{derived_stats,max_hp}')::numeric,
                          (p_target_character_data#>>'{derived_stats,HP,max}')::numeric);
    when 'current_mp' then
      v_basis := coalesce((p_target_character_data#>>'{derived_stats,current_mp}')::numeric,
                          (p_target_character_data#>>'{derived_stats,MP,value}')::numeric);
    when 'max_mp' then
      v_basis := coalesce((p_target_character_data#>>'{derived_stats,max_mp}')::numeric,
                          (p_target_character_data#>>'{derived_stats,MP,max}')::numeric);
    when 'str','dex','con','int','wis','cha','wil','luk' then
      v_basis := coalesce((p_target_character_data#>>array['attributes',upper(v_basis_key),'value'])::numeric,
                          (p_target_character_data#>>array['attributes',upper(v_basis_key)])::numeric);
    else
      raise exception '不支援的百分比傷害基準：%',p_basis_key;
  end case;

  if v_basis is null or v_basis < 0 then
    raise exception '百分比傷害基準不存在或小於 0：%',p_basis_key;
  end if;
  v_damage := v_basis * p_percentage / 100;
  return jsonb_build_object(
    'basis_key',v_basis_key,
    'basis_value',v_basis,
    'percentage',p_percentage,
    'raw_damage',v_damage,
    'rounding','unresolved'
  );
end;
$function$;

revoke all on function private.ir_calculate_typed_damage(jsonb,text,text,numeric,numeric) from public, anon, authenticated;
revoke all on function private.ir_resolve_percentage_damage(jsonb,text,numeric) from public, anon, authenticated;
