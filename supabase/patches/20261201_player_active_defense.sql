-- INFINITE REALM: asynchronous player-vs-player active defense
-- Applied to the connected Supabase project on 2026-12-01.
-- Requires the previously installed private.ir_secure_d20() helper.

create table if not exists public.combat_defense_requests (
 id uuid primary key default gen_random_uuid(),
 encounter_id uuid not null references public.combat_encounters(id) on delete cascade,
 action_log_id uuid not null unique references public.combat_action_logs(id) on delete cascade,
 attacker_character_id uuid not null references public.characters(id) on delete cascade,
 defender_character_id uuid not null references public.characters(id) on delete cascade,
 status text not null default 'pending' check (status in ('pending','resolved','cancelled')),
 reaction text check (reaction is null or reaction in ('dodge','block','counter')),
 defense_attribute text,
 defense_roll integer,
 defense_total integer,
 defense_success boolean,
 resolved_by uuid references auth.users(id),
 created_at timestamptz not null default now(),
 resolved_at timestamptz
);
create index if not exists combat_defense_requests_defender_status_idx
 on public.combat_defense_requests(defender_character_id,status,created_at desc);
create index if not exists combat_defense_requests_encounter_status_idx
 on public.combat_defense_requests(encounter_id,status,created_at desc);
alter table public.combat_defense_requests enable row level security;
drop policy if exists "combat defense requests visible to defender and GM" on public.combat_defense_requests;
create policy "combat defense requests visible to defender and GM"
on public.combat_defense_requests for select to authenticated
using (
 exists(select 1 from public.characters c where c.id=defender_character_id and c.owner_id=(select auth.uid()))
 or exists(select 1 from public.combat_encounters e where e.id=encounter_id and e.gm_id=(select auth.uid()))
 or exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))
);
revoke all on public.combat_defense_requests from anon,authenticated;
grant select on public.combat_defense_requests to authenticated;

create or replace function private.submit_combat_pvp_attack(
 p_encounter_id uuid,p_actor_character_id uuid,p_target_character_id uuid,
 p_attack_attribute text,p_technique_id text default null
) returns jsonb language plpgsql security definer set search_path=''
as $function$
declare
 v_user uuid:=auth.uid(); v_enc public.combat_encounters%rowtype;
 v_actor public.combat_participants%rowtype; v_target public.combat_participants%rowtype;
 v_owner uuid; v_actor_data jsonb; v_attrs jsonb; v_attr numeric;
 v_prof integer:=0; v_weapon integer:=0; v_mod integer; v_roll integer; v_total integer;
 v_log uuid; v_request uuid;
begin
 if v_user is null then raise exception '請先登入。'; end if;
 select * into v_enc from public.combat_encounters where id=p_encounter_id for update;
 if not found or v_enc.status<>'active' then raise exception '戰鬥不存在或已結束。'; end if;
 select owner_id,character_data into v_owner,v_actor_data from public.characters where id=p_actor_character_id;
 if not found or v_owner<>v_user then raise exception '玩家只能使用自己擁有的角色。'; end if;
 if p_attack_attribute not in ('STR','DEX','CON','INT','WIS','CHA','WIL') then raise exception '攻擊屬性不合法。'; end if;
 select * into v_actor from public.combat_participants
 where encounter_id=p_encounter_id and character_id=p_actor_character_id and is_active for update;
 if not found or v_actor.turn_order<>v_enc.active_turn_index then raise exception '角色不在有效參戰名單或尚未輪到此角色。'; end if;
 if private.character_is_dead(p_actor_character_id) or private.character_is_incapacitated(p_actor_character_id) then raise exception '死亡或失能角色不能攻擊。'; end if;
 if v_actor.current_action_points<2 then raise exception '攻擊需要 2 AP。'; end if;
 if exists(select 1 from public.character_effects e where e.character_id=p_actor_character_id and e.status='active'
   and e.effect_type='control' and coalesce(e.metadata->'blocked_actions','[]'::jsonb) ?| array['all','attack']) then
  raise exception '角色受到控制效果限制，無法攻擊。';
 end if;
 select * into v_target from public.combat_participants
 where encounter_id=p_encounter_id and character_id=p_target_character_id and is_active for update;
 if not found or v_target.side=v_actor.side then raise exception '目標不是有效敵對參戰角色。'; end if;
 select owner_id into v_owner from public.characters where id=p_target_character_id;
 if v_owner is null or v_owner=v_user then raise exception '此流程只接受其他玩家擁有的目標角色。'; end if;
 if private.character_is_dead(p_target_character_id) then raise exception '正式死亡角色不能成為攻擊目標。'; end if;
 v_attrs:=v_actor_data->'attributes';
 if jsonb_typeof(v_attrs->p_attack_attribute)='object' then v_attr:=(v_attrs->p_attack_attribute->>'value')::numeric;
 else v_attr:=(v_attrs->>p_attack_attribute)::numeric; end if;
 if v_attr is null then raise exception '攻擊者缺少指定屬性。'; end if;
 if p_technique_id is not null then
  select ct.proficiency into v_prof from public.character_techniques ct
  join public.techniques t on t.id=ct.technique_id
  where ct.character_id=p_actor_character_id and ct.technique_id=p_technique_id
   and ct.status='active' and t.status='published'
   and (t.primary_attribute is null or t.primary_attribute=p_attack_attribute);
  if not found then raise exception '角色尚未學會此戰技，或戰技屬性不符。'; end if;
 end if;
 select coalesce(sum(i.attack_bonus),0)::integer into v_weapon
 from public.character_equipment ce join public.character_inventory ci on ci.id=ce.inventory_item_id
 join public.items i on i.id=ci.item_id
 where ce.character_id=p_actor_character_id and ci.status='active' and i.status='published' and i.weapon_category is not null;
 v_mod:=floor((v_attr-10)/2)::integer; v_roll:=private.ir_secure_d20();
 v_total:=v_roll+v_mod+coalesce(v_prof,0)+v_weapon;
 update public.combat_participants set current_action_points=current_action_points-2 where id=v_actor.id;
 insert into public.combat_action_logs(encounter_id,round_number,actor_character_id,target_character_id,action_type,result,
  roll_data,detail,performed_by,action_point_cost,reaction_action_point_cost)
 values(p_encounter_id,v_enc.round_number,p_actor_character_id,p_target_character_id,'attack','pending_defense',
  jsonb_build_object('d20',v_roll,'attribute',p_attack_attribute,'attribute_value',v_attr,'attribute_modifier',v_mod,
   'technique_id',p_technique_id,'technique_proficiency',coalesce(v_prof,0),'weapon_attack_bonus',v_weapon,
   'total',v_total,'defense_mode','player_reaction_pending','server_calculated',true,'action_point_cost',2),
  '攻擊判定已完成，等待目標玩家選擇防禦反應。',v_user,2,0) returning id into v_log;
 insert into public.combat_defense_requests(encounter_id,action_log_id,attacker_character_id,defender_character_id)
 values(p_encounter_id,v_log,p_actor_character_id,p_target_character_id) returning id into v_request;
 return jsonb_build_object('success',true,'pending_defense',true,'defense_request_id',v_request,
  'action_log_id',v_log,'d20',v_roll,'attribute_modifier',v_mod,'technique_proficiency',coalesce(v_prof,0),
  'weapon_attack_bonus',v_weapon,'total',v_total,'actor_ap_remaining',v_actor.current_action_points-2);
end;
$function$;

create or replace function private.resolve_combat_player_defense(
 p_request_id uuid,p_reaction text,p_defense_attribute text
) returns jsonb language plpgsql security definer set search_path=''
as $function$
declare
 v_user uuid:=auth.uid(); v_role text; v_req public.combat_defense_requests%rowtype;
 v_enc public.combat_encounters%rowtype; v_defender public.combat_participants%rowtype;
 v_owner uuid; v_data jsonb; v_attrs jsonb; v_attr numeric; v_mod integer;
 v_attack_total integer; v_roll integer; v_total integer; v_success boolean;
 v_result text; v_def_log uuid;
begin
 if v_user is null then raise exception '請先登入。'; end if;
 select role::text into v_role from public.profiles where id=v_user;
 select * into v_req from public.combat_defense_requests where id=p_request_id for update;
 if not found or v_req.status<>'pending' then raise exception '找不到待處理的防禦請求。'; end if;
 select * into v_enc from public.combat_encounters where id=v_req.encounter_id for update;
 if not found or v_enc.status<>'active' then raise exception '戰鬥不存在或已結束。'; end if;
 select owner_id,character_data into v_owner,v_data from public.characters where id=v_req.defender_character_id for update;
 if not found or not(v_owner=v_user or v_enc.gm_id=v_user or v_role in ('admin','super_admin')) then
  raise exception '只有防禦角色擁有者或本場 GM 可以回應。';
 end if;
 select * into v_defender from public.combat_participants
 where encounter_id=v_req.encounter_id and character_id=v_req.defender_character_id and is_active for update;
 if not found then raise exception '防禦角色已不在有效參戰名單。'; end if;
 if private.character_is_dead(v_req.defender_character_id) or private.character_is_incapacitated(v_req.defender_character_id) then
  raise exception '死亡或失能角色不能進行防禦反應。';
 end if;
 if v_defender.current_action_points<1 then raise exception '防禦反應需要 1 AP。'; end if;
 if exists(select 1 from public.character_effects e where e.character_id=v_req.defender_character_id
  and e.status='active' and e.effect_type='control'
  and coalesce(e.metadata->'blocked_actions','[]'::jsonb) ?| array['all','reactions']) then
  raise exception '角色受到控制效果限制，無法進行防禦反應。';
 end if;
 if p_reaction not in ('dodge','block','counter') then raise exception '防禦方式不合法。'; end if;
 if (p_reaction='dodge' and p_defense_attribute<>'DEX')
  or (p_reaction='block' and p_defense_attribute<>'STR')
  or (p_reaction='counter' and p_defense_attribute not in ('STR','DEX')) then
  raise exception '防禦方式與屬性不符合規則。';
 end if;
 select (roll_data->>'total')::integer into v_attack_total
 from public.combat_action_logs where id=v_req.action_log_id and result='pending_defense' for update;
 if not found or v_attack_total is null then raise exception '原攻擊紀錄已不存在或已處理。'; end if;
 v_attrs:=v_data->'attributes';
 if jsonb_typeof(v_attrs->p_defense_attribute)='object' then v_attr:=(v_attrs->p_defense_attribute->>'value')::numeric;
 else v_attr:=(v_attrs->>p_defense_attribute)::numeric; end if;
 if v_attr is null then raise exception '防禦角色缺少指定屬性。'; end if;
 v_mod:=floor((v_attr-10)/2)::integer; v_roll:=private.ir_secure_d20(); v_total:=v_roll+v_mod;
 v_success:=v_total>=v_attack_total;
 v_result:=case when v_success and p_reaction='counter' then 'counter_opportunity'
                when v_success then 'defended' else 'hit' end;
 update public.combat_participants set current_action_points=current_action_points-1 where id=v_defender.id;
 update public.combat_action_logs set result=v_result,
  detail=case when v_result='counter_opportunity' then '防禦成功，取得反擊機會。'
              when v_result='defended' then '玩家主動防禦成功。'
              else '玩家主動防禦失敗，攻擊命中；等待傷害結算。' end,
  reaction_action_point_cost=1,
  roll_data=coalesce(roll_data,'{}'::jsonb)||jsonb_build_object('defense_mode','player_reaction',
   'reaction',p_reaction,'defense_attribute',p_defense_attribute,'defense_d20',v_roll,
   'defense_attribute_value',v_attr,'defense_attribute_modifier',v_mod,'defense_total',v_total,
   'defense_success',v_success,'defender_ap_cost',1)
 where id=v_req.action_log_id;
 insert into public.combat_action_logs(encounter_id,round_number,actor_character_id,target_character_id,
  action_type,result,roll_data,detail,performed_by,action_point_cost,reaction_action_point_cost)
 values(v_req.encounter_id,v_enc.round_number,v_req.defender_character_id,v_req.attacker_character_id,
  'defense',case when v_success then 'success' else 'failed' end,
  jsonb_build_object('source_attack_log_id',v_req.action_log_id,'reaction',p_reaction,
   'attribute',p_defense_attribute,'d20',v_roll,'attribute_value',v_attr,'attribute_modifier',v_mod,
   'total',v_total,'against_attack_total',v_attack_total,'success',v_success,'server_calculated',true),
  case when v_success then '主動防禦成功。' else '主動防禦失敗。' end,v_user,0,1) returning id into v_def_log;
 update public.combat_defense_requests set status='resolved',reaction=p_reaction,
  defense_attribute=p_defense_attribute,defense_roll=v_roll,defense_total=v_total,
  defense_success=v_success,resolved_by=v_user,resolved_at=now() where id=v_req.id;
 return jsonb_build_object('success',true,'request_id',v_req.id,'action_log_id',v_req.action_log_id,
  'defense_log_id',v_def_log,'reaction',p_reaction,'d20',v_roll,'attribute_modifier',v_mod,
  'defense_total',v_total,'attack_total',v_attack_total,'success',v_success,
  'result',v_result,'remaining_ap',v_defender.current_action_points-1);
end;
$function$;

revoke all on function private.submit_combat_pvp_attack(uuid,uuid,uuid,text,text) from public,anon,authenticated;
grant execute on function private.resolve_combat_player_defense(uuid,text,text) to authenticated;
create or replace function public.resolve_combat_player_defense(uuid,text,text)
returns jsonb language sql security invoker set search_path=''
as $function$ select private.resolve_combat_player_defense($1,$2,$3); $function$;
revoke all on function public.resolve_combat_player_defense(uuid,text,text) from public,anon;
grant execute on function public.resolve_combat_player_defense(uuid,text,text) to authenticated;

-- Route player attacks against other player-owned characters into the pending
-- defense workflow; GM attacks and NPC attacks retain the existing resolver.
do $patch$
declare v_def text; v_old text; v_new text;
begin
 select pg_get_functiondef('private.resolve_combat_attack_trusted(uuid,uuid,uuid,text,text,text,text,text)'::regprocedure) into v_def;
 v_old := $old$ select owner_id into v_target_owner
 from public.characters where id=p_target_character_id;
 if not v_is_gm and v_target_owner is not null and v_target_owner<>v_user then
  raise exception '此目標由其他玩家操作；玩家對玩家攻擊必須交由本場 GM 處理，待玩家防禦反應流程完成後再開放直接結算。';
 end if;$old$;
 v_new := $new$ select owner_id into v_target_owner
 from public.characters where id=p_target_character_id;
 if not v_is_gm and v_target_owner is not null and v_target_owner<>v_user then
  return private.submit_combat_pvp_attack(p_encounter_id,p_actor_character_id,p_target_character_id,p_attack_attribute,p_technique_id);
 end if;$new$;
 if position(v_old in v_def)=0 then
  if position('private.submit_combat_pvp_attack' in v_def)>0 then return; end if;
  raise exception '可信攻擊函式內容與預期不符，未修改。';
 end if;
 execute replace(v_def,v_old,v_new);
end
$patch$;

do $$
begin
 if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='combat_defense_requests') then
  alter publication supabase_realtime add table public.combat_defense_requests;
 end if;
end $$;

-- Defense reactions include the defender's currently equipped defense bonuses.
do $$
declare v_def text; v_old text; v_new text;
begin
 select pg_get_functiondef('private.resolve_combat_player_defense(uuid,text,text)'::regprocedure) into v_def;
 v_old := $old$v_mod:=floor((v_attr-10)/2)::integer;
 v_roll:=private.ir_secure_d20();
 v_total:=v_roll+v_mod;$old$;
 v_new := $new$v_mod:=floor((v_attr-10)/2)::integer;
 select coalesce(sum(i.defense_bonus),0)::integer into v_armor_bonus
 from public.character_equipment ce
 join public.character_inventory ci on ci.id=ce.inventory_item_id
 join public.items i on i.id=ci.item_id
 where ce.character_id=v_req.defender_character_id and ci.status='active' and i.status='published';
 v_roll:=private.ir_secure_d20();
 v_total:=v_roll+v_mod+v_armor_bonus;$new$;
 if position(v_old in v_def)=0 then
  if position('v_total:=v_roll+v_mod+v_armor_bonus;' in v_def)>0 then return; end if;
  raise exception 'Cannot locate defense roll calculation block.';
 end if;
 execute replace(v_def,v_old,v_new);
end $$;
revoke all on function private.resolve_combat_player_defense(uuid,text,text) from public,anon;
grant execute on function private.resolve_combat_player_defense(uuid,text,text) to authenticated;

-- Null-safe ownership checks: NULL owner_id must never authorize an NPC as a player character.
do $ownership_patch$
declare v_def text;
begin
 select pg_get_functiondef('private.resolve_combat_attack_trusted(uuid,uuid,uuid,text,text,text,text,text)'::regprocedure) into v_def;
 v_def:=replace(v_def,
  'if not v_is_gm and v_owner<>v_user then raise exception ''玩家只能操作自己擁有的角色。''; end if;',
  'if not v_is_gm and v_owner is distinct from v_user then raise exception ''玩家只能操作自己擁有的角色。''; end if;');
 execute v_def;
 select pg_get_functiondef('private.submit_combat_pvp_attack(uuid,uuid,uuid,text,text)'::regprocedure) into v_def;
 v_def:=replace(v_def,
  'if not found or v_owner<>v_user then raise exception ''玩家只能使用自己擁有的角色。''; end if;',
  'if not found or v_owner is distinct from v_user then raise exception ''玩家只能使用自己擁有的角色。''; end if;');
 execute v_def;
 select pg_get_functiondef('private.resolve_combat_player_defense(uuid,text,text)'::regprocedure) into v_def;
 v_def:=replace(v_def,
  'if not found or not(v_owner=v_user or v_enc.gm_id=v_user or v_role in (''admin'',''super_admin'')) then',
  'if not found or (v_owner is distinct from v_user and v_enc.gm_id is distinct from v_user and v_role not in (''admin'',''super_admin'')) then');
 execute v_def;
end
$ownership_patch$;
