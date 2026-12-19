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
  RETURN jsonb_build_object('workers',COALESCE((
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
  ),'[]'::jsonb));
END;
$$;
REVOKE ALL ON FUNCTION public.gm_list_instance_ai_workers(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.gm_list_instance_ai_workers(uuid) TO authenticated;
