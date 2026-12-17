do $migration$
declare
  v_definition text;
  v_old_gate text := $old$
  if v_spec.mechanics->>'execution_allowed' is distinct from 'true' then
   v_blockers:=v_blockers||jsonb_build_array('mechanics.execution_allowed 尚未明確設為 true');
  end if;
$old$;
  v_new_gate text := $new$
  -- execution_allowed is an activation gate, not a specification-completeness requirement.
$new$;
  v_old_return text := $old$
 return jsonb_build_object('valid',jsonb_array_length(v_blockers)=0,'blockers',v_blockers,
  'component_count',v_component_count,'spec_id',v_spec.id,'source_kind',v_spec.source_kind,
  'source_id',v_spec.source_id,'damage_dsl_validation',v_dsl_validation);
$old$;
  v_new_return text := $new$
 return jsonb_build_object(
  'valid',jsonb_array_length(v_blockers)=0,
  'blockers',v_blockers,
  'component_count',v_component_count,
  'spec_id',v_spec.id,
  'source_kind',v_spec.source_kind,
  'source_id',v_spec.source_id,
  'damage_dsl_validation',v_dsl_validation,
  'execution_gate_enabled',(v_spec.mechanics->>'execution_allowed'='true'),
  'independent_approval_required',true,
  'validation_scope','specification_completeness_and_runtime_compatibility_only'
 );
$new$;
begin
  v_definition := pg_get_functiondef('private.ir_validate_skill_execution_spec(uuid)'::regprocedure);
  if position(v_old_gate in v_definition)=0 then raise exception 'Expected execution gate block was not found'; end if;
  if position(v_old_return in v_definition)=0 then raise exception 'Expected validator return block was not found'; end if;
  v_definition := replace(v_definition,v_old_gate,v_new_gate);
  v_definition := replace(v_definition,v_old_return,v_new_return);
  execute v_definition;
end;
$migration$;
