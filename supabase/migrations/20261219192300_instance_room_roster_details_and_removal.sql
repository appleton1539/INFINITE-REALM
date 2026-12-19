create or replace function private.ir_get_instance_room_roster(p_instance_id uuid)
returns table(
  member_id uuid,
  player_name text,
  member_status text,
  is_self boolean,
  character_data jsonb
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
begin
  if v_user_id is null then
    raise exception '請先登入。' using errcode = '28000';
  end if;
  if p_instance_id is null or not exists (
    select 1
    from public.instances i
    where i.id = p_instance_id
      and i.status in ('draft','recruiting','active')
      and (
        i.gm_id = v_user_id
        or exists (
          select 1
          from public.instance_members mine
          where mine.instance_id = i.id
            and mine.user_id = v_user_id
            and mine.member_role = 'player'
            and mine.status in ('pending','approved','active','joined')
        )
      )
  ) then
    raise exception '你目前沒有權限查看此副本房間。' using errcode = '42501';
  end if;

  return query
  select m.id,
         coalesce(nullif(btrim(p.display_name), ''), '未設定暱稱'),
         m.status,
         m.user_id = v_user_id,
         jsonb_strip_nulls(jsonb_build_object(
           'cname', coalesce(
             c.character_data->>'cname',
             c.character_data->>'name',
             c.character_data->>'character_name'
           ),
           'ctitle', coalesce(c.character_data->>'ctitle', c.character_data->>'title'),
           'crace', coalesce(c.character_data->>'crace', c.character_data->>'race'),
           'cclass', coalesce(c.character_data->>'cclass', c.character_data->>'class'),
           'cage', coalesce(c.character_data->>'cage', c.character_data->>'age'),
           'corigin', coalesce(c.character_data->>'corigin', c.character_data->>'origin'),
           'attributes', c.character_data->'attributes',
           'derived_stats', c.character_data->'derived_stats'
         ))
  from public.instance_members m
  join public.instances i on i.id = m.instance_id
  left join public.characters c on c.id = m.character_id
  left join public.profiles p on p.id = m.user_id
  where i.id = p_instance_id
    and m.member_role = 'player'
    and (
      (i.gm_id = v_user_id and m.status in ('pending','approved','active','joined'))
      or m.status in ('approved','active','joined')
      or (m.user_id = v_user_id and m.status = 'pending')
    )
  order by case when m.status in ('approved','active','joined') then 0 else 1 end,
           coalesce(nullif(btrim(p.display_name), ''), '未設定暱稱');
end;
$function$;

create or replace function public.get_instance_room_roster(p_instance_id uuid)
returns table(
  member_id uuid,
  player_name text,
  member_status text,
  is_self boolean,
  character_data jsonb
)
language sql
security invoker
set search_path = ''
as $function$
  select * from private.ir_get_instance_room_roster(p_instance_id);
$function$;

create or replace function private.ir_remove_instance_member(p_member_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_member public.instance_members%rowtype;
  v_instance public.instances%rowtype;
begin
  if v_user_id is null then
    raise exception '請先登入。' using errcode = '28000';
  end if;
  if p_member_id is null then
    raise exception '玩家席位編號不可為空。' using errcode = '22023';
  end if;

  select * into v_member
  from public.instance_members
  where id = p_member_id
  for update;
  if not found then
    raise exception '找不到此玩家席位。' using errcode = 'P0002';
  end if;

  select * into v_instance
  from public.instances
  where id = v_member.instance_id
  for update;
  if not found
     or v_instance.gm_id <> v_user_id
     or v_instance.status not in ('recruiting','active') then
    raise exception '只有此副本 GM 可以管理招募中或進行中的玩家席位。' using errcode = '42501';
  end if;
  if v_member.member_role <> 'player'
     or v_member.status not in ('approved','active','joined')
     or v_member.user_id = v_user_id then
    raise exception '只能移除其他已加入的玩家。' using errcode = '22023';
  end if;

  update public.instance_members
  set status = 'removed',
      reviewed_at = now(),
      reviewed_by = v_user_id
  where id = p_member_id;

  return jsonb_build_object(
    'instance_id', v_instance.id,
    'membership_id', p_member_id,
    'status', 'removed'
  );
end;
$function$;

create or replace function public.remove_instance_member(p_member_id uuid)
returns jsonb
language sql
security invoker
set search_path = ''
as $function$
  select private.ir_remove_instance_member(p_member_id);
$function$;

revoke all on function private.ir_get_instance_room_roster(uuid) from public, anon, authenticated;
revoke all on function public.get_instance_room_roster(uuid) from public, anon;
grant execute on function private.ir_get_instance_room_roster(uuid) to authenticated;
grant execute on function public.get_instance_room_roster(uuid) to authenticated;
revoke all on function private.ir_remove_instance_member(uuid) from public, anon, authenticated;
revoke all on function public.remove_instance_member(uuid) from public, anon;
grant execute on function private.ir_remove_instance_member(uuid) to authenticated;
grant execute on function public.remove_instance_member(uuid) to authenticated;
