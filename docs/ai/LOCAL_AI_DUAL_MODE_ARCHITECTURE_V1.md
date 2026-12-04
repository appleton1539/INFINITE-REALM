# Local AI Dual Mode Architecture v1

## Decision

The platform will support both:

1. **Personal local AI** — each user may run a local model on their own computer. The first intended surface is the Training Center, where it can help with private practice and experimentation.
2. **Shared GM-hosted local AI** — one designated GM host runs the model for the entire instance. This single model produces shared narration and structured action proposals. All players in that instance observe the same GM output.

Cloud BYOK providers remain supported alongside both local modes.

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
- The Training Center now sends non-streaming OpenAI-compatible chat completion requests to the configured local endpoint. The configured model identifier must match a model available in the local server.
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
- Local training chat UI with in-memory conversation history (up to 10 previous messages sent per request; last 20 message entries retained locally).
- Local endpoint validation restricts local profiles to `localhost`, `127.0.0.1`, or `::1`; requests time out after 90 seconds.
- Clear error messages cover missing model ID, HTTP errors, CORS/connection failures, and timeout.
- Default local endpoints are prefilled when a local provider is selected.
- Local profiles can be enabled without an API key.
- Provider settings and any cloud API key remain memory-only; no credentials are written to Supabase, localStorage, sessionStorage, cookies, or character data.
- The room UI explains that its current settings are browser-local and are not yet shared with other players.

Not implemented:

- No standalone connection-test button or model discovery exists; the first chat message is the practical connection test.
- Streaming responses are not implemented.
- Cloud provider inference adapters are not implemented.
- A standalone Node.js GM AI Relay prototype now exists in `gm-ai-relay/`. It binds to loopback, forwards only to a fixed loopback Ollama/LM Studio `/v1/chat/completions` endpoint, requires a shared bearer token, checks an exact origin allowlist, binds requests to one configured instance UUID, and applies body/concurrency/rate/timeout limits.
- The relay validates each Supabase access token against the Auth `/auth/v1/user` endpoint, then checks the configured instance using the caller's own JWT and existing RLS. GM access requires `instances.gm_id` to match the authenticated user and instance status `active`; player access requires an `approved` `instance_members` row with `member_role='player'`.
- The relay still uses a shared second-factor token (`X-IR-Relay-Token`) distributed by the GM. This is not a per-player revocable credential. The relay is not yet integrated with the room UI, AI combat context, or authoritative command executor.
- No AI output is yet connected to the existing server-authoritative command executor.

Therefore, enabling Ollama or LM Studio in the Training Center allows actual local text inference when the local server is running and browser CORS permits it. This is a training assistant only, not an AI GM and not connected to live instance actions. Enabling a provider in a room still only saves a local configuration/mode flag; shared GM inference is not implemented.

## Recommended next stages

1. Add model discovery and an explicit connection-test button for Ollama and LM Studio.
2. Add a user-triggered connection test and safe error reporting without logging credentials.
3. Normalize model output into a strict action-proposal schema.
4. Route proposals through `execute_ai_combat_command`; never allow direct model writes to game tables.
5. Add per-player revocable relay sessions or short-lived relay credentials; the current shared relay token remains a shared second factor.
6. Connect the room UI to the authenticated relay without persisting either credential; add GM start, pause, reconnect, and stop controls.
7. Feed only validated AI proposals into the existing server-authoritative command executor; never execute model output directly.
8. Test personal training mode and shared multi-browser GM mode separately, including token rotation, revoked membership, and relay disconnects.

