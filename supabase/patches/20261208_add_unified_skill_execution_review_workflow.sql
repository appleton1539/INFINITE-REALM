-- Unified execution review workflow for spells and techniques.
-- Deployed to Supabase project rblbxkupztphkehhzojr on 2026-12-08.
-- This patch is operational history; apply via Supabase migration tooling, not by the public browser.

create table if not exists private.skill_execution_reviews (
  id uuid primary key default gen_random_uuid(),
  spec_id uuid not null references public.combat_effect_specs(id) on delete restrict,
  source_kind text not null check (source_kind in ('spell','technique')),
  source_id text not null,
  submitted_by uuid not null references auth.users(id) on delete restrict,
  submitted_at timestamptz not null default now(),
  spec_snapshot jsonb not null check (jsonb_typeof(spec_snapshot)='object'),
  checklist jsonb not null check (jsonb_typeof(checklist)='object'),
  status text not null default 'pending' check (status in ('pending','approved','changes_requested','rejected','stale')),
  reviewed_by uuid references auth.users(id) on delete restrict,
  reviewed_at timestamptz,
  review_notes text,
  validation_report jsonb not null default '{}'::jsonb check (jsonb_typeof(validation_report)='object')
);
create unique index if not exists skill_execution_reviews_one_pending_per_spec on private.skill_execution_reviews(spec_id) where status='pending';
create index if not exists skill_execution_reviews_status_submitted_idx on private.skill_execution_reviews(status,submitted_at desc);
alter table private.skill_execution_reviews enable row level security;
revoke all on private.skill_execution_reviews from public,anon,authenticated;

-- See Supabase deployed functions:
-- private.ir_validate_skill_execution_spec(uuid)
-- private.ir_submit_skill_execution_review(uuid,jsonb)
-- private.ir_decide_skill_execution_review(uuid,text,text)
-- private.ir_list_skill_execution_reviews(text)
-- public.validate_skill_execution_spec(uuid)
-- public.submit_skill_execution_review(uuid,jsonb)
-- public.decide_skill_execution_review(uuid,text,text)
-- public.list_skill_execution_reviews(text)
--
-- Approval requires all checklist keys to be true:
-- source_rules_confirmed, action_costs_confirmed, targeting_and_range_confirmed,
-- checks_and_resistance_confirmed, effect_components_confirmed,
-- duration_and_stacking_confirmed, edge_cases_tested,
-- rollback_and_idempotency_tested.
--
-- Approval also revalidates the immutable submitted spec snapshot and every
-- effect component against combat_effect_definitions.required_parameters.
-- A stale spec must be resubmitted. GM-only specs cannot be auto-approved.
-- Public RPC wrappers are SECURITY INVOKER; private implementation functions
-- are SECURITY DEFINER with fixed empty search_path and revoked direct execute.

-- Follow-up migration: independent reviewer attestation and review queue.
alter table private.skill_execution_reviews
  add column if not exists reviewer_checklist jsonb not null default '{}'::jsonb
  check (jsonb_typeof(reviewer_checklist)='object');

drop function if exists public.decide_skill_execution_review(uuid,text,text);
drop function if exists private.ir_decide_skill_execution_review(uuid,text,text);

-- The deployed four-argument private/public functions require the reviewer's
-- independent checklist (all eight keys true) before approving.
-- Signature:
-- private.ir_decide_skill_execution_review(uuid,text,text,jsonb)
-- public.decide_skill_execution_review(uuid,text,text,jsonb)
-- public.list_skill_execution_reviews(text)
