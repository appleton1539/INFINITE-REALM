-- Scoped Luck reserve reader for the active instance.
create or replace function private.ir_get_instance_character_luck_reserve(
  p_instance_id uuid,
  p_character_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid := auth.uid();
  v_instance public.instances%rowtype;
  v_character public.characters%rowtype;
  v_is_gm boolean := false;
  v_is_owner boolean := false;
begin
  if v_uid is null then raise exception '請先登入。'; end if;
  if p_instance_id is null or p_character_id is null then raise exception '請提供副本與角色。'; end if;

  select * into v_instance from public.instances
  where id = p_instance_id and status = 'active';
  if not found then raise exception '副本不存在或目前未進行。'; end if;

  select * into v_character from public.characters
  where id = p_character_id and status = 'active';
  if not found then raise exception '角色不存在或目前不可使用運氣。'; end if;

  v_is_gm := v_instance.gm_id = v_uid or private.ir_is_admin();
  v_is_owner := v_character.owner_id = v_uid;

  if not exists (
    select 1 from public.instance_members im
    where im.instance_id = p_instance_id
      and im.character_id = p_character_id
      and im.user_id = v_character.owner_id
      and im.status = 'approved'
  ) then raise exception '此角色不是該副本已核准的參與角色。'; end if;

  if not v_is_owner and not v_is_gm then
    raise exception '只能查看自己角色的運氣儲備；GM 可查看副本內已核准角色。';
  end if;

  return jsonb_build_object('character_id',v_character.id,'luck_reserve',v_character.luck_reserve);
end;
$function$;

revoke all on function private.ir_get_instance_character_luck_reserve(uuid,uuid) from public,anon;
grant execute on function private.ir_get_instance_character_luck_reserve(uuid,uuid) to authenticated;

create or replace function public.get_instance_character_luck_reserve(uuid,uuid)
returns jsonb language sql security invoker set search_path = ''
as $function$ select private.ir_get_instance_character_luck_reserve($1,$2); $function$;

revoke all on function public.get_instance_character_luck_reserve(uuid,uuid) from public,anon;
grant execute on function public.get_instance_character_luck_reserve(uuid,uuid) to authenticated;
