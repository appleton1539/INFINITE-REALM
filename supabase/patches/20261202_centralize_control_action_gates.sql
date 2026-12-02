-- 2026-12-02
-- Centralize action-category checks against active control effects.
-- The helper is private and callable only from trusted SECURITY DEFINER
-- combat entry points. This does not enable any new status effect by itself.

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
  if p_action_category is null or p_action_category not in ('movement','attack','spellcasting','reactions') then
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

revoke all on function private.ir_assert_character_action_allowed(uuid,text) from public,anon,authenticated;
comment on function private.ir_assert_character_action_allowed(uuid,text)
is 'Centralized server-side gate for action categories blocked by active control effects. Must be called by trusted combat action entry points.';

do $do$
declare
  v_def text;
  v_old text;
begin
  v_def := pg_get_functiondef('private.cast_character_spell(uuid,text,integer)'::regprocedure);
  v_old := 'if exists(select 1 from public.character_effects e where e.character_id=p_character_id and e.status=''active'' and e.effect_type=''control'' and coalesce(e.metadata->''blocked_actions'',''[]''::jsonb) ?| array[''all'',''spellcasting'']) then raise exception ''目前受到控制效果限制，無法施放法術。'';end if;';
  if position(v_old in v_def)=0 then raise exception 'Spellcasting action gate pattern not found; aborting.'; end if;
  execute replace(v_def,v_old,'perform private.ir_assert_character_action_allowed(p_character_id,''spellcasting'');');

  v_def := pg_get_functiondef('private.ir_move_combat_unit(uuid,uuid,integer,integer)'::regprocedure);
  v_old := 'if exists(select 1 from public.character_effects ce where ce.character_id=p_character_id and ce.status=''active'' and ce.effect_type=''control'' and coalesce(ce.metadata->''blocked_actions'',''[]''::jsonb) ?| array[''all'',''movement'']) then raise exception ''角色受到控制效果限制，無法移動。''; end if;';
  if position(v_old in v_def)=0 then raise exception 'Movement action gate pattern not found; aborting.'; end if;
  execute replace(v_def,v_old,'perform private.ir_assert_character_action_allowed(p_character_id,''movement'');');

  v_def := pg_get_functiondef('private.resolve_combat_attack(uuid,uuid,uuid,text,integer,integer,text,text,text,integer,integer,integer,integer,integer)'::regprocedure);
  v_old := 'if exists(select 1 from public.character_effects e where e.character_id=p_actor_character_id and e.status=''active'' and e.effect_type=''control'' and coalesce(e.metadata->''blocked_actions'',''[]''::jsonb) ?| array[''all'',''attack'']) then raise exception ''角色受到控制效果限制，無法攻擊。'';end if;';
  if position(v_old in v_def)=0 then raise exception 'Attack action gate pattern not found; aborting.'; end if;
  v_def := replace(v_def,v_old,'perform private.ir_assert_character_action_allowed(p_actor_character_id,''attack'');');

  v_old := 'if exists(select 1 from public.character_effects e where e.character_id=p_target_character_id and e.status=''active'' and e.effect_type=''control'' and coalesce(e.metadata->''blocked_actions'',''[]''::jsonb) ?| array[''all'',''reactions'']) then raise exception ''目標受到控制效果限制，無法進行防禦反應。'';end if;';
  if position(v_old in v_def)=0 then raise exception 'Reaction action gate pattern not found; aborting.'; end if;
  execute replace(v_def,v_old,'perform private.ir_assert_character_action_allowed(p_target_character_id,''reactions'');');
end
$do$;
