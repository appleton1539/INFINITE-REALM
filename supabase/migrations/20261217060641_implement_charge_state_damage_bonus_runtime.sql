create or replace function private.ir_apply_charge_bonus_to_damage(
  p_encounter_id uuid,p_actor_character_id uuid,p_technique_id text,p_attributes jsonb,p_base_damage numeric
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_state private.combat_technique_states%rowtype;
  v_bonus_dsl jsonb;
  v_charge_snapshot jsonb;
  v_bonus_result jsonb;
  v_bonus numeric := 0;
  v_total numeric;
  v_transition jsonb;
begin
  if p_encounter_id is null or p_actor_character_id is null or p_technique_id is null
     or p_attributes is null or p_base_damage is null then
    raise exception '蓄力傷害結算缺少必要參數。';
  end if;
  select s.* into v_state
  from private.combat_technique_states s
  join public.combat_encounters e on e.id=s.encounter_id
  where s.encounter_id=p_encounter_id and s.actor_character_id=p_actor_character_id
    and s.technique_id=p_technique_id and s.state_kind='charge' and s.state_status='active'
    and (s.expires_round is null or s.expires_round>=e.round_number)
  order by s.created_at desc limit 1 for update of s;
  if not found then
    return jsonb_build_object('applied',false,'base_damage',p_base_damage,'bonus_damage',0,'total_damage',p_base_damage);
  end if;
  if v_state.state_snapshot#>>'{mechanics,state_action,effect_type}' is distinct from 'charge_damage_bonus' then
    raise exception '蓄力狀態缺少有效的傷害加成規格。';
  end if;
  v_bonus_dsl:=v_state.state_snapshot#>'{mechanics,state_action,damage_bonus_dsl}';
  v_charge_snapshot:=jsonb_build_object(
    'source_kind','technique','source_id',p_technique_id,'spec_id',v_state.spec_id::text,
    'rule_version',v_state.state_snapshot->'rule_version','implementation_status','implemented',
    'mechanics',jsonb_build_object('execution_allowed',true,'missing_fields','[]'::jsonb,'damage_dsl',v_bonus_dsl)
  );
  v_bonus_result:=private.ir_evaluate_technique_damage_dsl(v_charge_snapshot,p_attributes);
  v_bonus:=(v_bonus_result->>'raw_damage')::numeric;
  v_total:=p_base_damage+v_bonus;
  v_transition:=private.ir_transition_technique_state(v_state.id,'consume');
  return jsonb_build_object('applied',true,'state_id',v_state.id,'base_damage',p_base_damage,
    'bonus_damage',v_bonus,'total_damage',v_total,'bonus_resolution',v_bonus_result,'state_transition',v_transition);
end;
$function$;
revoke all on function private.ir_apply_charge_bonus_to_damage(uuid,uuid,text,jsonb,numeric) from public,anon,authenticated;

create or replace function private.ir_consume_charge_state_on_attack_failure()
returns trigger language plpgsql security definer set search_path = ''
as $function$
declare
  v_technique_id text;
  v_state record;
begin
  if new.action_type is distinct from 'attack'
     or new.result not in ('miss','defended','countered')
     or old.result is not distinct from new.result then
    return new;
  end if;
  v_technique_id:=new.roll_data#>>'{server_calculation,technique_id}';
  if nullif(v_technique_id,'') is null then return new; end if;
  for v_state in
    select s.id from private.combat_technique_states s
    where s.encounter_id=new.encounter_id and s.actor_character_id=new.actor_character_id
      and s.technique_id=v_technique_id and s.state_kind='charge' and s.state_status='active'
    for update
  loop
    update private.combat_technique_states set state_status='consumed',updated_at=now()
    where id=v_state.id and state_status='active';
    if found then
      insert into private.combat_technique_state_events(
        state_id,encounter_id,actor_character_id,event_type,performed_by,event_data
      ) values (
        v_state.id,new.encounter_id,new.actor_character_id,'consumed',auth.uid(),
        jsonb_build_object('reason','attack_attempt_failed_to_deal_damage','action_log_id',new.id,
          'technique_id',v_technique_id,'result',new.result)
      );
    end if;
  end loop;
  return new;
end;
$function$;
revoke all on function private.ir_consume_charge_state_on_attack_failure() from public,anon,authenticated;
drop trigger if exists trg_consume_charge_state_on_attack_failure on public.combat_action_logs;
create trigger trg_consume_charge_state_on_attack_failure
after update of result on public.combat_action_logs
for each row
when (new.result in ('miss','defended','countered') and old.result is distinct from new.result)
execute function private.ir_consume_charge_state_on_attack_failure();

do $migration$
declare
  v_validator text;
  v_return_marker text := $marker$ return jsonb_build_object(
  'valid',jsonb_array_length(v_blockers)=0,$marker$;
  v_charge_validation text := $charge$
 if v_spec.source_kind='technique' and v_spec.mechanics->>'state_kind'='charge' then
  v_runtime:=v_spec.mechanics->'state_action';
  if v_spec.mechanics->>'action_mode' is distinct from 'attack'
     or v_runtime->>'effect_type' is distinct from 'charge_damage_bonus'
     or v_runtime->>'target_filter' is distinct from 'self'
     or v_runtime->>'trigger' is distinct from 'next_matching_technique_attack'
     or v_runtime->>'consume_on' is distinct from 'attack_attempt'
     or v_runtime->>'stack_policy' is distinct from 'max'
     or v_runtime->>'interrupt_on_hp_damage' is distinct from 'true'
     or coalesce(v_runtime->>'action_point_cost','') !~ '^[0-9]+$'
     or (v_runtime->>'action_point_cost')::numeric not between 1 and 2
     or coalesce(v_spec.mechanics->>'state_duration_rounds','') !~ '^[0-9]+$'
     or (v_spec.mechanics->>'state_duration_rounds')::numeric not between 1 and 1000
     or coalesce(v_runtime->>'duration_rounds','') !~ '^[0-9]+$'
     or (v_runtime->>'duration_rounds')::integer is distinct from (v_spec.mechanics->>'state_duration_rounds')::integer
     or coalesce((private.ir_validate_damage_dsl(v_runtime->'damage_bonus_dsl')->>'valid')::boolean,false) is not true
     or jsonb_typeof(v_runtime->'damage_bonus_dsl'->'components') is distinct from 'array'
     or jsonb_array_length(v_runtime->'damage_bonus_dsl'->'components')<>1
     or v_runtime->'damage_bonus_dsl'->'components'->0->>'origin' is distinct from 'direct'
     or v_runtime->'damage_bonus_dsl'->'components'->0->>'trigger' is distinct from 'on_hit'
     or v_runtime->'damage_bonus_dsl'->'components'->0->>'damage_class' is distinct from 'physical'
     or v_runtime->'damage_bonus_dsl'->'components'->0 ? 'effect_key' then
   v_blockers:=v_blockers||jsonb_build_array('technique_charge_damage_bonus_contract_invalid');
  end if;
 end if;

$charge$;
  v_start text;
  v_old_start text := $old$
  if v_spec.mechanics->>'action_mode' <> 'stateful_action'
     or v_spec.mechanics->>'state_kind' <> p_state_kind then
    raise exception '戰技規格未宣告相符的狀態行動類型。';
  end if;
  if coalesce(v_spec.mechanics->>'action_point_cost','') !~ '^[0-9]+$'
     or coalesce(v_spec.mechanics->>'state_duration_rounds','') !~ '^[0-9]+$' then
    raise exception '戰技缺少合法的行動點數或狀態持續回合數。';
  end if;
  v_ap_cost := (v_spec.mechanics->>'action_point_cost')::integer;
$old$;
  v_new_start text := $new$
  if v_spec.mechanics->>'state_kind' <> p_state_kind then
    raise exception '戰技規格未宣告相符的狀態行動類型。';
  end if;
  if p_state_kind='charge' then
    if v_spec.mechanics->>'action_mode' <> 'attack'
       or v_spec.mechanics#>>'{state_action,effect_type}' <> 'charge_damage_bonus'
       or coalesce(v_spec.mechanics#>>'{state_action,action_point_cost}','') !~ '^[0-9]+$' then
      raise exception '蓄力戰技缺少有效的攻擊／蓄力規格。';
    end if;
    v_ap_cost := (v_spec.mechanics#>>'{state_action,action_point_cost}')::integer;
  else
    if v_spec.mechanics->>'action_mode' <> 'stateful_action'
       or coalesce(v_spec.mechanics->>'action_point_cost','') !~ '^[0-9]+$' then
      raise exception '戰技缺少合法的狀態行動成本。';
    end if;
    v_ap_cost := (v_spec.mechanics->>'action_point_cost')::integer;
  end if;
  if coalesce(v_spec.mechanics->>'state_duration_rounds','') !~ '^[0-9]+$' then
    raise exception '戰技缺少合法的狀態持續回合數。';
  end if;
$new$;
  v_resolver text;
  v_old_decl text := ' v_note text; v_effect_component jsonb; v_effect_key text; v_effect_result jsonb; v_effect_results jsonb := ''[]''::jsonb;';
  v_new_decl text := $decl$
 v_note text; v_effect_component jsonb; v_effect_key text; v_effect_result jsonb; v_effect_results jsonb := '[]'::jsonb;
 v_charge_result jsonb;
$decl$;
  v_old_eval text := ' v_dsl_result := private.ir_evaluate_technique_damage_dsl(v_snapshot,v_attributes);';
  v_new_eval text := $eval$
 v_dsl_result := private.ir_evaluate_technique_damage_dsl(v_snapshot,v_attributes);
 v_charge_result := private.ir_apply_charge_bonus_to_damage(
   v_log.encounter_id,v_log.actor_character_id,p_technique_id,v_attributes,(v_dsl_result->>'raw_damage')::numeric
 );
 v_dsl_result := v_dsl_result || jsonb_build_object(
   'base_raw_damage',v_dsl_result->'raw_damage',
   'raw_damage',(v_charge_result->>'total_damage')::numeric,
   'charge_state',v_charge_result
 );
$eval$;
begin
  v_validator:=pg_get_functiondef('private.ir_validate_skill_execution_spec(uuid)'::regprocedure);
  if position(v_return_marker in v_validator)=0 then raise exception 'Charge validator insertion marker not found'; end if;
  v_validator:=replace(v_validator,v_return_marker,v_charge_validation||v_return_marker);
  execute v_validator;

  v_start:=pg_get_functiondef('private.ir_start_technique_state(uuid,uuid,uuid,text,text)'::regprocedure);
  if position(v_old_start in v_start)=0 then raise exception 'Charge state start function patch marker not found'; end if;
  v_start:=replace(v_start,v_old_start,v_new_start);
  execute v_start;

  v_resolver:=pg_get_functiondef('private.resolve_combat_technique_damage(uuid,text,numeric)'::regprocedure);
  if position(v_old_decl in v_resolver)=0 or position(v_old_eval in v_resolver)=0 then
    raise exception 'Charge damage resolver patch markers not found';
  end if;
  v_resolver:=replace(v_resolver,v_old_decl,v_new_decl);
  v_resolver:=replace(v_resolver,v_old_eval,v_new_eval);
  execute v_resolver;
end;
$migration$;
