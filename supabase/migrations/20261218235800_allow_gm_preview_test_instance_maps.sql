-- Permit only the owning GM/admin to preview map state for recruiting developer test instances.
-- The game clock remains read-only during recruitment: gm_advance_instance_time still requires status='active'.
create or replace function public.get_instance_world_state(p_instance_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_instance public.instances%rowtype;
  v_state private.instance_world_states%rowtype;
  v_clock private.instance_game_clocks%rowtype;
  v_logs jsonb;
begin
  if v_user is null then raise exception '請先登入。' using errcode='42501'; end if;
  select * into v_instance from public.instances i
   where i.id=p_instance_id
     and (i.status='active' or (i.test_mode and i.status='recruiting'
       and (i.gm_id=v_user or private.ir_is_admin())));
  if not found then return jsonb_build_object('status','instance_not_active'); end if;
  if not (
    v_instance.gm_id=v_user or private.ir_is_admin()
    or exists(select 1 from public.instance_members m
      where m.instance_id=p_instance_id and m.user_id=v_user
        and m.member_role='player' and m.status in ('approved','active','joined'))
  ) then
    raise exception '沒有讀取此副本地圖與時間的權限。' using errcode='42501';
  end if;

  insert into private.instance_world_states(instance_id)
    values(p_instance_id) on conflict(instance_id) do nothing;
  insert into private.instance_game_clocks(instance_id)
    values(p_instance_id) on conflict(instance_id) do nothing;
  select * into v_state from private.instance_world_states where instance_id=p_instance_id;
  select * into v_clock from private.instance_game_clocks where instance_id=p_instance_id;

  select coalesce(jsonb_agg(jsonb_build_object(
    'id',x.id,'seconds_delta',x.seconds_delta,'total_after_seconds',x.total_after_seconds,
    'reason',x.reason,'source',x.source,'created_at',x.created_at
  ) order by x.created_at desc,x.id desc),'[]'::jsonb)
  into v_logs
  from (select * from private.instance_time_logs
        where instance_id=p_instance_id order by created_at desc,id desc limit 30) x;

  return jsonb_build_object(
    'status','world_state_loaded',
    'map_state',jsonb_build_object(
      'current_region_key',v_state.current_region_key,
      'current_position',v_state.current_position,
      'region_map',v_state.region_map,
      'world_map',v_state.world_map,
      'explored',v_state.explored
    ),
    'clock',jsonb_build_object(
      'elapsed_game_seconds',v_clock.elapsed_game_seconds,
      'updated_at',v_clock.updated_at
    ),
    'time_logs',v_logs
  );
end;
$$;

revoke all on function public.get_instance_world_state(uuid) from public,anon;
grant execute on function public.get_instance_world_state(uuid) to authenticated;

create or replace function public.gm_save_instance_world_state(
  p_instance_id uuid,
  p_map_state jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare v_user uuid := auth.uid();
begin
  if v_user is null then raise exception '請先登入。' using errcode='42501'; end if;
  if not exists(select 1 from public.instances i
    where i.id=p_instance_id
      and (i.gm_id=v_user or private.ir_is_admin())
      and (i.status='active' or (i.test_mode and i.status='recruiting'))) then
    raise exception '只有本副本 GM 或管理員可以編輯進行中或招募中的測試副本地圖。' using errcode='42501';
  end if;
  if jsonb_typeof(p_map_state)<>'object'
     or pg_column_size(p_map_state)>262144 then
    raise exception '地圖資料格式錯誤或超過 256 KB。' using errcode='22023';
  end if;
  if jsonb_typeof(coalesce(p_map_state->'region_map','{}'::jsonb))<>'object'
     or jsonb_typeof(coalesce(p_map_state->'world_map','{}'::jsonb))<>'object'
     or jsonb_typeof(coalesce(p_map_state->'explored','{"world":[],"regions":{}}'::jsonb))<>'object' then
    raise exception 'region_map、world_map、explored 必須為 JSON 物件。' using errcode='22023';
  end if;
  insert into private.instance_world_states(
    instance_id,current_region_key,current_position,region_map,world_map,explored,updated_at,updated_by
  ) values (
    p_instance_id,
    nullif(p_map_state->>'current_region_key',''),
    coalesce(p_map_state->'current_position','{"x":0,"y":0}'::jsonb),
    coalesce(p_map_state->'region_map','{}'::jsonb),
    coalesce(p_map_state->'world_map','{}'::jsonb),
    coalesce(p_map_state->'explored','{"world":[],"regions":{}}'::jsonb),
    now(),v_user
  )
  on conflict(instance_id) do update set
    current_region_key=excluded.current_region_key,
    current_position=excluded.current_position,
    region_map=excluded.region_map,
    world_map=excluded.world_map,
    explored=excluded.explored,
    updated_at=now(),
    updated_by=v_user;
  return jsonb_build_object('status','saved');
end;
$$;

revoke all on function public.gm_save_instance_world_state(uuid,jsonb) from public,anon;
grant execute on function public.gm_save_instance_world_state(uuid,jsonb) to authenticated;
