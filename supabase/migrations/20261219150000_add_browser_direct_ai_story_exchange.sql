-- Browser-direct AI chat persistence.
-- The caller's Supabase JWT is authoritative; no Relay/service-role key is involved.
create or replace function public.append_browser_ai_story_exchange(
  p_instance_id uuid,
  p_request_id uuid,
  p_user_message text,
  p_ai_response text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := auth.uid();
  v_instance public.instances%rowtype;
  v_existing public.instance_story_events%rowtype;
  v_event_id bigint;
begin
  if v_user is null then
    raise exception '請先登入。' using errcode='42501';
  end if;
  if p_instance_id is null or p_request_id is null
     or p_user_message is null or length(btrim(p_user_message)) not between 1 and 4000
     or p_ai_response is null or length(btrim(p_ai_response)) not between 1 and 12000 then
    raise exception '對話內容或識別資料格式不正確。' using errcode='22023';
  end if;

  select * into v_instance
  from public.instances i
  where i.id=p_instance_id and i.status='active';
  if not found then
    raise exception '副本不存在或尚未開始。' using errcode='22023';
  end if;

  if v_instance.gm_id is distinct from v_user and not exists (
    select 1 from public.instance_members m
    where m.instance_id=p_instance_id
      and m.user_id=v_user
      and m.member_role='player'
      and m.status in ('approved','active','joined')
  ) then
    raise exception '你不是此副本的 GM 或核准玩家。' using errcode='42501';
  end if;

  select * into v_existing
  from public.instance_story_events e
  where e.instance_id=p_instance_id and e.request_id=p_request_id;
  if found then
    if v_existing.event_type<>'chat_exchange'
       or v_existing.actor_user_id is distinct from v_user
       or v_existing.payload->>'user_message' is distinct from p_user_message then
      raise exception '此 request_id 已用於不同內容。' using errcode='23505';
    end if;
    return jsonb_build_object('event_id',v_existing.id,'replayed',true);
  end if;

  insert into public.instance_story_events(
    instance_id,request_id,actor_kind,actor_user_id,event_type,visibility,payload
  )
  values(
    p_instance_id,p_request_id,'player',v_user,'chat_exchange','public',
    jsonb_build_object('user_message',p_user_message,'ai_response',p_ai_response)
  )
  returning id into v_event_id;

  return jsonb_build_object('event_id',v_event_id,'replayed',false);
end;
$function$;

revoke all on function public.append_browser_ai_story_exchange(uuid,uuid,text,text) from public,anon;
grant execute on function public.append_browser_ai_story_exchange(uuid,uuid,text,text) to authenticated;
