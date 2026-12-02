-- Enforce approved instance membership before any Luck reserve deduction.
-- Preserve the existing resolver body and replace only its ownership guard.
do $$
declare
  v_def text;
  v_old text := $old$  if not v_is_gm and v_character.owner_id<>v_uid then
    raise exception '只能使用自己角色的運氣儲備。';
  end if;$old$;
  v_new text := $new$  if not exists (
    select 1
    from public.instance_members im
    where im.instance_id = v_roll.instance_id
      and im.character_id = v_character_id
      and im.user_id = v_character.owner_id
      and im.status = 'approved'
  ) then
    raise exception '此角色不是該副本已核准的參與角色，不能使用運氣儲備。';
  end if;

  if not v_is_gm and (
    v_character.owner_id <> v_uid
    or v_roll.user_id <> v_uid
  ) then
    raise exception '只能使用自己角色且由自己擲出的骰子。';
  end if;$new$;
begin
  select pg_get_functiondef('private.ir_adjust_instance_dice_with_luck(uuid,integer)'::regprocedure) into v_def;
  if position(v_old in v_def)=0 then
    raise exception 'Expected authorization block not found; migration aborted.';
  end if;
  v_def := replace(v_def,v_old,v_new);
  execute v_def;
end $$;
