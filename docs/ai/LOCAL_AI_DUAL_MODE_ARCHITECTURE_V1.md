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
- Default Ollama OpenAI-compatible endpoint: `http://localhost:11434/v1`.
- Default LM Studio OpenAI-compatible endpoint: `http://localhost:1234/v1`.
- Local profiles do not require an API key by default.
- A browser request to `localhost` addresses the computer running that browser. It does not address another player's or GM's computer.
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
- Default local endpoints are prefilled when a local provider is selected.
- Local profiles can be enabled without an API key.
- Provider settings and any cloud API key remain memory-only; no credentials are written to Supabase, localStorage, sessionStorage, cookies, or character data.
- The room UI explains that its current settings are browser-local and are not yet shared with other players.

Not implemented:

- No Ollama or LM Studio inference request is sent.
- No connection test, model discovery, CORS diagnostic, streaming response, or response normalization exists.
- No GM-hosted relay, shared session ownership, or remote player transport exists.
- No AI output is yet connected to the existing server-authoritative command executor.

Therefore, enabling a provider in the current UI only saves a local configuration/mode flag. It does not mean an AI GM is connected or operational.

## Recommended next stages

1. Implement and test an OpenAI-compatible local adapter for Ollama and LM Studio.
2. Add a user-triggered connection test and safe error reporting without logging credentials.
3. Normalize model output into a strict action-proposal schema.
4. Route proposals through `execute_ai_combat_command`; never allow direct model writes to game tables.
5. Implement the GM-hosted relay as a separate service with authenticated instance-bound sessions.
6. Add GM controls for start, pause, reconnect, and stop; reject proposals from non-authoritative AI sessions.
7. Test personal training mode and shared multi-browser GM mode separately.

