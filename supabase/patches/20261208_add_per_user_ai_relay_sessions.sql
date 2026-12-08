-- Per-user, per-instance revocable GM AI Relay credentials.
-- The raw token is returned once at issuance; only its SHA-256 hash is stored.
create table if not exists private.ai_relay_sessions (
  id uuid primary key default gen_random_uuid(),
  instance_id uuid not null references public.instances(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  token_hash bytea not null unique,
  token_hint text not null check (token_hint ~ '^[0-9a-f]{8}$'),
  issued_by uuid not null references auth.users(id),
  expires_at timestamptz not null,
  revoked_at timestamptz,
  last_used_at timestamptz,
  created_at timestamptz not null default now(),
  constraint ai_relay_sessions_expiry_check check (expires_at > created_at)
);
create index if not exists ai_relay_sessions_user_instance_idx
  on private.ai_relay_sessions(instance_id,user_id,expires_at desc)
  where revoked_at is null;
alter table private.ai_relay_sessions enable row level security;
revoke all on table private.ai_relay_sessions from public, anon, authenticated;

create or replace function private.ir_issue_ai_relay_session(p_instance_id uuid,p_user_id uuid,p_expires_hours integer default 24)
returns jsonb language plpgsql security definer set search_path = ''
as $function$
declare
  v_actor uuid := auth.uid(); v_instance public.instances%rowtype;
  v_member public.instance_members%rowtype; v_token text; v_session_id uuid;
  v_expires timestamptz; v_role text;
begin
  if v_actor is null then raise exception 'Authentication required' using errcode='42501'; end if;
  if p_instance_id is null or p_user_id is null then raise exception 'Instance and user are required' using errcode='22023'; end if;
  if p_expires_hours is null or p_expires_hours < 1 or p_expires_hours > 168 then
    raise exception 'Expiry must be between 1 and 168 hours' using errcode='22023';
  end if;
  select * into v_instance from public.instances where id=p_instance_id for share;
  if not found or v_instance.gm_id <> v_actor or v_instance.status <> 'active' then
    raise exception 'Only the GM of an active instance can issue relay sessions' using errcode='42501';
  end if;
  if p_user_id = v_instance.gm_id then v_role := 'gm';
  else
    select * into v_member from public.instance_members where instance_id=p_instance_id
      and user_id=p_user_id and member_role='player' and status='approved' limit 1;
    if not found then raise exception 'Target is not an approved player in this instance' using errcode='42501'; end if;
    v_role := 'player';
  end if;
  update private.ai_relay_sessions set revoked_at=now()
    where instance_id=p_instance_id and user_id=p_user_id and revoked_at is null;
  v_token := encode(extensions.gen_random_bytes(32),'hex');
  v_expires := now() + make_interval(hours => p_expires_hours);
  insert into private.ai_relay_sessions(instance_id,user_id,token_hash,token_hint,issued_by,expires_at)
    values(p_instance_id,p_user_id,extensions.digest(v_token,'sha256'),left(v_token,8),v_actor,v_expires)
    returning id into v_session_id;
  return jsonb_build_object('ok',true,'session_id',v_session_id,'user_id',p_user_id,
    'member_role',v_role,'token',v_token,'token_hint',left(v_token,8),'expires_at',v_expires);
end;
$function$;

create or replace function private.ir_revoke_ai_relay_session(p_instance_id uuid,p_session_id uuid)
returns jsonb language plpgsql security definer set search_path = ''
as $function$
declare v_actor uuid := auth.uid(); v_count integer;
begin
  if v_actor is null then raise exception 'Authentication required' using errcode='42501'; end if;
  if not exists(select 1 from public.instances i where i.id=p_instance_id and i.gm_id=v_actor and i.status='active') then
    raise exception 'Only the GM of an active instance can revoke relay sessions' using errcode='42501';
  end if;
  update private.ai_relay_sessions set revoked_at=coalesce(revoked_at,now())
    where id=p_session_id and instance_id=p_instance_id and revoked_at is null;
  get diagnostics v_count = row_count;
  return jsonb_build_object('ok',v_count=1,'revoked',v_count=1);
end;
$function$;

create or replace function private.ir_validate_ai_relay_session(p_instance_id uuid,p_token text)
returns jsonb language plpgsql security definer set search_path = ''
as $function$
declare v_actor uuid := auth.uid(); v_session private.ai_relay_sessions%rowtype;
  v_instance public.instances%rowtype; v_role text;
begin
  if v_actor is null or p_instance_id is null or p_token is null or length(p_token) <> 64
     or p_token !~ '^[0-9a-f]{64}$' then return jsonb_build_object('ok',false); end if;
  select * into v_instance from public.instances where id=p_instance_id and status='active';
  if not found then return jsonb_build_object('ok',false); end if;
  update private.ai_relay_sessions s set last_used_at=now()
    where s.instance_id=p_instance_id and s.user_id=v_actor
      and s.token_hash=extensions.digest(p_token,'sha256')
      and s.revoked_at is null and s.expires_at > now()
    returning s.* into v_session;
  if not found then return jsonb_build_object('ok',false); end if;
  if v_actor = v_instance.gm_id then v_role := 'gm';
  elsif exists(select 1 from public.instance_members m where m.instance_id=p_instance_id
      and m.user_id=v_actor and m.member_role='player' and m.status='approved') then v_role := 'player';
  else
    update private.ai_relay_sessions set revoked_at=now() where id=v_session.id;
    return jsonb_build_object('ok',false);
  end if;
  return jsonb_build_object('ok',true,'user_id',v_actor,'member_role',v_role,'session_id',v_session.id);
end;
$function$;

create or replace function public.issue_ai_relay_session(p_instance_id uuid,p_user_id uuid,p_expires_hours integer default 24)
returns jsonb language sql security invoker set search_path = ''
as $function$ select private.ir_issue_ai_relay_session(p_instance_id,p_user_id,p_expires_hours); $function$;
create or replace function public.revoke_ai_relay_session(p_instance_id uuid,p_session_id uuid)
returns jsonb language sql security invoker set search_path = ''
as $function$ select private.ir_revoke_ai_relay_session(p_instance_id,p_session_id); $function$;
create or replace function public.validate_ai_relay_session(p_instance_id uuid,p_token text)
returns jsonb language sql security invoker set search_path = ''
as $function$ select private.ir_validate_ai_relay_session(p_instance_id,p_token); $function$;

revoke all on function private.ir_issue_ai_relay_session(uuid,uuid,integer) from public,anon,authenticated;
revoke all on function private.ir_revoke_ai_relay_session(uuid,uuid) from public,anon,authenticated;
revoke all on function private.ir_validate_ai_relay_session(uuid,text) from public,anon,authenticated;
grant execute on function private.ir_issue_ai_relay_session(uuid,uuid,integer) to authenticated;
grant execute on function private.ir_revoke_ai_relay_session(uuid,uuid) to authenticated;
grant execute on function private.ir_validate_ai_relay_session(uuid,text) to authenticated;
revoke all on function public.issue_ai_relay_session(uuid,uuid,integer) from public,anon;
revoke all on function public.revoke_ai_relay_session(uuid,uuid) from public,anon;
revoke all on function public.validate_ai_relay_session(uuid,text) from public,anon;
grant execute on function public.issue_ai_relay_session(uuid,uuid,integer) to authenticated;
grant execute on function public.revoke_ai_relay_session(uuid,uuid) to authenticated;
grant execute on function public.validate_ai_relay_session(uuid,text) to authenticated;
