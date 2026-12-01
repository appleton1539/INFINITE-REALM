-- Trusted counterattack execution: values are derived from authoritative character data.
-- The countering player may act for the character that earned the counter opportunity.
-- Attack AP cost is fixed at 1; the caller cannot provide bonuses or target defense.

do $$
declare v_def text;
begin
 v_def:=pg_get_functiondef('private.resolve_combat_counter_attack(uuid,text,integer,integer,integer,integer)'::regprocedure);
 v_def:=replace(
  v_def,
  'if not found or v_enc.status<>''active'' or not(v_enc.gm_id=v_user or v_role in (''admin'',''super_admin'')) then',
  'if not found or v_enc.status<>''active'' or not(v_enc.gm_id=v_user or v_role in (''admin'',''super_admin'') or exists(select 1 from public.characters c where c.id=v_origin.target_character_id and c.owner_id=v_user)) then'
 );
 execute v_def;
end;
$$;

create or replace function private.resolve_combat_counter_attack_trusted(
 p_opportunity_log_id uuid,
 p_attack_attribute text,
 p_technique_id text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
 v_user uuid:=auth.uid();
 v_role text;
 v_origin public.combat_action_logs%rowtype;
 v_enc public.combat_encounters%rowtype;
 v_counterer public.combat_participants%rowtype;
 v_owner uuid;
 v_data jsonb;
 v_target_data jsonb;
 v_attrs jsonb;
 v_attr numeric;
 v_target_dex numeric;
 v_prof integer:=0;
 v_weapon_bonus integer:=0;
 v_armor_bonus integer:=0;
 v_target_defense integer;
 v_result jsonb;
 v_new_log uuid;
begin
 if v_user is null then raise exception '請先登入。'; end if;
 select role::text into v_role from public.profiles where id=v_user;
 select * into v_origin from public.combat_action_logs where id=p_opportunity_log_id for update;
 if not found or v_origin.action_type<>'attack' or v_origin.result<>'counter_opportunity'
    or coalesce(v_origin.roll_data,'{}'::jsonb) ? 'counter_resolved' then
  raise exception '找不到尚未使用的反擊機會。';
 end if;
 select * into v_enc from public.combat_encounters where id=v_origin.encounter_id for update;
 if not found or v_enc.status<>'active' then raise exception '戰鬥不存在或已結束。'; end if;

 select owner_id,character_data into v_owner,v_data
 from public.characters where id=v_origin.target_character_id;
 if not found then raise exception '找不到反擊者角色。'; end if;
 if not (v_enc.gm_id=v_user or v_role in ('admin','super_admin') or v_owner=v_user) then
  raise exception '只有反擊角色的擁有者或本場 GM 可以執行反擊。';
 end if;
 if p_attack_attribute not in ('STR','DEX','CON','INT','WIS','CHA','WIL') then
  raise exception '反擊屬性不合法。';
 end if;
 select * into v_counterer from public.combat_participants
 where encounter_id=v_origin.encounter_id and character_id=v_origin.target_character_id and is_active
 for update;
 if not found then raise exception '反擊者已不在有效參戰名單。'; end if;
 if private.character_is_dead(v_counterer.character_id) or private.character_is_incapacitated(v_counterer.character_id) then
  raise exception '正式死亡或失能角色不能反擊。';
 end if;
 if exists(select 1 from public.character_effects e where e.character_id=v_counterer.character_id
   and e.status='active' and e.effect_type='control'
   and coalesce(e.metadata->'blocked_actions','[]'::jsonb) ?| array['all','attack','reactions']) then
  raise exception '反擊者受到控制效果限制。';
 end if;
 if v_counterer.current_action_points<1 then raise exception '反擊者 AP 不足。'; end if;

 v_attrs:=v_data->'attributes';
 if jsonb_typeof(v_attrs->p_attack_attribute)='object' then
  v_attr:=(v_attrs->p_attack_attribute->>'value')::numeric;
 else
  v_attr:=(v_attrs->>p_attack_attribute)::numeric;
 end if;
 if v_attr is null then raise exception '反擊者缺少指定屬性。'; end if;

 if p_technique_id is not null then
  select ct.proficiency into v_prof
  from public.character_techniques ct
  join public.techniques t on t.id=ct.technique_id
  where ct.character_id=v_counterer.character_id and ct.technique_id=p_technique_id
    and ct.status='active' and t.status='published'
    and (t.primary_attribute is null or t.primary_attribute=p_attack_attribute);
  if not found then raise exception '反擊者尚未學會此戰技，或戰技屬性不符。'; end if;
 end if;

 select coalesce(sum(i.attack_bonus),0)::integer into v_weapon_bonus
 from public.character_equipment ce
 join public.character_inventory ci on ci.id=ce.inventory_item_id
 join public.items i on i.id=ci.item_id
 where ce.character_id=v_counterer.character_id and i.status='published'
   and i.weapon_category is not null;

 select character_data into v_target_data from public.characters where id=v_origin.actor_character_id;
 if not found then raise exception '找不到原攻擊者角色。'; end if;
 v_attrs:=v_target_data->'attributes';
 if jsonb_typeof(v_attrs->'DEX')='object' then
  v_target_dex:=(v_attrs->'DEX'->>'value')::numeric;
 else
  v_target_dex:=(v_attrs->>'DEX')::numeric;
 end if;
 if v_target_dex is null then raise exception '原攻擊者缺少 DEX 屬性。'; end if;

 select coalesce(sum(i.defense_bonus),0)::integer into v_armor_bonus
 from public.character_equipment ce
 join public.character_inventory ci on ci.id=ce.inventory_item_id
 join public.items i on i.id=ci.item_id
 where ce.character_id=v_origin.actor_character_id and i.status='published';

 if coalesce(v_target_data->'derived_stats'->>'defense','') ~ '^[0-9]{1,4}$' then
  v_target_defense:=(v_target_data->'derived_stats'->>'defense')::integer;
 else
  v_target_defense:=10+floor((v_target_dex-10)/2)::integer+v_armor_bonus;
 end if;

 v_result:=private.resolve_combat_counter_attack(
  p_opportunity_log_id,p_attack_attribute,
  coalesce(v_prof,0)+v_weapon_bonus,0,v_target_defense,1
 );
 v_new_log:=(v_result->>'action_log_id')::uuid;
 update public.combat_action_logs
 set roll_data=coalesce(roll_data,'{}'::jsonb)||jsonb_build_object(
  'server_calculation',jsonb_build_object(
   'server_calculated',true,'technique_id',p_technique_id,
   'technique_proficiency',coalesce(v_prof,0),
   'weapon_attack_bonus',v_weapon_bonus,
   'target_equipment_defense_bonus',v_armor_bonus,
   'target_defense_formula','10 + floor((DEX - 10) / 2) + equipment defense bonus'
  )
 )
 where id=v_new_log;
 return v_result||jsonb_build_object(
  'server_calculated',true,'technique_proficiency',coalesce(v_prof,0),
  'weapon_attack_bonus',v_weapon_bonus,'target_equipment_defense_bonus',v_armor_bonus,
  'technique_id',p_technique_id
 );
end;
$$;

revoke all on function private.resolve_combat_counter_attack_trusted(uuid,text,text) from public,anon;
grant execute on function private.resolve_combat_counter_attack_trusted(uuid,text,text) to authenticated;

create or replace function public.resolve_combat_counter_attack_trusted(
 p_opportunity_log_id uuid,
 p_attack_attribute text,
 p_technique_id text default null
)
returns jsonb
language sql
security invoker
set search_path = ''
as $$
 select private.resolve_combat_counter_attack_trusted(
  p_opportunity_log_id,p_attack_attribute,p_technique_id
 );
$$;
revoke all on function public.resolve_combat_counter_attack_trusted(uuid,text,text) from public,anon;
grant execute on function public.resolve_combat_counter_attack_trusted(uuid,text,text) to authenticated;

revoke all on function public.resolve_combat_counter_attack(uuid,text,integer,integer,integer,integer) from public,anon,authenticated;
revoke all on function private.resolve_combat_counter_attack(uuid,text,integer,integer,integer,integer) from public,anon,authenticated;
