-- Water Lock (SPELL-WAT-002): defense reactions do not count as the
-- target's next completed active action and do not trigger an escape attempt.
-- User decision B: block, dodge, and counter are excluded reactions.
-- The actual post-completion expiry hook is a separate implementation step.

update public.combat_effect_specs
set mechanics = jsonb_set(
  mechanics,
  '{target_action_completion}',
  jsonb_build_object(
    'expiry_policy', 'expire_after_first_completed_active_action_by_target',
    'qualifying_action_categories', jsonb_build_array('movement','attack','spellcasting'),
    'excluded_action_categories', jsonb_build_array('reactions','dodge'),
    'excluded_reaction_types', jsonb_build_array('block','dodge','counter'),
    'defense_reactions_count_as_target_action', false,
    'completion_requirement', 'formal_action_resolution_must_be_completed_not_merely_submitted_or_pending',
    'expiry_scope', 'remove_only_this_water_lock_bind_and_its_source_scoped_wet',
    'escape_attempt_on_excluded_reaction', false
  ),
  true
),
updated_at=now(),
rule_version=rule_version+1
where source_id='SPELL-WAT-002'
  and implementation_status='needs_specification'
  and coalesce(mechanics->'execution_allowed','false'::jsonb)='false'::jsonb
  and mechanics->'target_action_completion' is null;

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

  if p_action_category in ('movement','attack','spellcasting') then
    perform private.ir_attempt_water_lock_escape_before_action(p_character_id,p_action_category);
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

revoke all on function private.ir_assert_character_action_allowed(uuid,text) from public,anon,authenticated;
