CREATE OR REPLACE FUNCTION public.ai_worker_available_roles(
  p_instance_id uuid,
  p_context_scope text
) RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_roles text[];
BEGIN
  IF auth.role() <> 'service_role' THEN
    RAISE EXCEPTION 'service_role_required' USING errcode='42501';
  END IF;
  IF p_instance_id IS NULL OR p_context_scope NOT IN ('player_safe','gm_private') THEN
    RAISE EXCEPTION 'invalid_worker_role_query' USING errcode='22023';
  END IF;
  SELECT COALESCE(array_agg(DISTINCT role_name ORDER BY role_name),'{}'::text[])
    INTO v_roles
  FROM (
    SELECT unnest(g.allowed_roles) AS role_name
    FROM private.ai_worker_instance_grants g
    JOIN private.ai_workers w ON w.id=g.worker_id
    WHERE g.instance_id=p_instance_id
      AND g.revoked_at IS NULL
      AND w.revoked_at IS NULL
      AND w.last_seen_at >= now()-interval '90 seconds'
      AND (p_context_scope <> 'gm_private' OR g.can_access_gm_context)
  ) active_grants;
  RETURN jsonb_build_object('instance_id',p_instance_id,'context_scope',p_context_scope,'available_roles',to_jsonb(v_roles));
END;
$$;
REVOKE ALL ON FUNCTION public.ai_worker_available_roles(uuid,text)
  FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.ai_worker_available_roles(uuid,text)
  TO service_role;
