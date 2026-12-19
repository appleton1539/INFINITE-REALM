# INFINITE REALM AI Worker

This is a local outbound-polling Worker client. The matching Edge Function source is in `supabase/functions/ai-worker/index.ts`, but it has **not been deployed** to the Supabase project yet. Until deployment and end-to-end checks, this client cannot connect to live game jobs.

## Requirements

- Windows 10/11, macOS or Linux
- Node.js 20+
- Ollama, LM Studio, or an OpenAI-compatible provider

## Pairing

1. Copy `.env.example` to `.env`.
2. In the website, an approved player or the instance GM must create a Worker pairing code for the intended instance. The code is single-use and expires in 2–15 minutes.
3. Paste that code into `IR_PAIRING_CODE` in `ai-worker/.env`.
4. Set the Worker display name, provider, model, local provider URL, and declared roles.
5. Run:

```powershell
node ai-worker/pair.mjs
```

On success, the script stores the Worker ID and one-time-issued credential in `ai-worker/.env`, clears the pairing code, and does not print the full credential. The Worker credential is never stored in the browser or Supabase in plaintext.

## Provider configuration

For Ollama:

- `IR_PROVIDER=ollama`
- `IR_PROVIDER_KIND=ollama`
- `IR_PROVIDER_BASE_URL=http://127.0.0.1:11434`
- `IR_PROVIDER_MODEL` must match a model from `ollama list`.

For LM Studio:

- `IR_PROVIDER=openai-compatible`
- `IR_PROVIDER_KIND=lmstudio`
- `IR_PROVIDER_BASE_URL=http://127.0.0.1:1234` (use the local server URL shown by LM Studio)
- `IR_PROVIDER_MODEL` must match the served model identifier.

For a cloud OpenAI-compatible provider:

- `IR_PROVIDER=openai-compatible`
- `IR_PROVIDER_KIND=openai_compatible`
- Use the provider's HTTPS API base URL and model identifier.
- Put its API key in `IR_PROVIDER_API_KEY` on this machine only. The key is sent only to that provider, never to the coordinator.

## Run

```powershell
node --check ai-worker/pair.mjs
node --check ai-worker/worker.mjs
node ai-worker/worker.mjs
```

The Worker makes outbound HTTPS requests. It does not open inbound ports and does not expose localhost to other players.

## Security and current limitations

- Pairing code is one-use, instance-scoped and short-lived.
- The instance GM must separately grant this Worker its allowed roles. GM-private context requires a separate explicit GM permission.
- Provider API keys stay on the local Worker host.
- Worker credentials are revocable; logs omit prompts, model output and credential values.
- The coordinator validates the Worker credential, stored grants, lease token, expiry and idempotency. Outputs remain untrusted pending drafts and do not directly execute game actions.
- The Edge Function source and SQL gateway RPCs exist in the development branch / Supabase database, but the Edge Function is not deployed. Do not attempt a live game connection yet.


## Serving Relay AI GM requests

The trusted GM Relay can dispatch the main narration task to this Worker when its host is configured with `IR_AI_WORKER_MODE=required`. The Worker does not need a public inbound port; it heartbeats and claims jobs over outbound HTTPS.

- Configure this machine's provider in its local ignored `ai-worker/.env`. For Ollama, set `IR_PROVIDER=ollama`, `IR_PROVIDER_BASE_URL=http://127.0.0.1:11434`, and `IR_PROVIDER_MODEL`. For a cloud OpenAI-compatible provider, set `IR_PROVIDER=openai-compatible`, its approved provider base URL/model, and `IR_PROVIDER_API_KEY` locally.
- The instance GM must grant this Worker the `primary_narrator` role. GM-private story context additionally requires the separate GM-private permission and is only issued for exact-GM requests.
- The Worker submits output as a draft. The Relay validates it against the current game context; the Worker cannot execute game actions or approve story changes.
- A Worker that is offline, has a stale heartbeat, lacks the role grant, or lacks GM-private permission cannot claim the corresponding job.
