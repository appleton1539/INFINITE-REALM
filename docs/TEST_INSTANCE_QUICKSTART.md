# Developer test instance — quickest run path

This runbook is intentionally limited to bringing the existing solo developer-test instance online. It does not deploy the site, change production data, or start the instance automatically.

## Current database preflight (checked 2026-12-19)

- Instance: `13b2168c-fd3f-45d8-9508-c75255b14a24`
- Title: `灰燼下的第七號觀測站｜開發者單人測試`
- Current status: `recruiting`
- Test mode: `true`
- Maximum players: `1`
- Approved player seats: `1`
- Pending player seats: `0`
- Story Runtime rows: `0` (expected before start)
- Eligible scenario version: `v0.7-dev` (`draft`, permitted for this private test instance)
- GM-only scenario secret row: present
- Public scene keys include `S0` through `S5`

The database-side prerequisites are therefore present. Do not create another test instance or manually insert a Runtime.

## Required GM-host environment

Run the Relay on the same Windows computer that runs Ollama. Keep the Supabase secret key only in the GM-host environment.

Required variables:

- `IR_RELAY_INSTANCE_ID=13b2168c-fd3f-45d8-9508-c75255b14a24`
- `IR_SUPABASE_URL=https://rblbxkupztphkehhzojr.supabase.co`
- `IR_SUPABASE_PUBLISHABLE_KEY`: the project's publishable key (or legacy anon key)
- `IR_SUPABASE_SECRET_KEY`: the project's server-side Supabase secret key; never paste it into the website, GitHub, or chat
- `IR_RELAY_REQUIRE_STORY_CONTEXT=true`
- `IR_MODEL_BASE_URL=http://127.0.0.1:11434/v1`
- `IR_MODEL_ID=hf.co/gguf/Qwen3.5-2B-GGUF:Q4_K_M`
- `IR_ALLOWED_ORIGINS`: exact browser origin(s) that will open the site

The local model identifier must exactly match the name returned by `ollama list`. If Ollama reports a different tag, use that exact tag for `IR_MODEL_ID`. The Relay intentionally does not load a `.env` file automatically; these variables must already exist in the PowerShell process environment (or be set in the shell before starting Node).

For local browser testing, add the actual local origin, for example `http://localhost:5500` or `http://127.0.0.1:5500`. For the GitHub Pages site, keep `https://appleton1539.github.io` and expose only the Relay's `127.0.0.1:8787` endpoint through a controlled HTTPS tunnel. Never expose Ollama port 11434.

## Start and verify services

In PowerShell:

```powershell
ollama list
Invoke-RestMethod http://127.0.0.1:11434/api/tags
node "$Project\gm-ai-relay\server.mjs"
```

Keep that terminal open. In a second PowerShell window, check the Relay:

```powershell
Invoke-RestMethod http://127.0.0.1:8787/health
```

Expected health response: `ok = true`, the exact test instance ID, and `ai_worker_mode = disabled` for the simplest single-model test.

If the Relay does not start, check the environment variable names and values locally. Do not send the Supabase secret key or any API key in screenshots or chat.

## Website sequence

1. Sign in as the exact GM account for this test instance.
2. Open the instance lobby and locate the existing test instance.
3. In **AI GM｜本副本專用**, select **Ollama 本地模型**. The Relay uses the local model configured in its environment; the browser's local Base URL/model fields do not override the Relay host configuration.
4. In **GM 共用模型｜Relay 連線**, enter the Relay HTTPS URL reachable by the browser and the GM's own individual 64-character Relay session token.
5. Click **開局前預檢：測試 AI 金鑰讀取劇本**. It must report that the exact title, version and scene keys were confirmed.
6. Only after the preflight passes, click **預檢 AI 並啟動測試副本**. This is the explicit start action; it changes the instance from recruiting to active.
7. Confirm that **S0 Runtime 已就緒** appears. Then open the active instance's play page and send a simple first message such as: `我先觀察外部對接口，確認周圍是否有其他人或異常聲響。`

## Failure interpretation

- `IR_RELAY_REQUIRE_STORY_CONTEXT=true requires...`: the server-only Supabase secret is missing from the Relay process environment.
- `Model URL must be HTTP loopback...`: use the exact Ollama URL above; do not point the Relay at a public host.
- `AI provider rejected...` or model not found: verify `IR_MODEL_ID` exactly matches `ollama list`.
- Browser CORS/network error: the browser origin is missing from `IR_ALLOWED_ORIGINS`, or the browser cannot reach the Relay HTTPS URL.
- `Relay session invalid` / 401: issue a fresh GM-view Relay credential in the lobby and paste it into the Relay credential field. The raw credential is shown only once.
- Preflight passes but Runtime initialization fails: do not manually change the instance status or insert Runtime rows. Retry **初始化／檢查劇情 Runtime** after checking Relay connectivity; initialization is non-destructive.

## Scope

This is a single-model path for the first playable test. Distributed Worker mode, room-level multi-key pooling, cloud orchestration, live AI status dashboards, and production deployment are deliberately out of scope until this test instance completes a full playthrough and settlement check.
