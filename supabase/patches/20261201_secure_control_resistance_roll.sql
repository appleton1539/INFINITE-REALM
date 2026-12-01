-- Server-authoritative control resistance.
-- Keep the legacy p_d20_roll argument for API compatibility, but never trust it.

create or replace function private.resist_character_control(
  p_effect_id uuid,
  p_round_number integer,
  p_d20_roll integer
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_role text;
  v_effect public.character_effects%rowtype;
  v_data jsonb;
  v_attrs jsonb;
  v_attr numeric;
  v_mod integer;
  v_skill integer;
  v_bonus integer;
  v_dc integer;
  v_roll integer;
  v_total integer;
  v_success boolean;
  v_remaining integer;
  v_history jsonb;
begin
  if v_user is null then raise exception '請先登入。'; end if;
  select role::text into v_role from public.profiles where id=v_user;
  if coalesce(v_role,'') not in ('gm','admin','super_admin') then
    raise exception '只有 GM 或管理員可以執行控制抵抗判定。';
  end if;
  if p_round_number is null or p_round_number<1 then
    raise exception '回合編號不合法。';
  end if;

  select * into v_effect
  from public.character_effects
  where id=p_effect_id
  for update;
  if not found or v_effect.status<>'active' or v_effect.effect_type<>'control' then
    raise exception '控制狀態不存在或已結束。';
  end if;
  if p_round_number<=v_effect.last_tick_round then
    raise exception '此控制狀態在該回合已判定，不能重複擲骰。';
  end if;

  v_dc := (v_effect.metadata->>'resistance_dc')::integer;
  v_skill := coalesce((v_effect.metadata->>'resistance_skill_bonus')::integer,0);
  v_bonus := coalesce((v_effect.metadata->>'resistance_modifier')::integer,0);
  select character_data into v_data
  from public.characters
  where id=v_effect.character_id
  for update;
  if not found then raise exception '找不到目標角色。'; end if;

  v_attrs := v_data->'attributes';
  if jsonb_typeof(v_attrs->(v_effect.metadata->>'resistance_attribute'))='object' then
    v_attr := (v_attrs->(v_effect.metadata->>'resistance_attribute')->>'value')::numeric;
  else
    v_attr := (v_attrs->>(v_effect.metadata->>'resistance_attribute'))::numeric;
  end if;
  if v_attr is null then raise exception '目標角色缺少抵抗屬性。'; end if;

  -- Ignore p_d20_roll. The server is the sole authority for resistance dice.
  v_roll := private.ir_secure_d20();
  v_mod := floor((v_attr-10)/2)::integer;
  v_total := v_roll+v_mod+v_skill+v_bonus;
  v_success := v_total>=v_dc;

  v_history := coalesce(v_effect.metadata->'resistance_history','[]'::jsonb)
    || jsonb_build_array(jsonb_build_object(
      'round',p_round_number,'d20',v_roll,'attribute_value',v_attr,
      'attribute_modifier',v_mod,'skill_bonus',v_skill,
      'situational_modifier',v_bonus,'total',v_total,'dc',v_dc,
      'success',v_success
    ));

  v_remaining := greatest(0,v_effect.remaining_rounds-1);
  update public.character_effects
  set metadata=metadata||jsonb_build_object(
        'resistance_history',v_history,
        'last_resistance_check',jsonb_build_object(
          'round',p_round_number,'d20',v_roll,'total',v_total,
          'dc',v_dc,'success',v_success
        )
      ),
      last_tick_round=p_round_number,
      remaining_rounds=v_remaining,
      status=case when v_success then 'cancelled'
                  when v_remaining=0 then 'expired'
                  else 'active' end,
      updated_at=now(),
      last_tick_at=now()
  where id=p_effect_id;

  return jsonb_build_object(
    'success',true,'resisted',v_success,'d20',v_roll,
    'attribute_value',v_attr,'attribute_modifier',v_mod,
    'skill_bonus',v_skill,'situational_modifier',v_bonus,
    'total',v_total,'dc',v_dc,'remaining_rounds',v_remaining,
    'status',case when v_success then 'cancelled'
                  when v_remaining=0 then 'expired'
                  else 'active' end
  );
end;
$$;
