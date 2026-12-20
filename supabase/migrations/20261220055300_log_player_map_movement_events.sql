-- Preserve the original server-authoritative movement checks, then append
-- a public, durable movement event for the shared adventure log.
do $$
begin
  if to_regprocedure('public.move_instance_party_base(uuid,integer,integer)') is null
     and to_regprocedure('public.move_instance_party(uuid,integer,integer)') is not null then
    alter function public.move_instance_party(uuid,integer,integer) rename to move_instance_party_base;
  end if;
end
$$;

create or replace function public.move_instance_party(
  p_instance_id uuid,
  p_x integer,
  p_y integer
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_user uuid := auth.uid();
  v_before jsonb;
  v_region_key text;
  v_result jsonb;
  v_location_name text;
  v_event_id bigint;
begin
  if v_user is null then
    raise exception '請先登入。' using errcode='42501';
  end if;

  select s.current_position,
         coalesce(nullif(s.current_region_key,''),nullif(s.region_map->>'key',''),'default')
  into v_before,v_region_key
  from private.instance_world_states s
  where s.instance_id=p_instance_id;

  v_result := public.move_instance_party_base(p_instance_id,p_x,p_y);

  select l.item->>'name'
  into v_location_name
  from private.instance_world_states s
  cross join lateral jsonb_array_elements(
    case when jsonb_typeof(s.region_map->'locations')='array'
      then s.region_map->'locations' else '[]'::jsonb end
  ) l(item)
  where s.instance_id=p_instance_id
    and l.item->>'x'=p_x::text
    and l.item->>'y'=p_y::text
    and l.item->>'discovered'='true'
  limit 1;

  insert into public.instance_story_events(
    instance_id,actor_kind,actor_user_id,event_type,visibility,payload
  )
  values(
    p_instance_id,'player',v_user,'map_movement','public',
    jsonb_build_object(
      'message',
        case when v_location_name is not null
          then '隊伍抵達「'||v_location_name||'」（'||p_x||','||p_y||'）。'
          else '隊伍移動至未探索區域（'||p_x||','||p_y||'）。'
        end,
      'from',coalesce(v_before,'{}'::jsonb),
      'to',jsonb_build_object('x',p_x,'y',p_y),
      'region_key',v_region_key,
      'location_name',v_location_name
    )
  )
  returning id into v_event_id;

  return v_result || jsonb_build_object(
    'movement_event_id',v_event_id,
    'previous_position',v_before,
    'location_name',v_location_name
  );
end;
$function$;

revoke all on function public.move_instance_party_base(uuid,integer,integer) from public, anon, authenticated;
revoke all on function public.move_instance_party(uuid,integer,integer) from public, anon;
grant execute on function public.move_instance_party(uuid,integer,integer) to authenticated;
