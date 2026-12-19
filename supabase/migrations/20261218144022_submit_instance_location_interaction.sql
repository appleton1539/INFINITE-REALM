-- Persist player-selected POI interactions as server-validated structured story events.
-- The server resolves the action from the saved map; client-supplied action text is never trusted.
create or replace function public.submit_instance_location_interaction(
  p_instance_id uuid,
  p_message text,
  p_request_id uuid,
  p_x integer,
  p_y integer,
  p_type text,
  p_label text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := auth.uid();
  v_world private.instance_world_states%rowtype;
  v_existing public.instance_story_events%rowtype;
  v_location jsonb;
  v_action jsonb;
  v_public_action jsonb;
  v_payload jsonb;
  v_event_id bigint;
begin
  if v_user is null then
    raise exception '請先登入。' using errcode='42501';
  end if;
  if p_instance_id is null or p_request_id is null
     or p_x is null or p_y is null
     or p_type not in ('investigate','search','open','activate','talk')
     or p_label is null or length(btrim(p_label)) not between 1 and 80
     or p_message is null or length(btrim(p_message)) not between 1 and 4000 then
    raise exception '地點互動資料格式不正確。' using errcode='22023';
  end if;

  if not exists (
    select 1 from public.instances i
    where i.id=p_instance_id and i.status='active'
  ) then
    raise exception '副本不存在或尚未開始。' using errcode='22023';
  end if;
  if not exists (
    select 1 from public.instance_members m
    where m.instance_id=p_instance_id and m.user_id=v_user
      and m.member_role='player' and m.status='approved'
  ) then
    raise exception '只有此副本的已核准玩家可以執行地點互動。' using errcode='42501';
  end if;

  select * into v_world
  from private.instance_world_states s
  where s.instance_id=p_instance_id
  for update;
  if not found then
    raise exception '副本地圖狀態尚未初始化。' using errcode='55000';
  end if;

  if coalesce(v_world.current_position->>'x','')<>p_x::text
     or coalesce(v_world.current_position->>'y','')<>p_y::text then
    raise exception '隊伍必須位於互動地點才能執行此互動。' using errcode='42501';
  end if;

  select l.item into v_location
  from jsonb_array_elements(
    case when jsonb_typeof(v_world.region_map->'locations')='array'
      then v_world.region_map->'locations' else '[]'::jsonb end
  ) with ordinality as l(item,ord)
  where l.item->>'x'=p_x::text
    and l.item->>'y'=p_y::text
    and l.item->>'discovered'='true'
  order by l.ord
  limit 1;
  if v_location is null then
    raise exception '此地點尚未被發現，或不是目前地區的有效地點。' using errcode='42501';
  end if;

  select a.item into v_action
  from jsonb_array_elements(
    case when jsonb_typeof(v_location->'interactions')='array'
      then v_location->'interactions' else '[]'::jsonb end
  ) with ordinality as a(item,ord)
  where jsonb_typeof(a.item)='object'
    and a.item->>'type'=p_type
    and a.item->>'label'=btrim(p_label)
    and jsonb_typeof(a.item->'prompt')='string'
    and length(btrim(a.item->>'prompt'))>0
  order by a.ord
  limit 1;
  if v_action is null then
    raise exception '此地點沒有設定這項互動，請重新整理地圖。' using errcode='42501';
  end if;

  v_public_action := jsonb_strip_nulls(jsonb_build_object(
    'type',v_action->>'type',
    'label',v_action->>'label',
    'description',v_action->>'description',
    'prompt',v_action->>'prompt'
  ));
  v_payload := jsonb_build_object(
    'message',btrim(p_message),
    'interaction',jsonb_build_object(
      'region_key',v_world.current_region_key,
      'location',jsonb_build_object(
        'x',p_x,'y',p_y,'name',v_location->>'name'
      ),
      'action',v_public_action
    )
  );

  select * into v_existing
  from public.instance_story_events e
  where e.instance_id=p_instance_id and e.request_id=p_request_id;
  if found then
    if v_existing.actor_user_id<>v_user
       or v_existing.event_type<>'player_action'
       or v_existing.payload is distinct from v_payload then
      raise exception '此請求識別碼已被其他內容使用。' using errcode='23505';
    end if;
    return jsonb_build_object('event_id',v_existing.id,'replayed',true);
  end if;

  insert into public.instance_story_events(
    instance_id,request_id,actor_kind,actor_user_id,event_type,visibility,payload
  ) values (
    p_instance_id,p_request_id,'player',v_user,'player_action','public',v_payload
  )
  on conflict (instance_id,request_id) where request_id is not null do nothing
  returning id into v_event_id;

  if v_event_id is null then
    select id into v_event_id
    from public.instance_story_events
    where instance_id=p_instance_id and request_id=p_request_id;
    if not exists (
      select 1 from public.instance_story_events e
      where e.instance_id=p_instance_id and e.request_id=p_request_id
        and e.actor_user_id=v_user and e.event_type='player_action'
        and e.payload is not distinct from v_payload
    ) then
      raise exception '此請求識別碼已被其他內容使用。' using errcode='23505';
    end if;
  end if;

  return jsonb_build_object('event_id',v_event_id,'replayed',false);
end;
$function$;

revoke all on function public.submit_instance_location_interaction(uuid,text,uuid,integer,integer,text,text) from public,anon;
grant execute on function public.submit_instance_location_interaction(uuid,text,uuid,integer,integer,text,text) to authenticated;
