-- Active instance player workspace: safe public story context and authenticated player action submission.
create or replace function public.get_player_instance_story_context(p_instance_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_instance public.instances%rowtype;
  v_runtime public.instance_story_runtime%rowtype;
  v_entry public.entries%rowtype;
  v_version public.entry_versions%rowtype;
  v_player_visible jsonb;
  v_scene jsonb;
  v_events jsonb;
  v_allowed boolean := false;
begin
  if v_user is null then
    raise exception '請先登入。' using errcode='42501';
  end if;

  select * into v_instance
  from public.instances i
  where i.id=p_instance_id and i.status='active';

  if not found then
    return jsonb_build_object('status','instance_not_active');
  end if;

  v_allowed := v_instance.gm_id=v_user
    or private.ir_is_admin()
    or exists (
      select 1 from public.instance_members m
      where m.instance_id=p_instance_id and m.user_id=v_user
        and m.member_role='player' and m.status in ('approved','active','joined')
    );

  if not v_allowed then
    raise exception '你不是此副本的核准成員或管理觀察員。' using errcode='42501';
  end if;

  select * into v_runtime
  from public.instance_story_runtime r
  where r.instance_id=p_instance_id and r.status='active';

  if not found then
    return jsonb_build_object(
      'status','story_runtime_not_initialized',
      'instance',jsonb_build_object('id',v_instance.id,'title',v_instance.title)
    );
  end if;

  select * into v_entry
  from public.entries e
  where e.id=v_instance.scenario_entry_id
    and e.category='scripts'::public.ir_category;

  select * into v_version
  from public.entry_versions ev
  where ev.id=v_runtime.scenario_version_id
    and ev.entry_id=v_instance.scenario_entry_id
    and ev.status in ('draft'::public.ir_status,'review'::public.ir_status,'published'::public.ir_status);

  if not found then
    raise exception '副本綁定劇本版本不存在或狀態不允許讀取。' using errcode='55000';
  end if;

  v_player_visible := coalesce(v_version.structured_data->'player_visible','{}'::jsonb);
  select s into v_scene
  from jsonb_array_elements(coalesce(v_player_visible->'scenes','[]'::jsonb)) s
  where s->>'key'=v_runtime.current_scene_key
  limit 1;

  select coalesce(jsonb_agg(x.event_row order by x.created_at asc,x.event_id asc),'[]'::jsonb)
  into v_events
  from (
    select e.id as event_id,e.created_at,
      jsonb_build_object(
        'id',e.id,'actor_kind',e.actor_kind,'event_type',e.event_type,
        'payload',e.payload,'created_at',e.created_at
      ) as event_row
    from public.instance_story_events e
    where e.instance_id=p_instance_id and e.visibility='public'
    order by e.created_at desc,e.id desc
    limit 40
  ) x;

  return jsonb_build_object(
    'status','story_context_loaded',
    'instance',jsonb_build_object('id',v_instance.id,'title',v_instance.title,'description',v_instance.description,'test_mode',v_instance.test_mode),
    'scenario',jsonb_build_object('title',v_entry.title,'summary',v_entry.summary,'version_label',v_version.version_label,'player_visible',v_player_visible),
    'runtime',jsonb_build_object('current_scene_key',v_runtime.current_scene_key,'revision',v_runtime.revision,'scene',v_scene),
    'recent_events',v_events
  );
end;
$$;

create or replace function public.submit_instance_player_action(
  p_instance_id uuid,
  p_message text,
  p_request_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_event_id bigint;
  v_existing public.instance_story_events%rowtype;
begin
  if v_user is null then
    raise exception '請先登入。' using errcode='42501';
  end if;
  if p_instance_id is null or p_message is null
     or length(btrim(p_message)) not between 1 and 4000 then
    raise exception '行動內容必須為 1 至 4000 字。' using errcode='22023';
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
    raise exception '只有此副本的已核准玩家可以提交行動。' using errcode='42501';
  end if;

  if p_request_id is not null then
    select * into v_existing
    from public.instance_story_events e
    where e.instance_id=p_instance_id and e.request_id=p_request_id;
    if found then
      if v_existing.actor_user_id<>v_user
         or v_existing.event_type<>'player_action'
         or v_existing.payload->>'message' is distinct from btrim(p_message) then
        raise exception '此請求識別碼已被其他內容使用。' using errcode='23505';
      end if;
      return jsonb_build_object('event_id',v_existing.id,'replayed',true);
    end if;
  end if;

  insert into public.instance_story_events(
    instance_id,request_id,actor_kind,actor_user_id,event_type,visibility,payload
  ) values (
    p_instance_id,p_request_id,'player',v_user,'player_action','public',
    jsonb_build_object('message',btrim(p_message))
  )
  on conflict (instance_id,request_id) where request_id is not null do nothing
  returning id into v_event_id;

  if v_event_id is null and p_request_id is not null then
    select id into v_event_id from public.instance_story_events
    where instance_id=p_instance_id and request_id=p_request_id;
  end if;

  return jsonb_build_object('event_id',v_event_id,'replayed',false);
end;
$$;

revoke all on function public.get_player_instance_story_context(uuid) from public, anon;
grant execute on function public.get_player_instance_story_context(uuid) to authenticated;
revoke all on function public.submit_instance_player_action(uuid,text,uuid) from public, anon;
grant execute on function public.submit_instance_player_action(uuid,text,uuid) to authenticated;
