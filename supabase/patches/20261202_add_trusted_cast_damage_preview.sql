-- INFINITE REALM: bind a read-only damage preview to a trusted cast and encounter target.
-- No damage, shield, HP, effect, or event writes occur.

create or replace function private.ir_preview_cast_spell_damage(
  p_cast_log_id uuid,
  p_target_character_id uuid
) returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $function$
declare
  v_user uuid := auth.uid();
  v_role text;
  v_log public.spell_cast_logs%rowtype;
  v_enc public.combat_encounters%rowtype;
  v_target jsonb;
  v_preview jsonb;
begin
  if v_user is null then raise exception '請先登入。'; end if;
  select role::text into v_role from public.profiles where id=v_user;
  if coalesce(v_role,'') not in ('gm','admin','super_admin') then
    raise exception '只有 GM 或管理員可以預覽法術傷害。';
  end if;

  select * into v_log from public.spell_cast_logs where id=p_cast_log_id;
  if not found then
    return jsonb_build_object('preview_only',true,'ready_for_execution',false,
      'blockers',jsonb_build_array('cast_log_not_found'));
  end if;
  if v_log.resolution_status <> 'success' or v_log.encounter_id is null then
    return jsonb_build_object('preview_only',true,'ready_for_execution',false,
      'blockers',jsonb_build_array('cast_must_be_successful_and_bound_to_encounter'));
  end if;

  select * into v_enc from public.combat_encounters where id=v_log.encounter_id;
  if not found or v_enc.status <> 'active' then
    return jsonb_build_object('preview_only',true,'ready_for_execution',false,
      'blockers',jsonb_build_array('encounter_not_active'));
  end if;
  if v_role not in ('admin','super_admin') and v_enc.gm_id <> v_user then
    raise exception '只有本場 GM 可以預覽此施法傷害。';
  end if;

  if not exists (select 1 from public.combat_participants cp
    where cp.encounter_id=v_enc.id and cp.character_id=v_log.character_id and cp.is_active) then
    return jsonb_build_object('preview_only',true,'ready_for_execution',false,
      'blockers',jsonb_build_array('caster_not_active_participant'));
  end if;
  if not exists (select 1 from public.combat_participants cp
    where cp.encounter_id=v_enc.id and cp.character_id=p_target_character_id and cp.is_active) then
    return jsonb_build_object('preview_only',true,'ready_for_execution',false,
      'blockers',jsonb_build_array('target_not_active_participant'));
  end if;

  select c.character_data into v_target
  from public.characters c where c.id=p_target_character_id for share;
  if not found or private.character_is_dead(p_target_character_id) then
    return jsonb_build_object('preview_only',true,'ready_for_execution',false,
      'blockers',jsonb_build_array('target_missing_or_dead'));
  end if;

  v_preview := private.ir_preview_spell_damage_runtime(v_log.spell_spec_snapshot,v_target);
  return v_preview || jsonb_build_object(
    'cast_log_id',p_cast_log_id,'spell_id',v_log.spell_id,
    'caster_character_id',v_log.character_id,'target_character_id',p_target_character_id,
    'encounter_id',v_enc.id,'target_bound_by_server',true,
    'preview_only',true,'ready_for_execution',false
  );
end;
$function$;

revoke all on function private.ir_preview_cast_spell_damage(uuid,uuid) from public, anon, authenticated;
