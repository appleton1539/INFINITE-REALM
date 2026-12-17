-- Persist the selected standard effect key on GM-created character effects.
-- The existing FK validates that the key belongs to combat_effect_definitions.
do $$
declare
  v_oid oid;
  v_ddl text;
  v_new text;
  v_old text;
  v_replacement text;
begin
  select p.oid,pg_get_functiondef(p.oid)
    into v_oid,v_ddl
  from pg_proc p
  join pg_namespace n on n.oid=p.pronamespace
  where n.nspname='private'
    and p.proname='create_character_effect'
    and pg_get_function_identity_arguments(p.oid) =
      'p_cast_log_id uuid, p_target_character_id uuid, p_effect_name text, p_effect_type text, p_amount numeric, p_duration_rounds integer, p_metadata jsonb'
  limit 1;

  if v_oid is null then
    raise exception 'Expected create_character_effect function not found';
  end if;

  v_old := '  insert into public.character_effects(
    character_id,source_cast_log_id,source_spell_id,effect_name,effect_type,
    amount,remaining_rounds,metadata,status,created_by
  ) values (
    p_target_character_id,p_cast_log_id,v_log.spell_id,btrim(p_effect_name),
    p_effect_type,p_amount,p_duration_rounds,v_meta,
    case when v_resisted then ''expired'' else ''active'' end,v_user
  ) returning id into v_id;';

  v_replacement := '  insert into public.character_effects(
    character_id,source_cast_log_id,source_spell_id,effect_name,effect_type,effect_key,
    amount,remaining_rounds,metadata,status,created_by
  ) values (
    p_target_character_id,p_cast_log_id,v_log.spell_id,btrim(p_effect_name),
    p_effect_type,nullif(v_meta->>''effect_key'',''''),p_amount,p_duration_rounds,v_meta,
    case when v_resisted then ''expired'' else ''active'' end,v_user
  ) returning id into v_id;';

  if position(v_old in v_ddl)=0 then
    raise exception 'Expected INSERT fragment not found; refusing unsafe replacement';
  end if;
  v_new:=replace(v_ddl,v_old,v_replacement);
  execute v_new;
end $$;
