-- DRAFT ONLY. Requires the existing browser-direct GM RPC and story runtime schema.
-- Extends only the owning GM's preview/read path to published scenarios.
begin;
create or replace function public.gm_start_ai_story_runtime(p_instance_id uuid)
returns jsonb language plpgsql security definer set search_path = ''
as $function$
declare
  actor uuid := auth.uid();
  inst public.instances%rowtype;
  runtime public.instance_story_runtime%rowtype;
begin
  if actor is null then raise exception '請先登入。' using errcode = '42501'; end if;
  select * into inst from public.instances where id = p_instance_id for update;
  if not found or inst.gm_id <> actor or inst.status <> 'active' or inst.test_mode is not true then
    raise exception '只有此進行中的測試副本 GM 可以初始化劇情。' using errcode = '42501';
  end if;
  select * into runtime from public.instance_story_runtime
    where instance_id = p_instance_id for update;
  if found then
    if runtime.status <> 'active' then
      raise exception '既有 Runtime 已結束，禁止自動重置。' using errcode = '55000';
    end if;
    return jsonb_build_object('instance_id',p_instance_id,'status','active',
      'current_scene_key',runtime.current_scene_key,'revision',runtime.revision,
      'scenario_version_id',runtime.scenario_version_id,'already_initialized',true);
  end if;
  return public.start_ai_story_runtime(p_instance_id, actor, '{}'::jsonb);
end;
$function$;
revoke all on function public.gm_start_ai_story_runtime(uuid) from public, anon;
grant execute on function public.gm_start_ai_story_runtime(uuid) to authenticated;

-- Requires the member-binding draft and verified ownership mappings.
-- A scenario-less flow template cannot create a story runtime. Reject it explicitly.
create or replace function public.start_instance_with_runtime(p_instance_id uuid)
returns jsonb language plpgsql security definer set search_path = ''
as $function$
declare
  actor uuid := auth.uid();
  inst public.instances%rowtype;
  rt public.instance_story_runtime%rowtype;
  ver public.entry_versions%rowtype;
  secret jsonb;
  member record;
  n integer := 0;
begin
  if actor is null then raise exception '請先登入。' using errcode = '42501'; end if;
  select * into inst from public.instances where id = p_instance_id for update;
  if not found or inst.gm_id <> actor then
    raise exception '只有此副本 GM 可以啟動。' using errcode = '42501';
  end if;
  if inst.status not in ('recruiting','active') or (inst.test_mode and inst.is_flow_test) then
    raise exception '副本狀態或模式不允許啟動。' using errcode = '22023';
  end if;
  select * into rt from public.instance_story_runtime where instance_id = p_instance_id for update;
  if found then
    if inst.status <> 'active' or rt.status <> 'active' or not exists (
      select 1 from public.entry_versions ev where ev.id = rt.scenario_version_id
        and ev.entry_id = inst.scenario_entry_id
    ) then raise exception '既有 Runtime 與副本狀態不符，請人工核對。' using errcode = '55000'; end if;
    return jsonb_build_object('status','active','current_scene_key',rt.current_scene_key,
      'revision',rt.revision,'scenario_version_id',rt.scenario_version_id,'already_initialized',true);
  end if;
  if inst.status <> 'recruiting' then
    raise exception '進行中的副本缺少 Runtime，請人工核對。' using errcode = '55000';
  end if;
  for member in select m.user_id,m.character_id from public.instance_members m
    where m.instance_id = p_instance_id and m.member_role = 'player'
      and m.status in ('approved','active','joined') loop
    perform private.ir_assert_member_character(p_instance_id,member.user_id,member.character_id);
    n := n + 1;
  end loop;
  if n < 1 or n > inst.max_players or
     (inst.test_mode and (n <> 1 or inst.max_players <> 1 or inst.visibility <> 'private')) then
    raise exception '核准玩家數量與副本模式不符。' using errcode = '22023';
  end if;
  if inst.is_flow_test and inst.visibility <> 'public' then
    raise exception '流程測試副本必須公開。' using errcode = '22023';
  end if;
  select ev.* into ver from public.entry_versions ev join public.entries e on e.id = ev.entry_id
    where ev.entry_id = inst.scenario_entry_id and e.category = 'scripts'::public.ir_category
      and ev.status = 'published'::public.ir_status
    order by ev.published_at desc nulls last, ev.created_at desc limit 1;
  if not found then raise exception '請先綁定已發布且含 S0 的劇本。' using errcode = '22023'; end if;
  if jsonb_typeof(ver.structured_data->'player_visible'->'scenes') is distinct from 'array' then
    raise exception '劇本缺少場景清單。' using errcode = '22023';
  end if;
  if not exists (select 1 from jsonb_array_elements(ver.structured_data->'player_visible'->'scenes') s
    where s->>'key' = 'S0') then raise exception '劇本缺少 S0。' using errcode = '22023'; end if;
  select s.gm_context into secret from public.scenario_gm_secrets s where s.version_id = ver.id;
  if not found or jsonb_typeof(secret) is distinct from 'object' then
    raise exception '劇本缺少獨立 GM 資料。' using errcode = '55000';
  end if;
  insert into public.instance_story_runtime(instance_id,scenario_version_id,current_scene_key,
    story_state,gm_context,revision,status,updated_by)
  values(p_instance_id,ver.id,'S0',jsonb_build_object('scene_flags','{}'::jsonb,
    'clues','{}'::jsonb,'objectives','{}'::jsonb,'npcs',coalesce(secret->'npc_runtime_defaults','{}'::jsonb)),
    secret,0,'active',actor);
  -- Both writes are in the same transaction. Any failure rolls back the runtime and status.
  update public.instances set status = 'active', started_at = now() where id = p_instance_id;
  return jsonb_build_object('status','active','current_scene_key','S0','revision',0,
    'scenario_version_id',ver.id,'already_initialized',false);
end;
$function$;
revoke all on function public.start_instance_with_runtime(uuid) from public, anon;
grant execute on function public.start_instance_with_runtime(uuid) to authenticated;

-- Reject direct client transitions into active after this draft is applied.
create or replace function private.ir_guard_client_instance_activation()
returns trigger language plpgsql security invoker set search_path = ''
as $function$
begin
  if current_user in ('authenticated','anon') and old.status in ('recruiting','active')
     and (new.is_flow_test is distinct from old.is_flow_test
       or new.test_mode is distinct from old.test_mode
       or new.gm_id is distinct from old.gm_id
       or (old.status = 'active' and (
         new.scenario_entry_id is distinct from old.scenario_entry_id
         or new.status in ('draft','recruiting')
       ))) then
    raise exception '招募後不可變更副本身份或重設進度。' using errcode = '42501';
  end if;
  if new.status = 'active' and old.status is distinct from new.status
     and current_user in ('authenticated','anon') then
    raise exception '請透過副本啟動 RPC 初始化 Runtime。' using errcode = '42501';
  end if;
  return new;
end;
$function$;
revoke all on function private.ir_guard_client_instance_activation() from public, anon, authenticated;
drop trigger if exists ir_guard_client_instance_activation on public.instances;
create trigger ir_guard_client_instance_activation before update on public.instances
for each row execute function private.ir_guard_client_instance_activation();


-- Match preview and GM read access to the same published scenario contract.
create or replace function public.get_gm_browser_story_preview_context(p_instance_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := auth.uid();
  v_instance public.instances%rowtype;
  v_entry public.entries%rowtype;
  v_version public.entry_versions%rowtype;
  v_secret public.scenario_gm_secrets%rowtype;
  v_scene_keys jsonb;
  v_player_count integer;
begin
  if v_user is null then raise exception '請先登入。' using errcode='42501'; end if;
  select * into v_instance from public.instances i
  where i.id=p_instance_id and i.gm_id=v_user and i.status='recruiting';
  if not found then raise exception '只有此招募中副本的 GM 可以執行開局預檢。' using errcode='42501'; end if;
  select count(*) into v_player_count from public.instance_members m
  where m.instance_id=p_instance_id and m.member_role='player' and m.status='approved';
  if v_instance.test_mode and (v_player_count<>1 or v_instance.max_players<>1) then
    raise exception '單人測試副本必須恰有一名核准玩家且名額上限為 1。' using errcode='22023';
  end if;
  select * into v_entry from public.entries e
  where e.id=v_instance.scenario_entry_id and e.category='scripts'::public.ir_category;
  if not found then raise exception '副本綁定劇本不存在。' using errcode='55000'; end if;
  select * into v_version from public.entry_versions ev
  where ev.entry_id=v_instance.scenario_entry_id
    and ev.status = 'published'::public.ir_status
  order by ev.published_at desc nulls last,ev.created_at desc limit 1;
  if not found then raise exception '找不到可供測試的劇本版本。' using errcode='55000'; end if;
  select * into v_secret from public.scenario_gm_secrets s where s.version_id=v_version.id;
  if not found then raise exception '此劇本版本尚未設定獨立 GM 隱藏資料。' using errcode='55000'; end if;
  select coalesce(jsonb_agg(s->>'key' order by ordinality),'[]'::jsonb)
  into v_scene_keys
  from jsonb_array_elements(coalesce(v_version.structured_data->'player_visible'->'scenes','[]'::jsonb))
       with ordinality as scene(s,ordinality)
  where jsonb_typeof(s)='object' and jsonb_typeof(s->'key')='string';
  if not (v_scene_keys ? 'S0') then raise exception '劇本沒有定義 S0 起始場景。' using errcode='22023'; end if;
  return jsonb_build_object(
    'status','script_context_loaded',
    'scenario',jsonb_build_object(
      'entry_id',v_entry.id,'title',v_entry.title,'summary',v_entry.summary,
      'version_id',v_version.id,'version_label',v_version.version_label,
      'content_md',v_version.content_md,'structured_data',v_version.structured_data,
      'scene_keys',v_scene_keys
    ),
    'gm_context',v_secret.gm_context
  );
end;
$function$;
revoke all on function public.get_gm_browser_story_preview_context(uuid) from public, anon;
grant execute on function public.get_gm_browser_story_preview_context(uuid) to authenticated;

create or replace function public.get_ai_story_context(
  p_instance_id uuid,
  p_user_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := auth.uid();
  v_instance public.instances%rowtype;
  v_runtime public.instance_story_runtime%rowtype;
  v_entry public.entries%rowtype;
  v_version public.entry_versions%rowtype;
  v_events jsonb;
begin
  if v_user is null or p_user_id is distinct from v_user then
    raise exception '使用者身分驗證失敗。' using errcode='42501';
  end if;
  if p_instance_id is null then
    raise exception '缺少副本識別。' using errcode='22023';
  end if;

  select * into v_instance
  from public.instances i
  where i.id=p_instance_id
    and i.gm_id=v_user
    and i.status='active'
    ;
  if not found then
    raise exception '只有此副本 GM 可以讀取私有劇情上下文。'
      using errcode='42501';
  end if;

  select * into v_runtime
  from public.instance_story_runtime r
  where r.instance_id=p_instance_id and r.status='active';
  if not found then
    return jsonb_build_object('status','story_runtime_not_initialized');
  end if;

  select * into v_entry
  from public.entries e
  where e.id=v_instance.scenario_entry_id
    and e.category='scripts'::public.ir_category;
  if not found then
    raise exception '副本綁定劇本條目不存在。' using errcode='55000';
  end if;

  select * into v_version
  from public.entry_versions ev
  where ev.id=v_runtime.scenario_version_id
    and ev.entry_id=v_instance.scenario_entry_id
    and ev.status in ('draft'::public.ir_status,'review'::public.ir_status,'published'::public.ir_status);
  if not found then
    raise exception '副本綁定劇本版本不存在或狀態不允許測試。'
      using errcode='55000';
  end if;

  select coalesce(jsonb_agg(x.event_row order by x.created_at asc,x.event_id asc),'[]'::jsonb)
  into v_events
  from (
    select e.id as event_id,e.created_at,
      jsonb_build_object(
        'id',e.id,'actor_kind',e.actor_kind,'event_type',e.event_type,
        'visibility',e.visibility,'payload',e.payload,'created_at',e.created_at
      ) as event_row
    from public.instance_story_events e
    where e.instance_id=p_instance_id
    order by e.created_at desc,e.id desc
    limit 20
  ) x;

  return jsonb_build_object(
    'status','story_context_loaded',
    'is_gm',true,
    'instance',jsonb_build_object('id',v_instance.id,'title',v_instance.title),
    'scenario',jsonb_build_object(
      'entry_id',v_entry.id,'title',v_entry.title,'summary',v_entry.summary,
      'version_id',v_version.id,'version_label',v_version.version_label,
      'content_md',v_version.content_md,'structured_data',v_version.structured_data
    ),
    'runtime',jsonb_build_object(
      'current_scene_key',v_runtime.current_scene_key,
      'story_state',v_runtime.story_state,
      'gm_context',v_runtime.gm_context,
      'revision',v_runtime.revision
    ),
    'recent_events',v_events
  );
end;
$function$;
revoke all on function public.get_ai_story_context(uuid,uuid) from public, anon;
grant execute on function public.get_ai_story_context(uuid,uuid) to authenticated;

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
  v_npcs jsonb;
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

  -- Only explicitly player-visible NPCs at the current scene are projected.
  select coalesce(jsonb_object_agg(n.key, jsonb_strip_nulls(jsonb_build_object(
    'location',n.value->'location','status',n.value->'status'
  ))),'{}'::jsonb) into v_npcs
  from jsonb_each(case when jsonb_typeof(v_runtime.story_state->'npcs')='object'
    then v_runtime.story_state->'npcs' else '{}'::jsonb end) n
  where n.value->>'location'=v_runtime.current_scene_key
    and (coalesce((v_player_visible->'npcs') ? n.key,false)
      or coalesce((v_scene->'npc_keys') ? n.key,false));

  return jsonb_build_object(
    'status','story_context_loaded',
    'instance',jsonb_build_object('id',v_instance.id,'title',v_instance.title,'description',v_instance.description,'test_mode',v_instance.test_mode),
    'scenario',jsonb_build_object('title',v_entry.title,'summary',v_entry.summary,'version_label',v_version.version_label,'player_visible',v_player_visible),
    'runtime',jsonb_build_object('current_scene_key',v_runtime.current_scene_key,'revision',v_runtime.revision,'scene',v_scene,'npcs',v_npcs),
    'recent_events',v_events
  );
end;
$$;
revoke all on function public.get_player_instance_story_context(uuid) from public, anon;
grant execute on function public.get_player_instance_story_context(uuid) to authenticated;
commit;
