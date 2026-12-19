-- GM notes are visible to anyone allowed to read the corresponding instance.
drop policy if exists "instance gms read their private notes" on public.instance_gm_notes;
create policy "users read GM notes for readable instances"
on public.instance_gm_notes for select to authenticated
using (
  exists (
    select 1 from public.instances i
    where i.id = instance_id
  )
);

-- Only the instance owner may remove an instance that is still recruiting.
grant delete on public.instances to authenticated;
drop policy if exists "instance owners delete recruiting instances" on public.instances;
create policy "instance owners delete recruiting instances"
on public.instances for delete to authenticated
using (
  gm_id = (select auth.uid())
  and status = 'recruiting'
);
