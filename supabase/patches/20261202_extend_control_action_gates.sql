-- 2026-12-02
-- Complete centralized control-action checks for the remaining trusted
-- counter-attack and player-defense entry points.

do $do$
declare v_def text; v_old text;
begin
  v_def := pg_get_functiondef('private.resolve_combat_counter_attack_trusted(uuid,text,text)'::regprocedure);
  v_old := $old$if exists(select 1 from public.character_effects e where e.character_id=v_counterer.character_id
   and e.status='active' and e.effect_type='control'
   and coalesce(e.metadata->'blocked_actions','[]'::jsonb) ?| array['all','attack','reactions']) then
  raise exception '反擊者受到控制效果限制。';
 end if;$old$;
  if position(v_old in v_def)=0 then raise exception 'Counter attack gate pattern not found; aborting.'; end if;
  execute replace(v_def,v_old,'perform private.ir_assert_character_action_allowed(v_counterer.character_id,''reactions''); perform private.ir_assert_character_action_allowed(v_counterer.character_id,''attack'');');

  v_def := pg_get_functiondef('private.resolve_combat_player_defense(uuid,text,text)'::regprocedure);
  v_old := $old$if exists(select 1 from public.character_effects e where e.character_id=v_req.defender_character_id
  and e.status='active' and e.effect_type='control'
  and coalesce(e.metadata->'blocked_actions','[]'::jsonb) ?| array['all','reactions']) then
  raise exception '角色受到控制效果限制，無法進行防禦反應。';
 end if;$old$;
  if position(v_old in v_def)=0 then raise exception 'Player defense gate pattern not found; aborting.'; end if;
  execute replace(v_def,v_old,'perform private.ir_assert_character_action_allowed(v_req.defender_character_id,''reactions'');');
end
$do$;
