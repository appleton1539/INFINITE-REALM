create table if not exists public.scenario_gm_secrets (
  version_id uuid primary key references public.entry_versions(id) on delete cascade,
  gm_context jsonb not null,
  updated_by uuid not null references auth.users(id) on delete restrict,
  updated_at timestamptz not null default now(),
  constraint scenario_gm_secrets_context_object check (jsonb_typeof(gm_context)='object'),
  constraint scenario_gm_secrets_context_size check (pg_column_size(gm_context)<=65536)
);
alter table public.scenario_gm_secrets enable row level security;
revoke all on public.scenario_gm_secrets from public,anon,authenticated;
grant select,insert,update,delete on public.scenario_gm_secrets to service_role;

create or replace function public.save_scenario_gm_context(p_version_id uuid,p_user_id uuid,p_gm_context jsonb)
returns jsonb language plpgsql security invoker set search_path=''
as $$
declare v_entry_creator uuid; v_version_status public.ir_status; v_category public.ir_category; v_role public.ir_role;
begin
  if p_version_id is null or p_user_id is null or coalesce(jsonb_typeof(p_gm_context),'')<>'object' or pg_column_size(p_gm_context)>65536 then
    raise exception '劇本 GM 隱藏資料格式不正確。' using errcode='22023';
  end if;
  select e.created_by,ev.status,e.category into v_entry_creator,v_version_status,v_category
  from public.entry_versions ev join public.entries e on e.id=ev.entry_id where ev.id=p_version_id;
  if not found or v_category<>'scripts'::public.ir_category then raise exception '找不到指定的劇本版本。' using errcode='P0002'; end if;
  if v_version_status not in ('draft'::public.ir_status,'review'::public.ir_status) then
    raise exception '劇本發布後不可修改該版本的 GM 隱藏資料；請建立新版本。' using errcode='42501';
  end if;
  select p.role into v_role from public.profiles p where p.id=p_user_id;
  if p_user_id is distinct from v_entry_creator and coalesce(v_role::text,'') not in ('admin','super_admin') then
    raise exception '只有劇本投稿者或管理員可以設定 GM 隱藏資料。' using errcode='42501';
  end if;
  insert into public.scenario_gm_secrets(version_id,gm_context,updated_by,updated_at)
  values(p_version_id,p_gm_context,p_user_id,now())
  on conflict(version_id) do update set gm_context=excluded.gm_context,updated_by=excluded.updated_by,updated_at=now();
  return jsonb_build_object('version_id',p_version_id,'saved',true,'updated_at',now());
end;
$$;
revoke all on function public.save_scenario_gm_context(uuid,uuid,jsonb) from public,anon,authenticated;
grant execute on function public.save_scenario_gm_context(uuid,uuid,jsonb) to service_role;

create or replace function public.start_ai_story_runtime(p_instance_id uuid,p_gm_user_id uuid,p_gm_context jsonb default '{}'::jsonb)
returns jsonb language plpgsql security invoker set search_path=''
as $$
declare
  v_instance public.instances%rowtype;
  v_version public.entry_versions%rowtype;
  v_runtime public.instance_story_runtime%rowtype;
  v_count integer;
  v_scenario_gm_context jsonb;
begin
  if p_instance_id is null or p_gm_user_id is null or coalesce(jsonb_typeof(p_gm_context),'')<>'object' or pg_column_size(p_gm_context)>65536 then
    raise exception '副本、GM 身分或 GM 劇本資料格式不正確。' using errcode='22023';
  end if;
  select * into v_instance from public.instances i where i.id=p_instance_id and i.gm_id=p_gm_user_id and i.status='active' and i.test_mode=true for update;
  if not found then raise exception '只有已啟動的單人開發者測試副本 GM 可以初始化劇情。' using errcode='42501'; end if;
  select count(*) into v_count from public.instance_members m where m.instance_id=p_instance_id and m.member_role='player' and m.status='approved';
  if v_count<>1 then raise exception '單人測試副本必須恰有一名已核准玩家角色。' using errcode='22023'; end if;
  select * into v_runtime from public.instance_story_runtime r where r.instance_id=p_instance_id;
  if found then
    if v_runtime.status<>'active' then raise exception '此副本劇情 Runtime 已結束，不可重新初始化。' using errcode='55000'; end if;
    return jsonb_build_object('instance_id',p_instance_id,'scenario_version_id',v_runtime.scenario_version_id,
      'current_scene_key',v_runtime.current_scene_key,'revision',v_runtime.revision,'status',v_runtime.status,'already_initialized',true);
  end if;
  select ev.* into v_version from public.entry_versions ev join public.entries e on e.id=ev.entry_id
  where ev.entry_id=v_instance.scenario_entry_id and ev.status='published'::public.ir_status and e.category='scripts'::public.ir_category
  order by ev.published_at desc nulls last,ev.created_at desc limit 1;
  if not found then raise exception '副本尚未綁定已發布的劇本版本。' using errcode='22023'; end if;
  select s.gm_context into v_scenario_gm_context from public.scenario_gm_secrets s where s.version_id=v_version.id;
  if not found then raise exception '此劇本版本尚未設定獨立 GM 隱藏資料；不可用公開 structured_data 代替。' using errcode='22023'; end if;
  insert into public.instance_story_runtime(instance_id,scenario_version_id,current_scene_key,story_state,gm_context,revision,status,updated_by)
  values(p_instance_id,v_version.id,'S0','{"scene_flags":{},"clues":{},"objectives":{},"npcs":{}}'::jsonb,
    v_scenario_gm_context || p_gm_context,0,'active',p_gm_user_id);
  return jsonb_build_object('instance_id',p_instance_id,'scenario_version_id',v_version.id,'version_label',v_version.version_label,
    'current_scene_key','S0','revision',0,'status','active','already_initialized',false);
end;
$$;
