-- AI Worker registry and queue. All tables remain private and RPC/gateway-only.
CREATE TABLE private.ai_workers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  display_name text NOT NULL CHECK (length(btrim(display_name)) BETWEEN 1 AND 80),
  provider_kind text NOT NULL CHECK (provider_kind IN ('ollama','lmstudio','openai_compatible')),
  provider_model text NOT NULL CHECK (length(btrim(provider_model)) BETWEEN 1 AND 160),
  capabilities text[] NOT NULL DEFAULT ARRAY[]::text[],
  credential_hash bytea NOT NULL UNIQUE CHECK (octet_length(credential_hash) = 32),
  credential_hint text NOT NULL CHECK (length(credential_hint) BETWEEN 4 AND 16),
  created_at timestamptz NOT NULL DEFAULT now(),
  last_seen_at timestamptz,
  revoked_at timestamptz,
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT ai_workers_capabilities_valid CHECK (
    capabilities <@ ARRAY['primary_narrator','npc_dialogue','story_analyst','check_advisor','reviewer']::text[]
  )
);

CREATE INDEX ai_workers_owner_active_idx
  ON private.ai_workers(owner_user_id, created_at DESC)
  WHERE revoked_at IS NULL;

CREATE TABLE private.ai_worker_pairing_codes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  instance_id uuid NOT NULL REFERENCES public.instances(id) ON DELETE CASCADE,
  owner_user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  code_hash bytea NOT NULL UNIQUE CHECK (octet_length(code_hash) = 32),
  expires_at timestamptz NOT NULL,
  consumed_at timestamptz,
  revoked_at timestamptz,
  failed_attempts smallint NOT NULL DEFAULT 0 CHECK (failed_attempts BETWEEN 0 AND 10),
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (expires_at > created_at)
);

CREATE INDEX ai_worker_pairing_codes_active_idx
  ON private.ai_worker_pairing_codes(instance_id, owner_user_id, expires_at)
  WHERE consumed_at IS NULL AND revoked_at IS NULL;

CREATE TABLE private.ai_worker_instance_grants (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  worker_id uuid NOT NULL REFERENCES private.ai_workers(id) ON DELETE CASCADE,
  instance_id uuid NOT NULL REFERENCES public.instances(id) ON DELETE CASCADE,
  granted_by uuid NOT NULL REFERENCES auth.users(id),
  allowed_roles text[] NOT NULL,
  can_access_gm_context boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  revoked_at timestamptz,
  CHECK (
    cardinality(allowed_roles) BETWEEN 1 AND 5
    AND allowed_roles <@ ARRAY['primary_narrator','npc_dialogue','story_analyst','check_advisor','reviewer']::text[]
  )
);

CREATE UNIQUE INDEX ai_worker_instance_grants_active_unique
  ON private.ai_worker_instance_grants(worker_id, instance_id)
  WHERE revoked_at IS NULL;
CREATE INDEX ai_worker_instance_grants_instance_idx
  ON private.ai_worker_instance_grants(instance_id)
  WHERE revoked_at IS NULL;

CREATE TABLE private.ai_worker_jobs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  instance_id uuid NOT NULL REFERENCES public.instances(id) ON DELETE CASCADE,
  job_type text NOT NULL CHECK (job_type IN ('narration','npc_dialogue','story_analysis','check_advice','review')),
  role text NOT NULL CHECK (role IN ('primary_narrator','npc_dialogue','story_analyst','check_advisor','reviewer')),
  context_scope text NOT NULL DEFAULT 'player_safe' CHECK (context_scope IN ('player_safe','gm_private')),
  payload jsonb NOT NULL CHECK (jsonb_typeof(payload) = 'object'),
  status text NOT NULL DEFAULT 'queued' CHECK (status IN ('queued','leased','completed','failed','cancelled')),
  assigned_worker_id uuid REFERENCES private.ai_workers(id) ON DELETE SET NULL,
  lease_token_hash bytea CHECK (lease_token_hash IS NULL OR octet_length(lease_token_hash) = 32),
  lease_expires_at timestamptz,
  attempt_count smallint NOT NULL DEFAULT 0 CHECK (attempt_count BETWEEN 0 AND 10),
  max_attempts smallint NOT NULL DEFAULT 3 CHECK (max_attempts BETWEEN 1 AND 10),
  idempotency_key text,
  created_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  completed_at timestamptz,
  CHECK ((status = 'leased') = (assigned_worker_id IS NOT NULL AND lease_token_hash IS NOT NULL AND lease_expires_at IS NOT NULL))
);

CREATE UNIQUE INDEX ai_worker_jobs_idempotency_idx
  ON private.ai_worker_jobs(instance_id, idempotency_key)
  WHERE idempotency_key IS NOT NULL;
CREATE INDEX ai_worker_jobs_claim_idx
  ON private.ai_worker_jobs(instance_id, role, created_at)
  WHERE status = 'queued';
CREATE INDEX ai_worker_jobs_lease_expiry_idx
  ON private.ai_worker_jobs(lease_expires_at)
  WHERE status = 'leased';

CREATE TABLE private.ai_worker_job_results (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  job_id uuid NOT NULL REFERENCES private.ai_worker_jobs(id) ON DELETE CASCADE,
  worker_id uuid NOT NULL REFERENCES private.ai_workers(id) ON DELETE RESTRICT,
  result_payload jsonb NOT NULL CHECK (jsonb_typeof(result_payload) = 'object'),
  review_status text NOT NULL DEFAULT 'pending' CHECK (review_status IN ('pending','accepted','rejected')),
  submitted_at timestamptz NOT NULL DEFAULT now(),
  reviewed_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  reviewed_at timestamptz,
  review_note text,
  UNIQUE(job_id)
);

CREATE TABLE private.ai_worker_events (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  instance_id uuid REFERENCES public.instances(id) ON DELETE SET NULL,
  worker_id uuid REFERENCES private.ai_workers(id) ON DELETE SET NULL,
  job_id uuid REFERENCES private.ai_worker_jobs(id) ON DELETE SET NULL,
  actor_user_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  event_type text NOT NULL CHECK (event_type IN (
    'worker_paired','worker_revoked','grant_created','grant_revoked',
    'heartbeat','job_queued','job_claimed','job_lease_renewed',
    'job_completed','job_failed','job_reassigned','result_reviewed'
  )),
  details jsonb NOT NULL DEFAULT '{}'::jsonb CHECK (jsonb_typeof(details) = 'object'),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX ai_worker_events_instance_idx
  ON private.ai_worker_events(instance_id, created_at DESC);
CREATE INDEX ai_worker_events_worker_idx
  ON private.ai_worker_events(worker_id, created_at DESC);

ALTER TABLE private.ai_workers ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.ai_worker_pairing_codes ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.ai_worker_instance_grants ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.ai_worker_jobs ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.ai_worker_job_results ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.ai_worker_events ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE
  private.ai_workers,
  private.ai_worker_pairing_codes,
  private.ai_worker_instance_grants,
  private.ai_worker_jobs,
  private.ai_worker_job_results,
  private.ai_worker_events
FROM PUBLIC, anon, authenticated, service_role;
