-- Expose GM-only story context to the authenticated instance GM.
-- This function must never return private GM context to a player identity.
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
    and i.test_mode=true;
  if not found then
    raise exception '只有此開發者測試副本的 GM 可以讀取私有劇情上下文。'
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

revoke all on function public.get_ai_story_context(uuid,uuid) from public,anon;
grant execute on function public.get_ai_story_context(uuid,uuid) to authenticated,service_role;
