-- Data-driven elemental interaction registry and post-expiry contract validator.
create table if not exists private.elemental_interaction_rules (
  interaction_key text primary key,
  source_element text not null,
  target_element text not null,
  interaction_type text not null,
  mechanics jsonb not null default '{}'::jsonb,
  implementation_status text not null default 'needs_specification',
  execution_allowed boolean not null default false,
  missing_fields text[] not null default array[]::text[],
  updated_at timestamptz not null default now(),
  constraint elemental_interaction_status_chk check (implementation_status in ('needs_specification','specified','implemented','disabled')),
  constraint elemental_interaction_key_nonblank_chk check (length(btrim(interaction_key)) > 0),
  constraint elemental_interaction_elements_nonblank_chk check (length(btrim(source_element)) > 0 and length(btrim(target_element)) > 0),
  constraint elemental_interaction_mechanics_object_chk check (jsonb_typeof(mechanics) = 'object')
);
alter table private.elemental_interaction_rules enable row level security;
revoke all on table private.elemental_interaction_rules from public, anon, authenticated;

insert into private.elemental_interaction_rules
(interaction_key,source_element,target_element,interaction_type,mechanics,implementation_status,execution_allowed,missing_fields)
values
('fire_clears_ice_seal','fire','ice','remove_accumulation',
 jsonb_build_object('target_accumulation_key','ice_seal','rank_threshold_tier','B',
 'rank_tier_order',jsonb_build_array('E','D','C','B','A','EX'),
 'at_or_above_threshold',jsonb_build_object('clear','all'),
 'below_threshold',jsonb_build_object('clear_stacks',1),
 'rank_modifier_policy','plus_minus_share_base_tier'),
 'specified',false,array['trusted_elemental_interaction_resolver','spell_rank_validation','transactional_accumulation_clear']),
('water_clears_fire_effects','water','fire','cleanse_effect_family',
 jsonb_build_object('target_effect_family','fire','target_effect_keys',jsonb_build_array('burning','scorch_mark','fire_zone'),
 'removal_scope','source_skill_defined','environmental_effects_require_valid_area_target',true),
 'needs_specification',false,array['water_spell_scope','effect_targeting_and_area_validation','trusted_elemental_interaction_resolver']),
('ice_freezes_water','ice','water','transform_environment',
 jsonb_build_object('result','frozen_water','environmental_result','source_skill_defined',
 'possible_consequences',jsonb_build_array('surface_creation','movement_hazard','movement_restriction'),
 'consequences_are_not_automatic',true),
 'needs_specification',false,array['water_surface_or_wet_target_model','ice_spell_runtime','terrain_effect_resolver']),
('lightning_conducts_through_water','lightning','water','conductive_propagation',
 jsonb_build_object('requires_water_conduction_path',true,'target_selection','source_skill_defined',
 'propagation_range','source_skill_defined','maximum_targets','source_skill_defined',
 'damage_and_resistance','source_skill_defined','does_not_infer_all_water_targets_are_hit',true),
 'needs_specification',false,array['water_conduction_path_model','propagation_geometry','target_cap','damage_formula','resistance_contract','trusted_elemental_interaction_resolver'])
on conflict (interaction_key) do update set
 source_element=excluded.source_element,target_element=excluded.target_element,
 interaction_type=excluded.interaction_type,mechanics=excluded.mechanics,
 implementation_status=excluded.implementation_status,execution_allowed=excluded.execution_allowed,
 missing_fields=excluded.missing_fields,updated_at=now();

create or replace function private.ir_validate_post_expiry_contract(p_source_effect_spec_id uuid,p_expiring_effect_key text)
returns jsonb language plpgsql stable security invoker set search_path = ''
as $function$
declare
 v_spec public.combat_effect_specs%rowtype;
 v_component jsonb;
 v_runtime jsonb;
 v_target_key text;
 v_target_params jsonb;
 v_target_definition public.combat_effect_definitions%rowtype;
 v_blockers jsonb := '[]'::jsonb;
 v_param text;
begin
 if p_source_effect_spec_id is null or nullif(btrim(p_expiring_effect_key),'') is null then
  raise exception '來源技能規格 ID 與到期效果 key 不可為空。';
 end if;
 select * into v_spec from public.combat_effect_specs where id=p_source_effect_spec_id;
 if not found then return jsonb_build_object('ready_for_execution',false,'blockers',jsonb_build_array('source_spec_not_found')); end if;
 if v_spec.source_kind <> 'spell' then v_blockers:=v_blockers||jsonb_build_array('source_kind_must_be_spell'); end if;
 if v_spec.implementation_status <> 'implemented' then v_blockers:=v_blockers||jsonb_build_array('source_spec_not_implemented'); end if;
 if coalesce((v_spec.mechanics->>'execution_allowed')::boolean,false) is not true then v_blockers:=v_blockers||jsonb_build_array('source_execution_not_allowed'); end if;
 if private.ir_jsonb_array_has_items_or_missing(v_spec.mechanics->'missing_fields') then v_blockers:=v_blockers||jsonb_build_array('source_spec_has_missing_fields'); end if;
 select e.value into v_component from jsonb_array_elements(coalesce(v_spec.mechanics->'effect_components','[]'::jsonb)) e(value)
 where e.value->>'effect_key'=p_expiring_effect_key limit 1;
 if v_component is null then
  v_blockers:=v_blockers||jsonb_build_array('expiring_effect_component_not_found');
 elsif private.ir_jsonb_array_has_items_or_missing(v_component->'missing_fields') then
  v_blockers:=v_blockers||jsonb_build_array('expiring_effect_component_has_missing_fields');
 else
  v_runtime:=v_component->'runtime';
  if jsonb_typeof(v_runtime) is distinct from 'object' then
   v_blockers:=v_blockers||jsonb_build_array('expiring_effect_runtime_missing');
  else
   v_target_key:=v_runtime->>'post_expiry_effect_key';
   v_target_params:=v_runtime->'post_expiry_parameters';
   if nullif(btrim(v_target_key),'') is null then
    v_blockers:=v_blockers||jsonb_build_array('post_expiry_effect_key_missing');
   elsif jsonb_typeof(v_target_params) is distinct from 'object' then
    v_blockers:=v_blockers||jsonb_build_array('post_expiry_parameters_missing');
   else
    select * into v_target_definition from public.combat_effect_definitions where effect_key=v_target_key;
    if not found then
     v_blockers:=v_blockers||jsonb_build_array('post_expiry_effect_definition_not_found');
    else
     foreach v_param in array coalesce(v_target_definition.required_parameters,array[]::text[]) loop
      if not (v_target_params ? v_param) or jsonb_typeof(v_target_params->v_param) is null or jsonb_typeof(v_target_params->v_param)='null' then
       v_blockers:=v_blockers||jsonb_build_array('post_expiry_missing_parameter:'||v_param);
      end if;
     end loop;
    end if;
   end if;
  end if;
 end if;
 return jsonb_build_object('ready_for_execution',jsonb_array_length(v_blockers)=0,
  'source_effect_spec_id',v_spec.id,'expiring_effect_key',p_expiring_effect_key,
  'post_expiry_effect_key',v_target_key,'blockers',v_blockers);
end;
$function$;
revoke all on function private.ir_validate_post_expiry_contract(uuid,text) from public, anon, authenticated;
