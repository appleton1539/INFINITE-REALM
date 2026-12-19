-- AI-generated check suggestions are separate from executable check requests.
-- The AI may suggest an attribute and reason, but cannot set a DC or roll dice.
create table if not exists private.instance_check_suggestions (
  id uuid primary key default gen_random_uuid(),
  instance_id uuid not null references public.instances(id) on delete cascade,
  character_id uuid not null references public.characters(id) on delete cascade,
  proposed_by uuid not null references auth.users(id),
  base_revision integer not null check (base_revision >= 0),
  attribute text not null check (attribute in ('STR','DEX','CON','INT','WIS','CHA','WIL')),
  reason text not null check (length(btrim(reason)) between 1 and 500),
  rationale text not null check (length(btrim(rationale)) between 1 and 1200),
  status text not null default 'pending' check (status in ('pending','accepted','rejected','stale')),
  check_request_id uuid references public.instance_check_requests(id) on delete set null,
  reviewed_by uuid references auth.users(id),
  reviewed_at timestamptz,
  review_note text not null default '',
  created_at timestamptz not null default now()
);
create index if not exists instance_check_suggestions_instance_status_idx
  on private.instance_check_suggestions(instance_id,status,created_at desc);
alter table private.instance_check_suggestions enable row level security;
revoke all on private.instance_check_suggestions from public,anon,authenticated;
grant all on private.instance_check_suggestions to service_role;

-- Trusted AI Relay only: no browser role can submit suggestions. No DC is accepted.
create or replace function private.create_ai_instance_check_suggestion(
  p_instance_id uuid,
  p_gm_user_id uuid,
  p_base_revision integer,
  p_character_id uuid,
  p_attribute text,
  p_reason text,
  p_rationale text
)
returns jsonb
language plpgsql
security definer
set search_path=''
as $function$
declare v_id uuid;
begin
  if p_instance_id is null or p_gm_user_id is null or p_character_id is null
     or p_base_revision is null or p_base_revision<0
     or p_attribute not in ('STR','DEX','CON','INT','WIS','CHA','WIL')
     or p_reason is null or length(btrim(p_reason)) not between 1 and 500
     or p_rationale is null or length(btrim(p_rationale)) not between 1 and 1200 then
    raise exception 'AI 檢定建議格式不正確。' using errcode='22023';
  end if;
  if not exists(
    select 1 from public.instances i
    join public.instance_story_runtime r on r.instance_id=i.id and r.status='active'
    where i.id=p_instance_id and i.gm_id=p_gm_user_id
      and i.status='active' and i.test_mode=true and r.revision=p_base_revision
  ) then
    raise exception '副本未啟動、不是測試副本、GM 不符或劇情版本已更新。' using errcode='40001';
  end if;
  if not exists(
    select 1 from public.instance_members m
    join public.characters c on c.id=m.character_id
    where m.instance_id=p_instance_id and m.character_id=p_character_id
      and m.member_role='player' and m.status='approved' and c.status='active'
      and (c.owner_id=m.user_id or (c.is_test_character=true and c.owner_id is null))
  ) then
    raise exception '目標角色不是此副本的有效核准玩家角色。' using errcode='22023';
  end if;

  insert into private.instance_check_suggestions(
    instance_id,character_id,proposed_by,base_revision,attribute,reason,rationale
  ) values(
    p_instance_id,p_character_id,p_gm_user_id,p_base_revision,p_attribute,
    btrim(p_reason),btrim(p_rationale)
  ) returning id into v_id;
  return jsonb_build_object('suggestion_id',v_id,'status','pending','base_revision',p_base_revision);
end;
$function$;
revoke all on function private.create_ai_instance_check_suggestion(uuid,uuid,integer,uuid,text,text,text) from public,anon,authenticated;
grant execute on function private.create_ai_instance_check_suggestion(uuid,uuid,integer,uuid,text,text,text) to service_role;

create or replace function public.get_gm_instance_check_suggestions(p_instance_id uuid)
returns jsonb
language plpgsql
security definer
set search_path=''
as $function$
declare v_user uuid:=auth.uid(); v_rows jsonb;
begin
  if v_user is null then raise exception '請先登入。' using errcode='42501'; end if;
  if not exists(select 1 from public.instances i where i.id=p_instance_id
    and i.gm_id=v_user and i.status='active' and i.test_mode=true) then
    raise exception '只有此進行中的測試副本 GM 可以查看 AI 檢定建議。' using errcode='42501';
  end if;
  select coalesce(jsonb_agg(jsonb_build_object(
    'id',s.id,'character_id',s.character_id,'attribute',s.attribute,
    'reason',s.reason,'rationale',s.rationale,'status',s.status,
    'base_revision',s.base_revision,'created_at',s.created_at,
    'check_request_id',s.check_request_id,'review_note',s.review_note,
    'character_name',coalesce(c.character_data->>'cname',c.character_data->>'name',c.character_data->>'character_name','未命名角色')
  ) order by s.created_at desc),'[]'::jsonb)
  into v_rows
  from private.instance_check_suggestions s
  join public.characters c on c.id=s.character_id
  where s.instance_id=p_instance_id;
  return jsonb_build_object('suggestions',v_rows);
end;
$function$;

create or replace function public.review_gm_instance_check_suggestion(
  p_instance_id uuid,
  p_suggestion_id uuid,
  p_decision text,
  p_dc integer default null,
  p_review_note text default ''
)
returns jsonb
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_user uuid:=auth.uid();
  v_suggestion private.instance_check_suggestions%rowtype;
  v_created jsonb;
  v_request_id uuid;
begin
  if v_user is null then raise exception '請先登入。' using errcode='42501'; end if;
  if p_instance_id is null or p_suggestion_id is null
    or p_decision not in ('accept','reject')
    or length(coalesce(p_review_note,''))>1000
    or (p_decision='accept' and (p_dc is null or p_dc not between 1 and 300))
    or (p_decision='reject' and p_dc is not null) then
    raise exception 'AI 檢定建議審核參數不正確。' using errcode='22023';
  end if;
  if not exists(select 1 from public.instances i where i.id=p_instance_id
    and i.gm_id=v_user and i.status='active' and i.test_mode=true) then
    raise exception '只有此進行中的測試副本 GM 可以審核 AI 檢定建議。' using errcode='42501';
  end if;
  select * into v_suggestion from private.instance_check_suggestions
  where id=p_suggestion_id and instance_id=p_instance_id for update;
  if not found then raise exception 'AI 檢定建議不存在。' using errcode='22023'; end if;
  if v_suggestion.status<>'pending' then
    return jsonb_build_object('status',v_suggestion.status,'check_request_id',v_suggestion.check_request_id);
  end if;

  if p_decision='reject' then
    update private.instance_check_suggestions set status='rejected',
      reviewed_by=v_user,reviewed_at=now(),review_note=coalesce(p_review_note,'')
    where id=v_suggestion.id;
    return jsonb_build_object('status','rejected','suggestion_id',v_suggestion.id);
  end if;

  v_created:=public.gm_create_instance_check_request(
    p_instance_id,v_suggestion.character_id,v_suggestion.attribute,p_dc,
    v_suggestion.reason
  );
  v_request_id:=(v_created->>'request_id')::uuid;
  update private.instance_check_suggestions set status='accepted',
    check_request_id=v_request_id,reviewed_by=v_user,reviewed_at=now(),
    review_note=coalesce(p_review_note,'')
  where id=v_suggestion.id;
  return jsonb_build_object('status','accepted','suggestion_id',v_suggestion.id,'check_request_id',v_request_id);
end;
$function$;

revoke all on function public.get_gm_instance_check_suggestions(uuid) from public,anon;
revoke all on function public.review_gm_instance_check_suggestion(uuid,uuid,text,integer,text) from public,anon;
grant execute on function public.get_gm_instance_check_suggestions(uuid) to authenticated,service_role;
grant execute on function public.review_gm_instance_check_suggestion(uuid,uuid,text,integer,text) to authenticated,service_role;
