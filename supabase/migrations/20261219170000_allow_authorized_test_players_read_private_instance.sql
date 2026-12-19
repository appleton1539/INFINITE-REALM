-- Allow explicitly authorized accounts to discover their private developer test instance.
-- The access table itself remains unreadable from the browser; this SECURITY DEFINER
-- predicate exposes only a boolean decision for the current authenticated user.
create or replace function private.ir_user_has_developer_test_access(p_instance_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select auth.uid() is not null and exists (
    select 1
    from public.developer_test_instance_access a
    join public.instances i on i.id = a.instance_id
    where a.instance_id = p_instance_id
      and a.user_id = auth.uid()
      and a.is_active = true
      and i.test_mode = true
      and i.visibility = 'private'
  );
$function$;

revoke all on function private.ir_user_has_developer_test_access(uuid) from public, anon;
grant execute on function private.ir_user_has_developer_test_access(uuid) to authenticated;

drop policy if exists authorized_test_players_read_private_instances on public.instances;
create policy authorized_test_players_read_private_instances
on public.instances
for select
to authenticated
using (
  test_mode is true
  and visibility = 'private'
  and private.ir_user_has_developer_test_access(id)
);
