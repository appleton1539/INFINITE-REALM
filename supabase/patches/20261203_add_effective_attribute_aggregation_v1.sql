-- Unified effective-attribute aggregation v1, 2026-12-03.
-- Base attributes remain immutable; active buff/debuff modifiers are additive.
-- Attribute check rolls are the first consumer. Other combat resolvers are not yet wired.

create or replace function private.ir_get_effective_character_attribute(p_character_id uuid, p_attribute text)
returns numeric
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_data jsonb;
  v_base numeric;
  v_modifier numeric := 0;
  v_value jsonb;
begin
  if p_character_id is null or p_attribute not in ('STR','DEX','CON','INT','WIS','CHA','WIL','LUK') then
    raise exception '角色或屬性參數不合法。';
  end if;

  select c.character_data into v_data
  from public.characters c
  where c.id = p_character_id and c.status = 'active';

  if not found then raise exception '角色不存在或未處於有效狀態。'; end if;

  v_value := v_data #> array['attributes',p_attribute];
  if v_value is null then raise exception '角色缺少 % 基礎屬性。', p_attribute; end if;

  if jsonb_typeof(v_value) = 'object' then
    if coalesce(v_value->>'value','') !~ '^-?[0-9]+([.][0-9]+)?$' then
      raise exception '角色 % 基礎屬性格式錯誤。', p_attribute;
    end if;
    v_base := (v_value->>'value')::numeric;
  else
    if v_value #>> '{}' !~ '^-?[0-9]+([.][0-9]+)?$' then
      raise exception '角色 % 基礎屬性格式錯誤。', p_attribute;
    end if;
    v_base := (v_value #>> '{}')::numeric;
  end if;

  if exists (
    select 1
    from public.character_effects e
    cross join lateral jsonb_each(coalesce(e.metadata->'attribute_modifiers','{}'::jsonb)) entry
    where e.character_id = p_character_id
      and e.status = 'active'
      and e.effect_type in ('buff','debuff')
      and entry.key = p_attribute
      and (jsonb_typeof(entry.value) <> 'number'
           or abs((entry.value #>> '{}')::numeric) > 100)
  ) then
    raise exception '角色 % 存在超出範圍或格式錯誤的屬性效果，拒絕使用不完整數值。', p_attribute;
  end if;

  select coalesce(sum((entry.value #>> '{}')::numeric),0)
  into v_modifier
  from public.character_effects e
  cross join lateral jsonb_each(coalesce(e.metadata->'attribute_modifiers','{}'::jsonb)) entry
  where e.character_id = p_character_id
    and e.status = 'active'
    and e.effect_type in ('buff','debuff')
    and entry.key = p_attribute;

  return v_base + coalesce(v_modifier,0);
end;
$function$;

revoke all on function private.ir_get_effective_character_attribute(uuid,text) from public, anon, authenticated;

create or replace function private.ir_resolve_instance_attribute_check(
  p_instance_id uuid,
  p_character_id uuid,
  p_attribute text,
  p_dc integer,
  p_skill_bonus integer default 0,
  p_situational_modifier integer default 0,
  p_roll_type text default 'player_check'
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid := auth.uid();
  v_instance public.instances%rowtype;
  v_character public.characters%rowtype;
  v_member public.instance_members%rowtype;
  v_attr_value integer;
  v_attr_mod integer;
  v_total_modifier integer;
  v_expression text;
  v_roll jsonb;
  v_runtime jsonb;
  v_die integer;
  v_total integer;
  v_dice_id uuid;
  v_check_id uuid;
  v_is_gm boolean := false;
begin
  if v_uid is null then raise exception '請先登入才能進行屬性檢定。'; end if;
  if p_instance_id is null or p_character_id is null then raise exception '缺少副本或角色。'; end if;
  if p_attribute not in ('STR','DEX','CON','INT','WIS','CHA','WIL') then raise exception '不支援的檢定屬性。'; end if;
  if p_dc is null or p_dc < 1 or p_dc > 300 then raise exception 'DC 必須介於 1 至 300。'; end if;
  if coalesce(p_skill_bonus,0) <> 0 then raise exception '一般屬性檢定不使用技能熟練度加值；此參數必須為 0。'; end if;
  if coalesce(p_situational_modifier,0) not between -100 and 100 then raise exception '情境修正值必須介於 -100 至 100。'; end if;
  if p_roll_type not in ('player_check','gm_check') then raise exception '不支援的檢定類型。'; end if;

  select * into v_instance from public.instances where id=p_instance_id and status='active';
  if not found then raise exception '只有進行中的副本可以進行正式檢定。'; end if;
  v_is_gm := v_instance.gm_id=v_uid or private.ir_is_admin();

  select * into v_member from public.instance_members
  where instance_id=p_instance_id and character_id=p_character_id and status='approved'
  limit 1;
  if not found then raise exception '指定角色不是此副本已核准的參與角色。'; end if;

  if p_roll_type='gm_check' then
    if not v_is_gm then raise exception 'GM 正式檢定僅限該副本 GM 或管理員。'; end if;
  else
    if v_member.user_id<>v_uid then raise exception '玩家只能替自己在此副本登記的角色進行檢定。'; end if;
    if v_is_gm and v_member.user_id<>v_uid then raise exception 'GM 若要替其他角色執行檢定，請使用 GM 正式檢定。'; end if;
    if coalesce(p_skill_bonus,0)<>0 or coalesce(p_situational_modifier,0)<>0 then
      raise exception '玩家檢定不可自行指定技能或情境修正；請等待可信技能規格與場景修正系統。';
    end if;
  end if;

  select * into v_character from public.characters
  where id=p_character_id and status='active';
  if not found then raise exception '角色不存在或未處於有效狀態。'; end if;
  if v_character.owner_id<>v_member.user_id then raise exception '角色所有權驗證失敗。'; end if;

  v_attr_value := round(private.ir_get_effective_character_attribute(p_character_id,p_attribute))::integer;
  v_attr_mod := floor((v_attr_value-10)::numeric/2)::integer;
  v_total_modifier := v_attr_mod + coalesce(p_skill_bonus,0) + coalesce(p_situational_modifier,0);

  if v_total_modifier>=0 then v_expression:='1d20+'||v_total_modifier::text;
  else v_expression:='1d20-'||abs(v_total_modifier)::text; end if;

  v_roll:=private.ir_roll_instance_expression(
    p_instance_id,v_expression,p_character_id,
    case when p_roll_type='gm_check' then 'gm_check' else 'public' end
  );
  v_runtime:=v_roll->'runtime';
  v_die:=((v_runtime->'rolls'->0->'rolls'->>0)::integer);
  v_total:=(v_runtime->>'result')::integer;
  v_dice_id:=(v_roll->>'id')::uuid;

  insert into public.instance_check_rolls(
    instance_id,dice_roll_id,user_id,character_id,roll_type,attribute,
    attribute_value,attribute_modifier,skill_bonus,situational_modifier,
    dc,die_result,total,outcome
  ) values (
    p_instance_id,v_dice_id,v_uid,p_character_id,p_roll_type,p_attribute,
    v_attr_value,v_attr_mod,coalesce(p_skill_bonus,0),coalesce(p_situational_modifier,0),
    p_dc,v_die,v_total,case when v_total>=p_dc then 'success' else 'failure' end
  ) returning id into v_check_id;

  return jsonb_build_object(
    'id',v_check_id,'dice_roll_id',v_dice_id,'instance_id',p_instance_id,
    'character_id',p_character_id,'roll_type',p_roll_type,'attribute',p_attribute,
    'attribute_value',v_attr_value,'attribute_modifier',v_attr_mod,
    'skill_bonus',coalesce(p_skill_bonus,0),'situational_modifier',coalesce(p_situational_modifier,0),
    'dc',p_dc,'die_result',v_die,'total',v_total,
    'outcome',case when v_total>=p_dc then 'success' else 'failure' end,
    'runtime',v_runtime,'expression',v_expression,'created_at',now()
  );
end;
$function$;
