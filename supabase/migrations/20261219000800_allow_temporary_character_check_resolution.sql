-- Player identity is bound by the approved membership row. Formal characters
-- additionally require owner_id; temporary test characters are owner-null by design
-- and are validated by the private check engine against test_mode + membership.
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

  select * into v_request from public.instance_check_requests where id=p_request_id for update;
  if not found then raise exception '檢定要求不存在。' using errcode='22023'; end if;

  if v_request.status='rolled' and v_request.check_roll_id is not null then
    select to_jsonb(r) into v_result from public.instance_check_rolls r where r.id=v_request.check_roll_id;
    return jsonb_build_object('status','already_rolled','result',v_result);
  end if;
  if v_request.status<>'pending' then raise exception '此檢定要求已取消或不可再擲骰。' using errcode='55000'; end if;
  if not exists (
    select 1 from public.instances i
    join public.instance_members m on m.instance_id=i.id
    where i.id=v_request.instance_id and i.status='active'
      and m.character_id=v_request.character_id and m.user_id=v_user
      and m.member_role='player' and m.status='approved'
  ) then
    raise exception '只有被指定角色的所屬玩家可以進行此檢定。' using errcode='42501';
  end if;

  v_result := private.ir_resolve_instance_attribute_check(
    v_request.instance_id,v_request.character_id,v_request.attribute,
    v_request.dc,0,0,'player_check'
  );

  update public.instance_check_requests
  set status='rolled',check_roll_id=(v_result->>'id')::uuid,resolved_at=now()
  where id=v_request.id;

  insert into public.instance_story_events(instance_id,actor_kind,actor_user_id,event_type,visibility,payload)
  values (
    v_request.instance_id,'player',v_user,'check_resolved','public',
    jsonb_build_object(
      'message','完成 '||v_request.attribute||' 屬性檢定：'||(v_result->>'total')||
        '，'||case when v_result->>'outcome'='success' then '成功' else '失敗' end,
      'check_request_id',v_request.id,'character_id',v_request.character_id,
      'attribute',v_request.attribute,'dc',v_request.dc,
      'die_result',v_result->'die_result','total',v_result->'total','outcome',v_result->'outcome'
    )
  ) returning id into v_event_id;

  return jsonb_build_object('status','rolled','event_id',v_event_id,'result',v_result);
end;
$function$;
