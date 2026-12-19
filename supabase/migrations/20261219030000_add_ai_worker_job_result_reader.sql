-- Service-side polling endpoint for the trusted Relay. Results remain drafts.
create or replace function public.ai_worker_get_job_result(
  p_instance_id uuid,
  p_job_id uuid,
  p_created_by uuid
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_job private.ai_worker_jobs%rowtype;
  v_result private.ai_worker_job_results%rowtype;
begin
  if auth.role() <> 'service_role' then
    raise exception 'service_role_required' using errcode = '42501';
  end if;
  if p_instance_id is null or p_job_id is null or p_created_by is null then
    raise exception 'invalid_worker_result_request' using errcode = '22023';
  end if;
  select * into v_job from private.ai_worker_jobs
    where id=p_job_id and instance_id=p_instance_id;
  if not found then raise exception 'worker_job_not_found' using errcode='P0002'; end if;
  if v_job.created_by <> p_created_by then
    raise exception 'worker_job_owner_mismatch' using errcode='42501';
  end if;
  select * into v_result from private.ai_worker_job_results where job_id=p_job_id;
  if found then
    return jsonb_build_object(
      'status','completed',
      'job_id',v_job.id,
      'review_status',v_result.review_status,
      'output',v_result.result_payload
    );
  end if;
  return jsonb_build_object('status',v_job.status,'job_id',v_job.id);
end;
$$;
revoke all on function public.ai_worker_get_job_result(uuid,uuid,uuid) from public,anon,authenticated;
grant execute on function public.ai_worker_get_job_result(uuid,uuid,uuid) to service_role;
