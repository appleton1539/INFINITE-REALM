# INFINITE REALM AI Worker (scaffold)

This is a local outbound-polling worker client for the planned distributed AI architecture. It is **not usable with the game yet**: the coordinator pairing, registry, heartbeat, lease, and result endpoints are specified in `docs/AI_WORKER_ARCHITECTURE.md` but are not deployed.

## Requirements

- Windows 10/11, macOS, or Linux
- Node.js 20+
- A local provider (Ollama or LM Studio) or an OpenAI-compatible HTTPS endpoint
- A worker id and scoped worker token issued by the future coordinator

## Configuration

Copy `.env.example` to `.env` and fill in the coordinator-issued worker id/token. Do not reuse the local smoke-test Relay token. Do not commit `.env`.

For Ollama:
- `IR_PROVIDER=ollama`
- `IR_PROVIDER_BASE_URL=http://127.0.0.1:11434`
- `IR_PROVIDER_MODEL` must match a model from `ollama list`.

For LM Studio:
- `IR_PROVIDER=openai-compatible`
- `IR_PROVIDER_BASE_URL=http://127.0.0.1:1234` (use the actual local server URL shown by LM Studio)
- `IR_PROVIDER_MODEL` must match the model identifier served by LM Studio.

For a cloud OpenAI-compatible provider:
- Use its HTTPS API base URL and model identifier.
- Put the API key in `IR_PROVIDER_API_KEY` on this machine only.
- The API key is sent only to the configured provider endpoint; it is never sent to the INFINITE REALM coordinator.

## Run

From the repository root:

```powershell
Copy-Item ai-worker/.env.example ai-worker/.env
# Edit ai-worker/.env with the issued worker credentials and provider settings.
node --check ai-worker/worker.mjs
node ai-worker/worker.mjs
```

The worker makes outbound requests to the coordinator and provider. It does not open an inbound port and does not make a local Ollama/LM Studio server directly reachable by other players.

## Security and limitations

- The worker token must be scoped to this worker, its owner, explicitly approved instances, allowed roles, and an expiry/revocation state enforced by the coordinator.
- The coordinator must not issue GM-private context unless the GM explicitly authorized this worker for that scope.
- Provider URL and model are local configuration; job payloads cannot override them.
- Logs intentionally omit prompts, generated content, API keys, and bearer tokens.
- The coordinator must enforce lease ownership, heartbeat expiry, idempotent completion, revocation, and output validation.
- The client currently assumes the proposed HTTP contract in `docs/AI_WORKER_ARCHITECTURE.md`. Until server endpoints exist, heartbeat/claim requests will fail and no game task can run.
- This scaffold does not call Supabase directly and has no service-role credential.
