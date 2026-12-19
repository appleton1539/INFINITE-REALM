# INFINITE REALM — GM AI Relay (prototype)

This is a small Node.js relay for a **single GM-hosted local model and one instance**. It forwards player messages to an Ollama or LM Studio OpenAI-compatible endpoint bound to loopback and maintains one in-memory conversation shared by all authorized members of that instance.

## Status and security boundary

- Prototype transport layer. Supabase Auth identity validation, database-enforced per-user session authorization, shared in-memory conversation, room UI connection, live caller-authorized combat-context injection, strict JSON action proposals, explicit confirmation UI, and authoritative command-executor route are implemented.
- Every member has an individual revocable Relay session credential bound to their Supabase user and this instance. Each request also requires the caller's own Supabase access JWT; the database validates the token hash, expiry, revocation, active instance, and current GM/approved-player status on every request.
- The relay binds to `127.0.0.1`, accepts one configured instance UUID, and forwards only to a fixed loopback model endpoint. It does not accept arbitrary model URLs or arbitrary paths. It verifies the supplied Supabase access JWT through the project's Auth `/auth/v1/user` endpoint. It then calls the narrowly scoped `validate_ai_relay_session` RPC with the same user JWT and publishable key. The private database table stores only SHA-256 token hashes. A token is bound to one user and instance, expires after 1–168 hours, and can be individually revoked by the instance GM.
- It never exposes the Ollama/LM Studio port, logs prompts, or stores credentials.
- It accepts one plain-text player message per request and maintains up to 10 recent exchanges in memory. On every message it queries the current active encounter and calls `get_ai_combat_context` using the caller's JWT; player context is limited to their approved character and GM context prefers the NPC whose turn is active; if no NPC is available, narration context may use another participant but GM AI actions remain restricted to NPCs. Fresh context is injected into that request only and is not stored in chat history. User-provided system/assistant messages are rejected by design. Only the GM can reset shared conversation memory with `POST /v1/session/reset`. Model output is a strict JSON action plan. The Relay validates proposals against the latest context and returns them without executing. The room UI requires an explicit confirmation click; only then does the Relay call `execute_ai_combat_command` using the caller JWT.
- The GM issues a separate session token to each approved player in the room UI. The raw token is displayed only once; deliver it privately. Use HTTPS through a controlled tunnel for remote players. Do not expose the relay with a raw port-forward.
- The next major implementation step is automatic spell-effect target selection and dispatch after confirmed casts, plus GM session lifecycle controls.

## Database-first rules and AI scene adjudication

The relay's system prompt now enforces the project policy:

1. Explicit database/authoritative context rules and committed execution results take priority.
2. Only details absent from the supplied authoritative context may be adjudicated from established scene facts, scenario setting, character capabilities, and existing rule intent.
3. A scene ruling is limited to its stated event/scope and does not silently become a permanent global rule.
4. Conflicting or version-ambiguous database rules must be flagged for clarification, not arbitrarily selected.
5. The model cannot claim that an unsupported server-side effect was automatically applied or write game values itself.

**Current integration boundary:** the relay injects the caller-authorized combat context returned by `get_ai_combat_context` (encounter, actor, participants, known skills and related combat data). This is not yet a general-purpose retrieval interface for every global rule/scenario document in the database. The prompt therefore treats only supplied authoritative context as verified database facts; it must not claim it searched tables or documents it was not given. Durable scene-ruling records and a broader scoped rule-retrieval RPC remain future work. The strict action-plan JSON schema is unchanged.

## Requirements

- Node.js 20 or newer.
- Ollama or LM Studio running on the GM computer with its OpenAI-compatible API enabled.
- A secure HTTPS tunnel or private network route if remote players need access.

## Configure

Copy `.env.example` values into your shell environment (the relay intentionally has no dotenv dependency). Set:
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

The relay constructs its own fixed system prompt and requests JSON mode (`response_format: {type:"json_object"}`). It validates the returned action plan and returns narration plus pending actions; it does not execute actions at this stage. Limits: 64 KiB request body, 8,000 characters per player message, 1 MiB model response, 20 requests/minute per authenticated user, and one model generation at a time to preserve shared conversation ordering. Conversation history is memory-only and resets when the relay restarts or the GM calls `POST /v1/session/reset`. The reset endpoint requires the authenticated instance GM.

`POST /v1/actions/execute`

This endpoint is called only after a user explicitly confirms a pending proposal in the room UI. It accepts the configured instance ID, a client-generated request UUID, encounter UUID, actor character UUID, and 1–5 actions. The Relay verifies the encounter belongs to its configured instance, then calls `execute_ai_combat_command` with the same user's Supabase JWT. The database enforces actor ownership/GM permission, active encounter, turn, AP/MP, skill, target and atomic/idempotent rules. A retry must reuse the same request UUID.

Example body:
```json
{
  "instance_id": "the-configured-instance-uuid",
  "request_id": "unique-request-uuid",
  "encounter_id": "active-encounter-uuid",
  "actor_character_id": "actor-character-uuid",
  "actions": [{ "type": "move", "x": 4, "y": 3 }]
}
```

The proposal endpoint supports only move, cast_spell and attack. A confirmed attack that hits automatically resolves direct-damage techniques or an equipped weapon through the database's existing damage pipeline. If multiple weapons are equipped, the action must select one by its context-provided inventory item ID. Unarmed attacks without a defined rule and non-damage techniques remain pending. Spell execution still records the cast and AP/MP cost but does not automatically apply spell effects.

## Tunnel guidance

A tunnel should target **only** `http://127.0.0.1:8787`. Never tunnel ports 11434 or 1234. Configure HTTPS and an access policy at the tunnel provider where possible. An individual session token and Supabase user access JWT are still required by this relay. Do not put the token in a public repository, URL query string, or client-side source file.

## Known limitations

- Supabase Auth user validation and RLS-backed active-instance authorization are implemented. GM access requires `instances.gm_id` to match the authenticated user and instance status `active`; player access requires an `approved` membership row.
- No streaming, durable conversation storage, queue, reconnect, presence, or multi-instance support. Model JSON repair/retry and automatic spell-effect resolution are not implemented; direct weapon/technique attack damage is implemented. If multiple active encounters are found, the Relay deliberately omits combat context instead of guessing which encounter the player means.
- The relay rechecks Supabase identity, session validity, and current membership for every request. Combat context is retrieved with the caller's JWT. The model can only propose supported actions; a user must explicitly confirm before the Relay calls the authoritative database executor.
- CORS is not authentication. Both an individual session token and a valid Supabase user access JWT are required.
- This is a prototype, not production-ready shared GM infrastructure.


## Automatic attack damage（2026-12-08）

The AI combat context includes equipped weapon snapshots. After an attack hits, the database automatically rolls the learned direct-damage technique or the selected/equipped weapon and applies the existing mitigation, shield, HP and death pipeline. Player-owned attacks are permitted through a transaction-local authorization flag set only by the private AI executor; direct damage RPC calls remain GM/admin-only. No default unarmed damage is assumed. Spell effects remain a separate next stage.


## Post-execution narration

After a confirmed action batch is committed, the Relay asks the local model for narration-only JSON based on the authoritative result. It cannot propose a second action during this call. The room UI displays the narration together with the structured execution record. If the narration call fails, the already-committed action remains successful and its result is still returned.

The current database has 95 spell effect specs and zero that satisfy the automatic-execution approval gate. Spell casts therefore still record the cast and deduct AP/MP without automatically applying effects. This is intentional fail-closed behavior until each spell has a complete, reviewed runtime specification.


## Pre-start AI key and script preflight (2026-12-18)

A GM can now verify the actual cloud model API key and the complete selected script before starting a private single-player developer-test instance.

- The GM may issue a Relay session to themselves while a `test_mode=true` instance is still `recruiting`. This pre-start exception does not permit player Relay sessions before the instance becomes active.
- `POST /v1/story/preview` loads the latest eligible script version and its separate `scenario_gm_secrets.gm_context` through the service-role-only `get_ai_story_preview_context` RPC. It does not create a story Runtime or change instance status.
- The Relay sends the complete script context to the selected model as a preflight task. The model must return the exact script title, version label and public scene keys. The browser receives only those metadata fields and a pass/fail result; GM-only context is never returned to the browser.
- For a cloud model, the browser sends the API key in the `X-IR-Model-API-Key` HTTPS request header. The Relay uses it for that model request only; it is not written to the database, Relay history or response. The key remains in browser memory and is cleared when the page is refreshed or the room AI setting is disabled.
- Cloud model routing is limited to HTTPS OpenAI-compatible endpoints on an explicit host/path allowlist: OpenAI, OpenRouter, DeepSeek, Groq, Together, Fireworks, Mistral, Perplexity and xAI. Arbitrary custom URLs are rejected to prevent the Relay becoming an SSRF proxy. Anthropic-native, Gemini-native and custom protocols are not supported by the shared Relay yet.
- Ollama and LM Studio selections use the model configured on the GM Relay host; the browser's local model URL is not forwarded to the server.
- The same selected provider and API key are attached to subsequent story chat requests. Action execution remains server-authoritative and requires explicit player/GM confirmation.

The preflight is a model-connectivity and context-delivery check, not a guarantee that a model will never hallucinate or reveal secrets. The Relay prompt and response schema intentionally prevent the preflight response from containing hidden story material.

## Single-player developer story runtime (2026-12-18)

The relay can now load a pinned published script version, GM-only story context, current scene state, and recent story events for a single-player developer-test instance. It persists each user/AI exchange in Postgres rather than relying only on the relay process memory.

**Required server configuration for this feature:**
- `IR_SUPABASE_SECRET_KEY`: Supabase secret/service-role key stored only in the GM relay host environment. Never place it in GitHub Pages, browser JavaScript, public issue comments, or a committed `.env` file. The relay uses it only for narrow story RPCs; player identity is still verified using the caller's access JWT and per-user Relay token. Opaque `sb_secret_...` keys are sent only in the `apikey` header (they are not JWTs); legacy `service_role` JWT keys are sent in both `apikey` and `Authorization`.
- `IR_RELAY_REQUIRE_STORY_CONTEXT=true`: fail closed if a test instance's story runtime is not loaded. Do not set this to false for an actual developer test run.

The database migrations add `instances.test_mode`. Set it to true while the instance is still a draft and set `max_players=1`; the database prevents changing test mode after leaving draft. Calling `/v1/story/initialize` repeatedly is non-destructive: it returns the already pinned version and current scene instead of resetting story progress. Ordinary production instances must use a published `scripts` version. A private `test_mode=true` developer instance may pin a draft, review, or published version without publishing it. In either case, story runtime initialization requires exactly one approved player.

GM-only Relay endpoints (all require the GM's Supabase JWT and individual Relay session token):
- `POST /v1/story/secrets` with `version_id` and `gm_context`: the script author or admin stores GM-only material while the entry version is still draft/review. Published versions are immutable.
- `POST /v1/story/initialize` with optional `{"gm_context":{...}}`: pins the latest published version, copies its private GM context into the instance runtime, and initializes scene S0.
- `POST /v1/story/state` with `current_scene_key`, `story_state`, `gm_context`, and `expected_revision`: saves state using optimistic concurrency.
- `POST /v1/story/finish` with `outcome` (`success`, `partial_success`, `failure`, `abandoned`) and optional `summary`: records the test result and ends the instance without issuing rewards.

Player chat is persisted as one idempotent exchange per request UUID. The story context RPC returns the pinned scenario version and GM-only context only to the trusted server credential; the client-facing roles have no direct table or RPC grants. The standard settlement path is blocked by a database trigger for test-mode instances, and all currency transactions carrying a test instance_id are blocked as a second guard.

The story JSON contract is:
- `entry_versions.content_md`: player-visible scenario text only.
- `entry_versions.structured_data.player_visible`: player-facing scene and interaction data.
- `scenario_gm_secrets.gm_context`: hidden truth, clue prerequisites, NPC private knowledge and conditional reveal rules. Never put these in a published `entry_versions` row; published versions are visible to ordinary users.
- `instance_story_runtime.gm_context`: runtime-only GM facts/overrides; never put player-visible transcript here.
- `instance_story_runtime.story_state`: current scene, discovered clue flags, objective flags, NPC state and branch state.

The AI model receives both public and GM-only material as trusted GM context, but the system prompt explicitly prohibits revealing hidden data until the saved story state or current player action authorizes disclosure. This is an AI-level secrecy guard, not a cryptographic guarantee against a compromised relay/model; do not store unrelated personal secrets in scenario context.

Developer test access note (2026-12-18):
- The solo scenario's player picker is hidden unless the player's normal account is explicitly allowlisted in `developer_test_instance_access`.
- The instance GM or an administrator grants/revokes access from the website's instance management panel.
- After character selection the membership is pending and must be approved before the instance is started.

## GM story runtime controls in the website (2026-12-18)

For a private single-player test instance:

1. While the instance is still recruiting, enter the model Provider, Base URL, model ID and API Key in the room's AI settings.
2. Set the GM Relay HTTPS URL. Issue a Relay session credential to **GM self** from the session manager; recruiting-stage test instances now permit this GM-only pre-start session.
3. Click **Preflight: test AI key and read script**. The Relay reads the current eligible script version and GM-only context server-side, then checks whether the selected model can return the exact script title, version label and scene keys. A successful preflight does not start the instance or create Runtime state.
4. Approve exactly one player membership and click **Preflight AI and start test instance** in GM management. The start action first runs the same authenticated Relay/model/script preflight. If it fails, the instance remains recruiting and no Runtime is created.
5. After preflight passes, the website activates the instance and automatically calls **Initialize story runtime** to pin the eligible script version and create scene S0. The lobby reports whether both steps succeeded. If the Relay disconnects after activation, the instance remains active and the GM can use **Initialize / inspect story runtime** to retry; initialization is non-destructive and does not reset an existing Runtime.
6. Use **Load current state** before editing. The GM-only state editor can save the current scene and JSON story flags with optimistic revision checking. The browser never receives the private GM context; the Relay reads it server-side and preserves it when saving player-facing state.
7. Use **Finish test instance** to record success, partial success, failure, or abandonment. The database records zero rewards and completes the instance.

The browser state editor is a GM-controlled testing tool. The AI now also supports a separate **proposal → GM review → database apply** path:

- The model may return `story_update` with an existing `scene_key`, known clue keys (only value `true`), existing objective keys with `active` / `completed` / `failed` status, and `npc_updates`.
- Each NPC update must reference a key in the private scenario GM NPC registry and may propose `status`, `relationship`, `location`, `memory_note`, plus an optional autonomous `action` and required `action_note`. Supported actions are wait/move/investigate/assist/speak/interact/withdraw; each NPC has a private allowlist. A proposal may update at most five NPCs; each NPC memory keeps the latest 20 approved notes.
- The Relay and Postgres independently validate NPC keys, enum values, action allowlists and locations. NPC movement requires `action=move`, an existing current scene and a destination in the private one-hop adjacency map. A trapped NPC cannot move; rescue must be approved first. Player scene changes never automatically move NPCs. Non-movement actions cannot change location.
- Runtime initialization seeds the scenario's NPC state defaults (for example, 林澈 begins trapped and wary in S2; 穹燈 is represented as an off-screen station system; recording-only characters remain unknown/unavailable rather than being presumed dead or alive).
- The Relay writes a pending proposal to `instance_story_proposals`; it does not change `instance_story_runtime`. The player-facing chat exchange and returned action plan deliberately strip `story_update`.
- GM-only `POST /v1/story/proposals` supports `{ "action": "list" }`, or `approve` / `reject` with `proposal_id`, `expected_revision`, and optional `note`.
- Approval revalidates the proposal in Postgres and atomically applies the allowed scene/clue/objective/NPC changes with a revision increment. Approved NPC actions are stored as `last_action`; NPC memory is appended only on approval and capped at the latest 20 entries. A stale proposal is marked stale and does not change state. Rejection does not change state.
- The GM must still verify that clue prerequisites were actually met before approving. The proposal workflow is not a substitute for checking the scene evidence or the scenario's hidden prerequisite rules.

Chat is blocked by the Relay when `IR_RELAY_REQUIRE_STORY_CONTEXT=true` and story runtime is unavailable.


## Distributed AI Worker dispatch (PR #20)

The Relay can hand the main AI GM narration request to the per-instance Worker queue:

- Set `IR_AI_WORKER_MODE=required` on the trusted Relay host and provide its server-only `IR_SUPABASE_SECRET_KEY`.
- Set `IR_AI_WORKER_WAIT_MS` to a value below `IR_RELAY_TIMEOUT_MS` (default 80 seconds vs 90 seconds).
- The Relay authenticates the caller first, derives `created_by` from that verified identity, and enqueues a `primary_narrator` job. The browser cannot choose the creator, job role, or context scope.
- Approved players receive only `player_safe` context. The exact instance GM may receive `gm_private` context only when the GM-only story context was successfully loaded; a Worker still needs an explicit per-instance grant with GM-private access.
- A Worker must be online, have a current heartbeat, and hold the exact role/context grant before it can claim the job. The Relay polls the result reader and validates the returned action plan using the same server-side schema and combat-context checks as the direct-model path.
- Worker output remains a draft. This dispatch does not execute actions or approve story changes; the existing explicit confirmation and database executor remain authoritative.
- If no eligible Worker completes the job before the wait limit, the Relay returns HTTP 503 with the job ID/status and a `paused_no_quota_fallback` marker. It does not silently use the Relay host model or another participant's quota. The Relay records a private `relay_dispatch_paused` event, which is surfaced in the exact instance GM's Worker authorization panel. The queued job can be claimed later if an authorized Worker comes online; clients retry with the same `request_id` to reuse the idempotent job.
- Worker provider credentials remain in that Worker machine's local ignored `ai-worker/.env`; they are not copied into the queue payload, Supabase, or Relay logs.

- For exact-GM requests, the Relay can additionally dispatch `reviewer` and `story_analyst` jobs in parallel when the service-role-only availability check finds live Workers with the corresponding role and GM-private grant. The reviewer returns rule/schema concerns; the analyst returns continuity observations and unresolved questions. Both are schema-checked and surfaced only to the GM; neither can execute or approve game state.
- Either specialist's absence, timeout, or malformed output is non-blocking. The main narrator remains authoritative; optional review never silently falls back to another provider.

This mode is opt-in and defaults to `disabled` to preserve the existing direct Relay provider path. The Edge Function still needs deployment before external Workers can connect. This feature has unit-level dispatch tests; it is not yet a live multi-device Worker E2E test. CI runs the dispatch tests whenever the Relay or Worker source changes.
