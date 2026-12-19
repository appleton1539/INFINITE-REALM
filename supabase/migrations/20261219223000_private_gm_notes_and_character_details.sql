drop policy if exists "users read GM notes for readable instances" on public.instance_gm_notes;
drop policy if exists "instance gms read their private notes" on public.instance_gm_notes;
create policy "instance gms read their private notes"
on public.instance_gm_notes for select to authenticated
using (
  gm_id = (select auth.uid())
  and exists (
    select 1
    from public.instances i
    where i.id = instance_id
      and i.gm_id = (select auth.uid())
  )
);

create or replace function private.ir_can_read_instance_character_portrait(p_path text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select auth.uid() is not null and exists (
    select 1
    from public.characters c
    join public.instance_members target
      on target.character_id = c.id
     and target.member_role = 'player'
    join public.instances i
      on i.id = target.instance_id
     and i.status in ('recruiting','active')
    where c.portrait_path = p_path
      and (
        (
          i.gm_id = auth.uid()
          and target.status in ('pending','approved','active','joined')
        )
        or (
          target.status in ('approved','active','joined')
          and exists (
            select 1
            from public.instance_members viewer
            where viewer.instance_id = i.id
              and viewer.user_id = auth.uid()
              and viewer.member_role = 'player'
              and viewer.status in ('pending','approved','active','joined')
          )
        )
      )
  );
$function$;

revoke all on function private.ir_can_read_instance_character_portrait(text) from public, anon, authenticated;
grant execute on function private.ir_can_read_instance_character_portrait(text) to authenticated;

drop policy if exists "instance members read room character portraits" on storage.objects;
create policy "instance members read room character portraits"
on storage.objects for select to authenticated
using (
  bucket_id = 'character-images'
  and private.ir_can_read_instance_character_portrait(name)
);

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
  v_is_gm boolean;
begin
  if v_user_id is null then
    raise exception '請先登入。' using errcode = '28000';
  end if;

  select exists (
    select 1
    from public.instances i
    where i.id = p_instance_id
      and i.gm_id = v_user_id
      and i.status in ('draft','recruiting','active')
  ) into v_is_gm;

  if not v_is_gm and not exists (
    select 1
    from public.instances i
    where i.id = p_instance_id
      and i.status in ('draft','recruiting','active')
      and exists (
        select 1
        from public.instance_members m
        where m.instance_id = i.id
          and m.user_id = v_user_id
          and m.member_role = 'player'
          and m.status in ('pending','approved','active','joined')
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
           'cname', coalesce(c.character_data->>'cname', c.character_data->>'name', c.character_data->>'character_name'),
           'ctitle', coalesce(c.character_data->>'ctitle', c.character_data->>'title'),
           'crace', coalesce(c.character_data->>'crace', c.character_data->>'race'),
           'cclass', coalesce(c.character_data->>'cclass', c.character_data->>'class'),
           'cgender', coalesce(c.character_data->>'cgender', c.character_data->>'gender'),
           'cage', coalesce(c.character_data->>'cage', c.character_data->>'age'),
           'corigin', coalesce(c.character_data->>'corigin', c.character_data->>'origin'),
           'cappearance', coalesce(c.character_data->>'cappearance', c.character_data->>'appearance'),
           'cbackground', coalesce(c.character_data->>'cbackground', c.character_data->>'background'),
           'attributes', c.character_data->'attributes',
           'derived_stats', c.character_data->'derived_stats',
           'known_skills', coalesce(c.character_data->'known_skills', c.character_data->'skills'),
           'known_spells', coalesce(c.character_data->'known_spells', c.character_data->'spells'),
           'known_passives', coalesce(c.character_data->'known_passives', c.character_data->'passives'),
           'cskills', c.character_data->'cskills',
           'cgear', coalesce(c.character_data->'cgear', c.character_data->'gear'),
           'portrait_path', c.portrait_path,
           'is_test_character', c.is_test_character
         ))
  from public.instance_members m
  left join public.characters c on c.id = m.character_id
  left join public.profiles p on p.id = m.user_id
  where m.instance_id = p_instance_id
    and m.member_role = 'player'
    and not exists (
      select 1
      from public.instance_member_blocks b
      where b.instance_id = m.instance_id
        and b.user_id = m.user_id
    )
    and (
      (v_is_gm and m.status in ('pending','approved','active','joined'))
      or m.status in ('approved','active','joined')
      or (m.user_id = v_user_id and m.status = 'pending')
    )

  union all

  select b.id,
         coalesce(nullif(btrim(p.display_name), ''), '未設定暱稱'),
         'blocked'::text,
         false,
         null::jsonb
  from public.instance_member_blocks b
  left join public.profiles p on p.id = b.user_id
  where v_is_gm
    and b.instance_id = p_instance_id

  order by 3, 2, 1;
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

revoke all on function private.ir_get_instance_room_roster(uuid) from public, anon, authenticated;
grant execute on function private.ir_get_instance_room_roster(uuid) to authenticated;
revoke all on function public.get_instance_room_roster(uuid) from public, anon;
grant execute on function public.get_instance_room_roster(uuid) to authenticated;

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
  order by i.id, coalesce(nullif(btrim(p.display_name), ''), '未設定暱稱'), m.id;
end;
$function$;

revoke all on function public.get_instance_rosters(uuid[]) from public, anon;
grant execute on function public.get_instance_rosters(uuid[]) to authenticated;
