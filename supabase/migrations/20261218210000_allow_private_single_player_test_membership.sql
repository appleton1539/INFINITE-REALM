do $migration$
declare
  v_def text;
  v_old text := 'if v_instance.visibility <> ''public'' and v_instance.gm_id <> auth.uid() then';
  v_new text := 'if v_instance.visibility <> ''public'' and not (v_instance.test_mode is true and v_instance.visibility = ''private'' and v_instance.max_players = 1) and v_instance.gm_id <> auth.uid() then';
begin
  v_def := pg_get_functiondef('private.ir_validate_instance_member_insert()'::regprocedure);
  if position(v_old in v_def) = 0 then
    raise exception 'Expected private-instance membership guard not found; aborting';
  end if;
  v_def := replace(v_def, v_old, v_new);
  execute v_def;
end;
$migration$;