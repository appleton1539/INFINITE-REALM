-- Prevent player-controlled characters from resolving PvP attacks unilaterally.
-- Until asynchronous player defense reactions are implemented, player-vs-player
-- attacks must be adjudicated by the encounter GM.
do $$
declare
  v_def text;
  v_old text := $old$
 if not v_is_gm and p_defense_mode<>'fixed' then
  raise exception '玩家不能替目標選擇主動防禦；請由 GM 處理防禦反應。';
 end if;
$old$;
  v_new text := $new$
 if not v_is_gm and p_defense_mode<>'fixed' then
  raise exception '玩家不能替目標選擇主動防禦；請由 GM 處理防禦反應。';
 end if;
 select owner_id into v_target_owner
 from public.characters where id=p_target_character_id;
 if not v_is_gm and v_target_owner is not null and v_target_owner<>v_user then
  raise exception '此目標由其他玩家操作；玩家對玩家攻擊必須交由本場 GM 處理，待玩家防禦反應流程完成後再開放直接結算。';
 end if;
$new$;
begin
  select pg_get_functiondef('private.resolve_combat_attack_trusted(uuid,uuid,uuid,text,text,text,text,text)'::regprocedure)
    into v_def;
  if v_def is null then raise exception '找不到可信攻擊函式。'; end if;
  if position('v_target_owner uuid;' in v_def)=0 then
    v_def:=replace(v_def,'v_owner uuid;','v_owner uuid;' || chr(10) || ' v_target_owner uuid;');
  end if;
  if position(v_old in v_def)=0 then
    if position('此目標由其他玩家操作' in v_def)>0 then return; end if;
    raise exception '找不到預期的授權檢查區塊，停止修改。';
  end if;
  v_def:=replace(v_def,v_old,v_new);
  execute v_def;
end $$;
