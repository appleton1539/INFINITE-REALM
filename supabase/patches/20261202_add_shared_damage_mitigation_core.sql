-- Shared damage mitigation core: elemental resistance -> armor.
-- This is a calculation-only helper. It does not consume shields, change HP,
-- create damage events, or perform post-damage control-effect retests.
-- Damage types are intentionally restricted to types present in the current
-- project combat contract; extend only when a corresponding damage type is specified.

create or replace function private.ir_calculate_damage_mitigation(
  p_character_data jsonb,
  p_damage_type text,
  p_raw_damage numeric,
  p_armor_reduction numeric default 0
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_type text;
  v_after_resistance numeric;
  v_resistance jsonb := null;
  v_armor numeric;
  v_post_armor numeric;
begin
  if p_character_data is null or jsonb_typeof(p_character_data) is distinct from 'object' then
    raise exception '角色資料必須是 JSON object。';
  end if;

  v_type := lower(btrim(coalesce(p_damage_type,'')));
  if v_type not in ('physical','non_elemental','fire','ice','lightning') then
    raise exception '不支援的傷害類型：%。', p_damage_type;
  end if;

  if p_raw_damage is null or p_raw_damage < 0 or p_raw_damage > 1000000 then
    raise exception '原始傷害必須介於 0 至 1000000。';
  end if;
  if p_armor_reduction is null or p_armor_reduction < 0 or p_armor_reduction > 1000000 then
    raise exception '護甲減傷必須介於 0 至 1000000。';
  end if;

  if v_type in ('physical','non_elemental') then
    v_after_resistance := p_raw_damage;
  else
    v_resistance := private.ir_calculate_elemental_resistance(
      p_character_data, v_type, p_raw_damage
    );
    v_after_resistance := (v_resistance->>'post_resistance_damage')::numeric;
  end if;

  v_armor := least(v_after_resistance,p_armor_reduction);
  v_post_armor := greatest(0,v_after_resistance-v_armor);

  return jsonb_build_object(
    'damage_type',v_type,
    'raw_damage',p_raw_damage,
    'resistance',v_resistance,
    'post_resistance_damage',v_after_resistance,
    'armor_reduction_requested',p_armor_reduction,
    'armor_reduction_applied',v_armor,
    'post_armor_damage',v_post_armor,
    'pipeline',jsonb_build_array('elemental_resistance','armor')
  );
end;
$function$;

revoke all on function private.ir_calculate_damage_mitigation(jsonb,text,numeric,numeric)
from public, anon, authenticated;
