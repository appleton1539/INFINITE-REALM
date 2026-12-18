-- Allow the test-instance GM to preflight the selected script and model before the instance starts.
-- Player Relay sessions remain unavailable until the instance is active.

create or replace function private.ir_issue_ai_relay_session(
  p_instance_id uuid,
  p_user_id uuid,
  p_expires_hours integer default 24
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_instance public.instances%rowtype;
  v_member public.instance_members%rowtype;
  v_token text;
  v_session_id uuid;
  v_expires timestamptz;
  v_role text;
begin
  if v_actor is null then raise exception 'Authentication required' using errcode='42501'; end if;
  if p_instance_id is null or p_user_id is null then raise exception 'Instance and user are required' using errcode='22023'; end if;
  if p_expires_hours is null or p_expires_hours < 1 or p_expires_hours > 168 then
    raise exception 'Expiry must be between 1 and 168 hours' using errcode='22023';
  end if;

  select * into v_instance from public.instances where id=p_instance_id for share;
  if not found or v_instance.gm_id <> v_actor then
    raise exception 'Only the instance GM can issue relay sessions' using errcode='42501';
  end if;

  if v_instance.status <> 'active'
     and not (v_instance.status = 'recruiting' and v_instance.test_mode = true and p_user_id = v_instance.gm_id) then
    raise exception 'Pre-start relay sessions are limited to the GM of a recruiting developer-test instance' using errcode='42501';
  end if;

  if p_user_id = v_instance.gm_id then
    v_role := 'gm';
  else
    if v_instance.status <> 'active' then
      raise exception 'Player Relay sessions can only be issued after the instance starts' using errcode='42501';
    end if;
    select * into v_member from public.instance_members
      where instance_id=p_instance_id and user_id=p_user_id
        and member_role='player' and status='approved'
      limit 1;
    if not found then raise exception 'Target is not an approved player in this instance' using errcode='42501'; end if;
    v_role := 'player';
  end if;

  update private.ai_relay_sessions
    set revoked_at=now()
    where instance_id=p_instance_id and user_id=p_user_id and revoked_at is null;

  v_token := encode(extensions.gen_random_bytes(32),'hex');
  v_expires := now() + make_interval(hours => p_expires_hours);
  insert into private.ai_relay_sessions(instance_id,user_id,token_hash,token_hint,issued_by,expires_at)
    values(p_instance_id,p_user_id,extensions.digest(v_token,'sha256'),left(v_token,8),v_actor,v_expires)
    returning id into v_session_id;
  return jsonb_build_object(
    'ok',true,'session_id',v_session_id,'user_id',p_user_id,
    'member_role',v_role,'token',v_token,'token_hint',left(v_token,8),
    'expires_at',v_expires
  );
end;
$function$;

create or replace function private.ir_validate_ai_relay_session(p_instance_id uuid, p_token text)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_session private.ai_relay_sessions%rowtype;
  v_instance public.instances%rowtype;
  v_role text;
begin
  if v_actor is null or p_instance_id is null or p_token is null or length(p_token) <> 64
     or p_token !~ '^[0-9a-f]{64}$' then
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

  if v_actor = v_instance.gm_id then
    v_role := 'gm';
  elsif v_instance.status='active' and exists(
      select 1 from public.instance_members m
      where m.instance_id=p_instance_id and m.user_id=v_actor
        and m.member_role='player' and m.status='approved'
    ) then
    v_role := 'player';
  else
    update private.ai_relay_sessions set revoked_at=now() where id=v_session.id;
    return jsonb_build_object('ok',false);
  end if;

  return jsonb_build_object('ok',true,'user_id',v_actor,'member_role',v_role,'session_id',v_session.id);
end;
$function$;

create or replace function private.ir_revoke_ai_relay_session(p_instance_id uuid, p_session_id uuid)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_count integer;
begin
  if v_actor is null then raise exception 'Authentication required' using errcode='42501'; end if;
  if not exists(
    select 1 from public.instances i
    where i.id=p_instance_id and i.gm_id=v_actor
      and (
        i.status='active'
        or (i.status='recruiting' and i.test_mode=true)
      )
  ) then
    raise exception 'Only the GM of an active instance or recruiting developer-test instance can revoke relay sessions' using errcode='42501';
  end if;
  update private.ai_relay_sessions
    set revoked_at=coalesce(revoked_at,now())
    where id=p_session_id and instance_id=p_instance_id and revoked_at is null;
  get diagnostics v_count = row_count;
  return jsonb_build_object('ok',v_count=1,'revoked',v_count=1);
end;
$function$;

create or replace function public.get_ai_story_preview_context(p_instance_id uuid, p_user_id uuid)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_instance public.instances%rowtype;
  v_entry public.entries%rowtype;
  v_version public.entry_versions%rowtype;
  v_gm_context jsonb;
begin
  if p_instance_id is null or p_user_id is null then
    raise exception '缺少副本或使用者識別。' using errcode='22023';
  end if;

  select * into v_instance
  from public.instances i
  where i.id=p_instance_id
    and i.gm_id=p_user_id
    and i.test_mode=true
    and i.status in ('draft','recruiting');
  if not found then
    raise exception '只有尚未開始的開發者測試副本 GM 可以預覽劇本。' using errcode='42501';
  end if;

  select * into v_entry from public.entries e
  where e.id=v_instance.scenario_entry_id
    and e.category='scripts'::public.ir_category;
  if not found then raise exception '副本尚未綁定劇本條目。' using errcode='22023'; end if;

  select ev.* into v_version
  from public.entry_versions ev
  where ev.entry_id=v_instance.scenario_entry_id
    and ev.status in ('draft'::public.ir_status,'review'::public.ir_status,'published'::public.ir_status)
  order by ev.published_at desc nulls last, ev.created_at desc
  limit 1;
  if not found then raise exception '找不到可供預覽的劇本版本。' using errcode='22023'; end if;

  select s.gm_context into v_gm_context
  from public.scenario_gm_secrets s
  where s.version_id=v_version.id;
  if not found then
    raise exception '劇本版本缺少獨立 GM 私有資料，拒絕使用公開資料代替。' using errcode='22023';
  end if;

  return jsonb_build_object(
    'status','story_preview_context_loaded',
    'instance',jsonb_build_object('id',v_instance.id,'title',v_instance.title),
    'scenario',jsonb_build_object(
      'entry_id',v_entry.id,'title',v_entry.title,'summary',v_entry.summary,
      'version_id',v_version.id,'version_label',v_version.version_label,
      'content_md',v_version.content_md,'structured_data',v_version.structured_data
    ),
    'gm_context',v_gm_context
  );
end;
$function$;

revoke all on function public.get_ai_story_preview_context(uuid,uuid) from public, anon, authenticated;
grant execute on function public.get_ai_story_preview_context(uuid,uuid) to service_role;
