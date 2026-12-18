-- AI suggestions are revision-bound. Never turn a suggestion into a live check
-- after the story runtime has changed since the AI produced it.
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
  v_current_revision integer;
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

  select r.revision into v_current_revision
  from public.instance_story_runtime r
  where r.instance_id=p_instance_id and r.status='active'
  for update;
  if not found or v_current_revision<>v_suggestion.base_revision then
    update private.instance_check_suggestions set status='stale',
      reviewed_by=v_user,reviewed_at=now(),
      review_note=concat_ws(' ',nullif(coalesce(p_review_note,''),''),'劇情版本已變更，請 AI 重新分析。')
    where id=v_suggestion.id;
    return jsonb_build_object('status','stale','suggestion_id',v_suggestion.id);
  end if;

  v_created:=public.gm_create_instance_check_request(
    p_instance_id,v_suggestion.character_id,v_suggestion.attribute,p_dc,v_suggestion.reason
  );
  v_request_id:=(v_created->>'request_id')::uuid;
  update private.instance_check_suggestions set status='accepted',
    check_request_id=v_request_id,reviewed_by=v_user,reviewed_at=now(),
    review_note=coalesce(p_review_note,'')
  where id=v_suggestion.id;
  return jsonb_build_object('status','accepted','suggestion_id',v_suggestion.id,'check_request_id',v_request_id);
end;
$function$;
revoke all on function public.review_gm_instance_check_suggestion(uuid,uuid,text,integer,text) from public,anon;
grant execute on function public.review_gm_instance_check_suggestion(uuid,uuid,text,integer,text) to authenticated,service_role;
