ALTER TABLE private.ai_worker_pairing_codes
  ADD COLUMN worker_id uuid REFERENCES private.ai_workers(id) ON DELETE SET NULL;

CREATE OR REPLACE FUNCTION public.create_ai_worker_pairing_code(
  p_instance_id uuid, p_expires_minutes integer DEFAULT 10
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_actor uuid := auth.uid();
  v_instance public.instances%rowtype;
  v_code text;
  v_expires timestamptz;
BEGIN
  IF v_actor IS NULL THEN RAISE EXCEPTION 'Authentication required' USING errcode='42501'; END IF;
  IF p_instance_id IS NULL OR p_expires_minutes IS NULL OR p_expires_minutes < 2 OR p_expires_minutes > 15 THEN
    RAISE EXCEPTION 'Pairing expiry must be between 2 and 15 minutes' USING errcode='22023';
  END IF;
  SELECT * INTO v_instance FROM public.instances WHERE id=p_instance_id FOR SHARE;
  IF NOT FOUND OR v_instance.status NOT IN ('recruiting','active') THEN
    RAISE EXCEPTION 'Instance is not available for Worker pairing' USING errcode='42501';
  END IF;
  IF NOT (v_actor=v_instance.gm_id OR EXISTS (
    SELECT 1 FROM public.instance_members m WHERE m.instance_id=p_instance_id
      AND m.user_id=v_actor AND m.member_role='player' AND m.status='approved'
  )) THEN
    RAISE EXCEPTION 'Only the instance GM or an approved player can pair a Worker' USING errcode='42501';
  END IF;
  IF v_instance.status='recruiting' AND NOT (v_instance.test_mode=true AND v_actor=v_instance.gm_id) THEN
    RAISE EXCEPTION 'Worker pairing is available after the instance starts' USING errcode='42501';
  END IF;
  IF (SELECT count(*) FROM private.ai_worker_pairing_codes c
      WHERE c.instance_id=p_instance_id AND c.owner_user_id=v_actor
        AND c.consumed_at IS NULL AND c.revoked_at IS NULL AND c.expires_at>now()) >= 3 THEN
    RAISE EXCEPTION 'Too many active pairing codes; wait or revoke an existing code' USING errcode='42900';
  END IF;
  v_code := encode(extensions.gen_random_bytes(32),'hex');
  v_expires := now() + make_interval(mins => p_expires_minutes);
  INSERT INTO private.ai_worker_pairing_codes(instance_id,owner_user_id,code_hash,expires_at)
    VALUES(p_instance_id,v_actor,extensions.digest(v_code,'sha256'),v_expires);
  RETURN jsonb_build_object('ok',true,'pairing_code',v_code,'expires_at',v_expires,'instance_id',p_instance_id);
END;
$$;

CREATE OR REPLACE FUNCTION public.list_my_ai_workers()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_actor uuid := auth.uid();
BEGIN
  IF v_actor IS NULL THEN RAISE EXCEPTION 'Authentication required' USING errcode='42501'; END IF;
  RETURN jsonb_build_object('workers',COALESCE((
    SELECT jsonb_agg(jsonb_build_object(
      'worker_id',w.id,'display_name',w.display_name,'provider_kind',w.provider_kind,
      'provider_model',w.provider_model,'capabilities',w.capabilities,
      'credential_hint',w.credential_hint,'created_at',w.created_at,
      'last_seen_at',w.last_seen_at,'revoked_at',w.revoked_at,
      'grants',COALESCE((
        SELECT jsonb_agg(jsonb_build_object(
          'instance_id',g.instance_id,'allowed_roles',g.allowed_roles,
          'can_access_gm_context',g.can_access_gm_context,
          'granted_at',g.created_at,'revoked_at',g.revoked_at
        ) ORDER BY g.created_at DESC)
        FROM private.ai_worker_instance_grants g WHERE g.worker_id=w.id
      ),'[]'::jsonb)
    ) ORDER BY w.created_at DESC)
    FROM private.ai_workers w WHERE w.owner_user_id=v_actor
  ),'[]'::jsonb));
END;
$$;

CREATE OR REPLACE FUNCTION public.revoke_my_ai_worker(p_worker_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_actor uuid := auth.uid(); v_count integer;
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
    INSERT INTO private.ai_worker_events(worker_id,actor_user_id,event_type)
      VALUES(p_worker_id,v_actor,'worker_revoked');
  END IF;
  RETURN jsonb_build_object('ok',v_count=1,'revoked',v_count=1);
END;
$$;

CREATE OR REPLACE FUNCTION public.gm_grant_ai_worker(
  p_instance_id uuid,p_worker_id uuid,p_allowed_roles text[],p_can_access_gm_context boolean DEFAULT false
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_actor uuid := auth.uid();
  v_instance public.instances%rowtype;
  v_worker private.ai_workers%rowtype;
  v_grant_id uuid;
BEGIN
  IF v_actor IS NULL THEN RAISE EXCEPTION 'Authentication required' USING errcode='42501'; END IF;
  IF p_instance_id IS NULL OR p_worker_id IS NULL OR p_allowed_roles IS NULL
     OR cardinality(p_allowed_roles)<1 OR cardinality(p_allowed_roles)>5
     OR p_allowed_roles <> ARRAY(SELECT DISTINCT x FROM unnest(p_allowed_roles) x ORDER BY x) THEN
    RAISE EXCEPTION 'Invalid Worker grant parameters' USING errcode='22023';
  END IF;
  SELECT * INTO v_instance FROM public.instances WHERE id=p_instance_id FOR SHARE;
  IF NOT FOUND OR v_instance.gm_id<>v_actor OR NOT (
    v_instance.status='active' OR (v_instance.status='recruiting' AND v_instance.test_mode=true)
  ) THEN RAISE EXCEPTION 'Only this instance GM can grant Workers in an available instance' USING errcode='42501'; END IF;
  SELECT * INTO v_worker FROM private.ai_workers WHERE id=p_worker_id AND revoked_at IS NULL FOR SHARE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Worker not found or revoked' USING errcode='P0002'; END IF;
  IF NOT (v_worker.owner_user_id=v_actor OR EXISTS (
    SELECT 1 FROM public.instance_members m WHERE m.instance_id=p_instance_id
      AND m.user_id=v_worker.owner_user_id AND m.member_role='player' AND m.status='approved'
  )) THEN RAISE EXCEPTION 'Worker owner is not an approved participant in this instance' USING errcode='42501'; END IF;
  IF NOT (p_allowed_roles <@ v_worker.capabilities) THEN
    RAISE EXCEPTION 'Requested roles exceed Worker capabilities' USING errcode='42501';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM private.ai_worker_pairing_codes c WHERE c.worker_id=p_worker_id
      AND c.instance_id=p_instance_id AND c.owner_user_id=v_worker.owner_user_id
      AND c.consumed_at IS NOT NULL AND c.revoked_at IS NULL
  ) THEN RAISE EXCEPTION 'Worker owner has not paired this Worker with this instance' USING errcode='42501'; END IF;
  UPDATE private.ai_worker_instance_grants SET revoked_at=now()
    WHERE worker_id=p_worker_id AND instance_id=p_instance_id AND revoked_at IS NULL;
  INSERT INTO private.ai_worker_instance_grants(worker_id,instance_id,granted_by,allowed_roles,can_access_gm_context)
    VALUES(p_worker_id,p_instance_id,v_actor,p_allowed_roles,COALESCE(p_can_access_gm_context,false))
    RETURNING id INTO v_grant_id;
  INSERT INTO private.ai_worker_events(instance_id,worker_id,actor_user_id,event_type,details)
    VALUES(p_instance_id,p_worker_id,v_actor,'grant_created',
      jsonb_build_object('roles',p_allowed_roles,'gm_private_context',COALESCE(p_can_access_gm_context,false)));
  RETURN jsonb_build_object('ok',true,'grant_id',v_grant_id);
END;
$$;

CREATE OR REPLACE FUNCTION public.gm_revoke_ai_worker(p_instance_id uuid,p_worker_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_actor uuid := auth.uid(); v_count integer;
BEGIN
  IF v_actor IS NULL THEN RAISE EXCEPTION 'Authentication required' USING errcode='42501'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.instances i WHERE i.id=p_instance_id AND i.gm_id=v_actor) THEN
    RAISE EXCEPTION 'Only the instance GM can revoke a Worker grant' USING errcode='42501';
  END IF;
  UPDATE private.ai_worker_instance_grants SET revoked_at=COALESCE(revoked_at,now())
    WHERE instance_id=p_instance_id AND worker_id=p_worker_id AND revoked_at IS NULL;
  GET DIAGNOSTICS v_count=ROW_COUNT;
  IF v_count>0 THEN
    INSERT INTO private.ai_worker_events(instance_id,worker_id,actor_user_id,event_type)
      VALUES(p_instance_id,p_worker_id,v_actor,'grant_revoked');
  END IF;
  RETURN jsonb_build_object('ok',v_count>0,'revoked',v_count>0);
END;
$$;

CREATE OR REPLACE FUNCTION public.exchange_ai_worker_pairing_code(
  p_pairing_code text,p_display_name text,p_provider_kind text,p_provider_model text,p_capabilities text[]
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_pair private.ai_worker_pairing_codes%rowtype;
  v_instance public.instances%rowtype;
  v_token text;
  v_worker_id uuid;
BEGIN
  IF auth.role()<>'service_role' THEN
    RAISE EXCEPTION 'Worker pairing exchange is restricted to the trusted coordinator' USING errcode='42501';
  END IF;
  IF p_pairing_code IS NULL OR length(p_pairing_code)<>64 OR p_pairing_code !~ '^[0-9a-f]{64}$'
     OR p_display_name IS NULL OR length(btrim(p_display_name)) NOT BETWEEN 1 AND 80
     OR p_provider_kind NOT IN ('ollama','lmstudio','openai_compatible')
     OR p_provider_model IS NULL OR length(btrim(p_provider_model)) NOT BETWEEN 1 AND 160
     OR p_capabilities IS NULL OR cardinality(p_capabilities)<1 OR cardinality(p_capabilities)>5
     OR NOT (p_capabilities <@ ARRAY['primary_narrator','npc_dialogue','story_analyst','check_advisor','reviewer']::text[]) THEN
    RAISE EXCEPTION 'Invalid Worker pairing request' USING errcode='22023';
  END IF;
  SELECT * INTO v_pair FROM private.ai_worker_pairing_codes
    WHERE code_hash=extensions.digest(p_pairing_code,'sha256') FOR UPDATE;
  IF NOT FOUND OR v_pair.consumed_at IS NOT NULL OR v_pair.revoked_at IS NOT NULL
     OR v_pair.expires_at<=now() OR v_pair.failed_attempts>=5 THEN
    RAISE EXCEPTION 'Pairing code is invalid, expired or already used' USING errcode='42501';
  END IF;
  SELECT * INTO v_instance FROM public.instances WHERE id=v_pair.instance_id;
  IF NOT FOUND OR NOT (v_instance.status='active' OR
     (v_instance.status='recruiting' AND v_instance.test_mode=true AND v_pair.owner_user_id=v_instance.gm_id)) THEN
    RAISE EXCEPTION 'Instance is no longer available for Worker pairing' USING errcode='42501';
  END IF;
  IF NOT (v_pair.owner_user_id=v_instance.gm_id OR EXISTS (
    SELECT 1 FROM public.instance_members m WHERE m.instance_id=v_pair.instance_id
      AND m.user_id=v_pair.owner_user_id AND m.member_role='player' AND m.status='approved'
  )) THEN RAISE EXCEPTION 'Worker owner is no longer an approved participant' USING errcode='42501'; END IF;
  v_token := encode(extensions.gen_random_bytes(32),'hex');
  INSERT INTO private.ai_workers(owner_user_id,display_name,provider_kind,provider_model,capabilities,credential_hash,credential_hint)
    VALUES(v_pair.owner_user_id,btrim(p_display_name),p_provider_kind,btrim(p_provider_model),
      ARRAY(SELECT DISTINCT x FROM unnest(p_capabilities) x ORDER BY x),
      extensions.digest(v_token,'sha256'),left(v_token,8))
    RETURNING id INTO v_worker_id;
  UPDATE private.ai_worker_pairing_codes SET consumed_at=now(),worker_id=v_worker_id WHERE id=v_pair.id;
  INSERT INTO private.ai_worker_events(instance_id,worker_id,actor_user_id,event_type,details)
    VALUES(v_pair.instance_id,v_worker_id,v_pair.owner_user_id,'worker_paired',
      jsonb_build_object('provider_kind',p_provider_kind,'model',btrim(p_provider_model)));
  RETURN jsonb_build_object('ok',true,'worker_id',v_worker_id,'worker_token',v_token,'credential_hint',left(v_token,8));
END;
$$;

REVOKE ALL ON FUNCTION public.create_ai_worker_pairing_code(uuid,integer) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.list_my_ai_workers() FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.revoke_my_ai_worker(uuid) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.gm_grant_ai_worker(uuid,uuid,text[],boolean) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.gm_revoke_ai_worker(uuid,uuid) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.exchange_ai_worker_pairing_code(text,text,text,text,text[]) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.create_ai_worker_pairing_code(uuid,integer) TO authenticated;
GRANT EXECUTE ON FUNCTION public.list_my_ai_workers() TO authenticated;
GRANT EXECUTE ON FUNCTION public.revoke_my_ai_worker(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.gm_grant_ai_worker(uuid,uuid,text[],boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION public.gm_revoke_ai_worker(uuid,uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.exchange_ai_worker_pairing_code(text,text,text,text,text[]) TO service_role;
