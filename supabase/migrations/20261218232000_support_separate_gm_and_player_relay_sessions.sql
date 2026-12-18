-- A single authenticated account may hold separate GM and player Relay sessions
-- in a developer test instance. The token, not the account's highest role, selects
-- the active Relay perspective.

alter table private.ai_relay_sessions
  add column if not exists session_role text not null default 'gm'
  check (session_role in ('gm','player'));

create or replace function private.ir_issue_ai_relay_session_as(
  p_instance_id uuid,
  p_user_id uuid,
  p_session_role text,
  p_expires_hours integer default 24
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_instance public.instances%rowtype;
  v_member public.instance_members%rowtype;
  v_token text;
  v_session_id uuid;
  v_expires timestamptz;
begin
  if v_actor is null then raise exception 'Authentication required' using errcode='42501'; end if;
  if p_instance_id is null or p_user_id is null
     or p_session_role not in ('gm','player') then
    raise exception 'Instance, user and session role are required' using errcode='22023';
  end if;
  if p_expires_hours is null or p_expires_hours < 1 or p_expires_hours > 168 then
    raise exception 'Expiry must be between 1 and 168 hours' using errcode='22023';
  end if;

  select * into v_instance from public.instances where id=p_instance_id for share;
  if not found or v_instance.gm_id <> v_actor then
    raise exception 'Only the instance GM can issue Relay sessions' using errcode='42501';
  end if;

  if p_session_role = 'gm' then
    if p_user_id <> v_instance.gm_id then
      raise exception 'GM sessions can only be issued to the instance GM' using errcode='42501';
    end if;
    if v_instance.status <> 'active'
       and not (v_instance.status='recruiting' and v_instance.test_mode=true) then
      raise exception 'GM Relay sessions are unavailable in this instance state' using errcode='22023';
    end if;
  else
    if p_user_id <> v_actor then
      raise exception 'Player perspective sessions in developer tests can only be issued to the signed-in GM account' using errcode='42501';
    end if;
    if not (
      v_instance.status='active'
      or (v_instance.status='recruiting' and v_instance.test_mode=true)
    ) then
      raise exception 'Player Relay sessions require an active instance or a recruiting developer test' using errcode='22023';
    end if;
    select * into v_member from public.instance_members
    where instance_id=p_instance_id and user_id=p_user_id
      and member_role='player' and status='approved'
    limit 1;
    if not found then
      raise exception 'Select a temporary test character and obtain an approved player seat before issuing a player session' using errcode='42501';
    end if;
  end if;

  update private.ai_relay_sessions
    set revoked_at=now()
    where instance_id=p_instance_id and user_id=p_user_id
      and session_role=p_session_role and revoked_at is null;

  v_token := encode(extensions.gen_random_bytes(32),'hex');
  v_expires := now() + make_interval(hours => p_expires_hours);
  insert into private.ai_relay_sessions(
    instance_id,user_id,token_hash,token_hint,issued_by,expires_at,session_role
  )
  values(
    p_instance_id,p_user_id,extensions.digest(v_token,'sha256'),
    left(v_token,8),v_actor,v_expires,p_session_role
  )
  returning id into v_session_id;

  return jsonb_build_object(
    'ok',true,'session_id',v_session_id,'user_id',p_user_id,
    'member_role',p_session_role,'token',v_token,'token_hint',left(v_token,8),
    'expires_at',v_expires
  );
end;
$function$;

revoke all on function private.ir_issue_ai_relay_session_as(uuid,uuid,text,integer) from public,anon;
grant execute on function private.ir_issue_ai_relay_session_as(uuid,uuid,text,integer) to authenticated;

create or replace function public.issue_ai_relay_session_as(
  p_instance_id uuid,
  p_user_id uuid,
  p_session_role text,
  p_expires_hours integer default 24
)
returns jsonb
language sql
security invoker
set search_path = ''
as $function$
  select private.ir_issue_ai_relay_session_as(
    p_instance_id,p_user_id,p_session_role,p_expires_hours
  );
$function$;

revoke all on function public.issue_ai_relay_session_as(uuid,uuid,text,integer) from public,anon;
grant execute on function public.issue_ai_relay_session_as(uuid,uuid,text,integer) to authenticated;

create or replace function private.ir_validate_ai_relay_session(p_instance_id uuid, p_token text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_session private.ai_relay_sessions%rowtype;
  v_instance public.instances%rowtype;
begin
  if v_actor is null or p_instance_id is null or p_token is null
     or length(p_token) <> 64 or p_token !~ '^[0-9a-f]{64}$' then
    return jsonb_build_object('ok',false);
  end if;

  select * into v_instance from public.instances
  where id=p_instance_id
    and (
      status='active'
      or (status='recruiting' and test_mode=true and gm_id=v_actor)
    );
  if not found then return jsonb_build_object('ok',false); end if;

  update private.ai_relay_sessions s
    set last_used_at=now()
    where s.instance_id=p_instance_id and s.user_id=v_actor
      and s.token_hash=extensions.digest(p_token,'sha256')
      and s.revoked_at is null and s.expires_at > now()
    returning s.* into v_session;
  if not found then return jsonb_build_object('ok',false); end if;

  if v_session.session_role='gm' then
    if v_actor <> v_instance.gm_id then
      update private.ai_relay_sessions set revoked_at=now() where id=v_session.id;
      return jsonb_build_object('ok',false);
    end if;
  elsif v_session.session_role='player' then
    if not (
      v_instance.status='active'
      or (v_instance.status='recruiting' and v_instance.test_mode=true)
    ) or not exists (
      select 1 from public.instance_members m
      where m.instance_id=p_instance_id and m.user_id=v_actor
        and m.member_role='player' and m.status='approved'
    ) then
      update private.ai_relay_sessions set revoked_at=now() where id=v_session.id;
      return jsonb_build_object('ok',false);
    end if;
  else
    update private.ai_relay_sessions set revoked_at=now() where id=v_session.id;
    return jsonb_build_object('ok',false);
  end if;

  return jsonb_build_object(
    'ok',true,'user_id',v_actor,'member_role',v_session.session_role,
    'session_id',v_session.id
  );
end;
$function$;
