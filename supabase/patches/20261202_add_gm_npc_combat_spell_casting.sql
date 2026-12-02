-- GM-authorized spell casting for ownerless NPCs in an active combat encounter.
-- Player-owned characters must continue using cast_character_spell as their owner.
create or replace function private.ir_cast_npc_combat_spell(
  p_encounter_id uuid,
  p_character_id uuid,
  p_spell_id text,
  p_action_point_cost integer default 2
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := auth.uid();
  v_role text;
  v_enc public.combat_encounters%rowtype;
  v_character public.characters%rowtype;
  v_part public.combat_participants%rowtype;
  v_spell public.spells%rowtype;
  v_derived jsonb;
  v_current_mp numeric;
  v_max_mp numeric;
  v_after numeric;
  v_log_id uuid;
  v_action_log uuid;
begin
  if v_user is null then raise exception '請先登入。'; end if;
  select role::text into v_role from public.profiles where id=v_user;
  select * into v_enc from public.combat_encounters
    where id=p_encounter_id and status='active' for update;
  if not found then raise exception '找不到進行中的戰鬥。'; end if;
  if not (v_enc.gm_id=v_user or v_role in ('admin','super_admin')) then
    raise exception '只有此場戰鬥的 GM 或管理員可以操作 NPC。';
  end if;

  select * into v_character from public.characters
    where id=p_character_id and is_npc=true and owner_id is null and status='active'
    for update;
  if not found then raise exception '找不到有效的 GM 管理 NPC。'; end if;
  if private.character_is_dead(p_character_id) then raise exception '死亡 NPC 無法施法。'; end if;
  if private.character_is_incapacitated(p_character_id) then raise exception '失能 NPC 無法施法。'; end if;
  perform private.ir_assert_character_action_allowed(p_character_id,'spellcasting');

  select * into v_part from public.combat_participants
    where encounter_id=p_encounter_id and character_id=p_character_id and is_active
    for update;
  if not found then raise exception 'NPC 不是此場戰鬥的有效參戰者。'; end if;
  if v_part.turn_order<>v_enc.active_turn_index then raise exception '目前不是此 NPC 的行動回合。'; end if;
  if p_action_point_cost is null or p_action_point_cost<0 or p_action_point_cost>20 then
    raise exception '施法 AP 消耗必須介於 0 至 20。';
  end if;
  if v_part.current_action_points<p_action_point_cost then
    raise exception 'AP 不足：需要 %，目前剩餘 %。',p_action_point_cost,v_part.current_action_points;
  end if;

  if not exists(select 1 from public.character_spells cs
    where cs.character_id=p_character_id and cs.spell_id=p_spell_id and cs.status='active') then
    raise exception 'NPC 尚未學會此法術，或法術已失效。';
  end if;
  select * into v_spell from public.spells where id=p_spell_id and status='published';
  if not found then raise exception '法術不存在或尚未發布。'; end if;
  if v_spell.mp_cost_review_required then raise exception '此法術 MP 消耗待核對，暫停自動施放。'; end if;
  if v_spell.mp_cost is null or v_spell.mp_cost<0 then raise exception '此法術沒有可自動扣除的固定 MP 消耗。'; end if;

  v_derived:=coalesce(v_character.character_data->'derived_stats','{}'::jsonb);
  v_current_mp:=coalesce(nullif(v_derived->>'current_mp','')::numeric,
    nullif(v_derived->>'max_mp','')::numeric,nullif(v_derived->'MP'->>'value','')::numeric,0);
  v_max_mp:=coalesce(nullif(v_derived->>'max_mp','')::numeric,
    nullif(v_derived->'MP'->>'value','')::numeric,v_current_mp);
  if v_current_mp<v_spell.mp_cost then raise exception 'MP 不足：需要 %，目前只有 %。',v_spell.mp_cost,v_current_mp; end if;
  v_after:=v_current_mp-v_spell.mp_cost;

  update public.characters
  set character_data=jsonb_set(coalesce(character_data,'{}'::jsonb),'{derived_stats,current_mp}',to_jsonb(v_after),true),
      updated_at=now()
  where id=p_character_id;
  update public.combat_participants
  set current_action_points=current_action_points-p_action_point_cost
  where id=v_part.id;

  insert into public.spell_cast_logs(
    character_id,spell_id,caster_id,mp_cost,mp_before,mp_after,encounter_id,action_point_cost
  ) values(
    p_character_id,p_spell_id,v_user,v_spell.mp_cost,v_current_mp,v_after,p_encounter_id,p_action_point_cost
  ) returning id into v_log_id;

  insert into public.combat_action_logs(
    encounter_id,round_number,actor_character_id,action_type,result,detail,performed_by,action_point_cost
  ) values(
    p_encounter_id,v_enc.round_number,p_character_id,'spellcasting','submitted',
    'GM 施放 NPC 法術：'||v_spell.name||'；施法紀錄：'||v_log_id::text,
    v_user,p_action_point_cost
  ) returning id into v_action_log;
  update public.spell_cast_logs set combat_action_log_id=v_action_log where id=v_log_id;

  return jsonb_build_object(
    'success',true,'spell_id',p_spell_id,'spell_name',v_spell.name,
    'mp_cost',v_spell.mp_cost,'mp_before',v_current_mp,'mp_after',v_after,'max_mp',v_max_mp,
    'log_id',v_log_id,'encounter_id',p_encounter_id,'action_point_cost',p_action_point_cost,
    'action_points_remaining',v_part.current_action_points-p_action_point_cost
  );
end;
$function$;

revoke all on function private.ir_cast_npc_combat_spell(uuid,uuid,text,integer) from public,anon;
grant execute on function private.ir_cast_npc_combat_spell(uuid,uuid,text,integer) to authenticated;

create or replace function public.cast_npc_combat_spell(
  p_encounter_id uuid,
  p_character_id uuid,
  p_spell_id text,
  p_action_point_cost integer default 2
) returns jsonb
language sql
set search_path = ''
as $function$
  select private.ir_cast_npc_combat_spell(p_encounter_id,p_character_id,p_spell_id,p_action_point_cost);
$function$;
revoke all on function public.cast_npc_combat_spell(uuid,uuid,text,integer) from public,anon;
grant execute on function public.cast_npc_combat_spell(uuid,uuid,text,integer) to authenticated;
