# Universal AI Provider Settings v1

## Status

Implemented in the GitHub Pages frontend as a memory-only configuration layer. This is **not yet a working model adapter** and does not make provider requests.

## Supported configuration profiles

The room-level AI GM panel and the independent training-center panel allow the user to configure:

- Protocol profile: OpenAI-compatible, Anthropic Messages, Gemini, or Custom.
- Base URL / endpoint.
- Model ID.
- User-supplied API key.

Room configuration is isolated by instance ID. Training configuration is independent from all rooms.

## Memory and credential handling

- API keys and provider settings exist only in JavaScript memory while the page is open.
- No API key or provider setting is written to Supabase, localStorage, sessionStorage, cookies, or character records.
- The key is not exposed by a public getter on `window.irAIKeys`.
- Signing out clears in-memory credentials and provider settings and clears visible key inputs.
- Explicitly leaving AI mode for a room or training center clears that scope's key and provider settings.
- Browser memory-only storage is not a guarantee against malicious scripts or XSS. A compromised page can potentially read values in memory.

## Important limitations

- Selecting a protocol currently saves a configuration choice only. No fetch request is sent to any AI provider.
- Custom protocol is a placeholder; arbitrary request schemas and authentication headers are not implemented.
- No automatic model discovery or universal connection test is implemented.
- Provider CORS policies may prevent direct browser calls even when credentials and endpoint are correct.
- Some services do not expose an API, and consumer subscriptions or login tokens are not necessarily API keys.
- Supporting a provider requires implementing and testing its request format, authentication, response parsing, error handling, and structured-output behavior.
- Never place a provider key in frontend source code or Supabase records.
- Any future server-side proxy must validate destination hosts and block private/internal network targets to prevent SSRF. It must not be an unrestricted arbitrary-URL proxy.

## Next implementation stages

1. Implement protocol-specific request adapters for OpenAI-compatible, Anthropic Messages, and Gemini.
2. Add explicit user-triggered connection tests, with no key transmission until the user initiates the test or AI action.
3. Normalize provider responses into a strict AI GM action proposal schema.
4. Validate action proposals in the frontend and execute only through the existing server-authoritative `execute_ai_combat_command` RPC.
5. Keep AP, MP, movement, turn ownership, spell knowledge, target legality, and other game rules authoritative on the server.
6. Add per-provider CORS and error diagnostics without logging API keys or Authorization headers.

## Related implementation

- Frontend: `index.html`
- Existing server-authoritative combat context and command executor:
  `supabase/patches/20261203_add_ai_combat_context_and_command_executor.sql`
- AI GM execution contract:
  `docs/ai/AI_GM_COMMAND_EXECUTION_V1.md`
- API key session handling:
  `docs/ai/AI_API_KEY_SESSION_HANDLING_V1.md`
