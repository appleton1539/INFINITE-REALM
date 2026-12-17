create or replace function private.ir_get_active_technique_damage_reduction(
  p_encounter_id uuid,
  p_character_id uuid,
  p_damage_class text
)
returns numeric
language sql
stable
security definer
set search_path = ''
as $function$
  select case
    when p_damage_class is distinct from 'physical' then 0::numeric
    else least(80::numeric,coalesce(max(
      case
        when s.state_snapshot#>>'{mechanics,state_action,effect_type}'='physical_damage_reduction'
         and s.state_snapshot#>>'{mechanics,state_action,damage_class_scope}'='physical'
         and s.state_snapshot#>>'{mechanics,state_action,stack_policy}'='max'
         and coalesce(s.state_snapshot#>>'{mechanics,state_action,damage_reduction_percent}','') ~ '^[0-9]+([.][0-9]+)?$'
        then (s.state_snapshot#>>'{mechanics,state_action,damage_reduction_percent}')::numeric
        else 0::numeric
      end
    ),0))
  end
  from private.combat_technique_states s
  join public.combat_encounters e on e.id=s.encounter_id
  where s.encounter_id=p_encounter_id
    and s.actor_character_id=p_character_id
    and s.state_kind='preparation'
    and s.state_status='active'
    and (s.expires_round is null or s.expires_round>=e.round_number);
$function$;

revoke all on function private.ir_get_active_technique_damage_reduction(uuid,uuid,text) from public,anon,authenticated;

do $migration$
declare
  v_validator text;
  v_old_state_branch text := $old$
  else
   v_blockers:=v_blockers||jsonb_build_array('technique_non_damage_effect_executor_not_connected');
  end if;
$old$;
  v_new_state_branch text := $new$
  elsif v_spec.mechanics->>'action_mode'='stateful_action'
     and v_spec.mechanics->>'state_kind'='preparation' then
   v_runtime:=v_spec.mechanics->'state_action';
   if coalesce(v_spec.mechanics->>'action_point_cost','') !~ '^[0-9]+$'
      or (v_spec.mechanics->>'action_point_cost')::numeric not between 1 and 10
      or coalesce(v_spec.mechanics->>'state_duration_rounds','') !~ '^[0-9]+$'
      or (v_spec.mechanics->>'state_duration_rounds')::numeric not between 1 and 1000
      or jsonb_typeof(v_runtime) is distinct from 'object'
      or v_runtime->>'effect_type' is distinct from 'physical_damage_reduction'
      or v_runtime->>'target_filter' is distinct from 'self'
      or v_runtime->>'damage_class_scope' is distinct from 'physical'
      or v_runtime->>'trigger' is distinct from 'while_active'
      or v_runtime->>'stack_policy' is distinct from 'max'
      or coalesce(v_runtime->>'damage_reduction_percent','') !~ '^[0-9]+([.][0-9]+)?$'
      or (v_runtime->>'damage_reduction_percent')::numeric not between 1 and 80
      or coalesce(v_runtime->>'duration_rounds','') !~ '^[0-9]+$'
      or (v_runtime->>'duration_rounds')::integer is distinct from (v_spec.mechanics->>'state_duration_rounds')::integer
      or coalesce(v_runtime->>'interrupt_on_hp_damage','true') not in ('true','false') then
    v_blockers:=v_blockers||jsonb_build_array('technique_preparation_physical_damage_reduction_contract_invalid');
   end if;
  else
   v_blockers:=v_blockers||jsonb_build_array('technique_non_damage_effect_executor_not_connected');
  end if;
$new$;
  v_damage text;
  v_old_decl text := '  v_mitigated numeric;';
  v_new_decl text := $decl$
  v_mitigated numeric;
  v_state_reduction_percent numeric := 0;
  v_state_reduction numeric := 0;
  v_post_state_damage numeric := 0;
$decl$;
  v_old_remaining text := '  v_remaining := v_mitigated;';
  v_new_remaining text := $remain$
  v_state_reduction_percent := case
    when v_log.action_type='attack'
      then private.ir_get_active_technique_damage_reduction(v_enc.id,v_log.target_character_id,'physical')
    else 0
  end;
  v_state_reduction := v_mitigated * v_state_reduction_percent / 100;
  v_post_state_damage := greatest(0,v_mitigated-v_state_reduction);
  v_remaining := v_post_state_damage;
$remain$;
  v_old_event text := 'p_log_id, null, null, p_raw_damage, v_mitigated, v_absorbed,';
  v_new_event text := 'p_log_id, null, null, p_raw_damage, v_post_state_damage, v_absorbed,';
  v_old_json text := '''post_armor_damage'', v_mitigated,';
  v_new_json text := $json$
'post_armor_damage', v_mitigated,
          'technique_state_reduction_percent', v_state_reduction_percent,
          'technique_state_reduction', v_state_reduction,
          'post_state_damage', v_post_state_damage,
$json$;
begin
  v_validator:=pg_get_functiondef('private.ir_validate_skill_execution_spec(uuid)'::regprocedure);
  if position(v_old_state_branch in v_validator)=0 then raise exception 'Technique state validator insertion marker not found'; end if;
  v_validator:=replace(v_validator,v_old_state_branch,v_new_state_branch);
  execute v_validator;

  v_damage:=pg_get_functiondef('private.resolve_combat_damage(uuid,numeric,numeric,text)'::regprocedure);
  if position(v_old_decl in v_damage)=0 or position(v_old_remaining in v_damage)=0
     or position(v_old_event in v_damage)=0 or position(v_old_json in v_damage)=0 then
    raise exception 'Technique state damage integration markers not found';
  end if;
  v_damage:=replace(v_damage,v_old_decl,v_new_decl);
  v_damage:=replace(v_damage,v_old_remaining,v_new_remaining);
  v_damage:=replace(v_damage,v_old_event,v_new_event);
  v_damage:=replace(v_damage,v_old_json,v_new_json);
  execute v_damage;
end;
$migration$;
