-- A GM/admin who is also a player in a developer test instance must be able
-- to inspect the map from the player's fog-of-war perspective. The base RPC
-- authenticates access; this wrapper filters its result for every caller.
create or replace function public.get_instance_world_state_player_view(p_instance_id uuid)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_result jsonb;
  v_state private.instance_world_states%rowtype;
  v_region_key text;
  v_region_seen jsonb;
  v_world_seen jsonb;
  v_region_map jsonb;
  v_world_map jsonb;
  v_tiles jsonb;
  v_locations jsonb;
begin
  v_result := public.get_instance_world_state(p_instance_id);
  if v_result->>'status' is distinct from 'world_state_loaded' then
    return v_result;
  end if;

  select * into v_state
  from private.instance_world_states
  where instance_id=p_instance_id;
  if not found then return v_result; end if;

  v_region_key := coalesce(nullif(v_state.current_region_key,''),nullif(v_state.region_map->>'key',''),'default');
  v_region_seen := case when jsonb_typeof(v_state.explored->'regions'->v_region_key)='array'
    then v_state.explored->'regions'->v_region_key else '[]'::jsonb end;
  v_world_seen := case when jsonb_typeof(v_state.explored->'world')='array'
    then v_state.explored->'world' else '[]'::jsonb end;

  v_region_map := v_result->'map_state'->'region_map';
  select coalesce(jsonb_agg(t.item order by t.ord),'[]'::jsonb)
  into v_tiles
  from jsonb_array_elements(
    case when jsonb_typeof(v_state.region_map->'tiles')='array'
      then v_state.region_map->'tiles' else '[]'::jsonb end
  ) with ordinality as t(item,ord)
  where v_region_seen @> jsonb_build_array(coalesce(t.item->>'x','')||','||coalesce(t.item->>'y',''))
     or (t.item->>'x'=v_state.current_position->>'x' and t.item->>'y'=v_state.current_position->>'y');

  select coalesce(jsonb_agg(l.item order by l.ord),'[]'::jsonb)
  into v_locations
  from jsonb_array_elements(
    case when jsonb_typeof(v_state.region_map->'locations')='array'
      then v_state.region_map->'locations' else '[]'::jsonb end
  ) with ordinality as l(item,ord)
  where l.item->>'discovered'='true';

  v_region_map := jsonb_set(v_region_map,'{tiles}',v_tiles,true);
  v_region_map := jsonb_set(v_region_map,'{locations}',v_locations,true);
  v_result := jsonb_set(v_result,'{map_state,region_map}',v_region_map,true);

  v_world_map := v_result->'map_state'->'world_map';
  select coalesce(jsonb_agg(t.item order by t.ord),'[]'::jsonb)
  into v_tiles
  from jsonb_array_elements(
    case when jsonb_typeof(v_state.world_map->'tiles')='array'
      then v_state.world_map->'tiles' else '[]'::jsonb end
  ) with ordinality as t(item,ord)
  where v_world_seen @> jsonb_build_array(coalesce(t.item->>'x','')||','||coalesce(t.item->>'y',''))
     or (t.item->>'x'=v_state.world_map->'current_position'->>'x'
         and t.item->>'y'=v_state.world_map->'current_position'->>'y');

  select coalesce(jsonb_agg(l.item order by l.ord),'[]'::jsonb)
  into v_locations
  from jsonb_array_elements(
    case when jsonb_typeof(v_state.world_map->'locations')='array'
      then v_state.world_map->'locations' else '[]'::jsonb end
  ) with ordinality as l(item,ord)
  where l.item->>'discovered'='true';

  v_world_map := jsonb_set(v_world_map,'{tiles}',v_tiles,true);
  v_world_map := jsonb_set(v_world_map,'{locations}',v_locations,true);
  v_result := jsonb_set(v_result,'{map_state,world_map}',v_world_map,true);

  return v_result;
end;
$function$;

revoke all on function public.get_instance_world_state_player_view(uuid) from public, anon;
grant execute on function public.get_instance_world_state_player_view(uuid) to authenticated;
