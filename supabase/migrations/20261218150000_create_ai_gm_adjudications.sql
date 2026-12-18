create table if not exists public.ai_gm_adjudications (
  id uuid primary key default gen_random_uuid(),
  instance_id uuid not null references public.instances(id) on delete cascade,
  encounter_id uuid null references public.combat_encounters(id) on delete set null,
  created_by uuid not null references auth.users(id) on delete restrict,
  ruling_key text not null,
  subject text not null,
  missing_rule text not null,
  known_facts jsonb not null default '[]'::jsonb,
  decision jsonb not null,
  scope jsonb not null default '{}'::jsonb,
  effective_until text null,
  source_context jsonb not null default '{}'::jsonb,
  rule_version_snapshot jsonb not null default '{}'::jsonb,
  status text not null default 'final' check (status in ('final','superseded','revoked')),
  created_at timestamptz not null default now(),
  supersedes_id uuid null references public.ai_gm_adjudications(id) on delete set null,
  constraint ai_gm_adjudications_ruling_key_nonempty check (length(btrim(ruling_key)) between 1 and 120),
  constraint ai_gm_adjudications_subject_nonempty check (length(btrim(subject)) between 1 and 500),
  constraint ai_gm_adjudications_missing_rule_nonempty check (length(btrim(missing_rule)) between 1 and 4000),
  constraint ai_gm_adjudications_known_facts_array check (jsonb_typeof(known_facts) = 'array'),
  constraint ai_gm_adjudications_decision_object check (jsonb_typeof(decision) = 'object'),
  constraint ai_gm_adjudications_scope_object check (jsonb_typeof(scope) = 'object'),
  constraint ai_gm_adjudications_source_context_object check (jsonb_typeof(source_context) = 'object'),
  constraint ai_gm_adjudications_rule_snapshot_object check (jsonb_typeof(rule_version_snapshot) = 'object')
);

create index if not exists ai_gm_adjudications_instance_created_idx
  on public.ai_gm_adjudications (instance_id, created_at desc);
create index if not exists ai_gm_adjudications_encounter_created_idx
  on public.ai_gm_adjudications (encounter_id, created_at desc)
  where encounter_id is not null;
create index if not exists ai_gm_adjudications_instance_key_status_idx
  on public.ai_gm_adjudications (instance_id, ruling_key, status);

alter table public.ai_gm_adjudications enable row level security;

drop policy if exists "Active instance members can read AI GM rulings" on public.ai_gm_adjudications;
create policy "Active instance members can read AI GM rulings"
on public.ai_gm_adjudications for select to authenticated
using (
  exists (
    select 1 from public.instance_members im
    where im.instance_id = ai_gm_adjudications.instance_id
      and im.user_id = (select auth.uid())
      and im.status in ('approved','active','joined')
  )
  or exists (
    select 1 from public.instances i
    where i.id = ai_gm_adjudications.instance_id
      and i.gm_id = (select auth.uid())
  )
);

drop policy if exists "Instance GM can record AI GM rulings" on public.ai_gm_adjudications;
create policy "Instance GM can record AI GM rulings"
on public.ai_gm_adjudications for insert to authenticated
with check (
  created_by = (select auth.uid())
  and exists (
    select 1 from public.instances i
    where i.id = ai_gm_adjudications.instance_id
      and i.gm_id = (select auth.uid())
  )
);

drop policy if exists "Instance GM can update AI GM rulings" on public.ai_gm_adjudications;
create policy "Instance GM can update AI GM rulings"
on public.ai_gm_adjudications for update to authenticated
using (
  exists (
    select 1 from public.instances i
    where i.id = ai_gm_adjudications.instance_id
      and i.gm_id = (select auth.uid())
  )
)
with check (
  exists (
    select 1 from public.instances i
    where i.id = ai_gm_adjudications.instance_id
      and i.gm_id = (select auth.uid())
  )
);
revoke all on public.ai_gm_adjudications from anon;
grant select, insert, update on public.ai_gm_adjudications to authenticated;
