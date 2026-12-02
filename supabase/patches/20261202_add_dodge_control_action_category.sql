-- Migration patch: add dodge as an independent control-action category.
-- Existing function signatures and execute grants are preserved by CREATE OR REPLACE.
-- This patch intentionally does NOT enable the bind spell/effect executor.

DO $migration$
DECLARE
  v_def text;
BEGIN
  v_def := pg_get_functiondef('private.create_character_effect(uuid,uuid,text,text,numeric,integer,jsonb)'::regprocedure);
  IF position('''dodge''' in v_def)=0 THEN
    v_def := replace(v_def,
      '(''all'',''movement'',''attack'',''spellcasting'',''reactions'')',
      '(''all'',''movement'',''attack'',''spellcasting'',''reactions'',''dodge'')');
    IF position('''dodge''' in v_def)=0 THEN
      RAISE EXCEPTION 'Could not extend create_character_effect action validator';
    END IF;
    EXECUTE v_def;
  END IF;

  v_def := pg_get_functiondef('private.ir_apply_control_effect_trusted(uuid,uuid,uuid,text)'::regprocedure);
  IF position('''dodge''' in v_def)=0 THEN
    v_def := replace(v_def,
      '(''all'',''movement'',''attack'',''spellcasting'',''reactions'')',
      '(''all'',''movement'',''attack'',''spellcasting'',''reactions'',''dodge'')');
    IF position('''dodge''' in v_def)=0 THEN
      RAISE EXCEPTION 'Could not extend trusted control-effect action validator';
    END IF;
    EXECUTE v_def;
  END IF;
END;
$migration$;

CREATE OR REPLACE FUNCTION private.ir_assert_character_action_allowed(p_character_id uuid, p_action_category text)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_blocker record;
BEGIN
  IF p_character_id IS NULL THEN
    RAISE EXCEPTION '缺少角色 ID，無法檢查行動限制。';
  END IF;
  IF p_action_category IS NULL OR p_action_category NOT IN ('movement','attack','spellcasting','reactions','dodge') THEN
    RAISE EXCEPTION '不支援的行動分類：%',coalesce(p_action_category,'(null)');
  END IF;

  SELECT ce.effect_key,ce.effect_name,ce.metadata->'blocked_actions' AS blocked_actions
    INTO v_blocker
  FROM public.character_effects ce
  WHERE ce.character_id=p_character_id
    AND ce.status='active'
    AND ce.effect_type='control'
    AND jsonb_typeof(ce.metadata->'blocked_actions')='array'
    AND (ce.metadata->'blocked_actions') ?| array['all',p_action_category]
  ORDER BY ce.created_at,ce.id
  LIMIT 1;

  IF found THEN
    RAISE EXCEPTION '角色受到控制效果「%」限制，無法執行此行動（%）。',
      coalesce(v_blocker.effect_name,v_blocker.effect_key,'未知控制效果'),
      p_action_category;
  END IF;
END;
$function$;

CREATE OR REPLACE FUNCTION private.resolve_combat_player_defense(
  p_request_id uuid,
  p_reaction text,
  p_defense_attribute text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
 v_user uuid:=auth.uid(); v_role text; v_req public.combat_defense_requests%rowtype;
 v_enc public.combat_encounters%rowtype; v_defender public.combat_participants%rowtype;
 v_owner uuid; v_data jsonb; v_attrs jsonb; v_attr numeric; v_mod integer;
 v_attack_total integer; v_roll integer; v_total integer; v_success boolean;
 v_armor_bonus integer:=0; v_result text; v_def_log uuid;
BEGIN
 IF v_user IS NULL THEN RAISE EXCEPTION '請先登入。'; END IF;
 SELECT role::text INTO v_role FROM public.profiles WHERE id=v_user;
 SELECT * INTO v_req FROM public.combat_defense_requests WHERE id=p_request_id FOR UPDATE;
 IF NOT found OR v_req.status<>'pending' THEN RAISE EXCEPTION '找不到待處理的防禦請求。'; END IF;
 SELECT * INTO v_enc FROM public.combat_encounters WHERE id=v_req.encounter_id FOR UPDATE;
 IF NOT found OR v_enc.status<>'active' THEN RAISE EXCEPTION '戰鬥不存在或已結束。'; END IF;
 SELECT owner_id,character_data INTO v_owner,v_data FROM public.characters WHERE id=v_req.defender_character_id FOR UPDATE;
 IF NOT found OR (v_owner IS DISTINCT FROM v_user AND v_enc.gm_id IS DISTINCT FROM v_user AND v_role NOT IN ('admin','super_admin')) THEN
  RAISE EXCEPTION '只有防禦角色擁有者或本場 GM 可以回應。';
 END IF;
 SELECT * INTO v_defender FROM public.combat_participants
 WHERE encounter_id=v_req.encounter_id AND character_id=v_req.defender_character_id AND is_active FOR UPDATE;
 IF NOT found THEN RAISE EXCEPTION '防禦角色已不在有效參戰名單。'; END IF;
 IF private.character_is_dead(v_req.defender_character_id) OR private.character_is_incapacitated(v_req.defender_character_id) THEN
  RAISE EXCEPTION '死亡或失能角色不能進行防禦反應。';
 END IF;
 IF v_defender.current_action_points<1 THEN RAISE EXCEPTION '防禦反應需要 1 AP。'; END IF;
 IF p_reaction NOT IN ('dodge','block','counter') THEN RAISE EXCEPTION '防禦方式不合法。'; END IF;
 IF (p_reaction='dodge' AND p_defense_attribute<>'DEX')
  OR (p_reaction='block' AND p_defense_attribute<>'STR')
  OR (p_reaction='counter' AND p_defense_attribute NOT IN ('STR','DEX')) THEN
  RAISE EXCEPTION '防禦方式與屬性不符合規則。';
 END IF;
 PERFORM private.ir_assert_character_action_allowed(v_req.defender_character_id,'reactions');
 IF p_reaction='dodge' THEN
  PERFORM private.ir_assert_character_action_allowed(v_req.defender_character_id,'dodge');
 END IF;
 SELECT (roll_data->>'total')::integer INTO v_attack_total
 FROM public.combat_action_logs WHERE id=v_req.action_log_id AND result='pending_defense' FOR UPDATE;
 IF NOT found OR v_attack_total IS NULL THEN RAISE EXCEPTION '原攻擊紀錄已不存在或已處理。'; END IF;
 v_attrs:=v_data->'attributes';
 IF jsonb_typeof(v_attrs->p_defense_attribute)='object' THEN v_attr:=(v_attrs->p_defense_attribute->>'value')::numeric;
 ELSE v_attr:=(v_attrs->>p_defense_attribute)::numeric; END IF;
 IF v_attr IS NULL THEN RAISE EXCEPTION '防禦角色缺少指定屬性。'; END IF;
 v_mod:=floor((v_attr-10)/2)::integer;
 SELECT coalesce(sum(i.defense_bonus),0)::integer INTO v_armor_bonus
 FROM public.character_equipment ce
 JOIN public.character_inventory ci ON ci.id=ce.inventory_item_id
 JOIN public.items i ON i.id=ci.item_id
 WHERE ce.character_id=v_req.defender_character_id AND ci.status='active' AND i.status='published';
 v_roll:=private.ir_secure_d20();
 v_total:=v_roll+v_mod+v_armor_bonus;
 v_success:=v_total>=v_attack_total;
 v_result:=CASE WHEN v_success AND p_reaction='counter' THEN 'counter_opportunity'
                WHEN v_success THEN 'defended' ELSE 'hit' END;
 UPDATE public.combat_participants SET current_action_points=current_action_points-1 WHERE id=v_defender.id;
 UPDATE public.combat_action_logs
 SET result=v_result,
  detail=CASE WHEN v_result='counter_opportunity' THEN '防禦成功，取得反擊機會。'
              WHEN v_result='defended' THEN '玩家主動防禦成功。'
              ELSE '玩家主動防禦失敗，攻擊命中；等待傷害結算。' END,
  reaction_action_point_cost=1,
  roll_data=coalesce(roll_data,'{}'::jsonb)||jsonb_build_object(
   'defense_mode','player_reaction','reaction',p_reaction,'defense_attribute',p_defense_attribute,
   'defense_d20',v_roll,'defense_attribute_value',v_attr,'defense_attribute_modifier',v_mod,
   'defense_total',v_total,'defense_success',v_success,'defense_equipment_bonus',v_armor_bonus,'defender_ap_cost',1)
 WHERE id=v_req.action_log_id;
 INSERT INTO public.combat_action_logs(encounter_id,round_number,actor_character_id,target_character_id,
  action_type,result,roll_data,detail,performed_by,action_point_cost,reaction_action_point_cost)
 VALUES(v_req.encounter_id,v_enc.round_number,v_req.defender_character_id,v_req.attacker_character_id,
  'defense',CASE WHEN v_success THEN 'success' ELSE 'failed' END,
  jsonb_build_object('source_attack_log_id',v_req.action_log_id,'reaction',p_reaction,
   'attribute',p_defense_attribute,'d20',v_roll,'attribute_value',v_attr,'attribute_modifier',v_mod,
   'total',v_total,'against_attack_total',v_attack_total,'success',v_success,'server_calculated',true),
  CASE WHEN v_success THEN '主動防禦成功。' ELSE '主動防禦失敗。' END,v_user,0,1)
 RETURNING id INTO v_def_log;
 UPDATE public.combat_defense_requests SET status='resolved',reaction=p_reaction,
  defense_attribute=p_defense_attribute,defense_roll=v_roll,defense_total=v_total,
  defense_success=v_success,resolved_by=v_user,resolved_at=now() WHERE id=v_req.id;
 RETURN jsonb_build_object('success',true,'request_id',v_req.id,'action_log_id',v_req.action_log_id,
  'defense_log_id',v_def_log,'reaction',p_reaction,'d20',v_roll,'attribute_modifier',v_mod,
  'defense_total',v_total,'defense_equipment_bonus',v_armor_bonus,'attack_total',v_attack_total,'success',v_success,
  'result',v_result,'remaining_ap',v_defender.current_action_points-1);
END;
$function$;
