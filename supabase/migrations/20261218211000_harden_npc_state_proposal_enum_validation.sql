-- Harden enum validation so JSON null is not accepted as an omitted status.
do $migration$
declare
  v_oid oid;
  v_def text;
  v_old_status text := $old_status$if v_value ? 'status' and v_value->'status' not in
       ('"unknown"'::jsonb,'"present"'::jsonb,'"trapped"'::jsonb,'"rescued"'::jsonb,'"missing"'::jsonb,'"deceased"'::jsonb,'"inactive"'::jsonb) then$old_status$;
  v_new_status text := $new_status$if v_value ? 'status' and (
       jsonb_typeof(v_value->'status') <> 'string'
       or v_value->>'status' not in ('unknown','present','trapped','rescued','missing','deceased','inactive')
    ) then$new_status$;
  v_old_relationship text := $old_relationship$if v_value ? 'relationship' and v_value->'relationship' not in
       ('"unknown"'::jsonb,'"wary"'::jsonb,'"neutral"'::jsonb,'"cooperative"'::jsonb,'"hostile"'::jsonb,'"unavailable"'::jsonb) then$old_relationship$;
  v_new_relationship text := $new_relationship$if v_value ? 'relationship' and (
       jsonb_typeof(v_value->'relationship') <> 'string'
       or v_value->>'relationship' not in ('unknown','wary','neutral','cooperative','hostile','unavailable')
    ) then$new_relationship$;
begin
  for v_oid in
    select p.oid
    from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname in ('create_ai_story_proposal','review_ai_story_proposal')
  loop
    v_def := pg_get_functiondef(v_oid);
    if position(v_old_status in v_def)=0 or position(v_old_relationship in v_def)=0 then
      raise exception 'Expected NPC enum validation blocks were not found; aborting hardening migration.';
    end if;
    v_def := replace(v_def,v_old_status,v_new_status);
    v_def := replace(v_def,v_old_relationship,v_new_relationship);
    execute v_def;
  end loop;
end;
$migration$;
