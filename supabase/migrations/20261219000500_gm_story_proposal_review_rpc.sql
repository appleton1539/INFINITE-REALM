-- GM-only, authenticated proposal review endpoints for the active play workspace.
-- The underlying proposal table and mutation functions remain service_role-only.

create or replace function public.get_gm_ai_story_proposals(
  p_instance_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := auth.uid();
  v_proposals jsonb;
begin
  if v_user is null then
    raise exception '請先登入。' using errcode = '42501';
  end if;
  if p_instance_id is null or not exists (
    select 1
    from public.instances i
    where i.id = p_instance_id
      and i.gm_id = v_user
      and i.status = 'active'
      and i.test_mode = true
  ) then
    raise exception '只有此進行中開發者測試副本的 GM 可以查看劇情提案。'
      using errcode = '42501';
  end if;

  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'id', q.id,
        'base_revision', q.base_revision,
        'proposal', q.proposal,
        'status', q.status,
        'review_note', q.review_note,
        'created_at', q.created_at,
        'reviewed_at', q.reviewed_at
      ) order by q.created_at desc
    ),
    '[]'::jsonb
  )
  into v_proposals
  from (
    select p.id, p.base_revision, p.proposal, p.status,
           p.review_note, p.created_at, p.reviewed_at
    from public.instance_story_proposals p
    where p.instance_id = p_instance_id
    order by p.created_at desc
    limit 30
  ) q;

  return jsonb_build_object(
    'status', 'proposals_loaded',
    'proposals', v_proposals
  );
end;
$function$;

create or replace function public.review_gm_ai_story_proposal(
  p_instance_id uuid,
  p_proposal_id uuid,
  p_decision text,
  p_expected_revision integer,
  p_review_note text default ''
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := auth.uid();
  v_result jsonb;
begin
  if v_user is null then
    raise exception '請先登入。' using errcode = '42501';
  end if;
  if p_instance_id is null or p_proposal_id is null
     or p_decision not in ('approve', 'reject')
     or p_expected_revision is null
     or length(coalesce(p_review_note, '')) > 1000 then
    raise exception '提案審核參數不正確。' using errcode = '22023';
  end if;
  if not exists (
    select 1
    from public.instances i
    where i.id = p_instance_id
      and i.gm_id = v_user
      and i.status = 'active'
      and i.test_mode = true
  ) then
    raise exception '只有此進行中開發者測試副本的 GM 可以審核劇情提案。'
      using errcode = '42501';
  end if;

  v_result := public.review_ai_story_proposal(
    p_instance_id,
    v_user,
    p_proposal_id,
    p_decision,
    p_expected_revision,
    coalesce(p_review_note, '')
  );

  return v_result;
end;
$function$;

revoke all on function public.get_gm_ai_story_proposals(uuid) from public, anon;
revoke all on function public.review_gm_ai_story_proposal(uuid, uuid, text, integer, text) from public, anon;
grant execute on function public.get_gm_ai_story_proposals(uuid) to authenticated, service_role;
grant execute on function public.review_gm_ai_story_proposal(uuid, uuid, text, integer, text) to authenticated, service_role;
