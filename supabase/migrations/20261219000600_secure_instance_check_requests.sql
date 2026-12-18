-- Server-owned attribute check requests. Players never choose the DC.
create table if not exists public.instance_check_requests (
  id uuid primary key default gen_random_uuid(),
  instance_id uuid not null references public.instances(id) on delete cascade,
  character_id uuid not null references public.characters(id) on delete cascade,
  requested_by uuid not null references auth.users(id),
  attribute text not null check (attribute in ('STR','DEX','CON','INT','WIS','CHA','WIL')),
  dc integer not null check (dc between 1 and 300),
  reason text not null check (length(btrim(reason)) between 1 and 500),
  status text not null default 'pending' check (status in ('pending','rolled','cancelled')),
  check_roll_id uuid references public.instance_check_rolls(id) on delete set null,
  created_at timestamptz not null default now(),
  resolved_at timestamptz
);
create index if not exists instance_check_requests_instance_status_idx
  on public.instance_check_requests(instance_id,status,created_at desc);
create index if not exists instance_check_requests_character_status_idx
  on public.instance_check_requests(character_id,status,created_at desc);
alter table public.instance_check_requests enable row level security;
revoke all on public.instance_check_requests from anon, authenticated, public;
grant all on public.instance_check_requests to service_role;

-- Close the old client-controlled DC entry points. The server-side request RPC below
-- is now the only authenticated player route to an attribute check.
revoke all on function public.resolve_instance_attribute_check(uuid,uuid,text,integer,integer,integer,text) from anon, authenticated, public;
revoke all on function private.ir_resolve_instance_attribute_check(uuid,uuid,text,integer,integer,integer,text) from anon, authenticated, public;
grant execute on function public.resolve_instance_attribute_check(uuid,uuid,text,integer,integer,integer,text) to service_role;
grant execute on function private.ir_resolve_instance_attribute_check(uuid,uuid,text,integer,integer,integer,text) to service_role;

create or replace function public.gm_create_instance_check_request(
  p_instance_id uuid,
  p_character_id uuid,
  p_attribute text,
  p_dc integer,
  p_reason text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := auth.uid();
  v_request_id uuid;
  v_event_id bigint;
  v_character_name text;
begin
  if v_user is null then raise exception '請先登入。' using errcode='42501'; end if;
  if p_instance_id is null or p_character_id is null
     or p_attribute not in ('STR','DEX','CON','INT','WIS','CHA','WIL')
     or p_dc is null or p_dc not between 1 and 300
     or p_reason is null or length(btrim(p_reason)) not between 1 and 500 then
    raise exception '檢定要求格式不正確。' using errcode='22023';
  end if;
  if not exists (
    select 1 from public.instances i
    where i.id=p_instance_id and i.gm_id=v_user and i.status='active'
  ) then
    raise exception '只有此進行中副本的 GM 可以發出檢定要求。' using errcode='42501';
  end if;
  select coalesce(c.character_data->>'cname',c.character_data->>'name',
                  c.character_data->>'character_name','未命名角色')
  into v_character_name
  from public.instance_members m
  join public.characters c on c.id=m.character_id
  where m.instance_id=p_instance_id and m.character_id=p_character_id
    and m.member_role='player' and m.status='approved'
    and c.status='active' and c.owner_id=m.user_id;
  if not found then
    raise exception '指定角色不是此副本的有效核准玩家角色。' using errcode='22023';
  end if;

  insert into public.instance_check_requests(
    instance_id,character_id,requested_by,attribute,dc,reason
  ) values (
    p_instance_id,p_character_id,v_user,p_attribute,p_dc,btrim(p_reason)
  ) returning id into v_request_id;

  insert into public.instance_story_events(
    instance_id,actor_kind,actor_user_id,event_type,visibility,payload
  ) values (
    p_instance_id,'gm',v_user,'check_requested','public',
    jsonb_build_object(
      'message','GM 要求 '||v_character_name||' 進行 '||p_attribute||' 屬性檢定：'||btrim(p_reason),
      'check_request_id',v_request_id,'character_id',p_character_id,
      'attribute',p_attribute,'reason',btrim(p_reason)
    )
  ) returning id into v_event_id;

  return jsonb_build_object('request_id',v_request_id,'event_id',v_event_id,'status','pending');
end;
$function$;

create or replace function public.get_gm_instance_check_overview(p_instance_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := auth.uid();
  v_targets jsonb;
  v_requests jsonb;
begin
  if v_user is null then raise exception '請先登入。' using errcode='42501'; end if;
  if not exists (select 1 from public.instances i where i.id=p_instance_id and i.gm_id=v_user and i.status='active') then
    raise exception '只有此進行中副本的 GM 可以查看檢定清單。' using errcode='42501';
  end if;

  select coalesce(jsonb_agg(jsonb_build_object(
    'character_id',c.id,'user_id',m.user_id,
    'name',coalesce(c.character_data->>'cname',c.character_data->>'name',c.character_data->>'character_name','未命名角色')
  ) order by coalesce(c.character_data->>'cname',c.character_data->>'name',c.character_data->>'character_name','未命名角色')),'[]'::jsonb)
  into v_targets
  from public.instance_members m
  join public.characters c on c.id=m.character_id
  where m.instance_id=p_instance_id and m.member_role='player' and m.status='approved'
    and c.status='active' and c.owner_id=m.user_id;

  select coalesce(jsonb_agg(jsonb_build_object(
    'id',q.id,'character_id',q.character_id,'attribute',q.attribute,'dc',q.dc,
    'reason',q.reason,'status',q.status,'created_at',q.created_at,
    'total',r.total,'outcome',r.outcome,'die_result',r.die_result
  ) order by q.created_at desc),'[]'::jsonb)
  into v_requests
  from (
    select * from public.instance_check_requests
    where instance_id=p_instance_id order by created_at desc limit 30
  ) q
  left join public.instance_check_rolls r on r.id=q.check_roll_id;

  return jsonb_build_object('targets',v_targets,'requests',v_requests);
end;
$function$;

create or replace function public.get_my_instance_check_requests(p_instance_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := auth.uid();
  v_requests jsonb;
begin
  if v_user is null then raise exception '請先登入。' using errcode='42501'; end if;
  if not exists (
    select 1 from public.instances i
    join public.instance_members m on m.instance_id=i.id
    join public.characters c on c.id=m.character_id
    where i.id=p_instance_id and i.status='active'
      and m.user_id=v_user and m.member_role='player' and m.status='approved'
      and c.owner_id=v_user and c.status='active'
  ) then
    raise exception '你不是此副本的核准玩家。' using errcode='42501';
  end if;

  select coalesce(jsonb_agg(jsonb_build_object(
    'id',q.id,'attribute',q.attribute,'reason',q.reason,'status',q.status,
    'created_at',q.created_at,'dc',case when q.status='rolled' then q.dc else null end,
    'total',r.total,'outcome',r.outcome,'die_result',r.die_result
  ) order by q.created_at desc),'[]'::jsonb)
  into v_requests
  from (
    select r.* from public.instance_check_requests r
    join public.instance_members m on m.instance_id=r.instance_id and m.character_id=r.character_id
    where r.instance_id=p_instance_id and m.user_id=v_user
      and m.member_role='player' and m.status='approved'
    order by r.created_at desc limit 20
  ) q
  left join public.instance_check_rolls r on r.id=q.check_roll_id;

  return jsonb_build_object('requests',v_requests);
end;
$function$;

create or replace function public.resolve_my_instance_check_request(p_request_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := auth.uid();
  v_request public.instance_check_requests%rowtype;
  v_result jsonb;
  v_event_id bigint;
begin
  if v_user is null then raise exception '請先登入。' using errcode='42501'; end if;
  if p_request_id is null then raise exception '缺少檢定要求識別碼。' using errcode='22023'; end if;

  select * into v_request
  from public.instance_check_requests
  where id=p_request_id
  for update;
  if not found then raise exception '檢定要求不存在。' using errcode='22023'; end if;

  if v_request.status='rolled' and v_request.check_roll_id is not null then
    select to_jsonb(r) into v_result from public.instance_check_rolls r where r.id=v_request.check_roll_id;
    return jsonb_build_object('status','already_rolled','result',v_result);
  end if;
  if v_request.status<>'pending' then raise exception '此檢定要求已取消或不可再擲骰。' using errcode='55000'; end if;
  if not exists (
    select 1 from public.instances i
    join public.instance_members m on m.instance_id=i.id
    join public.characters c on c.id=m.character_id
    where i.id=v_request.instance_id and i.status='active'
      and m.character_id=v_request.character_id and m.user_id=v_user
      and m.member_role='player' and m.status='approved'
      and c.owner_id=v_user and c.status='active'
  ) then
    raise exception '只有被指定角色的擁有者可以進行此檢定。' using errcode='42501';
  end if;

  v_result := private.ir_resolve_instance_attribute_check(
    v_request.instance_id,v_request.character_id,v_request.attribute,
    v_request.dc,0,0,'player_check'
  );

  update public.instance_check_requests
  set status='rolled',check_roll_id=(v_result->>'id')::uuid,resolved_at=now()
  where id=v_request.id;

  insert into public.instance_story_events(
    instance_id,actor_kind,actor_user_id,event_type,visibility,payload
  ) values (
    v_request.instance_id,'player',v_user,'check_resolved','public',
    jsonb_build_object(
      'message','完成 '||v_request.attribute||' 屬性檢定：'||(v_result->>'total')||
        '，'||case when v_result->>'outcome'='success' then '成功' else '失敗' end,
      'check_request_id',v_request.id,'character_id',v_request.character_id,
      'attribute',v_request.attribute,'dc',v_request.dc,
      'die_result',v_result->'die_result','total',v_result->'total',
      'outcome',v_result->'outcome'
    )
  ) returning id into v_event_id;

  return jsonb_build_object('status','rolled','event_id',v_event_id,'result',v_result);
end;
$function$;

revoke all on function public.gm_create_instance_check_request(uuid,uuid,text,integer,text) from public, anon;
revoke all on function public.get_gm_instance_check_overview(uuid) from public, anon;
revoke all on function public.get_my_instance_check_requests(uuid) from public, anon;
revoke all on function public.resolve_my_instance_check_request(uuid) from public, anon;
grant execute on function public.gm_create_instance_check_request(uuid,uuid,text,integer,text) to authenticated, service_role;
grant execute on function public.get_gm_instance_check_overview(uuid) to authenticated, service_role;
grant execute on function public.get_my_instance_check_requests(uuid) to authenticated, service_role;
grant execute on function public.resolve_my_instance_check_request(uuid) to authenticated, service_role;
