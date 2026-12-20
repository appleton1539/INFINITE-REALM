create or replace function public.submit_browser_ai_story_proposal(
  p_instance_id uuid,
  p_base_revision integer,
  p_proposal jsonb
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_user uuid := auth.uid();
begin
  if v_user is null then
    raise exception '請先登入。' using errcode='42501';
  end if;

  if not exists (
    select 1
    from public.instances i
    where i.id=p_instance_id
      and i.status='active'
      and i.test_mode=true
      and (
        i.gm_id=v_user
        or exists (
          select 1
          from public.instance_members m
          where m.instance_id=i.id
            and m.user_id=v_user
            and m.member_role='player'
            and m.status='approved'
        )
      )
  ) then
    raise exception '只有本場測試副本 GM 或已核准玩家可提交 AI 劇情提案。' using errcode='42501';
  end if;

  return public.create_ai_story_proposal(
    p_instance_id,
    v_user,
    p_base_revision,
    p_proposal
  );
end;
$function$;
