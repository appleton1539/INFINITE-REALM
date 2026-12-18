-- Validated one-cell party movement on the current region map.
-- Exploration is shared by the party. This RPC deliberately does not advance
-- the game clock: travel duration must come from scenario rules or GM input.

create or replace function public.move_instance_party(
  p_instance_id uuid,
  p_x integer,
  p_y integer
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := auth.uid();
  v_instance public.instances%rowtype;
  v_state private.instance_world_states%rowtype;
  v_map jsonb;
  v_position jsonb;
  v_explored jsonb;
  v_regions jsonb;
  v_cells jsonb;
  v_locations jsonb;
  v_region_key text;
  v_current_x integer;
  v_current_y integer;
  v_key text;
  v_width integer;
  v_height integer;
begin
  if v_user is null then
    raise exception '請先登入。' using errcode = '42501';
  end if;

  select * into v_instance
  from public.instances i
  where i.id = p_instance_id and i.status = 'active';

  if not found then
    raise exception '只有已開始的副本才能移動。' using errcode = '55000';
  end if;

  if not (
    v_instance.gm_id = v_user
    or private.ir_is_admin()
    or exists (
      select 1 from public.instance_members m
      where m.instance_id = p_instance_id
        and m.user_id = v_user
        and m.member_role = 'player'
        and m.status in ('approved', 'active', 'joined')
    )
  ) then
    raise exception '你不是此副本的核准成員。' using errcode = '42501';
  end if;

  if exists (
    select 1 from public.combat_encounters ce
    where ce.instance_id = p_instance_id
      and lower(ce.status) in ('active', 'in_progress', 'ongoing')
  ) then
    raise exception '戰鬥期間請使用戰術地圖；目前不能移動隊伍地圖位置。' using errcode = '55000';
  end if;

  insert into private.instance_world_states(instance_id)
  values (p_instance_id)
  on conflict (instance_id) do nothing;

  select * into v_state
  from private.instance_world_states s
  where s.instance_id = p_instance_id
  for update;

  v_map := v_state.region_map;
  if jsonb_typeof(v_map) <> 'object'
     or coalesce(v_map->>'width', '') !~ '^[0-9]+$'
     or coalesce(v_map->>'height', '') !~ '^[0-9]+$' then
    raise exception '本副本尚未儲存有效的地區地圖；請由 GM 匯入並儲存劇本地圖。' using errcode = '22023';
  end if;

  v_width := (v_map->>'width')::integer;
  v_height := (v_map->>'height')::integer;
  if v_width < 1 or v_width > 40 or v_height < 1 or v_height > 40 then
    raise exception '地圖尺寸必須介於 1 至 40 格。' using errcode = '22023';
  end if;

  v_position := v_state.current_position;
  if jsonb_typeof(v_position) <> 'object'
     or coalesce(v_position->>'x', '') !~ '^[0-9]+$'
     or coalesce(v_position->>'y', '') !~ '^[0-9]+$' then
    raise exception '目前隊伍位置尚未正確設定。' using errcode = '22023';
  end if;

  v_current_x := (v_position->>'x')::integer;
  v_current_y := (v_position->>'y')::integer;
  if v_current_x >= v_width or v_current_y >= v_height then
    raise exception '目前隊伍位置超出地圖範圍。' using errcode = '22023';
  end if;

  if p_x is null or p_y is null or p_x < 0 or p_y < 0
     or p_x >= v_width or p_y >= v_height then
    raise exception '目標座標超出地圖範圍。' using errcode = '22023';
  end if;

  if abs(p_x - v_current_x) + abs(p_y - v_current_y) <> 1 then
    raise exception '每次只能移動到上下左右相鄰的一格。' using errcode = '22023';
  end if;

  if jsonb_typeof(v_map->'tiles') = 'array' and exists (
    select 1
    from jsonb_array_elements(v_map->'tiles') t
    where coalesce(t->>'x', '') ~ '^[0-9]+$'
      and coalesce(t->>'y', '') ~ '^[0-9]+$'
      and (t->>'x')::integer = p_x
      and (t->>'y')::integer = p_y
      and (t->>'passable' = 'false' or t->>'blocked' = 'true')
  ) then
    raise exception '目標格是不可通行地形。' using errcode = '22023';
  end if;

  if jsonb_typeof(v_map->'locations') = 'array' and exists (
    select 1
    from jsonb_array_elements(v_map->'locations') l
    where coalesce(l->>'x', '') ~ '^[0-9]+$'
      and coalesce(l->>'y', '') ~ '^[0-9]+$'
      and (l->>'x')::integer = p_x
      and (l->>'y')::integer = p_y
      and l->>'blocked' = 'true'
  ) then
    raise exception '目標格被場景地點阻擋，無法通行。' using errcode = '22023';
  end if;

  v_region_key := coalesce(nullif(v_state.current_region_key, ''), nullif(v_map->>'key', ''), 'default');
  v_key := p_x::text || ',' || p_y::text;
  v_explored := case when jsonb_typeof(v_state.explored) = 'object'
    then v_state.explored else '{}'::jsonb end;
  v_regions := case when jsonb_typeof(v_explored->'regions') = 'object'
    then v_explored->'regions' else '{}'::jsonb end;
  v_cells := case when jsonb_typeof(v_regions->v_region_key) = 'array'
    then v_regions->v_region_key else '[]'::jsonb end;

  if not (v_cells @> jsonb_build_array(v_key)) then
    v_cells := v_cells || jsonb_build_array(v_key);
  end if;
  v_regions := jsonb_set(v_regions, array[v_region_key], v_cells, true);
  v_explored := jsonb_set(v_explored, '{regions}', v_regions, true);

  -- Stepping onto a named location permanently discovers it for the party.
  if jsonb_typeof(v_map->'locations') = 'array' then
    select coalesce(
      jsonb_agg(
        case
          when coalesce(l->>'x', '') ~ '^[0-9]+
      updated_at = now(),
      updated_by = v_user
  where instance_id = p_instance_id;

  return jsonb_build_object(
    'status', 'moved',
    'current_region_key', v_region_key,
    'current_position', jsonb_build_object('x', p_x, 'y', p_y),
    'explored_cells', v_cells
  );
end;
$function$;

revoke all on function public.move_instance_party(uuid, integer, integer) from public, anon;
grant execute on function public.move_instance_party(uuid, integer, integer) to authenticated;

           and coalesce(l->>'y', '') ~ '^[0-9]+
      updated_at = now(),
      updated_by = v_user
  where instance_id = p_instance_id;

  return jsonb_build_object(
    'status', 'moved',
    'current_region_key', v_region_key,
    'current_position', jsonb_build_object('x', p_x, 'y', p_y),
    'explored_cells', v_cells
  );
end;
$function$;

revoke all on function public.move_instance_party(uuid, integer, integer) from public, anon;
grant execute on function public.move_instance_party(uuid, integer, integer) to authenticated;

           and (l->>'x')::integer = p_x
           and (l->>'y')::integer = p_y
          then jsonb_set(l, '{discovered}', 'true'::jsonb, true)
          else l
        end order by ord
      ),
      '[]'::jsonb
    )
    into v_locations
    from jsonb_array_elements(v_map->'locations') with ordinality as loc(l, ord);
    v_map := jsonb_set(v_map, '{locations}', v_locations, true);
  end if;

  update private.instance_world_states
  set current_position = jsonb_build_object('x', p_x, 'y', p_y),
      region_map = v_map,
      explored = v_explored,
      updated_at = now(),
      updated_by = v_user
  where instance_id = p_instance_id;

  return jsonb_build_object(
    'status', 'moved',
    'current_region_key', v_region_key,
    'current_position', jsonb_build_object('x', p_x, 'y', p_y),
    'explored_cells', v_cells
  );
end;
$function$;

revoke all on function public.move_instance_party(uuid, integer, integer) from public, anon;
grant execute on function public.move_instance_party(uuid, integer, integer) to authenticated;
