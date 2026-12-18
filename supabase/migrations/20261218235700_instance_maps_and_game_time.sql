-- Shared exploration maps and persistent in-world clock for each instance.
create table if not exists private.instance_world_states (
  instance_id uuid primary key references public.instances(id) on delete cascade,
  current_region_key text,
  current_position jsonb not null default '{"x":0,"y":0}'::jsonb,
  region_map jsonb not null default '{}'::jsonb,
  world_map jsonb not null default '{}'::jsonb,
  explored jsonb not null default '{"world":[],"regions":{}}'::jsonb,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users(id)
);

create table if not exists private.instance_game_clocks (
  instance_id uuid primary key references public.instances(id) on delete cascade,
  elapsed_game_seconds bigint not null default 0 check (elapsed_game_seconds >= 0),
  updated_at timestamptz not null default now()
);

create table if not exists private.instance_time_logs (
  id bigint generated always as identity primary key,
  instance_id uuid not null references public.instances(id) on delete cascade,
  seconds_delta bigint not null check (seconds_delta > 0),
  total_after_seconds bigint not null check (total_after_seconds >= seconds_delta),
  reason text not null,
  source text not null default 'gm',
  actor_user_id uuid references auth.users(id),
  encounter_id uuid references public.combat_encounters(id) on delete set null,
  created_at timestamptz not null default now()
);
create index if not exists instance_time_logs_instance_created_idx
  on private.instance_time_logs(instance_id,created_at desc,id desc);

create or replace function public.get_instance_world_state(p_instance_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_instance public.instances%rowtype;
  v_state private.instance_world_states%rowtype;
  v_clock private.instance_game_clocks%rowtype;
  v_logs jsonb;
begin
  if v_user is null then raise exception '請先登入。' using errcode='42501'; end if;
  select * into v_instance from public.instances i
   where i.id=p_instance_id and i.status='active';
  if not found then return jsonb_build_object('status','instance_not_active'); end if;
  if not (
    v_instance.gm_id=v_user or private.ir_is_admin()
    or exists(select 1 from public.instance_members m
      where m.instance_id=p_instance_id and m.user_id=v_user
        and m.member_role='player' and m.status in ('approved','active','joined'))
  ) then
    raise exception '沒有讀取此副本地圖與時間的權限。' using errcode='42501';
  end if;

  insert into private.instance_world_states(instance_id)
    values(p_instance_id) on conflict(instance_id) do nothing;
  insert into private.instance_game_clocks(instance_id)
    values(p_instance_id) on conflict(instance_id) do nothing;
  select * into v_state from private.instance_world_states where instance_id=p_instance_id;
  select * into v_clock from private.instance_game_clocks where instance_id=p_instance_id;

  select coalesce(jsonb_agg(jsonb_build_object(
    'id',x.id,'seconds_delta',x.seconds_delta,'total_after_seconds',x.total_after_seconds,
    'reason',x.reason,'source',x.source,'created_at',x.created_at
  ) order by x.created_at desc,x.id desc),'[]'::jsonb)
  into v_logs
  from (select * from private.instance_time_logs
        where instance_id=p_instance_id order by created_at desc,id desc limit 30) x;

  return jsonb_build_object(
    'status','world_state_loaded',
    'map_state',jsonb_build_object(
      'current_region_key',v_state.current_region_key,
      'current_position',v_state.current_position,
      'region_map',v_state.region_map,
      'world_map',v_state.world_map,
      'explored',v_state.explored
    ),
    'clock',jsonb_build_object(
      'elapsed_game_seconds',v_clock.elapsed_game_seconds,
      'updated_at',v_clock.updated_at
    ),
    'time_logs',v_logs
  );
end;
$$;

create or replace function public.gm_save_instance_world_state(
  p_instance_id uuid,
  p_map_state jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare v_user uuid := auth.uid();
begin
  if v_user is null then raise exception '請先登入。' using errcode='42501'; end if;
  if not exists(select 1 from public.instances i
    where i.id=p_instance_id and i.status='active'
      and (i.gm_id=v_user or private.ir_is_admin())) then
    raise exception '只有本副本 GM 或管理員可以編輯地圖。' using errcode='42501';
  end if;
  if jsonb_typeof(p_map_state)<>'object'
     or pg_column_size(p_map_state)>262144 then
    raise exception '地圖資料格式錯誤或超過 256 KB。' using errcode='22023';
  end if;
  if jsonb_typeof(coalesce(p_map_state->'region_map','{}'::jsonb))<>'object'
     or jsonb_typeof(coalesce(p_map_state->'world_map','{}'::jsonb))<>'object'
     or jsonb_typeof(coalesce(p_map_state->'explored','{"world":[],"regions":{}}'::jsonb))<>'object' then
    raise exception 'region_map、world_map、explored 必須為 JSON 物件。' using errcode='22023';
  end if;
  insert into private.instance_world_states(
    instance_id,current_region_key,current_position,region_map,world_map,explored,updated_at,updated_by
  ) values (
    p_instance_id,
    nullif(p_map_state->>'current_region_key',''),
    coalesce(p_map_state->'current_position','{"x":0,"y":0}'::jsonb),
    coalesce(p_map_state->'region_map','{}'::jsonb),
    coalesce(p_map_state->'world_map','{}'::jsonb),
    coalesce(p_map_state->'explored','{"world":[],"regions":{}}'::jsonb),
    now(),v_user
  )
  on conflict(instance_id) do update set
    current_region_key=excluded.current_region_key,
    current_position=excluded.current_position,
    region_map=excluded.region_map,
    world_map=excluded.world_map,
    explored=excluded.explored,
    updated_at=now(),
    updated_by=v_user;
  return jsonb_build_object('status','saved');
end;
$$;

create or replace function public.gm_advance_instance_time(
  p_instance_id uuid,
  p_seconds bigint,
  p_reason text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_total bigint;
  v_log_id bigint;
begin
  if v_user is null then raise exception '請先登入。' using errcode='42501'; end if;
  if p_seconds is null or p_seconds<1 or p_seconds>31536000 then
    raise exception '時間增量必須介於 1 秒至 365 天。' using errcode='22023';
  end if;
  if p_reason is null or length(btrim(p_reason)) not between 1 and 200 then
    raise exception '請提供 1 至 200 字的時間經過原因。' using errcode='22023';
  end if;
  if not exists(select 1 from public.instances i
    where i.id=p_instance_id and i.status='active'
      and (i.gm_id=v_user or private.ir_is_admin())) then
    raise exception '只有本副本 GM 或管理員可以記錄時間經過。' using errcode='42501';
  end if;
  insert into private.instance_game_clocks(instance_id)
    values(p_instance_id) on conflict(instance_id) do nothing;
  update private.instance_game_clocks
     set elapsed_game_seconds=elapsed_game_seconds+p_seconds,updated_at=now()
   where instance_id=p_instance_id
   returning elapsed_game_seconds into v_total;
  insert into private.instance_time_logs(instance_id,seconds_delta,total_after_seconds,reason,source,actor_user_id)
  values(p_instance_id,p_seconds,v_total,btrim(p_reason),'gm',v_user)
  returning id into v_log_id;
  return jsonb_build_object('status','recorded','log_id',v_log_id,'elapsed_game_seconds',v_total);
end;
$$;

create or replace function private.ir_sync_combat_elapsed_time()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare v_delta bigint;
declare v_total bigint;
begin
  v_delta := greatest(coalesce(new.elapsed_game_seconds,0)-coalesce(old.elapsed_game_seconds,0),0);
  if v_delta>0 and new.instance_id is not null then
    insert into private.instance_game_clocks(instance_id)
      values(new.instance_id) on conflict(instance_id) do nothing;
    update private.instance_game_clocks
       set elapsed_game_seconds=elapsed_game_seconds+v_delta,updated_at=now()
     where instance_id=new.instance_id
     returning elapsed_game_seconds into v_total;
    insert into private.instance_time_logs(
      instance_id,seconds_delta,total_after_seconds,reason,source,encounter_id
    ) values (
      new.instance_id,v_delta,v_total,
      '戰鬥時間：'||coalesce(new.title,'未命名遭遇'),
      'combat',new.id
    );
  end if;
  return new;
end;
$$;

drop trigger if exists ir_sync_combat_elapsed_time on public.combat_encounters;
create trigger ir_sync_combat_elapsed_time
after update of elapsed_game_seconds on public.combat_encounters
for each row
when (new.elapsed_game_seconds is distinct from old.elapsed_game_seconds)
execute function private.ir_sync_combat_elapsed_time();

-- Existing combat elapsed time becomes the initial clock baseline, avoiding loss of already-recorded time.
insert into private.instance_game_clocks(instance_id,elapsed_game_seconds)
select e.instance_id,coalesce(sum(greatest(e.elapsed_game_seconds,0)),0)
from public.combat_encounters e
where e.instance_id is not null
group by e.instance_id
on conflict(instance_id) do update
set elapsed_game_seconds=greatest(private.instance_game_clocks.elapsed_game_seconds,excluded.elapsed_game_seconds);

revoke all on function public.get_instance_world_state(uuid) from public,anon;
grant execute on function public.get_instance_world_state(uuid) to authenticated;
revoke all on function public.gm_save_instance_world_state(uuid,jsonb) from public,anon;
grant execute on function public.gm_save_instance_world_state(uuid,jsonb) to authenticated;
revoke all on function public.gm_advance_instance_time(uuid,bigint,text) from public,anon;
grant execute on function public.gm_advance_instance_time(uuid,bigint,text) to authenticated;
