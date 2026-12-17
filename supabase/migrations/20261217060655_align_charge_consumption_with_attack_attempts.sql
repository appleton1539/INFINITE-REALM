do $migration$
declare v_def text;
begin
 v_def:=pg_get_functiondef('private.ir_validate_skill_execution_spec(uuid)'::regprocedure);
 if position($old$or v_runtime->>'consume_on' is distinct from 'hit_or_miss'$old$ in v_def)=0 then
  raise exception 'Charge consume_on validator marker not found';
 end if;
 v_def:=replace(v_def,$old$or v_runtime->>'consume_on' is distinct from 'hit_or_miss'$old$,
                       $new$or v_runtime->>'consume_on' is distinct from 'attack_attempt'$new$);
 execute v_def;
end;
$migration$;
