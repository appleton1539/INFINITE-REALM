# Browser-direct AI Architecture

> Status: selected architecture for INFINITE REALM.
> Branch: `feat/browser-direct-ai`.
> This document supersedes the former central GM Relay / cloud AI coordinator design. It does not authorize production deployment or changes to live Supabase data.

## 1. Selected operating model

Every participant's browser connects directly to the AI resource that participant chooses:

- **Local model:** browser → that participant's own Ollama / LM Studio OpenAI-compatible endpoint.
- **Cloud model:** browser → that participant's chosen provider API using that participant's own API key.
- **No AI configured:** the participant can still play; the room may receive AI work from another participant who explicitly volunteers an AI resource.

There is no mandatory central GM Relay, no always-on host computer, and no requirement for a participant to download this repository or run Node.js just to use their local model.

All participants share one authoritative Supabase instance database. The website coordinates turn/task ownership, context permissions, AI requests, proposal review, and state updates. Supabase remains authoritative for character sheets, stats, dice, inventory, combat, maps, exploration, elapsed time, story Runtime, permissions, and instance lifecycle.

## 2. Runtime flow

1. A player submits an action in the play page.
2. The website records the action in the shared instance event stream and creates/claims an AI task using authenticated, instance-scoped database operations.
3. The browser(s) that have explicitly enabled an eligible AI resource receive a task notification. Each task identifies the permitted role and context scope; it does not contain another participant's API key or local endpoint credential.
4. The resource owner's browser assembles only the context it is authorized to read, calls its own local endpoint or provider directly, and returns a structured draft.
5. The website/database validates the draft against current authoritative state and scenario rules. Invalid, unsupported, or stale proposals are rejected.
6. Accepted narrative is appended to the shared story. State-changing actions remain proposals until approved and are applied only through existing authoritative RPCs / database functions.
7. Other participants receive the shared result through Supabase Realtime or normal refresh.

A task can be assigned to a GM-provided AI for GM-only work, or to a player-contributed AI for explicitly permitted public/player-safe work. GM-private context is never sent to an ordinary player AI. A participant's browser may not claim a task or scope it was not granted.

## 3. Resource ownership, consent, and privacy

- Every local endpoint and cloud API key belongs to the participant who configured it.
- Local endpoints and API keys remain in that owner's browser session memory by default. Do not store secrets in Git, public tables, localStorage, or shared room state.
- The owner explicitly enables their resource for a specific instance and chooses whether it may handle public narration, rules review, or other allowed roles.
- The room can see safe metadata only: owner display name, provider/model label, roles volunteered, ready/busy/offline state, and recent task result status. Never show API keys, authorization headers, private endpoint credentials, or full prompts.
- A resource owner may pause or revoke their resource at any time. No task may silently use another participant's quota.
- A task assigned to an offline or revoked browser is returned to the queue or marked unavailable; it must not silently fall back to another owner's paid key.
- Local AI is browser-local: other players cannot call another player's localhost. Shared use is achieved by assigning a task to that owner's browser through the shared task queue, not by exposing port 11434 to the internet.

## 4. Provider connections

### Local Ollama / LM Studio

- Default Ollama OpenAI-compatible base URL: `http://127.0.0.1:11434/v1`.
- The user selects the exact installed model ID shown by their local model service.
- Browser calls `/chat/completions` directly.
- The local server must permit the website's origin through its CORS/origin configuration.
- Do not expose the local model port publicly or create a tunnel for ordinary use.
- Local browser connection must be tested from the actual deployed HTTPS origin; browser mixed-content, private-network, CORS, and provider compatibility restrictions must be handled explicitly.

### Cloud API providers

- The owner enters their own API key into the browser's AI settings.
- The key is held in memory for the current page session and sent only to the selected provider over HTTPS.
- Do not persist the key to Supabase or expose it to other room members.
- Direct browser calls are supported only for providers whose APIs permit browser CORS requests. If a provider blocks browser requests, mark it unsupported for direct mode; do not silently reintroduce a central relay.
- Explain that a key used in a browser is visible to that browser's owner and browser developer tools. Users should use restricted keys with low quotas where possible.

## 5. Context and game authority

The browser obtains context through the signed-in user's Supabase session and existing scoped RPCs / RLS. Never place a Supabase secret/service-role key in the browser.

Context is separated into:
- **Player/public context:** caller's permitted character data, public story history, visible map, current time/combat state, public scenario instructions.
- **GM context:** exact GM-only scenario/runtime secrets and GM controls, available only to the exact instance GM through existing GM-only RPCs.
- **Specialist context:** only the minimal public or GM-private subset that the resource owner has explicitly been authorized to receive.

AI responses are untrusted drafts. The AI cannot authoritatively set stats, dice, DCs, items, skills, damage, statuses, map cells, discoveries, travel time, NPC facts, combat turns, rewards, or instance status. The website validates proposals against current database state and explicit scenario rules. Unknown rules or missing context must produce a clarification / insufficient-context result, not invented mechanics.

All state changes use existing authoritative RPCs or narrowly scoped new RPCs with authenticated identity, exact instance membership/GM checks, input validation, and idempotency. Do not trust client-supplied user IDs, roles, character sheets, or state snapshots.

## 6. Shared AI task coordination

The shared task queue is metadata and work routing, not a credential vault. Each task contains:
- instance ID and unique request ID;
- requested role and allowed context scope;
- task payload reference / minimum public input;
- eligible volunteer resource owner or capability;
- lease, expiry, retry count, and status;
- provider/model metadata and safe usage metadata after completion.

A browser must claim only tasks assigned to its authenticated owner and granted instance. Claim/complete/release operations are authenticated and idempotent. Task completion stores a structured draft, not a direct game-state mutation. Realtime broadcasts contain task status and safe output only.

For the first playable test, keep coordination simple: one configured AI resource (GM's browser) handles narration. Multi-player volunteer scheduling and parallel review can be enabled after the basic direct call works end-to-end.

## 7. Security and acceptance checklist

- [x] No Relay URL, Relay session token, Node server, or public tunnel is required by the normal play flow.
- [ ] Local model requests originate from the browser belonging to the resource owner.
- [ ] Cloud API keys are held only in owner browser memory and never stored in shared database records.
- [ ] Only providers that support direct browser CORS are offered in direct API mode.
- [ ] Supabase publishable key + signed-in user's JWT are used in the browser; secret/service-role keys are never exposed.
- [ ] RLS and RPC checks enforce instance membership, GM identity, task ownership, and context scope.
- [ ] Player AI cannot read GM-private scenario data.
- [ ] A resource is used only with explicit owner consent; no silent quota sharing.
- [ ] Revocation stops new tasks and invalidates or expires active leases.
- [ ] AI output is parsed, bounded, escaped, checked against authoritative data, and never directly executes arbitrary SQL or browser code.
- [ ] Game-state writes use existing authoritative RPCs and confirmation rules.
- [ ] Request IDs prevent duplicate task completion or duplicate state application.
- [ ] Test instance remains recruiting until the GM explicitly starts it.
- [ ] Browser tests cover Ollama, a CORS-compatible cloud provider, provider failure, offline owner, revoked resource, unauthorized context, and malformed output.

## 8. Migration plan

1. [x] Replace Relay URL/token controls in `play.html` and `index.html` with browser-local provider settings and direct provider adapters.
2. [x] Remove Worker pairing/heartbeat controls and the obsolete outbound Worker runtime from the normal play path.
3. Implement a minimal instance-scoped AI task queue using authenticated Supabase operations. Start with one GM-owned AI resource for the first test.
4. Reuse existing story/action proposal validation and authoritative RPCs; do not rewrite combat, map, time, or story Runtime.
5. [x] Remove obsolete Relay and outbound Worker runtime code, local setup scripts, secrets examples, Edge Functions, and Relay-specific workflows/docs.
6. Keep historical Supabase migrations as immutable migration history. Do not delete or rewrite already-applied migrations or drop live tables/functions as part of code cleanup. Add a reviewed deprecation migration only if the live database objects are later proven unused.
7. Run static, unit, permission, and browser end-to-end checks on this isolated branch. Do not merge, deploy Pages, or change live secrets without explicit approval.

## 9. First test scope

The immediate goal is a playable test instance, not the full multi-AI marketplace:
- One GM browser connects to its own Ollama model directly.
- The browser reads the existing test instance through the GM's authenticated Supabase session.
- The model returns a narration/action proposal.
- The website validates and records the result through existing database pathways.
- The existing test instance is not started automatically.
- Additional player-owned API keys and local models are added after this one-browser flow passes.

## 10. Migration progress (2026-12-19)

- [x] Isolated branch `feat/browser-direct-ai` created; production branch and GitHub Pages deployment remain untouched.
- [x] Replaced the active-play page's Relay URL/token form with browser-direct Ollama / LM Studio / OpenAI-compatible settings.
- [x] Added migration files for authenticated story exchange persistence and GM-only browser RPCs (preview context, Runtime start, state save, finish, and story proposal creation).
- [x] The main lobby (`index.html`) now uses browser-direct AI calls and authenticated Supabase RPCs for story preview, Runtime, chat, and proposal review.
- [x] Removed the obsolete Relay / outbound Worker source folders, Edge Functions, workflow, and setup documentation. Historical database migrations remain for auditability; no live database cleanup has been performed.
- [ ] Apply the new database migrations only after SQL review and explicit deployment approval; they have not been applied to the live Supabase project.
- [ ] Run authenticated browser tests for the GM and player views, local Ollama CORS, direct cloud provider CORS, shared story persistence, combat action RPCs, and private-context isolation.

Do not attempt to start a test instance from the public production site. This isolated branch is not merged or deployed; browser CORS and live Supabase end-to-end tests remain outstanding.
