# Developer test instance — browser-direct AI quickstart

This runbook replaces the old GM Relay setup. The intended first test uses the GM's browser to call the GM's own Ollama instance directly. No Git installation, repository clone, Node server, Relay token, Relay tunnel, or Supabase secret key is required for this browser-direct path.

## Existing test instance

- Instance: `13b2168c-fd3f-45d8-9508-c75255b14a24`
- Title: `灰燼下的第七號觀測站｜開發者單人測試`
- Last inspected state (2026-12-19): `recruiting`, test mode, one approved player, no pending players.
- Scenario version: `v0.7-dev` draft, with scene keys S0–S5.
- Runtime rows: 0 before start (expected).
- Do not create a replacement instance or manually insert Runtime rows.

## Local model already installed

The user's Ollama model is:
`hf.co/gguf/Qwen3.5-2B-GGUF:Q4_K_M`

Ollama should be running on the same computer as the browser. Confirm locally with:

```powershell
ollama list
Invoke-RestMethod http://127.0.0.1:11434/api/tags
```

No Relay process should be started.

## Browser-direct connection requirements

The play page will call the local OpenAI-compatible endpoint:
`http://127.0.0.1:11434/v1/chat/completions`

The browser origin must be permitted by Ollama's CORS configuration. The connection must be tested from the actual website origin because browser CORS and secure-context/private-network restrictions can differ from PowerShell requests. Do not expose port 11434 to the public internet and do not create a public tunnel.

The AI settings should be entered in the browser:
- Provider: Ollama (local)
- Base URL: `http://127.0.0.1:11434/v1`
- Model: `hf.co/gguf/Qwen3.5-2B-GGUF:Q4_K_M`
- API key: blank for local Ollama

Cloud providers may be offered only when they support direct browser CORS. A cloud API key belongs to the participant who entered it, remains in that browser's memory, and is never written to Supabase or shared with other players. Do not paste keys into chat, source code, or screenshots.

## Intended website sequence

1. Sign in as the GM of the existing developer test instance.
2. Open the existing recruiting instance preview.
3. Select the local Ollama provider and verify its connection from the browser.
4. Run the GM story/script preflight using the GM's authenticated Supabase session and existing GM-only database permissions.
5. Start the instance only through the explicit GM start action after preflight succeeds.
6. Confirm S0 Runtime is ready and send a simple observation action.
7. Verify the response is stored in the shared instance story history and that another participant sees the same result.

## Current migration status

This document describes the selected target architecture, not a claim that the front-end migration is already complete. The current `play.html` still contains Relay URL/token and Worker UI/code on the source branch until the migration commits replace them. Do not attempt the old Relay setup while the browser-direct implementation is being completed.

## Safety rules

- Never put Supabase secret/service-role keys in the browser.
- Never let an AI response directly write arbitrary database values or SQL.
- All state changes must pass existing authoritative RPC validation and required confirmation.
- The test instance must remain recruiting until the GM explicitly starts it.
- No production Pages deployment, branch merge, database cleanup, or secret changes are included in this runbook.
