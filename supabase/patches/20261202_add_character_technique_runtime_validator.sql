-- Read-only validator for the existing character_techniques progression model.
-- Does not alter learned techniques, proficiency, or combat execution.
create or replace function private.ir_validate_character_technique_runtime(
  p_character_id uuid,
  p_technique_id text
)
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $function$
declare
  v_learned public.character_techniques%rowtype;
  v_tech public.techniques%rowtype;
  v_spec public.combat_effect_specs%rowtype;
  v_has_spec boolean := false;
  v_blockers jsonb := '[]'::jsonb;
  v_contract jsonb;
  v_missing jsonb;
begin
  if p_character_id is null or p_technique_id is null or btrim(p_technique_id) = '' then
    return jsonb_build_object('ready_for_execution',false,'preview_only',true,'blockers',jsonb_build_array('character_id_and_technique_id_required'));
  end if;

  select * into v_learned from public.character_techniques
  where character_id=p_character_id and technique_id=p_technique_id and status='active';
  if not found then v_blockers := v_blockers || jsonb_build_array('technique_not_learned_or_inactive'); end if;

  select * into v_tech from public.techniques where id=p_technique_id and status='published';
  if not found then v_blockers := v_blockers || jsonb_build_array('technique_catalog_entry_not_published'); end if;

  select * into v_spec from public.combat_effect_specs
  where source_kind='technique' and source_id=p_technique_id
  order by rule_version desc, updated_at desc limit 1;
  v_has_spec := found;

  if not v_has_spec then
    v_blockers := v_blockers || jsonb_build_array('technique_runtime_spec_missing');
  else
    if v_spec.implementation_status <> 'implemented' then
      v_blockers := v_blockers || jsonb_build_array('technique_spec_not_implemented');
    end if;
    if v_spec.mechanics->>'execution_allowed' is distinct from 'true' then
      v_blockers := v_blockers || jsonb_build_array('technique_execution_gate_closed');
    end if;
    v_missing := v_spec.mechanics->'missing_fields';
    if jsonb_typeof(v_missing) is distinct from 'array' or jsonb_array_length(v_missing) > 0 then
      v_blockers := v_blockers || jsonb_build_array('technique_spec_missing_fields_not_resolved');
    end if;
    if jsonb_typeof(v_spec.mechanics->'check_dsl') is distinct from 'object' then
      v_blockers := v_blockers || jsonb_build_array('trusted_check_dsl_missing');
    end if;
  end if;

  v_contract := jsonb_build_object(
    'technique_id',p_technique_id,
    'learned',v_learned.character_id is not null,
    'proficiency',case when v_learned.character_id is not null then v_learned.proficiency else null end,
    'catalog_published',v_tech.id is not null,
    'spec_found',v_has_spec,
    'spec_id',case when v_has_spec then v_spec.id else null end,
    'rule_version',case when v_has_spec then v_spec.rule_version else null end,
    'legacy_catalog_fields',case when v_tech.id is not null then jsonb_build_object(
      'rank',v_tech.rank,'primary_attribute',v_tech.primary_attribute,
      'attribute_coefficient',v_tech.attribute_coefficient,
      'mp_cost',v_tech.mp_cost,'damage_dice',v_tech.damage_dice
    ) else '{}'::jsonb end
  );

  return jsonb_build_object('ready_for_execution',jsonb_array_length(v_blockers)=0,
    'preview_only',true,'contract',v_contract,'blockers',v_blockers);
end;
$function$;
revoke all on function private.ir_validate_character_technique_runtime(uuid,text) from public,anon,authenticated;

-- Fixture: known catalog/spec entry, intentionally unknown character UUID.
-- Expected: published catalog + spec found, but not learned and not executable.
do $test$
declare r jsonb;
begin
  r := private.ir_validate_character_technique_runtime(
    '00000000-0000-0000-0000-000000000001'::uuid,'MAR-002');
  if r->>'ready_for_execution' <> 'false'
     or not ((r->'blockers') @> '["technique_not_learned_or_inactive"]'::jsonb)
     or not ((r->'blockers') @> '["technique_spec_not_implemented"]'::jsonb)
     or not ((r->'blockers') @> '["trusted_check_dsl_missing"]'::jsonb) then
    raise exception 'Technique runtime validator fixture failed: %',r;
  end if;
end;
$test$;
