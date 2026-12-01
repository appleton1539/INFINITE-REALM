create or replace function private.ir_snapshot_attack_weapon()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_weapons jsonb := '[]'::jsonb;
begin
  if new.action_type <> 'attack' or new.actor_character_id is null then
    return new;
  end if;

  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'inventory_item_id', ci.id,
        'item_id', i.id,
        'item_name', i.name,
        'weapon_category', i.weapon_category,
        'damage_dice', i.damage_dice,
        'attack_bonus', i.attack_bonus,
        'slot', ce.slot,
        'captured_at', now()
      )
      order by ce.slot, ci.id
    ),
    '[]'::jsonb
  )
  into v_weapons
  from public.character_equipment ce
  join public.character_inventory ci
    on ci.id = ce.inventory_item_id
   and ci.character_id = ce.character_id
   and ci.status = 'active'
  join public.items i
    on i.id = ci.item_id
   and i.status = 'published'
   and i.weapon_category is not null
  where ce.character_id = new.actor_character_id;

  new.roll_data := coalesce(new.roll_data, '{}'::jsonb)
    || jsonb_build_object('weapon_snapshot', v_weapons);
  return new;
end;
$$;

drop trigger if exists ir_snapshot_attack_weapon on public.combat_action_logs;
create trigger ir_snapshot_attack_weapon
before insert on public.combat_action_logs
for each row execute function private.ir_snapshot_attack_weapon();

revoke all on function private.ir_snapshot_attack_weapon() from public, anon, authenticated;

create or replace function private.resolve_combat_weapon_damage(
  p_log_id uuid,
  p_inventory_item_id uuid,
  p_armor_reduction numeric default 0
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
  v_weapon jsonb;
  v_dice text;
  v_match text[];
  v_count integer;
  v_sides integer;
  v_rolls integer[] := array[]::integer[];
  v_roll integer;
  v_total integer := 0;
  v_raw numeric;
  v_result jsonb;
  i integer;
begin
  if v_user is null then raise exception '請先登入。'; end if;
  select role::text into v_role from public.profiles where id=v_user;

  if p_inventory_item_id is null then raise exception '必須指定本次攻擊使用的武器。'; end if;
  if p_armor_reduction is null or p_armor_reduction < 0 or p_armor_reduction > 100000 then
    raise exception '額外護甲減傷必須介於 0 至 100000。';
  end if;

  select * into v_log from public.combat_action_logs where id=p_log_id for update;
  if not found or v_log.action_type <> 'attack' or v_log.result <> 'hit' then
    raise exception '只有尚未結算傷害的命中攻擊可以使用武器傷害結算。';
  end if;

  select * into v_enc from public.combat_encounters where id=v_log.encounter_id for update;
  if not found or v_enc.status <> 'active'
     or not (v_enc.gm_id=v_user or v_role in ('admin','super_admin')) then
    raise exception '只有此場進行中戰鬥的 GM 或管理員可以結算武器傷害。';
  end if;

  if coalesce(v_log.roll_data,'{}'::jsonb) ? 'damage_resolution' then
    raise exception '此攻擊已經結算過傷害，不可重複扣除 HP。';
  end if;

  select x.value into v_weapon
  from jsonb_array_elements(coalesce(v_log.roll_data->'weapon_snapshot','[]'::jsonb)) x(value)
  where x.value->>'inventory_item_id'=p_inventory_item_id::text
  limit 1;

  if v_weapon is null then
    raise exception '指定武器並未裝備於攻擊發生時，或攻擊紀錄缺少武器快照。';
  end if;

  v_dice := upper(btrim(coalesce(v_weapon->>'damage_dice','')));
  v_match := regexp_match(v_dice,'^(100|[1-9][0-9]?)D(1000|[1-9][0-9]{0,2})$');
  if v_match is null then raise exception '該武器傷害骰資料格式不合法，請由 GM 修正物品資料。'; end if;

  v_count := v_match[1]::integer;
  v_sides := v_match[2]::integer;
  if v_count < 1 or v_count > 100 or v_sides < 2 or v_sides > 1000 then
    raise exception '武器傷害骰超出支援範圍。';
  end if;

  for i in 1..v_count loop
    v_roll := private.ir_secure_die(v_sides);
    v_rolls := array_append(v_rolls,v_roll);
    v_total := v_total + v_roll;
  end loop;

  v_raw := greatest(0,v_total);
  v_result := private.resolve_combat_damage(
    p_log_id,v_raw,p_armor_reduction,
    '武器：'||coalesce(v_weapon->>'item_name','未命名武器')||
    '（'||coalesce(v_weapon->>'item_id','')||'）；骰式 '||v_dice||
    ' ['||array_to_string(v_rolls,', ')||'] = '||v_total
  );

  update public.combat_action_logs
  set roll_data=coalesce(roll_data,'{}'::jsonb)||jsonb_build_object(
    'server_weapon_damage',jsonb_build_object(
      'inventory_item_id',p_inventory_item_id,
      'item_id',v_weapon->>'item_id',
      'item_name',v_weapon->>'item_name',
      'weapon_category',v_weapon->>'weapon_category',
      'damage_dice',v_dice,
      'dice',to_jsonb(v_rolls),
      'dice_total',v_total,
      'raw_damage',v_raw,
      'rolled_by_server',true,
      'rolled_at',now()
    )
  )
  where id=p_log_id;

  return v_result||jsonb_build_object(
    'weapon_name',v_weapon->>'item_name',
    'damage_dice',v_dice,
    'dice',to_jsonb(v_rolls),
    'dice_total',v_total,
    'raw_damage',v_raw,
    'rolled_by_server',true
  );
end;
$$;

create or replace function public.resolve_combat_weapon_damage(
  p_log_id uuid,
  p_inventory_item_id uuid,
  p_armor_reduction numeric default 0
)
returns jsonb
language sql
security invoker
set search_path = ''
as $$
  select private.resolve_combat_weapon_damage(p_log_id,p_inventory_item_id,p_armor_reduction);
$$;

revoke all on function private.resolve_combat_weapon_damage(uuid,uuid,numeric) from public,anon,authenticated;
grant execute on function private.resolve_combat_weapon_damage(uuid,uuid,numeric) to authenticated;
revoke all on function public.resolve_combat_weapon_damage(uuid,uuid,numeric) from public,anon;
grant execute on function public.resolve_combat_weapon_damage(uuid,uuid,numeric) to authenticated;
