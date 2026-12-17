# Universal AI Provider Settings v1

## Status

Provider settings are held in page memory. The Training Center supports inference through Ollama, LM Studio, and OpenAI-compatible Chat Completions. Other personal provider profiles remain configuration-only. This does not add remote-provider support to the GM Relay.

## Supported configuration profiles

The room-level AI GM panel and the independent training-center panel allow the user to configure:

- Protocol profile: OpenAI-compatible, Anthropic Messages, Gemini, Custom, Ollama local, or LM Studio local.
- Ollama local profile defaults to `http://localhost:11434/v1`.
- LM Studio local profile defaults to `http://localhost:1234/v1`.
- Local profiles do not require an API key by default; the endpoint and model ID still need to match the local server configuration.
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

- The Training Center's OpenAI-compatible adapter sends a non-streaming `POST /chat/completions` request directly from the browser to the configured endpoint, with the user's key in a Bearer authorization header. The Base URL may be either a service base path (such as `/v1`) or a complete `/chat/completions` endpoint.
- OpenAI-compatible remote endpoints must use HTTPS. HTTP is accepted only for `localhost`, `127.0.0.1`, or `::1`. The configured service must allow CORS requests from the website origin.
- Ollama and LM Studio local inference continues to use the OpenAI-compatible Chat Completions format. The room-level personal Provider profile still only saves configuration; the GM Relay remains a separate service and does not gain a remote-provider adapter.
- The personal Training Center assistant does not read the game database or execute dungeon actions. Its prompts and responses stay in page memory.
- No model discovery or standalone connection-test button is implemented; sending the first training message is the connection test.
- Local endpoints are restricted client-side to localhost/loopback addresses; browser CORS settings may still block requests.
- Custom protocol is a placeholder; arbitrary request schemas and authentication headers are not implemented.
- No automatic model discovery or universal connection test is implemented.
- Provider CORS policies may prevent direct browser calls even when credentials and endpoint are correct. A browser-hosted GitHub Pages app calling `localhost` reaches the local machine running that browser, not a remote GM's computer.
- A standalone GM-hosted relay prototype exists in `gm-ai-relay/` and is wired to the room UI. It validates Supabase access tokens through Auth and checks GM ownership (`instances.gm_id`, active instance) or approved player membership using the caller's JWT and existing RLS. It also requires a shared `X-IR-Relay-Token`; this is not a per-player revocable credential. The Relay maintains one in-memory conversation shared by authorized members, but it is not connected to AI combat context or the authoritative command executor. Never expose Ollama or LM Studio directly to the public internet.
- Some services do not expose an API, and consumer subscriptions or login tokens are not necessarily API keys.
- Supporting a provider requires implementing and testing its request format, authentication, response parsing, error handling, and structured-output behavior.
- Never place a provider key in frontend source code or Supabase records.
- Any future server-side proxy must validate destination hosts and block private/internal network targets to prevent SSRF. It must not be an unrestricted arbitrary-URL proxy.

## Next implementation stages

1. Add model discovery and explicit user-triggered connection tests for the Training Center's local models.
2. Keep any future provider work scoped to its intended UI; do not route personal Training Center credentials through the GM Relay.
3. If another provider protocol is added, implement and test its authentication, response parsing, CORS behavior, and error handling independently.
4. Keep GM actions routed through the existing server-authoritative `execute_ai_combat_command` RPC.

## Related implementation

- Frontend: `index.html`
- Existing server-authoritative combat context and command executor:
  `supabase/patches/20261203_add_ai_combat_context_and_command_executor.sql`
- AI GM execution contract:
  `docs/ai/AI_GM_COMMAND_EXECUTION_V1.md`
- API key session handling:
  `docs/ai/AI_API_KEY_SESSION_HANDLING_V1.md`
