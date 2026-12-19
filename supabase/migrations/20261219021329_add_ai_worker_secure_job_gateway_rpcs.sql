CREATE OR REPLACE FUNCTION private.ir_validate_ai_worker_credential(
  p_worker_id uuid,p_worker_token text
) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT p_worker_id IS NOT NULL AND p_worker_token IS NOT NULL
    AND length(p_worker_token)=64 AND p_worker_token ~ '^[0-9a-f]{64}$'
    AND EXISTS (SELECT 1 FROM private.ai_workers w
      WHERE w.id=p_worker_id AND w.credential_hash=extensions.digest(p_worker_token,'sha256')
        AND w.revoked_at IS NULL);
$$;
REVOKE ALL ON FUNCTION private.ir_validate_ai_worker_credential(uuid,text)
  FROM PUBLIC,anon,authenticated,service_role;

CREATE OR REPLACE FUNCTION public.ai_worker_heartbeat(p_worker_id uuid,p_worker_token text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_now timestamptz := now();
BEGIN
  IF auth.role()<>'service_role' THEN RAISE EXCEPTION 'Worker gateway only' USING errcode='42501'; END IF;
  IF NOT private.ir_validate_ai_worker_credential(p_worker_id,p_worker_token) THEN
    RETURN jsonb_build_object('ok',false,'error','invalid_worker_credential');
  END IF;
  UPDATE private.ai_workers SET last_seen_at=v_now,updated_at=v_now
    WHERE id=p_worker_id AND revoked_at IS NULL;
  RETURN jsonb_build_object('ok',true,'worker_id',p_worker_id,'server_time',v_now);
END;
$$;

CREATE OR REPLACE FUNCTION public.ai_worker_claim_job(p_worker_id uuid,p_worker_token text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_job private.ai_worker_jobs%rowtype; v_lease_token text; v_now timestamptz := now();
BEGIN
  IF auth.role()<>'service_role' THEN RAISE EXCEPTION 'Worker gateway only' USING errcode='42501'; END IF;
  IF NOT private.ir_validate_ai_worker_credential(p_worker_id,p_worker_token) THEN
    RETURN jsonb_build_object('ok',false,'error','invalid_worker_credential');
  END IF;
  WITH expired AS (
    UPDATE private.ai_worker_jobs j
    SET status=CASE WHEN j.attempt_count>=j.max_attempts THEN 'failed' ELSE 'queued' END,
        assigned_worker_id=NULL,lease_token_hash=NULL,lease_expires_at=NULL,updated_at=v_now
    WHERE j.status='leased' AND j.lease_expires_at<=v_now
    RETURNING j.id,j.instance_id,j.status,j.attempt_count
  )
  INSERT INTO private.ai_worker_events(instance_id,job_id,worker_id,event_type,details)
  SELECT e.instance_id,e.id,p_worker_id,
    CASE WHEN e.status='failed' THEN 'job_failed' ELSE 'job_reassigned' END,
    jsonb_build_object('reason','lease_expired','attempt_count',e.attempt_count)
  FROM expired e;

  SELECT j.* INTO v_job
  FROM private.ai_worker_jobs j
  JOIN private.ai_worker_instance_grants g
    ON g.instance_id=j.instance_id AND g.worker_id=p_worker_id AND g.revoked_at IS NULL
  JOIN private.ai_workers w ON w.id=g.worker_id AND w.revoked_at IS NULL
  JOIN public.instances i ON i.id=j.instance_id
  WHERE j.status='queued' AND j.role=ANY(g.allowed_roles)
    AND (j.context_scope<>'gm_private' OR g.can_access_gm_context=true)
    AND (i.status='active' OR (i.status='recruiting' AND i.test_mode=true AND w.owner_user_id=i.gm_id))
    AND (w.owner_user_id=i.gm_id OR EXISTS (
      SELECT 1 FROM public.instance_members m WHERE m.instance_id=i.id
        AND m.user_id=w.owner_user_id AND m.member_role='player' AND m.status='approved'
    ))
  ORDER BY j.created_at,j.id
  FOR UPDATE OF j SKIP LOCKED
  LIMIT 1;

  IF NOT FOUND THEN
    UPDATE private.ai_workers SET last_seen_at=v_now,updated_at=v_now WHERE id=p_worker_id AND revoked_at IS NULL;
    RETURN jsonb_build_object('ok',true,'job',NULL);
  END IF;

  v_lease_token:=encode(extensions.gen_random_bytes(32),'hex');
  UPDATE private.ai_worker_jobs
  SET status='leased',assigned_worker_id=p_worker_id,
      lease_token_hash=extensions.digest(v_lease_token,'sha256'),
      lease_expires_at=v_now+interval '60 seconds',attempt_count=attempt_count+1,
      idempotency_key=COALESCE(idempotency_key,encode(extensions.gen_random_bytes(16),'hex')),
      updated_at=v_now
  WHERE id=v_job.id RETURNING * INTO v_job;
  UPDATE private.ai_workers SET last_seen_at=v_now,updated_at=v_now WHERE id=p_worker_id;
  INSERT INTO private.ai_worker_events(instance_id,worker_id,job_id,event_type,details)
    VALUES(v_job.instance_id,p_worker_id,v_job.id,'job_claimed',
      jsonb_build_object('role',v_job.role,'attempt',v_job.attempt_count));
  RETURN jsonb_build_object('ok',true,'job',jsonb_build_object(
    'id',v_job.id,'role',v_job.role,'job_type',v_job.job_type,'context_scope',v_job.context_scope,
    'task',v_job.payload->'task','context',v_job.payload->'context',
    'response_schema',v_job.payload->'response_schema','lease_token',v_lease_token,
    'lease_expires_at',v_job.lease_expires_at,'idempotency_key',v_job.idempotency_key));
END;
$$;

CREATE OR REPLACE FUNCTION public.ai_worker_renew_job_lease(
  p_worker_id uuid,p_worker_token text,p_job_id uuid,p_lease_token text
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_expires timestamptz;
BEGIN
  IF auth.role()<>'service_role' THEN RAISE EXCEPTION 'Worker gateway only' USING errcode='42501'; END IF;
  IF NOT private.ir_validate_ai_worker_credential(p_worker_id,p_worker_token)
     OR p_lease_token IS NULL OR length(p_lease_token)<>64 OR p_lease_token !~ '^[0-9a-f]{64}$' THEN
    RETURN jsonb_build_object('ok',false,'error','invalid_worker_or_lease_credential');
  END IF;
  UPDATE private.ai_worker_jobs SET lease_expires_at=now()+interval '60 seconds',updated_at=now()
  WHERE id=p_job_id AND status='leased' AND assigned_worker_id=p_worker_id
    AND lease_token_hash=extensions.digest(p_lease_token,'sha256') AND lease_expires_at>now()
  RETURNING lease_expires_at INTO v_expires;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok',false,'error','lease_expired_or_not_owned'); END IF;
  UPDATE private.ai_workers SET last_seen_at=now(),updated_at=now() WHERE id=p_worker_id AND revoked_at IS NULL;
  INSERT INTO private.ai_worker_events(job_id,worker_id,event_type)
    VALUES(p_job_id,p_worker_id,'job_lease_renewed');
  RETURN jsonb_build_object('ok',true,'lease_expires_at',v_expires);
END;
$$;

CREATE OR REPLACE FUNCTION public.ai_worker_complete_job(
  p_worker_id uuid,p_worker_token text,p_job_id uuid,p_lease_token text,
  p_idempotency_key text,p_output jsonb
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_job private.ai_worker_jobs%rowtype; v_result_id uuid;
BEGIN
  IF auth.role()<>'service_role' THEN RAISE EXCEPTION 'Worker gateway only' USING errcode='42501'; END IF;
  IF NOT private.ir_validate_ai_worker_credential(p_worker_id,p_worker_token)
     OR p_lease_token IS NULL OR length(p_lease_token)<>64 OR p_lease_token !~ '^[0-9a-f]{64}$'
     OR p_idempotency_key IS NULL OR length(p_idempotency_key)>128
     OR p_output IS NULL OR jsonb_typeof(p_output)<>'object' OR pg_column_size(p_output)>65536 THEN
    RETURN jsonb_build_object('ok',false,'error','invalid_worker_or_output');
  END IF;
  SELECT * INTO v_job FROM private.ai_worker_jobs WHERE id=p_job_id FOR UPDATE;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok',false,'error','job_not_found'); END IF;
  IF v_job.status='completed' AND v_job.assigned_worker_id IS NULL
     AND v_job.idempotency_key=p_idempotency_key
     AND EXISTS (SELECT 1 FROM private.ai_worker_job_results r
       WHERE r.job_id=p_job_id AND r.worker_id=p_worker_id) THEN
    SELECT id INTO v_result_id FROM private.ai_worker_job_results WHERE job_id=p_job_id;
    RETURN jsonb_build_object('ok',true,'accepted',true,'replayed',true,
      'result_id',v_result_id,'review_status','pending');
  END IF;
  IF v_job.status<>'leased' OR v_job.assigned_worker_id<>p_worker_id
     OR v_job.lease_token_hash<>extensions.digest(p_lease_token,'sha256')
     OR v_job.lease_expires_at<=now() OR v_job.idempotency_key<>p_idempotency_key THEN
    RETURN jsonb_build_object('ok',false,'error','lease_expired_or_not_owned');
  END IF;
  INSERT INTO private.ai_worker_job_results(job_id,worker_id,result_payload)
    VALUES(p_job_id,p_worker_id,p_output) RETURNING id INTO v_result_id;
  UPDATE private.ai_worker_jobs SET status='completed',assigned_worker_id=NULL,
    lease_token_hash=NULL,lease_expires_at=NULL,completed_at=now(),updated_at=now()
    WHERE id=p_job_id;
  INSERT INTO private.ai_worker_events(instance_id,worker_id,job_id,event_type)
    VALUES(v_job.instance_id,p_worker_id,p_job_id,'job_completed');
  RETURN jsonb_build_object('ok',true,'accepted',true,'replayed',false,
    'result_id',v_result_id,'review_status','pending');
END;
$$;

CREATE OR REPLACE FUNCTION public.ai_worker_fail_job(
  p_worker_id uuid,p_worker_token text,p_job_id uuid,p_lease_token text,
  p_idempotency_key text,p_retryable boolean,p_error_code text
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_job private.ai_worker_jobs%rowtype; v_next_status text;
BEGIN
  IF auth.role()<>'service_role' THEN RAISE EXCEPTION 'Worker gateway only' USING errcode='42501'; END IF;
  IF NOT private.ir_validate_ai_worker_credential(p_worker_id,p_worker_token)
     OR p_lease_token IS NULL OR length(p_lease_token)<>64 OR p_lease_token !~ '^[0-9a-f]{64}$'
     OR p_idempotency_key IS NULL OR length(p_idempotency_key)>128
     OR p_error_code IS NULL
     OR p_error_code NOT IN ('provider_timeout','provider_error','invalid_output','worker_shutdown','unknown') THEN
    RETURN jsonb_build_object('ok',false,'error','invalid_worker_or_failure_payload');
  END IF;
  SELECT * INTO v_job FROM private.ai_worker_jobs WHERE id=p_job_id FOR UPDATE;
  IF NOT FOUND OR v_job.status<>'leased' OR v_job.assigned_worker_id<>p_worker_id
     OR v_job.lease_token_hash<>extensions.digest(p_lease_token,'sha256')
     OR v_job.lease_expires_at<=now() OR v_job.idempotency_key<>p_idempotency_key THEN
    RETURN jsonb_build_object('ok',false,'error','lease_expired_or_not_owned');
  END IF;
  v_next_status:=CASE WHEN COALESCE(p_retryable,false) AND v_job.attempt_count<v_job.max_attempts
    THEN 'queued' ELSE 'failed' END;
  UPDATE private.ai_worker_jobs SET status=v_next_status,assigned_worker_id=NULL,
    lease_token_hash=NULL,lease_expires_at=NULL,updated_at=now() WHERE id=p_job_id;
  INSERT INTO private.ai_worker_events(instance_id,worker_id,job_id,event_type,details)
    VALUES(v_job.instance_id,p_worker_id,p_job_id,
      CASE WHEN v_next_status='queued' THEN 'job_reassigned' ELSE 'job_failed' END,
      jsonb_build_object('error_code',p_error_code,'retryable',COALESCE(p_retryable,false)));
  RETURN jsonb_build_object('ok',true,'retry_scheduled',v_next_status='queued','status',v_next_status);
END;
$$;

REVOKE ALL ON FUNCTION public.ai_worker_heartbeat(uuid,text) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.ai_worker_claim_job(uuid,text) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.ai_worker_renew_job_lease(uuid,text,uuid,text) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.ai_worker_complete_job(uuid,text,uuid,text,text,jsonb) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.ai_worker_fail_job(uuid,text,uuid,text,text,boolean,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.ai_worker_heartbeat(uuid,text) TO service_role;
GRANT EXECUTE ON FUNCTION public.ai_worker_claim_job(uuid,text) TO service_role;
GRANT EXECUTE ON FUNCTION public.ai_worker_renew_job_lease(uuid,text,uuid,text) TO service_role;
GRANT EXECUTE ON FUNCTION public.ai_worker_complete_job(uuid,text,uuid,text,text,jsonb) TO service_role;
GRANT EXECUTE ON FUNCTION public.ai_worker_fail_job(uuid,text,uuid,text,text,boolean,text) TO service_role;
