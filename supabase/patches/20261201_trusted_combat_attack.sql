-- 2026-12-01: Server-trusted attack calculation and player-owned attack execution.
-- Replaces the client-supplied skill, situational, defense, and AP values.
-- Fixed defense fallback: 10 + floor((target DEX - 10) / 2) + equipped defense bonuses.
-- Attack bonus: learned technique proficiency + equipped weapon attack bonuses.
-- Attack AP cost: 2. Active reaction AP cost: 1.

do $$
declare v_def text;
begin
 v_def := pg_get_functiondef('private.resolve_combat_attack(uuid,uuid,uuid,text,integer,integer,text,text,text,integer,integer,integer,integer,integer)'::regprocedure);
 v_def := replace(
  v_def,
  'if not found or not(v_enc.gm_id=v_user or v_role in (''admin'',''super_admin'')) then raise exception ''找不到戰鬥或沒有管理權限。'';end if;',
  'if not found or not(v_enc.gm_id=v_user or v_role in (''admin'',''super_admin'') or exists(select 1 from public.characters c where c.id=p_actor_character_id and c.owner_id=v_user)) then raise exception ''找不到戰鬥或沒有管理權限。'';end if; if not(v_enc.gm_id=v_user or v_role in (''admin'',''super_admin'')) and p_defense_mode<>''fixed'' then raise exception ''玩家只能提交固定防禦模式；主動防禦由 GM 裁定。'';end if;'
 );
 execute v_def;
end;
$$;

create or replace function private.resolve_combat_attack_trusted(
 p_encounter_id uuid,
 p_actor_character_id uuid,
 p_target_character_id uuid,
 p_attack_attribute text,
 p_technique_id text default null,
 p_defense_mode text default 'fixed',
 p_reaction text default 'dodge',
 p_defense_attribute text default 'DEX'
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
 v_user uuid:=auth.uid();
 v_role text;
 v_is_gm boolean:=false;
 v_owner uuid;
 v_actor_data jsonb;
 v_target_data jsonb;
 v_attrs jsonb;
 v_attack_attr numeric;
 v_target_dex numeric;
 v_skill_bonus integer:=0;
 v_technique_proficiency integer:=0;
 v_weapon_bonus integer:=0;
 v_armor_defense_bonus integer:=0;
 v_target_defense integer;
 v_result jsonb;
begin
 if v_user is null then raise exception '請先登入。'; end if;
 select role::text into v_role from public.profiles where id=v_user;
 select exists(
  select 1 from public.combat_encounters e
  where e.id=p_encounter_id and (e.gm_id=v_user or v_role in ('admin','super_admin'))
 ) into v_is_gm;

 select owner_id,character_data into v_owner,v_actor_data
 from public.characters where id=p_actor_character_id;
 if not found then raise exception '找不到攻擊者角色。'; end if;
 if not v_is_gm and v_owner<>v_user then raise exception '玩家只能操作自己擁有的角色。'; end if;
 if not v_is_gm and p_defense_mode<>'fixed' then
  raise exception '玩家不能替目標選擇主動防禦；請由 GM 處理防禦反應。';
 end if;
 if p_attack_attribute not in ('STR','DEX','CON','INT','WIS','CHA','WIL') then
  raise exception '攻擊屬性不合法。';
 end if;
 v_attrs:=v_actor_data->'attributes';
 if jsonb_typeof(v_attrs->p_attack_attribute)='object' then
  v_attack_attr:=(v_attrs->p_attack_attribute->>'value')::numeric;
 else
  v_attack_attr:=(v_attrs->>p_attack_attribute)::numeric;
 end if;
 if v_attack_attr is null then raise exception '攻擊者缺少指定屬性。'; end if;

 if p_technique_id is not null then
  select ct.proficiency into v_technique_proficiency
  from public.character_techniques ct
  join public.techniques t on t.id=ct.technique_id
  where ct.character_id=p_actor_character_id
    and ct.technique_id=p_technique_id
    and ct.status='active'
    and t.status='published'
    and (t.primary_attribute is null or t.primary_attribute=p_attack_attribute);
  if not found then raise exception '角色尚未學會此戰技，或戰技與所選屬性不相符。'; end if;
 end if;

 select coalesce(sum(i.attack_bonus),0)::integer into v_weapon_bonus
 from public.character_equipment ce
 join public.character_inventory ci on ci.id=ce.inventory_item_id
 join public.items i on i.id=ci.item_id
 where ce.character_id=p_actor_character_id
   and i.status='published'
   and i.weapon_category is not null;

 select coalesce(sum(i.defense_bonus),0)::integer into v_armor_defense_bonus
 from public.character_equipment ce
 join public.character_inventory ci on ci.id=ce.inventory_item_id
 join public.items i on i.id=ci.item_id
 where ce.character_id=p_target_character_id
   and i.status='published';

 v_skill_bonus:=coalesce(v_technique_proficiency,0)+v_weapon_bonus;

 select character_data into v_target_data
 from public.characters where id=p_target_character_id;
 if not found then raise exception '找不到攻擊目標。'; end if;
 v_attrs:=v_target_data->'attributes';
 if jsonb_typeof(v_attrs->'DEX')='object' then
  v_target_dex:=(v_attrs->'DEX'->>'value')::numeric;
 else
  v_target_dex:=(v_attrs->>'DEX')::numeric;
 end if;
 if v_target_dex is null then raise exception '目標缺少 DEX 屬性，無法計算固定防禦值。'; end if;

 if coalesce(v_target_data->'derived_stats'->>'defense','') ~ '^[0-9]{1,4}$' then
  v_target_defense:=(v_target_data->'derived_stats'->>'defense')::integer;
 else
  v_target_defense:=10+floor((v_target_dex-10)/2)::integer+v_armor_defense_bonus;
 end if;

 v_result:=private.resolve_combat_attack(
  p_encounter_id,p_actor_character_id,p_target_character_id,
  p_attack_attribute,v_skill_bonus,0,
  p_defense_mode,p_reaction,p_defense_attribute,
  0,v_armor_defense_bonus,v_target_defense,2,1
 );

 return v_result||jsonb_build_object(
  'server_calculated',true,
  'technique_proficiency',coalesce(v_technique_proficiency,0),
  'weapon_attack_bonus',v_weapon_bonus,
  'equipment_defense_bonus',v_armor_defense_bonus,
  'attack_ap_cost',2,
  'reaction_ap_cost',case when p_defense_mode='active' then 1 else 0 end
 );
end;
$$;

revoke all on function private.resolve_combat_attack_trusted(uuid,uuid,uuid,text,text,text,text,text) from public,anon;
grant execute on function private.resolve_combat_attack_trusted(uuid,uuid,uuid,text,text,text,text,text) to authenticated;
revoke all on function private.resolve_combat_attack_trusted(uuid,uuid,uuid,text,text,text,text,text) from public,anon,authenticated;

create or replace function public.resolve_combat_attack_trusted(
 p_encounter_id uuid,
 p_actor_character_id uuid,
 p_target_character_id uuid,
 p_attack_attribute text,
 p_technique_id text default null,
 p_defense_mode text default 'fixed',
 p_reaction text default 'dodge',
 p_defense_attribute text default 'DEX'
)
returns jsonb
language sql
security invoker
set search_path = ''
as $$
 select private.resolve_combat_attack_trusted(
  p_encounter_id,p_actor_character_id,p_target_character_id,
  p_attack_attribute,p_technique_id,p_defense_mode,p_reaction,p_defense_attribute
 );
$$;

revoke all on function public.resolve_combat_attack_trusted(uuid,uuid,uuid,text,text,text,text,text) from public,anon;
grant execute on function public.resolve_combat_attack_trusted(uuid,uuid,uuid,text,text,text,text,text) to authenticated;

revoke all on function public.resolve_combat_attack(uuid,uuid,uuid,text,integer,integer,text,text,text,integer,integer,integer,integer,integer) from public,anon,authenticated;

-- Internal core must not be directly callable by API roles.
revoke all on function private.resolve_combat_attack(uuid,uuid,uuid,text,integer,integer,text,text,text,integer,integer,integer,integer,integer) from public,anon,authenticated;

-- Persist the source breakdown on the authoritative combat action log.
do $$
declare v_def text;
begin
 v_def:=pg_get_functiondef('private.resolve_combat_attack_trusted(uuid,uuid,uuid,text,text,text,text,text)'::regprocedure);
 v_def:=replace(
  v_def,
  ' return v_result||jsonb_build_object(',
  ' update public.combat_action_logs set roll_data=coalesce(roll_data,''{}''::jsonb)||jsonb_build_object(''server_calculation'',jsonb_build_object(''server_calculated'',true,''technique_proficiency'',coalesce(v_technique_proficiency,0),''weapon_attack_bonus'',v_weapon_bonus,''equipment_defense_bonus'',v_armor_defense_bonus,''fixed_defense_formula'',''10 + floor((DEX - 10) / 2) + equipment defense bonus'',''attack_ap_cost'',2,''reaction_ap_cost'',case when p_defense_mode=''active'' then 1 else 0 end)) where id=(v_result->>''action_log_id'')::uuid; return v_result||jsonb_build_object('
 );
 execute v_def;
end;
$$;

-- Bind a damage technique to the technique used for the attack check.
-- This prevents a client or GM from rolling with one technique and resolving
-- damage with a different technique afterwards.
do $$
declare v_def text;
begin
 v_def:=pg_get_functiondef('private.resolve_combat_attack_trusted(uuid,uuid,uuid,text,text,text,text,text)'::regprocedure);
 v_def:=replace(v_def,
  '''server_calculated'',true,''technique_proficiency''',
  '''server_calculated'',true,''technique_id'',p_technique_id,''technique_proficiency'''
 );
 execute v_def;

 v_def:=pg_get_functiondef('private.resolve_combat_technique_damage(uuid,text,numeric)'::regprocedure);
 v_def:=replace(v_def,' v_note text;',' v_note text;'||chr(10)||' v_attack_technique_id text;');
 v_def:=replace(v_def,
  ' if coalesce(v_log.roll_data,''{}''::jsonb) ? ''damage_resolution'' then',
  ' v_attack_technique_id := v_log.roll_data #>> ''{server_calculation,technique_id}'';'||chr(10)||
  ' if v_attack_technique_id is null or v_attack_technique_id <> p_technique_id then raise exception ''傷害結算戰技必須與攻擊判定時使用的戰技一致。''; end if;'||chr(10)||
  ' if coalesce(v_log.roll_data,''{}''::jsonb) ? ''damage_resolution'' then'
 );
 execute v_def;
end;
$$;
