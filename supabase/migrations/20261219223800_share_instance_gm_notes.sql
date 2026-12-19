drop policy if exists "instance gms read their private notes" on public.instance_gm_notes;
drop policy if exists "users read GM notes for readable instances" on public.instance_gm_notes;
create policy "users read GM notes for readable instances"
on public.instance_gm_notes for select to authenticated
using (
  exists (
    select 1
    from public.instances i
    where i.id = instance_id
  )
);
