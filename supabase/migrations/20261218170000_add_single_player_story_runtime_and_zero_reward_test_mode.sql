-- Durable story runtime and zero-reward developer test mode.
alter table public.instances add column if not exists test_mode boolean not null default false;

do $$ begin
  if not exists (select 1 from pg_constraint where conname='instances_test_mode_single_player_check' and conrelid='public.instances'::regclass) then
    alter table public.instances add constraint instances_test_mode_single_player_check check (not test_mode or max_players=1);
  end if;
end $$;

create or replace function private.ir_guard_instance_test_mode()
returns trigger language plpgsql security definer set search_path=''
as $$
begin
  if old.test_mode is distinct from new.test_mode and (old.status<>'draft' or new.status<>'draft') then
    raise exception '測試模式只能在副本仍為草稿時設定，開始招募後不可變更。' using errcode='42501';
  end if;
  if new.test_mode and new.max_players<>1 then
    raise exception '開發者測試副本必須限制為單人。' using errcode='22023';
  end if;
  return new;
end;
$$;
drop trigger if exists ir_guard_instance_test_mode on public.instances;
create trigger ir_guard_instance_test_mode before update on public.instances
for each row execute function private.ir_guard_instance_test_mode();

create table if not exists public.instance_story_runtime (
  instance_id uuid primary key references public.instances(id) on delete cascade,
  scenario_version_id uuid not null references public.entry_versions(id) on delete restrict,
  current_scene_key text not null default 'S0',
  story_state jsonb not null default '{"scene_flags":{},"clues":{},"objectives":{},"npcs":{}}'::jsonb,
  gm_context jsonb not null default '{}'::jsonb,
  revision integer not null default 0,
  status text not null default 'active' check(status in ('active','completed','abandoned')),
  started_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  updated_by uuid null references auth.users(id) on delete set null,
  check(length(btrim(current_scene_key)) between 1 and 80),
  check(jsonb_typeof(story_state)='object'),
  check(jsonb_typeof(gm_context)='object'),
  check(revision>=0)
);

create table if not exists public.instance_story_events (
  id bigint generated always as identity primary key,
  instance_id uuid not null references public.instances(id) on delete cascade,
  request_id uuid null,
  actor_kind text not null check(actor_kind in ('player','ai_gm','gm','system')),
  actor_user_id uuid null references auth.users(id) on delete set null,
  event_type text not null check(length(btrim(event_type)) between 1 and 64),
  visibility text not null default 'public' check(visibility in ('public','gm')),
  payload jsonb not null check(jsonb_typeof(payload)='object' and pg_column_size(payload)<=16384),
  created_at timestamptz not null default now()
);
create unique index if not exists instance_story_events_request_uidx on public.instance_story_events(instance_id,request_id) where request_id is not null;
create index if not exists instance_story_events_instance_created_idx on public.instance_story_events(instance_id,created_at desc,id desc);

create table if not exists public.developer_test_results (
  id uuid primary key default gen_random_uuid(),
  instance_id uuid not null unique references public.instances(id) on delete restrict,
  finished_by uuid not null references auth.users(id) on delete restrict,
  outcome text not null check(outcome in ('success','partial_success','failure','abandoned')),
  summary text not null default '' check(char_length(summary)<=4000),
  reward_awarded boolean not null default false check(reward_awarded=false),
  reward_payload jsonb not null default '{"total":0,"world_echoes":0,"world_hearts":0,"items":[],"experience":0}'::jsonb
    check(reward_payload='{"total":0,"world_echoes":0,"world_hearts":0,"items":[],"experience":0}'::jsonb),
  created_at timestamptz not null default now()
);

alter table public.instance_story_runtime enable row level security;
alter table public.instance_story_events enable row level security;
alter table public.developer_test_results enable row level security;
revoke all on public.instance_story_runtime,public.instance_story_events,public.developer_test_results from public,anon,authenticated;
grant select,insert,update,delete on public.instance_story_runtime,public.instance_story_events,public.developer_test_results to service_role;
grant usage,select on sequence public.instance_story_events_id_seq to service_role;

create or replace function public.start_ai_story_runtime(p_instance_id uuid,p_gm_user_id uuid,p_gm_context jsonb default '{}'::jsonb)
returns jsonb language plpgsql security invoker set search_path=''
as $$
declare v_instance public.instances%rowtype; v_version public.entry_versions%rowtype; v_count integer;
begin
  if p_instance_id is null or p_gm_user_id is null or coalesce(jsonb_typeof(p_gm_context),'')<>'object' or pg_column_size(p_gm_context)>65536 then
    raise exception '副本、GM 身分或 GM 劇本資料格式不正確。' using errcode='22023';
  end if;
  select * into v_instance from public.instances i where i.id=p_instance_id and i.gm_id=p_gm_user_id and i.status='active' and i.test_mode=true for update;
  if not found then raise exception '只有已啟動的單人開發者測試副本 GM 可以初始化劇情。' using errcode='42501'; end if;
  select count(*) into v_count from public.instance_members m where m.instance_id=p_instance_id and m.member_role='player' and m.status='approved';
  if v_count<>1 then raise exception '單人測試副本必須恰有一名已核准玩家角色。' using errcode='22023'; end if;
  select ev.* into v_version from public.entry_versions ev join public.entries e on e.id=ev.entry_id
  where ev.entry_id=v_instance.scenario_entry_id and ev.status='published'::public.ir_status and e.category='scripts'::public.ir_category
  order by ev.published_at desc nulls last,ev.created_at desc limit 1;
  if not found then raise exception '副本尚未綁定已發布的劇本版本。' using errcode='22023'; end if;
  insert into public.instance_story_runtime(instance_id,scenario_version_id,current_scene_key,story_state,gm_context,revision,status,updated_by)
  values(p_instance_id,v_version.id,'S0','{"scene_flags":{},"clues":{},"objectives":{},"npcs":{}}'::jsonb,p_gm_context,0,'active',p_gm_user_id)
  on conflict(instance_id) do update set scenario_version_id=excluded.scenario_version_id,current_scene_key='S0',
    story_state=excluded.story_state,gm_context=excluded.gm_context,revision=public.instance_story_runtime.revision+1,
    status='active',started_at=now(),updated_at=now(),updated_by=excluded.updated_by;
  return jsonb_build_object('instance_id',p_instance_id,'scenario_version_id',v_version.id,'version_label',v_version.version_label,'current_scene_key','S0','status','active');
end;
$$;

create or replace function public.get_ai_story_context(p_instance_id uuid,p_user_id uuid)
returns jsonb language plpgsql security invoker set search_path=''
as $$
declare v_instance public.instances%rowtype; v_runtime public.instance_story_runtime%rowtype;
  v_entry public.entries%rowtype; v_version public.entry_versions%rowtype;
  v_is_gm boolean; v_count integer; v_events jsonb;
begin
  if p_instance_id is null or p_user_id is null then raise exception '缺少副本或使用者識別。' using errcode='22023'; end if;
  select * into v_instance from public.instances i where i.id=p_instance_id and i.status='active' and i.test_mode=true;
  if not found then return jsonb_build_object('status','instance_not_active_or_not_test'); end if;
  v_is_gm:=v_instance.gm_id=p_user_id;
  if not v_is_gm then
    select count(*) into v_count from public.instance_members m where m.instance_id=p_instance_id and m.user_id=p_user_id and m.member_role='player' and m.status='approved';
    if v_count<>1 then raise exception '使用者不是此測試副本唯一已核准玩家。' using errcode='42501'; end if;
    select count(*) into v_count from public.instance_members m where m.instance_id=p_instance_id and m.member_role='player' and m.status='approved';
    if v_count<>1 then raise exception '測試副本玩家席位數不符合單人模式。' using errcode='22023'; end if;
  end if;
  select * into v_runtime from public.instance_story_runtime r where r.instance_id=p_instance_id and r.status='active';
  if not found then return jsonb_build_object('status','story_runtime_not_initialized'); end if;
  select * into v_entry from public.entries e where e.id=v_instance.scenario_entry_id and e.category='scripts'::public.ir_category;
  select * into v_version from public.entry_versions ev where ev.id=v_runtime.scenario_version_id and ev.entry_id=v_instance.scenario_entry_id and ev.status='published'::public.ir_status;
  if not found then raise exception '副本綁定劇本版本不存在或已不再發布。' using errcode='55000'; end if;
  select coalesce(jsonb_agg(x.event_row order by x.created_at asc,x.event_id asc),'[]'::jsonb) into v_events
  from (select e.id as event_id,e.created_at,jsonb_build_object('id',e.id,'actor_kind',e.actor_kind,'event_type',e.event_type,'visibility',e.visibility,'payload',e.payload,'created_at',e.created_at) as event_row
    from public.instance_story_events e where e.instance_id=p_instance_id order by e.created_at desc,e.id desc limit 20) x;
  return jsonb_build_object('status','story_context_loaded','is_gm',v_is_gm,
    'instance',jsonb_build_object('id',v_instance.id,'title',v_instance.title),
    'scenario',jsonb_build_object('entry_id',v_entry.id,'title',v_entry.title,'summary',v_entry.summary,'version_id',v_version.id,'version_label',v_version.version_label,'content_md',v_version.content_md,'structured_data',v_version.structured_data),
    'runtime',jsonb_build_object('current_scene_key',v_runtime.current_scene_key,'story_state',v_runtime.story_state,'gm_context',v_runtime.gm_context,'revision',v_runtime.revision),
    'recent_events',v_events);
end;
$$;

create or replace function public.append_ai_story_event(p_instance_id uuid,p_user_id uuid,p_actor_kind text,p_event_type text,p_visibility text,p_payload jsonb,p_request_id uuid default null)
returns jsonb language plpgsql security invoker set search_path=''
as $$
declare v_instance public.instances%rowtype; v_event_id bigint; v_is_player boolean;
begin
  if p_instance_id is null or p_user_id is null or p_actor_kind not in ('player','ai_gm','gm','system')
    or p_visibility not in ('public','gm') or p_event_type is null or length(btrim(p_event_type)) not between 1 and 64
    or coalesce(jsonb_typeof(p_payload),'')<>'object' or pg_column_size(p_payload)>16384 then
    raise exception '劇情事件參數格式不正確。' using errcode='22023';
  end if;
  select * into v_instance from public.instances i where i.id=p_instance_id and i.status='active' and i.test_mode=true;
  if not found then raise exception '副本不存在、未啟動或不是測試副本。' using errcode='22023'; end if;
  select exists(select 1 from public.instance_members m where m.instance_id=p_instance_id and m.user_id=p_user_id and m.member_role='player' and m.status='approved') into v_is_player;
  if p_actor_kind in ('gm','system') then
    if v_instance.gm_id<>p_user_id then raise exception '只有副本 GM 可以寫入 GM／系統事件。' using errcode='42501'; end if;
  elsif not v_is_player then raise exception '只有唯一已核准玩家可以寫入玩家／AI GM 對話事件。' using errcode='42501';
  end if;
  if p_actor_kind in ('player','ai_gm') and p_visibility<>'public' then raise exception '玩家與 AI GM 事件必須是玩家可見。' using errcode='42501'; end if;
  insert into public.instance_story_events(instance_id,request_id,actor_kind,actor_user_id,event_type,visibility,payload)
  values(p_instance_id,p_request_id,p_actor_kind,p_user_id,p_event_type,p_visibility,p_payload)
  on conflict(instance_id,request_id) where request_id is not null do nothing returning id into v_event_id;
  if v_event_id is null and p_request_id is not null then
    select id into v_event_id from public.instance_story_events where instance_id=p_instance_id and request_id=p_request_id;
  end if;
  return jsonb_build_object('event_id',v_event_id,'instance_id',p_instance_id);
end;
$$;

create or replace function public.save_ai_story_state(p_instance_id uuid,p_gm_user_id uuid,p_current_scene_key text,p_story_state jsonb,p_gm_context jsonb,p_expected_revision integer)
returns jsonb language plpgsql security invoker set search_path=''
as $$
declare v_runtime public.instance_story_runtime%rowtype;
begin
  if p_instance_id is null or p_gm_user_id is null or p_current_scene_key is null or length(btrim(p_current_scene_key)) not between 1 and 80
    or coalesce(jsonb_typeof(p_story_state),'')<>'object' or coalesce(jsonb_typeof(p_gm_context),'')<>'object'
    or pg_column_size(p_story_state)>65536 or pg_column_size(p_gm_context)>65536 or p_expected_revision is null then
    raise exception '劇情狀態格式不正確。' using errcode='22023';
  end if;
  if not exists(select 1 from public.instances i where i.id=p_instance_id and i.gm_id=p_gm_user_id and i.status='active' and i.test_mode=true) then
    raise exception '只有副本 GM 可以保存測試劇情狀態。' using errcode='42501';
  end if;
  update public.instance_story_runtime set current_scene_key=p_current_scene_key,story_state=p_story_state,gm_context=p_gm_context,
    revision=revision+1,updated_at=now(),updated_by=p_gm_user_id
  where instance_id=p_instance_id and status='active' and revision=p_expected_revision returning * into v_runtime;
  if not found then raise exception '劇情狀態版本已變更或副本已結束，請重新讀取後再保存。' using errcode='40001'; end if;
  return jsonb_build_object('instance_id',p_instance_id,'revision',v_runtime.revision,'current_scene_key',v_runtime.current_scene_key,'updated_at',v_runtime.updated_at);
end;
$$;

create or replace function public.finish_developer_test_instance(p_instance_id uuid,p_gm_user_id uuid,p_outcome text,p_summary text default '')
returns jsonb language plpgsql security invoker set search_path=''
as $$
declare v_instance public.instances%rowtype; v_result_id uuid;
begin
  if p_instance_id is null or p_gm_user_id is null or p_outcome not in ('success','partial_success','failure','abandoned') or char_length(coalesce(p_summary,''))>4000 then
    raise exception '測試副本結束資料格式不正確。' using errcode='22023';
  end if;
  select * into v_instance from public.instances i where i.id=p_instance_id and i.gm_id=p_gm_user_id and i.status='active' and i.test_mode=true for update;
  if not found then raise exception '只有進行中的單人開發者測試副本 GM 可以結束副本。' using errcode='42501'; end if;
  if not exists(select 1 from public.instance_story_runtime r where r.instance_id=p_instance_id and r.status='active') then
    raise exception '測試劇情狀態尚未初始化，不能結束副本。' using errcode='22023';
  end if;
  insert into public.developer_test_results(instance_id,finished_by,outcome,summary,reward_awarded,reward_payload)
  values(p_instance_id,p_gm_user_id,p_outcome,btrim(coalesce(p_summary,'')),false,'{"total":0,"world_echoes":0,"world_hearts":0,"items":[],"experience":0}'::jsonb)
  returning id into v_result_id;
  update public.instance_story_runtime set status='completed',revision=revision+1,updated_at=now(),updated_by=p_gm_user_id where instance_id=p_instance_id;
  update public.instances set status='completed',ended_at=now(),updated_at=now() where id=p_instance_id;
  return jsonb_build_object('result_id',v_result_id,'instance_id',p_instance_id,'outcome',p_outcome,'reward_awarded',false,
    'reward_payload','{"total":0,"world_echoes":0,"world_hearts":0,"items":[],"experience":0}'::jsonb);
end;
$$;

create or replace function private.ir_block_standard_test_settlement()
returns trigger language plpgsql security definer set search_path=''
as $$
begin
  if exists(select 1 from public.instances i where i.id=new.instance_id and i.test_mode=true) then
    raise exception '開發者測試副本禁止使用一般獎勵結算流程。' using errcode='42501';
  end if;
  return new;
end;
$$;
drop trigger if exists ir_block_standard_test_settlement on public.instance_settlements;
create trigger ir_block_standard_test_settlement before insert on public.instance_settlements
for each row execute function private.ir_block_standard_test_settlement();

create or replace function private.ir_block_test_currency_rewards()
returns trigger language plpgsql security definer set search_path=''
as $$
begin
  if new.instance_id is not null and new.transaction_type='instance_reward'
    and exists(select 1 from public.instances i where i.id=new.instance_id and i.test_mode=true) then
    raise exception '開發者測試副本禁止產生副本獎勵交易。' using errcode='42501';
  end if;
  return new;
end;
$$;
drop trigger if exists ir_block_test_currency_rewards on public.world_currency_transactions;
create trigger ir_block_test_currency_rewards before insert on public.world_currency_transactions
for each row execute function private.ir_block_test_currency_rewards();

revoke all on function public.start_ai_story_runtime(uuid,uuid,jsonb) from public,anon,authenticated;
revoke all on function public.get_ai_story_context(uuid,uuid) from public,anon,authenticated;
revoke all on function public.append_ai_story_event(uuid,uuid,text,text,text,jsonb,uuid) from public,anon,authenticated;
revoke all on function public.save_ai_story_state(uuid,uuid,text,jsonb,jsonb,integer) from public,anon,authenticated;
revoke all on function public.finish_developer_test_instance(uuid,uuid,text,text) from public,anon,authenticated;
grant execute on function public.start_ai_story_runtime(uuid,uuid,jsonb) to service_role;
grant execute on function public.get_ai_story_context(uuid,uuid) to service_role;
grant execute on function public.append_ai_story_event(uuid,uuid,text,text,text,jsonb,uuid) to service_role;
grant execute on function public.save_ai_story_state(uuid,uuid,text,jsonb,jsonb,integer) to service_role;
grant execute on function public.finish_developer_test_instance(uuid,uuid,text,text) to service_role;
