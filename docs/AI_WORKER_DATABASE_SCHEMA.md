# AI Worker Database Schema

Status: database foundation applied to the connected Supabase project and included in PR #20. No Worker HTTP coordinator or pairing RPC is live yet.

## Private tables

| Table | Purpose |
|---|---|
| `private.ai_workers` | Worker identity, owner, provider metadata, role capabilities, SHA-256 credential hash, revocation and heartbeat timestamp. |
| `private.ai_worker_pairing_codes` | One-time, expiring pairing-code hashes scoped to an instance and participant. |
| `private.ai_worker_instance_grants` | GM-controlled per-instance role allowlist and explicit GM-private-context permission. |
| `private.ai_worker_jobs` | Queued tasks, context scope, worker assignment, lease hash/expiry, retry count and idempotency key. |
| `private.ai_worker_job_results` | One untrusted JSON draft per job, pending GM/orchestrator review. |
| `private.ai_worker_events` | Append-only-style audit trail for pairing, grants, leases, results and revocation events. |

## Security posture

- All six tables are in the non-exposed `private` schema.
- RLS is enabled on all six tables.
- No RLS policies or direct table grants are provided to `anon`, `authenticated`, or `service_role`.
- No provider API key is stored in Supabase. Only provider kind/model metadata is stored; secrets stay on the Worker host.
- Worker credentials, pairing codes and lease tokens are stored as 32-byte hashes, not plaintext.
- A Worker has no direct game-state write path. Job results are draft JSON and are not executable game actions.
- GM-private context is represented by an explicit grant flag and a per-job context scope. The future coordinator must enforce both checks before including private context in a job.
- The schema uses existing `public.instances`, `public.instance_members`, and `auth.users` identities rather than inventing a second account/membership system.

## Role identifiers

- `primary_narrator`
- `npc_dialogue`
- `story_analyst`
- `check_advisor`
- `reviewer`

## Important implementation boundary

The migration creates the storage model only. The following are not yet implemented or enabled:

1. Authenticated pairing-code creation and participant-owned Worker listing/revocation RPCs.
2. A service-role-only pairing exchange that returns the Worker credential once.
3. Edge Function / HTTPS coordinator endpoints for heartbeat, claim, lease renewal, completion and failure.
4. GM RPC/UI to grant and revoke a Worker for an instance, choose roles, and explicitly authorize GM-private context.
5. Lease recovery, retry scheduling, duplicate completion handling and output schema validation.
6. Integration with the existing `ir_action_plan`, story proposal and check suggestion pipeline.

Do not configure the local Worker against the game yet. The existing `ai-relay` remains a local Ollama smoke-test endpoint and is not this coordinator.


## Pairing and grant RPCs (2026-12-19)

The following RPCs are now implemented in Supabase:

### Participant-owned operations

- `create_ai_worker_pairing_code(instance_id, expires_minutes)`: GM or approved player creates a 256-bit one-time pairing code. Valid for 2–15 minutes; at most three active codes per owner/instance.
- `list_my_ai_workers()`: returns only the signed-in user's Worker metadata and grant status. Never returns credential hashes or raw credentials.
- `revoke_my_ai_worker(worker_id)`: owner revokes the Worker; all its instance grants and related pairing codes are revoked.

### GM operations

- `gm_grant_ai_worker(instance_id, worker_id, allowed_roles, can_access_gm_context)`: only the instance GM can grant. The Worker must have been paired by its owner specifically for this instance, and requested roles must be within the Worker-declared capabilities.
- `gm_revoke_ai_worker(instance_id, worker_id)`: only the instance GM can revoke the per-instance grant.

### Trusted coordinator operation

- `exchange_ai_worker_pairing_code(...)`: EXECUTE is granted only to `service_role`; the future Edge Function uses it to consume the pairing code atomically and issue the Worker credential once. It checks instance state and the owner's membership again at exchange time.

All functions use an empty search path and schema-qualified object names. Public RPC permissions are restricted: participant/GM RPCs are granted to `authenticated`, while the exchange RPC is restricted to `service_role`. Pairing codes are hashed, one-time, and instance/owner-scoped.

### Verification

- A transaction-only test exercised pairing-code creation, trusted exchange, GM grant, owner listing and owner revocation; it completed without SQL errors and was rolled back, leaving all six Worker tables empty.
- Function privilege inspection confirmed no `anon` EXECUTE; authenticated-only operations are not executable by `anon`; pairing exchange is not executable by `authenticated` and is executable by `service_role`.
- RLS remains enabled with zero direct policies on all six Worker tables.
- This does not yet provide a public Worker HTTP endpoint. The Edge Function coordinator and browser UI are still pending.


## Worker credential gateway and job leases (2026-12-19)

Implemented service-role-only RPCs for the trusted Edge Function gateway:

- `ai_worker_heartbeat(worker_id, worker_token)`: validates the Worker credential hash and updates last-seen time.
- `ai_worker_claim_job(worker_id, worker_token)`: leases one queued job to an eligible Worker using `FOR UPDATE SKIP LOCKED`; role and instance permissions come from the stored GM grant, not from client-supplied role claims.
- `ai_worker_renew_job_lease(...)`: renews a 60-second lease only for the assigned Worker with the matching lease token.
- `ai_worker_complete_job(...)`: validates Worker credential, lease, idempotency key and JSON object size; stores output as a pending review draft and marks the job completed. Duplicate completion returns the existing result.
- `ai_worker_fail_job(...)`: verifies lease ownership and either requeues within the retry limit or marks the job failed.

Expired leases are recovered during the next claim request. Expired tasks are requeued within the attempt limit; exhausted tasks are marked failed. A Worker without explicit GM-private-context permission cannot claim a `gm_private` job.

All five gateway RPCs are executable only by `service_role`; they are not exposed to `anon` or `authenticated`. The Worker credential validator is private and not directly executable by API roles.

### Verification

Rollback-only transactions exercised:
- pairing, grant, heartbeat, job claim, lease renewal, completion and duplicate completion;
- private-context isolation for a Worker without the GM-private grant;
- owner revocation followed by rejection of the revoked Worker credential.

The tests completed without SQL errors and rolled back. All Worker tables remain empty. These are SQL-side claim/role simulations, not live Edge Function or network E2E tests.

The gateway SQL is applied, but the Edge Function source and Worker client integration are still pending. Do not point the local Worker at the game yet.


## Revocation invalidates active leases (2026-12-19)

A follow-up hardening migration now makes revocation immediate:

- A private helper checks the Worker credential, active instance grant, role, instance state, current owner membership, and GM-private-context scope.
- Lease renewal, completion and failure re-check that grant immediately before changing the job.
- GM revocation of an instance grant releases that Worker's active leases. Jobs are requeued if attempts remain, otherwise marked failed.
- Owner-wide Worker revocation invalidates the credential, revokes all grants and releases all active leases.
- A Worker cannot continue renewing or completing a job after its instance grant is revoked.

Rollback-only test: paired and granted a Worker, leased a task, revoked the instance grant as GM, then attempted lease renewal. The renewal was rejected and the job was returned to the queue. The transaction rolled back; no test Worker or job remains.


## Relay dispatch and GM pause alerts (2026-12-19)

The trusted GM Relay can now create and read Worker jobs through two service-role-only RPCs:

- `ai_worker_enqueue_job(...)` validates the instance, creator membership, job/role allowlists, context scope, payload size and idempotency key before queueing a task.
- `ai_worker_get_job_result(instance_id, job_id, created_by)` returns status or the completed Worker output only to the original job creator.

When a Relay request reaches its wait limit while the job is still queued/running, the Relay calls `ai_worker_record_dispatch_pause(...)`. This function verifies the service role and job creator, then records a private `relay_dispatch_paused` event. The exact instance GM can see the latest 10 alerts through `gm_list_instance_ai_workers`; ordinary players cannot read this private event stream.

The dispatch-pause recorder is service-role-only. The GM roster RPC remains authenticated but checks `auth.uid() = instances.gm_id` inside the function. All direct Worker tables remain RLS-enabled without client policies or direct client grants.

Verification:
- Enqueue and result-reader function privileges: anon/authenticated denied, service_role allowed.
- In a rollback-only transaction, queued a test job, recorded a pause alert, and verified the exact instance GM roster returned the matching job alert.
- The transaction was rolled back; no test job or alert remains.
