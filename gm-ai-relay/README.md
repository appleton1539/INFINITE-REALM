# INFINITE REALM — GM AI Relay (prototype)

This is a small Node.js relay for a **single GM-hosted local model and one instance**. It forwards player messages to an Ollama or LM Studio OpenAI-compatible endpoint bound to loopback and maintains one in-memory conversation shared by all authorized members of that instance.

## Status and security boundary

- Prototype transport layer. Supabase Auth identity validation, database-enforced per-user session authorization, shared in-memory conversation, and the room UI connection, and live caller-authorized combat-context injection are implemented. The relay is **not yet integrated with structured action proposals or the authoritative command executor**.
- Every member has an individual revocable Relay session credential bound to their Supabase user and this instance. Each request also requires the caller's own Supabase access JWT; the database validates the token hash, expiry, revocation, active instance, and current GM/approved-player status on every request.
- The relay binds to `127.0.0.1`, accepts one configured instance UUID, and forwards only to a fixed loopback model endpoint. It does not accept arbitrary model URLs or arbitrary paths. It verifies the supplied Supabase access JWT through the project's Auth `/auth/v1/user` endpoint. It then calls the narrowly scoped `validate_ai_relay_session` RPC with the same user JWT and publishable key. The private database table stores only SHA-256 token hashes. A token is bound to one user and instance, expires after 1–168 hours, and can be individually revoked by the instance GM.
- It never exposes the Ollama/LM Studio port, logs prompts, or stores credentials.
- It accepts one plain-text player message per request and maintains up to 10 recent exchanges in memory. On every message it queries the current active encounter and calls `get_ai_combat_context` using the caller's JWT; player context is limited to their approved character and GM context prefers an active NPC. Fresh context is injected into that request only and is not stored in chat history. User-provided system/assistant messages are rejected by design. Only the GM can reset shared conversation memory with `POST /v1/session/reset`. No tool calls or structured action execution.
- The GM issues a separate session token to each approved player in the room UI. The raw token is displayed only once; deliver it privately. Use HTTPS through a controlled tunnel for remote players. Do not expose the relay with a raw port-forward.
- The next major implementation step is to provide the AI GM with authorized instance/character context and route approved structured actions through the existing server-authoritative command executor.

## Requirements

- Node.js 20 or newer.
- Ollama or LM Studio running on the GM computer with its OpenAI-compatible API enabled.
- A secure HTTPS tunnel or private network route if remote players need access.

## Configure

Copy `.env.example` values into your shell environment (the relay intentionally has no dotenv dependency). Generate a strong token:

```bash
openssl rand -hex 32
```

Set:
- `IR_RELAY_INSTANCE_ID`: UUID of the instance this relay serves.
- No shared relay secret is required. The GM issues per-user 64-character hexadecimal session credentials from the active instance's AI Relay panel. Each user sends their own credential in `X-IR-Relay-Token`.
- `IR_SUPABASE_URL`: project URL, e.g. `https://<project-ref>.supabase.co`.
- `IR_SUPABASE_PUBLISHABLE_KEY`: Supabase publishable key (or legacy anon key). Never use a service-role/secret key here.
- `IR_MODEL_ID`: exact local model identifier.
- `IR_MODEL_BASE_URL`: Ollama `http://127.0.0.1:11434/v1` or LM Studio `http://127.0.0.1:1234/v1`.
- `IR_ALLOWED_ORIGINS`: comma-separated exact browser origins. Default is `https://appleton1539.github.io`.

Then run:

```bash
node gm-ai-relay/server.mjs
```

The relay listens on `127.0.0.1:8787` by default. Verify locally:

```bash
curl http://127.0.0.1:8787/health
```

## API

`POST /v1/chat/completions`

Headers:
- `X-IR-Relay-Token: <individual 64-character session token>` (issued by the instance GM; bound to the authenticated user)
- `Authorization: Bearer <Supabase user access JWT>` (verified against Supabase Auth for every request)
- `Content-Type: application/json`
- Browser requests must originate from one of `IR_ALLOWED_ORIGINS`.

Body:
```json
{
  "instance_id": "the-configured-instance-uuid",
  "message": "Describe the chamber."
}
```

The relay constructs its own fixed system prompt and overrides the model identifier and `stream:false`. Limits: 64 KiB request body, 8,000 characters per player message, 1 MiB model response, 20 requests/minute per authenticated user, and one model generation at a time to preserve shared conversation ordering. Conversation history is memory-only and resets when the relay restarts or the GM calls `POST /v1/session/reset`. The reset endpoint requires the authenticated instance GM.

## Tunnel guidance

A tunnel should target **only** `http://127.0.0.1:8787`. Never tunnel ports 11434 or 1234. Configure HTTPS and an access policy at the tunnel provider where possible. An individual session token and Supabase user access JWT are still required by this relay. Do not put the token in a public repository, URL query string, or client-side source file.

## Known limitations

- Supabase Auth user validation and RLS-backed active-instance authorization are implemented. GM access requires `instances.gm_id` to match the authenticated user and instance status `active`; player access requires an `approved` membership row.
- No streaming, durable conversation storage, queue, reconnect, presence, or multi-instance support. If multiple active encounters are found, the Relay deliberately omits combat context instead of guessing which encounter the player means.
- The relay returns model text only; it does not execute game actions. It rechecks Supabase identity, session validity, current membership, and live combat-context access for each request.
- CORS is not authentication. Both an individual session token and a valid Supabase user access JWT are required.
- This is a prototype, not production-ready shared GM infrastructure.
