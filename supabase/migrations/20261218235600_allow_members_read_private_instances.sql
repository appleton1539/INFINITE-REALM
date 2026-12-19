-- Let approved instance members discover their own private instance without opening it publicly.
create or replace function private.ir_user_is_instance_member(p_instance_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select auth.uid() is not null and exists (
    select 1
    from public.instance_members m
    where m.instance_id=p_instance_id
      and m.user_id=auth.uid()
      and m.member_role='player'
      and m.status in ('approved','active','joined')
  );
$$;

revoke all on function private.ir_user_is_instance_member(uuid) from public, anon;
grant execute on function private.ir_user_is_instance_member(uuid) to authenticated;

drop policy if exists approved_members_read_private_instances on public.instances;
create policy approved_members_read_private_instances
on public.instances
for select
to authenticated
using (private.ir_user_is_instance_member(id));
