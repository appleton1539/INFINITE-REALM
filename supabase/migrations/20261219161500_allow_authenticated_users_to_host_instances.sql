drop policy if exists "gms create own instances" on public.instances;
drop policy if exists "authenticated users create own instances" on public.instances;
create policy "authenticated users create own instances"
on public.instances for insert to authenticated
with check (
  created_by = (select auth.uid())
  and gm_id = (select auth.uid())
  and status = 'draft'
);

create or replace function private.ir_review_instance_member(
  p_member_id uuid,
  p_decision text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_role public.ir_role;
  v_member public.instance_members%rowtype;
  v_instance public.instances%rowtype;
  v_approved_count integer;
begin
  if v_actor is null then
    raise exception '請先登入。' using errcode='28000';
  end if;
  if p_member_id is null or p_decision is null or p_decision not in ('approve','reject') then
    raise exception '審核參數不正確。' using errcode='22023';
  end if;

  select role into v_role from public.profiles where id=v_actor;

  select i.* into v_instance
  from public.instances i
  join public.instance_members m on m.instance_id=i.id
  where m.id=p_member_id;
  if not found then
    raise exception '找不到此報名紀錄。' using errcode='P0002';
  end if;
  if v_instance.gm_id <> v_actor
     and coalesce(v_role::text,'') not in ('admin','super_admin') then
    raise exception '只有此副本建立者或管理員可以審核報名。' using errcode='42501';
  end if;

  select * into v_member from public.instance_members
  where id=p_member_id for update;
  if not found then
    raise exception '找不到此報名紀錄。' using errcode='P0002';
  end if;

  select * into v_instance from public.instances
  where id=v_member.instance_id for update;
  if not found or v_instance.status <> 'recruiting' then
    raise exception '只有招募中的副本可以審核報名。' using errcode='22023';
  end if;
  if v_instance.gm_id <> v_actor
     and coalesce(v_role::text,'') not in ('admin','super_admin') then
    raise exception '只有此副本建立者或管理員可以審核報名。' using errcode='42501';
  end if;
  if v_member.status <> 'pending' then
    raise exception '此報名已經審核，不能重複處理。' using errcode='22023';
  end if;

  if p_decision='approve' then
    select count(*) into v_approved_count
    from public.instance_members
    where instance_id=v_instance.id and status='approved';
    if v_approved_count >= v_instance.max_players then
      raise exception '副本名額已滿，無法核准更多玩家。' using errcode='22023';
    end if;
  end if;

  update public.instance_members
  set status=case when p_decision='approve' then 'approved' else 'rejected' end,
      reviewed_at=now(),
      reviewed_by=v_actor
  where id=p_member_id;

  return jsonb_build_object(
    'member_id',p_member_id,
    'status',case when p_decision='approve' then 'approved' else 'rejected' end
  );
end;
$$;

revoke all on function private.ir_review_instance_member(uuid,text) from public,anon,authenticated;
grant execute on function private.ir_review_instance_member(uuid,text) to authenticated;
