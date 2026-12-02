-- INFINITE REALM: whole-expression Luck adjustment preview
-- Applied to Supabase project rblbxkupztphkehhzojr on 2026-12-02.
-- B policy: adjust the final expression total; mixed dice cost uses the
-- lowest die type present, preserving the existing Luck multiplier schedule.

CREATE OR REPLACE FUNCTION private.ir_preview_luck_adjustment(p_expression_runtime jsonb, p_luck_reserve integer, p_adjustment integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO ''
AS $function$
declare
  v_dice jsonb;
  v_item jsonb;
  v_sides integer;
  v_lowest_sides integer := null;
  v_cost bigint;
  v_after bigint;
  v_before_total numeric;
  v_after_total numeric;
begin
  if p_expression_runtime is null or jsonb_typeof(p_expression_runtime) <> 'object'
     or coalesce((p_expression_runtime->>'result') ~ '^-?[0-9]+([.][0-9]+)?$',false) is not true
     or jsonb_typeof(p_expression_runtime->'rolls') is distinct from 'array' then
    raise exception '公式 Runtime 結果格式無效。';
  end if;
  if p_luck_reserve is null or p_adjustment is null or p_adjustment=0 then
    raise exception '請提供運氣儲備及非零調整值。';
  end if;
  if abs(p_adjustment::bigint)>100000 then
    raise exception '單次運氣調整不得超過 100000 點。';
  end if;

  v_dice:=p_expression_runtime->'rolls';
  for v_item in select value from jsonb_array_elements(v_dice)
  loop
    if coalesce(v_item->>'dice','') !~ '^[0-9]+d(4|6|8|10|12|20|100)$' then
      raise exception '公式含有不支援 Luck 的骰種。';
    end if;
    v_sides:=split_part(v_item->>'dice','d',2)::integer;
    if v_lowest_sides is null then v_lowest_sides:=v_sides;
    else v_lowest_sides:=least(v_lowest_sides,v_sides); end if;
  end loop;
  if v_lowest_sides is null then
    raise exception '純數值或純屬性公式沒有骰子，不能使用骰值 Luck 調整。';
  end if;

  v_cost:=case
    when v_lowest_sides=4 then abs(p_adjustment::bigint)*3
    when v_lowest_sides in (6,8,10) then abs(p_adjustment::bigint)*2
    when v_lowest_sides in (12,20) then abs(p_adjustment::bigint)
    when v_lowest_sides=100 then ceil(abs(p_adjustment::numeric)/5)::bigint
    else null
  end;
  if v_cost is null or v_cost>2147483647 then
    raise exception '運氣消耗超出可處理範圍。';
  end if;
  v_after:=p_luck_reserve::bigint-v_cost;
  if v_after < -2147483648 or v_after > 2147483647 then
    raise exception '運氣儲備超出資料範圍。';
  end if;

  v_before_total:=(p_expression_runtime->>'result')::numeric;
  v_after_total:=v_before_total+p_adjustment;

  return jsonb_build_object(
    'policy','whole_expression_adjustment',
    'adjustment',p_adjustment,
    'total_before',v_before_total,
    'total_after',v_after_total,
    'cost_basis','lowest_die_type_across_expression',
    'lowest_die_sides',v_lowest_sides,
    'cost',v_cost,
    'reserve_before',p_luck_reserve,
    'reserve_after',v_after,
    'crosses_zero',(p_luck_reserve>0 and v_after<=0),
    'is_negative_after',(v_after<0),
    'note','Preview only: no character reserve, dice record, or luck log was updated.'
  );
end;
$function$;
revoke all on function private.ir_preview_luck_adjustment(jsonb,integer,integer) from public, anon, authenticated;
