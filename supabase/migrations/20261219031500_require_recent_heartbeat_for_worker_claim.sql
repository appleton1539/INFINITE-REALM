-- A worker must have a recent heartbeat before it can claim queued work.
create or replace function public.ai_worker_claim_job(p_worker_id uuid, p_worker_token text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_job private.ai_worker_jobs%rowtype;
  v_lease_token text;
  v_now timestamptz := now();
begin
  if auth.role()<>'service_role' then
    raise exception 'Worker gateway only' using errcode='42501';
  end if;
  if not private.ir_validate_ai_worker_credential(p_worker_id,p_worker_token) then
    return jsonb_build_object('ok',false,'error','invalid_worker_credential');
  end if;
  with expired as (
    update private.ai_worker_jobs j
    set status=case when j.attempt_count>=j.max_attempts then 'failed' else 'queued' end,
        assigned_worker_id=null,lease_token_hash=null,lease_expires_at=null,updated_at=v_now
    where j.status='leased' and j.lease_expires_at<=v_now
    returning j.id,j.instance_id,j.status,j.attempt_count
  )
  insert into private.ai_worker_events(instance_id,job_id,worker_id,event_type,details)
  select e.instance_id,e.id,p_worker_id,
    case when e.status='failed' then 'job_failed' else 'job_reassigned' end,
    jsonb_build_object('reason','lease_expired','attempt_count',e.attempt_count)
  from expired e;

  select j.* into v_job
  from private.ai_worker_jobs j
  join private.ai_worker_instance_grants g
    on g.instance_id=j.instance_id and g.worker_id=p_worker_id and g.revoked_at is null
  join private.ai_workers w
    on w.id=g.worker_id and w.revoked_at is null
  join public.instances i on i.id=j.instance_id
  where j.status='queued'
    and w.last_seen_at >= v_now - interval '90 seconds'
    and j.role=any(g.allowed_roles)
    and (j.context_scope<>'gm_private' or g.can_access_gm_context=true)
    and (
      i.status='active'
      or (i.status='recruiting' and i.test_mode=true and w.owner_user_id=i.gm_id)
    )
    and (
      w.owner_user_id=i.gm_id
      or exists (
        select 1 from public.instance_members m
        where m.instance_id=i.id and m.user_id=w.owner_user_id
          and m.member_role='player' and m.status='approved'
      )
    )
  order by j.created_at,j.id
  for update of j skip locked
  limit 1;

  if not found then
    update private.ai_workers set last_seen_at=v_now,updated_at=v_now
    where id=p_worker_id and revoked_at is null;
    return jsonb_build_object('ok',true,'job',null);
  end if;

  v_lease_token := encode(extensions.gen_random_bytes(32),'hex');
  update private.ai_worker_jobs
  set status='leased',assigned_worker_id=p_worker_id,
      lease_token_hash=extensions.digest(v_lease_token,'sha256'),
      lease_expires_at=v_now+interval '60 seconds',
      attempt_count=attempt_count+1,
      idempotency_key=coalesce(idempotency_key,encode(extensions.gen_random_bytes(16),'hex')),
      updated_at=v_now
  where id=v_job.id returning * into v_job;

  update private.ai_workers set last_seen_at=v_now,updated_at=v_now where id=p_worker_id;
  insert into private.ai_worker_events(instance_id,worker_id,job_id,event_type,details)
  values(v_job.instance_id,p_worker_id,v_job.id,'job_claimed',
    jsonb_build_object('role',v_job.role,'attempt',v_job.attempt_count));

  return jsonb_build_object('ok',true,'job',jsonb_build_object(
    'id',v_job.id,'role',v_job.role,'job_type',v_job.job_type,
    'context_scope',v_job.context_scope,'task',v_job.payload->'task',
    'context',v_job.payload->'context','response_schema',v_job.payload->'response_schema',
    'lease_token',v_lease_token,'lease_expires_at',v_job.lease_expires_at,
    'idempotency_key',v_job.idempotency_key
  ));
end;
$$;
revoke all on function public.ai_worker_claim_job(uuid,text) from public,anon,authenticated;
grant execute on function public.ai_worker_claim_job(uuid,text) to service_role;
