-- GM-confirmed region transitions; destinations, travel duration, and optional world coordinates are scenario-authored.
CREATE OR REPLACE FUNCTION public.gm_transition_instance_region(p_instance_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid := auth.uid();
  v_instance public.instances%rowtype;
  v_state private.instance_world_states%rowtype;
  v_clock private.instance_game_clocks%rowtype;
  v_active_map jsonb;
  v_regions jsonb;
  v_transition jsonb;
  v_destination jsonb;
  v_destination_key text;
  v_x integer;
  v_y integer;
  v_seconds bigint;
  v_reason text;
  v_position jsonb;
  v_explored jsonb;
  v_region_cells jsonb;
  v_cell_key text;
  v_world_map jsonb;
  v_world_cells jsonb;
  v_world_key text;
  v_world_x integer;
  v_world_y integer;
begin
  if v_user is null then raise exception '請先登入。' using errcode='42501'; end if;
  select * into v_instance from public.instances i
  where i.id=p_instance_id and i.status='active';
  if not found then raise exception '只有正式進行中的副本才能切換地區。' using errcode='55000'; end if;
  if not (v_instance.gm_id=v_user or private.ir_is_admin()) then
    raise exception '只有本副本 GM 或管理員可以確認地區切換。' using errcode='42501';
  end if;
  if exists(select 1 from public.combat_encounters ce where ce.instance_id=p_instance_id
    and lower(ce.status) in ('active','in_progress','ongoing')) then
    raise exception '戰鬥尚未結束，不能切換地區。' using errcode='55000';
  end if;
  select * into v_state from private.instance_world_states s
  where s.instance_id=p_instance_id for update;
  if not found then raise exception '本副本尚未建立地圖狀態。' using errcode='22023'; end if;
  v_active_map:=v_state.region_map;
  v_regions:=case when jsonb_typeof(v_active_map->'regions')='object' then v_active_map->'regions' else '{}'::jsonb end;
  -- Preserve the region being left so a later exit can return to it.
  v_regions:=jsonb_set(v_regions,array[coalesce(nullif(v_state.current_region_key, ''),'default')],v_active_map - 'regions',true);
  if jsonb_typeof(v_active_map->'locations')<>'array' then
    raise exception '目前地區沒有設定地點，無法判定出口。' using errcode='22023';
  end if;
  select l->'transition' into v_transition
  from jsonb_array_elements(v_active_map->'locations') l
  where coalesce(l->>'x','')~'^[0-9]+$' and coalesce(l->>'y','')~'^[0-9]+$'
    and (l->>'x')::integer=(v_state.current_position->>'x')::integer
    and (l->>'y')::integer=(v_state.current_position->>'y')::integer
    and jsonb_typeof(l->'transition')='object' limit 1;
  if v_transition is null then raise exception '隊伍目前位置沒有設定可用的地區出口。' using errcode='22023'; end if;
  v_destination_key:=nullif(v_transition->>'to_region_key','');
  if v_destination_key is null or jsonb_typeof(v_regions->v_destination_key)<>'object' then
    raise exception '出口指定的目的地區尚未在 region_map.regions 中建立。' using errcode='22023';
  end if;
  if coalesce(v_transition->>'x','')!~'^[0-9]+$'
     or coalesce(v_transition->>'y','')!~'^[0-9]+$'
     or coalesce(v_transition->>'travel_seconds','')!~'^[0-9]+$' then
    raise exception '出口必須明確設定目的地 x、y 與 travel_seconds。' using errcode='22023';
  end if;
  v_x:=(v_transition->>'x')::integer; v_y:=(v_transition->>'y')::integer;
  v_seconds:=(v_transition->>'travel_seconds')::bigint;
  v_reason:=left(coalesce(nullif(v_transition->>'reason',''),'隊伍切換地區'),200);
  v_destination:=v_regions->v_destination_key;
  if coalesce(v_destination->>'width','')!~'^[0-9]+$' or coalesce(v_destination->>'height','')!~'^[0-9]+$'
     or (v_destination->>'width')::integer not between 1 and 40
     or (v_destination->>'height')::integer not between 1 and 40 then
    raise exception '目的地區地圖尺寸必須是 1 至 40 格。' using errcode='22023';
  end if;
  if v_x<0 or v_y<0 or v_x>=(v_destination->>'width')::integer or v_y>=(v_destination->>'height')::integer then
    raise exception '目的地抵達座標超出地圖範圍。' using errcode='22023';
  end if;
  if jsonb_typeof(v_destination->'tiles')='array' and exists(
    select 1 from jsonb_array_elements(v_destination->'tiles') t
    where coalesce(t->>'x','')~'^[0-9]+$' and coalesce(t->>'y','')~'^[0-9]+$'
      and (t->>'x')::integer=v_x and (t->>'y')::integer=v_y
      and (t->>'passable'='false' or t->>'blocked'='true')
  ) then raise exception '目的地抵達格不可通行。' using errcode='22023'; end if;
  if jsonb_typeof(v_destination->'locations')='array' and exists(
    select 1 from jsonb_array_elements(v_destination->'locations') l
    where coalesce(l->>'x','')~'^[0-9]+$' and coalesce(l->>'y','')~'^[0-9]+$'
      and (l->>'x')::integer=v_x and (l->>'y')::integer=v_y and l->>'blocked'='true'
  ) then raise exception '目的地抵達格不可通行。' using errcode='22023'; end if;
  v_destination:=jsonb_set(v_destination,'{regions}',v_regions,true);
  v_position:=jsonb_build_object('x',v_x,'y',v_y);
  v_cell_key:=v_x::text||','||v_y::text;
  v_explored:=case when jsonb_typeof(v_state.explored)='object' then v_state.explored else '{}'::jsonb end;
  v_region_cells:=case when jsonb_typeof(v_explored->'regions'->v_destination_key)='array'
    then v_explored->'regions'->v_destination_key else '[]'::jsonb end;
  if not (v_region_cells @> jsonb_build_array(v_cell_key)) then v_region_cells:=v_region_cells||jsonb_build_array(v_cell_key); end if;
  v_explored:=jsonb_set(v_explored,array['regions',v_destination_key],v_region_cells,true);
  -- Optional world coordinates are synchronized only when explicitly authored in the exit metadata.
  v_world_map:=v_state.world_map;
  if (v_transition ? 'world_x') or (v_transition ? 'world_y') then
    if coalesce(v_transition->>'world_x','') !~ '^[0-9]+$' or coalesce(v_transition->>'world_y','') !~ '^[0-9]+$' then
      raise exception '世界地圖座標必須同時提供非負整數 world_x、world_y。' using errcode='22023';
    end if;
    if coalesce(v_world_map->>'width','') !~ '^[0-9]+$' or coalesce(v_world_map->>'height','') !~ '^[0-9]+$' then
      raise exception '出口設定世界座標，但本副本尚未建立有效的大世界地圖。' using errcode='22023';
    end if;
    v_world_x:=(v_transition->>'world_x')::integer; v_world_y:=(v_transition->>'world_y')::integer;
    if v_world_x >= (v_world_map->>'width')::integer or v_world_y >= (v_world_map->>'height')::integer then
      raise exception '出口的世界地圖座標超出大世界範圍。' using errcode='22023';
    end if;
    v_world_map:=jsonb_set(v_world_map,'{current_position}',jsonb_build_object('x',v_world_x,'y',v_world_y),true);
    v_world_key:=v_world_x::text||','||v_world_y::text;
    v_world_cells:=case when jsonb_typeof(v_explored->'world')='array' then v_explored->'world' else '[]'::jsonb end;
    if not (v_world_cells @> jsonb_build_array(v_world_key)) then v_world_cells:=v_world_cells||jsonb_build_array(v_world_key); end if;
    v_explored:=jsonb_set(v_explored,'{world}',v_world_cells,true);
  end if;
  update private.instance_world_states set current_region_key=v_destination_key,current_position=v_position,world_map=coalesce(v_world_map,world_map),
    region_map=v_destination,explored=v_explored,updated_at=now(),updated_by=v_user
  where instance_id=p_instance_id;
  insert into private.instance_game_clocks(instance_id) values(p_instance_id) on conflict(instance_id) do nothing;
  select * into v_clock from private.instance_game_clocks c where c.instance_id=p_instance_id for update;
  update private.instance_game_clocks set elapsed_game_seconds=elapsed_game_seconds+v_seconds,updated_at=now()
  where instance_id=p_instance_id returning * into v_clock;
  insert into private.instance_time_logs(instance_id,seconds_delta,total_after_seconds,reason,source,actor_user_id)
  values(p_instance_id,v_seconds,v_clock.elapsed_game_seconds,v_reason,'region_transition',v_user);
  return jsonb_build_object('status','transitioned','region_key',v_destination_key,'position',v_position,
    'travel_seconds',v_seconds,'elapsed_game_seconds',v_clock.elapsed_game_seconds,'reason',v_reason);
end;
$function$

revoke all on function public.gm_transition_instance_region(uuid) from public, anon;
grant execute on function public.gm_transition_instance_region(uuid) to authenticated;
