-- Persist a GM-visible alert when a Relay request remains queued/running past its wait limit.
ALTER TABLE private.ai_worker_events
  DROP CONSTRAINT IF EXISTS ai_worker_events_event_type_check;

ALTER TABLE private.ai_worker_events
  ADD CONSTRAINT ai_worker_events_event_type_check
  CHECK (event_type = ANY (ARRAY[
    'worker_paired','worker_revoked','grant_created','grant_revoked',
    'heartbeat','job_queued','job_claimed','job_lease_renewed',
    'job_completed','job_failed','job_reassigned','result_reviewed',
    'relay_dispatch_paused'
  ]));

CREATE OR REPLACE FUNCTION public.ai_worker_record_dispatch_pause(
  p_instance_id uuid,
  p_job_id uuid,
  p_created_by uuid,
  p_last_status text
) RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_job private.ai_worker_jobs%rowtype;
BEGIN
  IF auth.role() <> 'service_role' THEN
    RAISE EXCEPTION 'service_role_required' USING errcode='42501';
  END IF;
  IF p_instance_id IS NULL OR p_job_id IS NULL OR p_created_by IS NULL
     OR p_last_status NOT IN ('queued','running') THEN
    RAISE EXCEPTION 'invalid_dispatch_pause' USING errcode='22023';
  END IF;
  SELECT * INTO v_job
  FROM private.ai_worker_jobs
  WHERE id=p_job_id AND instance_id=p_instance_id;
  IF NOT FOUND OR v_job.created_by <> p_created_by THEN
    RAISE EXCEPTION 'worker_job_owner_mismatch' USING errcode='42501';
  END IF;

  INSERT INTO private.ai_worker_events(instance_id,job_id,actor_user_id,event_type,details)
  SELECT p_instance_id,p_job_id,p_created_by,'relay_dispatch_paused',
         jsonb_build_object('job_status',p_last_status,'reason','relay_wait_limit_reached')
  WHERE NOT EXISTS (
    SELECT 1 FROM private.ai_worker_events e
    WHERE e.instance_id=p_instance_id
      AND e.job_id=p_job_id
      AND e.event_type='relay_dispatch_paused'
  );
  RETURN jsonb_build_object('ok',true,'job_id',p_job_id,'status','alert_recorded');
END;
$$;

REVOKE ALL ON FUNCTION public.ai_worker_record_dispatch_pause(uuid,uuid,uuid,text)
  FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.ai_worker_record_dispatch_pause(uuid,uuid,uuid,text)
  TO service_role;

CREATE OR REPLACE FUNCTION public.gm_list_instance_ai_workers(p_instance_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_actor uuid := auth.uid();
  v_instance public.instances%rowtype;
BEGIN
  IF v_actor IS NULL THEN RAISE EXCEPTION 'Authentication required' USING errcode='42501'; END IF;
  SELECT * INTO v_instance FROM public.instances WHERE id=p_instance_id;
  IF NOT FOUND OR v_instance.gm_id<>v_actor THEN
    RAISE EXCEPTION 'Only the instance GM can list paired Workers' USING errcode='42501';
  END IF;
  RETURN jsonb_build_object(
    'workers',COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'worker_id',w.id,'owner_user_id',w.owner_user_id,'display_name',w.display_name,
        'provider_kind',w.provider_kind,'provider_model',w.provider_model,
        'capabilities',w.capabilities,'last_seen_at',w.last_seen_at,
        'credential_hint',w.credential_hint,'granted_roles',g.allowed_roles,
        'can_access_gm_context',COALESCE(g.can_access_gm_context,false),'grant_id',g.id
      ) ORDER BY w.created_at)
      FROM private.ai_workers w
      JOIN private.ai_worker_pairing_codes c ON c.worker_id=w.id
        AND c.instance_id=p_instance_id AND c.consumed_at IS NOT NULL AND c.revoked_at IS NULL
      LEFT JOIN private.ai_worker_instance_grants g ON g.worker_id=w.id
        AND g.instance_id=p_instance_id AND g.revoked_at IS NULL
      WHERE w.revoked_at IS NULL
    ),'[]'::jsonb),
    'alerts',COALESCE((
      SELECT jsonb_agg(x.alert ORDER BY x.created_at DESC)
      FROM (
        SELECT jsonb_build_object(
          'job_id',e.job_id,
          'actor_user_id',e.actor_user_id,
          'job_status',e.details->>'job_status',
          'created_at',e.created_at
        ) AS alert,e.created_at
        FROM private.ai_worker_events e
        WHERE e.instance_id=p_instance_id AND e.event_type='relay_dispatch_paused'
        ORDER BY e.created_at DESC
        LIMIT 10
      ) x
    ),'[]'::jsonb)
  );
END;
$$;
REVOKE ALL ON FUNCTION public.gm_list_instance_ai_workers(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.gm_list_instance_ai_workers(uuid) TO authenticated;
