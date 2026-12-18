-- Expose a service-role-only RPC wrapper in the public API schema.
-- The underlying suggestion table and implementation remain in the private schema.
create or replace function public.create_ai_instance_check_suggestion(
  p_instance_id uuid,
  p_gm_user_id uuid,
  p_base_revision integer,
  p_character_id uuid,
  p_attribute text,
  p_reason text,
  p_rationale text
)
returns jsonb
language sql
security definer
set search_path=''
as $function$
  select private.create_ai_instance_check_suggestion(
    p_instance_id,p_gm_user_id,p_base_revision,p_character_id,
    p_attribute,p_reason,p_rationale
  );
$function$;
revoke all on function public.create_ai_instance_check_suggestion(uuid,uuid,integer,uuid,text,text,text) from public,anon,authenticated;
grant execute on function public.create_ai_instance_check_suggestion(uuid,uuid,integer,uuid,text,text,text) to service_role;
