-- Enqueue AI Worker jobs from the trusted GM Relay only.
create unique index if not exists ai_worker_jobs_instance_idempotency_uidx
  on private.ai_worker_jobs (instance_id, idempotency_key)
  where idempotency_key is not null;

create or replace function public.ai_worker_enqueue_job(
  p_instance_id uuid,
  p_created_by uuid,
  p_job_type text,
  p_role text,
  p_context_scope text,
  p_payload jsonb,
  p_idempotency_key text
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_instance public.instances%rowtype;
  v_existing private.ai_worker_jobs%rowtype;
  v_job_id uuid;
begin
  if auth.role() <> 'service_role' then
    raise exception 'service_role_required' using errcode = '42501';
  end if;
  if p_instance_id is null or p_created_by is null
     or p_job_type not in ('narration','npc_dialogue','story_analysis','check_advice','review')
     or p_role not in ('primary_narrator','npc_dialogue','story_analyst','check_advisor','reviewer')
     or p_context_scope not in ('player_safe','gm_private')
     or jsonb_typeof(p_payload) <> 'object'
     or pg_catalog.octet_length(p_payload::text) > 65536
     or p_idempotency_key is null
     or p_idempotency_key !~ '^[A-Za-z0-9._:-]{8,160}$' then
    raise exception 'invalid_worker_job' using errcode = '22023';
  end if;

  select * into v_instance from public.instances where id = p_instance_id;
  if not found then raise exception 'instance_not_found' using errcode = 'P0002'; end if;
  if not (
    v_instance.status = 'active'
    or (v_instance.status = 'recruiting' and v_instance.test_mode = true)
  ) then
    raise exception 'instance_not_active' using errcode = '55000';
  end if;

  if not (
    p_created_by = v_instance.gm_id
    or exists (
      select 1 from public.instance_members m
      where m.instance_id = p_instance_id
        and m.user_id = p_created_by
        and m.member_role = 'player'
        and m.status = 'approved'
    )
  ) then
    raise exception 'instance_membership_required' using errcode = '42501';
  end if;
  if p_context_scope = 'gm_private' and p_created_by <> v_instance.gm_id then
    raise exception 'gm_private_context_requires_gm' using errcode = '42501';
  end if;

  insert into private.ai_worker_jobs (
    instance_id, job_type, role, context_scope, payload,
    status, idempotency_key, created_by
  ) values (
    p_instance_id, p_job_type, p_role, p_context_scope, p_payload,
    'queued', p_idempotency_key, p_created_by
  )
  on conflict (instance_id, idempotency_key) where idempotency_key is not null
  do nothing
  returning id into v_job_id;

  if v_job_id is null then
    select * into v_existing
    from private.ai_worker_jobs
    where instance_id = p_instance_id and idempotency_key = p_idempotency_key;
    if v_existing.job_type <> p_job_type
       or v_existing.role <> p_role
       or v_existing.context_scope <> p_context_scope then
      raise exception 'idempotency_key_conflict' using errcode = '23505';
    end if;
    return jsonb_build_object('status','already_queued','job_id',v_existing.id,'job_status',v_existing.status);
  end if;

  return jsonb_build_object('status','queued','job_id',v_job_id,'job_status','queued');
end;
$$;

revoke all on function public.ai_worker_enqueue_job(uuid,uuid,text,text,text,jsonb,text) from public, anon, authenticated;
grant execute on function public.ai_worker_enqueue_job(uuid,uuid,text,text,text,jsonb,text) to service_role;
