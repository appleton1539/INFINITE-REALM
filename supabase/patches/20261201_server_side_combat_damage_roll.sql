-- 2026-12-01: Move combat damage dice generation to PostgreSQL CSPRNG.
-- The old raw-damage RPC is revoked from client roles. GM callers now submit
-- only a dice expression and modifiers; the server generates every die face.

create or replace function private.ir_secure_die(p_sides integer)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  b bytea;
  n bigint;
  v_limit bigint;
begin
  if p_sides is null or p_sides < 2 or p_sides > 1000 then
    raise exception '骰面數必須介於 2 至 1000。';
  end if;
  v_limit := (4294967296::bigint / p_sides::bigint) * p_sides::bigint;
  loop
    b := extensions.gen_random_bytes(4);
    n := get_byte(b,0)::bigint * 16777216
       + get_byte(b,1)::bigint * 65536
       + get_byte(b,2)::bigint * 256
       + get_byte(b,3)::bigint;
    exit when n < v_limit;
  end loop;
  return (n % p_sides)::integer + 1;
end;
$$;

revoke all on function private.ir_secure_die(integer) from public, anon, authenticated;

create or replace function private.resolve_combat_damage_roll(
  p_log_id uuid,
  p_dice_expression text,
  p_flat_damage integer default 0,
  p_armor_reduction numeric default 0,
  p_damage_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_role text;
  v_log public.combat_action_logs%rowtype;
  v_enc public.combat_encounters%rowtype;
  v_match text[];
  v_count integer;
  v_sides integer;
  v_rolls integer[] := array[]::integer[];
  v_roll integer;
  v_total integer := 0;
  v_raw numeric;
  v_detail text;
  v_result jsonb;
  i integer;
begin
  if v_user is null then raise exception '請先登入。'; end if;
  select role::text into v_role from public.profiles where id=v_user;
  if p_flat_damage is null or p_flat_damage < -100000 or p_flat_damage > 100000 then
    raise exception '固定傷害加值必須介於 -100000 至 100000。';
  end if;
  if p_armor_reduction is null or p_armor_reduction < 0 or p_armor_reduction > 100000 then
    raise exception '額外護甲減傷必須介於 0 至 100000。';
  end if;
  if p_dice_expression is null or length(p_dice_expression) > 20 then
    raise exception '傷害骰格式不合法。';
  end if;
  v_match := regexp_match(upper(btrim(p_dice_expression)), '^(100|[1-9][0-9]?)D(1000|[1-9][0-9]{0,2}));
  if v_match is null then raise exception '傷害骰請使用 1D6、2D8 格式。'; end if;
  v_count := v_match[1]::integer;
  v_sides := v_match[2]::integer;
  if v_count < 1 or v_count > 100 or v_sides < 2 or v_sides > 1000 then
    raise exception '傷害骰數量需為 1–100 顆，每顆骰面需為 2–1000。';
  end if;

  select * into v_log from public.combat_action_logs where id=p_log_id for update;
  if not found or v_log.action_type <> 'attack' or v_log.result <> 'hit' then
    raise exception '只有尚未結算傷害的命中攻擊可以結算。';
  end if;
  select * into v_enc from public.combat_encounters where id=v_log.encounter_id for update;
  if not found or not (v_enc.gm_id=v_user or v_role in ('admin','super_admin')) then
    raise exception '只有此場戰鬥的 GM 或管理員可以結算傷害。';
  end if;
  if coalesce(v_log.roll_data,'{}'::jsonb) ? 'damage_resolution' then
    raise exception '此攻擊已經結算過傷害，不可重複扣除 HP。';
  end if;

  for i in 1..v_count loop
    v_roll := private.ir_secure_die(v_sides);
    v_rolls := array_append(v_rolls, v_roll);
    v_total := v_total + v_roll;
  end loop;
  v_raw := greatest(0, v_total + p_flat_damage);
  v_detail := upper(btrim(p_dice_expression)) || ' [' ||
    array_to_string(v_rolls, ', ') || '] = ' || v_total ||
    '；固定加值 ' || p_flat_damage || '；' ||
    coalesce(nullif(left(btrim(coalesce(p_damage_note,'')),180),''),'一般物理傷害');

  v_result := private.resolve_combat_damage(p_log_id, v_raw, p_armor_reduction, v_detail);

  update public.combat_action_logs
  set roll_data = coalesce(roll_data,'{}'::jsonb) || jsonb_build_object(
    'server_damage_roll', jsonb_build_object(
      'dice_expression', upper(btrim(p_dice_expression)),
      'dice', to_jsonb(v_rolls),
      'dice_total', v_total,
      'flat_damage', p_flat_damage,
      'raw_damage', v_raw,
      'rolled_by_server', true,
      'rolled_at', now()
    )
  )
  where id=p_log_id;

  return v_result || jsonb_build_object(
    'dice_expression', upper(btrim(p_dice_expression)),
    'dice', to_jsonb(v_rolls),
    'dice_total', v_total,
    'flat_damage', p_flat_damage,
    'raw_damage', v_raw,
    'rolled_by_server', true
  );
end;
$$;

revoke all on function private.resolve_combat_damage_roll(uuid,text,integer,numeric,text) from public, anon, authenticated;
grant execute on function private.resolve_combat_damage_roll(uuid,text,integer,numeric,text) to authenticated;

create or replace function public.resolve_combat_damage_roll(
  p_log_id uuid,
  p_dice_expression text,
  p_flat_damage integer default 0,
  p_armor_reduction numeric default 0,
  p_damage_note text default null
)
returns jsonb
language sql
security invoker
set search_path = ''
as $$
  select private.resolve_combat_damage_roll(p_log_id,p_dice_expression,p_flat_damage,p_armor_reduction,p_damage_note);
$$;

revoke all on function public.resolve_combat_damage_roll(uuid,text,integer,numeric,text) from public, anon;
grant execute on function public.resolve_combat_damage_roll(uuid,text,integer,numeric,text) to authenticated;

-- Prevent clients from supplying arbitrary raw damage to the old endpoint.
revoke all on function public.resolve_combat_damage(uuid,numeric,numeric,text) from public, anon, authenticated;
);
  if v_match is null then raise exception '傷害骰請使用 1D6、2D8 格式。'; end if;
  v_count := v_match[1]::integer;
  v_sides := v_match[2]::integer;
  if v_count < 1 or v_count > 100 or v_sides < 2 or v_sides > 1000 then
    raise exception '傷害骰數量需為 1–100 顆，每顆骰面需為 2–1000。';
  end if;

  select * into v_log from public.combat_action_logs where id=p_log_id for update;
  if not found or v_log.action_type <> 'attack' or v_log.result <> 'hit' then
    raise exception '只有尚未結算傷害的命中攻擊可以結算。';
  end if;
  select * into v_enc from public.combat_encounters where id=v_log.encounter_id for update;
  if not found or not (v_enc.gm_id=v_user or v_role in ('admin','super_admin')) then
    raise exception '只有此場戰鬥的 GM 或管理員可以結算傷害。';
  end if;
  if coalesce(v_log.roll_data,'{}'::jsonb) ? 'damage_resolution' then
    raise exception '此攻擊已經結算過傷害，不可重複扣除 HP。';
  end if;

  for i in 1..v_count loop
    v_roll := private.ir_secure_die(v_sides);
    v_rolls := array_append(v_rolls, v_roll);
    v_total := v_total + v_roll;
  end loop;
  v_raw := greatest(0, v_total + p_flat_damage);
  v_detail := upper(btrim(p_dice_expression)) || ' [' ||
    array_to_string(v_rolls, ', ') || '] = ' || v_total ||
    '；固定加值 ' || p_flat_damage || '；' ||
    coalesce(nullif(left(btrim(coalesce(p_damage_note,'')),180),''),'一般物理傷害');

  v_result := private.resolve_combat_damage(p_log_id, v_raw, p_armor_reduction, v_detail);

  update public.combat_action_logs
  set roll_data = coalesce(roll_data,'{}'::jsonb) || jsonb_build_object(
    'server_damage_roll', jsonb_build_object(
      'dice_expression', upper(btrim(p_dice_expression)),
      'dice', to_jsonb(v_rolls),
      'dice_total', v_total,
      'flat_damage', p_flat_damage,
      'raw_damage', v_raw,
      'rolled_by_server', true,
      'rolled_at', now()
    )
  )
  where id=p_log_id;

  return v_result || jsonb_build_object(
    'dice_expression', upper(btrim(p_dice_expression)),
    'dice', to_jsonb(v_rolls),
    'dice_total', v_total,
    'flat_damage', p_flat_damage,
    'raw_damage', v_raw,
    'rolled_by_server', true
  );
end;
$$;

revoke all on function private.resolve_combat_damage_roll(uuid,text,integer,numeric,text) from public, anon, authenticated;
grant execute on function private.resolve_combat_damage_roll(uuid,text,integer,numeric,text) to authenticated;

create or replace function public.resolve_combat_damage_roll(
  p_log_id uuid,
  p_dice_expression text,
  p_flat_damage integer default 0,
  p_armor_reduction numeric default 0,
  p_damage_note text default null
)
returns jsonb
language sql
security invoker
set search_path = ''
as $$
  select private.resolve_combat_damage_roll(p_log_id,p_dice_expression,p_flat_damage,p_armor_reduction,p_damage_note);
$$;

revoke all on function public.resolve_combat_damage_roll(uuid,text,integer,numeric,text) from public, anon;
grant execute on function public.resolve_combat_damage_roll(uuid,text,integer,numeric,text) to authenticated;

-- Prevent clients from supplying arbitrary raw damage to the old endpoint.
revoke all on function public.resolve_combat_damage(uuid,numeric,numeric,text) from public, anon, authenticated;
