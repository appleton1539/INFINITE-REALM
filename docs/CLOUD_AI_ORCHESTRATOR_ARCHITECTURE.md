# Cloud AI Orchestrator Architecture

> Status: proposal and implementation contract for the isolated `feat/cloud-ai-orchestrator` branch.
> This document does not authorize merging PR #20, deploying Edge Functions, changing production Pages, or writing provider secrets.

## 1. Selected operating model

The project selects:

- **AI connection: direct** — the game client calls the project's HTTPS coordinator directly; no mandatory localhost GM Relay.
- **AI resources: room-scoped pool** — each instance room can add one or more cloud API credentials and one or more local AI endpoints/Workers. A credential or local model is contributed by a participant only with explicit consent. The pool belongs to that instance, not to the whole platform or a single permanent owner.
- **Coordinator: cloud** — Supabase Edge Functions authenticate requests, assemble permitted context, dispatch parallel tasks to eligible room resources, merge outputs, and validate returned drafts.

The network path for cloud providers is:

`Browser → Supabase Edge Function (AI GM coordinator) → one or more configured AI providers`

For local AI, use an outbound registered Worker:

`Local AI Worker → outbound polling / lease gateway ← Cloud AI coordinator`

A browser may optionally connect directly to its own local Ollama/LM Studio endpoint for personal use, but a cloud coordinator cannot reliably call another participant's localhost. To participate in shared multi-AI orchestration, local AI must be exposed through the existing outbound Worker protocol (or another authenticated outbound connector).

A provider key must never be placed in browser code, localStorage, a public database row, or Git. Room-scoped keys need server-side encrypted storage: the database stores ciphertext and non-secret metadata; the encryption master key is held only as an Edge Function secret. The exact key-vault implementation must be security-reviewed before deployment. This is different from one globally shared Supabase Edge Function provider key.

## 2. Responsibilities and trust boundaries

### Browser client

- Sends authenticated user requests and an instance ID to the coordinator.
- Renders AI narrative and proposed actions.
- Never receives provider secrets, service-role credentials, GM-private context belonging to another GM, raw Worker credentials, or unrestricted database records.
- Requires explicit player/GM confirmation for state-changing proposals.

### Cloud AI coordinator

- Verifies the Supabase access token and resolves the caller from the verified token, never from a caller-supplied user ID.
- Confirms the caller is the exact instance GM or an approved active participant for the requested operation.
- Reads instance state and scoped context through narrowly scoped RPCs.
- Selects eligible credentials and local Workers from the current instance's resource pool; clients cannot submit arbitrary provider URLs, headers, or model endpoints.
- Dispatches independent tasks concurrently (for example primary narration, rules review, NPC dialogue suggestions, and story analysis), with per-resource concurrency limits.
- Supports parallel review/ensemble tasks for important outputs, and merges results without allowing specialist outputs to override the authoritative primary result.
- Enforces request size, output size, timeout, per-resource, per-user and per-instance quotas, concurrency, and idempotency.
- Calls providers and parses every response as untrusted data.
- Returns a narrative draft and/or structured proposal. It does not directly mutate game state.
- Publishes room-safe resource status so participants can see which AIs are enabled, ready, busy, queued, offline, or in error. Never exposes keys or private endpoint credentials.

### AI provider

- Receives only the minimum context required for the current task.
- Is not authoritative for character stats, dice, inventory, combat, map, time, permissions, or instance lifecycle.
- May return malformed, fabricated, adversarial, or incomplete output; all output is validated before it is shown or used.

### Optional AI Workers

- Continue using the existing outbound polling and lease-based gateway.
- Can provide specialist roles (reviewer, story analyst, and future roles) only when explicitly paired and granted for the exact instance.
- GM-private jobs require the separate GM-private grant.
- Worker output remains an advisory draft. Revocation invalidates active leases.
- If no eligible Worker is available, the coordinator may use the configured cloud primary provider. It must not silently charge another player's personal quota.

## 3. Request contract

Base URL: Supabase project Functions URL, function name `ai-gm`.

All routes require:
- `Authorization: Bearer <Supabase access token>`
- `Content-Type: application/json`
- JSON request body no larger than 64 KiB (initial limit; can be lowered per route).
- A UUID `instance_id`.

### `POST /chat`

Request:

```json
{
  "instance_id": "uuid",
  "message": "player or GM input",
  "client_request_id": "uuid",
  "mode": "player"
}
```

`mode` is `player` or `gm`. The server derives the user's actual role and rejects mismatches. The client cannot request GM mode merely by setting this field.

Response:

```json
{
  "ok": true,
  "request_id": "uuid",
  "narrative": "validated narrative draft",
  "proposals": [],
  "usage": { "input_tokens": 0, "output_tokens": 0 },
  "provider": { "id": "primary", "model": "configured-model" }
}
```

### `POST /preview`

GM-only pre-start preflight. Checks provider configuration and connectivity, validates the instance's published/draft scenario context using the existing preflight rules, and returns a safe status. It must not initialize Runtime or start the instance.

### `POST /proposals/validate`

Validates a structured proposal against current database state and existing authoritative rules. Validation returns accepted/rejected reasons; it does not execute the proposal.

### `POST /session/reset`

Clears only the caller's coordinator-side conversational session for the specified instance. It does not delete story history, Runtime, events, or other users' sessions.

### `GET /status?instance_id=<uuid>`

Returns only safe connection state, effective role, available cloud provider status, and whether eligible Workers exist. Never returns secrets, raw private context, credentials, or internal provider response headers.

## 4. Context assembly and privacy

Context is assembled server-side from authoritative database state. The client must not send a complete character sheet, GM notes, Runtime snapshot, or a fabricated context blob and ask the coordinator to trust it.

Use separate context builders:

- **Player context:** caller's authorized character snapshot, public instance description, public story events, currently visible map state, permitted time/combat state, and rules needed for the current action.
- **GM context:** player-safe context plus the full scenario/runtime and GM-private notes, only after exact GM identity and active-instance checks pass.
- **Worker context:** role-scoped payload produced by the coordinator and existing gateway. The gateway's exact-instance grants and private-context bit remain authoritative.

The player map visibility whitelist and `get_ai_story_context` exact-GM restriction already introduced in PR #20 must remain in force. Do not bypass them with broad service-role queries. Any new SECURITY DEFINER RPC must verify `auth.uid()` against the authenticated request and exact instance role internally.

## 5. Room-scoped AI resources, credentials and usage

Each instance has an independent AI resource pool. The room can contain any supported number of resources subject to configurable safety limits:

- Cloud API key resource: provider, model, credential owner, display label, enabled state, role capabilities, priority, timeout and quota policy.
- Local AI resource: registered Worker ID, model/provider metadata, supported roles, heartbeat, current load and instance grant.
- Optional personal browser-local endpoint: available only to that browser session; it is not considered a shared room resource unless registered as an outbound Worker.

A participant may contribute a key or local Worker only after explicit consent. The room GM (or room policy) can enable/disable a contributed resource and assign permitted task roles. The contributor can revoke their resource; revocation must stop new task assignments and invalidate active leases where applicable. Removing a resource must not erase game history.

### Secret handling

Room-specific cloud API keys cannot be implemented by placing them in browser storage or by creating a single Edge Function secret per participant. The intended design is a server-side encrypted credential vault:
- Browser submits the key once over HTTPS after authentication and explicit consent.
- Edge Function validates provider type and encrypts the key before persistence.
- Database stores ciphertext, nonce, key version, owner ID, instance ID, provider metadata and status; RLS prevents client reads.
- Encryption master key is held only in an Edge Function secret and never returned to clients.
- Decryption occurs only inside the coordinator immediately before a provider request.
- Keys are redacted from errors, logs, traces and AI Worker job payloads.
- Key rotation and owner revocation are supported.
- This vault design requires a security review and automated tests before any real credentials are accepted.

Provider URLs and model endpoints are server-validated against provider-specific rules. Arbitrary client-supplied URLs are rejected to prevent SSRF. For compatible custom endpoints, the room GM must select an allowed provider class and the endpoint must pass HTTPS/private-network restrictions. Local models should use the Worker protocol rather than arbitrary cloud fetches to localhost.

### Resource scheduling and quotas

The coordinator schedules each task against eligible room resources based on role capability, health, latency, current load, quota remaining and room priority. It should support:
- Parallel dispatch for independent tasks.
- A primary response path that can stream/render as soon as the primary narrator finishes.
- Background specialist review that does not block the primary response unless the task policy explicitly requires consensus.
- Parallel independent opinions followed by a bounded merge step for high-impact decisions.
- Per-resource request/token/cost caps and per-owner spending controls.
- Per-instance budget and per-user rate limits.
- Bounded concurrency and queue depth.
- Idempotency by `client_request_id`.
- Usage records with counts/cost estimates and provider/model/resource identifiers, never raw keys or private prompts.

The room policy must explicitly define who pays for contributed cloud resources and whether they may be used for a given task. Never silently consume another participant's key or quota. If a resource is exhausted or revoked, mark it unavailable and reschedule only to other resources that the room policy and resource owner have authorized. If none remain, pause the affected AI task and notify the room.

## 6. Output validation and game authority

Provider responses are untrusted. The coordinator must:

1. Enforce response byte/token limits and timeout.
2. Parse the expected JSON envelope; reject malformed output.
3. Escape/render narrative as text, not executable HTML.
4. Validate any proposed stat, check, item, skill, damage, status, map, time, NPC, or combat operation against current database records and explicit scenario rules.
5. Return a proposal for confirmation or GM adjudication.
6. Route accepted state changes only through existing authoritative RPCs.
7. Record request ID, actor, instance, provider/model, usage, validation result, and outcome in an audit record without storing sensitive prompts by default.

The AI must not invent a rule, difficulty, item, stat value, hidden discovery, map connection, travel duration, or dice result. If the context lacks a rule or required data, it must ask for clarification or return an explicit `insufficient_context` result.

## 7. Migration from the local GM Relay

Keep `gm-ai-relay/server.mjs` and its tests during migration as a reference implementation. Do not remove it until parity tests pass.

| Existing capability | Cloud target |
| --- | --- |
| Local Relay auth/session | Supabase JWT + instance-scoped server session |
| Relay provider adapter | Edge Function provider adapter |
| Story preflight | `POST /preview` |
| `/v1/story/initialize` | Coordinator initialization path, with Runtime writes still through authoritative RPCs |
| Primary narration | `POST /chat` |
| Reviewer / story analyst dispatch | Existing Worker gateway, advisory-only |
| Action-plan validation | `POST /proposals/validate` + existing RPCs |
| Local Ollama | Optional registered Worker; not the shared cloud default |
| Local Relay URL/token UI | Removed from default player flow after cloud parity and E2E |

Do not port the 70k-line-class Relay server wholesale into one Edge Function. Extract pure, runtime-neutral validators and prompt/context builders into small modules, then wrap them with Deno-compatible provider and Supabase adapters. Preserve and run the existing story-runtime tests where applicable.

## 8. Front-end migration

The play workspace should expose these user-facing choices:

1. **Add cloud AI key:** a participant may add one or more provider keys to the current room after consent; the UI shows provider/model/owner label, never the secret.
2. **Add local AI Worker:** pair one or more Ollama/LM Studio Workers and grant them to the current instance using existing controls.
3. **Personal local-only mode (optional):** connect this browser to its own local endpoint; label it as browser-local and do not claim it is available to other room members.
4. **Room AI pool:** show all room resources and their live state, roles, current task, latency and safe quota/health metadata.

The old Relay URL and Relay token must no longer be required for ordinary instance play once the cloud endpoint is implemented and tested. Keep the Worker management panel and exact-GM grant controls.

Pre-start flow:
1. GM opens the recruiting instance preview.
2. Client calls cloud `/preview`.
3. Coordinator checks auth, GM identity, scenario context and provider connectivity.
4. Client shows a safe preflight result.
5. Existing start RPC remains the only mechanism that changes instance status.
6. Runtime initialization is idempotent and server-authoritative.

## 9. Failure handling

- Invalid/expired JWT: 401.
- Not a member or wrong GM: 403.
- Instance not in a permitted state: 409.
- Invalid payload: 400.
- Rate/quota exhausted: 429.
- Provider timeout/unavailable: 503 with retry guidance.
- Invalid provider output: 502; do not append it as canonical story.
- Duplicate `client_request_id`: return the prior safe result or a conflict, never double-charge or double-apply.
- Worker unavailable: use the configured shared cloud provider if policy allows; otherwise pause and notify GM.
- Provider failure must never start, end, or mutate an instance.

## 10. Security and acceptance checklist

Before enabling the cloud path in the test instance:

- [ ] JWT is verified by Supabase Edge runtime and caller identity is derived from claims.
- [ ] Player requests cannot access GM-private context or submit GM-only commands.
- [ ] GM-private context is available only to exact instance GM.
- [ ] Every room API key is encrypted server-side and absent from client reads, responses, logs and Worker payloads.
- [ ] Key contribution, room enablement, owner revocation and spending consent are explicit and audited.
- [ ] Provider URL/model cannot be overridden by untrusted client input.
- [ ] Multiple room resources can run independent tasks concurrently and merge validated results.
- [ ] Room status shows enabled/ready/busy/queued/offline/error resources without exposing secrets.
- [ ] All state mutations use existing authoritative RPCs and explicit confirmation.
- [ ] Context is assembled from database state, not client-supplied claims.
- [ ] Output and request sizes, timeouts, concurrency and quotas are bounded.
- [ ] Idempotency prevents duplicate provider charges and duplicate game actions.
- [ ] Worker role grants and revocation remain enforced.
- [ ] Player map payload whitelist and private story context isolation remain intact.
- [ ] Test instance remains recruiting until explicit GM start.
- [ ] Automated unit/type/syntax checks pass.
- [ ] Authenticated player, exact GM, unauthorized user, provider timeout, malformed output, quota and duplicate-request tests pass.
- [ ] Browser E2E passes on the isolated branch.
- [ ] No production merge, deployment, or Supabase secret change occurs without explicit approval.

## 11. Rollout stages

1. **Contract/documentation:** this document and route/permission contract.
2. **Cloud provider adapter:** add an isolated Edge Function with mocked-provider tests; do not deploy.
3. **Auth/context layer:** connect narrowly scoped database RPCs and role checks.
4. **Worker integration:** preserve existing worker gateway and add coordinator dispatch.
5. **Play-page integration:** add cloud shared AI as default behind a feature flag; retain local Relay fallback during parity testing.
6. **Test-instance E2E:** verify the developer test instance without starting it automatically.
7. **Deployment review:** only after explicit user approval, deploy Edge Function/secrets and consider PR review/merge separately.

## 12. Current implementation status

At the time this contract was added:
- PR #20 remains open and unmerged.
- This branch is based on the inspected PR #20 head.
- No production website, Supabase schema, Edge Function deployment, or provider secret has been changed.
- Added `supabase/functions/ai-gm/index.ts` as an authenticated bootstrap: JWT verification via Supabase Auth, strict CORS allowlist, 64 KiB request cap, no-store/security headers, and explicit 501 responses for routes whose room-resource, membership/context and authority adapters are not yet implemented. It is intentionally not a usable game endpoint yet.
- Clarified the resource model: each room owns a pool of participant-contributed cloud API credentials and local AI Workers, with explicit owner consent, room enablement, revocation, parallel dispatch, result merging and live status visibility. It is not a single global shared API key.
- Added `[functions.ai-gm] verify_jwt = true` to `supabase/config.toml`; the existing Worker function keeps its custom bearer verification.
- Extended the AI Worker CI workflow to type-check the new Edge Function and run on the isolated branch.
- The next implementation task is exact instance-role authorization and authoritative context assembly, followed by provider adapter and integration tests.
