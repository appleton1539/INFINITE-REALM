-- Multiplicative aggregation of elemental resistance sources.
-- Each element accepts an array of {source,tier} objects.
-- A legacy single tier string remains supported as one source.
create or replace function private.ir_calculate_elemental_resistance(
  p_character_data jsonb,
  p_element text,
  p_raw_damage numeric
) returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_sources jsonb;
  v_source jsonb;
  v_source_name text;
  v_tier_key text;
  v_tier private.elemental_resistance_tiers%rowtype;
  v_multiplier numeric := 1;
  v_effective_resistance numeric;
  v_remaining numeric;
  v_breakdown jsonb := '[]'::jsonb;
  v_count integer := 0;
begin
  if p_character_data is null or jsonb_typeof(p_character_data) <> 'object' then
    raise exception '角色資料必須是 JSON object。';
  end if;
  if nullif(btrim(p_element),'') is null then
    raise exception '元素類型不可為空。';
  end if;
  if p_raw_damage is null or p_raw_damage < 0 or p_raw_damage > 1000000 then
    raise exception '原始傷害必須介於 0 至 1000000。';
  end if;
  v_sources := p_character_data #> array['resistances','elements',lower(btrim(p_element))];
  if v_sources is null then
    v_sources := '[]'::jsonb;
  elsif jsonb_typeof(v_sources) = 'string' then
    v_sources := jsonb_build_array(jsonb_build_object('source','legacy_single_source','tier',v_sources #>> '{}'));
  elsif jsonb_typeof(v_sources) <> 'array' then
    raise exception '元素抗性必須是來源陣列；元素：%', p_element;
  end if;
  for v_source in select value from jsonb_array_elements(v_sources)
  loop
    if jsonb_typeof(v_source) <> 'object' then raise exception '每個抗性來源必須是 JSON object。'; end if;
    v_source_name := nullif(btrim(v_source->>'source'),'');
    v_tier_key := nullif(lower(btrim(v_source->>'tier')),'');
    if v_source_name is null or v_tier_key is null then raise exception '抗性來源必須包含 source 與 tier。'; end if;
    select * into v_tier from private.elemental_resistance_tiers where tier_key=v_tier_key;
    if not found then raise exception '抗性來源 % 使用未知階級：%',v_source_name,v_tier_key; end if;
    v_multiplier := v_multiplier * v_tier.damage_multiplier;
    v_count := v_count + 1;
    v_breakdown := v_breakdown || jsonb_build_array(jsonb_build_object(
      'source',v_source_name,'tier',v_tier.tier_key,
      'resistance_percent',v_tier.resistance_percent,
      'damage_multiplier',v_tier.damage_multiplier
    ));
  end loop;
  v_effective_resistance := (1-v_multiplier)*100;
  v_remaining := p_raw_damage*v_multiplier;
  return jsonb_build_object(
    'element',lower(btrim(p_element)),'source_count',v_count,'sources',v_breakdown,
    'effective_resistance_percent',v_effective_resistance,
    'damage_multiplier',v_multiplier,'raw_damage',p_raw_damage,
    'resisted_damage',p_raw_damage-v_remaining,'post_resistance_damage',v_remaining
  );
end;
$function$;
revoke all on function private.ir_calculate_elemental_resistance(jsonb,text,numeric) from public, anon, authenticated;
