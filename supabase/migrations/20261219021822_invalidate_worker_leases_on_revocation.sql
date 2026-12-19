CREATE OR REPLACE FUNCTION private.ir_ai_worker_has_job_grant(
  p_worker_id uuid,p_instance_id uuid,p_role text,p_context_scope text
) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT EXISTS (
    SELECT 1 FROM private.ai_workers w
    JOIN private.ai_worker_instance_grants g
      ON g.worker_id=w.id AND g.instance_id=p_instance_id AND g.revoked_at IS NULL
    JOIN public.instances i ON i.id=p_instance_id
    WHERE w.id=p_worker_id AND w.revoked_at IS NULL AND p_role=ANY(g.allowed_roles)
      AND (p_context_scope<>'gm_private' OR g.can_access_gm_context=true)
      AND (i.status='active' OR (i.status='recruiting' AND i.test_mode=true AND w.owner_user_id=i.gm_id))
      AND (w.owner_user_id=i.gm_id OR EXISTS (
        SELECT 1 FROM public.instance_members m WHERE m.instance_id=i.id
          AND m.user_id=w.owner_user_id AND m.member_role='player' AND m.status='approved'
      ))
  );
$$;
REVOKE ALL ON FUNCTION private.ir_ai_worker_has_job_grant(uuid,uuid,text,text)
  FROM PUBLIC,anon,authenticated,service_role;

CREATE OR REPLACE FUNCTION public.ai_worker_renew_job_lease(
  p_worker_id uuid,p_worker_token text,p_job_id uuid,p_lease_token text
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_expires timestamptz;v_instance_id uuid;v_role text;v_scope text;
BEGIN
  IF auth.role()<>'service_role' THEN RAISE EXCEPTION 'Worker gateway only' USING errcode='42501'; END IF;
  IF NOT private.ir_validate_ai_worker_credential(p_worker_id,p_worker_token)
     OR p_lease_token IS NULL OR length(p_lease_token)<>64 OR p_lease_token !~ '^[0-9a-f]{64}$' THEN
    RETURN jsonb_build_object('ok',false,'error','invalid_worker_or_lease_credential');
  END IF;
  SELECT instance_id,role,context_scope INTO v_instance_id,v_role,v_scope
  FROM private.ai_worker_jobs WHERE id=p_job_id AND status='leased'
    AND assigned_worker_id=p_worker_id AND lease_token_hash=extensions.digest(p_lease_token,'sha256')
    AND lease_expires_at>now();
  IF NOT FOUND OR NOT private.ir_ai_worker_has_job_grant(p_worker_id,v_instance_id,v_role,v_scope) THEN
    RETURN jsonb_build_object('ok',false,'error','lease_expired_revoked_or_not_owned');
  END IF;
  UPDATE private.ai_worker_jobs SET lease_expires_at=now()+interval '60 seconds',updated_at=now()
  WHERE id=p_job_id AND status='leased' AND assigned_worker_id=p_worker_id
    AND lease_token_hash=extensions.digest(p_lease_token,'sha256') AND lease_expires_at>now()
  RETURNING lease_expires_at INTO v_expires;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok',false,'error','lease_expired_or_not_owned'); END IF;
  UPDATE private.ai_workers SET last_seen_at=now(),updated_at=now() WHERE id=p_worker_id AND revoked_at IS NULL;
  INSERT INTO private.ai_worker_events(job_id,worker_id,event_type) VALUES(p_job_id,p_worker_id,'job_lease_renewed');
  RETURN jsonb_build_object('ok',true,'lease_expires_at',v_expires);
END;
$$;

CREATE OR REPLACE FUNCTION public.ai_worker_complete_job(
  p_worker_id uuid,p_worker_token text,p_job_id uuid,p_lease_token text,p_idempotency_key text,p_output jsonb
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_job private.ai_worker_jobs%rowtype;v_result_id uuid;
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
     AND EXISTS (SELECT 1 FROM private.ai_worker_job_results r WHERE r.job_id=p_job_id AND r.worker_id=p_worker_id) THEN
    SELECT id INTO v_result_id FROM private.ai_worker_job_results WHERE job_id=p_job_id;
    RETURN jsonb_build_object('ok',true,'accepted',true,'replayed',true,'result_id',v_result_id,'review_status','pending');
  END IF;
  IF NOT private.ir_ai_worker_has_job_grant(p_worker_id,v_job.instance_id,v_job.role,v_job.context_scope)
     OR v_job.status<>'leased' OR v_job.assigned_worker_id<>p_worker_id
     OR v_job.lease_token_hash<>extensions.digest(p_lease_token,'sha256')
     OR v_job.lease_expires_at<=now() OR v_job.idempotency_key<>p_idempotency_key THEN
    RETURN jsonb_build_object('ok',false,'error','lease_expired_revoked_or_not_owned');
  END IF;
  INSERT INTO private.ai_worker_job_results(job_id,worker_id,result_payload)
    VALUES(p_job_id,p_worker_id,p_output) RETURNING id INTO v_result_id;
  UPDATE private.ai_worker_jobs SET status='completed',assigned_worker_id=NULL,
    lease_token_hash=NULL,lease_expires_at=NULL,completed_at=now(),updated_at=now() WHERE id=p_job_id;
  INSERT INTO private.ai_worker_events(instance_id,worker_id,job_id,event_type)
    VALUES(v_job.instance_id,p_worker_id,p_job_id,'job_completed');
  RETURN jsonb_build_object('ok',true,'accepted',true,'replayed',false,'result_id',v_result_id,'review_status','pending');
END;
$$;

CREATE OR REPLACE FUNCTION public.ai_worker_fail_job(
  p_worker_id uuid,p_worker_token text,p_job_id uuid,p_lease_token text,
  p_idempotency_key text,p_retryable boolean,p_error_code text
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_job private.ai_worker_jobs%rowtype;v_next_status text;
BEGIN
  IF auth.role()<>'service_role' THEN RAISE EXCEPTION 'Worker gateway only' USING errcode='42501'; END IF;
  IF NOT private.ir_validate_ai_worker_credential(p_worker_id,p_worker_token)
     OR p_lease_token IS NULL OR length(p_lease_token)<>64 OR p_lease_token !~ '^[0-9a-f]{64}$'
     OR p_idempotency_key IS NULL OR length(p_idempotency_key)>128 OR p_error_code IS NULL
     OR p_error_code NOT IN ('provider_timeout','provider_error','invalid_output','worker_shutdown','unknown') THEN
    RETURN jsonb_build_object('ok',false,'error','invalid_worker_or_failure_payload');
  END IF;
  SELECT * INTO v_job FROM private.ai_worker_jobs WHERE id=p_job_id FOR UPDATE;
  IF NOT FOUND OR NOT private.ir_ai_worker_has_job_grant(p_worker_id,v_job.instance_id,v_job.role,v_job.context_scope)
     OR v_job.status<>'leased' OR v_job.assigned_worker_id<>p_worker_id
     OR v_job.lease_token_hash<>extensions.digest(p_lease_token,'sha256')
     OR v_job.lease_expires_at<=now() OR v_job.idempotency_key<>p_idempotency_key THEN
    RETURN jsonb_build_object('ok',false,'error','lease_expired_revoked_or_not_owned');
  END IF;
  v_next_status:=CASE WHEN COALESCE(p_retryable,false) AND v_job.attempt_count<v_job.max_attempts THEN 'queued' ELSE 'failed' END;
  UPDATE private.ai_worker_jobs SET status=v_next_status,assigned_worker_id=NULL,
    lease_token_hash=NULL,lease_expires_at=NULL,updated_at=now() WHERE id=p_job_id;
  INSERT INTO private.ai_worker_events(instance_id,worker_id,job_id,event_type,details)
    VALUES(v_job.instance_id,p_worker_id,p_job_id,
      CASE WHEN v_next_status='queued' THEN 'job_reassigned' ELSE 'job_failed' END,
      jsonb_build_object('error_code',p_error_code,'retryable',COALESCE(p_retryable,false)));
  RETURN jsonb_build_object('ok',true,'retry_scheduled',v_next_status='queued','status',v_next_status);
END;
$$;

CREATE OR REPLACE FUNCTION public.revoke_my_ai_worker(p_worker_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_actor uuid:=auth.uid();v_count integer;
BEGIN
  IF v_actor IS NULL THEN RAISE EXCEPTION 'Authentication required' USING errcode='42501'; END IF;
  UPDATE private.ai_workers SET revoked_at=COALESCE(revoked_at,now()),updated_at=now()
    WHERE id=p_worker_id AND owner_user_id=v_actor AND revoked_at IS NULL;
  GET DIAGNOSTICS v_count=ROW_COUNT;
  IF v_count=1 THEN
    UPDATE private.ai_worker_instance_grants SET revoked_at=COALESCE(revoked_at,now())
      WHERE worker_id=p_worker_id AND revoked_at IS NULL;
    UPDATE private.ai_worker_pairing_codes SET revoked_at=COALESCE(revoked_at,now())
      WHERE worker_id=p_worker_id AND revoked_at IS NULL;
    WITH released AS (
      UPDATE private.ai_worker_jobs j
      SET status=CASE WHEN j.attempt_count<j.max_attempts THEN 'queued' ELSE 'failed' END,
          assigned_worker_id=NULL,lease_token_hash=NULL,lease_expires_at=NULL,updated_at=now()
      WHERE j.assigned_worker_id=p_worker_id AND j.status='leased'
      RETURNING j.id,j.instance_id,j.status,j.attempt_count
    )
    INSERT INTO private.ai_worker_events(instance_id,job_id,worker_id,actor_user_id,event_type,details)
    SELECT r.instance_id,r.id,p_worker_id,v_actor,
      CASE WHEN r.status='queued' THEN 'job_reassigned' ELSE 'job_failed' END,
      jsonb_build_object('reason','worker_revoked','attempt_count',r.attempt_count) FROM released r;
    INSERT INTO private.ai_worker_events(worker_id,actor_user_id,event_type)
      VALUES(p_worker_id,v_actor,'worker_revoked');
  END IF;
  RETURN jsonb_build_object('ok',v_count=1,'revoked',v_count=1);
END;
$$;

CREATE OR REPLACE FUNCTION public.gm_revoke_ai_worker(p_instance_id uuid,p_worker_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_actor uuid:=auth.uid();v_count integer;
BEGIN
  IF v_actor IS NULL THEN RAISE EXCEPTION 'Authentication required' USING errcode='42501'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.instances i WHERE i.id=p_instance_id AND i.gm_id=v_actor) THEN
    RAISE EXCEPTION 'Only the instance GM can revoke a Worker grant' USING errcode='42501';
  END IF;
  UPDATE private.ai_worker_instance_grants SET revoked_at=COALESCE(revoked_at,now())
    WHERE instance_id=p_instance_id AND worker_id=p_worker_id AND revoked_at IS NULL;
  GET DIAGNOSTICS v_count=ROW_COUNT;
  IF v_count>0 THEN
    WITH released AS (
      UPDATE private.ai_worker_jobs j
      SET status=CASE WHEN j.attempt_count<j.max_attempts THEN 'queued' ELSE 'failed' END,
          assigned_worker_id=NULL,lease_token_hash=NULL,lease_expires_at=NULL,updated_at=now()
      WHERE j.instance_id=p_instance_id AND j.assigned_worker_id=p_worker_id AND j.status='leased'
      RETURNING j.id,j.instance_id,j.status,j.attempt_count
    )
    INSERT INTO private.ai_worker_events(instance_id,job_id,worker_id,actor_user_id,event_type,details)
    SELECT r.instance_id,r.id,p_worker_id,v_actor,
      CASE WHEN r.status='queued' THEN 'job_reassigned' ELSE 'job_failed' END,
      jsonb_build_object('reason','instance_grant_revoked','attempt_count',r.attempt_count) FROM released r;
    INSERT INTO private.ai_worker_events(instance_id,worker_id,actor_user_id,event_type)
      VALUES(p_instance_id,p_worker_id,v_actor,'grant_revoked');
  END IF;
  RETURN jsonb_build_object('ok',v_count>0,'revoked',v_count>0);
END;
$$;
