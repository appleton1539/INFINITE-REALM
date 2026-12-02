-- INFINITE REALM: attribute checks use the expression Runtime v1.1
-- Applied to Supabase project rblbxkupztphkehhzojr on 2026-12-02.
-- The existing public wrapper remains SECURITY INVOKER and authenticated-only.
-- Attribute allowlist intentionally matches instance_check_rolls CHECK constraint.

CREATE OR REPLACE FUNCTION private.ir_resolve_instance_attribute_check(p_instance_id uuid, p_character_id uuid, p_attribute text, p_dc integer, p_skill_bonus integer DEFAULT 0, p_situational_modifier integer DEFAULT 0, p_roll_type text DEFAULT 'player_check'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_uid uuid := auth.uid();
  v_instance public.instances%rowtype;
  v_character public.characters%rowtype;
  v_member public.instance_members%rowtype;
  v_attr jsonb;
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
  if coalesce(p_skill_bonus,0) not between -100 and 100
     or coalesce(p_situational_modifier,0) not between -100 and 100 then
    raise exception '技能與情境修正值必須介於 -100 至 100。';
  end if;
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
  end if;

  select * into v_character from public.characters
  where id=p_character_id and status='active';
  if not found then raise exception '角色不存在或未處於有效狀態。'; end if;
  if v_character.owner_id<>v_member.user_id then raise exception '角色所有權驗證失敗。'; end if;

  v_attr := v_character.character_data->'attributes'->p_attribute;
  if v_attr is null then raise exception '角色缺少 % 屬性資料。',p_attribute; end if;
  if jsonb_typeof(v_attr)='object' then
    if coalesce(v_attr->>'value','') !~ '^-?[0-9]+$' then raise exception '角色屬性資料格式錯誤。'; end if;
    v_attr_value := (v_attr->>'value')::integer;
  else
    if v_attr #>> '{}' !~ '^-?[0-9]+$' then raise exception '角色屬性資料格式錯誤。'; end if;
    v_attr_value := (v_attr #>> '{}')::integer;
  end if;
  v_attr_mod := floor((v_attr_value-10)::numeric/2)::integer;
  v_total_modifier:=v_attr_mod+coalesce(p_skill_bonus,0)+coalesce(p_situational_modifier,0);

  if v_total_modifier>=0 then
    v_expression:='1d20+'||v_total_modifier::text;
  else
    v_expression:='1d20-'||abs(v_total_modifier)::text;
  end if;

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
    'runtime',v_runtime,'expression',v_expression,
    'created_at',now()
  );
end;
$function$;

CREATE OR REPLACE FUNCTION public.resolve_instance_attribute_check(p_instance_id uuid, p_character_id uuid, p_attribute text, p_dc integer, p_skill_bonus integer DEFAULT 0, p_situational_modifier integer DEFAULT 0, p_roll_type text DEFAULT 'player_check'::text)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$
  select private.ir_resolve_instance_attribute_check(
    p_instance_id,p_character_id,p_attribute,p_dc,p_skill_bonus,p_situational_modifier,p_roll_type
  );
$function$;
