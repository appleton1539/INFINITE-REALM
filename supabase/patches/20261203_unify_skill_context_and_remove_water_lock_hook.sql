-- Consolidate skill retrieval into one read-only context API and remove the
-- premature Water Lock-only action hook. Historical patches are retained for
-- auditability; this patch supersedes the Water Lock action-gate integration.

create or replace function private.ir_assert_character_action_allowed(
  p_character_id uuid,
  p_action_category text
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_blocker record;
begin
  if p_character_id is null then
    raise exception '缺少角色 ID，無法檢查行動限制。';
  end if;
  if p_action_category is null or p_action_category not in ('movement','attack','spellcasting','reactions','dodge') then
    raise exception '不支援的行動分類：%',coalesce(p_action_category,'(null)');
  end if;

  select ce.effect_key,ce.effect_name,ce.metadata->'blocked_actions' as blocked_actions
    into v_blocker
  from public.character_effects ce
  where ce.character_id=p_character_id
    and ce.status='active'
    and ce.effect_type='control'
    and jsonb_typeof(ce.metadata->'blocked_actions')='array'
    and (ce.metadata->'blocked_actions') ?| array['all',p_action_category]
  order by ce.created_at,ce.id
  limit 1;

  if found then
    raise exception '角色受到控制效果「%」限制，無法執行此行動（%）。',
      coalesce(v_blocker.effect_name,v_blocker.effect_key,'未知控制效果'),
      p_action_category;
  end if;
end;
$function$;

drop function if exists private.ir_attempt_water_lock_escape_before_action(uuid,text);

create or replace function public.get_skill_context(p_skill_id text)
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $function$
declare
  v_spec public.combat_effect_specs%rowtype;
  v_spell public.spells%rowtype;
  v_has_spell boolean := false;
  v_mechanics jsonb;
  v_missing jsonb;
  v_auto_executable boolean := false;
begin
  if auth.uid() is null then
    raise exception '請先登入才能讀取技能規則。';
  end if;
  if p_skill_id is null or length(btrim(p_skill_id))=0 or length(p_skill_id)>120 then
    raise exception '技能 ID 不合法。';
  end if;

  select * into v_spec
  from public.combat_effect_specs
  where source_id=btrim(p_skill_id)
  limit 1;

  if not found then
    return null;
  end if;

  if v_spec.source_kind='spell' then
    select * into v_spell
    from public.spells
    where id=v_spec.source_id
      and status='published'
    limit 1;
    if not found then
      return null;
    end if;
    v_has_spell := true;
  end if;

  v_mechanics := coalesce(v_spec.mechanics,'{}'::jsonb);
  v_missing := case
    when jsonb_typeof(v_mechanics->'missing_fields')='array'
      then v_mechanics->'missing_fields'
    else jsonb_build_array('missing_fields_not_declared')
  end;

  v_auto_executable :=
    coalesce(v_spec.implementation_status='implemented',false)
    and coalesce(v_mechanics->'execution_allowed'='true'::jsonb,false)
    and jsonb_array_length(v_missing)=0;

  return jsonb_strip_nulls(jsonb_build_object(
    'schema_version',1,
    'id',v_spec.source_id,
    'name',coalesce(case when v_has_spell then v_spell.name end,v_spec.source_name),
    'kind',v_spec.source_kind,
    'category',v_spec.source_category,
    'rank',coalesce(case when v_has_spell then v_spell.rank end,v_spec.source_rank),
    'attribute',case when v_has_spell then v_spell.attribute end,
    'description',coalesce(case when v_has_spell then v_spell.effect_description end,v_spec.source_description),
    'costs',jsonb_build_object(
      'mp',case when v_has_spell then v_spell.mp_cost else null end,
      'ap',v_mechanics->'ap_cost'
    ),
    'targeting',coalesce(v_mechanics->'targeting',v_mechanics#>'{source_contract,targeting}',v_mechanics#>'{source_contract,area}'),
    'range',coalesce(v_mechanics->'cast_range',v_mechanics#>'{source_contract,range}'),
    'duration',coalesce(v_mechanics->'duration',v_mechanics#>'{source_contract,duration}'),
    'checks',jsonb_build_object(
      'hit',v_mechanics->'hit_check',
      'resistance',v_mechanics->'resistance',
      'escape',v_mechanics->'escape_attempts'
    ),
    'effects',jsonb_build_object(
      'type',v_mechanics->'effect_type',
      'key',v_spec.effect_key,
      'components',v_mechanics->'effect_components',
      'source_contract',v_mechanics->'source_contract',
      'statuses_applied',v_mechanics->'status_applied',
      'allowed_actions',v_mechanics->'allowed_actions',
      'blocked_actions',v_mechanics->'blocked_actions'
    ),
    'conditions',jsonb_build_object(
      'conditional',v_mechanics->'conditional',
      'reapplication',v_mechanics->'reapplication',
      'interrupt',v_mechanics->'interrupt_definition',
      'action_completion',v_mechanics->'target_action_completion'
    ),
    'execution',jsonb_build_object(
      'ai_readable',true,
      'implementation_status',v_spec.implementation_status,
      'auto_executable',v_auto_executable,
      'missing_fields',v_missing,
      'policy',v_spec.ai_policy
    ),
    'rules',v_mechanics
  ));
end;
$function$;

revoke all on function public.get_skill_context(text) from public,anon;
grant execute on function public.get_skill_context(text) to authenticated;
