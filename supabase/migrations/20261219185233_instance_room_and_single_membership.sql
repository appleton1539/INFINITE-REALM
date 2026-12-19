create or replace function private.ir_assert_user_single_instance_room(
  p_user_id uuid,
  p_instance_id uuid
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if p_user_id is null or p_instance_id is null then
    raise exception '副本房間資料不完整。' using errcode = '22023';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(p_user_id::text, 490123::bigint)
  );

  if exists (
    select 1
    from public.instances i
    where i.gm_id = p_user_id
      and i.id <> p_instance_id
      and i.status in ('draft','recruiting','active')
  ) then
    raise exception '你已建立另一個尚未結束的副本房間。' using errcode = '23505';
  end if;

  if exists (
    select 1
    from public.instance_members m
    join public.instances i on i.id = m.instance_id
    where m.user_id = p_user_id
      and m.instance_id <> p_instance_id
      and m.status in ('pending','approved','active','joined')
      and i.status in ('draft','recruiting','active')
  ) then
    raise exception '你已在另一個副本中報名或加入；先退出該房間才能加入其他副本。' using errcode = '23505';
  end if;
end;
$function$;

create or replace function private.ir_enforce_single_instance_room()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if new.status in ('draft','recruiting','active') then
    perform private.ir_assert_user_single_instance_room(new.gm_id, new.id);
  end if;
  return new;
end;
$function$;

drop trigger if exists ir_enforce_single_instance_room on public.instances;
create trigger ir_enforce_single_instance_room
before insert or update on public.instances
for each row execute function private.ir_enforce_single_instance_room();

create or replace function private.ir_enforce_single_instance_membership()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if new.status in ('pending','approved','active','joined') then
    perform private.ir_assert_user_single_instance_room(new.user_id, new.instance_id);
  end if;
  return new;
end;
$function$;

drop trigger if exists ir_z_enforce_single_instance_membership on public.instance_members;
create trigger ir_z_enforce_single_instance_membership
before insert or update on public.instance_members
for each row execute function private.ir_enforce_single_instance_membership();

create or replace function private.ir_leave_instance(p_instance_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_member_id uuid;
begin
  if v_user_id is null then
    raise exception '請先登入。' using errcode = '28000';
  end if;
  if p_instance_id is null then
    raise exception '副本編號不可為空。' using errcode = '22023';
  end if;

  update public.instance_members
  set status = 'left'
  where instance_id = p_instance_id
    and user_id = v_user_id
    and member_role = 'player'
    and status in ('pending','approved','active','joined')
  returning id into v_member_id;

  if v_member_id is null then
    raise exception '找不到你可退出的副本席位。' using errcode = 'P0002';
  end if;

  return jsonb_build_object(
    'instance_id', p_instance_id,
    'membership_id', v_member_id,
    'status', 'left'
  );
end;
$function$;

create or replace function public.leave_instance(p_instance_id uuid)
returns jsonb
language sql
security invoker
set search_path = ''
as $function$
  select private.ir_leave_instance(p_instance_id);
$function$;

revoke all on function private.ir_assert_user_single_instance_room(uuid,uuid) from public, anon, authenticated;
revoke all on function private.ir_enforce_single_instance_room() from public, anon, authenticated;
revoke all on function private.ir_enforce_single_instance_membership() from public, anon, authenticated;
revoke all on function private.ir_leave_instance(uuid) from public, anon, authenticated;
grant execute on function private.ir_leave_instance(uuid) to authenticated;
revoke all on function public.leave_instance(uuid) from public, anon;
grant execute on function public.leave_instance(uuid) to authenticated;

create or replace function public.get_instance_rosters(p_instance_ids uuid[])
returns table(instance_id uuid, player_name text)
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
  if coalesce(cardinality(p_instance_ids), 0) > 100 then
    raise exception '一次最多查詢 100 個副本名單。' using errcode = '22023';
  end if;

  return query
  select i.id,
         coalesce(nullif(btrim(p.display_name), ''), '未設定暱稱')
  from public.instance_members m
  join public.instances i on i.id = m.instance_id
  left join public.profiles p on p.id = m.user_id
  where i.id = any(coalesce(p_instance_ids, array[]::uuid[]))
    and i.status in ('recruiting','active')
    and (
      i.visibility = 'public'
      or i.gm_id = v_user_id
      or exists (
        select 1
        from public.instance_members mine
        where mine.instance_id = i.id
          and mine.user_id = v_user_id
          and mine.member_role = 'player'
          and mine.status in ('approved','active','joined')
      )
    )
    and m.member_role = 'player'
    and m.status = 'approved'
  order by i.id, coalesce(nullif(btrim(p.display_name), ''), '未設定暱稱');
end;
$function$;

revoke all on function public.get_instance_rosters(uuid[]) from public, anon;
grant execute on function public.get_instance_rosters(uuid[]) to authenticated;
