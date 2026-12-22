-- DRAFT ONLY. Requires the existing browser-direct GM RPC and story runtime schema.
-- Does not migrate data or broaden access to general instances.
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
commit;
