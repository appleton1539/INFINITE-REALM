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
