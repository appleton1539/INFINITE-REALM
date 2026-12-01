-- Keep per-round control-effect resistance on the same CSPRNG-backed D20 path
-- as combat attacks and counterattacks.
create or replace function private.advance_combat_turn(p_encounter_id uuid)
 returns jsonb
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  v_user uuid:=auth.uid();
  v_role text;
  v_enc public.combat_encounters%rowtype;
  v_count integer;
  v_next integer;
  v_round integer;
  v_character uuid;
  v_seconds integer;
  v_effect record;
  v_tick_count integer:=0;
begin
  if v_user is null then raise exception '請先登入。'; end if;
  select role::text into v_role from public.profiles where id=v_user;

  select * into v_enc from public.combat_encounters where id=p_encounter_id for update;
  if not found or not (v_enc.gm_id=v_user or v_role in ('admin','super_admin')) then
    raise exception '找不到戰鬥或沒有管理權限。';
  end if;
  if v_enc.status<>'active' then raise exception '戰鬥尚未開始或已結束。'; end if;

  select count(*) into v_count
  from public.combat_participants cp
  where cp.encounter_id=p_encounter_id
    and cp.is_active
    and not private.character_is_dead(cp.character_id);

  if v_count<1 then
    raise exception '所有有效參戰角色皆已正式死亡，請由 GM 結束戰鬥或處理戰鬥結果。';
  end if;

  v_next:=null;
  select cp.turn_order into v_next
  from public.combat_participants cp
  where cp.encounter_id=p_encounter_id
    and cp.is_active
    and cp.turn_order>v_enc.active_turn_index
    and not private.character_is_dead(cp.character_id)
  order by cp.turn_order
  limit 1;

  v_round:=v_enc.round_number;
  v_seconds:=v_enc.elapsed_game_seconds;

  if v_next is null then
    select min(cp.turn_order) into v_next
    from public.combat_participants cp
    where cp.encounter_id=p_encounter_id
      and cp.is_active
      and not private.character_is_dead(cp.character_id);

    v_round:=v_round+1;
    v_seconds:=v_seconds+6;

    for v_effect in
      select e.id,e.effect_type,e.character_id
      from public.character_effects e
      join public.combat_participants cp
        on cp.character_id=e.character_id
       and cp.encounter_id=p_encounter_id
       and cp.is_active
      where e.status='active'
        and e.last_tick_round<v_round
        and not private.character_is_dead(e.character_id)
      order by e.created_at,e.id
    loop
      if v_effect.effect_type='control' then
        perform private.resist_character_control(v_effect.id,v_round,private.ir_secure_d20());
      else
        perform private.tick_character_effect(v_effect.id,v_round);
      end if;
      v_tick_count:=v_tick_count+1;
    end loop;
  end if;

  select cp.character_id into v_character
  from public.combat_participants cp
  where cp.encounter_id=p_encounter_id
    and cp.is_active
    and cp.turn_order=v_next
    and not private.character_is_dead(cp.character_id);

  update public.combat_participants
  set current_action_points=max_action_points
  where encounter_id=p_encounter_id
    and is_active
    and turn_order=v_next
    and not private.character_is_dead(character_id);

  update public.combat_encounters
  set active_turn_index=v_next,
      round_number=v_round,
      elapsed_game_seconds=v_seconds,
      updated_at=now()
  where id=p_encounter_id;

  return jsonb_build_object(
    'success',true,
    'round_number',v_round,
    'active_turn_index',v_next,
    'active_character_id',v_character,
    'elapsed_game_seconds',v_seconds,
    'round_duration_seconds',6,
    'effects_ticked',v_tick_count,
    'dead_participants_skipped',true
  );
end;
$function$;
