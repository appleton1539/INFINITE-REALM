do $migration$
declare
  v_validator text;
  v_validator_marker text := $marker$ if nullif(v_spec.source_id,'') is null or nullif(v_spec.source_name,'') is null then$marker$;
  v_validator_insert text := $insert$
 if v_spec.source_kind='spell' then
  if jsonb_typeof(v_spec.mechanics->'action_point_cost') is distinct from 'number'
     or (v_spec.mechanics->>'action_point_cost')::numeric < 0
     or (v_spec.mechanics->>'action_point_cost')::numeric > 10
     or (v_spec.mechanics->>'action_point_cost')::numeric <> trunc((v_spec.mechanics->>'action_point_cost')::numeric) then
   v_blockers:=v_blockers||jsonb_build_array('spell_action_point_cost_must_be_integer_0_to_10');
  end if;
 end if;

$insert$;
  v_cast text;
  v_old_decl text := 'v_encounter_id uuid;v_round integer;v_active_index integer;v_part public.combat_participants%rowtype;v_ap_cost integer:=0;v_action_log uuid;';
  v_new_decl text := 'v_encounter_id uuid;v_round integer;v_active_index integer;v_part public.combat_participants%rowtype;v_ap_cost integer:=0;v_action_log uuid;v_spec_id uuid;v_spec_mechanics jsonb;';
  v_old_gate text := 'perform private.ir_assert_skill_execution_ready(''spell'',p_spell_id);';
  v_new_gate text := $new$ v_spec_id:=private.ir_assert_skill_execution_ready('spell',p_spell_id);
 select mechanics into v_spec_mechanics from public.combat_effect_specs where id=v_spec_id;
 if v_encounter_id is not null then
  if jsonb_typeof(v_spec_mechanics->'action_point_cost') is distinct from 'number'
     or (v_spec_mechanics->>'action_point_cost')::numeric < 0
     or (v_spec_mechanics->>'action_point_cost')::numeric > 10
     or (v_spec_mechanics->>'action_point_cost')::numeric <> trunc((v_spec_mechanics->>'action_point_cost')::numeric) then
   raise exception '法術規格缺少合法的伺服器端 AP 成本。';
  end if;
  v_ap_cost:=(v_spec_mechanics->>'action_point_cost')::integer;
  if v_part.current_action_points<v_ap_cost then
   raise exception '行動點數不足：施法需要 % AP，目前剩餘 % AP。',v_ap_cost,v_part.current_action_points;
  end if;
 end if;$new$;
  v_old_ap text := $old$
   if p_action_point_cost is null or p_action_point_cost<0 then raise exception '施法行動點數消耗不合法。';end if;
   if v_part.current_action_points<p_action_point_cost then raise exception '行動點數不足：施法需要 % AP，目前剩餘 % AP。',p_action_point_cost,v_part.current_action_points;end if;
   v_ap_cost:=p_action_point_cost;
$old$;
  v_new_ap text := '   null;';
begin
  v_validator:=pg_get_functiondef('private.ir_validate_skill_execution_spec(uuid)'::regprocedure);
  if position(v_validator_marker in v_validator)=0 then raise exception 'Validator insertion marker not found'; end if;
  if position('spell_action_point_cost_must_be_integer_0_to_10' in v_validator)>0 then raise exception 'Spell AP validation already exists'; end if;
  v_validator:=replace(v_validator,v_validator_marker,v_validator_insert||v_validator_marker);
  execute v_validator;

  v_cast:=pg_get_functiondef('private.cast_character_spell(uuid,text,integer)'::regprocedure);
  if position(v_old_decl in v_cast)=0 or position(v_old_gate in v_cast)=0 or position(v_old_ap in v_cast)=0 then
    raise exception 'Spell casting function patch markers not found';
  end if;
  v_cast:=replace(v_cast,v_old_decl,v_new_decl);
  v_cast:=replace(v_cast,v_old_ap,v_new_ap);
  v_cast:=replace(v_cast,v_old_gate,v_new_gate);
  execute v_cast;
end;
$migration$;
