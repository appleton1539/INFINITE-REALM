-- Keep dodge-only control effects effective in the GM direct attack-resolution path.
-- This preserves the independent distinction between reactions and dodge.
CREATE OR REPLACE FUNCTION private.resolve_combat_attack(
 p_encounter_id uuid,
 p_actor_character_id uuid,
 p_target_character_id uuid,
 p_attack_attribute text,
 p_skill_bonus integer,
 p_situational_modifier integer,
 p_defense_mode text,
 p_reaction text,
 p_defense_attribute text,
 p_defense_skill_bonus integer,
 p_defense_situational_modifier integer,
 p_target_defense integer,
 p_action_point_cost integer DEFAULT 2,
 p_reaction_action_point_cost integer DEFAULT 1
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
declare
 v_user uuid:=auth.uid();v_role text;v_enc public.combat_encounters%rowtype;v_actor public.combat_participants%rowtype;v_target public.combat_participants%rowtype;v_actor_data jsonb;v_target_data jsonb;v_attrs jsonb;v_attr numeric;v_mod integer;v_roll integer;v_total integer;v_hit boolean;v_def_roll integer;v_def_total integer;v_def_attr numeric;v_def_mod integer;v_defended boolean:=false;v_counter boolean:=false;v_result text;v_log uuid;
begin
 if v_user is null then raise exception '請先登入。';end if;select role::text into v_role from public.profiles where id=v_user;
 select * into v_enc from public.combat_encounters where id=p_encounter_id for update;
 if not found or not(v_enc.gm_id=v_user or v_role in ('admin','super_admin') or exists(select 1 from public.characters c where c.id=p_actor_character_id and c.owner_id=v_user)) then raise exception '找不到戰鬥或沒有管理權限。';end if; if not(v_enc.gm_id=v_user or v_role in ('admin','super_admin')) and p_defense_mode<>'fixed' then raise exception '玩家只能提交固定防禦模式；主動防禦由 GM 裁定。';end if;
 if v_enc.status<>'active' then raise exception '只有進行中的戰鬥可以執行攻擊。';end if;
 if p_actor_character_id=p_target_character_id then raise exception '不能攻擊自己。';end if;
 select * into v_actor from public.combat_participants where encounter_id=p_encounter_id and character_id=p_actor_character_id and is_active for update;
 if not found then raise exception '攻擊者不是有效參戰角色。';end if; if private.character_is_dead(p_actor_character_id) then raise exception '正式死亡的角色無法攻擊。';end if; if private.character_is_incapacitated(p_actor_character_id) then raise exception '角色目前失能，無法攻擊。';end if;
 select * into v_target from public.combat_participants where encounter_id=p_encounter_id and character_id=p_target_character_id and is_active for update;
 if not found then raise exception '目標不是有效參戰角色。';end if; if private.character_is_dead(p_target_character_id) then raise exception '正式死亡的角色已退出目標名單，不能再被攻擊。';end if;
 if v_actor.side=v_target.side then raise exception '此攻擊流程僅允許攻擊敵對隊伍。';end if;
 if v_actor.turn_order<>v_enc.active_turn_index then raise exception '尚未輪到此角色行動。';end if;
 perform private.ir_assert_character_action_allowed(p_actor_character_id,'attack');
 if p_action_point_cost is null or p_action_point_cost<1 or p_action_point_cost>20 then raise exception '攻擊 AP 消耗必須介於 0 至 20。';end if; if v_actor.current_action_points<p_action_point_cost then raise exception '攻擊者行動點數不足。';end if;
 if p_attack_attribute not in ('STR','DEX','CON','INT','WIS','CHA','WIL') or p_skill_bonus is null or p_situational_modifier is null then raise exception '攻擊屬性或加值不合法。';end if;
 select character_data into v_actor_data from public.characters where id=p_actor_character_id;v_attrs:=v_actor_data->'attributes';
 if jsonb_typeof(v_attrs->p_attack_attribute)='object' then v_attr:=(v_attrs->p_attack_attribute->>'value')::numeric;else v_attr:=(v_attrs->>p_attack_attribute)::numeric;end if;
 if v_attr is null then raise exception '攻擊者缺少指定屬性。';end if;
 v_mod:=floor((v_attr-10)/2)::integer;v_roll:=private.ir_secure_d20();v_total:=v_roll+v_mod+p_skill_bonus+p_situational_modifier;
 if p_defense_mode='fixed' then
  if p_target_defense is null or p_target_defense<1 or p_target_defense>1000 then raise exception '目標固定防禦值必須介於 1 至 1000。';end if;v_hit:=v_total>=p_target_defense;
 elsif p_defense_mode='active' then
  if private.character_is_dead(p_target_character_id) then raise exception '正式死亡的角色無法進行主動防禦。';end if; if private.character_is_incapacitated(p_target_character_id) then raise exception '目標角色目前失能，無法進行主動防禦。';end if;
  if p_reaction not in ('dodge','block','counter') then raise exception '主動防禦方式不合法。';end if;
  perform private.ir_assert_character_action_allowed(p_target_character_id,'reactions');
  if p_reaction='dodge' then
   perform private.ir_assert_character_action_allowed(p_target_character_id,'dodge');
  end if;
  if p_reaction_action_point_cost is null or p_reaction_action_point_cost<1 or p_reaction_action_point_cost>20 then raise exception '防禦反應 AP 消耗必須介於 0 至 20。';end if; if v_target.current_action_points<p_reaction_action_point_cost then raise exception '防禦者行動點數不足，無法執行反應。';end if;
  if p_defense_attribute not in ('STR','DEX','CON','INT','WIS','CHA','WIL') or p_defense_skill_bonus is null or p_defense_situational_modifier is null then raise exception '主動防禦屬性或加值不合法。';end if;
  if p_reaction='dodge' and p_defense_attribute<>'DEX' then raise exception '閃避必須使用 DEX。';end if;
  if p_reaction='block' and p_defense_attribute<>'STR' then raise exception '格擋必須使用 STR。';end if;
  select character_data into v_target_data from public.characters where id=p_target_character_id;v_attrs:=v_target_data->'attributes';
  if jsonb_typeof(v_attrs->p_defense_attribute)='object' then v_def_attr:=(v_attrs->p_defense_attribute->>'value')::numeric;else v_def_attr:=(v_attrs->>p_defense_attribute)::numeric;end if;
  if v_def_attr is null then raise exception '防禦者缺少指定屬性。';end if;
  v_def_mod:=floor((v_def_attr-10)/2)::integer;v_def_roll:=private.ir_secure_d20();v_def_total:=v_def_roll+v_def_mod+p_defense_skill_bonus+p_defense_situational_modifier;
  v_defended:=v_def_total>=v_total;v_counter:=v_defended and p_reaction='counter';v_hit:=not v_defended;
 else raise exception '防禦模式必須為 fixed 或 active。';end if;
 update public.combat_participants set current_action_points=current_action_points-p_action_point_cost where id=v_actor.id;
 if p_defense_mode='active' then update public.combat_participants set current_action_points=current_action_points-p_reaction_action_point_cost where id=v_target.id;end if;
 v_result:=case when v_counter then 'counter_opportunity' when v_defended then 'defended' when v_hit then 'hit' else 'miss' end;
 insert into public.combat_action_logs(encounter_id,round_number,actor_character_id,target_character_id,action_type,result,roll_data,detail,performed_by,action_point_cost,reaction_action_point_cost)
 values(p_encounter_id,v_enc.round_number,p_actor_character_id,p_target_character_id,'attack',v_result,jsonb_build_object('d20',v_roll,'attribute',p_attack_attribute,'attribute_value',v_attr,'attribute_modifier',v_mod,'skill_bonus',p_skill_bonus,'situational_modifier',p_situational_modifier,'total',v_total,'defense_mode',p_defense_mode,'target_defense',p_target_defense,'reaction',p_reaction,'defense_d20',v_def_roll,'defense_attribute',p_defense_attribute,'defense_attribute_value',v_def_attr,'defense_attribute_modifier',v_def_mod,'defense_skill_bonus',p_defense_skill_bonus,'defense_situational_modifier',p_defense_situational_modifier,'defense_total',v_def_total,'natural_20',v_roll=20,'natural_1',v_roll=1,'action_point_cost',p_action_point_cost,'reaction_action_point_cost',case when p_defense_mode='active' then p_reaction_action_point_cost else 0 end),case when v_counter then '反擊防禦成功，取得反擊機會。' when v_defended then '主動防禦成功。' when v_hit then '命中；傷害尚未結算。' else '未命中。' end,v_user,p_action_point_cost,case when p_defense_mode='active' then p_reaction_action_point_cost else 0 end) returning id into v_log;
 return jsonb_build_object('success',true,'action_log_id',v_log,'d20',v_roll,'attribute',p_attack_attribute,'attribute_value',v_attr,'attribute_modifier',v_mod,'skill_bonus',p_skill_bonus,'situational_modifier',p_situational_modifier,'total',v_total,'hit',v_hit,'defended',v_defended,'counter_opportunity',v_counter,'defense_mode',p_defense_mode,'reaction',p_reaction,'defense_d20',v_def_roll,'defense_attribute_modifier',v_def_mod,'defense_total',v_def_total,'target_defense',p_target_defense,'natural_20',v_roll=20,'natural_1',v_roll=1,'damage_applied',false,'actor_ap_remaining',v_actor.current_action_points-p_action_point_cost,'target_ap_remaining',case when p_defense_mode='active' then v_target.current_action_points-p_reaction_action_point_cost else v_target.current_action_points end);
end;$function$;