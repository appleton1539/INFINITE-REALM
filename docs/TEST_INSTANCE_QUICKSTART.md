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
2. Open the existing recruiting instance in the main lobby.
3. In the instance's browser-direct AI panel, select Ollama, confirm Base URL and model ID, then click enable.
4. Run the GM story/script preflight. The GM browser calls Ollama directly; Supabase returns the GM-only script context only to the authenticated GM.
5. Start the instance only through the explicit GM start action after preflight succeeds.
6. Confirm S0 Runtime is ready. During play, each participant configures their own browser AI and calls it directly.
7. Verify the response is stored in the shared instance story history. Other authorized participants read the same public exchange from Supabase.

## Current migration status

The lobby and active-play pages now use browser-direct provider calls and Supabase RPCs; Relay URL/token controls, session issuance/revocation UI, local Relay servers, and outbound Worker runtime source have been removed from this branch. Explicitly authorized accounts can now discover the private test instance through a narrow RLS policy without receiving direct read access to the access-control table. The Supabase migration files for browser-direct chat persistence and authenticated GM story operations are committed but have not been applied to the live project. Legacy Relay/Worker database migrations remain as historical migration records and have not been dropped from the live database. This branch has not been merged or deployed to GitHub Pages. Browser-to-Ollama CORS and multi-user end-to-end behavior still require live testing. The current test instance is single-player and its only approved membership is currently the GM account; an additional authorized player can now see the instance, but cannot claim the occupied player seat until that membership is released or the test-instance capacity model is deliberately changed.

## Safety rules

- Never put Supabase secret/service-role keys in the browser.
- Never let an AI response directly write arbitrary database values or SQL.
- All state changes must pass existing authoritative RPC validation and required confirmation.
- The test instance must remain recruiting until the GM explicitly starts it.
- No production Pages deployment, branch merge, database cleanup, or secret changes are included in this runbook.
