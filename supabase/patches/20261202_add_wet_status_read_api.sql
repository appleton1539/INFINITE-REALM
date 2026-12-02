-- Wet status read API. SECURITY INVOKER is intentional: these functions
-- must respect the existing character_effects RLS policies.

CREATE OR REPLACE FUNCTION public.has_active_wet_status(p_character_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path TO ''
AS $function$
  SELECT
    auth.uid() IS NOT NULL
    AND EXISTS (
      SELECT 1
      FROM public.character_effects ce
      WHERE ce.character_id = p_character_id
        AND ce.effect_key = 'wet'
        AND ce.effect_type = 'utility'
        AND ce.status = 'active'
    );
$function$;

CREATE OR REPLACE FUNCTION public.list_active_wet_status_sources(p_character_id uuid)
RETURNS TABLE (
  effect_id uuid,
  source_spell_id text,
  source_cast_log_id uuid,
  source_effect_spec_id uuid,
  remaining_rounds integer,
  created_at timestamptz
)
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path TO ''
AS $function$
  SELECT
    ce.id,
    ce.source_spell_id,
    ce.source_cast_log_id,
    ce.source_effect_spec_id,
    ce.remaining_rounds,
    ce.created_at
  FROM public.character_effects ce
  WHERE auth.uid() IS NOT NULL
    AND ce.character_id = p_character_id
    AND ce.effect_key = 'wet'
    AND ce.effect_type = 'utility'
    AND ce.status = 'active'
  ORDER BY ce.created_at, ce.id;
$function$;

REVOKE ALL ON FUNCTION public.has_active_wet_status(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.list_active_wet_status_sources(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.has_active_wet_status(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.list_active_wet_status_sources(uuid) TO authenticated;
