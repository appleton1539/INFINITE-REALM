-- Every authenticated player may host an instance room.
-- The creator is always assigned as both created_by and gm_id; the existing
-- update policy therefore limits room management to that room's host/admins.
drop policy if exists "gms create own instances" on public.instances;
create policy "authenticated users create own instances"
on public.instances
for insert
to authenticated
with check (
  created_by = (select auth.uid())
  and gm_id = (select auth.uid())
  and status = 'draft'
  and test_mode = false
);
