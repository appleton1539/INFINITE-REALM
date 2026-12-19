# Cloud AI Orchestrator Architecture

> Status: proposal and implementation contract for the isolated `feat/cloud-ai-orchestrator` branch.
> This document does not authorize merging PR #20, deploying Edge Functions, changing production Pages, or writing provider secrets.

## 1. Selected operating model

The project selects:

- **AI connection: direct** — the game client calls the project's HTTPS coordinator directly; no mandatory localhost GM Relay.
- **AI resource: shared** — the default provider credential and usage budget are shared by the project, not owned by one player.
- **Coordinator: cloud** — Supabase Edge Functions authenticate requests, assemble permitted context, call the configured provider, and validate returned drafts.

The network path is:

`Browser → Supabase Edge Function (AI GM coordinator) → configured AI provider`

Optional local execution remains available:

`Browser / coordinator → registered AI Worker → local Ollama or compatible endpoint`

A shared secret provider key must never be placed in browser code, localStorage, a public database row, or Git. Therefore “direct” means direct game-client-to-cloud-coordinator, **not** browser-to-provider with a shared secret. Browser-to-provider direct mode is only acceptable with a user-owned key or a provider-issued short-lived public/ephemeral credential, neither of which is the default shared mode.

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
- Selects the configured provider/model from server-controlled configuration; clients cannot submit arbitrary provider URLs, headers, or model endpoints.
- Enforces request size, output size, timeout, per-user and per-instance quotas, concurrency, and idempotency.
- Calls the provider and parses the response as untrusted data.
- Returns a narrative draft and/or structured proposal. It does not directly mutate game state.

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

## 5. Provider configuration and shared usage

Provider credentials are configured only as Supabase Edge Function secrets, for example:

- `IR_AI_PROVIDER_PRIMARY_KEY`
- `IR_AI_PROVIDER_SECONDARY_KEY` (optional)
- `IR_AI_PROVIDER_PRIMARY_MODEL`
- `IR_AI_PROVIDER_PRIMARY_BASE_URL` (deployment-controlled allowlist only)

The provider URL is deployment configuration, not a request parameter. Only HTTPS endpoints on an explicit allowlist are accepted. Do not store API keys in SQL tables, browser storage, HTML, source control, logs, or AI Worker job payloads.

Database metadata may store provider ID, enabled flag, model alias, priority, timeout, and quota policy, but never credentials. Keep configuration readable only by trusted server-side code.

Initial quota policy must be configurable and conservative:
- Global shared daily token/cost budget.
- Per-instance request and token budget.
- Per-user rate limit to prevent monopolization.
- Bounded concurrent requests.
- Idempotency by `client_request_id`.
- Usage records contain counts/cost estimates and provider/model identifiers, never prompts, secrets, or private context.

If the shared quota is exhausted, return a clear retryable quota response and pause AI narration; do not switch to another participant's personal provider key.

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

1. **Shared cloud AI (default):** no API key entry; status and quota are shown safely.
2. **My local AI (optional):** connect to the player's own Ollama/LM Studio endpoint, with explicit browser CORS and HTTPS/mixed-content warnings.
3. **My AI Worker (optional):** pair a Worker and grant it to an instance using the existing controls.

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
- [ ] Provider key is server-only and absent from all responses/logs.
- [ ] Provider URL/model cannot be overridden by client input.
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
- Added `supabase/functions/ai-gm/index.ts` as an authenticated bootstrap: JWT verification via Supabase Auth, strict CORS allowlist, 64 KiB request cap, no-store/security headers, safe provider-configuration status, and explicit 501 responses for routes whose membership/context/authority adapters are not yet implemented. It is intentionally not a usable game endpoint yet.
- Added `[functions.ai-gm] verify_jwt = true` to `supabase/config.toml`; the existing Worker function keeps its custom bearer verification.
- Extended the AI Worker CI workflow to type-check the new Edge Function and run on the isolated branch.
- The next implementation task is exact instance-role authorization and authoritative context assembly, followed by provider adapter and integration tests.
