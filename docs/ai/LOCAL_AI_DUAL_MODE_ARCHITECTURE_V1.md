# Local AI Dual Mode Architecture v1

## Decision

The platform will support both:

1. **Personal local AI** — each user may run a local model on their own computer. The first intended surface is the Training Center, where it can help with private practice and experimentation.
2. **Shared GM-hosted local AI** — one designated GM host runs the model for the entire instance. This single model produces shared narration and structured action proposals. All players in that instance observe the same GM output; proposed actions require explicit confirmation before the server executes them.

The Training Center also supports a user-configured OpenAI-compatible BYOK endpoint. This is a separate, personal assistant feature and does not configure or provide remote inference for the GM Relay.

## Authority boundary

A local model is never the game rules authority. It may propose narration and structured actions only. The existing server-authoritative command executor remains responsible for validating:

- actor ownership and GM permissions;
- active encounter and turn ownership;
- AP and MP costs;
- movement bounds and occupied destinations;
- known/published spells and techniques;
- action restrictions, legal targets, and idempotency.

The AI must not write character, combat, or instance state directly.

## Personal local mode

- Each browser connects to the local model service on that same user's computer.
- Ollama and LM Studio use non-streaming OpenAI-compatible chat completion requests to the configured local endpoint. The configured model identifier must match a model available in the local server.
- In addition, the Training Center personal assistant can send non-streaming Chat Completions requests to the user's configured OpenAI-compatible endpoint. Remote endpoints require HTTPS; HTTP is limited to loopback addresses. The user-supplied key is sent directly to that endpoint in a Bearer header, and the service must allow the website origin through CORS.
- The Training Center personal assistant does not read the game database or execute dungeon actions. Its API key and conversation remain in page memory.
- Default Ollama OpenAI-compatible endpoint: `http://localhost:11434/v1`.
- Default LM Studio OpenAI-compatible endpoint: `http://localhost:1234/v1`.
- Local profiles do not require an API key by default.
- A browser request to `localhost` addresses the computer running that browser. It does not address another player's or GM's computer.
- The GitHub Pages origin may need explicit CORS permission. Ollama supports additional origins through `OLLAMA_ORIGINS`; add only the exact trusted website origin (for this project: `https://appleton1539.github.io`) and restart the Ollama service. See the [Ollama FAQ](https://github.com/ollama/ollama/blob/main/docs/faq.mdx).
- In LM Studio, enable **Enable CORS** in Developer / Server settings, or start the CLI server with `lms server start --cors`. Keep the server bound to localhost; do not enable network serving for this personal mode. See [LM Studio server settings](https://lmstudio.ai/docs/developer/core/server/settings) and [CLI server options](https://lmstudio.ai/docs/cli/serve/server-start).
- The current local adapter does not send an Authorization header. Leave local-server authentication disabled unless a later adapter adds support for its token scheme.
- This mode is suitable for training and private assistance. It must not independently execute authoritative actions in a shared encounter.

## Shared GM-hosted mode

- Exactly one designated GM model is authoritative for the instance's AI narration/action proposals.
- Remote players must not be told to call the GM's `localhost`; that hostname resolves to each player's own machine.
- A future implementation must use an authenticated relay or a deliberately configured private-network endpoint with access control, rate limits, origin validation, and transport security.
- Never expose Ollama or LM Studio's unauthenticated local service directly to the public internet.
- The relay must not be an unrestricted arbitrary-URL proxy. It must validate destination configuration and prevent SSRF/private-network pivoting.
- The GM host must explicitly start/stop the shared AI session and bind it to one instance.

## Current implementation status

Implemented in the frontend:

- Provider profile choices for Ollama local and LM Studio local in room and training settings.
- Training Center local inference adapter using the OpenAI-compatible `POST /v1/chat/completions` request format (`stream:false`).
- Training Center personal-assistant adapter for OpenAI-compatible Chat Completions endpoints, with HTTPS/loopback validation, CORS/network and timeout errors, and in-memory-only key handling.
- Local training chat UI with in-memory conversation history (up to 10 previous messages sent per request; last 20 message entries retained locally).
- Local endpoint validation restricts local profiles to `localhost`, `127.0.0.1`, or `::1`; requests time out after 90 seconds.
- Clear error messages cover missing model ID, HTTP errors, CORS/connection failures, and timeout.
- Provider settings and API keys remain memory-only; no credentials are written to Supabase, localStorage, sessionStorage, cookies, or character data.

Implemented in the standalone GM relay prototype (`gm-ai-relay/`):

- Binds to loopback and forwards only to a fixed loopback Ollama/LM Studio `/v1/chat/completions` endpoint.
- Uses an exact browser-origin allowlist, one configured instance UUID, request/body/response limits, concurrency limits, and per-user rate limits.
- Validates each Supabase access token against the Auth `/auth/v1/user` endpoint.
- Uses the caller's own JWT and existing RLS to authorize access. GM access requires `instances.gm_id` to match the authenticated user and instance status `active`; player access requires an `approved` `instance_members` row with `member_role='player'`.
- Requires an individual revocable session token (`X-IR-Relay-Token`) issued by the instance GM. Each request validates the token hash, user binding, expiry, revocation, instance state, and current membership.
- Maintains one in-memory conversation shared by all authorized members, accepts one plain-text player message per request, and only allows the authenticated GM to reset the history. One model generation at a time preserves message ordering; history is lost when the relay restarts.
- Retrieves caller-authorized combat context on each message and asks the local model for a strict JSON action plan.
- Validates proposed actions against the current context and displays them in the room UI for explicit user confirmation.
- On confirmation, calls the existing `execute_ai_combat_command` RPC with the caller JWT; the database remains authoritative for permissions, turn, AP/MP, legal actions and idempotency.

Not implemented:

- No standalone connection-test button or model discovery exists for personal local training; the first chat message is the practical connection test.
- Streaming responses and Anthropic, Gemini, and custom-protocol adapters are not implemented.
- The room UI has GM Relay URL/token inputs, a shared chat panel, a GM-only reset control, and explicit action confirmation/cancellation. Relay URL/token and the visible local transcript remain in browser memory only; the server-side shared conversation lives in relay memory.
- Per-player revocable relay sessions, caller-authorized live combat context, strict JSON action proposals, and the Relay-to-database execution route are implemented. GM action proposals are restricted to NPC actors; player proposals are restricted to the caller's own character. GM start/pause/reconnect/stop controls and automatic spell-effect resolution are not implemented. Shared conversation history is volatile and not persisted.
- Direct weapon and damaging-technique attack hits now resolve damage automatically through the existing server pipeline. Spell effects still require automatic dispatcher integration.

Therefore, enabling Ollama or LM Studio in the Training Center allows local text inference when the local server is running and browser CORS permits it. Selecting OpenAI-compatible allows direct inference through the user's configured HTTPS service. Both are personal training assistance only and are not connected to live instance actions. Shared GM inference remains separate and uses the authenticated Relay; this change does not add remote providers to that Relay. AI action proposals are shown for explicit confirmation and then routed through the existing server-authoritative executor.

## Recommended next stages

1. Add model discovery and an explicit connection-test button for Ollama and LM Studio.
2. Add a user-triggered connection test and safe error reporting without logging credentials.
3. Add GM start, pause, reconnect, and stop controls.
4. Implement safe model JSON repair/retry without weakening schema validation.
5. Add automatic spell-effect target selection, component dispatch and result narration after confirmed casts.
6. Test shared multi-browser GM mode with a live encounter, including role-based context privacy, token revocation, revoked membership, relay disconnects, and shared-history ordering.



## Relay combat context integration (2026-12-08)

- Each chat request retrieves active encounter data using the caller's Supabase JWT and `get_ai_combat_context`.
- Player requests are bound to the player's approved membership character; GM requests use an active NPC where available.
- Context is injected into the current model request only and is not persisted in shared history.
- Model responses use a strict JSON action-plan schema. Proposals are checked against context and shown for explicit confirmation; confirmed actions call `execute_ai_combat_command` through the caller's JWT. The database remains authoritative.


## Automatic attack damage（2026-12-08）

Confirmed AI attacks now resolve direct damage inside the existing atomic database executor. The context exposes equipped weapons; the Relay validates optional weapon selection. A single equipped weapon is selected automatically; multiple weapons require an exact inventory item ID. Direct-damage techniques use the existing technique resolver and MP costs. The damage functions permit a player's own attack damage only under a transaction-local flag set by the private AI executor; direct client calls remain GM/admin-only. Armor, resistance, shields, HP/death and damage-event logic are reused. Unarmed damage and non-damage techniques remain pending when no explicit runtime rule exists. Spell effects are not yet automatically dispatched.


## Post-execution narration and spell execution readiness（2026-12-08）

After a confirmed action batch commits, the Relay asks the same local model for narration-only JSON based on the authoritative database result. The model cannot issue another action in this phase. If narration generation fails, the already-committed action result is still returned and is not rolled back. The browser displays both narration and the structured execution result. The current database contains 95 spell effect specs, but zero are approved for automatic execution (`implemented`, `execution_allowed=true`, and no missing fields), so spell effects remain deliberately fail-closed and are not auto-applied.
