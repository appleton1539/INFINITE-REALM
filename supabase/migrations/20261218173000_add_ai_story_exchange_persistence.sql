create or replace function public.append_ai_story_exchange(
  p_instance_id uuid,p_user_id uuid,p_request_id uuid,p_user_message text,p_ai_response text
)
returns jsonb language plpgsql security invoker set search_path=''
as $$
declare v_instance public.instances%rowtype; v_event_id bigint; v_existing public.instance_story_events%rowtype;
begin
  if p_instance_id is null or p_user_id is null or p_request_id is null
    or p_user_message is null or length(btrim(p_user_message)) not between 1 and 8000
    or p_ai_response is null or length(btrim(p_ai_response)) not between 1 and 12000 then
    raise exception '對話內容或識別資料格式不正確。' using errcode='22023';
  end if;
  select * into v_instance from public.instances i where i.id=p_instance_id and i.status='active' and i.test_mode=true;
  if not found then raise exception '副本不存在、未啟動或不是開發者測試副本。' using errcode='22023'; end if;
  if not exists(select 1 from public.instance_members m where m.instance_id=p_instance_id and m.user_id=p_user_id and m.member_role='player' and m.status='approved') then
    raise exception '只有此單人測試副本的已核准玩家可以保存對話。' using errcode='42501';
  end if;
  if (select count(*) from public.instance_members m where m.instance_id=p_instance_id and m.member_role='player' and m.status='approved')<>1 then
    raise exception '副本玩家席位數不符合單人模式。' using errcode='22023';
  end if;
  select * into v_existing from public.instance_story_events e where e.instance_id=p_instance_id and e.request_id=p_request_id;
  if found then
    if v_existing.event_type<>'chat_exchange' or v_existing.actor_user_id<>p_user_id
      or v_existing.payload->>'user_message' is distinct from p_user_message then
      raise exception '此 request_id 已用於不同內容。' using errcode='23505';
    end if;
    return jsonb_build_object('event_id',v_existing.id,'replayed',true);
  end if;
  insert into public.instance_story_events(instance_id,request_id,actor_kind,actor_user_id,event_type,visibility,payload)
  values(p_instance_id,p_request_id,'player',p_user_id,'chat_exchange','public',jsonb_build_object('user_message',p_user_message,'ai_response',p_ai_response))
  returning id into v_event_id;
  return jsonb_build_object('event_id',v_event_id,'replayed',false);
end;
$$;
revoke all on function public.append_ai_story_exchange(uuid,uuid,uuid,text,text) from public,anon,authenticated;
grant execute on function public.append_ai_story_exchange(uuid,uuid,uuid,text,text) to service_role;
