-- Allow authenticated users to delete only recruiting instances they created.
-- Keep GM notes private: do not replace the GM-only SELECT policy on instance_gm_notes.
grant delete on public.instances to authenticated;

drop policy if exists "instance owners delete recruiting instances" on public.instances;
create policy "instance owners delete recruiting instances"
on public.instances
for delete
to authenticated
using (
  created_by = (select auth.uid())
  and gm_id = (select auth.uid())
  and status = 'recruiting'
);
