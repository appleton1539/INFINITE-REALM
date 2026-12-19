# INFINITE REALM Distributed AI Worker Architecture

Status: design contract / implementation scaffold. This document does not claim that the coordinator endpoints or live worker execution are deployed.

## 1. Goals

- A session may use multiple AI providers contributed by different approved participants.
- Providers may be local (Ollama, LM Studio) or cloud (OpenAI-compatible APIs).
- No single participant, computer, provider, or API key is a hard dependency.
- Workers make outbound HTTPS requests only. They do not open inbound ports or expose localhost to the public internet.
- One logical AI GM owns orchestration. Workers are replaceable executors for assigned roles, not independent authorities over game state.

## 2. Roles

Initial role identifiers:

- `primary_narrator`: produces the main narration/action plan.
- `npc_dialogue`: drafts dialogue for NPCs explicitly included in the task context.
- `story_analyst`: identifies continuity issues and possible story proposals.
- `check_advisor`: may suggest whether an attribute check is appropriate and which character/attribute is relevant. It must not choose DC, roll, modifier, probability, or outcome.
- `reviewer`: checks a draft against the supplied scenario/rules/context and reports violations.

GM assigns one or more workers to roles. Only one job may be authoritative for a given orchestration step. Parallel jobs such as NPC dialogue or review are advisory and cannot independently commit game state.

## 3. Worker lifecycle

1. An authenticated participant creates a short-lived pairing code in the website and selects the instance(s), allowed roles, and data-access scope.
2. The worker exchanges the pairing code for a revocable worker credential. The credential is stored locally, never in a public table or browser bundle.
3. The worker sends outbound heartbeats and advertises capabilities (provider type, model, role allowlist, context limit, structured-output support).
4. The coordinator leases a job to one eligible worker. A lease has an expiry and heartbeat deadline.
5. The worker fetches only the task payload it is authorized to receive, calls its configured provider, validates the response envelope, and submits the result with the job id and idempotency key.
6. The coordinator validates the result again, stores it as a proposal/draft, and routes it through the existing GM review / authoritative RPC path.
7. The participant may revoke the worker at any time. Revocation prevents new leases and invalidates its credential.

The worker is a polling client. If it goes offline, the lease expires and the coordinator can retry the job on another eligible worker.

## 4. Proposed coordinator HTTP contract

All endpoints are HTTPS and require a scoped worker bearer credential. These routes are a proposed contract and are **not implemented by the current local Ollama smoke-test Relay**.

- `POST /v1/workers/heartbeat`
  - Request: `{ worker_id, capabilities, status }`
  - Response: `{ accepted, server_time, lease_seconds }`
- `POST /v1/workers/jobs/claim`
  - Request: `{ worker_id, roles, capabilities }`
  - Response: `{ job: null }` or `{ job: { id, lease_token, lease_expires_at, role, task, context, response_schema, idempotency_key } }`
- `POST /v1/workers/jobs/{job_id}/heartbeat`
  - Request: `{ lease_token }`
  - Response: `{ accepted, lease_expires_at }`
- `POST /v1/workers/jobs/{job_id}/complete`
  - Request: `{ lease_token, idempotency_key, output }`
  - Response: `{ accepted, result_id, review_status }`
- `POST /v1/workers/jobs/{job_id}/fail`
  - Request: `{ lease_token, retryable, error_code }`
  - Response: `{ accepted, retry_scheduled }`

The coordinator must verify worker ownership, instance membership, role assignment, lease ownership, expiry, revocation, and idempotency. The client never supplies an authoritative user id or GM id.

## 5. Job and output rules

Every job includes a role, minimal authorized context, response schema, deadline, and idempotency key. Output is untrusted model text until server-side schema and policy validation succeeds.

For the existing play page integration, the primary narrator eventually emits the established game-aware result contract (including `ir_action_plan`, and optionally `ir_story_proposal` / `ir_check_suggestion`). Worker results must be adapted to that contract by the coordinator; workers do not call game-state RPCs directly.

- Narrative and dialogue outputs are drafts until accepted by the orchestrator.
- Story changes use the existing proposal/review process and Runtime revision checks.
- Attribute check suggestions may contain target character, attribute, reason, and rationale only. GM sets DC; the platform owns dice and results.
- No worker may directly change character sheets, inventory, map, clock, combat, NPC state, or instance status.
- Conflicting drafts are resolved by the orchestrator/GM, never by last-write-wins.

## 6. Privacy and credentials

- Provider API keys stay on the machine that runs that worker (or in a dedicated trusted backend secret store). Never store them in public Supabase rows, scenario JSON, browser localStorage, or job output.
- Worker credentials are distinct from Supabase user access tokens and are scoped to a participant, worker, instance, role, and expiry.
- GM-private context requires explicit GM authorization for that worker. Being a participant or providing an API key does not automatically grant access to hidden story data.
- The coordinator returns only the minimum context required for the assigned role. Do not include unrelated player secrets or hidden information.
- Logs must redact bearer credentials, API keys, and private prompt content by default.
- Revocation and participant removal invalidate active leases; expired/revoked workers cannot submit accepted results.

## 7. Availability and fallback

GM configures an ordered primary/fallback pool per role. The coordinator may retry on another eligible worker after timeout, explicit failure, missed heartbeat, or revoked consent. Jobs must be idempotent so retries cannot duplicate events or actions.

If no eligible worker remains, pause that AI task and notify the GM. Do not silently switch to an unauthorized provider, consume another participant's quota, or execute a partial result.

## 8. Initial implementation milestones

1. Contract and threat model (this document).
2. Local Worker CLI with provider adapters and outbound polling loop.
3. Server-side pairing, worker registry, heartbeat, lease queue, revocation, and idempotent completion endpoints.
4. Per-instance GM assignment UI and fallback pool.
5. Adapter from worker outputs to the existing game-aware Relay response/action pipeline.
6. Tests for authorization, hidden-context isolation, lease expiry, retries, revocation, duplicate completion, provider failure, and two-worker concurrency.
7. Browser and multi-participant live E2E before enabling this in formal instances.

## 9. Current limitations

- `ai-relay/server.mjs` is currently a local Ollama inference smoke-test endpoint only.
- It does not implement this worker protocol, Supabase JWT validation, pairing, task leasing, heartbeat, revocation, GM story context, action execution, or AI check-suggestion creation.
- The proposed worker CLI cannot connect to the game until the coordinator endpoints above exist.
- No production migration or formal-instance feature flag should be enabled until the security and E2E milestones pass.


## 10. Database foundation status (2026-12-19)

The first private database layer is now applied and included in PR #20:

- `private.ai_workers`: owner-bound Worker identity, provider metadata, capability allowlist, hashed credential and revocation state.
- `private.ai_worker_pairing_codes`: one-time pairing-code hash, instance/owner scope, expiry and failed-attempt counter.
- `private.ai_worker_instance_grants`: per-instance role allowlist and explicit GM-private-context grant.
- `private.ai_worker_jobs`: queued/leased/completed/failed/cancelled task state, lease hash/expiry, bounded retries and idempotency key.
- `private.ai_worker_job_results`: one JSON draft per job with pending/accepted/rejected review status.
- `private.ai_worker_events`: audit events for worker lifecycle and job lifecycle.

All six tables are in the non-exposed `private` schema, have RLS enabled, have no direct policies, and grant no table privileges to `anon`, `authenticated`, or `service_role`. Credential, pairing and lease values are represented as 32-byte hashes. No provider API keys are stored in Supabase.

**This is a schema foundation only.** Pairing RPCs, Worker gateway/Edge Functions, lease operations, GM grant/revoke UI, output validation and live Worker execution remain pending. The local Worker CLI must not be connected to the game coordinator until those endpoints are implemented and tested.


## 11. Pairing and per-instance grant RPCs (2026-12-19)

The first database-backed lifecycle operations are now implemented:

- Participants (the instance GM or an approved player) can create an instance-scoped, one-time 256-bit pairing code with a 2–15 minute expiry. At most three unexpired codes may exist per owner/instance.
- The trusted coordinator exchanges the code through a `service_role`-only RPC. The RPC rechecks instance state and owner membership, atomically consumes the code, creates the Worker identity, and returns its random credential once. Only its SHA-256 hash is stored.
- Participants can list only their own Worker metadata and revoke their own Worker. Owner revocation also revokes all per-instance grants.
- The instance GM can grant a Worker only after that Worker has been paired by its owner for the same instance. Requested roles must be within the Worker-declared capability set.
- GM-private context remains a separate explicit boolean grant; it is not implied by pairing, membership, or provider contribution.
- The instance GM can revoke a per-instance grant without revoking the participant's Worker globally.

RPC permissions are split between authenticated participant/GM operations and a service-role-only pairing exchange. All functions use an empty search path and fully qualified object names.

Verification used a rollback-only SQL transaction to exercise code creation, trusted exchange, GM grant, owner listing, and owner revocation. The transaction completed without SQL errors and rolled back; all six Worker tables remain empty. Function ACL inspection confirmed no anon execution, no authenticated execution of the pairing exchange, and service_role execution for that exchange.

**Still not deployed:** there is currently no Supabase Edge Function in the project. The Worker CLI cannot pair or poll the game yet. The coordinator HTTP endpoints, token-authenticated heartbeat/claim/lease/complete/fail RPCs, result validation, browser UI and live E2E remain future work.


## 12. Worker credential gateway and leases (2026-12-19)

Five service-role-only RPCs now back the future HTTP coordinator: Worker heartbeat, job claim, lease renewal, completion and failure. The database validates Worker credential hashes, stored instance grants, role allowlists, explicit GM-private-context permission, lease token ownership, lease expiry and idempotency. A claim leases one task using row locking; expired leases are retried within a bounded attempt count. Completion stores a pending draft only and does not execute game actions.

Rollback-only SQL tests covered the happy path, duplicate completion, private-context isolation and revoked-credential rejection. They did not exercise an HTTP Edge Function or a live Worker process.

The Supabase project still has no Edge Functions. The five RPCs are not directly callable by browser or Worker clients; the planned Edge Function must hold the service-role key and expose only the narrow HTTP contract.


## 13. Edge Function coordinator source and local pairing command (2026-12-19)

Added `supabase/functions/ai-worker/index.ts` as the HTTPS gateway source. It routes pairing, heartbeat, job claim, lease renewal, completion and failure requests to the service-role-only SQL RPCs. It validates request size, Worker bearer format, UUIDs and payload shape; responses are no-store; provider keys and model prompts are not logged. Pairing attempts have a per-isolate best-effort rate limit in addition to the high-entropy one-use pairing code.

Added `supabase/config.toml` with JWT verification disabled for this function because it authenticates the custom 256-bit Worker bearer credential itself. The function must remain protected by its own strict token checks; never expose the service-role key.

Added `ai-worker/pair.mjs` and updated the Worker environment template. After the website issues an instance-scoped pairing code, the user can run the pairing script to exchange it and save the Worker ID/token locally in the ignored `ai-worker/.env`. The script clears the one-time pairing code and does not print the full Worker credential. Provider API keys remain local.

**Deployment status:** source is committed to PR #20 only. The Edge Function has not been deployed to Supabase, and no real HTTP pairing/Worker E2E has been run. The example coordinator URL will return unavailable until the function is deployed. The website UI for issuing pairing codes and GM grants is also pending.


## 14. Revocation and instance Worker controls (2026-12-19)

Revoking a per-instance grant or globally revoking a Worker now releases its active leases immediately. Jobs with retry budget are returned to the queue; exhausted jobs fail. Lease renewal, completion and failure re-check the current Worker grant, role, instance state, membership and private-context scope, so a stale lease cannot be used after revocation.

The play workspace now includes participant-owned one-time pairing-code creation and an exact-instance-GM Worker roster. The GM can choose allowed roles, separately toggle GM-private context, save a grant, and revoke a grant. The UI calls the restricted RPCs; it does not read private Worker tables directly.

The coordinator Edge Function source, local pairing command and play-page controls are committed in PR #20. They are not deployed to the Supabase project or formal website. The Edge Function deployment and browser/network E2E remain pending.


The participant Worker panel also lists the signed-in user's own registered Workers and provides owner-side global revocation. Revocation invalidates the credential and all grants; the GM roster reflects the updated availability after refresh.


## 15. Relay dispatch and GM-visible pause alerts (2026-12-19)

The Relay now supports opt-in distributed narration dispatch with `IR_AI_WORKER_MODE=required`. In this mode, the main AI GM chat request is queued as a `primary_narrator` task. The Relay derives the creator from its verified Supabase identity, chooses `player_safe` or GM-only `gm_private` scope, polls the result reader, and sends the returned content through the same action-plan validation used by the direct-model path.

The browser checks the Relay health endpoint to determine whether Worker mode is enabled. In Worker mode, browser model/API-key settings are not sent; each Worker uses its own local provider configuration. A stable request UUID is retained across retries so a timed-out queued job can be reused idempotently.

If the job remains queued/running past the configured wait limit, the Relay returns HTTP 503 and never falls back to the Relay host model or another participant's quota. It records a private dispatch-pause event; the exact instance GM sees the alert in the Worker authorization panel.

Current scope limits:
- The primary narration request is required in Worker mode. Independent `reviewer` and `story_analyst` tasks are dispatched in parallel only when live Workers have the corresponding explicit grants and GM-private permission; either specialist may be absent.
- Reviewer and story-analysis outputs are schema-checked and shown as GM-only advisories. They cannot approve or execute game actions, alter story state, or override the primary GM.
- `npc_dialogue` and `check_advisor` remain future specialist roles; their orchestration is not yet connected.
- The Edge Function coordinator is still source-only and has not been deployed. No live multi-device Worker E2E or browser E2E has been run.
- Unit tests cover primary dispatch, optional reviewer dispatch, no-worker timeout with GM alert request, and oversized-context rejection.


## 16. Optional reviewer and story analyst Workers (2026-12-19)

After the primary narrator response has passed the existing action-plan validation, the Relay checks the live, explicitly granted Worker roles through the service-role-only `ai_worker_available_roles` RPC. For an exact instance GM request, a `reviewer` task is dispatched only when a Worker is online with the `reviewer` role and separate GM-private context permission.

The reviewer receives the same GM-authorized request context plus the candidate response and is instructed to return a strict advisory JSON object (`approved`, `concerns`, `rationale`). In parallel, the story analyst receives the GM-authorized context and candidate response and returns `observations`, `unresolved_questions`, and `rationale` about continuity and prerequisites. The Relay validates both envelopes. The GM UI shows reviewer concerns and unresolved story questions, while retaining the primary GM's output and decision authority. Either specialist timing out, returning malformed output, or being absent is non-blocking and does not trigger a fallback provider or a pause alert.

The available-role RPC returns only role names with a live heartbeat and active per-instance grant. It is service-role-only; it does not expose worker IDs, provider details, or credentials to the browser.
