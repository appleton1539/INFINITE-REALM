-- INFINITE REALM: B-policy whole-expression Luck transaction output
-- Applied to Supabase project rblbxkupztphkehhzojr on 2026-12-02.
-- The adjustment updates the expression total atomically with the character
-- reserve and audit log. It reports zero-crossing but does not invent an event.

CREATE OR REPLACE FUNCTION private.ir_adjust_instance_dice_with_luck(p_dice_roll_id uuid, p_adjustment integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_uid uuid := auth.uid();
  v_roll public.instance_dice_rolls%rowtype;
  v_instance public.instances%rowtype;
  v_character public.characters%rowtype;
  v_character_id uuid;
  v_sides integer;
  v_term text[];
  v_cost bigint;
  v_before integer;
  v_after integer;
  v_is_gm boolean := false;
  v_total bigint;
  v_dice_terms integer := 0;
begin
  if v_uid is null then raise exception '請先登入。'; end if;
  if p_dice_roll_id is null or p_adjustment is null or p_adjustment=0 then
    raise exception '請提供有效的擲骰紀錄與非零調整值。';
  end if;
  if abs(p_adjustment::bigint)>100000 then raise exception '單次運氣調整不得超過 100000 點。'; end if;

  select * into v_roll from public.instance_dice_rolls
  where id=p_dice_roll_id for update;
  if not found then raise exception '找不到擲骰紀錄。'; end if;
  if v_roll.luck_adjusted_at is not null then raise exception '此擲骰已使用過運氣調整，每次檢定只能調整一次。'; end if;

  select * into v_instance from public.instances where id=v_roll.instance_id and status='active';
  if not found then raise exception '只有進行中的副本可以使用運氣調整。'; end if;
  v_is_gm := v_instance.gm_id=v_uid or private.ir_is_admin();

  if v_roll.roll_type='gm_check' then
    if not v_is_gm then raise exception 'GM 正式判定的運氣調整僅限 GM 或管理員。'; end if;
  else
    if v_roll.user_id<>v_uid then raise exception '只能調整自己擲出的骰子。'; end if;
  end if;

  select character_id into v_character_id
  from public.instance_check_rolls
  where dice_roll_id=p_dice_roll_id
  limit 1;
  if v_character_id is null then v_character_id:=v_roll.character_id; end if;
  if v_character_id is null then raise exception '此擲骰沒有綁定角色，無法使用角色運氣儲備。'; end if;

  select * into v_character from public.characters
  where id=v_character_id and status='active' for update;
  if not found then raise exception '角色不存在或目前不可使用運氣。'; end if;
  if not v_is_gm and v_character.owner_id<>v_uid then
    raise exception '只能使用自己角色的運氣儲備。';
  end if;

  -- Mixed dice use the lowest die type (minimum side count) as the multiplier for the entire result adjustment.
  if v_roll.normalized_expression is null
     or v_roll.normalized_expression !~ '^[+-]?([0-9]*d[0-9]+|[0-9]+)([+-]([0-9]*d[0-9]+|[0-9]+))*$' then
    raise exception '擲骰式格式無效，無法計算運氣消耗。';
  end if;

  for v_term in
    select regexp_matches(v_roll.normalized_expression, '([+-]?)([0-9]*d[0-9]+)', 'g')
  loop
    v_dice_terms:=v_dice_terms+1;
    v_sides:=split_part(v_term[2],'d',2)::integer;
    if v_sides not in (4,6,8,10,12,20,100) then
      raise exception '運氣調整僅支援 D4、D6、D8、D10、D12、D20、D100；此骰組含有不支援的骰種。';
    end if;
    if v_dice_terms=1 then
      -- Initialize with the first die type.
      null;
    end if;
    -- Keep the smallest die type across all dice terms.
    if v_dice_terms=1 then
      v_cost:=v_sides;
    else
      v_cost:=least(v_cost,v_sides);
    end if;
  end loop;

  if v_dice_terms=0 then raise exception '擲骰式必須至少包含一組支援的骰子。'; end if;
  v_sides:=v_cost::integer;

  v_cost := case
    when v_sides=4 then abs(p_adjustment::bigint)*3
    when v_sides in (6,8,10) then abs(p_adjustment::bigint)*2
    when v_sides in (12,20) then abs(p_adjustment::bigint)
    when v_sides=100 then ceil(abs(p_adjustment::numeric)/5)::bigint
  end;

  if v_cost > 2147483647 then raise exception '運氣消耗超出可處理範圍。'; end if;

  v_before:=v_character.luck_reserve;
  if v_before::bigint-v_cost < -2147483648 then raise exception '運氣儲備將超出資料範圍。'; end if;
  v_after:=v_before-v_cost::integer;

  v_total:=v_roll.total::bigint+p_adjustment::bigint;

  update public.characters set luck_reserve=v_after, updated_at=now()
  where id=v_character_id;

  update public.instance_dice_rolls
  set total=v_total,
      luck_adjustment=p_adjustment,
      luck_cost=v_cost::integer,
      luck_adjusted_at=now()
  where id=p_dice_roll_id;

  update public.instance_check_rolls
  set total=v_total::integer,
      outcome=case when v_total>=dc then 'success' else 'failure' end
  where dice_roll_id=p_dice_roll_id;

  insert into public.character_luck_logs(
    character_id,instance_id,dice_roll_id,user_id,adjustment,cost,
    reserve_before,reserve_after,die_sides
  ) values (
    v_character_id,v_roll.instance_id,p_dice_roll_id,v_uid,p_adjustment,v_cost::integer,
    v_before,v_after,v_sides
  );

  return jsonb_build_object(
    'dice_roll_id',p_dice_roll_id,
    'character_id',v_character_id,
    'die_sides',v_sides,
    'cost_basis','lowest_die_type_across_expression',
    'adjustment',p_adjustment,
    'crosses_zero',(v_before>0 and v_after<=0),
    'is_negative_after',(v_after<0),
    'cost',v_cost,
    'reserve_before',v_before,
    'reserve_after',v_after,
    'total_before',v_roll.total,
    'total_after',v_total,
    'luck_adjusted_at',now()
  );
end;
$function$;
