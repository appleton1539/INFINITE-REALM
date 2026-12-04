# INFINITE REALM — GM AI Relay (prototype)

This is a small Node.js relay for a **single GM-hosted local model and one instance**. It forwards plain-text chat requests to an Ollama or LM Studio OpenAI-compatible endpoint bound to loopback.

## Status and security boundary

- Prototype transport layer only. Supabase Auth identity validation and RLS-backed instance authorization are implemented, but the relay is **not yet integrated with the room UI, AI combat context, or the authoritative command executor**.
- One bearer token is shared by clients of this relay. Anyone holding it can use the configured model until the GM rotates it. Do not treat it as per-player identity or a production membership system.
- The relay binds to `127.0.0.1`, accepts one configured instance UUID, and forwards only to a fixed loopback model endpoint. It does not accept arbitrary model URLs or arbitrary paths. It verifies the supplied Supabase access JWT through the project's Auth `/auth/v1/user` endpoint. It then uses the same user JWT and publishable key to query the configured instance under existing RLS: the GM must match `instances.gm_id` and the instance must be active, or the caller must have an approved `instance_members` row with `member_role='player'`.
- It never exposes the Ollama/LM Studio port, logs prompts, or stores credentials.
- It accepts non-streaming plain-text messages only. No tool calls or structured action execution.
- Keep the relay token private. Use HTTPS through a controlled tunnel for remote players. Do not expose the relay with a raw port-forward.
- The next production steps are per-player revocable relay sessions, room UI integration, and connection to the existing server-authoritative AI command executor.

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
- `IR_RELAY_ACCESS_TOKEN`: generated random token, at least 32 characters. Clients send it in `X-IR-Relay-Token`.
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
- `X-IR-Relay-Token: <IR_RELAY_ACCESS_TOKEN>` (shared relay gate)
- `Authorization: Bearer <Supabase user access JWT>` (verified against Supabase Auth for every request)
- `Content-Type: application/json`
- Browser requests must originate from one of `IR_ALLOWED_ORIGINS`.

Body:
```json
{
  "instance_id": "the-configured-instance-uuid",
  "messages": [
    {"role":"system","content":"You are the GM narrator."},
    {"role":"user","content":"Describe the chamber."}
  ],
  "stream": false
}
```

The relay overrides the model identifier and always sets `stream:false`. Limits: 64 KiB request body, 20 messages, 48,000 total message characters, 1 MiB model response, 20 requests/minute per source IP, and 2 concurrent model requests by default. Tune rate/concurrency/timeout with the environment variables in `.env.example`.

## Tunnel guidance

A tunnel should target **only** `http://127.0.0.1:8787`. Never tunnel ports 11434 or 1234. Configure HTTPS and an access policy at the tunnel provider where possible. The bearer token is still required by this relay. Do not put the token in a public repository, URL query string, or client-side source file.

## Known limitations

- Shared bearer token; no per-player revocation except rotating the token.
- Supabase Auth user validation and RLS-backed active-instance authorization are implemented. GM access requires `instances.gm_id` to match the authenticated user and instance status `active`; player access requires an `approved` membership row.
- The shared relay token is still a shared second factor, not a per-player revocable credential. Rotate it to revoke all clients at once.
- No streaming, queue, reconnect, presence, or multi-instance support.
- The relay returns model text only; it does not execute game actions. It rechecks Supabase identity and membership for each request.
- CORS is not authentication. Both the shared relay token and a valid Supabase user access JWT are required.
- This is a prototype, not production-ready shared GM infrastructure.
