-- INFINITE REALM: require player attack requests to reference a real attack log.
-- Applied to live Supabase on 2026-12-01.
-- Depends on the existing combat_action_requests / combat_action_logs schema.

alter table public.combat_action_requests
  add column if not exists resolved_action_log_id uuid
  references public.combat_action_logs(id) on delete set null;

create unique index if not exists combat_action_requests_resolved_log_uidx
  on public.combat_action_requests(resolved_action_log_id)
  where resolved_action_log_id is not null;

create or replace function private.ir_complete_combat_attack_request(
  p_request_id uuid,
  p_action_log_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_role text;
  v_request public.combat_action_requests%rowtype;
  v_enc public.combat_encounters%rowtype;
  v_log public.combat_action_logs%rowtype;
begin
  if v_user is null then raise exception '請先登入。'; end if;
  select role::text into v_role from public.profiles where id=v_user;

  select * into v_request
  from public.combat_action_requests
  where id=p_request_id
  for update;
  if not found then raise exception '找不到攻擊申請。'; end if;
  if v_request.status <> 'pending' then raise exception '此申請已經處理。'; end if;

  select * into v_enc
  from public.combat_encounters
  where id=v_request.encounter_id
  for update;
  if not found or not (v_enc.gm_id=v_user or v_role in ('admin','super_admin')) then
    raise exception '只有此場戰鬥 GM 或管理員可以完成攻擊申請。';
  end if;

  select * into v_log
  from public.combat_action_logs
  where id=p_action_log_id
  for update;
  if not found
     or v_log.encounter_id <> v_request.encounter_id
     or v_log.actor_character_id <> v_request.actor_character_id
     or v_log.target_character_id <> v_request.target_character_id
     or v_log.action_type <> 'attack'
     or v_log.performed_by <> v_user
     or v_log.created_at < v_request.created_at
     or v_log.result not in ('hit','miss','defended','counter_opportunity','hit_damage_applied') then
    raise exception '攻擊紀錄與申請不符，或不是由你完成的正式攻擊結算。';
  end if;

  update public.combat_action_requests
  set status='reviewed',
      reviewed_by=v_user,
      reviewed_at=now(),
      resolved_action_log_id=v_log.id
  where id=p_request_id;

  return jsonb_build_object('success',true,'request_id',p_request_id,'status','reviewed','action_log_id',v_log.id);
end;
$$;

revoke all on function private.ir_complete_combat_attack_request(uuid,uuid) from public,anon,authenticated;

create or replace function public.complete_combat_attack_request(p_request_id uuid,p_action_log_id uuid)
returns jsonb
language sql
security invoker
set search_path = ''
as $$
  select private.ir_complete_combat_attack_request(p_request_id,p_action_log_id);
$$;

revoke all on function public.complete_combat_attack_request(uuid,uuid) from public,anon;
grant execute on function public.complete_combat_attack_request(uuid,uuid) to authenticated;

create or replace function private.ir_review_combat_action_request(p_request_id uuid,p_status text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid:=auth.uid();
  v_role text;
  v_request public.combat_action_requests%rowtype;
  v_gm uuid;
begin
  if v_user is null then raise exception '請先登入。'; end if;
  if p_status not in ('rejected') then
    raise exception '攻擊申請只能直接駁回；標記完成必須附上正式攻擊紀錄。';
  end if;
  select role::text into v_role from public.profiles where id=v_user;
  select * into v_request from public.combat_action_requests where id=p_request_id for update;
  if not found then raise exception '找不到攻擊申請。'; end if;
  select gm_id into v_gm from public.combat_encounters where id=v_request.encounter_id;
  if not (v_gm=v_user or v_role in ('admin','super_admin')) then
    raise exception '只有該場戰鬥 GM 或管理員可以處理申請。';
  end if;
  if v_request.status<>'pending' then raise exception '此申請已經處理。'; end if;
  update public.combat_action_requests
  set status='rejected',reviewed_by=v_user,reviewed_at=now()
  where id=p_request_id;
  return jsonb_build_object('success',true,'request_id',p_request_id,'status','rejected');
end;
$$;
