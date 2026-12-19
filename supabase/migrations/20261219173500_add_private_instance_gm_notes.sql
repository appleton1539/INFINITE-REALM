-- Allow ordinary authenticated accounts to host their own public instances.
drop policy if exists "gms create own instances" on public.instances;
drop policy if exists "authenticated users create own instances" on public.instances;
create policy "authenticated users create own instances"
on public.instances for insert to authenticated
with check (
  created_by = (select auth.uid())
  and gm_id = (select auth.uid())
  and status = 'draft'
  and visibility = 'public'
  and test_mode = false
);

-- Keep host-only preparation and story notes separate from player-visible instance data.
create table if not exists public.instance_gm_notes (
  instance_id uuid primary key references public.instances(id) on delete cascade,
  gm_id uuid not null references auth.users(id) on delete cascade,
  notes text not null default '' check (char_length(notes) <= 20000),
  updated_at timestamptz not null default now()
);

alter table public.instance_gm_notes enable row level security;
revoke all privileges on public.instance_gm_notes from public, anon, authenticated;
grant select, insert, update on public.instance_gm_notes to authenticated;

drop policy if exists "instance gms read their private notes" on public.instance_gm_notes;
create policy "instance gms read their private notes"
on public.instance_gm_notes for select to authenticated
using (
  gm_id = (select auth.uid())
  and exists (
    select 1 from public.instances i
    where i.id = instance_id and i.gm_id = (select auth.uid())
  )
);

drop policy if exists "instance gms create their private notes" on public.instance_gm_notes;
create policy "instance gms create their private notes"
on public.instance_gm_notes for insert to authenticated
with check (
  gm_id = (select auth.uid())
  and exists (
    select 1 from public.instances i
    where i.id = instance_id and i.gm_id = (select auth.uid())
  )
);

drop policy if exists "instance gms update their private notes" on public.instance_gm_notes;
create policy "instance gms update their private notes"
on public.instance_gm_notes for update to authenticated
using (
  gm_id = (select auth.uid())
  and exists (
    select 1 from public.instances i
    where i.id = instance_id and i.gm_id = (select auth.uid())
  )
)
with check (
  gm_id = (select auth.uid())
  and exists (
    select 1 from public.instances i
    where i.id = instance_id and i.gm_id = (select auth.uid())
  )
);
