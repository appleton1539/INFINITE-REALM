-- Trusted, read-only skill-check input preview.
-- Does not convert proficiency to a numeric modifier or execute a check.
create or replace function private.ir_preview_check_inputs(
  p_instance_id uuid,
  p_character_id uuid,
  p_attribute text,
  p_technique_id text,
  p_contract jsonb
)
returns jsonb language plpgsql stable security definer set search_path = ''
as $function$
declare
  v_uid uuid := auth.uid();
  v_instance public.instances%rowtype;
  v_member public.instance_members%rowtype;
  v_character public.characters%rowtype;
  v_attribute jsonb;
  v_attribute_value integer;
  v_attribute_modifier integer;
  v_proficiency integer;
  v_is_gm boolean := false;
  v_validation jsonb;
  v_blockers jsonb := '[]'::jsonb;
  v_uses_proficiency boolean := false;
  v_technique_name text;
  v_technique_status text;
begin
  if v_uid is null then return jsonb_build_object('ready_for_execution',false,'preview_only',true,'blockers',jsonb_build_array('authentication_required')); end if;
  if p_instance_id is null or p_character_id is null then return jsonb_build_object('ready_for_execution',false,'preview_only',true,'blockers',jsonb_build_array('instance_and_character_required')); end if;
  if coalesce(p_attribute,'') not in ('STR','DEX','CON','INT','WIS','CHA','WIL') then return jsonb_build_object('ready_for_execution',false,'preview_only',true,'blockers',jsonb_build_array('attribute_invalid_or_unsupported')); end if;

  v_validation := private.ir_validate_check_dsl(p_contract);
  if coalesce((v_validation->>'valid')::boolean,false) is not true then return jsonb_build_object('ready_for_execution',false,'preview_only',true,'blockers',jsonb_build_array('check_dsl_invalid'),'validation',v_validation); end if;
  if p_contract->>'attribute' is distinct from p_attribute then return jsonb_build_object('ready_for_execution',false,'preview_only',true,'blockers',jsonb_build_array('requested_attribute_mismatch')); end if;

  select * into v_instance from public.instances where id=p_instance_id and status='active';
  if not found then return jsonb_build_object('ready_for_execution',false,'preview_only',true,'blockers',jsonb_build_array('instance_not_active_or_missing')); end if;
  v_is_gm := (v_instance.gm_id=v_uid) or private.ir_is_admin();

  select * into v_member from public.instance_members where instance_id=p_instance_id and character_id=p_character_id and status='approved' limit 1;
  if not found then return jsonb_build_object('ready_for_execution',false,'preview_only',true,'blockers',jsonb_build_array('character_not_approved_instance_member')); end if;

  select * into v_character from public.characters where id=p_character_id and status='active';
  if not found then return jsonb_build_object('ready_for_execution',false,'preview_only',true,'blockers',jsonb_build_array('character_not_active')); end if;
  if v_character.owner_id<>v_member.user_id then return jsonb_build_object('ready_for_execution',false,'preview_only',true,'blockers',jsonb_build_array('character_owner_mismatch')); end if;
  if not v_is_gm and v_member.user_id<>v_uid then return jsonb_build_object('ready_for_execution',false,'preview_only',true,'blockers',jsonb_build_array('not_character_owner_or_gm')); end if;

  v_attribute := v_character.character_data->'attributes'->p_attribute;
  if v_attribute is null then v_blockers := v_blockers || jsonb_build_array('character_attribute_missing');
  elsif jsonb_typeof(v_attribute)='object' then
    if coalesce(v_attribute->>'value','') !~ '^-?[0-9]+$' then v_blockers := v_blockers || jsonb_build_array('character_attribute_format_invalid');
    else v_attribute_value := (v_attribute->>'value')::integer; end if;
  else
    if coalesce(v_attribute #>> '{}','') !~ '^-?[0-9]+$' then v_blockers := v_blockers || jsonb_build_array('character_attribute_format_invalid');
    else v_attribute_value := (v_attribute #>> '{}')::integer; end if;
  end if;
  if v_attribute_value is not null then v_attribute_modifier := floor((v_attribute_value-10)::numeric/2)::integer; end if;

  v_uses_proficiency := exists(select 1 from jsonb_array_elements(p_contract->'modifier_sources') m(value) where m.value->>'source'='proficiency');
  if p_technique_id is not null then
    select ct.proficiency,t.name,t.status into v_proficiency,v_technique_name,v_technique_status
    from public.character_techniques ct join public.techniques t on t.id=ct.technique_id
    where ct.character_id=p_character_id and ct.technique_id=p_technique_id and ct.status='active';
    if not found then v_blockers := v_blockers || jsonb_build_array('technique_not_learned_or_inactive');
    else
      if v_technique_status is distinct from 'published' then v_blockers := v_blockers || jsonb_build_array('technique_catalog_not_published'); end if;
      if v_uses_proficiency then v_blockers := v_blockers || jsonb_build_array('proficiency_conversion_rule_not_defined'); end if;
    end if;
  elsif v_uses_proficiency then v_blockers := v_blockers || jsonb_build_array('proficiency_source_requires_technique_id');
  end if;

  return jsonb_build_object('ready_for_execution',false,'preview_only',true,
    'authorized_role',case when v_is_gm then 'gm_or_admin' else 'character_owner' end,
    'instance_id',p_instance_id,'character_id',p_character_id,'attribute',p_attribute,
    'attribute_value',v_attribute_value,'attribute_modifier',v_attribute_modifier,
    'technique',case when p_technique_id is null then null else jsonb_build_object('id',p_technique_id,'name',v_technique_name,'status',v_technique_status,'proficiency_raw',v_proficiency) end,
    'modifier_sources_requested',p_contract->'modifier_sources',
    'situational_modifier','not resolved; trusted scene source not implemented',
    'blockers',v_blockers,'validation',v_validation,
    'note','Read-only trusted input preview. No proficiency conversion, DC resolution, dice roll, resource consumption, or effect application.');
end;
$function$;
revoke all on function private.ir_preview_check_inputs(uuid,uuid,text,text,jsonb) from public, anon, authenticated;
