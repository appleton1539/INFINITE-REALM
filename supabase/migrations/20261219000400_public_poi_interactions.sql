-- Minimize player map payloads: whitelist visible map fields and remove GM-only metadata.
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
  v_is_gm boolean;
  v_region_key text;
  v_region_seen jsonb;
  v_world_seen jsonb;
  v_region_map jsonb;
  v_world_map jsonb;
  v_tiles jsonb;
  v_locations jsonb;
begin
  if v_user is null then raise exception '請先登入。' using errcode='42501'; end if;
  select * into v_instance from public.instances i
  where i.id=p_instance_id and (i.status='active' or (
    i.test_mode and i.status='recruiting' and (i.gm_id=v_user or private.ir_is_admin())
  ));
  if not found then return jsonb_build_object('status','instance_not_active'); end if;
  v_is_gm := v_instance.gm_id=v_user or private.ir_is_admin();
  if not (v_is_gm or exists(
    select 1 from public.instance_members m where m.instance_id=p_instance_id
    and m.user_id=v_user and m.member_role='player' and m.status in ('approved','active','joined')
  )) then raise exception '沒有讀取此副本地圖與時間的權限。' using errcode='42501'; end if;

  insert into private.instance_world_states(instance_id) values(p_instance_id) on conflict(instance_id) do nothing;
  insert into private.instance_game_clocks(instance_id) values(p_instance_id) on conflict(instance_id) do nothing;
  select * into v_state from private.instance_world_states where instance_id=p_instance_id;
  select * into v_clock from private.instance_game_clocks where instance_id=p_instance_id;
  select coalesce(jsonb_agg(jsonb_build_object(
    'id',x.id,'seconds_delta',x.seconds_delta,'total_after_seconds',x.total_after_seconds,
    'reason',x.reason,'source',x.source,'created_at',x.created_at
  ) order by x.created_at desc,x.id desc),'[]'::jsonb)
  into v_logs from (select * from private.instance_time_logs where instance_id=p_instance_id
    order by created_at desc,id desc limit 30) x;

  if not v_is_gm then
    v_region_key := coalesce(nullif(v_state.current_region_key,''),nullif(v_state.region_map->>'key',''),'default');
    v_region_seen := case when jsonb_typeof(v_state.explored->'regions'->v_region_key)='array'
      then v_state.explored->'regions'->v_region_key else '[]'::jsonb end;
    v_world_seen := case when jsonb_typeof(v_state.explored->'world')='array'
      then v_state.explored->'world' else '[]'::jsonb end;

    v_region_map := jsonb_strip_nulls(jsonb_build_object(
      'title',v_state.region_map->'title','key',v_state.region_map->'key',
      'width',v_state.region_map->'width','height',v_state.region_map->'height'
    ));
    select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
      'x',t.item->'x','y',t.item->'y','terrain',t.item->'terrain',
      'label',t.item->'label','passable',t.item->'passable','blocked',t.item->'blocked'
    )) order by t.ord),'[]'::jsonb) into v_tiles
    from jsonb_array_elements(case when jsonb_typeof(v_state.region_map->'tiles')='array'
      then v_state.region_map->'tiles' else '[]'::jsonb end) with ordinality as t(item,ord)
    where v_region_seen @> jsonb_build_array(coalesce(t.item->>'x','')||','||coalesce(t.item->>'y',''))
      or (t.item->>'x'=v_state.current_position->>'x' and t.item->>'y'=v_state.current_position->>'y');
    select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
      'x',l.item->'x','y',l.item->'y','name',l.item->'name',
      'symbol',l.item->'symbol','description',l.item->'description','discovered',true,
      'interactions',(select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
        'type',a.item->'type','label',a.item->'label','description',a.item->'description','prompt',a.item->'prompt'
      )) order by a.ord),'[]'::jsonb)
      from jsonb_array_elements(case when jsonb_typeof(l.item->'interactions')='array'
        then l.item->'interactions' else '[]'::jsonb end) with ordinality as a(item,ord)
      where jsonb_typeof(a.item)='object'
        and a.item->>'type' in ('investigate','search','open','activate','talk')
        and jsonb_typeof(a.item->'label')='string'
        and jsonb_typeof(a.item->'prompt')='string')
    )) order by l.ord),'[]'::jsonb) into v_locations
    from jsonb_array_elements(case when jsonb_typeof(v_state.region_map->'locations')='array'
      then v_state.region_map->'locations' else '[]'::jsonb end) with ordinality as l(item,ord)
    where l.item->>'discovered'='true';
    v_region_map := jsonb_set(v_region_map,'{tiles}',v_tiles,true);
    v_region_map := jsonb_set(v_region_map,'{locations}',v_locations,true);

    v_world_map := jsonb_strip_nulls(jsonb_build_object(
      'title',v_state.world_map->'title','width',v_state.world_map->'width',
      'height',v_state.world_map->'height','current_position',v_state.world_map->'current_position'
    ));
    select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
      'x',t.item->'x','y',t.item->'y','terrain',t.item->'terrain',
      'label',t.item->'label','passable',t.item->'passable','blocked',t.item->'blocked'
    )) order by t.ord),'[]'::jsonb) into v_tiles
    from jsonb_array_elements(case when jsonb_typeof(v_state.world_map->'tiles')='array'
      then v_state.world_map->'tiles' else '[]'::jsonb end) with ordinality as t(item,ord)
    where v_world_seen @> jsonb_build_array(coalesce(t.item->>'x','')||','||coalesce(t.item->>'y',''))
      or (t.item->>'x'=v_state.world_map->'current_position'->>'x'
          and t.item->>'y'=v_state.world_map->'current_position'->>'y');
    select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
      'x',l.item->'x','y',l.item->'y','name',l.item->'name',
      'symbol',l.item->'symbol','description',l.item->'description','discovered',true,
      'interactions',(select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
        'type',a.item->'type','label',a.item->'label','description',a.item->'description','prompt',a.item->'prompt'
      )) order by a.ord),'[]'::jsonb)
      from jsonb_array_elements(case when jsonb_typeof(l.item->'interactions')='array'
        then l.item->'interactions' else '[]'::jsonb end) with ordinality as a(item,ord)
      where jsonb_typeof(a.item)='object'
        and a.item->>'type' in ('investigate','search','open','activate','talk')
        and jsonb_typeof(a.item->'label')='string'
        and jsonb_typeof(a.item->'prompt')='string')
    )) order by l.ord),'[]'::jsonb) into v_locations
    from jsonb_array_elements(case when jsonb_typeof(v_state.world_map->'locations')='array'
      then v_state.world_map->'locations' else '[]'::jsonb end) with ordinality as l(item,ord)
    where l.item->>'discovered'='true';
    v_world_map := jsonb_set(v_world_map,'{tiles}',v_tiles,true);
    v_world_map := jsonb_set(v_world_map,'{locations}',v_locations,true);
  else
    v_region_map := v_state.region_map;
    v_world_map := v_state.world_map;
  end if;

  return jsonb_build_object('status','world_state_loaded',
    'map_state',jsonb_build_object('current_region_key',v_state.current_region_key,
      'current_position',v_state.current_position,'region_map',v_region_map,
      'world_map',v_world_map,'explored',v_state.explored),
    'clock',jsonb_build_object('elapsed_game_seconds',v_clock.elapsed_game_seconds,'updated_at',v_clock.updated_at),
    'time_logs',v_logs);
end;
$$;
revoke all on function public.get_instance_world_state(uuid) from public,anon;
grant execute on function public.get_instance_world_state(uuid) to authenticated;
