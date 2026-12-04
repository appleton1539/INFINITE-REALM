# INFINITE REALM — GM AI Relay (prototype)

This is a small Node.js relay for a **single GM-hosted local model and one instance**. It forwards plain-text chat requests to an Ollama or LM Studio OpenAI-compatible endpoint bound to loopback.

## Status and security boundary

- Prototype transport layer only. It is **not yet integrated with the room UI, Supabase membership/GM authorization, AI combat context, or the authoritative command executor**.
- One bearer token is shared by clients of this relay. Anyone holding it can use the configured model until the GM rotates it. Do not treat it as per-player identity or a production membership system.
- The relay binds to `127.0.0.1`, accepts one configured instance UUID, and forwards only to a fixed loopback model endpoint. It does not accept arbitrary model URLs or arbitrary paths.
- It never exposes the Ollama/LM Studio port, logs prompts, or stores credentials.
- It accepts non-streaming plain-text messages only. No tool calls or structured action execution.
- Keep the relay token private. Use HTTPS through a controlled tunnel for remote players. Do not expose the relay with a raw port-forward.
- The next production step is Supabase JWT verification plus server-side GM/instance membership checks and per-player session tokens, followed by integration with the existing AI command executor.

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
- `IR_RELAY_ACCESS_TOKEN`: generated random token, at least 32 characters.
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
- `Authorization: Bearer <IR_RELAY_ACCESS_TOKEN>`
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
- No Supabase JWT validation, role checks, instance participant checks, or GM ownership checks yet.
- No streaming, queue, reconnect, presence, or multi-instance support.
- The relay returns model text only; it does not execute game actions.
- CORS is not authentication. The bearer token is the request credential.
- This is a prototype, not production-ready shared GM infrastructure.
