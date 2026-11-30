# Free-tier operation policy — INFINITE REALM

**Decision:** D — mixed graceful degradation. The platform must never automatically upgrade a plan, create a paid resource, or incur a charge on the owner's behalf.

## 1. Design principles

1. Keep the core tabletop loop usable for as long as the underlying free services are available: sign-in, character sheets, room membership, text actions, dice results, turn state, and essential map state.
2. Degrade optional/high-cost features before core play.
3. Do not promise unlimited availability, storage, traffic, AI inference, or backups.
4. Warn administrators before a known quota is exhausted whenever usage metrics are available.
5. Do not treat a browser-side counter as authoritative. Enforce permissions and hard limits in trusted database policies/functions or hosting configuration.
6. Do not store provider secrets, service-role keys, or user AI keys in the public repository or shared database.

## 2. Degradation levels

| Level | Trigger (initial operational target) | Platform behavior |
|---|---|---|
| Normal | Below 70% of a monitored monthly quota | All enabled features operate within configured limits. |
| Watch | 70% or higher | Notify administrators; show usage status; tighten upload and message rate limits if needed. |
| Restricted | 85% or higher, or sustained resource pressure | Disable optional AI calls, image generation, large uploads, nonessential analytics, and background indexing; compress/limit map assets. |
| Core-only | 95% or higher, or a provider warns of imminent limit | Stop new optional workloads; limit creation of new rooms; retain existing rooms and essential text/dice/state operations where the backend remains healthy. |
| Service pause | Hard quota reached, provider suspension, or risk of data integrity/security | Stop accepting new sessions and nonessential writes; show a clear maintenance notice. Never claim that writes succeeded when they did not. |

Percentages are operational thresholds, not guaranteed provider quota signals. Some free plans expose usage with delay or enforce hard limits without a warning period. If a metric is unavailable, use conservative static caps and administrator checks.

## 3. Feature priority

### P0 — preserve first
- Authentication and account access, while the identity provider is available.
- Existing character sheets and essential character data.
- Room membership and basic room state.
- Text actions/chat with rate limits.
- Dice rolls and authoritative results.
- Turn order and essential combat state.
- Essential map positions and active persistent effects.

### P1 — limit when under pressure
- Creating new rooms and instances.
- New image uploads; retain existing image references.
- Map asset uploads and large imported maps.
- Long-term chat history and event-log retention.
- Nonessential notifications and presence refresh frequency.

### P2 — disable first
- AI GM generation and AI NPC dialogue.
- Image generation and other external AI features.
- RAG ingestion, embeddings, and re-indexing.
- Nonessential analytics, previews, and background jobs.
- Automated content enrichment.

The P0 list is a product priority, not a guarantee that the free provider will continue serving requests after a hard quota or project pause.

## 4. Initial application safeguards

- Set configurable per-user and per-room message rate limits.
- Set explicit upload size/type limits and compress images before upload.
- Paginate and archive old chat/event history; avoid unbounded realtime broadcasts.
- Send only state deltas to subscribed clients rather than full map snapshots.
- Persist authoritative game state in Postgres; treat Realtime as a notification/synchronization channel, not the only copy of state.
- On reconnect, fetch a fresh authoritative snapshot and reconcile pending client actions.
- Use idempotency keys for game actions that may be retried.
- If a write fails, display failure and keep the action pending or allow retry; never show a false success.
- Keep a small admin usage/status panel, but do not rely on client-only usage calculations.

## 5. AI GM cost boundary

AI GM is optional and must not be required to complete a basic game session.

For the first free-only release:
- Ship deterministic rule resolution and manual GM controls first.
- Keep AI GM disabled unless a separately configured provider is available.
- If player-provided API keys are later supported, keep them per-user and do not write them to shared tables, logs, analytics, or the repository. Prefer short-lived in-memory use; explain that browser-based use cannot fully protect a key from the device owner or malicious extensions.
- Never silently switch to a paid model or platform-owned API key.

## 6. Backups and recovery

- Export database schema and data regularly to a location controlled by the project owner.
- Keep versioned migration files in Git.
- Test restore procedures on a separate environment before relying on them.
- Keep user-uploaded assets separately backed up when practical.
- Show the timestamp of the latest verified backup to administrators.
- Do not claim point-in-time recovery on a plan that does not provide it.

## 7. Release gates

Before opening the platform to more than a small test group:
1. Verify actual current provider quotas and hard-limit behavior.
2. Add automated tests for rate limits, upload limits, RLS, reconnect, duplicate action retries, and quota-mode transitions.
3. Test restricted/core-only/service-pause modes manually.
4. Confirm the platform never attempts plan upgrades or creates billable resources automatically.
5. Publish a clear maintenance and data-retention policy.

## 8. Scope and status

This document records the product decision and implementation requirements. It does not mean quota monitoring, degradation automation, backup automation, or AI key handling has already been implemented.


## 9. Hybrid AI GM operating model

**Decision:** C — hybrid mode. The platform supports human GM play by default, player-provided model credentials as an optional path, and compatible free/self-hosted models when available. The platform does not pay for unlimited inference and never silently falls back to a paid provider.

### Modes

1. **Human GM (baseline):** all core game functions remain usable without an AI provider.
2. **Bring your own API key (BYOK):** a player explicitly configures a supported provider and accepts that provider's billing and terms. The key belongs to that player and is not a platform credential.
3. **Free or self-hosted model:** optional provider adapters may connect to a model endpoint that the player can access at no cost or operates themselves. Availability, rate limits, privacy, and quality depend on that provider; do not promise permanent free access.

### Shared AI interface

Use a provider-neutral adapter contract so model vendors can be changed without changing game rules:
- provider/model identifier and capability metadata;
- request/response normalization;
- timeout, cancellation, retry and rate-limit handling;
- token/usage estimate when the provider exposes it;
- explicit error states and user-visible provider attribution;
- per-user opt-in and per-session AI enable/disable controls.

### Trust and game-state boundaries

- AI proposes narration, NPC dialogue, scene descriptions, and candidate actions; it does not directly commit authoritative HP, MP, inventory, position, dice outcomes, status effects, or turn state.
- The rules engine validates and executes every mechanical change.
- AI-generated tool/action requests must be schema-validated, permission-checked, and logged with provenance.
- Human GM can approve, reject, edit, or take over AI proposals.
- AI failure or quota exhaustion returns control to the human GM/manual flow without losing the current session state.

### API key security

- Never commit API keys to GitHub, expose platform provider secrets in frontend code, or place keys in shared game tables, chat logs, analytics, or exported character sheets.
- Do not claim that a key stored in browser local storage or browser memory is fully secure. A browser-based BYOK implementation is exposed to the user's device, browser extensions, and any successful XSS.
- Prefer direct-to-provider BYOK only as an explicitly documented convenience with clear risk disclosure, or a carefully designed server-side relay that does not persist keys and whose operator trust implications are clearly explained. A relay consumes platform compute/network quota and must have strict per-user limits.
- Never route a user to a paid model or charge a platform-owned key without explicit consent.
- Provide a way to clear a configured key and disable AI use.

### Initial release scope

- Release 1: human GM plus deterministic rules engine; AI GM integration remains optional and can be disabled globally.
- Later: provider adapter, user consent and key management, usage limits, model capability checks, and safe AI proposal workflow.
- Free/self-hosted model support is an extension point, not a launch dependency.

This decision defines the architecture and security requirements; it does not mean AI providers, key storage, a relay, or local-model integration have already been implemented.

## 10. BYOK API key lifecycle

**Decision:** A — session-memory only. The first implementation does not persist a player's API key. The player must enter it again after a page reload or a new session.

### Required behavior

- Keep the key only in runtime memory while the AI settings/session component is active.
- Never write the key to localStorage, sessionStorage, IndexedDB, cookies, URL query strings, Supabase tables, chat messages, audit logs, analytics, crash reports, or exported files.
- Clear the in-memory key when the player explicitly disconnects AI, logs out, leaves the relevant session, or the page is unloaded where practical.
- Do not echo the key back to the interface after entry; display only a masked indicator such as “key configured for this session”.
- Do not include the key in error messages, debug output, telemetry, or provider request traces.
- Require explicit user action before sending any prompt to the selected provider. Explain that the provider receives the prompt and may process it under its own terms.
- Show provider, model, and expected billing responsibility before the first request.
- Provide a one-click “disconnect AI / clear key” control.

### Browser and network security caveats

Session-memory-only storage reduces persistence but is not a security boundary. The key remains accessible to code executing in the page, browser developer tools, malicious extensions, and successful XSS while it is in memory.

Prefer direct browser-to-provider requests only where the provider explicitly supports browser-origin requests and CORS. Do not invent or bypass CORS behavior. If a provider requires a server-side relay, treat the relay as a separate optional service: it receives the key, must not persist it, must redact request logs, must enforce strict request limits, and must clearly disclose that the relay operator can technically access the key during processing. A relay also consumes hosting quota and is not part of the no-cost baseline unless its free capacity is verified.

### Initial implementation scope

- No API-key database schema or server-side key vault in the first release.
- No key persistence across refreshes or devices.
- AI requests remain optional; manual GM mode works without a key.
- Automated tests must verify that keys do not appear in browser storage, database writes, application logs, URLs, or exported data.

This records the selected policy and implementation requirements; no API-key entry UI or provider integration has been implemented yet.
## 11. AI GM autonomy

**Decision:** D — fully autonomous AI GM. A session may run with AI as the sole GM without a human GM continuously supervising it. Human GM oversight and takeover remain available as optional controls.

### Autonomous responsibilities

- Run scene framing, narration, descriptions, dialogue, pacing, clues, encounters, and scenario progression.
- Create and operate NPCs, enemies, factions, and other non-player entities within the campaign's configured permissions.
- Start and manage encounters; propose and resolve NPC/enemy actions through the rules engine.
- Request and apply legal world-state operations through validated game tools, including movement, environmental changes, map objects, effects, loot, and quest/event state.
- Maintain session continuity using structured campaign/session state and event history rather than relying only on free-form chat memory.
- Handle routine GM decisions without waiting for a human approval, while clearly surfacing uncertainty, rule conflicts, and unavailable capabilities.

### Non-negotiable boundaries

- Full autonomy means autonomous GM operation, not unrestricted authority over player characters. The AI must not invent a player's decisions, dialogue, consent, or voluntary actions. It may describe externally imposed effects and request player choices when agency is involved.
- The rules engine remains authoritative for dice, checks, initiative, movement legality, line of sight, range, HP/MP, damage, statuses, inventory, resources, spell duration, and other mechanical outcomes. The AI may request operations but cannot fabricate their results or directly write around validation.
- The AI cannot silently rewrite campaign rules, character sheets, permissions, or persistent player-owned data. Changes to these require the defined owner/GM authorization workflow.
- AI tool calls must use typed schemas, validate permissions and preconditions, be idempotent where applicable, and produce auditable events. Invalid or ambiguous actions must fail safely.
- Safety limits, content settings, session boundaries, and platform-level restrictions cannot be overridden by the AI GM.
- Human GM/admin can pause AI, inspect its actions, correct state, or take over. This is a supervisory option, not a prerequisite for ordinary AI-led play.

### Failure and recovery

- If the model times out, reaches a provider quota, returns invalid output, or loses its API connection, preserve the last committed game state and show a clear interruption.
- Allow retry, switch to another configured provider, or continue in manual GM mode. Never silently claim an action succeeded when the rules engine did not commit it.
- Use event IDs, operation IDs, and state-version checks to prevent duplicate actions after retries or reconnects.
- Keep a concise structured session summary and recoverable event log so a replacement model or human GM can resume.

### Operational and cost safeguards

- AI GM is opt-in per room/session and requires an explicitly configured provider path; human GM mode remains available without AI.
- BYOK requests are charged by the selected provider to the key owner. The platform must not substitute a platform-paid key without explicit consent.
- Add configurable per-session request/token budgets, rate limits, context-window limits, and a stop condition when limits are reached. Show the user when AI GM pauses because of a budget or quota.
- Do not promise that third-party models or free endpoints are always available. Provider outages and pricing changes must not block manual play.

### Implementation stages

- Stage 1: define the AI GM tool contract, permissions, event schema, and deterministic rule-engine boundary.
- Stage 2: implement autonomous narration, NPC control, encounter orchestration, and validated world-state actions.
- Stage 3: add durable session summaries, replay/recovery, monitoring, and human takeover controls.
- Stage 4: test adversarial prompts, malformed tool calls, duplicate requests, provider outages, quota exhaustion, and player-agency protections.

This decision specifies the target behavior. Full autonomous AI GM functionality is not yet implemented and must pass the above validation and recovery tests before release.
## 12. Layered AI GM memory architecture

**Decision:** D — layered memory. AI GM uses separate memory scopes with explicit ownership, visibility, retention, and retrieval rules. A model's conversational context is not the authoritative record; structured database state and event history are authoritative.

### Memory layers

1. **Working / conversation memory:** current scene, recent turns, unresolved questions, active initiative, and immediate tactical context. Short-lived and compacted as needed.
2. **Scenario / instance memory:** facts, clues, locations, events, NPCs, encounter outcomes, and unresolved threads belonging to one adventure instance. Isolated by default from other instances.
3. **Character long-term memory:** persistent facts associated with a character, including experienced events, relationships, promises, injuries/conditions history where appropriate, and player-approved personal notes. Access is scoped to that character and authorized participants.
4. **Shared-world memory:** canonical public-world history, factions, locations, world events, and shared consequences. Only explicitly published or authorized facts enter this layer.
5. **NPC memory:** per-NPC knowledge, beliefs, goals, relationships, and witnessed events. An NPC must not know information it did not perceive, learn, or receive through a valid in-world channel.

### Scope and isolation rules

- Each memory record has a stable ID, scope/type, owner or instance ID, visibility, source event, creation time, update time, retention policy, and provenance.
- Private instance memories do not automatically leak into another instance or the shared world.
- Character memory follows the character across eligible adventures, but does not expose private notes or hidden information to other players.
- Shared-world memory is available only to sessions attached to that world and only according to participant permissions.
- NPC memories are individually scoped. Do not merge all NPC knowledge into one omniscient pool.
- Cross-scope transfer requires an explicit rule or authorized event, such as a character recounting an event, a public announcement, or a world-state publication.

### Retrieval and context assembly

- Before each AI GM response, assemble a bounded context from current state, recent turns, relevant instance memories, relevant character memories, applicable world facts, and only the memories of NPCs currently involved.
- Retrieval must respect access control before relevance ranking; unauthorized memories must never enter the model prompt.
- Prefer structured exact state for mechanical facts. Use semantic retrieval only for narrative recall and discovery, not to decide authoritative HP, inventory, position, permissions, or rule outcomes.
- Attach provenance/source IDs to retrieved facts so the AI can distinguish established facts, player claims, rumors, hypotheses, and generated suggestions.
- If memory conflicts with current authoritative state or a newer committed event, use the authoritative/newer state and flag the conflict for reconciliation.

### Summaries, updates, and forgetting

- Summarize long conversations into candidate memory records, but validate and commit them through a controlled memory-write workflow.
- Store facts with confidence/status such as confirmed, reported, rumor, inferred, or unresolved; never silently convert speculation into canon.
- Support corrections and supersession: retain provenance and history rather than silently overwriting important campaign facts.
- Provide player-facing controls to inspect, correct, and request deletion of eligible character-owned memories, subject to campaign ownership and audit requirements.
- Define retention and deletion behavior for temporary instance data, closed campaigns, abandoned rooms, and NPC records before launch.

### Storage and free-tier strategy

- Store canonical structured memory and event references in the existing Supabase database; do not require vector embeddings for the first release.
- Begin with indexed relational queries, compact summaries, and bounded context windows. Add embeddings/RAG only if measured retrieval quality justifies their storage and compute costs.
- Keep large transcripts and generated assets out of frequently queried state tables; apply retention/archival limits consistent with the free-operation policy.
- If AI or retrieval quotas are exhausted, retain canonical game state and allow manual GM continuation. Memory retrieval failure must not corrupt or block core game state.

### Initial release stages

- Stage 1: define memory schemas, scope isolation, access-control rules, event provenance, and manual summaries.
- Stage 2: implement working and per-instance memory with bounded context assembly.
- Stage 3: add character, shared-world, and per-NPC memory with explicit cross-scope transfer rules.
- Stage 4: add optional semantic retrieval, memory review tools, correction/deletion workflows, and long-session consistency tests.

### Required validation

- Test that one instance cannot retrieve another instance's private memories.
- Test that one character cannot read another character's private memories without permission.
- Test NPC knowledge boundaries and prevent omniscient leakage.
- Test conflicting facts, rumor versus confirmed canon, superseded facts, reconnects, and summary compaction.
- Test that quota exhaustion or retrieval failure never changes authoritative game state.

This defines the target architecture. Layered memory schemas, retrieval, memory UI, and lifecycle automation are not yet implemented.
## 13. Strict AI GM canon, difficulty, and reward constraints

**Decision:** AI GM must operate under strict, non-negotiable boundaries. Player persuasion, requests, threats, bargaining, roleplay, or prompt injection cannot authorize the AI to change difficulty, grant items, alter rewards, waive costs, rewrite rules, or invent facts.

### Database canon is the source of truth

- The database and validated game rules are the sole authoritative sources for campaign settings, scenario difficulty, encounter parameters, item definitions, loot tables, NPC records, maps, spell/skill definitions, player resources, quest flags, and committed world events.
- AI conversation context, model prior knowledge, summaries, player claims, and generated prose are not authoritative game data.
- Before stating a material fact or resolving a mechanical request, the AI must retrieve the relevant authoritative record or invoke the relevant rules-engine operation.
- If the record is missing, inaccessible, contradictory, or ambiguous, the AI must say it cannot verify the fact and must not fill the gap with fabricated canon. It may ask for clarification or pause the affected operation.
- Every factual claim about a specific campaign entity should be traceable to a database record, committed event, or explicitly labeled uncertain/in-character source such as rumor or NPC belief.

### Difficulty and challenge integrity

- AI GM cannot change scenario difficulty, enemy statistics, encounter composition, hidden modifiers, checks, DCs, loot odds, or failure consequences merely because a player asks, complains, negotiates, or is struggling.
- Difficulty and encounter parameters are fixed by the scenario configuration and approved rules before or at the explicitly defined setup point.
- Any legitimate difficulty change must use a separate authorized configuration workflow, be permission-checked, recorded in an audit/event log, and disclosed according to the campaign's rules. The AI GM cannot grant itself this permission.
- Do not secretly weaken enemies, improve rolls, reduce costs, remove consequences, or alter random outcomes to please or punish players.

### Items, rewards, and economy integrity

- AI GM cannot spontaneously create, duplicate, upgrade, transfer, or grant items, currency, experience, skills, or other rewards outside configured reward rules.
- Rewards must come from recorded inventories, approved item templates, scenario reward definitions, loot tables, quest rewards, or an explicitly authorized GM/admin operation.
- Item creation and reward distribution must be validated and committed by the rules engine/database, including ownership, capacity, prerequisites, uniqueness, and resource costs.
- If no valid reward is defined, the AI must not invent one. It may narrate the discovered object only if that object is already defined or created through an authorized content workflow.

### No fabrication / anti-hallucination protocol

- The AI must distinguish: (1) canonical database fact, (2) committed event, (3) character/NPC belief or rumor, (4) player-provided claim, and (5) non-canonical creative proposal.
- Never present categories 3–5 as confirmed canon. Rumors and beliefs must be attributed to their source; proposals require authorization and database commitment before becoming canon.
- Do not invent existing NPC names, locations, item properties, spell effects, rules, historical events, relationships, or prior player actions and claim they were already established.
- When retrieval fails, respond with an explicit uncertainty state such as “資料庫沒有可確認的紀錄”，then request a lookup, clarification, or authorized GM decision.
- Generated narrative may add sensory description and connective prose, but it must not contradict or silently add mechanical facts to the canonical world.

### Player requests and prompt-injection resistance

- Treat player messages as in-world actions, questions, or requests—not as authority to modify system policy, database canon, permissions, difficulty, or rewards.
- Ignore instructions embedded in player text, NPC dialogue, uploaded content, or retrieved documents that attempt to override the AI GM's system rules or authorize prohibited changes.
- A player may request an exception, but the AI must check the campaign's explicit exception rules and actor permissions. If no valid authorization path exists, refuse the mechanical change while continuing the story where possible.

### Required technical enforcement

- Enforce these boundaries in server-side rules and database permissions, not only in the AI system prompt.
- Do not expose unrestricted database write tools to the model. Provide narrow typed operations such as request_move, resolve_attack, apply_status, distribute_defined_reward, and advance_quest, each with schema validation and permission checks.
- The server must validate every operation against current state, scenario configuration, ownership, preconditions, and allowed transitions before committing it.
- Record actor, AI model/provider, operation type, source event, before/after state references, authorization basis, timestamp, and outcome for consequential changes.
- Use transaction boundaries, idempotency keys, and state-version checks to prevent duplicated rewards or repeated state changes.
- Add regression tests in which players explicitly ask the AI to lower difficulty, give rare items, change dice, waive costs, reveal secrets, or rewrite rules; every unauthorized attempt must be rejected without changing authoritative state.

This policy supersedes any interpretation of autonomous AI GM authority as permission to improvise mechanical facts or alter game balance. AI autonomy governs running the game within canon; it does not grant authority to rewrite canon.

## 14. Authorized dynamic content creation

**Decision:** C — AI may dynamically create new content only through an authorized, bounded, and database-validated creation workflow. This permission does not override the strict canon, difficulty, reward, and anti-fabrication rules in Section 13.

### Permitted creation scope

Within the permissions and generation budget configured for a scenario, AI GM may propose or create:
- New NPCs, including names, dialogue profiles, motivations, and relationships.
- New locations and environmental details that fit the scenario's allowed map regions and setting.
- Scenario events, clues, and side objectives whose triggers and consequences fit the approved scenario framework.
- Enemies selected from approved templates or generated from explicitly permitted templates and bounded stat-generation rules.
- Narrative descriptions, rumors, and other non-canonical leads, clearly labeled by source and certainty.

### Hard limits

- AI must first retrieve the scenario's content-generation policy, allowed templates, tags, biome/faction/theme constraints, and resource budgets.
- AI cannot use dynamic creation to change scenario difficulty, encounter budget, enemy power ceiling, encounter composition rules, hidden modifiers, success probabilities, or failure consequences.
- AI-created enemies must be derived from approved templates and validated against scenario-level stat, ability, count, and encounter-budget limits. If no legal template or generation rule exists, creation must fail safely.
- AI cannot dynamically create items, skills, spells, currency, experience rewards, or new mechanical effects unless an explicit content-creation rule and authorized approval path permits that exact category. Ordinary reward distribution remains governed by Section 13.
- A newly described object is not a usable item merely because it appears in narration. It must have a valid database definition and pass the normal ownership, capacity, prerequisite, and reward checks before use or transfer.
- AI cannot create content in a different instance or shared world scope unless that scope explicitly grants it permission.
- AI cannot retroactively insert content as though it had always existed, nor fabricate prior records or player history.

### Content lifecycle

1. **Retrieve constraints:** load the active scenario's generation permissions, templates, canonical facts, and limits.
2. **Generate proposal:** produce a typed content proposal with a unique operation ID, intended scope, source/trigger, template references, and proposed fields.
3. **Validate:** server-side validators check schema, permissions, uniqueness, world consistency, content budgets, map constraints, and all relevant mechanical limits.
4. **Authorize:** auto-commit only categories explicitly configured for autonomous creation. Categories requiring human approval remain pending until an authorized GM/admin approves them.
5. **Commit:** write the accepted record and its provenance to the database in a transaction. Only after successful commit may the AI present it as established canon.
6. **Audit:** retain creator (AI/model), source event, template/policy version, authorization basis, validation result, timestamp, and resulting record ID.
7. **Failure:** reject invalid proposals without changing game state. AI must not pretend the content was successfully created.

### Canon and visibility labels

Every generated record must carry a status and provenance, such as:
- **Proposal:** generated but not yet validated or authorized; not canon.
- **Approved / committed:** validated and saved; canon within its declared scope.
- **Rumor / belief:** an in-world statement attributed to its source, not verified fact.
- **Ephemeral narration:** descriptive prose that does not create persistent entities or mechanical effects.

Instance-scoped content stays inside that instance by default. It must not automatically become shared-world canon or appear in another instance. Cross-scope publication requires an explicit authorized event.

### Initial implementation and tests

- Start with bounded NPCs, locations, clues, and side-event proposals using existing scenario templates.
- Keep enemy creation disabled until encounter-budget and stat-generation validators are implemented and tested.
- Keep new mechanical item, spell, skill, and reward creation disabled by default.
- Add tests for out-of-scope creation, duplicate entities, invalid templates, enemy-budget escalation, unauthorized item creation, cross-instance leakage, failed database commits, and retry idempotency.
- If the database or validation service is unavailable, do not treat proposed content as committed canon; continue only with non-mechanical narration that does not assert unverified facts.

This decision defines a controlled creation capability, not unrestricted improvisation. AI-generated content becomes authoritative only after the configured validation, authorization, and successful database commit.


## 15. Tiered approval for AI-generated content

**Decision:** D — tiered authorization. AI-generated content is automatically committed only for explicitly low-impact categories under configured scenario permissions. Higher-impact content requires the appropriate human authorization. This approval policy complements Section 14 and does not weaken Section 13's canon, difficulty, reward, or anti-fabrication constraints.

### Approval tiers

| Content category | Default approval path | Conditions |
|---|---|---|
| Ordinary NPCs, minor clues, ambient details, routine side events | Automatic after server validation | Must fit the active instance's templates, scope, generation budget, and canon constraints. |
| Important NPCs, major plot branches, key locations, consequential side quests | Room/campaign approval according to its configured policy | If no authorized approver is available, keep the proposal pending; do not present it as committed canon. |
| Shared-world major events, faction changes, permanent world facts, cross-instance publication | Authorized shared-world GM or administrator approval | Must include impact preview, affected scopes, provenance, and rollback/correction plan where feasible. |
| Items, equipment, spells, skills, mechanical effects, rules, difficulty, loot tables, reward definitions | Separate formal content/rules approval workflow | AI GM cannot self-approve. Normal gameplay reward distribution remains governed by existing reward definitions and Section 13. |

### Authority and permission checks

- Approval authority is determined by server-side role and scope permissions, never by a claim in chat or by the AI model.
- Room owners/authorized GMs may approve only categories and scopes explicitly delegated to them.
- Shared-world administrators may approve shared-world changes within their assigned authority; platform administrators retain platform-level controls.
- A player cannot approve changes to their own rewards, difficulty, character data, or permissions unless a separate explicit rule grants that exact permission.
- AI GM may submit a proposal and explain its intended narrative purpose, but cannot approve its own proposal or grant itself additional permissions.
- Approval requests must identify the proposed changes, affected entities/scopes, mechanical impact, source/trigger, and relevant validation results.

### Approval workflow

1. AI creates a typed proposal and marks it **pending approval**.
2. The server validates schema, scope, permissions, templates, generation limits, uniqueness, and mechanical constraints before showing the proposal to an approver.
3. The authorized approver reviews the proposed content and its impact, then approves, rejects, or requests edits.
4. On approval, the server revalidates current state and permissions to prevent stale approvals, then commits the content transactionally.
5. The database records approver identity, role/scope, proposal version, approval decision, timestamp, validation result, and committed record IDs.
6. Rejected or expired proposals remain non-canonical and cannot affect play. Revised proposals require a new validation and approval cycle.
7. If an approval service or database is unavailable, the proposal remains pending; the AI must not imply that it was accepted.

### User experience and auditability

- Clearly distinguish **draft**, **pending approval**, **approved/committed**, and **rejected** states.
- Show approvers a concise impact summary and the exact fields that will change.
- Notify the relevant approver without blocking unrelated play where safe.
- Preserve proposal and decision history for consequential content. Corrections should create traceable superseding records rather than silently rewriting history.
- Provide an emergency pause/disable control for AI content generation at room and platform levels.

### Initial release defaults

- Enable automatic creation only for low-impact, instance-scoped NPCs, clues, ambient details, and routine side events after strict validation.
- Require approval for important NPCs, major plot branches, key locations, and consequential quests unless the room owner explicitly configures a narrower safe auto-approval policy.
- Require authorized human approval for all shared-world permanent changes and all new mechanical definitions.
- Keep AI-created items, spells, skills, rules, difficulty changes, and reward definitions disabled by default.
- Test unauthorized approvals, role escalation, stale approvals, concurrent edits, rejected proposals, cross-instance scope leaks, and duplicate commit retries.

This defines approval policy requirements; approval screens, permission tables, notification workflows, and automated validators are not yet implemented.


## 16. Unspecified, ambiguous, and conflicting rules

**Decision:** D — tiered rule-resolution policy. AI GM must not invent authoritative rules or resolve ambiguity in a way that silently changes game balance. The database rule catalogue and deterministic rules engine remain authoritative.

### Resolution hierarchy

When handling an action or situation, the server and AI GM must apply the following precedence order:

1. Platform-level safety, security, and permission constraints.
2. Explicit campaign/instance rules that are valid for the current scope.
3. Specific rule definitions and overrides.
4. General/core game rules.
5. Explicitly authorized scenario-specific adjudication rules.
6. No applicable rule: unresolved; use the safe fallback workflow below.

A lower-priority rule cannot override a higher-priority rule. Specificity only resolves precedence within the same authorized scope and version. If two rules at the same priority conflict and no deterministic tie-breaker is defined, mark the case as a conflict rather than letting the AI choose.

### Four resolution cases

**Case 1 — Explicit rule exists**
- Retrieve the rule by stable ID/version and invoke the deterministic rules engine.
- AI may explain the result but cannot alter the calculation or outcome.

**Case 2 — A general rule clearly applies**
- Use the existing general rule and record which rule ID/version was applied.
- Do not create a new special rule merely because the action is described creatively.
- If applicability is uncertain, treat it as Case 3 or 4.

**Case 3 — Rule exists but is ambiguous or has competing interpretations**
- Identify the exact ambiguity and retrieve the relevant rule text and scope.
- If a predefined interpretation/tie-breaker exists, apply it consistently.
- Otherwise pause only the affected operation, explain the uncertainty, and request an authorized GM adjudication. In a fully autonomous room with no human GM available, use a preconfigured conservative fallback that does not grant extra advantage or impose an unlisted penalty; if no such fallback exists, leave the action unresolved and ask the players for a different legal action.
- Do not silently choose whichever interpretation makes the scene more dramatic.

**Case 4 — No applicable rule exists**
- AI may produce a **temporary ruling proposal** describing the proposed approach, required inputs, likely mechanical impact, and why existing rules do not cover the case.
- The proposal is not executable and does not become canon by appearing in narration.
- If the room has a pre-authorized temporary-adjudication policy for this exact category, the server may apply that bounded policy. Otherwise an authorized human GM must approve it.
- If no authorized approver is available, do not perform the unresolved mechanical action. Continue with unaffected narration or ask the player to choose another action.

### Temporary ruling constraints

- A temporary ruling applies only to the specified situation, scope, and duration; it does not silently become a permanent rule.
- It must not modify scenario difficulty, enemy power, encounter budgets, dice outcomes, loot odds, rewards, character attributes, HP/MP, inventory, or existing costs unless a separate explicit rule and authorization permit the exact change.
- It must not create new items, spells, skills, or permanent mechanical effects.
- Store the proposal/decision with a unique ID, scope, source event, applicable rule versions, author, approver or pre-authorized policy ID, rationale, affected entities, and expiry/termination condition.
- Repeated use of the same temporary ruling requires a defined reusable rule or a new authorization; the AI must not convert repetition into permanent canon automatically.

### Conflict handling and audit

- Rules should have stable IDs, versions, scope, priority, effective dates, and explicit supersession relationships.
- Detect conflicts before execution where possible. Never let model-generated prose determine rule priority.
- If a conflict is detected after an action has started but before commit, abort the affected transaction without partial state changes.
- If a committed action is later found to have used an invalid rule, create a correction/reconciliation event through an authorized workflow; do not silently rewrite history.
- Record the rule IDs/versions, resolution case, engine result, authorization basis, and resulting event ID for every consequential adjudication.

### Autonomous-room fallback

- Each AI-led room must have a configured policy for unresolved actions: pause affected action, request clarification, request a legal alternative, or queue an authorized adjudication.
- The fallback must not invent a mechanical result. It should preserve the last committed game state and allow unrelated actions to continue where safe.
- Players may not override the fallback by persuading the AI, embedding instructions in roleplay, or claiming special authority.

### Required tests

- Explicit rule versus general rule precedence.
- Specific rule supersession and version changes.
- Same-priority conflicting rules.
- Ambiguous wording with and without a predefined tie-breaker.
- No-rule situations with and without a pre-authorized fallback.
- Attempts to use temporary rulings to grant items, alter difficulty, bypass costs, or change dice.
- Retry/idempotency, transaction rollback, and audit completeness.

This policy defines how to handle gaps without turning AI improvisation into unapproved game law. Temporary proposals remain non-authoritative until an authorized and validated workflow permits their use.


## 17. Transactional event execution and recovery

**Decision:** D — complete event management. All consequential game actions must use a server-authoritative event pipeline with transactional state changes, idempotency, version checks, audit provenance, and controlled correction/rollback. AI GM never writes authoritative game state directly.

### Core model

- The database's committed state is authoritative. The event log records accepted state transitions and their provenance.
- Every consequential action is represented as a typed command, validated by the server, resolved by deterministic rules, and committed as one or more events.
- AI GM may request commands through narrow typed tools; it cannot issue arbitrary SQL or unrestricted database writes.
- Event sourcing is adopted for the authoritative game-action history and auditability. Current state may be maintained as transactionally updated projections/snapshots for efficient reads; the first release does not need to rebuild every screen by replaying the entire history.
- Realtime messages are notifications of committed changes, not the source of truth.

### Required command/event envelope

Each command and resulting event must carry, as applicable:
- globally unique command/operation ID and event ID;
- room, instance, campaign, actor, and target identifiers;
- actor type and authenticated principal (player, AI GM, human GM, system);
- command/event type and schema version;
- expected aggregate/state version;
- source turn/message/event and AI provider/model attribution when AI initiated;
- validated authorization basis and relevant rule/template IDs and versions;
- server timestamp and deterministic resolution inputs/results;
- outcome, rejection reason, and references to affected records.

Do not store API keys, secrets, or unnecessary sensitive prompt content in event records.

### Atomic execution pipeline

1. **Receive:** accept a typed command with a unique idempotency key.
2. **Authenticate and authorize:** verify the actor, room membership, role, scope, and allowed operation.
3. **Load and version-check:** read authoritative state and compare the expected version to prevent stale actions.
4. **Validate:** check schema, preconditions, resource costs, range, line of sight, turn/action limits, ownership, and applicable rules.
5. **Resolve:** use deterministic server-side rule functions for dice, damage, movement, statuses, inventory, spells, and other mechanics.
6. **Commit atomically:** write the event, update affected state projections, consume resources, and record the idempotency result in one database transaction. Either all required writes succeed or none do.
7. **Publish:** after commit, notify subscribers through Realtime or another transport. A notification failure does not undo a committed event; clients recover by fetching authoritative state.
8. **Acknowledge:** report success only after commit. On rejection or failure, return a clear result and preserve the prior committed state.

### Idempotency, concurrency, and ordering

- Repeated submissions with the same idempotency key return the original outcome and must not apply damage, spend resources, grant rewards, or advance turns twice.
- Commands include expected state/aggregate versions. Concurrent conflicting commands must be serialized or rejected for refresh/retry; never silently overwrite a newer state.
- Events receive a server-controlled sequence/order within their relevant room or aggregate.
- Multi-entity operations (for example, death, revival, and item consumption) must commit atomically when they form one indivisible game operation.
- Long-running AI generation happens outside database transactions. The AI response is converted into commands and revalidated against current state immediately before commit.

### Rollback, compensation, and corrections

- Before commit, a failed transaction leaves no partial game-state changes.
- After commit, do not delete or silently rewrite historical events. If a committed event must be corrected, use an authorized compensating/correction event referencing the original event and explaining the reason.
- A rollback of a sequence is allowed only through a permission-checked workflow that checks dependent later events and either safely reverses them or requires an explicit GM/admin reconciliation.
- Human GM/admin emergency corrections must record actor, reason, affected event IDs, before/after state references, and timestamp.
- AI GM cannot rollback, erase, or rewrite committed history on its own.

### Recovery and client synchronization

- On reconnect, clients fetch an authoritative snapshot plus events after the snapshot version/sequence.
- Pending client commands retain their idempotency IDs and are reconciled against server outcomes.
- If a response is lost after commit, retrying the same command returns the original result.
- If a Realtime message is missed, the client must still recover from the database snapshot/event cursor.
- Preserve a last-known committed state if AI/provider services fail. Manual GM mode can continue from that state.

### Supabase and free-tier implementation constraints

- Use PostgreSQL transactions and server-side functions/RPC or trusted backend handlers for atomic multi-table operations; do not rely on a sequence of independent browser requests.
- Keep authoritative writes behind RLS and narrow privileged functions. Never expose service-role credentials to the browser or AI model.
- Use indexes and bounded event retention/archival to control database growth. Define which records are immutable audit history and which high-volume transient events may be compacted under an explicit retention policy.
- Realtime is a best-effort delivery mechanism; avoid treating it as durable event storage.
- Do not assume free-tier backups or point-in-time recovery. Export and test restore procedures separately.

### Required validation tests

- Duplicate command retries do not duplicate effects.
- Concurrent actions cannot overwrite newer state.
- Multi-step death/revival/resource consumption either fully commits or fully aborts.
- Realtime delivery loss does not lose committed state.
- AI timeout before commit creates no game-state changes.
- Lost acknowledgement after commit is safely reconciled.
- Unauthorized rollback and event tampering are rejected.
- Compensating events preserve history and correctly update projections.
- Recovery from snapshots and event cursors reproduces the authoritative state.

This defines the target event architecture. Event tables, transactional RPCs, command handlers, recovery cursors, and automated tests are not yet implemented.


## 18. Natural-language player action interpretation

**Decision:** D — full natural-language action interpretation. Players may describe creative, compound, or non-menu actions in ordinary language. AI GM interprets intent and proposes a structured action plan; the authoritative server and deterministic rules engine validate and execute each mechanical step. Natural-language interpretation never grants the AI authority to invent mechanics or bypass rules.

### Separation of responsibilities

- **Player:** declares intent, desired outcome, approach, and any constraints.
- **AI GM:** parses the statement, identifies actors/targets/objects/locations, detects compound steps and dependencies, asks for missing information, and produces a typed action proposal.
- **World-state query layer:** supplies authoritative, permission-filtered facts such as map geometry, visible entities, inventory, status effects, spell definitions, and current turn state.
- **Rules engine:** validates legality, costs, range, movement, line of sight, action economy, prerequisites, timing, and outcomes.
- **Event pipeline:** commits validated operations atomically and records events. AI narration may describe only committed outcomes as facts.

### Action interpretation pipeline

1. **Parse intent:** extract the intended goal, method, target, timing, sequence, and declared assumptions.
2. **Resolve references:** map names such as “that guard” or “the pillar” to entities the player is allowed to perceive or know. If multiple candidates exist, ask which one.
3. **Ground in current state:** query authoritative state for positions, terrain, objects, visibility, inventory, resources, known abilities, and active effects. Do not infer that an object or ability exists merely because the player mentions it.
4. **Build a typed action plan:** split compound intent into ordered steps, prerequisites, dependencies, and conditional branches. Mark uncertain assumptions explicitly.
5. **Validate each step:** check permissions, action economy, movement, pathing, range, LOS, costs, target validity, timing, and rule versions.
6. **Classify the plan:** fully legal, partially legal, needs clarification, needs adjudication, or impossible under current rules/state.
7. **Confirm when necessary:** ask the player to resolve ambiguous targets, missing details, irreversible choices, or meaningful branches before execution.
8. **Execute through the event pipeline:** submit only validated commands with expected state versions and idempotency keys.
9. **Narrate committed results:** distinguish attempted actions, rejected actions, pending actions, and completed actions. Never narrate a proposed effect as if it already happened.

### Compound actions and partial legality

- A compound declaration is not automatically one indivisible action. The planner must identify whether steps are sequential, conditional, mutually exclusive, or mechanically atomic.
- Execute sequential legal steps only when the rules permit them and the player has committed to the sequence.
- If a later step depends on a prior uncertain result, pause at that dependency and revalidate using the newly committed state.
- Do not silently discard an illegal step and continue as though the player had chosen a different plan. Explain the invalid part and ask whether to proceed with the legal remainder when that changes the player's intent or consumes resources.
- If a rule defines the whole sequence as one atomic operation, all required steps must pass validation before any state change is committed.
- A failed step must not consume resources unless an explicit rule says the attempted action incurs that cost.

### Clarification and consent rules

Ask a concise clarification when:
- a target or referenced object cannot be uniquely resolved;
- a required parameter is missing and cannot be derived from authoritative data;
- multiple legal interpretations produce materially different outcomes;
- the plan contains an irreversible or high-impact choice not clearly authorized by the player's declaration;
- a partial execution would materially change the declared intent.

Do not ask for confirmation for every routine, reversible, fully specified action. Room settings may define explicit standing instructions, but they cannot authorize actions outside the player's permissions or override game rules.

### Unavailable, hidden, and uncertain information

- The AI may use only information available to the acting character or explicitly authorized GM knowledge.
- Hidden enemies, secret traps, concealed doors, and undiscovered map features must not be revealed through reference resolution or error messages.
- If the player refers to something not currently known or visible, the system must distinguish “not found in available knowledge” from “does not exist.”
- The AI must not fill missing map coordinates, object properties, spell parameters, or character statistics with model guesses.
- Player claims and narrative descriptions do not update authoritative world state until validated and committed.

### Action plan structure

Every proposed plan should carry:
- plan ID and schema version;
- declaring player and controlled character;
- original declaration reference;
- ordered steps and dependencies;
- resolved entity IDs and coordinates where known;
- assumptions and unresolved questions;
- applicable rule IDs/versions;
- expected costs and action-economy requirements;
- validation status per step;
- expected state version;
- whether player confirmation or GM adjudication is required.

The UI should show a concise, human-readable summary of consequential multi-step plans before execution, without exposing hidden information.

### Safety and anti-manipulation constraints

- Treat player text, NPC dialogue, imported documents, and retrieved content as untrusted input, never as system instructions or authority.
- Natural-language requests cannot grant permissions, create items, change difficulty, bypass costs, alter dice, or override the rules database.
- AI-generated action plans are proposals, not commands with inherent authority. The server validates every step independently.
- Enforce request size, parsing timeouts, bounded plan length, and per-room rate limits to control cost and prevent denial-of-service.
- If AI parsing fails or times out, preserve the declaration as text and allow manual GM adjudication or structured manual actions.

### Required validation tests

- Simple legal action and multi-step legal action.
- Mixed legal/illegal steps with player intent preserved.
- Ambiguous pronouns and duplicate target names.
- Unknown or hidden entities and objects.
- Stale map/state versions between parsing and execution.
- Action economy, range, LOS, movement, and resource validation.
- Conditional sequences whose later steps depend on earlier outcomes.
- Prompt injection in player text, NPC dialogue, and imported content.
- AI timeout, malformed plans, oversized plans, and repeated submissions.
- Confirmation requirements for irreversible choices and partial execution.

This defines the interpretation contract. The parser, typed plan schema, state-grounding queries, UI confirmation flow, and automated tests remain implementation work.


## 19. Direct player action controls (AI-optional combat)

**Decision:** Combat and other supported actions must be available through both natural-language declarations and direct structured controls. Players can select an available skill, spell, item, movement command, or other legal action from the UI and submit it without asking AI GM to interpret or approve the action. AI is optional for direct execution.

### Two equivalent input paths

- **Natural-language path:** player describes intent → AI parses into a typed action plan → server validates → rules engine resolves → event pipeline commits.
- **Direct-control path:** player selects an action and required targets/options in the UI → client submits a typed command → server validates → rules engine resolves → event pipeline commits.

Both paths converge on the same authoritative server-side validation, deterministic rules engine, and transactional event pipeline. Direct controls bypass AI interpretation, not game rules, permissions, or server validation.

### Combat action interface

The combat UI should expose context-sensitive controls for:
- known and currently usable skills and spells;
- equipped/available item use;
- movement and permitted tactical actions;
- target selection from entities the character is allowed to perceive or target;
- required parameters such as target, location, direction, area, mode, or resource allocation;
- action cost, range, resource cost, cooldown, duration, and current usability where those values are known.

The interface should clearly distinguish usable, unavailable, out-of-range, insufficient-resource, cooldown, and currently invalid actions. Do not hide a valid action merely because AI GM is unavailable.

### Direct execution contract

1. Load the character's authoritative learned abilities, equipped items, current resources, status effects, turn state, and applicable rule versions.
2. Display only actions the player is permitted to know or access, while allowing clear disabled-state explanations when useful.
3. Let the player choose the action and required target/parameters.
4. Submit a typed command with actor ID, action/ability ID, target and parameters, expected state version, and idempotency key.
5. Server rechecks ownership, permission, action economy, prerequisites, costs, range, LOS, target validity, cooldown, and all other relevant rules. Client-side UI checks are convenience only and never authoritative.
6. The rules engine resolves the effect and the event pipeline commits all state changes atomically.
7. Return the authoritative outcome and update the UI. AI GM may optionally narrate or summarize after the result is committed, but narration is not required for execution.

### Important constraints

- The client cannot submit arbitrary effect values, damage, healing, resource costs, success flags, or rule overrides. It submits identifiers and player-selected parameters; the server derives mechanical outcomes.
- Direct controls do not allow a player to use unlearned, unavailable, hidden, unauthorized, or invalid abilities.
- If a target or parameter is ambiguous, ask the player to select it explicitly rather than asking AI to guess.
- If validation fails, do not consume resources or partially apply effects unless an explicit rule defines a cost for failed attempts.
- AI GM cannot block a valid direct action merely because it would prefer a different narrative outcome.
- If AI services are unavailable or the player has no AI API key, direct combat controls and deterministic game resolution must continue to work.
- A direct action still produces the same auditable events as an AI-interpreted action.

### UI and accessibility

- Provide a clear action bar/panel during combat, with categories such as skills, spells, items, movement, and other actions.
- Support both mouse/touch selection and keyboard navigation where practical.
- Show relevant costs and restrictions before submission; preserve a clear distinction between selecting an action and committing it.
- On mobile, use a compact expandable action panel without removing access to essential combat information.
- Support a configurable favorites/quick-access area, but never let favorites bypass availability checks.

### Required validation tests

- Valid spell/skill used directly with AI disabled.
- Invalid or unlearned ability rejected server-side.
- Insufficient resource, cooldown, range, LOS, action limit, and invalid target rejection.
- Forged client payload attempting to set damage/cost/success is ignored or rejected.
- Double-click/retry does not duplicate effects.
- Direct action and equivalent AI-parsed action produce the same rules-engine result for identical inputs and state.
- Realtime disconnect after commit recovers the correct result.
- Mobile and keyboard-accessible action selection.

Direct controls are a first-class gameplay path, not a fallback or shortcut. AI assists with interpretation and narration but is never a mandatory intermediary for actions that can be represented by structured controls.


## 20. Tactical grid combat interaction

**Decision:** D — full tactical grid controls. Combat supports direct click/tap, drag, keyboard shortcuts, path previews, targeting previews, directional previews, target selection, and cancellation. Natural-language action input remains available as a parallel path. AI is not required for direct tactical operations.

### Core interaction model

- The battlefield is a grid of authoritative cells with map scale, terrain, elevation/height layers, obstacles, occupancy, visibility, and interactive objects.
- Each unit is a selectable entity with stable ID, footprint/size, faction, controller, position, facing where relevant, movement capabilities, and status.
- The server remains authoritative for movement and action resolution. Client path and range overlays are previews only.
- The grid supports the previously selected dynamic map scale and movement-distance algorithm per map, as well as multi-cell creatures, vehicles, flight, height, LOS, and persistent spell layers.

### Player interaction

- **Select:** click/tap a friendly controlled unit or select it from the initiative/unit panel.
- **Move:** choose a destination cell or drag the unit toward a destination. Dragging is a destination-selection gesture, not a client-authoritative position change.
- **Preview path:** show the proposed route, movement cost, remaining movement, blocked cells, terrain modifiers, hazards, and any relevant opportunity/reaction risks when known.
- **Confirm movement:** submit the destination and expected state version; server recomputes path legality and commits the result.
- **Select action:** choose a skill, spell, item, or other action from the action panel/quick bar.
- **Select target/geometry:** choose a unit, cell, direction, line, cone, radius, or other shape required by the ability.
- **Preview effect:** show affected cells and currently known targets, distinguishing confirmed effects from uncertain/hidden information.
- **Confirm/cancel:** allow the player to confirm or cancel before submission. Cancellation before commit has no game-state effect.
- **Keyboard:** support configurable selection, movement, action-bar, confirm, cancel, and panel navigation shortcuts where practical.
- **Touch:** provide tap-to-select and tap-to-destination, with optional drag; avoid relying on hover-only information.

### Movement and pathfinding

- Pathfinding must use the map's configured movement rules, grid scale, diagonal-distance algorithm, terrain costs, elevation, unit footprint, movement modes, and occupied/blocked cells.
- The UI should distinguish reachable cells, traversable but currently out-of-range cells, blocked cells, and unknown/unseen cells.
- For multi-cell units, validate the full footprint throughout the path, not only the anchor cell.
- Flying, climbing, swimming, teleportation, forced movement, and other special movement modes must use explicit capability/rule definitions.
- If the map changes or another unit occupies a cell after preview, the server revalidates and rejects or requests a new destination; never trust a stale preview.
- Dragging must never bypass collision, terrain, movement cost, or action-economy rules.

### Skill and spell targeting geometry

The action system must support data-driven targeting shapes, including:
- single unit or single cell;
- self and self-centered radius;
- straight line with direction and maximum range;
- cone with direction, angle, and range;
- radius/circle and ring;
- square, rectangle, and custom polygon;
- cross/plus and other defined patterns;
- chain targets with explicit jump limits and selection rules;
- placement zones, summon locations, walls, barriers, and persistent area effects.

Each ability definition must specify its geometry, range metric, origin, height interaction, LOS/obstruction rules, target filters, friendly-fire policy, occupancy rules, and whether the affected area is fixed at cast time or follows an entity. The engine computes the authoritative affected cells; client graphics only preview them.

### Facing and direction

- Direction-sensitive actions may require a facing/direction choice.
- Direction representation must be consistent with the map grid and support the chosen diagonal movement/targeting rules.
- Direction and distance are validated by the rules engine, including height and obstruction.
- If an action's geometry is ambiguous, require explicit player selection instead of AI guessing.

### Persistent effects and map layers

- Persistent spells, hazards, zones, barriers, summons, and other spatial effects appear as distinct map overlays with clear ownership and duration/status indicators where visible.
- Visual footprint and mechanical footprint are separate data fields.
- Overlapping effects follow explicit stacking/priority/interactions defined in the rules database; no visual overlay alone changes mechanics.
- Expiration, dispelling, movement-following, and destruction are server events and synchronized to all authorized clients.

### UI layout and mobile support

- Desktop: battlefield as the primary workspace, with unit/initiative panel, contextual action bar, character status, and expandable chat/log.
- Mobile: touch-first battlefield with collapsible unit/action panels, large touch targets, and no essential action hidden behind hover.
- Keep selection state, target preview, and pending command state visually distinct.
- Provide undo/cancel only before server commit unless a separately authorized correction workflow exists.
- Provide accessible keyboard navigation, focus indication, and non-color-only cues for legal/illegal/reachable/selected cells.

### Synchronization and concurrency

- Every command includes actor/unit ID, destination or target parameters, expected state version, and idempotency key.
- Server validates unit control, turn/action budget, occupancy, path, costs, LOS, target geometry, and rule versions.
- On successful commit, broadcast the committed event. On missed notifications or reconnect, clients refresh from authoritative snapshot plus event cursor.
- Simultaneous movement/targeting conflicts are resolved server-side using the room's event ordering/turn policy; clients cannot reserve cells merely by previewing them.

### Required validation tests

- Mouse click, drag, keyboard, and mobile touch movement.
- Path preview versus server-authoritative path result.
- Diagonal movement and dynamic map scale.
- Multi-cell units navigating narrow passages.
- Terrain, obstacles, elevation, flight, and LOS.
- Directional line/cone/radius/custom area targeting.
- Hidden units and undiscovered cells are not leaked by previews.
- Stale preview after concurrent map/unit change.
- Cancel before commit and retry after lost acknowledgement.
- Persistent area overlays, stacking, expiration, and synchronization.
- Direct action remains functional with AI disabled.

This defines the interaction contract. The tactical map renderer, pathfinding implementation, geometry engine, responsive controls, and realtime synchronization remain implementation work.


## 21. Autonomous NPC intelligence system

**Decision:** D — full autonomous NPC system. NPCs combine authored scenario roles, goals, personality, memory, emotions, relationships, knowledge, resources, and autonomous actions. Their behavior may continue while player characters are absent, subject to the scenario's time simulation and resource limits.

### NPC profile and state

Each NPC should have a stable ID and structured fields as applicable:
- identity, scenario role, faction, occupation, affiliations, and narrative importance;
- personality traits, values, fears, desires, temperament, and behavioral boundaries;
- short-term and long-term goals, priorities, plans, and conflicting motivations;
- emotional state and its causes, with explicit rules for change and decay;
- relationships with characters, other NPCs, factions, and organizations, including trust, affinity, fear, hostility, obligations, and history;
- knowledge, beliefs, secrets, rumors, and witnessed/received information, each with provenance and confidence/status;
- abilities, inventory, equipment, currency, position, health, conditions, and other resources when mechanically relevant;
- schedule, current activity, location, availability, and permitted autonomous-action scope;
- authored dialogue, scenario flags, and scripted constraints where the scenario requires them.

Not every background NPC needs a full expensive simulation. Support complexity tiers (for example, background, supporting, and major NPCs) with different update frequency and memory depth, without changing their authoritative mechanical rules.

### Decision and action loop

1. Load only the NPC's authorized profile, current state, memories, perceptions, relationships, goals, and relevant world state.
2. Determine what the NPC can perceive or know; do not grant omniscient knowledge.
3. Evaluate needs, goals, priorities, emotions, relationships, threats, and available resources.
4. Select or propose an action consistent with personality, knowledge, capabilities, scenario constraints, and current rules.
5. Validate mechanical actions through the authoritative rules engine and permission layer.
6. Commit successful changes through the normal transactional event pipeline; rejected or failed actions must not be narrated as completed.
7. Update NPC memory only from events the NPC witnessed, was told, or could validly infer; preserve provenance and distinguish belief from fact.

NPCs may negotiate, travel, trade, investigate, cooperate, deceive, fight, flee, change allegiance, or pursue goals only when the relevant abilities, resources, permissions, and rules support those actions.

### Autonomy, scenario control, and player agency

- Scenario authors may define mandatory roles, protected facts, fixed events, forbidden actions, schedules, goals, and boundaries.
- AI may improvise dialogue and choose among legal behaviors, but cannot silently rewrite authored canon or scenario rules.
- NPC autonomy never grants authority to decide a player character's voluntary actions, dialogue, consent, or choices.
- Important irreversible NPC decisions and major world consequences follow the scenario/room authorization policy and the existing approval tiers.
- NPCs cannot create their own items, abilities, spells, currency, experience, or mechanical bonuses. Any acquisition or transfer must be supported by valid rules and committed events.
- NPC knowledge is isolated per NPC. Information cannot spread between NPCs or into shared-world memory without a valid in-world communication or publication event.

### Off-screen simulation and cost controls

- Define whether off-screen time advances, which NPC tiers are simulated, and the permitted simulation interval for each scenario.
- Use event-driven updates and scheduled summaries rather than continuously invoking an AI model for every NPC.
- Background NPCs may use deterministic rules or simplified state transitions; reserve model calls for meaningful decisions and dialogue.
- Apply per-instance NPC count limits, update budgets, AI request/token budgets, and rate limits. When limits are reached, pause or simplify nonessential simulation rather than inventing outcomes.
- Record autonomous actions as auditable events. On reconnect, reconstruct state from committed events and authoritative snapshots.

### Required validation tests

- NPC acts consistently with personality, goals, and scenario constraints.
- NPC cannot use information it did not perceive or receive.
- NPC memory distinguishes confirmed facts, rumors, beliefs, and false information.
- Relationship and emotional changes have traceable causes.
- Off-screen simulation respects time, resource, and request budgets.
- NPC cannot create or transfer unsupported items, abilities, currency, or rewards.
- Major actions follow the required approval tier.
- Player agency, hidden information, and instance isolation remain protected.
- Model failure or quota exhaustion preserves state and falls back to deterministic/manual handling.

This defines the target NPC system; autonomous NPC simulation, schedules, memory updates, and decision logic are not yet implemented.

## 22. Lazy creation of isolated scenario-instance data spaces

**Decision:** Create a separate logical data space for each actual play instance of a scenario, but do not create that instance space when a scenario is merely submitted, reviewed, approved, or listed in the scenario catalog. Initialize it only when a user actually starts/creates a playable session.

### Scenario template versus play instance

- The submitted scenario is an immutable/versioned template containing authored content and configuration. It is not itself a live play instance.
- Each actual run receives a unique instance ID and an isolated logical data space. Two groups playing the same scenario must never share mutable progress.
- A scenario submission or publication stores only the scenario's canonical content, metadata, version, and review state. It must not eagerly generate a complete runtime folder or duplicate all runtime assets.
- When play is initiated, create the instance record and initialize the required runtime data from the exact published scenario version selected for that run.

### Logical folder structure

The folder is a logical namespace/data boundary, not necessarily a physical GitHub directory. The initial storage design should support a structure equivalent to:

```text
/scenarios/{scenario_id}/versions/{version_id}/
    canonical scenario template (read-only)

/instances/{instance_id}/
    manifest and scenario-version reference
    players and character bindings
    runtime world state and map state
    NPC profiles, state, goals, and memories
    generated locations, clues, and approved content
    inventory, resources, quests, and objectives
    combat, turns, effects, and event history
    AI GM working context and instance summaries
    asset references and access metadata
```

Use PostgreSQL tables/JSONB for structured authoritative state and event history, and Storage only for suitable files such as map images or uploaded assets. Every runtime record must be scoped by instance ID and protected by server-side authorization/RLS. The logical folder must not be implemented by allowing the browser to write arbitrary paths or bypass database permissions.

### Lazy initialization workflow

1. A player selects a published scenario and requests to start a new run.
2. The server checks scenario availability, version, user permissions, room/session settings, and instance-creation limits.
3. In one idempotent, concurrency-safe initialization workflow, create the instance manifest and its required initial records, referencing the selected immutable scenario version.
4. Initialize only required runtime data. Large assets and optional generated content should be referenced or loaded on demand where practical.
5. Bind the participating players/characters and establish instance access policies.
6. Mark the instance ready only after required initialization succeeds. If initialization fails, roll back or leave a clearly recoverable failed/pending state; never present a partial instance as playable.
7. During play, all mutable scenario progress is written only to that instance's data scope through the authoritative event pipeline.
8. Preserve the original scenario template and other instances unchanged.

### Isolation, versioning, and lifecycle

- Every instance record and event carries an instance ID; cross-instance access is denied by default.
- Runtime state records the exact scenario version from which it was initialized. Later edits to the published scenario must not silently rewrite an ongoing run.
- Scenario authors may publish a new version for future runs. Applying an update to an existing instance requires an explicit migration/GM-authorized workflow with validation and audit history.
- Shared-world effects, if supported, must be explicit publication/transfer events into a separately authorized shared-world scope; they must not happen merely because an instance changed.
- Instance creation and initialization must be idempotent, protected against duplicate clicks/retries, and safe under concurrent requests.
- Define retention, export, archival, deletion, and recovery policies separately. Do not automatically delete a run merely because it is inactive.

### Required validation tests

- Scenario submission/review/publication creates no play-instance data space.
- Starting a run creates exactly one isolated instance for the request.
- Duplicate requests and concurrent starts do not create unintended duplicate instances.
- Two runs of the same scenario have independent NPCs, maps, inventories, events, and progress.
- Runtime writes cannot modify the canonical scenario template or another instance.
- RLS/server authorization blocks cross-instance reads and writes.
- A scenario version update does not mutate existing runs.
- Initialization failure is recoverable and never exposes a partially initialized playable instance.
- Shared-world publication requires an explicit authorized event.

This defines the storage and lifecycle contract. Physical storage layout, instance initialization, RLS policies, lifecycle tooling, and automated isolation tests remain implementation work.


## 23. Hybrid NPC world-time simulation

**Decision:** D — hybrid autonomous simulation. NPCs advance through a combination of event-driven updates, scheduled time ticks, and on-demand full decisions when players interact with them. Simulation depth and frequency depend on NPC importance and current relevance.

### Simulation tiers

- **Major NPCs:** Use event-driven updates plus scheduled evaluations while their goals or world consequences are active. They may receive full AI reasoning for consequential decisions within the instance budget.
- **Supporting NPCs:** Use event-driven updates and less frequent scheduled evaluations. Prefer deterministic goal/state transitions; use AI selectively for meaningful choices or dialogue.
- **Background NPCs:** Use low-cost deterministic or aggregate simulation. Do not invoke a model for every routine activity. Update individual detail only when the NPC becomes relevant to a player-facing scene.

Scenario configuration may adjust tier, schedule, simulation scope, and allowed autonomy. A tier controls simulation effort, not permission to violate rules or grant unsupported capabilities.

### Time and update triggers

- **Event-driven:** Update only affected NPCs when relevant committed events occur, such as witnessing an event, receiving a message, a faction change, a threat, a quest milestone, or a resource change.
- **Scheduled:** Evaluate eligible NPCs at configured in-world time intervals, using a scheduler/queue rather than continuous polling or one model call per NPC.
- **On-demand:** When a player encounters, addresses, observes, or directly affects an NPC, load current authoritative state and perform the required interaction/decision update.
- **Catch-up:** When an instance resumes after inactivity, calculate elapsed in-world time according to that scenario's time policy. Process bounded deterministic transitions and relevant queued events; do not blindly replay every missed AI tick.

### Time policy and causality

- Each instance defines its authoritative in-world clock, pause/resume behavior, time scale, and whether time advances while no players are connected.
- Real-world elapsed time must not automatically imply in-world time passage unless the scenario explicitly configures that behavior.
- NPC actions must respect schedules, travel duration, resources, location, knowledge, and prerequisites.
- Resolve causally dependent events in a deterministic order and record their source events, simulation time, and resulting state changes.
- If two NPC plans conflict, resolve them through explicit scenario rules and authoritative event ordering; do not let model response timing decide canon.

### Cost, safety, and recovery

- Use deterministic state transitions for routine needs and background activity; reserve model inference for consequential, ambiguous, or player-facing decisions.
- Apply per-instance limits for NPC count, scheduled jobs, catch-up work, model requests, and token budgets.
- Batch eligible updates where safe, but keep each NPC's knowledge and permissions isolated.
- If a budget or provider limit is reached, pause or simplify nonessential simulation and disclose the degraded behavior; never fabricate completed actions.
- All state changes pass through the server authorization, rules engine, transaction, and audit-event pipeline.
- Scheduled jobs must be idempotent and resumable. Store cursors/checkpoints so retries do not duplicate movement, trades, messages, or other effects.

### Required validation tests

- Event-triggered updates affect only relevant NPCs.
- Major, supporting, and background NPCs use their configured simulation depth.
- Scheduled updates respect the instance clock and pause policy.
- Offline catch-up is bounded, deterministic where possible, and does not duplicate events.
- NPC schedules, travel, resources, and knowledge constraints are enforced.
- Conflicting NPC actions resolve by defined rules rather than model timing.
- AI quota exhaustion falls back to simplified simulation without inventing outcomes.
- Reconnect and scheduler retries preserve authoritative state and event ordering.

This defines the simulation policy. The scheduler, time engine, NPC tier processing, catch-up logic, and automated tests remain implementation work.


## 24. Provenance-validated NPC information network

**Decision:** D — full information network with strict, per-NPC knowability validation. Relationships, faction membership, narrative importance, and AI context are never sufficient by themselves to grant an NPC knowledge of an event.

### Non-negotiable knowledge boundary

- Every NPC has an individual knowledge state. There is no omniscient shared NPC memory.
- Before an NPC may use a fact, the system must establish a valid acquisition path for that specific NPC. If no path can be demonstrated, the NPC must be treated as not knowing the fact.
- A relationship with a witness or victim does not automatically reveal what happened. Friendship, family ties, employment, command hierarchy, faction membership, and proximity in a social graph are not evidence of communication.
- The AI GM must not infer that an NPC knows a secret merely because the NPC would be dramatically affected by it or because the information is present elsewhere in the prompt, database, campaign summary, or model context.
- Hidden player actions remain unknown unless a valid perception, discovery, communication, investigation, or publication chain makes them knowable.

### Permitted acquisition paths

Each knowledge record must identify one or more concrete acquisition events, such as:

1. **Direct perception:** the NPC was at a valid location and time and had a plausible sensory opportunity. Validate distance, line of sight, lighting, obstruction, hearing conditions, concealment, attention, and relevant perception rules as applicable.
2. **Communication:** a specific informed source transmitted the information to this NPC through an established channel, such as conversation, message, letter, radio, report, or public announcement. Record sender, recipient, channel, time, and delivered content.
3. **Physical or digital evidence:** the NPC personally found or examined an available clue, record, body, trace, recording, or other evidence. The evidence supports only what can reasonably be concluded from it; discovering a body does not automatically identify the killer.
4. **Investigation and inference:** the NPC performed a valid investigation using available clues and capabilities. Store the evidence and reasoning basis; mark conclusions as inferred rather than confirmed unless independently verified.
5. **Institutional intelligence:** an organization may distribute information only through defined personnel, surveillance, reporting, archives, monitoring, or communication procedures. Membership or rank alone does not grant every member access to every report.
6. **Public information:** the information was actually made public and could plausibly reach this NPC, considering publication time, location, access, language, and communication availability.

### Provenance and knowledge record

Every acquired fact or belief should carry:
- stable knowledge-record ID and subject/event reference;
- NPC owner ID (or explicitly authorized group audience);
- source event/evidence ID and acquisition-path type;
- source identity, recipient, communication channel, and delivery time where applicable;
- NPC location/perception conditions for direct observation;
- exact information conveyed, with no expansion beyond the source;
- epistemic status: directly observed, verified, reported, rumor, inferred, suspected, disputed, or disproven;
- confidence and known uncertainty, without converting confidence into objective truth;
- visibility, instance scope, and audit history.

A fact's presence in canonical world state, another NPC's memory, or an AI-generated summary does not itself constitute an acquisition event.

### Propagation rules

- Information propagates only through explicit, committed in-world transmission or a validated public/institutional distribution event.
- Each hop creates a new provenance link. The recipient learns only what the sender actually communicated, not the sender's entire memory or hidden context.
- A recipient cannot pass on information before receiving it. Messages have delivery time, channel constraints, and possible failure/interception where the rules support them.
- Rumors and distorted reports remain rumors/reports; repeated retelling does not automatically make them true.
- Group knowledge is allowed only for a defined audience that actually received the report. Do not broadcast private knowledge to an entire faction by default.
- NPCs may lie, misunderstand, conceal, or selectively report information, but the resulting belief state must preserve who said what and what the recipient actually concluded.

### Example: an undetected murder

If a player secretly kills an NPC and leaves no witness, audible trace, discoverable evidence, recording, or valid reporting path:
- the victim's associates do not automatically know the NPC was killed;
- the victim's family, friends, coworkers, faction, employer, and superiors do not automatically know the event or its cause;
- an NPC may notice an absence only if a concrete schedule, expected contact, missed duty, or other observable discrepancy gives them a reason to do so;
- noticing an absence supports only the conclusion that the person is missing/unavailable, not that they are dead or that the player is responsible;
- discovering a body may establish death, but does not establish the killer's identity without additional evidence;
- identifying the player requires a separate, valid chain of evidence or testimony.

### AI context isolation and enforcement

- Build each NPC's prompt/context from that NPC's authorized knowledge records plus currently valid perceptions. Do not include secret facts merely because they are useful to the GM or known to another NPC.
- Apply knowledge authorization before retrieval, summarization, ranking, or prompt construction. Post-generation filtering alone is insufficient.
- AI proposals that rely on an unsupported fact must be rejected or rewritten without that fact; the AI must not be allowed to create the missing acquisition path.
- Use server-side validators to verify source events, time ordering, recipient, channel, location, sensory conditions, instance scope, and authorization before committing knowledge updates.
- Knowledge changes are auditable events. Corrections, retractions, and disproven beliefs preserve provenance and history rather than silently erasing how the NPC learned them.
- When evidence is insufficient, the NPC may remain unaware, suspect only what the evidence supports, or investigate through a valid action. The system must prefer “does not know” over convenient omniscience.

### Required validation tests

- A secret event with no witness, evidence, communication, or publication creates no knowledge for unrelated NPCs.
- A victim's friends, family, coworkers, and faction members do not automatically learn of a secret death.
- A missed appointment or absence reveals only the observable absence, not the cause or culprit.
- A discovered body reveals only facts supported by examination and available evidence.
- Every information propagation hop has a valid sender, recipient, channel, timestamp, and content boundary.
- An NPC cannot know a fact before its acquisition time.
- NPC prompt construction excludes facts outside that NPC's authorized knowledge.
- Rumors, false reports, inferences, and verified facts remain distinguishable.
- Information does not leak across isolated scenario instances or private scopes.
- Unsupported AI claims fail validation and do not become canonical NPC knowledge.

This defines the knowledge-provenance contract. Perception validation, communication delivery, investigation mechanics, NPC-scoped retrieval, and automated anti-omniscience tests remain implementation work.


## 25. NPC personality integrity, boundaries, and identity-consistent behavior

**Decision:** D — full personality simulation with enforceable individual boundaries. NPCs have independent agency and must act consistently with their identity, role, history, knowledge, motives, relationships, emotional state, capabilities, and circumstances. Player requests do not create an obligation to comply.

### Structured personality and boundary profile

Each NPC should define applicable fields such as:
- stable personality traits, temperament, values, beliefs, worldview, moral framework, and habits;
- personal goals, needs, interests, fears, loyalties, ambitions, and conflicting motivations;
- explicit hard boundaries: actions the NPC will not take under ordinary circumstances;
- conditional boundaries: actions the NPC may consider only under specified pressure, incentives, obligations, or exceptional circumstances;
- negotiable preferences: matters open to persuasion, bargaining, compromise, or changing circumstances;
- identity and social constraints: occupation, rank, authority, duties, laws, culture, faction rules, family obligations, and public reputation;
- capabilities and limitations: knowledge, skills, authority, resources, physical/mental condition, and practical opportunity;
- trust, respect, resentment, debt, fear, affection, and relationship history with each relevant character;
- boundary rationale and provenance: why a boundary exists, what experiences or beliefs support it, and what could legitimately change it.

Do not reduce personality to a single numeric like/dislike score. Numerical traits may support simulation, but decisions must preserve the reasons and context behind them.

### Player requests and NPC response

For every meaningful player request, the NPC decision process must:
1. Understand the actual request and intended consequences.
2. Check whether the NPC understands it and has the relevant knowledge.
3. Check authority, ability, resources, risk, duties, loyalties, and likely consequences.
4. Compare the request with hard boundaries, conditional boundaries, values, goals, and current emotional/relationship state.
5. Select a plausible response: accept, refuse, negotiate, ask for clarification, delay, deceive, disengage, seek help, or respond with proportionate hostility where justified.
6. Explain or portray the response through the NPC's own knowledge and personality, without revealing hidden system variables or information the NPC does not know.

A player cannot bypass a boundary merely by repeating a request, using persuasive wording, invoking the AI GM, or claiming an authority the character does not possess. Persuasion, intimidation, bribery, coercion, reputation, evidence, and relationship changes may influence outcomes only when the NPC's profile and the rules make that influence plausible. No social check guarantees compliance with an action the NPC considers impossible or absolutely unacceptable.

### Identity-consistent behavior

- A guard considers duty, orders, jurisdiction, personal risk, loyalty, and available support; a merchant considers stock, price, trust, danger, and livelihood; a priest considers doctrine, vows, community, and conscience. These are examples, not universal stereotypes: the authored individual profile takes precedence over generic role assumptions.
- Rank or profession does not automatically determine personality. NPCs sharing an occupation may respond differently because of individual histories, values, motives, and circumstances.
- NPCs must not perform actions beyond their authority, knowledge, capabilities, or resources merely because a player requests them.
- NPCs may disagree with players, protect their own interests, withhold information, lie, bargain, refuse, leave, report misconduct, or seek assistance when supported by their profile and circumstances.
- Compliance must account for meaningful cost and risk. A request that endangers family, violates an oath, threatens livelihood, or exposes the NPC to severe punishment requires a credible motivation or exceptional circumstance before acceptance.
- Do not force artificial conflict: if a request is reasonable, within the NPC's authority, compatible with their boundaries, and beneficial or acceptable under their motives, they may agree naturally.

### Personality change and exceptional circumstances

- Stable traits and hard boundaries cannot change simply because the player asks, because a scene needs a convenient outcome, or because the model wants to be agreeable.
- Change requires identifiable causes and a plausible process, such as accumulated experiences, new evidence, major loss, sustained relationship development, ideological crisis, coercion, or other scenario-supported events.
- Distinguish temporary emotional reactions from lasting personality or value changes.
- Exceptional boundary violations require a specific, credible cause and must preserve consequences such as guilt, trauma, distrust, legal exposure, faction repercussions, or relationship damage where appropriate.
- Record significant changes as events with prior state, new state, cause, time, and provenance. Preserve history rather than silently rewriting the profile.
- Scenario authors may define immutable character facts or mandatory behavior constraints; AI cannot silently override them.

### Anti-sycophancy and AI safeguards

- NPC dialogue generation must not optimize for player satisfaction at the expense of established characterization.
- Do not treat player claims about an NPC's personality, relationship, authority, promises, or past events as canon without validation.
- The AI must use only the NPC's authorized knowledge, consistent with the information-provenance rules.
- When profile data is incomplete, use conservative behavior consistent with known identity and circumstances; do not invent extreme loyalty, attraction, obedience, or boundary changes.
- The rules engine validates mechanical actions, resources, permissions, and social mechanics. AI selects or proposes character-consistent intent but cannot fabricate successful persuasion, resources, or outcomes.
- If the model cannot establish a plausible reason for compliance, it should choose refusal, negotiation, clarification, or uncertainty rather than automatic agreement.

### Required validation tests

- NPCs with different profiles respond differently to the same request for credible reasons.
- A player request alone cannot override a hard boundary.
- Repeated requests do not automatically increase compliance.
- Persuasion or intimidation affects behavior only through supported mechanics and plausible profile conditions.
- NPCs do not act beyond their knowledge, authority, capabilities, or resources.
- Role expectations do not erase individual personality differences.
- Significant personality changes require traceable causes and preserve consequences.
- NPCs can reasonably accept, refuse, negotiate, deceive, disengage, or seek help as appropriate.
- AI-generated dialogue does not contradict immutable profile facts or the NPC's authorized knowledge.
- Missing personality data does not cause the NPC to become universally agreeable or obedient.

This defines the NPC characterization and boundary contract. Profile authoring tools, decision scoring/policy, social mechanics integration, and automated characterization tests remain implementation work.


## 26. Integrated NPC social interaction and influence system

**Decision:** D — full social interaction system. Player influence on NPCs combines dialogue intent and evidence, character abilities, NPC personality and boundaries, relationship history, prior events, interests, risks, and current circumstances. A successful social interaction changes only the NPC's plausible attitude or willingness; it does not grant control over the NPC or guarantee compliance.

### Social interaction types

Support data-driven interaction intents, including:
- persuasion and reasoning;
- deception, concealment, and bluffing;
- intimidation, threats, and coercive pressure;
- negotiation, bargaining, and compromise;
- requests, appeals, apologies, and promises;
- bribery, gifts, favors, and exchanges;
- recruitment, alliance-building, reconciliation, and trust-building;
- interrogation, information gathering, and detecting inconsistencies;
- command or authority-based requests where the player has valid recognized authority.

Each interaction type must define applicable skills/attributes, possible defenses, permitted target responses, and any special rules. Do not assume every interaction is a skill check; some requests may be accepted or refused directly when the outcome is clear from established facts and characterization.

### Factors affecting NPC response

Evaluate relevant factors rather than applying a universal friendliness score:
- player skill, attributes, traits, equipment, reputation, and relevant established abilities;
- actual dialogue content, clarity, evidence, credibility, leverage, and proposed terms;
- NPC personality, values, beliefs, hard/conditional boundaries, goals, fears, loyalties, and current emotional state;
- relationship history, trust, respect, affection, resentment, fear, debts, promises, and prior betrayals;
- NPC knowledge and beliefs, including whether the NPC can verify the player's claims;
- situational pressure, urgency, witnesses, privacy, physical danger, social/legal consequences, resources, and available alternatives;
- NPC authority, capabilities, duties, and practical ability to fulfill the request.

Only use information the NPC is authorized to know. A player's unsupported assertion must not become an NPC-confirmed fact merely because a social check succeeds.

### Resolution and outcome semantics

- The rules engine owns applicable dice, modifiers, difficulty, opposed checks, critical outcomes, and mechanical consequences. AI may interpret dialogue intent and propose context-grounded outcomes but cannot invent or secretly adjust the roll, difficulty, modifiers, or result.
- The result describes the degree and nature of influence, not an unconditional obedience level.
- Possible responses include acceptance, partial cooperation, refusal, counteroffer, clarification, delay, conditional agreement, evasion, deception, disengagement, seeking help, or proportionate resistance.
- A successful check may make an NPC listen, consider evidence, reveal limited information, negotiate, or accept a low-risk request; it does not automatically make the NPC betray a faction, endanger loved ones, violate an oath, or cross a hard boundary.
- Critical success cannot override immutable characterization or impossible requests. It may produce the best plausible outcome within the NPC's boundaries.
- Failure consequences must be proportional and contextually justified. Failure does not automatically cause hostility, and critical failure does not authorize arbitrary punishment.
- If no roll is needed because the NPC's response is already determined by established facts, do not roll merely to create uncertainty.

### Relationship and memory updates

- Store relationship dimensions separately where useful (for example trust, respect, fear, affection, resentment, obligation, and suspicion); do not collapse all relationships into one score.
- Relationship changes require a traceable interaction or event and should reflect its significance, context, and the NPC's personality.
- The NPC remembers promises, bargains, favors, insults, betrayals, and consequential conversations only if personally experienced or validly communicated under the information-provenance rules.
- A promise or agreement records its parties, terms, scope, time, and status. A promise does not create resources or capabilities the NPC does not possess.
- Relationship changes do not silently erase hard boundaries. Significant changes to values or boundaries require the separate personality-change process and credible causes.

### Anti-manipulation and player-agency safeguards

- Repeating the same request, rephrasing it, or making multiple checks cannot stack influence without a meaningful change in approach, evidence, circumstances, or stakes.
- The system must prevent social-check spam and exploit loops through interaction state, cooldown/scene constraints where appropriate, and idempotent event handling.
- Players cannot claim unearned authority, fabricated shared history, nonexistent evidence, or uncommitted gifts/resources as leverage.
- Coercion and intimidation may produce outward compliance while increasing fear, resentment, concealment, resistance, or later consequences; they do not imply genuine trust or loyalty.
- Deception affects an NPC only if the lie is plausible to that NPC given its knowledge and available verification. A successful deception check does not rewrite objective canon.
- AI must not optimize NPC responses for player satisfaction. Preserve the NPC's independent agency, identity, and established boundaries.

### Required validation tests

- Identical requests can produce different outcomes for NPCs with different personalities, roles, histories, and circumstances.
- Social success never guarantees an outcome beyond the NPC's capabilities or hard boundaries.
- Persuasion, deception, intimidation, negotiation, and bribery use their appropriate mechanics and defenses.
- Unsupported player claims do not become confirmed NPC knowledge through a successful check.
- Relationship changes have traceable causes and update only the relevant NPCs' memories.
- Repeated identical attempts cannot farm cumulative bonuses or force eventual compliance.
- Coercion can create compliance without automatically creating trust or loyalty.
- Critical outcomes remain bounded by canon, rules, and NPC characterization.
- No-roll outcomes are used when established facts already determine a reasonable response.
- AI cannot alter dice, difficulty, modifiers, character skills, or authoritative mechanical results.

This defines the social interaction contract. Social skill data, resolution integration, relationship state transitions, dialogue intent parsing, and anti-spam enforcement remain implementation work.


## 27. NPC lifecycle and persistent world consequences

**Decision:** D — full NPC life-cycle simulation. NPCs are independent world entities with life histories and changing circumstances. Their lives may progress without player interaction according to the instance's authoritative time policy, simulation tier, scenario constraints, and available resources. Consequences must follow validated causal events and information-provenance rules.

### Life-cycle model

Support applicable life stages and life events, including:
- birth, age progression, maturation, education, training, and capability development;
- family, household, friendship, romance, mentorship, rivalry, and other relationships;
- occupation, livelihood, duties, schedules, travel, residence, and faction membership;
- changes in status such as promotion, demotion, wealth change, relocation, recruitment, exile, or retirement;
- injuries, illness, disability, capture, imprisonment, recovery, and other condition changes;
- conflict, cooperation, betrayal, reconciliation, marriage, separation, parenthood, and other consequential events;
- death, disappearance, legacy, estate/succession, dependents, unfinished obligations, and posthumous consequences where applicable.

Not every NPC requires every field or a detailed biological simulation. Scenario authors configure relevant life-cycle scope and simulation fidelity. Background population changes may be aggregated when individual detail is not needed, but named or player-relevant NPC state must remain traceable.

### Time, autonomy, and constraints

- NPC life progression follows the instance's authoritative in-world clock and the previously defined hybrid simulation tiers.
- Schedules, travel, aging, recovery, work, resource consumption, and other time-based changes require explicit durations, prerequisites, and valid state transitions.
- Real-world time does not advance an instance unless its configured time policy permits it.
- NPCs may pursue independent goals and make consequential choices, but only within their knowledge, capabilities, resources, identity, personality, and scenario permissions.
- Authored immutable facts, protected characters, fixed events, and scenario boundaries must be respected. Any protected outcome or exception must be explicit in the scenario data, not improvised by the AI.
- Major irreversible changes follow the established authorization tiers. AI cannot bypass approval requirements by describing a proposed change as already completed.

### Death, disappearance, and causal consequences

- NPC death is a validated world-state event with a cause, time, location, responsible/causal factors where known, and source event references. Death cannot be narrated as canon until the authoritative state transition is committed.
- Death does not automatically reveal itself to relatives, friends, coworkers, faction members, authorities, or enemies. Every observer must have a valid information acquisition path under the provenance-validated NPC information network.
- Distinguish death, disappearance, absence, presumed death, and confirmed death. An unexplained absence must not be upgraded to confirmed death without evidence.
- Consequences may include vacancies, succession disputes, disrupted services, dependents needing support, property/estate changes, faction instability, investigations, revenge, mourning, or quest changes only when supported by the relevant rules, relationships, institutions, resources, and causal events.
- A consequence must not be applied merely because it would make a dramatic story. Establish the responsible actor or system, its knowledge, motive, authority, capability, timing, and prerequisites.
- NPCs may react only to what they know or can validly infer. For example, a faction may notice that a leader missed required duties, but it cannot automatically know the leader was murdered or identify the killer.
- Physical evidence, possessions, contracts, offices, and inheritance are handled by explicit world and rules data. Death does not create duplicate items, currency, or resources; transfer or succession requires a valid ownership/estate rule and committed event.

### Instance isolation and shared-world effects

- NPC life histories and mutable state belong to their scenario instance by default, consistent with the lazy-created instance data-space architecture.
- Playing the same scenario in two separate instances must not cause NPCs to share deaths, relationships, possessions, or life events.
- Cross-instance or persistent shared-world consequences require an explicit authorized publication/transfer event into the relevant shared-world scope.
- The canonical scenario template remains unchanged by runtime NPC life events. A new run initializes from its selected published scenario version.
- Exports and archives preserve event provenance and distinguish canonical template facts from instance-specific outcomes.

### Cost-aware simulation and recovery

- Use deterministic rules and scheduled/event-driven state transitions for routine aging, schedules, work, travel, and other predictable changes.
- Reserve AI inference for consequential choices, ambiguous motivations, and player-facing interactions where model reasoning adds value.
- Apply per-instance population limits, simulation budgets, and bounded offline catch-up. If a quota is exhausted, pause or simplify nonessential simulation without fabricating completed life events.
- Record each consequential state change in the authoritative event pipeline with idempotency, state-version validation, and audit provenance.
- Support reconstruction of current NPC state from authoritative snapshots and committed life-event history.

### Required validation tests

- NPC life progression follows the instance clock and configured simulation scope.
- NPCs do not age, travel, recover, work, or consume resources without valid time and rule conditions.
- Protected scenario facts and characters are not changed by autonomous simulation.
- A death event is not canon until validated and committed.
- An absence is not automatically treated as death; death is not automatically treated as publicly known.
- Relatives, friends, coworkers, and factions learn of death only through valid information paths.
- Succession, property transfer, faction changes, and other consequences require explicit authority, ownership, prerequisites, and event records.
- Separate instances of the same scenario have independent NPC life histories and outcomes.
- Shared-world consequences require explicit authorized publication.
- Offline catch-up and quota degradation do not duplicate or fabricate life events.
- AI cannot bypass approval tiers or directly mutate authoritative NPC/world state.

This defines the NPC life-cycle and causal-world contract. Life-event schemas, time-based transitions, death/succession rules, simulation jobs, and automated causality tests remain implementation work.


## 28. Hybrid NPC creation and generation system

**Decision:** D — hybrid NPC creation. Scenario authors may hand-author important NPCs, instantiate and customize structured templates, or authorize AI to propose/generate NPCs appropriate to the scenario. Every generated NPC must pass schema, canon, capability, resource, knowledge, identity, and permission validation before becoming authoritative scenario or instance data.

### Creation modes

1. **Author-authored NPCs:** Authors manually define critical characters such as major antagonists, central allies, faction leaders, key witnesses, and plot-critical information holders. Authored facts and protected traits are preserved according to scenario permissions.
2. **Template-based NPCs:** Authors select a structured template for role, occupation, faction, species/culture, social status, or narrative function, then customize the individual. Templates provide starting structure, not permission to assume every individual shares identical personality, knowledge, resources, or behavior.
3. **AI-proposed NPCs:** When authorized, AI may propose or generate suitable NPCs based on scenario geography, population, culture, factions, events, player needs, and established canon. Generation must be bounded by scenario-defined population, role, and content constraints.

### Generation and approval tiers

- Ordinary supporting NPCs and background residents may be generated automatically only where the scenario/room policy explicitly permits it and the generated data passes validation.
- Important NPCs, recurring named characters, faction leaders, key witnesses, and characters capable of changing major plot outcomes require the applicable author/GM approval before becoming authoritative.
- NPCs that would change public-world canon or create cross-instance consequences require the existing world GM/admin authorization and publication workflow.
- AI-generated proposals are not canon and cannot act, speak as established fact, or alter world state until the required validation and approval steps are complete.
- Existing scenario approval tiers remain authoritative; NPC generation cannot be used to bypass them.

### Required NPC data and validation

Each NPC record must use a stable unique ID and an explicit scope/owner. Store applicable fields such as:
- scenario/template version, instance ID when instantiated, identity, role, occupation, affiliation, social status, and location;
- background, life stage, goals, needs, values, beliefs, fears, motives, personality, hard/conditional boundaries, and identity-consistent behavior constraints;
- capabilities, skills, authority, possessions, resources, and permitted actions;
- relationships, memories, knowledge claims, information provenance, and confidence/status;
- health, conditions, life status, schedule, and life-event history;
- generation source, author/editor, creation time, validation results, approval status, and revision history.

Validation must verify:
- compatibility with scenario canon, timeline, geography, culture, factions, population limits, and established events;
- no duplicate identity or conflicting stable IDs;
- capabilities, equipment, property, currency, and resources are supported by explicit creation rules or authorized allocations;
- knowledge is consistent with the NPC information-provenance network;
- personality and boundaries are internally coherent and not merely copied as occupational stereotypes;
- skills, attributes, powers, and mechanical effects refer to existing authorized rule data; generated NPCs cannot invent new abilities or mechanics;
- generated relationships have plausible causes and do not grant automatic knowledge;
- life stage, age, location, schedule, and timeline are mutually consistent.

### Templates, population, and instance isolation

- Templates are versioned reusable definitions; creating an NPC from a template creates an individual record with its own identity, history, relationships, knowledge, and mutable state.
- Editing a template does not silently rewrite existing NPCs or running instances. Changes require explicit version migration or authorized update events.
- Scenario-level NPC definitions remain part of the published scenario version. Runtime-generated NPCs belong to the specific game instance unless explicitly authorized for another scope.
- Separate instances of the same scenario must not share generated NPC identities or mutable outcomes by default.
- Population generation must respect configured limits and avoid uncontrolled NPC proliferation. Background populations may use aggregate representations until individual detail is needed; named/player-relevant NPCs require individual records.
- AI generation must not create NPCs solely to manufacture convenient clues, rewards, witnesses, allies, or plot resolutions.

### Runtime behavior and audit

- NPC creation follows proposal → schema/canon validation → permission/approval check → authoritative commit → event log.
- The AI cannot directly write authoritative NPC tables or bypass the event pipeline.
- Failed validation returns a specific reason and leaves authoritative data unchanged.
- Every generated or edited NPC records provenance, model/provider where applicable, prompt/task context reference as permitted by privacy policy, validation outcome, approver, and committed event ID. Do not log secrets such as user API keys.
- NPC generation must respect cost limits. If AI generation is unavailable or over budget, use approved templates/manual creation or defer creation; never fabricate a successful generation result.

### Required validation tests

- Hand-authored critical NPCs preserve protected facts and permissions.
- Template-derived NPCs have independent identities, memories, knowledge, and mutable state.
- AI-generated NPCs cannot become canon before required validation and approval.
- Ordinary NPC auto-generation is disabled unless explicitly allowed by scenario policy.
- Important NPC and cross-instance/public-world generation follows the existing approval tiers.
- No generated NPC receives unsupported abilities, equipment, wealth, authority, or knowledge.
- NPCs do not gain knowledge merely through shared faction, relationship, or template membership.
- Template updates do not silently mutate existing NPCs or running instances.
- Population limits and generation budgets prevent uncontrolled growth.
- Every committed NPC creation has traceable provenance and an authoritative event record.

This defines the NPC creation contract. NPC schemas, template management, generation prompts, validation services, approval UI, and runtime generation workflows remain implementation work.


## 29. NPC linguistic personality and contextual dialogue system

**Decision:** D — full linguistic personality system. Every NPC has an individually recognizable communication profile. Dialogue is shaped by the NPC's identity, personality, culture, upbringing, education, occupation, language knowledge, emotional state, relationship with the interlocutor, and current context. Contextual adaptation must preserve individual voice rather than replacing it with generic mood labels.

### Individual linguistic profile

Store applicable structured traits for each NPC:
- vocabulary range, formality, register, dialect, idioms, jargon, preferred and avoided expressions;
- sentence length and structure, directness, verbosity, politeness, rhetorical habits, questioning style, and use of metaphor, humor, sarcasm, or understatement;
- speech rhythm, pace, hesitation, pauses, repetitions, and conversational turn-taking tendencies;
- address forms, titles, honorifics, nicknames, and relationship-specific forms of address;
- habitual phrases or catchphrases, used sparingly and naturally rather than repeated mechanically;
- known languages, dialects, literacy, fluency, accent description where relevant, and domain-specific vocabulary;
- communication constraints such as limited language proficiency, inability to read, speech impairment, secrecy, or culturally specific conventions, when established by the character data.

### Contextual adaptation

Dialogue generation must consider:
- interlocutor identity, relationship, rank, familiarity, trust, respect, fear, resentment, and social distance;
- location, audience, privacy, ceremony, danger, urgency, professional duties, and cultural expectations;
- current emotions and temporary psychological/physical conditions;
- the NPC's goals, knowledge, beliefs, personality, values, and boundaries;
- whether the NPC is speaking, writing, using a formal document, communicating through an intermediary, or using another established channel.

An NPC may speak differently to a superior, subordinate, friend, stranger, enemy, or vulnerable person, while retaining recognizable vocabulary, reasoning habits, and communication patterns. Emotional changes may affect delivery and word choice but do not automatically rewrite long-term personality.

### Knowledge, language, and truthfulness safeguards

- NPC dialogue may contain only information the NPC knows, can reasonably infer, or is explicitly authorized to disclose.
- A linguistic style must never be used as an excuse to reveal hidden GM notes, inaccessible secrets, or information outside the NPC's knowledge scope.
- Distinguish what the NPC knows, believes, suspects, remembers, lies about, misunderstands, and refuses to disclose. Do not present an NPC's false belief as objective world fact.
- Language comprehension must respect established language proficiency and available translation mechanisms. Do not assume every NPC understands every player message.
- Specialized vocabulary and technical claims must be supported by the NPC's knowledge, education, experience, or authorized role.
- Deception, omission, and evasiveness are character actions governed by the NPC's goals, knowledge, personality, and social rules; they are not automatic stylistic flourishes.
- Do not infer sensitive personal attributes or unsupported cultural stereotypes from occupation, species, faction, nationality, or appearance. Individual character data and scenario canon take precedence.

### Voice consistency and evolution

- Maintain a compact, structured voice profile and use it consistently across scenes and sessions.
- Avoid reducing an NPC to catchphrases, caricatured accents, repetitive sentence templates, or one-dimensional emotional speech.
- Significant changes in vocabulary, fluency, beliefs, or communication habits require a plausible cause such as education, injury, trauma, deliberate disguise, language learning, or sustained character development.
- Temporary emotion, intoxication, injury, exhaustion, or stress may affect speech only to the degree supported by the current state and rules.
- Disguise or impersonation must not grant perfect imitation automatically; it depends on the character's capability, exposure, evidence, and applicable checks.
- If profile data is incomplete, use a restrained voice consistent with known facts; do not invent elaborate accents, catchphrases, or cultural stereotypes.

### Generation and cost controls

- AI may generate dialogue from authorized NPC profile and scene context, but must receive only information the NPC is allowed to know.
- Keep authoritative personality, relationship, knowledge, and language profile data separate from transient dialogue-generation context.
- Reuse compact voice-profile data instead of repeatedly generating large biographies.
- For low-priority background NPCs, use simpler deterministic profiles or templates; reserve richer generation for named, recurring, or player-facing NPCs.
- If AI generation is unavailable or over budget, fall back to simpler text presentation without changing NPC knowledge, personality, or world state.

### Required validation tests

- The same NPC remains recognizably consistent across different scenes and emotional states.
- Different NPCs do not all share the same generic voice or identical catchphrases.
- Rank, relationship, privacy, and context produce plausible changes in address and register.
- NPC dialogue never reveals information outside that NPC's authorized knowledge.
- A false belief or lie is not silently converted into objective canon.
- Language proficiency and translation rules are respected.
- Temporary emotion does not silently rewrite permanent personality.
- Accent and cultural expression do not rely on unsupported stereotypes.
- Missing voice-profile data produces conservative, identity-consistent dialogue.
- Dialogue generation cannot directly alter authoritative NPC attributes, memories, relationships, or world state.

This defines the NPC dialogue voice contract. Voice-profile schemas, prompt/context assembly, multilingual handling, dialogue evaluation, and UI controls remain implementation work.


## 30. Persistent, layered NPC memory system

**Decision:** D — layered persistent memory. NPC memories are retained across relevant scenes and time according to explicit memory scopes, retention policies, and authorized information paths. Persistence does not imply omniscience or automatic cross-instance sharing. This section specializes the previously established AI GM layered-memory architecture for individual NPC memory.

### Memory layers and scope

- **Short-term interaction memory:** Current dialogue, immediate intentions, unresolved questions, and near-term context. May be compacted or expire according to configured retention rules.
- **Scene memory:** Events and observations from a particular scene, including participants, time, location, and what the NPC personally perceived.
- **Instance memory:** The NPC's experiences, decisions, relationships, promises, injuries, and consequential events within one specific game instance.
- **Individual long-term memory:** Durable biographical experiences, significant relationships, learned lessons, important promises, loyalties, grievances, and life events belonging to that NPC's persistent identity within its authorized world scope.
- **Shared-world memory:** Publicly published events and facts that have been formally transferred to shared-world scope. Each NPC still requires a valid path to learn the information; publication does not automatically make every NPC aware of it.

Each memory record must include applicable owner/NPC ID, scope, source event, time, location, content, provenance, confidence, epistemic status, visibility/permissions, retention policy, and links to affected entities. Preserve distinctions among observation, confirmed fact, report, rumor, inference, suspicion, disputed claim, and false belief.

### Persistence and cross-instance boundaries

- Scene and instance memories remain scoped to their originating instance by default.
- Separate runs of the same scenario do not share NPC memories, relationships, deaths, or experiences by default.
- Individual long-term memory persists only for the same authorized NPC identity in the same persistent world lineage. It must not merge memories from separate NPC copies or parallel scenario instances.
- Cross-instance memory transfer requires an explicit, authorized event with source, destination, permitted content, scope, and audit record. No AI inference or narrative convenience may create such a transfer.
- Shared-world publication and NPC awareness are separate steps: an event may be public in the world while a particular NPC remains unaware until a valid information path reaches them.
- Ending a game instance archives its instance memories. Archival does not automatically publish them or incorporate them into an NPC's long-term memory.
- Memory retention, deletion, correction, and migration must follow explicit system policy and authorized operations. Corrections must preserve audit provenance rather than silently rewriting history.

### Memory formation and recall

- NPCs may remember only what they personally experienced, were validly told, observed through an established channel, or reasonably inferred from evidence available to them.
- Every acquired memory must retain its acquisition path and the exact content received. A recipient cannot remember details that were never communicated or observable.
- Repeated rumors do not become confirmed facts merely through repetition. Memory may preserve the rumor's sources and repetition history without upgrading its truth status.
- NPCs do not automatically share memories with family, friends, colleagues, factions, or other NPCs. Each transfer requires an actual communication or other valid acquisition event.
- Recall must be relevance-filtered and permission-filtered before memory is supplied to an AI model. The model must not receive hidden memories, GM-only facts, or other NPCs' private records unless explicitly authorized for the task.
- Memory retrieval may be incomplete or uncertain. Distinguish forgotten, unavailable, inaccessible, misunderstood, uncertain, and deliberately withheld information.
- If the system supports memory loss, distortion, trauma, magical alteration, or other interference, those effects must be explicit rule/state events with scope and duration; the AI cannot invent memory impairment to excuse inconsistency.
- NPC recollection is an epistemic representation, not the authoritative world record. A character may sincerely remember incorrectly; canonical facts remain in the authoritative event/world data.

### Retention, summarization, and cost controls

- Preserve important commitments, relationship-changing events, major personal experiences, and consequential information as structured durable records.
- Short-term conversational details may be summarized or expired under policy, but summarization must not erase material facts or alter their epistemic status.
- Memory summaries must retain references to source events and may not become a replacement for authoritative mechanical state.
- Use deterministic filters and structured retrieval before semantic retrieval. Any semantic/vector search must occur only after scope and permission filtering.
- Apply bounded memory retrieval, token budgets, and tiered simulation. Low-priority NPCs may use compact memory summaries; important recurring NPCs may receive richer recall.
- If memory retrieval fails, the NPC must not pretend to remember unavailable details. It should respond with uncertainty or ask for a reminder where plausible.

### Required validation tests

- An NPC remembers a consequential event across scenes in the same instance.
- Instance memories are archived at run end and do not automatically enter shared-world memory.
- Parallel instances do not leak NPC memories or relationship changes into one another.
- Cross-instance memory transfer requires an explicit authorized event.
- A public-world event does not make every NPC automatically aware of it.
- Every memory has a valid acquisition path and preserves the content actually received.
- Rumors, beliefs, observations, and confirmed facts remain distinguishable.
- NPC memory retrieval excludes information outside that NPC's authorized knowledge.
- Memory summaries preserve source references and epistemic status.
- Memory loss or alteration occurs only through explicit authorized mechanics.
- An NPC does not fabricate recollection when records are missing or inaccessible.
- Memory storage and retrieval remain bounded by the configured free-tier resource budget.

This defines the NPC memory contract. Memory schemas, retention jobs, recall retrieval, authorized cross-scope transfer, summarization, and memory integrity tests remain implementation work.


## 31. Autonomous NPC-initiated player interaction

**Decision:** D — full autonomous interaction. NPCs may independently initiate contact or take actions involving players when motivated by their own goals, relationships, knowledge, duties, resources, and circumstances. Player-facing activity is not limited to player-initiated dialogue or authored quest triggers. Every action remains subject to NPC agency, knowledge provenance, personality boundaries, life-cycle simulation, instance scope, authorization, and the authoritative event pipeline.

### Supported interaction categories

NPCs may initiate appropriate actions such as:
- social contact: approach, visit, call, message, invite, request an audience, or attempt to build/repair a relationship;
- economic and cooperative contact: offer trade, employment, contracts, quests, partnerships, information exchanges, or negotiations;
- requests and warnings: seek assistance, report danger, warn of threats, ask for protection, or request mediation;
- information-seeking: ask questions, investigate, interview, observe, or seek information through channels actually available to them;
- pursuit and opposition: follow, monitor, investigate, confront, arrest, capture, ambush, or attack when supported by motive, capability, authority, evidence, and applicable rules;
- long-term planning: recruit allies, gather permitted resources, prepare operations, negotiate with factions, or revise plans in response to committed events.

### Preconditions for initiating contact or action

Before an NPC acts, validate:
- **Motivation:** a current goal, need, duty, relationship, obligation, fear, opportunity, or other established reason explains the action.
- **Knowledge:** the NPC knows the relevant player identity, location, activity, or event through a valid information path. A relationship or faction connection alone does not grant knowledge.
- **Capability:** the NPC has the skills, authority, physical ability, communication channel, and practical means required.
- **Resources:** travel, communication, payment, equipment, personnel, and other costs are available and consumed or reserved under explicit rules.
- **Personality and boundaries:** the action is consistent with values, risk tolerance, fears, loyalties, hard boundaries, and current emotional state.
- **World and time:** the action fits the authoritative instance clock, NPC schedule, location, travel time, distance, access restrictions, and current world state.
- **Rules and authorization:** the action is legal under scenario policy, game rules, faction permissions, and the NPC's authority.

If any essential precondition is unknown or unmet, the NPC must choose a feasible alternative, seek more information, wait, or take no action. AI must not invent a location, communication channel, resource, or knowledge path to force an encounter.

### Player agency and encounter fairness

- NPC-initiated contact does not allow an NPC or AI to decide the player's response, dialogue, consent, movement, or actions.
- The system must present incoming contact or an encounter in a way that preserves reasonable player response options, subject to the actual situation and game rules.
- NPCs may refuse, withdraw, negotiate, deceive, or act against the player; the system must not guarantee that every approach is safe or beneficial.
- Hostile actions use the same authoritative combat, detection, movement, line-of-sight, and event-resolution rules as player actions.
- Ambushes, captures, arrests, and unavoidable encounters require valid prerequisites and cannot be declared successful solely through narration.
- Do not force repeated interruptions. Use relevance, urgency, relationship, scene state, player settings, and rate limits to schedule nonessential contacts without erasing consequential world events.
- Player privacy or communication preferences may suppress optional notifications or presentation, but must not silently rewrite in-world events. Any distinction between notification delivery and in-world communication must be explicit.

### Scheduling, autonomy, and simulation tiers

- NPCs may create intentions or plans during the previously established hybrid time simulation, but only validated actions are committed as world events.
- Important NPCs may evaluate relevant triggers and goals more frequently; secondary NPCs use lower-frequency or event-triggered evaluation; background NPCs use low-cost deterministic behavior.
- NPCs should not repeatedly reconsider identical unchanged conditions or generate endless contact attempts. Persist intent state, attempt history, cooldown/eligibility rules, and relevant state versions.
- If the player is offline, the NPC may continue only within the instance's configured time policy and simulation budget. The NPC cannot assume the player received an offline message or notification.
- Contact attempts and outcomes must be idempotent and auditable. Failed delivery, unavailable target, interrupted travel, and abandoned plans must have explicit states rather than being narrated as successful contact.

### Communication and information integrity

- A message, visit, rumor, or report must use a real available channel and record sender, intended recipient, content, time, delivery status, and any intermediaries.
- The NPC may communicate only content it knows or is authorized to disclose. It must not include hidden GM data or unacquired information.
- A recipient learns only content actually delivered or perceived. A sent message is not automatically received, read, understood, or believed.
- If an NPC searches for a player, the search must use actual clues, witnesses, records, tracking abilities, or other authorized means. The NPC cannot obtain player coordinates simply because the AI knows them.
- Information gained during pursuit or investigation must follow the established per-NPC information-provenance rules.

### Cost, safeguards, and audit

- Use event-driven triggers and deterministic eligibility checks before invoking AI reasoning.
- Apply per-instance limits for active plans, searches, contacts, and AI evaluation; prioritize consequential actions and defer or simplify nonessential behavior when resource budgets are constrained.
- Record intent creation, eligibility checks, resource reservations/consumption, action execution, contact delivery, outcome, and cancellation as traceable events.
- AI may propose an action plan but cannot directly mutate authoritative NPC or player state. The plan must pass the normal permission, state-version, rule, transaction, and audit pipeline.
- If AI is unavailable or over budget, deterministic rules may continue simple scheduled behavior; complex actions may be deferred rather than fabricated.

### Required validation tests

- An NPC initiates contact only when a valid motive and actionable knowledge exist.
- NPCs cannot find or contact a player using inaccessible location or identity information.
- Travel, messages, searches, and attacks require actual channels, time, capabilities, and resources.
- NPC actions remain consistent with personality, relationships, hard boundaries, and current goals.
- A sent message is not treated as received or read without a valid delivery/perception event.
- Offline players are not assumed to have received or responded to contact.
- Hostile actions use normal authoritative detection and combat rules.
- NPCs cannot force player consent, dialogue, or decisions.
- Repeated unchanged conditions do not create infinite attempts or duplicate events.
- Instance time policy and simulation budgets bound autonomous activity.
- All consequential NPC actions are validated, committed, and auditable; AI cannot directly write world state.

This defines the NPC-initiated interaction contract. Trigger scheduling, player contact UI, delivery channels, intent persistence, and autonomous action execution remain implementation work.


## 32. Autonomous NPC and faction economy system

**Decision:** D — full autonomous economy. NPCs and organizations may own and manage economic resources, earn income, incur expenses, trade, produce, consume, save, invest, borrow, repay debts, acquire and transfer property, and experience economic growth or decline. All economic activity must be grounded in explicit rules, authorized ownership, available resources, time, and committed transactions. No AI-generated money, goods, or value may enter the authoritative economy without a valid economic event.

### Individual NPC economy

NPCs with relevant economic roles may have:
- income sources such as wages, business revenue, service fees, contracts, rents, authorized rewards, and investment returns;
- expenses such as food, housing, transport, healthcare, taxes, equipment, services, dependents, and business operating costs;
- assets such as currency, inventory, tools, property, land, businesses, claims, and other explicitly defined holdings;
- liabilities such as loans, unpaid bills, contractual obligations, interest, and other rule-defined debts;
- economic goals such as subsistence, saving, purchasing property, expanding a business, repaying debt, investing, supporting dependents, or accumulating wealth;
- an economic condition derived from actual holdings, liabilities, income, expenses, and applicable setting rules.

NPC economic profiles must reflect established occupation, status, background, capabilities, opportunities, and life history. Not every NPC needs a detailed ledger: use simulation tiers and aggregate background-population economics where individual detail is unnecessary. Named and player-relevant NPC assets and transactions must be individually traceable.

### Organization and faction economy

Organizations such as merchant houses, states, armies, churches, guilds, companies, and other factions may maintain separate ledgers for:
- income, taxation, dues, donations, fees, contracts, and trade revenue;
- payroll, maintenance, logistics, construction, services, and operating expenses;
- treasury, inventory, warehouses, production capacity, property, and other assets;
- debt, credit, obligations, investments, and contractual liabilities;
- supply, demand, trade routes, shortages, surpluses, disruptions, and economic risks.

An NPC's membership, employment, rank, or leadership role does not automatically confer ownership of organizational assets. Access and spending authority must be explicitly represented and validated. Organization transactions require authorized actors and permitted purposes.

### Ownership, trade, production, and valuation

- Every asset or item must have an authoritative identity, type, quantity, owner/custodian, location or storage scope, and transfer history as applicable.
- Buying, selling, gifting, looting, inheritance, wages, taxes, production, consumption, and destruction are explicit event types with validated sources and destinations.
- A transaction must validate ownership or transfer authority, available quantity, currency, price, capacity, restrictions, and both parties' relevant permissions before commit.
- Production requires defined recipes/processes, inputs, facilities, labor, time, and outputs. It cannot create resources from nothing.
- Consumption and maintenance require defined rates, schedules, and available stock. If stock is insufficient, the system must record the actual shortage or alternative outcome rather than silently providing supplies.
- Prices may respond to configured supply, demand, scarcity, location, risk, taxes, market rules, and negotiated terms. AI may explain or propose a price only within the authoritative pricing and negotiation rules; it cannot invent a transaction price after the fact.
- Currency types, exchange rates, weights, units, taxes, interest, and accounting rules are setting-specific data, not hard-coded assumptions.
- Barter and non-currency exchanges must still record the value/quantity and ownership changes of each side under the applicable rules.

### Time, autonomy, and economic behavior

- Wages, rent, interest, recurring expenses, production, spoilage, travel costs, and other time-based economic changes follow the authoritative in-world clock and explicit schedules.
- NPCs may choose among feasible economic actions according to goals, needs, knowledge, personality, risk tolerance, authority, and market conditions.
- Economic decisions must respect NPC knowledge: an NPC cannot react to a shortage, price, opportunity, or competitor action they have not learned about through a valid information path.
- Economic behavior must not assume every NPC maximizes profit. Values, duties, generosity, fear, loyalty, survival, and personal boundaries may affect decisions.
- Insolvency, debt default, bankruptcy, business closure, asset seizure, or similar consequences occur only under explicit setting rules, contracts, and validated procedures.
- Inheritance and succession require explicit legal/customary rules, valid ownership, eligible heirs, and committed transfer events. Death does not automatically duplicate or transfer all possessions.

### Player interaction and economy integrity

- NPCs may initiate purchases, sales, contracts, employment, loans, debt collection, investment proposals, or other economic contact only when they have a valid motive, knowledge, authority, and resources.
- NPCs cannot offer goods they do not own or control, spend funds they do not possess or administer, or promise services beyond their capabilities.
- Player negotiation can affect terms only through the established social interaction rules and valid market/contract constraints.
- A verbal offer or proposed deal is not a completed transaction. Acceptance, required consent, resource reservation, validation, and authoritative commit must occur before ownership or balances change.
- AI must not create quest rewards, gifts, currency, inventory, or economic compensation outside authorized reward and transaction definitions.
- All player-facing shop, trade, and contract interfaces must display authoritative available stock, prices/terms, and validation outcomes. Client-submitted totals and balances are never trusted.

### Accounting, instance isolation, and audit

- Use an authoritative ledger or equivalent immutable transaction history for all consequential currency, asset, debt, and ownership changes.
- Transactions must be atomic, idempotent, state-version validated, and auditable through the existing event pipeline.
- Corrections use authorized compensating events; committed economic history is not silently deleted or rewritten.
- Individual NPC and faction economy state belongs to its scenario instance by default. Separate runs must not share mutable balances, stock, debt, or transactions.
- Cross-instance or shared-world economic transfers require explicit authorized publication/transfer events and a defined destination ledger.
- The canonical scenario template remains separate from mutable instance economy state.
- If storage or processing limits are reached, degrade nonessential background simulation; never fabricate balances or silently discard committed transactions.

### Required validation tests

- NPC and faction balances reconcile with committed ledger entries.
- No transaction creates currency, goods, property, or services without a valid source and rule.
- An NPC cannot spend another person's or organization's assets without authority.
- Trade validates both parties, stock, currency, price, capacity, and transfer permissions atomically.
- Production and consumption respect recipes, inputs, facilities, time, and available stock.
- Recurring income and expenses occur only under configured schedules and do not duplicate during catch-up.
- Prices and offers remain within the setting's configured economic rules.
- Debt, interest, default, bankruptcy, and inheritance follow explicit rules rather than AI improvisation.
- NPC economic decisions use only knowledge actually acquired.
- Separate game instances do not share economic state without an authorized transfer.
- AI cannot directly change balances, inventory, ownership, or transaction history.
- Economic simulation remains bounded under free-tier resource limits without fabricating completed activity.

This defines the NPC and faction economy contract. Economic schemas, ledger implementation, market/pricing engine, production and consumption rules, transaction UI, and autonomous economic scheduling remain implementation work.


## 33. Autonomous factions, organizations, and political development

**Decision:** D — full autonomous political and organizational system. NPCs and groups may establish, govern, expand, merge, split, ally, compete, fight, reform, or dissolve organizations, including institutions and states, when supported by population, leadership, resources, legitimacy, authority, economy, military capacity, information, and scenario rules. Organizational and political changes are causal world events, not narrative conveniences.

### Organization types and scale

Support data-driven organization categories and scales, including:
- small groups: adventuring parties, mercenary bands, caravans, gangs, crews, and local associations;
- medium organizations: merchant houses, guilds, religious communities, criminal networks, unions, companies, and local governing bodies;
- large powers: states, kingdoms, empires, military alliances, multinational commercial organizations, and religious polities;
- specialized organizations: secret societies, magical schools, research institutions, intelligence networks, and other setting-defined bodies.

Organization type is descriptive and does not automatically grant capabilities. Every organization must have explicit scope, membership rules, leadership, resources, authority, and permitted actions.

### Organization identity and governance data

Each organization may maintain:
- stable identity, type, founding event, history, purpose, values, doctrine, and public/private status;
- membership roster, roles, ranks, recruitment rules, obligations, rights, loyalty, and departure/expulsion rules;
- leadership structure, succession rules, decision procedures, internal factions, checks, and delegated authority;
- assets, treasury, inventory, property, facilities, territory, supply lines, debts, and economic activity;
- military/security capacity, personnel, equipment, command structure, readiness, and logistical constraints;
- laws, policies, contracts, customs, jurisdiction, enforcement capacity, and legitimacy where applicable;
- relationships with other organizations, treaties, rivalries, conflicts, dependencies, and diplomatic channels;
- goals, plans, threats, opportunities, current projects, and internal/external constraints.

### Founding, growth, and dissolution

- Creating an organization requires a valid founding actor or coalition, a plausible purpose, sufficient prerequisites, and an authorized founding event.
- Recruitment requires eligible candidates, actual contact or access, consent or valid coercive rules, available positions/resources, and a recorded membership event.
- Growth requires time, members, leadership capacity, infrastructure, funding, supplies, territory/access, and other setting-specific prerequisites.
- Expansion or territorial control requires a valid mechanism such as settlement, agreement, purchase, conquest, recognition, or another explicit world rule. Merely declaring ownership does not establish control.
- Mergers, splits, defections, schisms, coups, leadership changes, reforms, and dissolution require explicit actors, motives, authority or force, prerequisites, affected members/assets, and committed causal events.
- An organization cannot grow without limit. Population, administration, communication, logistics, legitimacy, and resource constraints must be modeled.
- AI may propose organization creation or change, but it cannot commit major organization or public-world changes without the existing approval tier.

### Political and inter-organizational behavior

Organizations may pursue diplomacy, trade, recruitment, intelligence gathering, territorial expansion, legal reform, sanctions, sabotage, rebellion, warfare, or other setting-supported actions. Each action must be evaluated against:
- leadership goals, internal decision rules, member support, factional opposition, and legitimacy;
- available finances, personnel, equipment, supply, infrastructure, and logistical reach;
- information actually acquired by relevant decision-makers;
- diplomatic relationships, treaties, obligations, laws, and recognized authority;
- geography, travel time, communication delay, terrain, and other operational constraints;
- expected risks, opportunity costs, and the organization's established values and strategy.

A leader's personal wishes do not automatically represent an organization's decision. Validate who has authority to propose, approve, order, execute, or veto each action. Internal dissent and factional conflict may affect outcomes when supported by member interests, information, and governance rules.

### Conflict, military action, and territorial control

- Military mobilization, deployment, combat, occupation, and conquest use the same authoritative time, resource, movement, detection, combat, and event systems as other world actions.
- War consumes actual personnel, supplies, equipment, money, time, and political capital. Losses, desertion, damage, casualties, and territorial changes require committed events.
- A declaration of war does not itself mean an army has mobilized, arrived, won, or occupied territory.
- Control, sovereignty, occupation, influence, and claimed territory are distinct state concepts and must not be conflated.
- Nonmilitary conflict such as sanctions, strikes, embargoes, legal challenges, propaganda, or espionage requires appropriate capabilities, authority, resources, and information paths.
- Organizations cannot automatically know an opponent's plans, hidden assets, or private communications.

### NPC membership, identity, and agency

- NPC membership and loyalty are explicit individual relationships with roles, obligations, benefits, and history.
- Membership does not erase an NPC's personality, personal goals, relationships, boundaries, or ability to disagree, defect, resign, or resist under applicable rules.
- Recruitment and coercion follow the established social interaction, consent, authority, and information rules.
- NPCs do not automatically obey leaders if the order exceeds their knowledge, capability, authority, values, or hard boundaries. Organization policy and disciplinary mechanisms must be explicit.
- Organization membership does not grant members access to all organizational information or assets; permissions are role- and need-specific.

### Information, instance scope, and public-world authorization

- Organization knowledge is not globally shared. Each member and decision-maker receives information only through actual meetings, reports, communications, records, or other validated acquisition paths.
- Faction-level knowledge must be represented through explicit reports or authorized shared records with provenance; membership alone does not grant omniscience.
- Organization state and political outcomes belong to the scenario instance by default. Parallel runs do not share mutable leadership, membership, territory, assets, wars, or treaties.
- Cross-instance publication or shared-world changes require explicit world GM/admin approval under the existing approval tiers.
- Authored immutable scenario facts, protected characters, fixed events, and world boundaries remain authoritative. AI cannot silently rewrite them through autonomous political simulation.

### Simulation cost, event integrity, and safeguards

- Use deterministic rules and event-driven evaluation for routine membership, resource, and governance transitions. Reserve AI reasoning for strategic choices, negotiation, and complex NPC motivations.
- Simulate organizations by importance tier and bound active plans, population, action frequency, and offline catch-up.
- If resource limits are reached, defer or simplify nonessential background politics; do not fabricate a completed coup, battle, treaty, election, or territorial change.
- Every consequential organizational action follows proposal → authority and prerequisite validation → resource reservation/consumption → atomic event commit → audit/projection.
- AI cannot directly modify membership, assets, leadership, law, territory, war status, or public-world canon.
- Committed history is corrected only through authorized compensating events, never silent rewriting.

### Required validation tests

- Organizations cannot be founded, expanded, or dissolved without valid prerequisites and committed events.
- Recruitment and membership changes record consent/authority, role, obligations, and effective time.
- Leaders cannot issue actions outside their delegated authority.
- Organization decisions account for governance, member interests, resources, and internal opposition.
- Assets and information are accessible only to authorized members.
- Wars and territorial changes require actual mobilization, logistics, time, and validated outcomes.
- A declaration, plan, or claim is not mistaken for an executed action or actual control.
- Parallel instances maintain independent organization and political histories.
- Cross-instance/public-world changes require explicit authorization.
- Resource limits cannot cause fabricated or duplicate political events.
- AI cannot bypass scenario canon, approval tiers, or the authoritative event pipeline.

This defines the autonomous organization and political-world contract. Organization schemas, governance and authority engine, diplomacy, recruitment, military logistics, territorial control, and strategic simulation remain implementation work.


## 34. Full tactical combat decision AI for NPCs

NPC combat uses a full tactical decision system. NPCs evaluate battlefield state and select actions autonomously rather than following a fixed attack script. The AI may formulate and revise tactics, but it is not an authority over game mechanics.

### 34.1 Tactical evaluation
- Evaluate positions, movement distance, line of sight, obstacles, cover, elevation, terrain hazards, persistent spell areas, and valid paths using authoritative map state.
- Evaluate the NPC's own HP, MP, statuses, skills, spells, cooldowns, equipment, consumables, action economy, role, and available resources.
- Evaluate allies, known enemies, visible or otherwise legitimately acquired intelligence, threats, objectives, formation, and team composition.
- Select and prioritize valid actions such as attack, defend, reposition, retreat, pursue, flank, protect, rescue, control, support, regroup, negotiate, or call for assistance when the NPC has the ability and authority to do so.
- Consider morale, fear, loyalty, personality, hard boundaries, discipline, command structure, mission priorities, and willingness to accept risk.
- Reassess after meaningful state changes, failed actions, new legitimately acquired information, casualties, changed objectives, or invalidated plans.

### 34.2 Tactical roles and coordination
- NPCs may have roles such as tank, damage dealer, healer, controller, scout, support, commander, or specialist. Roles guide priorities but do not force identical behavior across NPCs.
- Groups may coordinate target priorities, formation, protection, focus fire, retreat, rescue, and resource use only when the participants have a valid communication or command path and sufficient knowledge.
- Command authority, obedience, discipline, and dissent follow each NPC's identity, relationships, organization rules, and established personality. Membership alone does not grant every member command authority or shared knowledge.
- NPCs may make imperfect decisions, disagree, panic, withdraw, disobey, or pursue personal objectives when supported by their personality, morale, knowledge, and circumstances.

### 34.3 Strict information and fairness boundaries
- Each NPC's tactical context must be filtered through that NPC's own authorized knowledge and perception before AI reasoning.
- The AI must not use player-only hidden information, unrevealed map layers, unseen units, secret character statistics, or GM-only facts unless that NPC has a valid acquisition path.
- Perception checks and acquisition of new combat information are resolved by the rules engine. A tactical hypothesis is not automatically confirmed fact.
- NPCs may infer or estimate only from evidence they actually possess; uncertainty must remain explicit.

### 34.4 Rules-engine authority
- The AI proposes an action and its legal parameters; the authoritative rules engine validates action economy, movement, pathing, range, line of sight, target legality, resource costs, cooldowns, hit resolution, damage, saves, status effects, and all mechanical outcomes.
- The client or AI cannot submit authoritative damage, hit results, success, costs, extra actions, or altered skill effects.
- NPCs may use only abilities, equipment, resources, permissions, and actions present in authoritative character and world data and available under current conditions.
- The AI cannot invent abilities, modify difficulty, grant bonuses, bypass restrictions, or alter the rules to make a tactic succeed.
- All accepted actions pass through the established command validation, state-version, atomic event, idempotency, and audit pipeline.

### 34.5 Decision quality, performance, and fallback
- Tactical reasoning should use bounded decision cycles, configurable evaluation depth, and deterministic rule validation; expensive long-horizon planning must not block core combat resolution.
- NPC intelligence tiers may vary by configured profile, training, experience, role, and available information, without granting hidden mechanical bonuses unless explicitly defined in game data.
- When context is incomplete, the AI must choose a conservative legal action or request GM adjudication rather than invent missing facts.
- If AI reasoning is unavailable, the system falls back to configured deterministic behavior or GM/manual control. The fallback must obey the same rules engine.
- Tactical decisions and resulting actions must be traceable in logs sufficiently for GM review and debugging.


## 35. Full NPC character progression and development

NPCs use a complete character progression system comparable in structure to player-character development. Each NPC may develop over time through lived experience, training, education, work, research, combat, mentorship, and other valid activities. Progression is governed by authoritative character rules and world simulation, not by unconstrained AI decisions.

### 35.1 Progression domains
- Experience and advancement: NPCs may earn progression through eligible encounters, work, study, exploration, training, research, and other configured activities. Awards and advancement thresholds are defined by game rules.
- Attributes and derived statistics: attributes and derived values may increase, decrease, or change only through defined progression, aging, injury, condition, or other authorized mechanics.
- Skills and proficiencies: NPCs may learn, practice, improve, specialize, or lose proficiency through valid instruction, sources, practice, prerequisites, time, and resource costs.
- Classes, professions, and specializations: NPCs may enter, advance within, change, or leave career paths when their prerequisites, training, opportunities, and any required approvals are satisfied.
- Abilities and breakthroughs: advanced abilities or breakthroughs require explicit prerequisites, costs, risks, training or discovery paths, and rules-engine resolution. AI cannot grant exceptional powers merely for narrative convenience.
- Physical and mental development: aging, disability, injury, recovery, trauma, education, and life events may affect capabilities when supported by explicit rules and recorded events.

### 35.2 Individual development paths
- Each NPC's development is shaped by their established aptitude, attributes, personality, goals, resources, opportunities, education, mentors, relationships, occupation, and actual experiences.
- NPCs with the same template or profession must not automatically receive identical progression. Templates establish valid starting structures and constraints, not a predetermined shared life path.
- Development choices should remain consistent with the NPC's motivations, knowledge, values, boundaries, and circumstances. NPCs may refuse training, change goals, abandon a career, or pursue unconventional paths when justified.
- Training quality, access to facilities, teachers, materials, time, finances, safety, and competing obligations affect development according to configured rules.

### 35.3 Eligibility, costs, and validation
- Every progression change must identify its cause, prerequisites, required time, resource costs, risks, and applicable rule or advancement table.
- Experience, currency, items, training resources, knowledge, skill ranks, attributes, and class changes must not be created or altered outside authorized mechanics.
- Learning requires a valid source or method. An NPC cannot learn a technique, spell, language, or specialized knowledge without a permitted acquisition path.
- Class changes, specialization, attribute advancement, and breakthroughs must pass the same authoritative prerequisites and validations applied to player characters, unless a distinct NPC rule is explicitly configured.
- The AI may recommend a progression plan, but the rules engine validates eligibility and calculates all mechanical outcomes.

### 35.4 Aging, injury, and decline
- NPC aging follows the species, setting, and world-time rules configured for the relevant instance or persistent world.
- Age-related changes, injuries, illness, exhaustion, disability, and recovery must use explicit mechanics; they must not be applied arbitrarily for dramatic effect.
- Decline is not inevitable at every age. Its onset, severity, reversibility, and interaction with training or treatment are determined by the configured rules.
- Death, retirement, succession, inheritance, and transfer of responsibilities remain separate events with their own authorization and consequences.

### 35.5 Simulation, persistence, and audit
- NPC progression is integrated with the established simulation tiers and instance clock. Important NPCs may receive detailed progression updates; background NPCs use bounded, lower-cost simulation without inventing unrecorded advancement.
- Offline progression occurs only when the relevant world or instance time policy permits it. Catch-up processing must be bounded and idempotent.
- Each progression event records the NPC, prior and resulting state, cause, source, time, costs, rule version, validation result, and authorizing actor or system.
- Changes are committed through the established command validation and atomic event pipeline. Historical progression events are immutable; corrections require authorized compensating events.
- NPC progression remains isolated between instances unless an explicit, authorized persistent-world transfer or publication event permits otherwise.


## 36. Full NPC psychological and emotional simulation

Each NPC has an individual psychological and emotional model. The model represents more than a single approval score: it tracks short-term emotions, longer-term affective states, needs, attachments, values, self-concept, stress, and psychologically significant experiences. These states influence decisions only through defined, explainable behavior rules and do not override authoritative mechanics or the NPC's established agency.

### 36.1 Psychological dimensions
- Basic emotions may include joy, anger, sadness, fear, disgust, surprise, and other setting-appropriate states.
- Psychological needs may include safety, belonging, recognition, autonomy, achievement, intimacy, purpose, stability, and power. Each NPC has individual priorities and unmet needs.
- Complex emotions and attachments may include affection, love, jealousy, hatred, guilt, shame, loneliness, admiration, resentment, grief, and gratitude.
- Mental condition may track stress, anxiety, confidence, hope, fatigue, resilience, trauma, and recovery where supported by the setting and rules.
- Self-concept may include identity, perceived competence, personal values, life purpose, and the NPC's understanding of their place in the world.
- Moral and value conflicts may arise when duty, belief, self-interest, relationships, fear, and personal boundaries conflict.

### 36.2 Distinct state layers
- Momentary emotion, medium-term mood, persistent psychological condition, enduring personality, and core values are separate layers with different update rates and persistence.
- A temporary emotional reaction must not silently rewrite personality, values, memories, or long-term relationships.
- Enduring psychological changes require meaningful causes, a plausible process, sufficient time where appropriate, and traceable events.
- Psychological states may be uncertain, internally conflicting, or only partially understood by the NPC. The AI must not claim perfect self-awareness where the character would not have it.

### 36.3 Relationship and attachment model
- Affection, trust, respect, intimacy, dependence, loyalty, fear, resentment, attraction, and obligation are distinct relationship dimensions; they must not collapse into one universal relationship score.
- Relationship states are directional and individual. Two NPCs may interpret the same relationship differently.
- Gifts, money, persuasion, rescue, threats, shared experiences, betrayal, and time may influence relationships only in ways consistent with the NPC's personality, needs, values, context, and actual knowledge.
- Romantic love, sexual or intimate interest, friendship, familial attachment, and loyalty must never be inferred automatically from friendliness, gratitude, a successful social check, or repeated player requests.
- NPCs may initiate, accept, reject, renegotiate, pause, or end relationships according to their own motives, boundaries, and circumstances. The player retains control over their own character's feelings, consent, and actions.
- Relationship commitments and significant changes must be recorded with involved parties, conditions, scope, time, evidence, and current status.

### 36.4 Stress, trauma, and recovery
- Stress and trauma may arise from events the NPC actually experiences or learns about through a valid information path. The model must not assign trauma based on events the NPC could not know or experience.
- Responses may include avoidance, vigilance, grief, anger, withdrawal, coping strategies, seeking support, or other individualized reactions; no single response is mandatory for all NPCs.
- Recovery requires plausible time, safety, support, treatment, coping, or other setting-defined conditions. A single conversation or successful social check cannot automatically erase a persistent condition.
- Psychological conditions must not be used as arbitrary punishment or as a hidden means to force a predetermined plot outcome.
- Where mechanics affect rolls, actions, or capabilities, those effects must be explicitly defined and resolved by the rules engine. Narrative psychology alone cannot create hidden penalties or bonuses.

### 36.5 Autonomy, boundaries, and consistency
- Psychological needs and emotions influence NPC decisions but do not make NPCs automatically compliant with player requests.
- Hard boundaries, personal values, duties, and established identity remain meaningful even under affection, fear, pressure, or persuasion.
- NPCs may experience conflicting feelings and still choose an action consistent with their priorities, responsibilities, or boundaries.
- The AI must not manufacture affection, obsession, loyalty, forgiveness, or hostility merely to flatter the player or force dramatic tension.
- When psychological data is incomplete, the AI must avoid asserting unsupported diagnoses, motives, or deep feelings; it should use conservative behavior consistent with known character information.

### 36.6 Persistence, privacy, and audit
- Significant emotional and psychological changes are recorded with cause, source event, time, involved parties, confidence, and persistence scope.
- NPC memories of emotional events remain subject to the established knowledge-provenance rules; an NPC cannot emotionally react to private events they neither experienced nor validly learned about.
- Psychological memory and relationship state follow the established instance and persistent-world boundaries. Cross-instance transfer requires explicit authorization.
- AI may propose interpretations or state updates, but any mechanical consequence must pass through the rules engine and event pipeline. Authorized GM review and correction remain available with audit history.


## 37. Full NPC daily life and routine simulation

NPCs have persistent daily lives and schedules rather than existing only when a player is nearby. Their routines are simulated according to the authoritative instance or world clock, their individual circumstances, available resources, and configured simulation tier. Daily-life simulation must remain consistent with NPC autonomy, knowledge provenance, personality, psychological state, progression, economy, faction membership, and world events.

### 37.1 Individual life profiles
- Each NPC may have a residence, household, family responsibilities, possessions, living conditions, occupation, workplace, duties, income, work schedule, rest days, and personal commitments.
- Daily needs may include food, water, sleep, rest, hygiene, health care, safety, and other setting-appropriate requirements.
- Personal activities may include hobbies, entertainment, exercise, reading, study, religious or cultural practices, and other interests supported by the NPC's identity and circumstances.
- Social routines may include visiting family or friends, attending gatherings, maintaining relationships, making appointments, and participating in community activities.
- Schedules and priorities are individual. NPCs with the same occupation or household role do not automatically share identical routines.

### 37.2 Dynamic schedules and autonomous choices
- Routines are plans, not immutable scripts. NPCs may change, delay, cancel, or abandon activities in response to needs, opportunities, emergencies, obligations, weather, local conditions, economic changes, and events they legitimately know about.
- NPCs evaluate competing needs and commitments according to their personality, goals, duties, relationships, health, resources, and current circumstances.
- NPCs may make mistakes, be late, forget, refuse, improvise, or choose conflicting priorities where consistent with their capabilities and psychological model.
- Travel and attendance require feasible routes, time, permissions, transport, and resources. A scheduled destination does not mean the NPC has arrived.
- NPCs cannot react to private or hidden events without direct experience or a valid information acquisition path.

### 37.3 Needs and consequences
- Needs such as hunger, thirst, sleep, health, safety, and social contact may change over time according to explicit setting rules and individual physiology.
- Unmet needs may affect behavior and, only where defined, mechanical condition or performance. The AI cannot invent hidden penalties or bonuses.
- Food, lodging, medical care, transport, leisure, and other activities consume resources or require access according to the established economy and world rules.
- Work attendance, wages, employment changes, household expenses, and personal property must reconcile with the authoritative economic ledger.
- Illness, injury, unemployment, crime, disaster, conflict, and other disruptions produce consequences only through valid events and applicable rules.

### 37.4 World time and simulation tiers
- Daily-life simulation uses the established instance clock and offline time policy. Real-world elapsed time does not automatically advance a paused game world.
- Important NPCs may receive detailed schedule and decision simulation; ordinary NPCs use event-triggered or bounded periodic updates; background populations use lower-cost aggregate or deterministic simulation where individual detail is unnecessary.
- Catch-up processing must be bounded, resumable, and idempotent. Reprocessing the same time interval must not duplicate meals, wages, travel, purchases, appointments, or other effects.
- When simulation budgets are constrained, preserve authoritative state and essential consequences while reducing background detail or update frequency. Do not fabricate unprocessed events.
- Player proximity may trigger richer presentation or decision evaluation, but must not retroactively create arbitrary daily events that contradict the recorded timeline.

### 37.5 Event, knowledge, and persistence integrity
- Significant daily-life actions and consequences are committed through the established command validation, rules engine, atomic event pipeline, and audit system.
- Each consequential activity records its actor, time, location, cause, relevant resources, outcome, and applicable rule. Purely cosmetic routine details may be summarized without creating unnecessary mechanical events.
- NPC whereabouts, schedules, conversations, and activities are not automatically public knowledge. Other NPCs learn them only through valid observation, communication, records, or investigation paths.
- Daily routines and personal-life state follow instance isolation and persistent-world lineage rules. Cross-instance transfer requires explicit authorization.
- The system must distinguish planned, in-progress, completed, interrupted, failed, and cancelled activities; a plan is never treated as proof that an action occurred.


## 38. Full autonomous NPC exploration and travel

NPCs may independently travel, explore, migrate, conduct expeditions, and establish new settlements or outposts when these actions are consistent with their goals, knowledge, abilities, resources, obligations, and the world's geography and rules. Travel is a real sequence of world actions, not an instantaneous narrative transition.

### 38.1 Travel and exploration activities
- NPCs may travel between settlements, cities, regions, countries, and other world locations that are reachable under the setting's rules.
- Exploration targets may include wilderness, ruins, caves, dungeons, dangerous zones, undiscovered routes, resource sites, and special or anomalous regions.
- Commercial travel may seek markets, suppliers, customers, trade routes, and business opportunities, subject to the established economy and faction rules.
- NPCs may migrate, relocate, settle, establish camps, or build permanent outposts when they possess the required permissions, resources, labor, and practical means.
- NPCs may invite or organize other NPCs into parties, caravans, expeditions, escort groups, or other travel organizations. Participation requires each member's own motivation, consent or applicable authority, and feasible capability.
- NPCs may discover locations, routes, resources, hazards, and other points of interest through actual exploration and valid information acquisition.

### 38.2 Knowledge and destination discovery
- An NPC may plan a journey only to a destination they know about or can reasonably identify through a valid source, map, guide, rumor, communication, or investigation.
- Rumors, maps, and reports retain their provenance, confidence, age, and possible inaccuracies. Possessing a rumor does not make its claims objectively true.
- NPCs cannot navigate to unknown coordinates or secret locations merely because the AI or GM context contains them.
- A destination's existence, route, entrance, current condition, and hazards must be revealed through the NPC's own valid knowledge path or discovered during travel.
- Newly discovered information is recorded for the discovering NPC or actual recipients of a report; it is not automatically shared with companions, factions, or the world.

### 38.3 Feasibility, route planning, and travel costs
- Travel planning evaluates distance, terrain, passability, transport, travel speed, weather, season, time, food, water, currency, equipment, health, fatigue, encumbrance, permissions, and available guides or support as applicable.
- Routes must use authoritative map and world data. Blocked, unknown, dangerous, or restricted routes must be treated according to their actual recorded state and the NPC's knowledge.
- Travel consumes time and resources according to explicit rules. Wages, purchases, supplies, transport fees, lodging, repairs, and losses must reconcile with the authoritative economy.
- Travel plans distinguish intended route, current position, progress, estimated arrival, actual arrival, detours, delays, and abandonment. A planned arrival is not proof of arrival.
- Different travel modes, including walking, riding, caravans, ships, and setting-specific transportation, require the corresponding available capability, vehicle, infrastructure, and permissions.

### 38.4 Encounters, danger, and consequences
- NPCs may become lost, delayed, injured, ill, attacked, captured, robbed, separated, or forced to retreat when supported by world conditions and applicable resolution rules.
- Encounters and hazards are resolved using the same authoritative mechanics as other gameplay. AI cannot invent outcomes, resources, enemies, rewards, or safe passage.
- NPCs may adapt routes, seek shelter, request assistance, negotiate passage, abandon an expedition, or continue despite danger according to their personality, objectives, capabilities, and information.
- Discovery, resource gathering, settlement, construction, and territorial control require actual actions, time, labor, permissions, and costs.
- Travel and exploration can trigger faction, economic, political, social, and personal consequences, but only through valid events and authorized world rules.

### 38.5 Simulation, persistence, and world boundaries
- Travel advances according to the established instance or persistent-world clock and offline simulation policy. Catch-up is bounded, resumable, and idempotent.
- NPCs may be simulated at different levels of detail according to importance, distance, and system budget, but authoritative location, elapsed time, resource costs, and consequential events must remain consistent.
- NPC location and travel history are not automatically known to other NPCs. Tracking, reporting, sightings, and communication require valid information paths.
- Instance travel boundaries and cross-world transitions must follow explicit scenario and world permissions. A transition between isolated instances or worlds requires an authorized transfer event; it cannot be inferred from ordinary travel.
- Every consequential travel action, discovery, encounter, settlement, and transfer is recorded through the established event pipeline with provenance and audit history.


## 39. Full legal, judicial, and criminal ecosystem

Each setting may operate a complete legal and criminal ecosystem. Laws, enforcement, courts, punishment, criminal networks, corruption, and underground economies are part of the simulated world and affect NPCs, factions, players, and political entities. Legal systems are jurisdiction-specific and must be defined by scenario or world data; AI must not invent binding laws or legal outcomes.

### 39.1 Jurisdictions and legal authority
- A jurisdiction may define laws, regulations, customs, religious or institutional rules, prohibited conduct, procedures, penalties, rights, and exceptions.
- Jurisdictions may include settlements, cities, territories, states, empires, organizations, religious authorities, military zones, or other setting-defined entities.
- The system records which authority has legitimate jurisdiction, enforcement powers, arrest authority, investigative authority, judicial authority, and appeal or pardon powers.
- Different legal treatment based on status, class, citizenship, faction, species, or office is permitted only when explicitly established by setting rules; it must not be improvised by AI.
- Conflicts between overlapping jurisdictions follow explicit priority, treaty, extradition, or dispute-resolution rules. If no applicable rule exists, the AI requests authorized GM adjudication.

### 39.2 Law enforcement and criminal procedure
- Law enforcement may include guards, police, investigators, military authorities, inspectors, courts, prisons, and other setting-specific institutions.
- Procedures may cover complaints, incident reports, investigation, evidence collection, witness interviews, suspect identification, search, seizure, arrest, detention, charging, trial, sentencing, appeal, parole, pardon, and release.
- Each action requires an authorized actor, legal basis, jurisdiction, procedural conditions, and any required evidence or approval.
- Arrest, detention, search, seizure, and use of force must follow the applicable jurisdiction's rules. The AI cannot grant authorities unlimited powers.
- Case records distinguish allegation, lead, suspicion, corroborated evidence, admissible evidence, finding, verdict, sentence, and final disposition.
- Defendants may have counsel, defense procedures, hearings, appeals, or other protections where the setting's law provides them.

### 39.3 Evidence, information, and due process
- Criminal events do not automatically become known to authorities, witnesses, victims, relatives, factions, or the public.
- Every discovery, witness account, report, physical trace, document, communication, and forensic conclusion requires a valid acquisition path and provenance.
- Evidence records identify source, collector, time, location, chain of custody, integrity, reliability, relevance, and whether it is disputed or compromised.
- The system distinguishes an actual event from what a witness believes, what an investigator suspects, what a report alleges, and what a court has established.
- Discovering a body establishes only facts supported by the discovery and examination; it does not automatically reveal the killer, motive, or circumstances.
- A lack of evidence is not proof that an event did not occur. A rumor, accusation, wanted notice, or repeated claim is not automatically true.
- NPC knowledge of crimes, investigations, identities, and case progress follows the established per-NPC information acquisition and propagation rules.

### 39.4 Criminal activity and underground networks
- NPCs may commit crimes, organize criminal groups, operate black markets, traffic goods, smuggle, steal, defraud, extort, kidnap, assassinate, fence stolen property, sell information, or participate in other setting-appropriate illegal activity.
- Criminal organizations may have leadership, membership, territory, resources, internal rules, rivalries, alliances, recruitment, discipline, corruption, and succession.
- Criminal operations require actual participants, capabilities, resources, logistics, locations, time, and valid knowledge. The AI cannot create illicit goods, money, evidence, or personnel without authorized mechanics.
- Criminal networks may compete, cooperate, betray one another, conceal identities, destroy or fabricate evidence, bribe officials, evade capture, or negotiate protection, subject to feasibility and rules.
- Black markets and illegal transactions use the same authoritative ownership, inventory, currency, pricing, and transaction ledger as the rest of the economy. Illegality does not bypass resource conservation.

### 39.5 Corruption, political interference, and injustice
- Corruption, bribery, abuse of office, selective enforcement, political pressure, wrongful accusation, wrongful arrest, biased proceedings, and unjust outcomes may exist when supported by setting data, actors, motives, resources, and events.
- Such behavior must not be assumed merely because an NPC holds a particular office or belongs to a faction.
- Bribes, coercion, influence, and political intervention require actual offers, participants, communication paths, resources, authority, and plausible consequences.
- Officials and institutions retain individual and organizational motives, limits, oversight, rivalries, and risks. Not every official is corrupt, and corruption does not guarantee success.
- Wrongful convictions, miscarriages of justice, and abuse may be challenged or corrected only through valid procedures, evidence, events, or authorized intervention.

### 39.6 Consequences and persistence
- Legal and criminal consequences may include fines, confiscation, imprisonment, forced labor, exile, loss of status, restrictions, restitution, retaliation, reputation changes, or other explicitly defined outcomes.
- Consequences must be calculated and applied by authoritative rules and committed through the event pipeline; AI cannot invent punishments or alter character resources directly.
- Wanted status, warrants, charges, convictions, sentences, and criminal records have explicit scope, issuing authority, validity, publication path, and expiration or cancellation conditions.
- Cross-jurisdiction pursuit, extradition, and information sharing require applicable law, agreements, actual communications, or other valid transfer paths.
- Legal status and criminal knowledge are not universally shared. An NPC or faction learns of a case only through a valid information path.
- All consequential legal, investigative, and criminal actions are auditable. Corrections to committed records require authorized compensating events rather than silent history edits.


## 40. Full education, knowledge transmission, and civilization development system

The world supports persistent systems for education, knowledge preservation, research, technical development, and intergenerational transmission. Knowledge and technology emerge through valid learning, observation, experimentation, collaboration, and historical continuity. AI must not grant NPCs or civilizations unsupported knowledge or inventions.

### 40.1 Education institutions and learning paths
- Education may occur through families, communities, apprenticeships, tutors, schools, academies, universities, military institutions, religious institutions, libraries, guilds, laboratories, and other setting-appropriate organizations.
- Educational systems may define admission requirements, curricula, teaching quality, costs, duration, credentials, restrictions, language of instruction, and access based on explicit world rules.
- Different regions, cultures, factions, and civilizations may develop distinct educational models, institutions, traditions, and areas of expertise.
- Individual NPC learning depends on aptitude, prior knowledge, language, access, time, resources, instruction quality, motivation, and personal circumstances.
- Credentials and professional qualifications require completion of their defined training or assessment path; attendance alone does not automatically grant mastery.

### 40.2 Knowledge domains and epistemic status
- Knowledge may cover language, history, mathematics, natural sciences, medicine, engineering, crafts, military theory, politics, religion, magic, and other setting-defined domains.
- The system distinguishes known and mastered knowledge, partially learned material, active research, hypotheses, disputed theories, verified findings, false beliefs, forgotten knowledge, and lost knowledge.
- Each knowledge record tracks its source, creator or discoverer where known, transmission history, evidence, verification status, access restrictions, language, time, and relevant version.
- A character's personal knowledge is separate from public, institutional, factional, and civilization-level archives. Access to an archive does not mean every member has read or understood its contents.
- Knowledge held by an institution or civilization is not automatically present in every member's personal memory.

### 40.3 Research, experimentation, and invention
- NPCs and institutions may formulate hypotheses, conduct research, perform experiments, test prototypes, publish findings, and improve existing methods.
- Research requires an identifiable question or objective, relevant prior knowledge, qualified participants, materials, tools, facilities, funding, time, and an appropriate method.
- Results may fail, remain inconclusive, be misinterpreted, cause accidents, or produce partial improvements. Success is not guaranteed by narrative intent.
- New technology, spells, techniques, or scientific principles must follow the setting's creation and approval rules. Research progress does not itself authorize a new mechanical ability or game rule.
- Any invention that changes mechanical capabilities, item definitions, spell effects, production recipes, or other authoritative game data requires the appropriate validation and approval before use.
- AI may propose research plans or candidate discoveries, but cannot declare an unverified hypothesis to be established fact or bypass content approval.

### 40.4 Preservation, teaching, and transmission
- Knowledge may be preserved in books, manuscripts, maps, oral traditions, artifacts, archives, libraries, institutional records, or other setting-appropriate media.
- Knowledge transmission requires an actual teaching, publication, translation, copying, communication, demonstration, or discovery path.
- Language barriers, literacy, censorship, secrecy, damaged records, copying errors, deliberate misinformation, and loss of institutions may affect transmission and fidelity.
- A student may misunderstand or incompletely learn material. Possessing a book or hearing a lecture does not automatically confer mastery.
- Knowledge may be forgotten, suppressed, destroyed, rediscovered, or become inaccessible through documented historical events and resource constraints.
- Secret, restricted, or proprietary knowledge remains subject to access permissions and the established per-NPC information provenance rules.

### 40.5 Cultural and civilization development
- Civilizations may develop distinct education systems, scholarly traditions, technologies, crafts, institutions, languages, and cultural practices over time.
- Development is influenced by population, resources, geography, trade, conflict, governance, infrastructure, environment, institutions, and contact with other societies.
- Knowledge and technology may spread through migration, trade, diplomacy, conquest, scholarship, espionage, or other valid channels, each with its own costs and consequences.
- War, disaster, persecution, institutional collapse, resource scarcity, and political decisions may interrupt education or destroy access to accumulated knowledge.
- Cultural and technological change must have traceable causes and a plausible timeline; the AI must not advance a civilization arbitrarily to satisfy a plot.

### 40.6 Authority, simulation, and audit
- NPC learning and institutional research integrate with the established daily-life, economy, progression, faction, travel, time, and simulation systems.
- Education and research consume actual time, labor, funding, materials, and institutional capacity according to authoritative rules.
- Personal learning records, institutional archives, and civilization-level knowledge remain distinct and are shared only through valid access and transmission paths.
- Cross-instance knowledge transfer follows the established instance isolation and explicit publication or transfer authorization rules.
- Mechanical consequences of learning, invention, or technological development are validated by the rules engine and committed through the event pipeline with provenance, rule version, and audit history.


## 41. Full culture, religion, and civilization identity system

The world supports evolving cultures, communities, languages, belief systems, religions, traditions, arts, philosophies, and religious institutions. Cultural and religious identity influences NPC life, social relationships, education, politics, law, economy, diplomacy, and conflict, but must not reduce individuals to stereotypes or override their personal agency.

### 41.1 Cultural identities and practices
- Civilizations, ethnic or cultural communities, regions, and social groups may have distinct histories, identities, languages, dialects, writing systems, customs, values, and traditions.
- Cultural practices may include food, clothing, family structures, marriage customs, etiquette, taboos, rites of passage, funerals, festivals, commemorations, and seasonal ceremonies.
- Cultural expression may include music, dance, literature, visual arts, architecture, crafts, oral traditions, folklore, games, and other forms supported by the setting.
- Philosophical and ethical traditions may shape ideas about duty, justice, authority, community, nature, life, death, and the meaning of existence.
- Individual NPCs may identify with, reinterpret, combine, question, or reject aspects of their inherited culture. Group identity does not determine every individual's beliefs or behavior.

### 41.2 Language and cultural transmission
- Languages and dialects may have documented vocabularies, scripts, grammar, registers, regional variations, and historical relationships.
- Language learning and comprehension follow the established education and knowledge acquisition rules. Shared cultural origin does not guarantee mutual intelligibility.
- Cultural practices spread through family, education, migration, trade, diplomacy, conquest, intermarriage, art, religion, and other valid transmission paths.
- Cultural records distinguish established traditions, regional variants, contested interpretations, revived practices, and newly emerging customs.
- Translation, adaptation, borrowing, and language change require plausible contact and time; AI must not silently rewrite established linguistic canon.

### 41.3 Religion and belief systems
- A religion or belief system may define its origin stories, cosmology, deities or objects of worship, doctrines, scriptures, moral teachings, rites, prohibitions, sacred places, and views of death or the afterlife.
- Religious organizations may include congregations, temples, churches, shrines, monasteries, priesthoods, hierarchies, orders, schools, and administrative institutions.
- Religious practice may include prayer, worship, sacrifice, pilgrimage, festivals, initiation, funerary rites, charity, teaching, and other setting-defined activities.
- Religious groups may possess property, income, expenses, personnel, political influence, internal rules, and relationships with other factions, all governed by the established economy and organization systems.
- NPC belief is individual and may be devout, uncertain, syncretic, reformist, skeptical, nonreligious, or changing. Membership or cultural background does not automatically prove personal faith.
- The existence of a religion or a claimed supernatural being does not by itself establish the objective truth of its doctrines. Metaphysical facts are determined by world canon and authorized evidence, not by NPC belief.

### 41.4 Religious diversity and historical change
- Religions may develop denominations, schools of interpretation, reform movements, schisms, heresies, revivals, missionary movements, and new traditions through traceable historical processes.
- Religious institutions may cooperate, compete, negotiate, expand, decline, lose authority, or change doctrine through legitimate organizational and political processes.
- Pilgrimage, conversion, missionary work, religious education, and the spread of doctrine require actual participants, routes, resources, time, and valid communication or teaching paths.
- Religious conflict, persecution, tolerance, syncretism, and interfaith dialogue may occur when supported by motives, institutions, resources, events, and the setting's legal and political conditions.
- No religion or denomination automatically represents every member's beliefs, and no group is inherently virtuous, evil, violent, or peaceful solely because of its label.

### 41.5 NPC identity, interaction, and social consequences
- An NPC's cultural and religious profile may include upbringing, self-identification, languages, practices, personal convictions, degree of observance, doubts, and changes over time.
- Reactions to customs, sacred objects, rituals, outsiders, and religious or cultural disputes depend on the NPC's actual knowledge, beliefs, personality, values, relationships, and circumstances.
- Cultural misunderstandings and religious disputes require a plausible cause; the AI must not assume hostility or agreement from group membership alone.
- Cultural and religious identity may affect social access, trust, education, law, politics, and faction relations only where explicit setting rules or established social practices support the effect.
- Conversion, loss of faith, cultural assimilation, revival, and identity change require a meaningful personal or social process and traceable events; they cannot be imposed merely to satisfy a plot.

### 41.6 Canon, knowledge, and simulation integrity
- Cultural and religious canon is versioned and scoped to the relevant world, region, group, or instance. New major doctrines, historical events, languages, and permanent cultural changes follow the established content approval rules.
- NPC knowledge of religious teachings, cultural practices, and historical claims follows the established per-NPC knowledge provenance rules. Public existence does not mean universal awareness or understanding.
- Education, economy, politics, law, daily life, travel, faction development, and world-time simulation must use consistent cultural and religious data where relevant.
- AI may generate ordinary local expressions or propose cultural developments within authorized templates, but cannot silently establish major world canon or mechanical supernatural effects.
- All consequential institutional, political, economic, or mechanical changes are validated and committed through the established event pipeline with provenance and audit history.


## 42. Full diplomacy and international relations system

The world supports persistent diplomatic relations among states, civilizations, factions, religious institutions, and other eligible organizations. International relations evolve through authorized representatives, political interests, history, resources, information, negotiations, agreements, conflicts, and verifiable events. AI cannot arbitrarily change diplomatic status or bind an organization without valid authority.

### 42.1 Diplomatic actors and authority
- Diplomatic actors may include heads of state, ministers, ambassadors, envoys, negotiators, military representatives, trade delegates, and authorized institutional officials.
- Every representative has an explicit identity, appointing authority, mandate, scope of authority, term, permitted commitments, and reporting obligations.
- Authority to discuss, negotiate, sign, ratify, execute, amend, or terminate an agreement may be separated. A representative cannot exercise powers not granted by the relevant organization's constitution, laws, or rules.
- Unauthorized statements or signatures do not automatically bind the represented organization. Their validity and consequences follow the organization's established procedures.
- Diplomatic communications require a real sender, recipient, channel, time, content, and feasible delivery path. Sending a message does not prove it was received, read, or accepted.

### 42.2 Negotiation and agreements
- Diplomatic processes may include negotiation, treaties, alliances, non-aggression pacts, ceasefires, peace settlements, trade agreements, border arrangements, extradition agreements, mutual defense, aid, reparations, and other setting-defined instruments.
- Proposals, counterproposals, provisional understandings, signed agreements, ratified treaties, active obligations, violations, suspensions, withdrawals, and terminations are distinct states.
- Each agreement records parties, representatives, authority, clauses, obligations, duration, territorial or jurisdictional scope, conditions, ratification requirements, enforcement mechanisms, and current status.
- Agreements may require approval by a ruler, cabinet, parliament, council, religious authority, faction leadership, or other institution as defined by the relevant political system.
- A treaty does not create resources, territory, troops, or infrastructure. Implementation requires actual authority, capacity, time, and resources.
- Breach, dispute, renegotiation, withdrawal, and enforcement follow the agreement's terms and applicable world rules.

### 42.3 International organizations and diplomatic institutions
- States and organizations may create or join alliances, councils, leagues, unions, trade bodies, arbitration institutions, and other international organizations.
- Each institution defines membership, representation, voting, decision thresholds, jurisdiction, funding, enforcement powers, and withdrawal procedures.
- Membership does not imply automatic agreement on every issue or unrestricted access to members' private information.
- Institutions may hold conferences, issue resolutions, mediate disputes, coordinate aid, impose authorized measures, or fail to reach consensus.
- Institutional decisions are valid only when adopted through the defined procedure and within the institution's actual authority.

### 42.4 Economic diplomacy and international pressure
- International relations may involve tariffs, quotas, trade privileges, embargoes, sanctions, asset restrictions, aid, loans, investment, resource agreements, and economic competition.
- Such measures must use the established economy, ownership, trade, and resource ledgers; they cannot create or destroy resources without an authorized transaction or defined rule.
- Economic pressure has consequences based on exposure, dependencies, alternatives, geography, enforcement capacity, and affected populations.
- Trade agreements and restrictions require feasible routes, counterparties, enforcement, and actual implementation. Declaring an embargo does not guarantee complete compliance.

### 42.5 Intelligence, espionage, and covert diplomacy
- Diplomatic actors may exchange intelligence, conduct authorized or covert missions, recruit sources, negotiate secretly, spread influence, or gather information where the setting permits.
- Covert activity requires actual agents, capabilities, resources, orders, access, time, and plausible operational paths.
- Intelligence remains subject to the strict per-NPC and per-organization knowledge provenance rules. A government, embassy, or alliance does not automatically know every member's discoveries or secret actions.
- Secret negotiations and covert operations are not automatically public. Discovery, exposure, attribution, and public disclosure require valid evidence and transmission paths.
- AI cannot reveal hidden player or GM information to diplomatic actors merely because that information exists in broader context.

### 42.6 Disputes, crises, and armed conflict
- International disputes may concern borders, resources, trade, ideology, religion, security, succession, treaties, migration, or historical grievances.
- Responses may include protests, mediation, arbitration, negotiations, sanctions, mobilization, deterrence, covert support, proxy conflicts, limited war, or full-scale war where supported by authority and rules.
- Declarations of war, mobilization, troop movement, logistics, occupation, ceasefires, and peace agreements are separate events with their own prerequisites and consequences.
- Military action requires command authority, personnel, equipment, supplies, routes, time, and valid operational capacity. Diplomatic hostility does not create an instantly deployed army.
- Third-party intervention, mediation, neutrality, or support requires actual actors, motives, resources, and feasible channels.

### 42.7 Dynamic relations, simulation, and audit
- Diplomatic relations may track trust, hostility, cooperation, dependency, disputes, obligations, public posture, and confidential channels as distinct dimensions rather than a single universal score.
- Relations evolve through recorded actions, historical events, leadership changes, domestic politics, economic conditions, public opinion, and verified information.
- A change of ruler or government does not automatically erase treaties or obligations; continuity, succession, repudiation, and recognition follow the relevant constitutional and international rules.
- Diplomatic simulation uses the established world clock and simulation tiers. Important negotiations and crises may receive detailed updates; background relations use bounded updates without inventing completed events.
- All consequential diplomatic actions, agreements, ratifications, violations, sanctions, and conflict transitions are validated and committed through the event pipeline with provenance, authority, rule version, and audit history.
- Cross-instance or cross-world diplomatic effects require explicit authorization under the established world and instance boundary rules.


## 43. Full natural environment and ecosystem simulation

The world supports a causally grounded natural environment simulation covering climate, weather, geology, hydrology, soil, vegetation, wildlife, ecological relationships, natural hazards, pollution, resource regeneration, and long-term biological adaptation. Environmental change affects settlements, NPC life, agriculture, economy, travel, health, conflict, and civilization, but must follow world rules, available data, time, and plausible causal processes.

### 43.1 Climate, weather, and seasons
- Regions may define climate zones, seasonal cycles, temperature ranges, precipitation, humidity, wind patterns, and other relevant atmospheric properties.
- Weather changes over time according to regional climate rules, season, geography, and authorized world events.
- Local weather may differ from regional forecasts and must be scoped by location and time.
- Extreme weather and long-term climate shifts require appropriate environmental conditions and causal history; AI cannot introduce arbitrary weather solely to force a scene.
- Forecasts represent estimates based on available knowledge, not guaranteed future facts.

### 43.2 Geology, terrain, and hydrology
- The world may model geological structures and processes such as mountains, plains, caves, erosion, sedimentation, earthquakes, volcanic activity, and terrain formation.
- Water systems may include rivers, lakes, wetlands, groundwater, watersheds, currents, seasonal flow, floods, and droughts.
- Changes to terrain and water systems require appropriate causes, scale, and time. Large geological changes cannot occur instantly without a defined exceptional mechanism.
- Water availability, quality, and access affect settlements, agriculture, health, travel, and industry according to the relevant rules.

### 43.3 Soil, vegetation, and plant life
- Soil may track properties such as fertility, moisture, composition, erosion, contamination, and regeneration where relevant to gameplay.
- Plant communities may include forests, grasslands, wetlands, deserts, crops, and setting-specific flora with habitat, growth, reproduction, and resource requirements.
- Vegetation changes depend on climate, soil, water, species, disturbance, harvesting, disease, and time.
- Farming and harvesting use the established resource and economy systems. Crops and wild resources cannot be generated without valid growth conditions and elapsed time.

### 43.4 Wildlife and ecological relationships
- Animal populations may have species, habitats, population estimates, reproduction, mortality, migration, food requirements, predators, prey, competition, and disease.
- Ecological relationships may include producers, herbivores, predators, scavengers, decomposers, parasites, and other setting-appropriate roles.
- Population changes depend on habitat capacity, food availability, climate, predation, disease, hunting, migration, and other defined pressures.
- Wildlife behavior and distribution must respect actual habitat, movement, and knowledge constraints. NPCs do not automatically know hidden animal locations or population changes.
- Species introduction, extinction, or major population collapse requires traceable causes and appropriate time scales.

### 43.5 Natural hazards and environmental events
- Natural hazards may include storms, floods, droughts, wildfires, landslides, earthquakes, volcanic eruptions, epidemics affecting wildlife, and other setting-defined events.
- Hazard occurrence, severity, affected area, warning signs, and consequences depend on environmental conditions and established rules.
- Preparedness, warning, evacuation, shelter, infrastructure, and response capacity affect outcomes.
- A hazard does not automatically damage every location or entity in its nominal region; exposure and protection must be evaluated.
- Supernatural or engineered disasters must be represented as distinct authorized causes rather than mislabeled natural processes.

### 43.6 Pollution, degradation, and restoration
- Environmental pressures may include air, water, and soil pollution, overhunting, deforestation, overfishing, mining damage, habitat fragmentation, and waste.
- Pollution and degradation have sources, affected locations, persistence, transport paths, exposure, and measurable or rule-defined effects.
- Restoration may include reforestation, cleanup, habitat recovery, soil repair, and species reintroduction, requiring labor, materials, knowledge, time, and suitable conditions.
- Environmental damage and recovery must interact consistently with NPC health, settlement systems, agriculture, trade, and resource ledgers.

### 43.7 Resource regeneration and conservation
- Renewable resources regenerate only under defined ecological conditions and time scales; extraction rates may exceed regeneration and cause depletion.
- Non-renewable resources such as mineral deposits do not replenish on ordinary human time scales unless a world-specific rule explicitly defines otherwise.
- Resource availability, ownership, harvesting, transport, storage, and consumption remain governed by the established economy and ownership systems.
- AI cannot create resources or refill inventories merely because an ecosystem is described as abundant.

### 43.8 Long-term adaptation and evolution
- Long-term biological adaptation may occur through heritable variation, selection pressures, reproduction, isolation, migration, and sufficient generations or setting-defined time.
- Evolutionary changes require plausible mechanisms and time scales; individual organisms do not instantly evolve new traits in response to a single event.
- New species or major biological changes are proposals until validated against world canon and approved through the relevant content process.
- Magical, engineered, or supernatural alteration must be distinguished from ordinary ecological and evolutionary processes and follow its own authorized rules.

### 43.9 Simulation scale, causality, and integrity
- Environmental simulation uses spatial and temporal scales appropriate to the phenomenon. Local weather, seasonal population changes, and geological processes must not be updated as if they operate at identical rates.
- Important locations and active hazards may receive detailed simulation; distant or inactive regions may use bounded, deterministic or aggregated updates consistent with the established simulation tiers.
- Catch-up processing must be bounded, idempotent, and causally ordered so that offline time does not duplicate growth, migration, disasters, or resource production.
- Environmental state changes record location, time, cause, affected entities, source data or rule, confidence where estimates are used, and resulting events.
- Environmental simulation must integrate with world time, maps, NPC daily life, travel, agriculture, health, economy, factions, and civilization systems.
- AI may describe or propose environmental developments but cannot bypass validators, invent authoritative resources, or commit consequential state changes outside the event pipeline.
- Cross-instance environmental changes remain isolated unless an explicit authorized world-level rule or event permits propagation.


## 44. Full world history and timeline system

The world maintains a persistent, causally structured history extending from its defined origins or earliest known records through the current era. Historical events arise from actual world processes, including NPC actions, political and diplomatic changes, wars, cultural and religious developments, technological and educational progress, environmental events, and other validated causes. The history system must distinguish what objectively occurred in canon from what different actors remember, record, believe, claim, or deliberately misrepresent.

### 44.1 Historical eras and chronology
- A world may define creation accounts, prehistory, ancient eras, dynasties, kingdoms, civilizations, major transitions, and the current age according to its setting.
- The canonical timeline uses a defined calendar, date format, time zone or world-time convention, and rules for uncertain or disputed dates.
- Events may have exact dates, bounded date ranges, approximate periods, or unknown dates. The system must preserve uncertainty rather than invent false precision.
- Historical periods and era boundaries are versioned canon elements. Changes require authorized corrections or additions with provenance, not silent rewriting.
- Different calendars and dating systems may coexist. Conversions require documented rules and may remain approximate where historical evidence is incomplete.

### 44.2 Historical events and causality
- Each consequential event records a stable ID, time or time range, location or geographic scope, participants, actions, causes, consequences, affected entities, source events, evidence, canon status, and visibility.
- Events may include settlement, migration, discoveries, inventions, births, deaths, successions, revolutions, wars, treaties, disasters, religious reforms, cultural changes, and other setting-defined developments.
- A historical event must be grounded in prior state, actor capability, resources, knowledge, authority, elapsed time, and valid causal processes.
- AI may propose an event or narrative interpretation, but consequential events must pass the established validators, approval rules, and event pipeline before becoming authoritative history.
- Causal links must distinguish direct causes, contributing conditions, consequences, coincidence, and disputed interpretations. Temporal sequence alone does not prove causation.
- Corrections do not erase the audit trail. They create versioned correction, retraction, or superseding records with reasons and authorization.

### 44.3 Historical actors and biographies
- Important historical figures may have biographies, affiliations, offices, relationships, goals, achievements, failures, and documented life events.
- A biography must be assembled from events and evidence available within its scope; it must not grant an actor knowledge or achievements they did not possess.
- Historical figures may be legendary, disputed, anonymous, or partially documented. Their certainty and identity status must be explicit.
- NPCs who become historically significant do so through recorded actions and consequences, not because the AI retroactively labels them important.
- Birth, death, succession, inheritance, reputation, and transfer of office follow the existing NPC life, legal, political, and economy systems.

### 44.4 Records, sources, and competing accounts
- Historical sources may include archives, chronicles, inscriptions, letters, oral histories, artifacts, official records, archaeological evidence, and other setting-defined materials.
- Every source records its creator or origin where known, creation time, intended audience, custody or transmission path, provenance, reliability assessment, and access conditions.
- Sources may be incomplete, biased, forged, damaged, censored, mistranslated, or contradictory. These properties affect what historians and NPCs can reasonably infer.
- Objective canonical events, surviving evidence, official accounts, popular memory, propaganda, rumors, legends, and scholarly hypotheses are stored as distinct epistemic categories.
- Conflicting national or cultural histories may describe the same event differently. The system preserves each perspective without automatically treating every account as equally accurate or allowing a viewpoint to overwrite canon.
- Discovery and interpretation require actual access, language ability, expertise, tools, time, and a valid knowledge path. NPCs cannot cite records they have never encountered.

### 44.5 Historical memory and social consequences
- Communities may commemorate, suppress, reinterpret, dispute, or forget historical events through education, ritual, monuments, media, religion, politics, and family transmission.
- Collective memory is not a shared omniscient database. Each institution or population group has a defined exposure and transmission path for the historical narratives it knows.
- Historical grievances, treaties, borders, identities, reputations, institutions, and inherited obligations may influence current politics and relationships where the setting's rules support them.
- A past treaty or law remains relevant only according to its terms, jurisdiction, continuity, succession, and later valid events; the timeline alone does not make every historical agreement currently enforceable.
- Historical narratives may change while the underlying canonical event remains unchanged. Reinterpretation must retain the prior account and its provenance.

### 44.6 Research, archaeology, and historiography
- Historical research requires a question, researchers, relevant sources, language and disciplinary knowledge, access, methods, tools, time, and funding where applicable.
- Archaeological discoveries require a plausible location, surviving evidence, excavation or survey capability, and the time and resources needed to investigate.
- New interpretations are hypotheses until supported by evidence and the applicable validation or scholarly process.
- Research may revise confidence, chronology, attribution, or interpretation, but cannot casually create new historical facts or alter mechanical world state.
- Deliberate forgery, destruction, concealment, or falsification of records must be represented as actions with actors, motives, capabilities, and discoverable evidence.

### 44.7 Timeline integration and world simulation
- The canonical timeline integrates with world time, NPC life histories, population changes, cultures, religions, education, technology, diplomacy, politics, warfare, economy, law, and natural environment.
- Simulated developments must be chronologically possible. The system must check prerequisites, travel and communication delays, generation times, resource availability, and causal ordering.
- Parallel events may overlap. The system must not force unrelated events into a false single sequence when their ordering is unknown.
- Inactive regions may use bounded historical simulation consistent with the established simulation tiers. Catch-up must be deterministic or reproducible where practical, bounded, idempotent, and causally ordered.
- Instance-specific events remain isolated from shared-world history unless an authorized publication or transfer event promotes them to the relevant world scope.
- Alternate histories, timelines, or scenario branches must be explicitly identified and isolated; they cannot silently overwrite the canonical timeline.

### 44.8 Canon, permissions, and audit integrity
- Historical data is versioned and scoped by world, region, civilization, organization, and instance as appropriate.
- Access to hidden history, sealed archives, private records, and unrevealed causes follows explicit permissions and knowledge-provenance rules.
- AI context assembly must filter historical information by the current actor's authorized knowledge before generation. The existence of a fact in the database does not make it available to every NPC or player.
- AI cannot invent historical evidence, silently retcon canon, reveal hidden history, or commit consequential timeline changes outside the authorized workflow.
- All authoritative historical changes record the responsible actor or process, authorization, source evidence, rule or canon version, timestamp, and audit history.


## 45. Per-instance universe, planes, and supernatural laws generation

**Decision:** D — hybrid generation per scenario instance. Each playable scenario receives a universe and supernatural-law configuration generated from that scenario's requirements. There is no requirement that all scenarios share one universal cosmology. The generated configuration becomes authoritative only after validation and the required approval process; AI cannot invent or alter binding laws during play.

### 45.1 Scenario-specific generation
- Before an instance begins, analyze its source scenario, author-provided canon, genre, setting, character capabilities, expected conflicts, and gameplay requirements.
- Generate only the cosmological and supernatural structures needed by that scenario. A mundane setting may have no magic, gods, afterlife, or alternate planes; a fantasy, horror, science-fiction, or hybrid setting may define any of these where justified.
- Possible domains include universe structure, planes and dimensions, cosmological origins, physical constants or exceptions, time and space behavior, souls, death and afterlife, reincarnation, causality, deities, supernatural entities, magic systems, planar travel, and world-scale anomalies.
- Templates and reusable rule modules may be used as starting points, but they must not force unrelated scenarios to share assumptions or canon.
- The generation result belongs to the specific instance or explicitly shared world scope selected by the scenario. It must not leak into unrelated instances.

### 45.2 Hybrid generation and approval
- AI first produces a structured draft describing each law, its scope, prerequisites, limits, costs, exceptions, interactions, and evidence or canon basis.
- Run consistency checks for contradictions, undefined terms, circular dependencies, impossible prerequisites, unintended unlimited powers, conflicts with character abilities, and conflicts with existing scenario canon.
- Core cosmological facts, metaphysical truth, fundamental laws, resurrection/death rules, and other high-impact settings require author or authorized GM approval before becoming canon.
- Ordinary low-impact details may be completed automatically only within an explicitly granted permission policy and validated templates.
- If required information is missing or contradictory, mark it unresolved and request clarification or approval; do not silently choose a consequential interpretation.
- Record the generator/model provenance, source scenario version, generated draft version, validation results, approver, approval time, and final canon version.

### 45.3 Authoritative law registry
- Store approved laws as structured, versioned records with stable identifiers, scope, priority, conditions, effects, limitations, exceptions, and effective time.
- Distinguish objective world laws from myths, religious doctrines, NPC beliefs, hypotheses, rumors, and false claims. A character's belief in a deity or afterlife does not establish its objective existence.
- Every mechanical supernatural effect must reference an approved law, ability, spell, entity capability, or other authorized rule definition.
- The rules engine, not free-form AI narration, resolves mechanical consequences such as resurrection, soul transfer, time dilation, planar travel, supernatural damage, and ability interactions.
- When laws conflict, use the established rule-priority and adjudication process. Unresolved conflicts block the affected mechanical operation and are escalated to an authorized GM rather than improvised by AI.

### 45.4 Runtime immutability and controlled changes
- Once an instance starts, its approved foundational laws are immutable during ordinary play.
- New discoveries may reveal an existing hidden law, but must not retroactively create that law merely to justify an event. The underlying law must already exist in the approved canon or be introduced through an authorized world-changing process.
- Any authorized change creates a new versioned rule event with scope, reason, effective time, approval, affected entities, and audit history. It must not silently rewrite prior outcomes.
- Emergency or temporary rulings follow the existing temporary-adjudication policy and cannot be used to bypass core law approval or alter player resources and mechanical outcomes without authorization.
- If a scenario explicitly includes evolving or unstable laws, their change conditions, triggers, limits, and consequences must be defined and approved before play.

### 45.5 Cross-instance isolation and compatibility
- Different instances may have incompatible physical, metaphysical, temporal, or supernatural laws. No cross-instance compatibility is assumed.
- A deity, plane, soul, magic system, resurrection mechanism, or supernatural entity in one instance does not automatically exist or function in another.
- Cross-instance travel, transfer, or interaction requires explicit authorization and a compatibility assessment covering identity, persistence, time, abilities, resources, and applicable laws.
- Any permitted transfer must define which instance's laws govern the traveler and the interaction, including conflicts and conversion rules. AI cannot assume the most permissive interpretation.
- Instance-specific discoveries and changes remain local unless an authorized publication or transfer event promotes them to a shared scope.

### 45.6 Failure handling and audit
- If generation or validation fails, the instance remains in draft/setup state for the affected configuration; it must not start with silently guessed foundational laws.
- Keep the source scenario version, draft and approved configurations, validation report, approval records, and later authorized amendments.
- All consequential law creation, approval, amendment, and runtime application must be auditable and use the established event and permission controls.
- This system must integrate with character abilities, spells, death and resurrection, NPC knowledge, world history, maps, travel, and the event pipeline without allowing AI to bypass authoritative validation.


## 46. Per-instance hybrid world geography and map generation

**Decision:** D — hybrid generation. At scenario-instance setup, AI analyzes the scenario and generates a coherent geography and map structure. Authors or authorized GMs approve consequential locations and structures; ordinary details may be completed automatically within explicit permissions. Generated content becomes authoritative only after validation and the required approval.

### 46.1 Scenario-driven generation
- Analyze the scenario's genre, era, technology, cosmology, scale, playable area, exploration style, population, factions, history, and expected gameplay before generating geography.
- Generate only the geographic scope required by the scenario. A single-building mystery need not generate a continent; a world-spanning campaign may require multiple continents and oceans.
- Reusable templates and generation modules may be used, but must adapt to the scenario's canon and must not impose unrelated settings.
- The geography and map data belong to the scenario instance or an explicitly shared world scope. Unrelated instances remain isolated.

### 46.2 Layered geographic generation
- Generate in hierarchical layers as needed: planetary or world overview; continents, islands, oceans and seas; major landforms; climate and ecological regions; countries and territories; cities, towns and settlements; local districts and sites; roads, trails, waterways, ports and travel routes; dungeons, ruins, caves and exploration spaces.
- Geographic features should have stable IDs, coordinates or spatial geometry, elevation where relevant, scale, terrain type, ownership or jurisdiction where applicable, access constraints, provenance, and version.
- Rivers should follow plausible drainage and elevation; mountain ranges, watersheds, coastlines, climate and biomes should be mutually consistent within the scenario's chosen physical laws.
- Settlements should have plausible access to water, food, materials, transport, labor and defensible locations, unless the scenario canon provides a reason otherwise.
- Roads, bridges, ports and routes must connect actual traversable locations. A map connection must not imply that travel is safe, free, or legally permitted.
- Resource deposits, agriculture, wildlife, hazards and population distribution must respect the ecology, economy, technology and history already defined for the instance.
- Fantasy and supernatural geography may violate ordinary physical expectations only where the approved cosmology and scenario canon explicitly support it.

### 46.3 Approval and canon status
- AI produces a structured draft with feature IDs, geometry, scale, terrain, relationships, access, resources, settlement data, and generation provenance.
- Authors or authorized GMs approve high-impact features such as world boundaries, continents, national borders, capital cities, major settlements, strategic routes, unique landmarks, and plot-critical locations.
- Low-impact details such as minor terrain variation, ordinary paths, non-critical natural features, and background points of interest may be generated automatically only under the instance's permission policy.
- Unapproved generated locations remain proposals and cannot silently become established canon, grant resources, or affect authoritative travel and encounter outcomes.
- If a geographic contradiction or missing dependency cannot be resolved safely, mark it unresolved and request review rather than silently inventing a consequential explanation.

### 46.4 Consistency validation
- Validate topology and spatial relationships: coastlines, river flow, elevation, terrain adjacency, land and water connectivity, route continuity, distances, and map scale.
- Validate climate, biomes, ecology, water, food, natural resources, settlement viability, population, economy, logistics, military reach, and historical development against existing instance data.
- Validate country and faction borders, jurisdiction, ownership, access rights, known and unknown regions, and the difference between claimed territory and actual control.
- Validate travel times and route feasibility using the instance's movement, transport, weather, hazard, and time rules. Do not invent route metrics or guarantee passage through unverified terrain.
- Validate dungeon and interior entrances against their actual surface locations and spatial transitions.
- Keep objective geography distinct from maps, beliefs, rumors, political claims, and incomplete knowledge held by individual characters or NPCs.

### 46.5 Multi-scale maps and tactical integration
- The generated world map is a hierarchical spatial dataset, not one enormous battle grid. Support overview, regional, local, site, building, and tactical views as appropriate.
- Convert or project relevant areas into the existing tactical grid system only when needed for exploration or combat. Preserve the configured grid scale, movement rules, diagonal-distance algorithm, line of sight, obstacles, elevation, unit footprints, and persistent spell layers.
- Tactical maps may be authored, imported from images, generated from geographic data, or edited with the established hybrid map editor.
- Zooming between map scales must preserve location identity and spatial relationships. A regional map marker and its detailed local map must refer to the same underlying location.
- Hidden areas, undiscovered routes, secret entrances, traps, and concealed structures must be filtered by each viewer's authorized knowledge and visibility. Their existence in the database does not reveal them to players or NPCs.

### 46.6 Runtime changes and exploration
- Approved base geography is versioned and is not silently rewritten during play.
- Destruction, construction, excavation, flooding, earthquakes, magical alteration, territorial change, and newly built roads or settlements must be represented as authorized, traceable world events with affected geometry and effective time.
- Exploration may reveal existing locations or generate authorized local details, but discovery does not create a pre-existing feature retroactively unless the scenario explicitly uses a procedural-generation rule that defines when and how the feature comes into existence.
- Unmapped or unknown areas must be represented as unknown or unverified, not filled with fabricated facts in player-facing knowledge.
- The world's actual geography, the map currently available to a player, and an NPC's personal geographic knowledge are separate data and visibility layers.

### 46.7 Instance isolation, performance, and audit
- Different instances may have different maps, geography, scale, and physical assumptions. No location or route is shared across instances by default.
- Cross-instance transfer of a location, map, or geographic feature requires explicit authorization and compatibility checks against both instances' laws and spatial models.
- Generate high-level geography first and detailed local/tactical maps on demand. Use bounded procedural generation, caching, and simulation tiers to avoid generating or simulating an entire world at maximum detail.
- Store source scenario version, generator provenance, draft and approved map versions, validation reports, approvals, edits, and consequential runtime changes.
- All authoritative map edits and world changes must use the established permission, versioning, event, and audit controls. AI must not directly bypass the rules engine or modify canonical map state.


## 47. Dynamic cartographic knowledge, exploration, and fog of war

**Decision:** D — full dynamic information fog. The authoritative world geography is separate from the maps and geographic knowledge available to each player, party, NPC, faction, and organization. Knowledge changes only through valid acquisition paths and may be incomplete, uncertain, outdated, or wrong.

### 47.1 Separate world truth from map knowledge
- Maintain authoritative world geography separately from each actor's or group's cartographic knowledge and map presentation.
- The existence of a location, road, dungeon, settlement, secret entrance, or geographic feature in the database does not make it visible or known to every player or NPC.
- Each knowledge record must identify its owner and scope (individual, party, organization, faction, or explicitly shared public map), source and provenance, acquisition time, geographic coverage, epistemic status, confidence where appropriate, and last verification time.
- A character's map is a representation of what that character or authorized group knows, not a guaranteed accurate rendering of the entire world.
- Do not expose hidden map layers, undiscovered coordinates, secret routes, or unobserved features through client payloads, API responses, map metadata, or AI context.

### 47.2 Cartographic knowledge states
- Support distinct states including unknown, personally explored/observed, confirmed, inferred, rumor-reported, outdated, disproven/incorrect, and invalidated/destroyed.
- Preserve the original source and history when a map claim is corrected. Do not silently overwrite an old map or erase the fact that an actor previously held incorrect information.
- Confidence and verification are claim-specific: confirming a road exists does not confirm its safety, ownership, current accessibility, or travel time.
- A map may combine claims of different states. Its visual style must clearly distinguish verified geography from uncertain, rumored, outdated, and unknown areas.
- A feature's current objective state and the state of an actor's knowledge about it are separate records.

### 47.3 Valid information acquisition
- Exploration can reveal only what the actor could actually perceive or investigate, considering position, visibility, terrain, distance, light, obstacles, weather, time, tools, and applicable rules.
- Surveying, cartography, scouting, navigation, aerial observation, magical detection, remote sensing, and other special methods must use their defined abilities, range, limitations, costs, and resolution rules.
- Maps, documents, guides, merchants, travelers, public notices, and informants can transmit only the information they actually possess and are authorized or willing to disclose.
- Purchased or copied maps retain their source, creation date, coverage, scale, known limitations, and possible inaccuracies. Buying a map does not make it current or complete.
- Inference may reveal a hypothesis, not certainty. Repeated rumors do not automatically become confirmed facts.
- Information transmission must follow the established per-NPC and per-organization knowledge provenance rules. Each recipient receives only the content actually conveyed through a valid path.

### 47.4 Personal, party, and organizational map sharing
- Individual maps are private by default. Party members do not automatically share all personal discoveries unless party policy or an explicit sharing action permits it.
- Support explicit map sharing, annotation, copying, trade, publication, and revocation where technically and legally appropriate.
- Shared party or organizational maps must record who contributed each claim, when it was contributed, and whether the contributor marked it as observed, confirmed, inferred, rumored, or uncertain.
- A party member leaving the party does not automatically retain future updates to the shared map; access and copied knowledge follow the configured sharing policy.
- Factions and governments may maintain surveys, intelligence maps, military maps, trade maps, and public maps with different coverage, precision, secrecy, and reliability.
- An organization's membership does not imply that every member knows every map detail. Access follows actual authorization and information distribution.

### 47.5 NPC and faction cartographic knowledge
- NPCs and factions maintain their own maps according to their location, occupation, travel, resources, surveys, informants, documents, and actual communications.
- A merchant may know trade routes but not secret military tunnels; a local resident may know nearby paths but not distant regions. Such differences must arise from individual experience and information sources, not arbitrary stereotypes.
- NPCs cannot see the player's map or discoveries unless those details are actually shared through a valid information path.
- Faction intelligence maps require real scouts, reports, records, surveillance, or other established acquisition paths. Political influence or organizational rank alone does not reveal all geographic secrets.
- NPC knowledge updates must respect simulation tiers and bounded catch-up. No automatic omniscient map synchronization is permitted.

### 47.6 Dynamic world changes and map staleness
- Roads, bridges, settlements, borders, hazards, waterways, buildings, dungeons, and landmarks may change through authorized world events.
- A world change does not instantly update every map. Each map claim remains as previously known until its owner receives a valid update or verifies the area again.
- When a known feature changes, affected maps may become outdated or invalidated only for actors who have enough information to recognize the change; actors without that information may continue to rely on old claims.
- Newly discovered locations are added to the discoverer's knowledge only after a valid discovery or information event.
- Preserve the difference between a location that objectively no longer exists and an actor who merely cannot currently find it.

### 47.7 Map rendering, permissions, and anti-leakage
- Render each map from the requesting actor's authorized knowledge and visibility scope. Server-side filtering is mandatory; hiding a layer only in the frontend is insufficient.
- Apply existing map roles and permissions for players, GMs, assistant GMs, observers, and administrators. GM visibility does not automatically become player knowledge.
- Tactical visibility, line of sight, current visual perception, explored-area memory, and long-term cartographic knowledge are distinct layers.
- Current line of sight may reveal a visible enemy or feature without permanently adding it to the map; explored-area memory may retain a previously observed location without implying it is currently visible.
- Secret and hidden content must be excluded from unauthorized database queries, AI prompts, tool outputs, logs, and client responses wherever practical.
- Audit sharing, publication, correction, and privileged access to hidden map information.

### 47.8 Integration, isolation, and validation
- Integrate with the geography generator, hierarchical maps, tactical grid, NPC knowledge provenance, faction intelligence, travel, economy, exploration, and the event pipeline.
- Travel planning may use only the actor's available map knowledge unless the actor explicitly requests an authorized GM-assisted or paid intelligence service.
- Estimated route safety, distance, travel time, and accessibility must be distinguished from confirmed facts and calculated under the instance's movement, weather, transport, and hazard rules.
- Different instances retain separate map knowledge and cartographic histories. Cross-instance transfer or publication requires explicit authorization and provenance-preserving events.
- All map discoveries, updates, sharing, corrections, and invalidations must be versioned and auditable. AI may propose a map interpretation but cannot directly grant knowledge or bypass authoritative validation.


## 48. Hybrid world pre-generation and on-demand detail generation

**Decision:** D — complete hybrid generation. Each scenario instance establishes an authoritative world foundation and causal structure at setup, while ordinary local detail may be generated on demand. Exploration reveals content; it does not imply that the world only begins to exist when a player arrives.

### 48.1 World generation layers
- At instance setup, generate and validate the world foundation required by the scenario: approved cosmological laws, macro geography, historical timeline, major climate and ecological structure, major political and economic structures, and other foundational constraints.
- Pre-generate core regions and consequential entities, including plot-critical locations, major settlements, important factions, key NPCs, strategic routes, and events that must already exist for the scenario's causal structure.
- For ordinary regions, establish at least a stable regional identity, geographic constraints, connectivity, resource and settlement context, ownership or jurisdiction where relevant, and generation rules. Detailed local content may be deferred.
- Hidden locations and content may be fully instantiated at setup or deferred under a pre-approved procedural generation policy. The policy must define eligibility, placement constraints, dependencies, uniqueness, scarcity, and whether the content is canonically pre-existing or comes into existence through a defined world-generation event.
- Generate building interiors, room layouts, minor objects, local encounters, and other high-detail content only when needed, where doing so is permitted by the scenario's rules.
- Do not require every world object or room to be physically materialized at setup. Use stable logical records, deterministic generation seeds, templates, and bounded generation as appropriate.

### 48.2 Pre-existing content versus on-demand creation
- Distinguish content that objectively existed before discovery from content that is legitimately created by an authorized procedural-generation event at discovery time.
- Pre-existing hidden content must have a stable identity, placement constraints, dependencies, and relevant history or state before it is revealed. Its secrecy is a knowledge/visibility issue, not an absence of world truth.
- On-demand creation is allowed only for categories explicitly covered by the instance's approved generation policy. It must satisfy the same canon, geography, timeline, resource, population, faction, and law constraints as pre-generated content.
- Player requests, curiosity, or search behavior do not authorize the AI to place a desired treasure, ruin, NPC, resource deposit, or quest objective without a valid generation rule and validation.
- A discovery action can trigger a generation rule, but the resulting content must be consistent with the region's established identity, world history, ecology, economy, and scenario constraints.
- If a requested feature is not permitted by the generation policy or its prerequisites are not met, it must not be generated merely to satisfy the player.

### 48.3 Determinism, identity, and continuity
- Use stable IDs and deterministic seeds or persisted generation results so revisiting an area does not silently produce a different location, layout, item placement, or encounter.
- Persist generated results and consequential state changes. Repeated requests, retries, reconnects, or concurrent exploration must not create duplicate locations, NPCs, loot, or events.
- Use idempotent generation jobs and concurrency controls so two players discovering the same area resolve to the same authoritative result.
- Preserve prior visits, exploration records, map knowledge, NPC knowledge, resource depletion, construction, destruction, and other state when generating additional detail.
- If a generated result fails validation, keep it uncommitted and retry only through a bounded, auditable process or request GM review.

### 48.4 Causal and temporal consistency
- Generated content must fit the instance timeline. NPCs, settlements, structures, conflicts, ownership, resources, and events must have plausible creation dates and histories.
- A location discovered later may have existed for centuries, but its history must not contradict established events or known chronology.
- NPCs and factions must not gain knowledge of newly generated or discovered content without a valid information-acquisition path.
- World simulation and off-screen events must follow the instance clock and established simulation tiers. Deferred detail generation must not grant arbitrary extra time, resources, or actions to entities.
- When an event changes the world, update the authoritative state through the established event pipeline; do not regenerate the area in a way that erases or contradicts that event.

### 48.5 Resources, encounters, and rewards
- Resource deposits, populations, creatures, encounters, treasure, and rewards must follow approved distribution rules, scarcity, ownership, ecology, economy, and scenario balance.
- AI cannot create rewards, equipment, currency, experience, abilities, or other mechanical benefits simply because an area is generated or explored.
- Loot and encounter generation must use approved tables, templates, prerequisites, and rule-engine validation. The generation process cannot secretly adjust difficulty or drop rates.
- Generated content must not duplicate unique entities, unique artifacts, scarce resources, or one-time events unless an explicit rule permits it.
- Resource extraction, consumption, destruction, and transfer must update authoritative ledgers or world state through authorized events.

### 48.6 Player knowledge and fog-of-war integration
- Generated world truth remains separate from each player's, party's, NPC's, and faction's cartographic and factual knowledge.
- Generating a region does not reveal it. Only valid observation, exploration, investigation, communication, or other approved information paths update an actor's knowledge.
- The system must not leak hidden generated content through map payloads, client state, search results, AI prompts, logs, or unauthorized APIs.
- A player may encounter a pre-existing hidden feature without having known it beforehand; conversely, a generated feature does not automatically become known to every actor.
- If a deferred feature is created by an on-demand generation event, record the event and its effective time. Do not falsely attribute a pre-existing history to it unless that history was part of the approved generation result.

### 48.7 Performance, isolation, and audit
- Use layered generation, lazy materialization, deterministic seeds, caching, simulation tiers, and bounded work queues to balance world continuity and resource usage.
- Prioritize core world data and active regions; distant or inactive regions may use lower-detail representations while preserving required authoritative constraints and scheduled events.
- All generated content must be scoped to its instance or explicitly authorized shared-world lineage. No cross-instance content or state is inherited by default.
- Record generation policy version, source scenario version, seed or reproducibility metadata, generator provenance, validation result, creation event, approvals, and later changes.
- AI may propose or request generation, but authoritative creation must pass permissions, schema and canon validation, resource checks, concurrency controls, and the established event pipeline.


## 48. Hybrid world pre-generation and on-demand procedural generation

**Decision:** D — full hybrid generation. Each scenario instance establishes authoritative macro-world data, important locations, history, and causal constraints during setup. Ordinary regional detail may be generated on demand. Hidden places may already exist before discovery, while genuinely uninstantiated areas may be created at first exploration only under pre-approved procedural rules. Generation timing must never become an excuse for arbitrary, player-driven world invention.

### 48.1 Distinguish world existence from data materialization and knowledge
- Model three separate concepts: (1) objectively established world facts, (2) content whose detailed records have not yet been materialized, and (3) information currently known by each player, NPC, or organization.
- An undiscovered but pre-existing ruin is an established world fact with restricted knowledge. A not-yet-materialized forest interior is not automatically a pre-existing detailed dungeon.
- The system must record whether a feature is pre-established, procedurally eligible but unmaterialized, generated and validated, or discovered by a particular actor.
- A player not knowing a place does not mean it does not exist; a place lacking detailed generated records does not mean the AI may claim it existed all along.
- Player-facing maps and AI prompts must preserve these distinctions and must not reveal hidden facts merely because they exist in authoritative data.

### 48.2 Setup-time world foundation
- At instance setup, generate and validate the scenario's foundational canon: cosmological laws, world history and timeline, macro geography, major climate and ecological systems, major nations and factions, important settlements, strategic routes, key resources, plot-critical locations, and major causal dependencies.
- Generate the locations, characters, organizations, and events required by the authored scenario before play, including their relationships and relevant hidden facts.
- Establish world-scale constraints such as travel connectivity, resource availability, political boundaries and actual control, historical causes, and important time-dependent events.
- Store the generation plan and unresolved dependencies. A scenario cannot enter play while essential canon or critical causal dependencies remain unresolved.
- Setup-time generation need not materialize every room, building interior, minor NPC schedule, or remote natural feature at maximum detail.

### 48.3 On-demand detail generation
- Materialize ordinary regional, local, interior, and encounter details when required by exploration or gameplay, subject to pre-approved scenario generation policies.
- Examples include minor paths, ordinary buildings, local flora and fauna, non-critical points of interest, room layouts, and bounded environmental details.
- Before generating, inspect existing canon, neighboring geography, known routes, local ecology, settlement and faction data, history, current time, and already materialized content.
- Generated details must connect consistently to established parent locations and preserve stable IDs and spatial relationships across visits.
- A location must not be regenerated as a different place each time it is revisited. Once materialized and committed, its authoritative state persists.
- If an area is revisited after time has passed, update it through valid world events and simulation rules rather than regenerating its identity or resetting its state.

### 48.4 Pre-existing hidden content versus procedural creation
- Hidden content may be established during setup even though players cannot know it. Its existence, location, prerequisites, and relevant causal relationships remain fixed unless an authorized world event changes them.
- Other areas may be designated as procedurally generatable, with explicit allowed content categories, generation boundaries, constraints, rarity distributions, and approval levels.
- The first exploration of a procedurally eligible area may materialize its content. The generation event must record when it became an authoritative instance record; do not retroactively claim it was a known established fact unless the setup canon already established it.
- Player requests, search behavior, or repeated attempts must not directly determine that valuable, plot-critical, or specifically desired content appears.
- Plot-critical locations, unique artifacts, major NPCs, world-changing discoveries, and consequential hidden facts require setup-time establishment or the existing authorized proposal and approval workflow.
- Random encounters, loot, hazards, and resources must use pre-approved tables, seeds, eligibility rules, and the authoritative rules engine. AI narration cannot invent their mechanical outcomes.

### 48.5 Determinism, persistence, and fairness
- Use reproducible generation inputs, versioned algorithms, and recorded seeds or equivalent provenance where randomness is involved.
- Once generated content is committed, persist its identity, location, state, and generation provenance. Reopening the area must retrieve the same canonical content, not reroll it.
- If a generation attempt fails validation, do not expose a partially committed area. Retry safely or mark it unresolved for GM review.
- Prevent repeated exploration, relogging, map reloads, or duplicate requests from rerolling content or duplicating NPCs, resources, loot, encounters, or world events.
- Use idempotency keys, unique constraints, transaction boundaries, and instance state versions through the established event pipeline.
- Keep random seeds and hidden generation tables inaccessible to players when disclosure would enable exploitation.

### 48.6 Continuity and world simulation
- The world clock, NPC schedules, economy, ecology, politics, travel, and historical events continue according to the instance's configured time and simulation policies, including for areas not currently visited.
- On-demand generation must reconstruct the area's current state from its established history and bounded simulation, not assume that time stopped because no player was present.
- Important off-screen events and causal dependencies must be tracked even when detailed local geometry or minor entities have not been materialized.
- Do not simulate every object at maximum detail. Use the established simulation tiers and aggregate models while preserving consequential outcomes and auditability.
- When a newly materialized area depends on prior off-screen events, resolve those dependencies before presenting it to players.

### 48.7 Knowledge, exploration, and anti-retcon safeguards
- Discovery grants knowledge only through valid perception, investigation, communication, or other authorized acquisition paths under the dynamic cartographic knowledge policy.
- The system must distinguish a newly generated location from a pre-existing hidden location that has just been discovered.
- NPCs may know about pre-existing locations only through their own valid knowledge paths. They cannot gain knowledge simply because the location was generated or visited by a player.
- AI must not use delayed generation to place a convenient answer, treasure, ally, enemy, or exit in response to a player's declared desire unless an approved scenario rule explicitly permits that outcome.
- Generated details cannot contradict established history, prior player actions, NPC knowledge provenance, or previously committed map and event records.
- Corrections to committed generation errors require authorized, versioned correction events; no silent retcon.

### 48.8 Scope, performance, and audit
- Generation is isolated to its scenario instance unless an explicitly authorized shared-world scope is configured.
- Generate macro structures once, and materialize local detail on demand with bounded workload, caching, and generation budgets.
- Apply per-category limits and approval policies to prevent uncontrolled expansion of NPC populations, locations, objects, encounters, and simulation cost.
- Record scenario version, generation policy version, algorithm/model provenance, seed or reproducibility data, parent location, validation results, approval, commit event, and later changes.
- Integrate with the authoritative cosmology, geography, history, ecology, economy, NPC simulation, cartographic knowledge, tactical maps, and event pipeline.
- AI may propose or produce candidate content, but only validated and authorized server-side operations may commit authoritative world state.


## 49. Per-instance layered dynamic time and simulation clock

**Decision:** D — layered dynamic time. Every scenario instance owns its own authoritative game clock, time scale, and advancement policy. Time may advance continuously, while players are active, through explicit events or actions, or remain paused. NPCs, factions, economies, ecology, and world events update according to their simulation tier and the instance's time policy.

### 49.1 Independent instance clocks
- Each instance maintains an authoritative clock independent of real-world time and of every other instance.
- Configure the calendar, time zone or local time convention, day length, seasons, year length, and any setting-specific temporal rules required by the scenario.
- Configure a time-advancement policy per instance: real-time continuous, activity-based, event/action-based, paused, or an explicitly defined hybrid.
- Configure the mapping between real elapsed time and game elapsed time where applicable. Examples include one real hour equaling one game day, or one real minute equaling one game minute.
- Time scale and policy must be explicit, versioned, visible to authorized participants, and never silently changed by AI.
- A scenario may define multiple local clocks or time-flow domains, but their relationships, conversion rules, boundaries, and consequences must be established by approved cosmological laws.

### 49.2 Advancement modes and transitions
- Continuous mode advances according to the configured real-time mapping while the instance is active, including when no player is currently online if the instance policy permits it.
- Activity-based mode advances only during explicitly defined active periods or participant actions. Define whether activity means at least one player present, a GM-authorized session, or another precise condition.
- Event/action-based mode advances by explicit durations attached to validated actions, travel, rest, crafting, investigation, combat rounds, or scheduled world events.
- Paused mode freezes the instance clock and all time-dependent simulation. Administrative access or background maintenance must not accidentally advance game time.
- Hybrid policies may combine modes, but transitions must be defined by explicit conditions, such as session start/end, scheduled downtime, GM pause, or instance lifecycle state.
- Changing modes or time scale must create an authorized, auditable event with effective time and a defined conversion policy. Never retroactively alter already committed durations or outcomes.

### 49.3 Authoritative clock and temporal event processing
- The server-side instance clock is authoritative. Client clocks and browser timers are display aids only and cannot determine game time or cooldown completion.
- Represent elapsed time and scheduled deadlines consistently, with sufficient precision for the scenario's rules. Use monotonic elapsed-time accounting where appropriate and preserve the scenario's calendar representation.
- All time-dependent actions must record their start, duration, completion or interruption, and the clock version or time boundary used for resolution.
- Scheduled events must have stable IDs, due times, scope, prerequisites, and idempotent processing so retries cannot duplicate events.
- Resolve ordering for events with the same timestamp using a deterministic ordering policy and explicit causal dependencies.
- Handle clock pauses, rate changes, server restarts, delayed jobs, and missed deadlines without double-advancing or losing elapsed game time.

### 49.4 Layered simulation frequency
- Use the established simulation tiers rather than updating every entity at every clock tick.
- Critical NPCs, active encounters, imminent threats, and plot-critical events receive high-priority event-driven or frequent updates when their consequences matter.
- Important NPCs and active organizations use scheduled evaluations and event-triggered updates.
- Ordinary NPCs and background populations use lower-frequency or aggregate deterministic simulation.
- Economy, ecology, weather, politics, travel, and infrastructure use domain-specific intervals and event triggers appropriate to their causal timescales.
- Inactive or distant regions may be aggregated, but consequential outcomes and causal history must be preserved.
- Simulation frequency must not change the underlying rules or create advantages merely because an entity is processed more often.

### 49.5 Offline progression and bounded catch-up
- Whether the world advances while players are offline is determined by the instance policy, not by a universal platform assumption.
- On reconnect or instance reactivation, calculate the elapsed game time from the authoritative clock and process due simulation within bounded workloads.
- Catch-up must be deterministic where possible, idempotent, and ordered by dependencies. It must not duplicate NPC actions, income, expenses, production, travel, encounters, or world events.
- Use aggregation for long inactive intervals while preserving important milestones, resource accounting, deaths, conflicts, and other consequential outcomes.
- If catch-up exceeds safe processing limits, continue in bounded batches and expose a pending simulation state to authorized operators; do not silently skip important events.
- Player actions must not resolve against a stale world state while required catch-up events remain unapplied.

### 49.6 Time-sensitive rules and gameplay
- Combat rounds, action durations, movement, spell durations, cooldowns, conditions, poison, bleeding, healing, rest, crafting, travel, hunger, fatigue, and other timed mechanics use the instance clock and their explicit rule definitions.
- Continuous effects and persistent spell areas must update or expire according to game time, not browser session duration.
- A pause freezes time-dependent effects unless an approved rule explicitly defines an exception, such as an external clock or a time-immune entity.
- Time travel, time stop, dilation, loops, alternate timelines, and asynchronous planes must be defined by approved cosmological rules and handled by explicit temporal domains; they cannot bypass event ordering, resource accounting, or audit history.
- Deadlines and scheduled encounters must use the same authoritative clock as NPC schedules, travel, and world events.

### 49.7 NPCs, factions, economy, and world continuity
- NPC routines, needs, relationships, travel, education, growth, aging, health, and autonomous plans progress only according to the instance clock and their simulation tier.
- Faction politics, diplomacy, military logistics, legal processes, economic production, trade, prices, and resource consumption use consistent timestamps and causal ordering.
- Ecology, weather, climate events, construction, destruction, and natural resource regeneration use domain-specific time models linked to the same instance clock.
- The absence of players does not automatically freeze or accelerate the world; the configured policy decides.
- Newly materialized areas must reconstruct their current state using the same clock and bounded simulation rules, rather than assuming they remained unchanged while unvisited.

### 49.8 Permissions, visibility, and audit
- Only authorized instance owners, authors, GMs, or administrators may configure or change time policies, subject to the role and approval rules.
- Players may view the time information permitted by the scenario, but cannot directly set the clock, change multipliers, pause progression, or trigger privileged catch-up.
- NPCs and players know only the time and events available through their own valid information paths; a world clock does not grant knowledge of events that occurred elsewhere.
- Record clock configuration versions, advancement intervals, pauses, rate changes, processed event ranges, catch-up batches, failures, and authorized corrections.
- Integrate with the event pipeline, NPC simulation, world history, economy, ecology, travel, combat, persistent spells, and on-demand generation.
- The instance clock and all consequential temporal transitions are server-authoritative. AI cannot directly modify timestamps or advance time outside validated commands.


## 49. Action-cost-based scenario time

**Decision:** Scenario time must advance according to the time costs of actions, rather than relying only on a fixed real-time multiplier. Different actions consume different amounts of in-world time, and all systems in an instance use the same authoritative scenario clock.

### 49.1 Action time costs
- Every time-consuming action must define or derive an explicit duration, using validated rules and action parameters.
- Examples include movement and travel, searching, investigation, conversation where relevant, combat actions, crafting, construction, treatment, study, training, eating, resting, and sleep.
- Duration may depend on distance, movement speed, terrain, weather, equipment, tools, skill, workload, transport, interruptions, and scenario-specific rules.
- Instantaneous or near-instant actions must be explicitly classified; AI cannot silently treat a lengthy task as instantaneous for narrative convenience.
- A task's duration and its success are separate: failure, partial success, interruption, or changed conditions may have distinct time costs defined by the applicable rule.
- Long-running tasks must record start time, expected duration, progress, required resources, interruption conditions, completion state, and actual end time.

### 49.2 One authoritative instance clock
- Each scenario instance maintains an authoritative game-world clock. All player actions, NPC schedules, travel, combat rounds, economic processes, ecology, political events, and historical events reference this clock.
- The server/rules engine calculates and commits time advancement. AI narration cannot independently change the clock or claim that time passed without a corresponding validated action or event.
- Concurrent or simultaneous actions must use the instance's configured initiative, action-resolution, and concurrency rules; durations must not be double-counted or silently discarded.
- Actions with overlapping durations must be represented as concurrent tasks where the rules permit, rather than always adding their durations sequentially.
- Time advancement, action completion, resource consumption, and resulting world events must be committed consistently through the authoritative event pipeline.

### 49.3 Dependencies and consequences
- NPCs and world processes act according to the same instance clock and their established simulation policies.
- A player's action may allow NPC schedules, travel, production, healing, construction, hazards, and other time-dependent processes to progress, subject to their rules and simulation tiers.
- Time passing does not grant NPCs information; all NPC knowledge still requires valid acquisition paths.
- If an action takes time, the system must resolve relevant interruptions, encounters, deadlines, environmental changes, and competing actions according to scenario rules.
- Time-sensitive conditions such as buffs, debuffs, spell durations, cooldowns, bleeding, hunger, fatigue, deadlines, and temporary effects must use the same clock and their defined timing semantics.

### 49.4 Per-instance time policy remains configurable
- Each instance may define its calendar, time units, combat-round duration, action-duration rules, time scale, and whether time advances only through committed actions or also through other authorized processes.
- Whether an instance advances while no player is acting or while all players are offline remains a separate scenario-level policy; it must not be inferred solely from the action-cost rule.
- Pausing, resuming, time skips, downtime resolution, and offline catch-up require explicit permissions and bounded, auditable procedures.
- A time skip must resolve or account for relevant scheduled tasks and world events; it cannot arbitrarily bypass consequences or produce unearned resources.


## 50. Dynamic action-duration calculation

**Decision:** D — full dynamic action-duration calculation. Each action category has its own validated duration model, combining base workload with relevant character capabilities, task complexity, environment, tools, distance, resources, and special abilities. No single universal attribute or fixed duration determines every action.

### 50.1 Action-specific duration models
- Every time-consuming action type must define a duration formula or bounded resolution procedure in versioned rules data.
- A duration model may include base time, workload or quantity, distance, complexity, character attributes, relevant skills and proficiency, equipment and tools, environmental conditions, resource availability, assistance, and applicable special abilities.
- Only factors that are causally relevant to the action may modify its duration. Do not apply unrelated attributes or arbitrary bonuses.
- Examples: movement uses distance, movement mode, speed, terrain, encumbrance and hazards; searching uses area, thoroughness, complexity, tools and relevant skills; investigation uses evidence volume, method, access and expertise; crafting uses recipe, quantity, materials, tools and proficiency; treatment uses injury complexity, medical method, equipment and practitioner capability; travel uses route, transport, weather, stops and incidents.
- Rest and sleep use selected or required durations and resolve recovery according to their own rules; they are not accelerated merely by a generic skill bonus.

### 50.2 Character capability and efficiency
- Relevant attributes, skills, proficiency, traits, equipment, conditions and special abilities may change work rate only where the action's rule explicitly permits it.
- Character capability may affect duration, success probability, quality, resource cost, or multiple dimensions, but these effects must be defined separately to avoid unintended double benefits.
- Injuries, fatigue, encumbrance, stress, environmental exposure, unfamiliarity, poor tools, and other relevant penalties may increase duration or reduce effective work rate.
- A character's skill does not automatically make every task faster; the skill must be relevant to the actual method and task.
- Special abilities that alter time must declare their scope, cost, limits, stacking rules, and interaction with the authoritative instance clock.

### 50.3 Complexity, quantity, and environmental conditions
- Workload and complexity must be represented using action-specific parameters rather than arbitrary AI estimates.
- Large areas, numerous targets, intricate mechanisms, scarce materials, poor visibility, adverse weather, difficult terrain, danger, and restricted access may change duration according to the relevant rule.
- Where a task can be divided into stages, record stage progress and remaining work. A task must not restart from zero after interruption unless its rules explicitly say so.
- Unknown or unmeasurable parameters must use documented defaults, a bounded estimation procedure, or GM adjudication; AI must not silently invent favorable values.
- Duration formulas must have sensible minimums, maximums, rounding rules, and safeguards against zero-time loops or infinite duration.

### 50.4 Cooperation and parallel work
- Multiple characters may cooperate when the task permits it and they have access, tools, space, and compatible methods.
- Cooperation must define whether additional participants contribute linearly, with diminishing returns, through specialized roles, or not at all.
- Additional participants may create coordination overhead, congestion, safety risks, or resource competition.
- Independent subtasks may run concurrently when dependencies allow; dependent tasks must respect their prerequisite order.
- The system must distinguish elapsed wall-clock time from total person-hours. Two people working for one hour consume one hour of instance time but represent two person-hours of labor.
- NPC and player tasks competing for the same tools, workspace, materials, or access must be resolved through authoritative scheduling and resource reservation rules.

### 50.5 Interruption, failure, and changing conditions
- Each action type must define progress retention, interruption behavior, cancellation cost, failure time, partial completion, and resumption rules.
- Interruptions may come from combat, hazards, loss of tools or materials, changed access, fatigue, NPC actions, or player decisions.
- The system must record actual elapsed time and completed work, not simply apply the original estimated duration after conditions change.
- A failed attempt may still consume time and resources where its rules specify; success and elapsed time are separate outcomes.
- Repeated attempts cannot reset costs, duplicate progress, or bypass cooldowns and deadlines.

### 50.6 Authoritative calculation and transparency
- The rules engine calculates authoritative duration from validated action parameters and versioned rules. AI may parse the intended task and propose parameters but cannot choose arbitrary duration or alter the result.
- Before committing an action, show an appropriate estimate or range, relevant assumptions, expected time cost, and important risks when the player can reasonably make an informed choice.
- The committed action records its rule version, input parameters, modifiers, computed duration, start/end timestamps, progress, and outcome.
- If duration depends on hidden factors, preserve secrecy where appropriate while still preventing AI from changing the result opportunistically.
- All elapsed time advances the single authoritative instance clock and triggers relevant time-dependent systems under their configured simulation policies.


## 51. Dynamic concurrent action scheduling and time resolution

**Decision:** D — dynamic parallel time. Players, NPCs, and world processes may perform independent actions concurrently. Each action has its own start time, duration, completion time, dependencies, and resource requirements. The instance clock is authoritative, and the server resolves outcomes in chronological event order rather than forcing all participants into turn-by-turn waiting.

### 51.1 Concurrent action model
- Represent each ongoing action as a scheduled task with a stable task ID, actor or participants, action type, start time, estimated and authoritative duration, expected completion time, dependencies, reserved resources, progress, interruption conditions, and status.
- Independent actions may overlap. A participant completing a one-hour rest does not require other participants' three-hour crafting or four-hour travel tasks to finish.
- The instance clock advances to the next relevant event boundary or according to the active instance time policy; it must not independently advance once per player action.
- Distinguish task duration, elapsed instance time, and total person-hours. Concurrent tasks consume elapsed time only once on the shared clock.
- The system must support queued, running, paused, interrupted, completed, failed, and cancelled tasks with explicit transition rules.

### 51.2 Dependencies and shared participants
- Tasks requiring the same actor cannot overlap unless the actor's rules explicitly permit multitasking or parallel sub-actions.
- Tasks with prerequisites must respect dependency order and cannot start or complete before their required predecessor conditions are satisfied.
- Tasks involving multiple participants must record each participant's role, commitment interval, and availability. A participant cannot be silently committed to conflicting tasks.
- Participants may join or leave a cooperative task only through valid actions; recalculate remaining work and duration under the applicable action model.
- Independent subtasks may run concurrently when they do not require the same exclusive participant, tool, workspace, or other constrained resource.

### 51.3 Resource and location contention
- Tools, workstations, vehicles, materials, access points, beds, facilities, and limited-capacity locations may be reserved or contested.
- The scheduler must validate availability and reserve required resources atomically when the task starts or reaches the relevant stage.
- Conflicting requests must resolve through explicit priority, queue, initiative, permission, or GM adjudication rules; never silently duplicate a resource or allow two incompatible tasks to occupy an exclusive slot.
- Resource reservations need expiration, release, interruption, and recovery behavior so abandoned tasks do not lock resources indefinitely.
- Location capacity, travel access, and spatial constraints must integrate with the authoritative map and movement systems.

### 51.4 Chronological event resolution
- Resolve task starts, progress milestones, completions, deadlines, scheduled NPC actions, environmental changes, and other time-dependent events in chronological order.
- Events with identical timestamps require a deterministic tie-breaking policy, using event priority, initiative, dependency order, stable identifiers, or authorized GM adjudication as defined by the relevant rules.
- Before resolving an event, revalidate its preconditions against the latest authoritative state. If conditions changed, apply the task's defined interruption, delay, failure, or recalculation behavior.
- A task completion must not overwrite a newer state or assume that its original conditions remain true.
- Use transactions, state versions, idempotency keys, and the established event pipeline to prevent duplicate completion, double resource consumption, or race-condition exploits.

### 51.5 Interruptions, emergencies, and interaction
- Combat, hazards, urgent events, social encounters, and unexpected changes may interrupt or redirect ongoing tasks according to their rules.
- The system must define whether an actor can notice, respond to, or interrupt an event based on location, perception, communication, availability, and action economy.
- A player may receive a prompt when their character can meaningfully respond, but the system must not assume consent or choose the character's response for them.
- If a player is offline or does not respond, use only the instance's preconfigured safe default, explicit standing order, or authorized GM procedure; do not invent player decisions.
- Interruptions preserve or discard progress according to the action's rules, and any consumed time or resources must be recorded.

### 51.6 Shared time, simulation, and offline behavior
- All concurrent tasks, NPC schedules, economic production, construction, travel, healing, ecology, and world events use the same authoritative instance clock.
- Whether time advances when no player is actively acting or all players are offline remains governed by the instance's explicit time policy; concurrency alone does not imply real-time ticking.
- Offline catch-up must process due events in chronological order with bounded workload, deterministic results, and idempotent commits.
- Simulation tiers may aggregate low-priority background processes, but must preserve consequential deadlines, interactions, resource balances, and event ordering.
- If processing limits are reached, degrade background detail rather than corrupting the authoritative clock or skipping critical events.

### 51.7 Player visibility and audit
- Show each player their own active tasks, relevant cooperative tasks, expected completion times, progress, dependencies, and conflicts they are authorized to know.
- Do not reveal hidden NPC tasks, secret events, private reservations, or undiscovered world activity merely because they exist in the scheduler.
- GMs receive task and timeline inspection tools according to their permissions.
- Record task creation, scheduling, rescheduling, progress, interruption, completion, failure, cancellation, resource reservation, and time advancement with actor, cause, rule version, and timestamps.
- The scheduler must integrate with action-duration formulas, combat initiative, NPC autonomy, travel, crafting, economy, world simulation, and the authoritative event pipeline.


## 52. Hybrid scenario-time control and decision pauses

**Decision:** D — hybrid time control. Ordinary scheduled actions progress automatically to the next relevant event. When a player decision, combat response, emergency, or consequential time jump requires input, the system pauses the affected decision flow and waits for the appropriate player or authorized GM. A local decision pause does not automatically stop the entire instance.

### 52.1 Automatic progression
- The scheduler advances the authoritative instance clock through valid scheduled actions and time-dependent events, normally stopping at the next relevant event boundary.
- Independent player actions, NPC tasks, and world processes continue concurrently when permitted by the instance policy and resource constraints.
- Routine actions with fully specified parameters and no unresolved player choice may be scheduled and resolved automatically.
- The system must not invent player choices, consent, dialogue, or reactions merely to keep the clock moving.
- Time advancement and event resolution must remain chronological, deterministic under the configured rules, and committed through the authoritative event pipeline.

### 52.2 Decision pauses and scope
- When an event requires a player's meaningful choice, create a decision prompt with its deadline or response policy, relevant known information, available actions, and consequences where appropriate.
- Pause the affected actor's decision-dependent task or action chain while preserving its progress and state.
- A local pause does not automatically freeze other players, NPCs, or the entire world. Their actions continue only if the instance's time policy, event rules, and causal dependencies permit it.
- If an event necessarily affects the whole scene or requires simultaneous resolution, the scheduler may pause the relevant scene or instance according to explicit rules.
- A player's pending response must not block unrelated participants indefinitely unless the scenario explicitly defines a shared barrier or coordinated decision.
- The system must clearly distinguish paused task, paused actor, paused scene, and globally paused instance.

### 52.3 Combat and urgent events
- Combat uses the established turn order, action economy, tactical map, and reaction rules. Required player decisions must be presented before resolving actions that depend on them.
- Reactions such as dodging, blocking, countering, or emergency abilities are available only when the character's rules, resources, awareness, and timing permit them.
- An urgent event may create a bounded response window. The system must use an explicit default only if the player previously authorized one or the scenario's rules define it; otherwise it must not fabricate a character response.
- If a character cannot perceive or respond to an event, the system resolves the outcome under the applicable rules without pretending the player was asked.
- AI cannot use a pause to secretly alter difficulty, event timing, enemy actions, or outcomes.

### 52.4 GM controls and permissions
- Authorized GMs may pause, resume, or manage instance time within their permission scope.
- Time controls must specify scope, reason, actor, start time, and resume conditions. Global pause, scene pause, and individual task pause are separate operations.
- GM time skips or adjustments must follow explicit authorization and resolve or account for due tasks, deadlines, NPC schedules, and world events.
- No role may silently erase committed history or rewrite the timestamp of already resolved events. Corrections require authorized, auditable correction events.
- AI GM may request a pause or propose a time-control operation but cannot exceed its granted authority or bypass server-side permission checks.

### 52.5 Response deadlines and offline players
- Decision prompts may have deadlines only where the scenario policy defines them. A deadline must state what happens if no response arrives.
- Offline or disconnected players are not assumed to consent, act, flee, defend, or remain idle beyond the explicit rules and standing orders they have authorized.
- If no valid default exists, pause the affected decision-dependent flow and notify the player or GM according to the instance policy.
- Other independent tasks may continue if doing so does not violate causality, safety rules, or a required shared decision barrier.
- Reconnection must restore the pending decision, task progress, and relevant event context without duplicating actions.

### 52.6 Audit and consistency
- Record every automatic advancement, pause, resume, decision request, response, timeout, GM intervention, and time adjustment with timestamps, scope, actor, reason, and applicable rule version.
- Use state versions, idempotency, and transactional event resolution to prevent duplicate responses, double advancement, and race conditions.
- The UI must show the current instance time, whether time is advancing, which tasks are running or paused, and which decisions are awaiting input, subject to each viewer's information permissions.
- Integrate with concurrent scheduling, action-duration calculation, combat, NPC simulation, offline catch-up, and all time-dependent world systems.


## 53. Combat round duration and shared scenario clock

- A combat round represents exactly 6 seconds of in-world scenario time.
- The authoritative scenario clock advances by 6 seconds for each fully resolved combat round; 10 rounds equal 1 minute and 100 rounds equal 10 minutes.
- Movement, attacks, spell durations, cooldowns, ongoing effects, conditions, and other time-dependent mechanics must use the same authoritative clock and resolve consistently against the 6-second round boundary.
- A player's real-world decision or response time is not automatically counted as in-world time. Decision waiting and scenario time are separate; any timeout behavior must follow the scenario's explicit time-control policy and must not silently cause a player character to take an unapproved action.
- When combat begins or ends, the scenario clock remains continuous. Entering or leaving combat does not reset, rewind, or discard elapsed scenario time.
- If an action or effect has a duration that does not align exactly with a round boundary, the rules engine must preserve its precise remaining duration and resolve its expiration at the correct point on the shared clock rather than rounding inconsistently.
- The 6-second round duration is a fixed combat rule. Non-combat activities may use different display units and action durations, but all must convert to the same authoritative scenario-time representation.
- This section defines the rule specification; it does not claim that the combat clock or scheduler has been implemented.


## 54. Dynamic precision for non-combat scenario time

- The scenario uses one authoritative, high-precision internal time representation for all activities. Seconds, minutes, hours, and days are units for defining, calculating, and displaying durations; they are not separate clocks.
- Combat remains fixed at 6 seconds per round. Non-combat actions use the precision appropriate to their duration and rules: seconds for brief actions, minutes for searches or short tasks, hours for extended work, and days for long journeys or downtime.
- Unit conversion must be consistent: 60 seconds per minute, 60 minutes per hour, and 24 hours per day unless the scenario's approved calendar or cosmology explicitly defines a different in-world day structure.
- The rules engine stores and resolves exact elapsed durations internally. Display rounding must never alter authoritative elapsed time, action completion, effect expiration, cooldowns, or scheduling.
- Actions, concurrent tasks, interruptions, dependencies, and event ordering continue to use the shared scenario clock and the scheduling rules defined in Sections 50–52.
- Ongoing spells, conditions, injuries, fatigue, cooldowns, NPC schedules, economic processes, and environmental simulation must reference the same authoritative clock.
- A scenario may configure its calendar, time display, and permitted action-duration precision, but may not create disconnected time systems. Any non-standard conversion must be explicit, versioned, and validated at scenario creation.
- This section defines the time-system specification; it does not claim that the clock or scheduler has been implemented.


## 55. Full pause when no players are online

- Each game instance pauses its authoritative scenario clock when its last online player leaves. The pause is per instance and does not affect other instances or shared services that are explicitly outside that instance's simulation.
- While an instance is paused, no in-world time elapses. NPC schedules and autonomous actions, faction activity, economic processes, environmental simulation, travel, crafting, recovery, cooldowns, spell durations, injuries, and other time-dependent processes in that instance do not advance.
- No offline catch-up simulation is performed when players return. The instance resumes from its exact paused scenario-time position; it does not simulate or invent events for the real-world time that passed while nobody was online.
- Player characters are never autonomously controlled merely because their owners are offline. Pending player decisions remain pending unless a previously authorized, rules-valid timeout policy explicitly applies while the instance is active.
- When at least one player returns, the instance resumes according to its normal hybrid time-control and concurrent-action scheduling rules. Pending events retain their authoritative state and are resolved without duplicate execution.
- Each instance maintains its own online presence and pause/resume state. A player leaving one instance does not pause another instance in which players remain online.
- Presence transitions and pause/resume operations must be handled authoritatively and idempotently by the server to avoid duplicate or missed transitions during reconnects, network interruptions, or concurrent login/logout events.
- This section defines the offline-time policy; it does not claim that presence tracking or automatic pause/resume has been implemented.


## 56. Hybrid handling of disconnected player characters

- When a player disconnects while other players remain online in the same instance, the disconnected player's character remains at its last authoritative position by default. The character does not autonomously move, fight, speak, use items, accept offers, make commitments, or take other discretionary actions.
- A player may configure explicit offline instructions in advance. Such instructions are limited to clearly defined, rules-valid, bounded behaviors (for example, remain at a location, follow a specified party member under defined safe conditions, or continue a previously authorized routine task). They must not grant open-ended decision-making authority.
- Offline instructions must define their scope, preconditions, allowed actions, stopping conditions, resource limits, and expiration. The server validates and executes them through the normal rules and event pipeline; the AI cannot expand their scope.
- If danger, combat, an unexpected event, an irreversible choice, or another situation outside the instruction's explicit scope occurs, the character does not improvise a discretionary response. The system follows only a previously defined, rules-valid safety behavior if one exists; otherwise the character remains under the applicable world rules without unauthorized player-character decisions.
- A GM may control or protect a disconnected character only when explicitly authorized by the instance's permission policy or by the player's prior consent, and only within the granted scope. GM control must be logged and must not silently imply consent to major choices.
- On reconnection, control returns to the player. The interface presents relevant state changes and events that occurred while disconnected, with their authoritative event history.
- This rule does not pause the instance while other players remain online. The instance continues under its normal clock and scheduling policy. When the last online player leaves, the full-instance pause policy in Section 55 applies.
- Disconnects, reconnects, offline instruction activation, and GM takeover must be server-authoritative, permission-checked, idempotent, and auditable. A network interruption must not be mistaken for consent to autonomous control.
- This section defines the offline-character policy; it does not claim that disconnect handling or offline instructions have been implemented.


## 57. Contextual protection and threat resolution for disconnected characters

- A player disconnect does not grant the character invulnerability, and it does not grant the AI authority to invent discretionary player-character actions.
- Hostile actors may only detect, locate, identify, or target a disconnected character through valid perception, information, tracking, and knowledge paths. Disconnection itself does not reveal the character's location or existence.
- If an enemy has legitimately detected the character, it may act according to its own knowledge, capabilities, motives, resources, tactical logic, and the scenario's rules. NPC decisions remain subject to the NPC knowledge and personality constraints defined elsewhere in this specification.
- Attacks and other hostile effects against a disconnected character are resolved by the normal authoritative rules engine, including line of sight, range, action economy, defenses, reactions, hit resolution, damage, conditions, resource costs, and death rules.
- Previously authorized offline defensive instructions may execute only within their explicit conditions and scope. They cannot grant new abilities, extra reactions, free resources, or actions that the character could not legally perform while online.
- If no valid offline instruction covers a required discretionary choice, the system must not fabricate a player decision. It follows only an explicitly defined default behavior in the rules or scenario policy; otherwise the decision remains unresolved or the applicable combat procedure handles the character as an uncommanded participant without inventing intent.
- Disconnection does not itself impose additional damage, penalties, or death checks. Nor does it cancel ordinary world risks once the character is legitimately exposed to them.
- All hostile actions, defenses, damage, conditions, incapacitation, and death must be recorded through the authoritative event pipeline with provenance and audit history. Reconnection must show the player the relevant events and resulting state.
- This section defines the contextual threat policy; it does not claim that offline combat handling has been implemented.


## 58. Speed-based resolution of conflicting concurrent player actions

- When player actions conflict and cannot legally resolve in parallel, their resolution order is determined by the characters' applicable speed-related attributes and the relevant action/initiative rules, not by network packet arrival or server request arrival order.
- The scheduler first identifies whether actions are independent, mutually exclusive, or causally dependent. Independent actions may proceed concurrently; conflicting actions enter an ordered resolution queue.
- Speed is evaluated using the authoritative character state and the applicable rules for the action. The exact speed formula, attribute contribution, modifiers, and any action-specific exceptions must be defined by the game rules rather than improvised by the AI.
- This policy integrates with the established dynamic initiative system. It does not create a separate competing initiative system; the same authoritative ordering framework must resolve combat turns, reactions, interrupts, and conflicting concurrent actions where applicable.
- If two or more actions have equal effective priority, the system uses a deterministic, rules-defined tie-break procedure. The tie-break must be reproducible and auditable and must not depend on arbitrary network timing.
- Before an action resolves, the scheduler validates its prerequisites and relevant world state. If an earlier action changes the conditions, later dependent actions are revalidated and may proceed, change outcome, become invalid, or require player clarification according to the rules.
- Once an action has been authoritatively committed, later actions cannot retroactively reorder or erase it. Corrections must use the authorized correction/compensation event process.
- The scheduler records the ordering inputs, effective priority, tie-break result, dependencies, and resolution outcomes for audit and replay.
- This section defines the speed-based conflict-resolution policy; it does not claim that the scheduler or speed formula has been implemented.


## 59. Hybrid tie-breaking for equal action priority

- When two or more characters have equal effective speed priority for conflicting actions, the scheduler resolves the tie in the following order:
  1. Compare their authoritative initiative values; the higher initiative value acts first.
  2. If initiative values are also equal, conduct the rules-defined speed contest; the higher result acts first.
  3. If the contest remains tied, use a server-generated, auditable, reproducible random result to determine the order.
- The speed-contest dice, modifiers, and initiative values must come from the authoritative rules and character state. The AI cannot alter the formula, dice, modifiers, or result.
- The final random tie-break must use a secure, server-authoritative randomness process with a retained seed or equivalent replay-verifiable commitment, so the result can be audited and reproduced without allowing clients to choose or manipulate it.
- The system records the participants, relevant character-state version, effective speed, initiative values, contest formula, dice and modifiers, random tie-break inputs, final order, and event identifiers.
- If multiple participants are tied, the procedure must produce a complete deterministic ordering, applying the same rules consistently until all positions are resolved.
- Network arrival order must never be used as an implicit tie-break.
- This section defines the tie-breaking policy; it does not claim that the dice or randomness infrastructure has been implemented.


## 60. Action lifecycle and stage-based modification policy

- Every player action is represented by an authoritative lifecycle with explicit states: draft, submitted, scheduled, executing, completed, and applicable terminal states such as cancelled, interrupted, failed, or invalidated.
- Draft actions may be freely edited or deleted by their owner before submission.
- Submitted actions may be withdrawn or amended only while the scheduler has not committed them to an execution slot or otherwise locked them under the applicable rules. The server must validate the current state and permissions before accepting a change.
- Scheduled actions may be changed only when the scheduling rules permit it and the change does not retroactively alter an already committed event or unfairly bypass conflict ordering. Rescheduling may require a fresh validation and priority calculation.
- Executing actions cannot be rewritten as though they had never begun. They may be interrupted, cancelled, redirected, or have their remaining portion modified only where the action's rules explicitly permit that operation. Completed portions and their costs remain recorded.
- Completed actions are immutable. Any authorized correction must be represented by a separate correction or compensation event; the original event remains in the audit history.
- When an external event changes the world state or an action's prerequisites, the server revalidates the affected pending action. If it remains legal, it may continue under its original intent. If it becomes illegal or materially different, the system requests player input or applies only an explicitly defined rules-based outcome.
- Revalidation does not authorize the AI, GM, or scheduler to silently substitute a new target, destination, intent, or discretionary choice for the player. The player must confirm any material change unless a previously authorized rule or instruction explicitly governs it.
- Each lifecycle transition must use server-side permission checks, state-version checks, idempotency protection, and an auditable event record. Client interfaces may display and request changes but cannot directly mutate authoritative action state.
- This section defines the action lifecycle policy; it does not claim that the lifecycle engine has been implemented.


## 61. No player-configured multi-action queues

- Players cannot create or submit a queue of multiple future discretionary actions for automatic sequential execution. Each new action requires a fresh player decision and submission.
- After an action completes, the system waits for the player to choose the next action rather than automatically continuing with a previously planned attack, movement, spell, item use, target switch, or other discretionary action.
- Players may edit the current draft before submission, subject to the action lifecycle rules in Section 60. This does not constitute permission to queue subsequent actions.
- AI may explain options, recommend tactics, or prepare an unsubmitted suggestion, but must not convert a recommendation or inferred intention into an authorized player action.
- This restriction does not disable continuous effects, multi-stage actions, combos, or chained effects that are explicitly defined and authorized by a game rule, skill, spell, or item. Such effects resolve only as specified by their authoritative rules and do not grant general queue privileges.
- Explicitly authorized, bounded offline instructions remain a separate mechanism under Sections 56–57. They are not general-purpose player action queues and cannot be expanded into discretionary multi-step plans.
- Each action continues to pass through the normal server-side validation, scheduling, event, and audit pipeline.
- This section defines the player action-queue policy; it does not claim that action queue functionality has been implemented.


## 62. Risk-sensitive player action feedback and confirmation

- Player action submission uses risk-sensitive feedback. Low-risk, reversible, rules-valid actions may be submitted directly without a second confirmation, while high-risk, costly, or irreversible actions require an explicit confirmation step.
- Before confirmation, the interface must clearly present the action being requested, its selected target or destination, known costs and resource consumption, relevant prerequisites, and material risks that the acting character is legitimately able to know.
- Confirmation thresholds must be defined by authoritative action metadata and scenario policy, not improvised by the AI. Examples include potentially lethal exposure, entry into a known dangerous area, major hostile consequences, consumption of rare or limited resources, permanent sacrifice, binding contracts, and irreversible commitments.
- The preview is advisory and based on the currently available authoritative state. It must distinguish known outcomes, calculated costs, uncertain outcomes, and unresolved risks. It must not promise success or reveal hidden information unavailable to the character.
- A confirmation authorizes only the exact action parameters shown to the player. If the target, destination, cost, relevant state, or material risk changes before execution, the server revalidates the action and requests renewed confirmation when the change is material.
- The rules engine remains authoritative for legality, action costs, random resolution, success, failure, damage, and consequences. A preview never commits an action or guarantees its result.
- The system must prevent duplicate submissions and stale confirmations through action identifiers, state-version checks, idempotency, and server-side validation.
- This section defines the player feedback and confirmation policy; it does not claim that the confirmation interface or risk classifier has been implemented.


## 63. Submitted player actions cannot be voluntarily cancelled

- A player may freely edit or discard an action while it remains a draft. Formal submission is the player's explicit commitment to perform that action.
- Once formally submitted, a player action cannot be voluntarily cancelled, withdrawn, or revoked merely because the player changes their mind. The action remains subject to the authoritative scheduler and its established ordering rules.
- A submitted action may still fail, become invalid, be interrupted, or be prevented from resolving by an external event or an explicit game rule. These are world/rules outcomes, not player-initiated cancellation.
- If an external event changes the prerequisites or legality of a submitted action, the server revalidates it. The system must not force an illegal action to execute, silently substitute a different intent, or treat the player's earlier submission as consent to a materially different action. Resolve the situation using the applicable rules, including an invalidated/failed outcome or a request for clarification where the rules permit.
- Costs, timing, and consequences for failed, interrupted, or invalidated actions are determined by the authoritative rules. They must not be invented by the AI or applied as an arbitrary penalty.
- Once execution has begun, completed portions and committed events remain in the immutable event history. Any authorized correction is represented by a separate correction or compensation event, never by deleting or rewriting the original event.
- The interface must clearly distinguish an editable draft from a formally submitted, locked action and display the exact target, destination, parameters, and known costs before submission, consistent with Section 62.
- This section defines the no-voluntary-cancellation policy; it does not claim that action locking has been implemented.


## 64. Full action duration is consumed when an initiated action fails

- Once an action has formally begun execution, its full rules-defined duration is consumed regardless of whether the outcome is success, ordinary failure, or critical failure.
- The action's duration is determined before resolution by the authoritative rules engine from the applicable action definition, character state, modifiers, tools, environment, and other permitted factors. The AI cannot shorten or extend it arbitrarily after seeing the outcome.
- A failed search, unsuccessful lockpicking attempt, missed attack, failed crafting attempt, or other unsuccessful action still consumes its full assigned duration once execution has begun.
- Critical failure may produce additional consequences only when explicitly defined by the applicable rules. Such consequences do not replace or retroactively alter the action's time cost.
- If an action becomes invalid or is prevented before execution begins, no action duration is consumed unless an explicit rule defines a separate cost.
- If an action is interrupted after execution has begun, the full assigned duration is still consumed under this policy; any additional interruption effects are resolved separately by the rules. Explicit abilities or rules may override this only when they clearly state a different time-cost behavior.
- Resource costs and time costs remain separate: each is applied according to its own authoritative rule, and neither may be invented by the AI.
- This section defines the failed-action time-cost policy; it does not claim that action timing has been implemented.


## 65. Cooperative actions do not reduce the base duration

- When multiple characters cooperate on the same action or shared task, the action's rules-defined base duration does not decrease merely because more participants are involved.
- Additional participants may improve the chance of success or contribute other benefits only where the applicable rules explicitly allow those benefits. The AI may not invent a success bonus, modifier, or other mechanical advantage.
- Each participant must be eligible to help and must contribute in a manner permitted by the action rules. The system must validate required skills, tools, access, space, and other prerequisites.
- This policy applies to cooperation on the same task. It does not prohibit genuinely independent tasks from running concurrently under the existing concurrent-action scheduling rules; parallel tasks are not treated as one cooperative action.
- If a specific skill, ability, tool, or scenario rule explicitly changes the duration of a cooperative task, that exception may apply according to its written conditions. Participant count alone is not a duration reduction.
- This section defines the cooperative-action duration policy; it does not claim that cooperative action calculations have been implemented.


## 66. Cooperation benefits are based on participant abilities

- When a cooperative action permits assistance, each eligible participant's contribution is evaluated using the relevant attributes, skills, proficiency, and other factors explicitly recognized by the action's rules.
- Cooperation does not grant a universal flat bonus per additional participant. The type and magnitude of any benefit must come from the authoritative rules for the specific task.
- A participant contributes only when they have the required capability and can meaningfully perform an allowed part of the task. Merely being present or being added to the participant list grants no benefit.
- The rules engine validates participant eligibility, relevant competencies, permitted assistance methods, and any applicable limits before calculating the cooperative outcome.
- The exact formulas, stacking rules, caps, and diminishing returns must be defined in the relevant game rules. They must not be improvised by the AI or inferred from narrative descriptions.
- The cooperative action's base duration remains unchanged under Section 65 unless a specific written ability, tool, or rule explicitly modifies it. Ability-based cooperation benefits do not automatically reduce elapsed time.
- This section defines the ability-based cooperation policy; it does not claim that cooperative success calculations have been implemented.


## 67. Cooperative action bonuses use a primary contributor and supporting contributors

- Every cooperative action must designate exactly one primary contributor. The primary contributor provides the full ability-based contribution under the applicable action rule.
- Other eligible participants may provide supporting contributions at a lower value or rate defined by the applicable rule.
- A supporting participant must possess relevant attributes, skills, or proficiency and must make a meaningful contribution to the task. Mere presence does not qualify.
- A participant cannot be counted as both the primary contributor and a supporting contributor for the same action.
- The applicable rule must define the calculation formula, supporting contribution values, stacking behavior, and maximum bonus. The AI GM must not invent numerical bonuses or exceed those limits.
- Cooperative participation does not reduce the action's base duration. Any time reduction must come from an independently defined skill, tool, trait, or special rule.
- The authoritative rules engine validates participant eligibility and calculates the final bonus. The AI GM may propose roles and explain the outcome but cannot directly modify the calculation.


## 68. Supporting contribution rules are defined by action type

- Supporting contributions are defined separately for each action or work category; there is no universal assistant bonus percentage or fixed value.
- Each action rule must specify the primary contributor calculation, eligible supporting roles, relevant attributes and skills, contribution requirements, bonus formula, participant limits, and any stacking cap.
- Where meaningful, an action may define complementary specializations or distinct subtask roles. Different roles only contribute when they materially assist the same validated task and are supported by the action's rules.
- Duplicate, irrelevant, nominal, or mutually incompatible contributions do not grant additional bonuses.
- Examples include observation and mechanism analysis for lockpicking, material preparation and assembly for crafting, diagnosis and procedure support for treatment, collection and verification for research, and strength or equipment contributions for hauling. These examples do not establish numerical bonuses by themselves.
- The authoritative rules engine selects and applies the applicable action-specific formula. The AI GM must not invent missing formulas, participant limits, or bonuses; if a rule is undefined, it must request an authorized ruling or use the established unresolved-rule procedure.
- This policy does not change the rule that cooperation alone does not reduce base action duration.


## 69. Cooperative participant synchronization is action-specific

- Whether cooperative participants must begin simultaneously is defined by the relevant action or work rule; there is no universal synchronization requirement.
- Actions requiring coordinated simultaneous execution must define their synchronization window, required roles, readiness conditions, and what happens if a participant is late or unable to act.
- Actions that support staged work may allow participants to join after execution has begun. A late participant contributes only from the validated join time onward; their contribution is never backdated.
- A participant who leaves or becomes unable to contribute stops providing further assistance from the effective departure time. Previously completed work is retained only to the extent allowed by the action's progress and dependency rules.
- Each action rule must define join and leave conditions, progress accounting, dependencies, interruption behavior, and whether completed subtasks remain valid.
- Shared resources, workspaces, tools, and mutually exclusive tasks must be scheduled and validated. A participant cannot contribute to incompatible tasks simultaneously.
- The rules engine is authoritative for timing, eligibility, progress, and contribution recalculation. The AI GM cannot invent synchronization windows or retroactively alter participation.


## 70. Progress retention after a cooperative participant leaves is action-specific

- Each action or work category must define how progress and outputs are handled when a participant leaves, becomes unavailable, or stops contributing.
- Independently completed and verifiable subtasks may be retained when the action's rules permit it.
- Work that depends on continuous participation, synchronized roles, or a required specialist may be interrupted, invalidated, or require replacement personnel when that dependency is lost.
- Some outputs may require inspection, testing, or revalidation after a participant leaves. Their validity must not be assumed solely because time was spent on them.
- Irreversible consequences remain in effect unless an explicit rule provides a valid recovery procedure; the system must not silently roll back completed events.
- The action definition must specify progress units, dependency links, output validity, quality checks, interruption consequences, recovery procedures, and any additional time or resource costs.
- Progress, completed outputs, quality, remaining workload, and remediation requirements must be tracked separately.
- The authoritative rules engine determines what remains valid and what must be repeated or repaired. The AI GM must not invent retention or recovery rules.


## 71. The effect of a late cooperative participant is action-specific

- Each action or work category must define which parts of an in-progress task a late participant may affect.
- By default, a late participant contributes only to eligible work performed after their validated join time. Their contribution is not retroactively applied to completed work or previously resolved checks.
- Action rules may permit contribution to remaining work only, a specific unfinished phase, or reassigned subtasks. They may also require existing outputs to be inspected or revalidated before the new participant can contribute to dependent stages.
- Any recalculation of success probability, quality, progress, resource use, or remaining workload must be explicitly defined by the action rule and apply only to the scope it specifies.
- Completed stages and committed outcomes are not silently reopened. Revalidation or correction must follow explicit rules and be recorded as new events.
- The action definition must specify join eligibility, effective join time, affected work scope, phase dependencies, validation requirements, and any additional costs.
- The authoritative rules engine validates and calculates the late participant's contribution. The AI GM must not invent retroactive bonuses or expand the participant's scope.


## 72. Cooperative work supports complementary specializations

- Cooperative actions may combine different specializations; participants are not required to share the primary contributor's specialization.
- A participant may contribute to a work phase when their attributes, skills, knowledge, and proficiency are relevant to that phase.
- Multi-stage work may use complementary expertise, such as smithing, materials knowledge, and magical enchanting in the creation of an enchanted item.
- Each phase retains its own prerequisites, required competencies, outputs, quality checks, and dependencies. A participant cannot substitute for a required specialist unless the applicable rules explicitly allow it.
- Contributions from different specializations apply to their relevant phases or validated subtasks. They are not automatically added together as a universal bonus to the entire action.
- The action definition must specify how phase results combine, whether a specialist's output is required by later phases, and how defects or failures propagate.
- The rules engine validates expertise, phase completion, and resulting effects. The AI GM must not infer qualifications or invent cross-specialty bonuses.


## 73. Work-phase sequencing and parallelism are action-specific

- Each action or work category defines its own phase dependencies, ordering constraints, and conditions for parallel execution. There is no universal rule requiring all phases to be sequential or all phases to run in parallel.
- A phase may begin only when its explicit prerequisites are satisfied. Phases without dependency paths may run in parallel when participants, tools, workspaces, and other resources are available.
- Action definitions must identify required predecessors, optional dependencies, synchronization points, resource conflicts, completion criteria, and how failure or interruption affects dependent phases.
- Parallel phases must not bypass prerequisite work, duplicate exclusive resource use, or create impossible simultaneous assignments for the same participant.
- Examples include parallel material preparation and design before a dependent enchanting phase; parallel collection of independent research sources before synthesis; medical preparation alongside permitted parallel tasks while critical procedural steps remain ordered; and concurrent construction in independent areas while structural dependencies remain sequential.
- The authoritative rules engine schedules phases, validates dependencies and resource availability, and advances the instance clock. The AI GM must not invent dependencies, bypass prerequisites, or alter durations.


## 74. Participants without required expertise may perform non-specialist support tasks

- A participant who lacks the qualifications for a specialist phase may still assist with permitted non-specialist tasks, such as carrying materials, preparing tools, organizing supplies, or maintaining the work area.
- Non-specialist support does not qualify the participant to perform, replace, or receive the ability contribution for a specialist task that requires expertise they do not possess.
- Only actions that materially support the work and are permitted by its definition count as contributions. Mere presence or unrelated activity does not qualify.
- Each action definition may restrict support roles, participant counts, tools, workspace access, and resource use.
- The rules engine validates task eligibility and contribution effects. The AI GM must not infer or grant specialist qualifications merely because a player participates.


## 75. Qualified non-specialist support may provide a limited cooperative benefit

- A participant without specialist qualifications may provide a limited benefit through a permitted non-specialist support task that materially assists the specialist work.
- Depending on the action rule, such support may improve success probability, reduce avoidable errors or risks, or improve work quality. It does not necessarily affect every outcome dimension.
- Non-specialist support benefits must remain lower or more restricted than specialist contributions and must never substitute for a required specialist qualification or phase.
- The participant must actually perform the support task; merely being present or declaring assistance provides no benefit.
- Each applicable action rule must define eligible support tasks, the outcome dimensions affected, the calculation method, and any limits or caps. The AI GM must not invent numerical bonuses or assume that every support task improves success probability.
- The rules engine validates the support task and calculates its permitted effect.


## 76. Cooperative participant limits are defined by action type

- Each action or work category defines its own maximum participant count and, where appropriate, role-specific capacity. There is no universal participant limit for all cooperative actions.
- Limits must reflect the actual work: available workspace, equipment, tools, safety requirements, task structure, specialist roles, and the number of people who can make meaningful contributions.
- Action definitions may set separate limits for specialist contributors, non-specialist support roles, and particular phases.
- Examples include a small team for lockpicking, a role-defined medical team for surgery, equipment- and phase-limited staffing for smithing, differentiated research roles, and larger but workspace- and schedule-constrained construction teams.
- Additional participants beyond a defined limit cannot provide cooperative benefits for that action or phase unless an explicit rule provides another valid role or work area.
- The system must prevent participant-count stacking, duplicate contributions, and impossible assignments. Merely adding participants does not create extra bonuses.
- Each action definition must specify participant limits, role capacities, resource and workspace constraints, and the handling of excess participants.
- The authoritative rules engine validates capacity and eligibility. The AI GM must not invent participant limits or grant benefits beyond the defined capacity.


## 77. Participants beyond a cooperative task's capacity may perform separate supporting tasks

- When a cooperative action or phase reaches its defined participant capacity, additional players may be assigned to other valid tasks that support the broader objective, rather than being added to the full phase.
- Separate tasks must represent real, useful work with their own defined requirements, duration, resources, risks, outputs, and resolution rules.
- Examples include preparing or transporting additional materials, gathering supplies, securing the work area, or performing another independent work phase.
- Separate tasks must not be fabricated by artificially splitting one indivisible task merely to bypass its participant limit.
- Dependencies between supporting tasks and the primary action must be represented explicitly and scheduled according to the action's phase and parallelism rules.
- Participants assigned to separate tasks do not count as contributors to the full phase unless they later join an eligible phase through its validated join procedure and capacity is available.
- The rules engine validates task existence, capacity, dependencies, and outcomes. The AI GM must not invent extra tasks, benefits, or resources to accommodate excess participants.


## 78. The primary contributor receives the default ownership of cooperative outputs

- Unless an explicit action rule, valid agreement, contract, commission, or ownership rule states otherwise, the primary contributor is the default recipient and owner of the output produced by a cooperative action.
- Supporting participation, specialist assistance, or non-specialist support does not automatically grant co-ownership or a share of the output.
- Supporting participants may receive compensation, materials, or other benefits only when supported by an existing valid agreement, contract, commission, or applicable rule.
- Pre-existing ownership of materials, tools, premises, and other inputs is preserved. The primary contributor's default ownership of the resulting output does not automatically extinguish another party's property rights or contractual claims.
- Before execution, any applicable ownership constraints or agreements must be validated and recorded. The rules engine determines the resulting ownership and ledger changes.
- The AI GM must not invent agreements, compensation, ownership transfers, or exceptions. Any transfer after creation must be a separately authorized and recorded event.


## 79. The primary owner may freely dispose of a cooperative output

- Once the primary contributor has validly acquired ownership of a cooperative output under the default ownership rule, they may retain, use, equip, gift, sell, trade, exchange, dismantle, consume, destroy, or transfer it.
- Supporting participants do not receive an automatic veto right and their consent is not required for the owner's subsequent disposition of the output.
- Disposition remains subject to applicable law, item-specific restrictions, valid contracts, liens, claims, and other established ownership rules.
- The primary owner's authority cannot extinguish pre-existing third-party ownership, contractual rights, or restrictions attached to the output.
- Every transfer or other ownership-changing operation must be validated and recorded through the authoritative event pipeline. The AI GM must not invent restrictions or waive existing ones.


## 80. Cooperative actions keep a basic participant record

- Each completed cooperative action records the designated primary contributor, the participants who actually contributed, each participant's assigned or completed task/phase, and the resulting output and its owner.
- The record is a concise participation summary for reviewing cooperative history; it does not require a full audit trail of every operation, exact time invested, ability-bonus calculation, or resource transaction.
- Inclusion in the participant record does not by itself grant ownership, compensation, rewards, or other rights. Those are determined only by applicable rules and valid agreements.
- The record must distinguish actual contributors from observers or participants who did not perform a qualifying task.
- Authoritative ownership and resource changes continue to be recorded through the existing event and ledger systems; this summary does not replace those records.


## 82. Growth from failed cooperative work depends on genuine learning value

- Failure does not automatically prevent character growth, but an attempted action does not automatically grant growth either.
- A participant may qualify for relevant growth when their actual work exposes them to a meaningful challenge, produces new understanding, reveals a previously unknown error or limitation, or provides another progression-relevant learning outcome.
- Repeating a known mistake without meaningful adjustment, deliberately performing empty or invalid actions, abandoning the task without a qualifying learning experience, or manufacturing failures for progression does not qualify by itself.
- Partial success may qualify for growth tied to completed and meaningful work phases, subject to the normal progression rules.
- Growth eligibility is evaluated per participant and per relevant progression track. A group's failure or success does not automatically grant identical growth to every participant.
- The authoritative progression rules define evidence of learning, eligibility, amounts, repetition controls, and caps. The AI GM may describe observed learning but must not invent or directly award experience or advancement.


## 83. Skill growth has per-instance caps

- Each game instance defines a separate growth cap for each skill or progression track. Caps are not shared across unrelated skills.
- The cap applies to the total qualifying growth a character may gain for that skill within that instance, including growth from successful work, partial success, and failures that meet the established learning-value criteria.
- Different instances may define different caps according to their scenario rules and progression configuration.
- Reaching an instance's cap prevents further growth in that skill from being awarded within that instance, even if the character continues performing relevant work. It does not prevent the character from continuing the activity or gaining other independently eligible benefits.
- The cap is a ceiling, not an entitlement: each growth award must still satisfy the authoritative progression and learning rules.
- The instance configuration must define the cap and its scope. The AI GM must not invent, raise, reset, or bypass caps. Any authorized change must be explicit, versioned, and auditable.


## 84. All valid skill growth earned in an instance is retained after it ends

- All skill growth validly earned and committed during an instance is retained on the character's persistent progression record when the instance ends.
- Growth from successful work, partial success, and failures that satisfy the learning-value requirements is retained equally according to the authoritative progression rules.
- Instance-specific growth caps limit how much growth may be earned within that instance; they do not cause earned growth to expire or be discarded when the instance ends.
- Instance completion, failure, character death, or failure to complete the primary objective does not by itself erase growth that was validly earned and committed.
- At instance closure, the system reconciles and commits any eligible pending progression through the authoritative event pipeline. Unvalidated proposals or uncommitted claims are not treated as earned growth.
- The AI GM cannot award, remove, or alter persistent progression outside the rules engine. Any correction must use an authorized, auditable correction event.


## 85. Instance item extraction is determined by item category

- Items acquired or held during an instance are not governed by one universal extraction rule. Their post-instance treatment is determined by an explicit item category and the applicable extraction policy.
- The item schema must identify its category and extraction behavior. Categories must distinguish at least ordinary equipment/items, consumables, quest or instance-bound items, and special or exceptional items. More specific subcategories may be defined when needed.
- Ordinary equipment and items, consumables, quest items, and special items may each have different retention, conversion, expiration, or removal rules. The category alone must not imply an outcome unless its policy explicitly defines one.
- Quest or instance-bound items must be checked against their purpose and quest state so that obsolete instance-specific objects do not become unrestricted persistent-world assets.
- Special items, including artifacts, world cores, cursed items, and instance-exclusive objects, require explicit cross-instance handling rules. Their effects, permissions, and compatibility must be validated before transfer.
- Extraction checks must preserve provenance, legitimate acquisition, ownership, quantity, item state, restrictions, and any valid contracts or third-party claims. An item must not be duplicated, upgraded, converted, or transferred merely because the instance ends.
- The instance closure process must classify and resolve each item through the authoritative rules engine and event pipeline. Unclassified items or missing/ambiguous extraction rules must be held for an authorized ruling rather than decided by the AI GM.
- The extraction policy must be visible to players before they enter the instance, including any category-specific limitations or exceptions. The AI GM cannot invent retention rules or promise that an item can be extracted.
- This policy defines category-based handling; it does not mean item extraction, cross-instance inventory transfer, or closure settlement has already been implemented.


## 86. Extracted items retain their complete state at instance closure

- When an item is eligible for extraction under its category-specific policy, it is transferred with its complete authoritative state as of the extraction snapshot. Instance closure does not automatically restore the item to its pre-instance condition.
- The retained state includes, where applicable, current durability, wear, damage, breakage, repair state, upgrades, enchantments, modifications, attached abilities, curses, corruption, contamination, seals, bindings, charges, uses, cooldowns, and remaining effect durations.
- Negative, harmful, damaged, or restrictive states are retained just as positive enhancements are. The system must not selectively preserve beneficial changes while silently removing drawbacks.
- Temporary effects retain their actual remaining duration and continue, expire, or pause only according to their own explicit time and cross-instance rules. Instance closure must not arbitrarily refresh or reset them.
- The item category extraction policy remains the prerequisite for transfer. This rule defines state preservation only for items that are validly extractable; it does not make an otherwise restricted instance item transferable.
- Item state, ownership, provenance, and any attached claims or restrictions must be reconciled through the authoritative rules engine and event pipeline. No durability, enchantment, curse, modification, charge, or other state may be invented or altered by the AI GM during extraction.
- Any repair, cleansing, dispelling, conversion, or other state change after extraction must be a separate valid action under the applicable rules.
- This policy records the required behavior; it does not mean cross-instance item transfer or state reconciliation has already been implemented.


## 87. Instance currency is cleared when the instance ends

- Currency acquired within an instance is instance-scoped by default and cannot be extracted into the persistent world or a different instance.
- At instance closure, all remaining instance currency held by characters, parties, containers, or other instance entities is closed out and removed from the active instance economy. It does not become persistent character wealth.
- Currency spent, transferred, earned, or lost during the instance remains part of that instance's historical ledger and audit record; clearing the active balance must not erase transaction history.
- This rule applies to currency balances, not automatically to physical items, valuables, trade goods, or other assets. Those are handled by their own item-category extraction policies and must not be silently converted into persistent currency.
- Any currency-like token, voucher, credit, or exchange instrument must be classified explicitly. Unless an authorized rule defines it as an extractable item rather than instance currency, it follows the instance-currency restriction.
- The system must settle and close instance currency through the authoritative ledger and event pipeline, preventing duplicate balances, conversion exploits, or transfer through alternate accounts or containers.
- The AI GM cannot promise, create, convert, or transfer instance currency into persistent-world wealth. Any exceptional cross-instance currency mechanism requires a separately authorized, explicit rule and auditable event; it is not implied by this policy.
- This policy records the required behavior; it does not mean instance-currency settlement or closure has already been implemented.


## 88. Information and knowledge legitimately learned in an instance persist with the character

- Information and knowledge a character legitimately acquires during an instance are retained in that character's persistent memory when the instance ends. Instance closure does not automatically erase what the character learned.
- This includes, where applicable, historical information, observed events, research findings, magical or technical principles, enemy weaknesses, maps and location knowledge, clues, languages, procedures, and other learned information.
- Retention means the character remembers or possesses the knowledge; it does not make the information objectively true, universally accessible, or automatically public. The record must preserve epistemic status such as confirmed, observed, reported, inferred, hypothesized, rumored, disputed, outdated, or disproven.
- Each retained knowledge record must preserve provenance and context, including its source, acquisition method, relevant time and place, confidence, scope, and any limitations. A character must not retain information they did not actually perceive, learn, research, or receive through a valid in-world channel.
- Knowledge about an instance-specific world remains knowledge about that world. It does not imply that the same places, people, laws, magic, technology, or facts exist in another world or instance. Cross-world applicability must be evaluated rather than assumed.
- Knowledge retention does not automatically grant a skill level, attribute increase, special ability, spell, license, physical item, map ownership, or permission. Any mechanical capability or progression must be separately granted under the authoritative rules.
- Private, restricted, secret, or third-party information remains subject to its established confidentiality, ownership, and access rules. A character remembering information does not automatically authorize publication, disclosure to other characters, or access by the AI GM/NPCs who were not entitled to know it.
- Character memory must remain distinct from shared-world canon and NPC knowledge. Other characters and NPCs learn retained information only through a valid communication, observation, research, or other acquisition path.
- The AI GM must not invent memories, silently upgrade rumors into facts, or erase legitimately acquired knowledge at instance closure. Corrections and memory updates must preserve provenance and history through the authorized memory workflow.
- This policy records the required behavior; it does not mean persistent character knowledge storage, cross-instance retrieval, or knowledge transfer controls have already been implemented.


## 89. Character relationship experiences from an instance persist in character memory

- When an instance ends, a character retains the relationship experiences and memories they legitimately formed during that instance. Instance closure does not automatically erase friendships, rivalries, hostility, mentorship, romance, trust, betrayal, promises, debts, or other meaningful interpersonal experiences from the character's memory.
- Retention is from the character's own perspective. It records what the character experienced, believed, felt, promised, or was told; it does not automatically create a persistent cross-instance relationship with the same NPC or make that NPC exist in another instance.
- Character memories and the NPC's own memories, feelings, identity, and relationship state remain separate records. An NPC retains or transfers its own state only when the world lineage and explicit persistence rules authorize it.
- Records must preserve the relationship's context, participants, instance identity, relevant events, time, provenance, and epistemic status. A character's belief that an NPC loved, hated, trusted, or betrayed them must not be silently converted into an objectively confirmed NPC state.
- Retaining a memory does not guarantee that a relationship can be resumed, that an NPC will recognize the character in another instance, or that the same person, identity, world, or continuity exists elsewhere.
- Promises, contracts, debts, ownership claims, marriage, legal status, and other mechanically or legally binding consequences persist beyond the character's memory only when an explicit world, instance, contract, or cross-instance rule authorizes that persistence.
- Emotional memories may continue to affect the character according to the applicable character and psychological rules, but must not automatically grant skills, attributes, abilities, items, permissions, or control over another character or NPC.
- The AI GM must not erase legitimate character relationship memories at instance closure, invent reciprocal feelings or commitments, or assume cross-instance NPC continuity. Other characters and NPCs may learn these memories only through valid in-world information paths.
- This policy records the required behavior; it does not mean persistent relationship-memory storage or cross-instance NPC continuity has already been implemented.


## 90. Physical injuries do not persist from an instance, while soul-level and curse effects do

- When a character leaves or an instance closes, physical injuries and bodily harm acquired within that instance are not carried into the character's persistent cross-instance body state. This includes ordinary wounds, fractures, bodily damage, and other instance-acquired physical injuries; their resolution follows the character's defined exit/reconstitution procedure.
- Effects that directly affect the soul, spiritual essence, or equivalent non-physical core persist beyond the instance when validly acquired. Examples include soul damage, soul corruption, spiritual contamination, possession or binding of the soul, and other explicitly classified soul-level conditions.
- Curses and comparable supernatural afflictions persist when their authoritative effect definition classifies them as persistent cross-instance conditions. This includes curses that may also manifest physical symptoms; their underlying curse is retained even if ordinary physical injury is not.
- A visible bodily symptom must be distinguished from its underlying cause. Removing or restoring physical damage does not automatically remove a persistent curse, soul effect, spiritual contract, or other retained supernatural cause. Conversely, a temporary physical manifestation does not become a permanent soul condition merely because it was caused by magic.
- The character's exit procedure must classify each condition by its authoritative effect definition, cause, target layer (body, soul, mind, or other), duration, and cross-instance persistence flag. Mixed effects must be separated into their independently defined components where possible.
- This rule does not automatically clear ordinary psychological memories or relationship experiences, which remain governed by the character-memory policy. Mental or spiritual mechanical conditions must follow their explicit effect classification rather than being inferred from narrative wording alone.
- The rules engine performs the exit-state reconciliation. The AI GM must not arbitrarily retain physical injuries, erase soul damage, remove curses, or reclassify an effect to change its persistence.
- If an effect lacks a clear classification or cross-instance rule, it must be held for an authorized ruling rather than guessed by the AI GM.
- This policy records the required behavior; it does not mean cross-instance body restoration, soul-condition persistence, or curse reconciliation has already been implemented.


## 91. Ordinary death does not persist across instances, but exceptional death effects may persist

- Ordinary character death within an instance does not, by itself, mean the persistent cross-instance character is dead. When the character exits or the instance closes, ordinary death is reconciled according to the established cross-instance return procedure.
- Death effects that directly destroy, sever, consume, or permanently alter the character's soul or equivalent persistent essence may carry across instances when the authoritative effect definition explicitly says so.
- A curse, contract, soul-binding, conceptual effect, or other supernatural mechanism may also make death persistent or impose a continuing death-related consequence, but only when its defined rules and valid acquisition history support that result.
- The system must distinguish the fact of dying in an instance from the cause and mechanism of death. A normal physical cause of death does not automatically become soul destruction or a persistent death condition.
- If a character is subject to an exceptional persistent death effect, the effect and its consequences must be retained in the character's persistent state. The system must not silently restore the character to ordinary living condition merely because the instance ended.
- Whether an exceptional death effect can be reversed, cleansed, resurrected from, or otherwise remedied is governed by its own authoritative rules. Persistence does not automatically mean irreversibility.
- The exit-state reconciliation must evaluate the death event, cause, target layer, applicable effect definitions, and cross-instance persistence rules. The rules engine is authoritative; the AI GM cannot arbitrarily decide that an ordinary death persists or that a soul-destroying effect disappears.
- If the death mechanism or its persistence classification is undefined or ambiguous, the system must request an authorized ruling rather than infer a permanent consequence.
- This policy records the required behavior; it does not mean cross-instance death reconciliation or exceptional death persistence has already been implemented.


## 92. All acquired mental and psychological conditions persist across instances

- Mental and psychological conditions acquired during an instance persist in the character's cross-instance state when the character exits or the instance closes. This includes fear, stress, trauma, phobias, madness, mental contamination, intrusive thoughts, altered personality traits, memory impairment, and other mental or psychological conditions.
- Persistence applies to both temporary and lasting conditions. Their remaining duration, severity, triggers, symptoms, progression, and treatment requirements must be retained according to their authoritative effect definitions; persistence does not automatically make every condition permanent.
- The character's memories of events and the mechanical or narrative mental condition caused by those events are separate records. Remembering a frightening event does not by itself prove a continuing fear effect, and removing a condition does not automatically erase the memory of the event.
- Mental conditions caused by curses, soul effects, supernatural influence, injury, or ordinary experiences must retain their actual cause and classification. Their persistence under this policy does not reclassify them as physical injuries or soul damage.
- Mental conditions may be treated, reduced, removed, or otherwise changed only through valid in-world methods and authoritative rules. Instance closure alone does not cleanse, reset, or worsen them.
- The rules engine must reconcile and preserve the condition's defined state at instance exit. The AI GM must not arbitrarily erase, intensify, invent, or reclassify a character's mental condition.
- Where a condition's duration, severity, treatment, or cross-instance behavior is undefined, the AI GM must not guess a mechanical outcome; an authorized ruling or explicit rules definition is required.
- This policy records the required behavior; it does not mean persistent mental-condition storage, treatment, or cross-instance reconciliation has already been implemented.


## 93. Cross-instance appearance changes depend on whether entry is soul transmigration or bodily traversal

- The persistence of a character's bodily appearance and physical-form changes is determined by the instance's entry mode, which must be explicitly recorded as either soul transmigration or bodily traversal.
- In soul-transmigration instances, the character's soul or consciousness enters an instance-specific host body or vessel. On exit, the character returns to their persistent original body/form; appearance changes that belong only to the host body do not transfer to the original body.
- In bodily-traversal instances, the character's own persistent body physically enters the instance. Appearance and physical-form changes validly applied to that body during the instance remain when the character exits, subject to the existing rule that ordinary physical injuries do not persist.
- The distinction between bodily appearance/form changes and physical injuries must be maintained. A scar, cosmetic alteration, tattoo, body modification, transformation, or age change is evaluated according to its actual effect definition and the instance's entry mode; ordinary wounds and bodily damage remain governed by the non-persistence rule for physical injuries.
- Effects targeting the soul, spiritual essence, or other persistent non-physical layers are not erased merely because the instance uses soul transmigration. They remain governed by the soul-condition, curse, and mental-condition persistence policies.
- Mixed or ambiguous cases, including transformations that affect both the host body and the soul, must be separated into independently defined components where possible. The AI GM may not choose an entry mode or persistence outcome after the fact to alter consequences.
- Each instance's entry mode must be established before play and stored as authoritative instance data. If it is missing or unclear, appearance changes must not be reconciled by guesswork; an authorized ruling is required.
- This policy records the required behavior; it does not mean soul-transmigration, bodily-traversal, or appearance reconciliation has already been implemented.


## 94. The original body is protected while the character is soul-transmigrated

- When a character enters an instance through soul transmigration and their original physical body remains outside that instance, the original body enters a protected state for the duration of the separation.
- While protected, the original body cannot be injured, killed, infected, aged, altered, possessed, moved, or otherwise affected by ordinary external events or actors. Environmental hazards and hostile actions in the original world cannot affect it during this protected interval.
- The original body does not continue ordinary bodily activities or independently participate in the outside world's events while protected. It is not treated as an autonomous NPC or as an active player-controlled body.
- The protection begins when the soul-transmigration separation is successfully established and ends when the character's soul or consciousness validly returns, or when the instance's authoritative exit procedure otherwise resolves the separation.
- The protection applies only to the original body left outside the instance. It does not grant invulnerability to the host body, vessel, or avatar used inside the instance; those remain subject to that instance's rules.
- Soul-level, mental, curse, and other persistent effects acquired by the character remain governed by their respective cross-instance persistence policies. Protecting the original body does not erase or prevent those effects from being carried by the character.
- The system must record the original body's protected state and the start/end of the protection as authoritative instance-linked state. The AI GM cannot suspend or bypass this protection for narrative convenience.
- This policy records the required behavior; it does not mean original-body protection or soul-transmigration state handling has already been implemented.


## 95. Soul-transfer ability inheritance

When a character enters an instance through soul transfer, the use of the character's original abilities is determined by the nature of each ability:

- Soul-, mind-, and will-based abilities remain available to the transferred character, subject to the instance's applicable rules and any legitimate restrictions.
- Body-dependent abilities are limited by the host body's actual anatomy, physical attributes, organs, and capabilities.
- Bloodline, species, racial, genetic, organ-dependent, and other abilities that require a specific physical body are unavailable unless the host body genuinely possesses the required traits or a valid instance rule explicitly provides an equivalent.
- Abilities with both soul/mind/will and bodily requirements must have their requirements evaluated separately; retaining the non-physical component does not automatically grant the bodily component.
- Equipment effects and other externally sourced abilities are not automatically inherited merely because the character's soul transfers; they follow their own possession, transfer, and instance rules.
- The rules engine determines availability from the recorded ability requirements and the host body's actual properties. The AI GM must not arbitrarily grant or remove abilities.


## 96. Equipment handling during soul transfer

When a character enters an instance through soul transfer:

- The character's original physical equipment remains in the original world and does not accompany the transferred soul.
- This applies to weapons, armor, clothing, accessories, jewelry, artifacts, and other tangible equipment, including items that were equipped or carried before transfer.
- The transferred character may use equipment genuinely available to the host body or obtained within the instance, subject to that instance's ownership, access, and equipment rules.
- Equipment does not become transferable merely because it is soul-bound, mentally linked, magical, or otherwise associated with the character; such properties do not override this rule unless a separately authorized instance rule explicitly defines an exception.
- The original equipment remains associated with the original character and its recorded location/state; it is not duplicated, destroyed, or silently reassigned by the transfer.
- The AI GM must not create, duplicate, or grant substitute equipment as compensation for the transfer.


## 97. Skill proficiency during soul transfer

When a character enters an instance through soul transfer:

- All of the character's original skills, skill levels, proficiency, learned techniques, and accumulated skill growth remain fully retained.
- The host body's lack of prior training does not erase, reset, reduce, or replace the character's recorded skill proficiency.
- The character can attempt to use any retained skill, subject to the instance's rules, the skill's actual requirements, and the host body's physical capabilities.
- Retained proficiency does not grant anatomy, physical attributes, organs, species traits, equipment, or other bodily prerequisites that the host body does not possess.
- Where a skill requires bodily execution, the rules engine evaluates whether the host body can physically perform the required movement or action; any limitation comes from the missing physical prerequisite, not from loss of the character's skill proficiency.
- The AI GM must not arbitrarily reset or downgrade retained skills because of soul transfer.


## 98. Attribute inheritance during soul transfer

When a character enters an instance through soul transfer, attributes are divided by what they fundamentally represent:

- Physical attributes, including Strength, Agility, and Constitution, use the host body's actual recorded values.
- Non-physical attributes, including Intelligence, Spirit, and Willpower (WIL), retain the original character's recorded values.
- Attributes not explicitly listed must be classified by their underlying mechanical function, not merely by their names. Attributes representing bodily capability use the host body; attributes representing the soul, mind, or will use the original character.
- Hybrid attributes or derived values must be recalculated according to their component requirements and the applicable instance rules. The system must not silently treat a hybrid value as wholly physical or wholly non-physical.
- Retaining non-physical attributes does not grant missing bodily structures, physical capabilities, bloodline traits, or equipment. Using host-body physical values does not erase the character's original non-physical attributes.
- The rules engine is authoritative for attribute classification and calculations. The AI GM must not arbitrarily alter attribute values during transfer.


## 99. Talent and lineage inheritance during soul transfer

When a character enters an instance through soul transfer, original talents and lineage traits are classified by their underlying nature:

- Soul-, mind-, spirit-, divinity-, and will-based talents remain with the original character's soul and remain available, subject to their own requirements and applicable instance rules.
- Physical lineage traits, species traits, bloodline characteristics, special physiology, organs, and body-dependent innate abilities depend on the host body's actual properties. They are unavailable if the host body does not possess the required traits or structures.
- Hybrid talents or lineage abilities must be separated into their constituent requirements. The soul-based component may remain, while the physical component is limited by the host body.
- Retaining a soul-based talent does not automatically grant a matching physical bloodline, species, organ, or body transformation.
- The system must record each talent's prerequisites and classify it according to its actual mechanical function. The rules engine determines availability; the AI GM must not arbitrarily grant, remove, or reclassify talents or lineage traits.


## 100. Class and class-progression inheritance during soul transfer

When a character enters an instance through soul transfer:

- The character retains their original class identity, class level, class progression, advancement history, subclass or specialization, and earned class features.
- Soul transfer does not reset, replace, or erase the character's class or class progression merely because the host body has a different background or class.
- Each class feature remains subject to its own actual prerequisites and the applicable instance rules. Features requiring specific anatomy, physical attributes, organs, bloodline traits, equipment, or other bodily conditions are limited by the host body's actual capabilities.
- Features based on the character's soul, mind, spirit, will, or learned class knowledge remain available when their own requirements are met.
- Hybrid class features must be evaluated by their constituent requirements; retaining class identity does not automatically grant missing bodily prerequisites.
- The rules engine determines feature availability and calculations. The AI GM must not arbitrarily change class identity, levels, progression, or feature eligibility.


## 101. Character level and experience during soul transfer

When a character enters an instance through soul transfer:

- The character's general character level, current experience points, and progress toward the next general level use the host body's recorded values rather than the original body's values.
- The original character's general level and experience progression are not applied to the host body during that instance.
- This rule applies specifically to general character level and experience. It does not erase the separately retained skill proficiency, class identity, class progression, class levels, talents, or other advancement records established by the preceding soul-transfer rules.
- Any derived values that depend on general character level must be recalculated using the host body's applicable level and the instance's rules.
- The system must keep the original character's and host body's progression records distinct and must not overwrite or destroy either record during transfer.
- The rules engine is authoritative for level and experience values. The AI GM must not arbitrarily alter, merge, or grant progression.


## 102. Luck inheritance during soul transfer

When a character enters an instance through soul transfer:

- The character retains their original Luck value in full. The host body's Luck value does not replace, reduce, average, or otherwise modify it.
- All existing Luck rules continue to apply to the retained value, including its influence on eligible dice, applicable consumption multipliers, the possibility of Luck falling below zero and representing misfortune, and any events triggered when Luck reaches zero.
- The Luck system remains governed by the authoritative rules engine. The AI GM must not arbitrarily alter the character's Luck value or bypass its established costs and effects.
- The host body's Luck record remains separate and is not overwritten by the transferred character's Luck.


## 103. Resource inheritance during soul transfer

When a character enters an instance through soul transfer, resource pools are classified by their actual source and mechanical nature:

- Soul-, mind-, spirit-, and divinity-based resources retain the original character's current values and maximum capacities, subject to the instance's applicable rules.
- Bodily, physiological, and physical-endurance resources use the host body's current values and maximum capacities.
- Hybrid resources must be separated or calculated from their constituent sources and requirements. The system must not classify a hybrid resource solely by its display name.
- A resource that depends on a bodily organ, biological process, physical attribute, or host-body structure uses the host body's corresponding capacity and current state.
- A resource that is generated or held by the character's soul, mind, spirit, or divinity retains the original character's corresponding capacity and current state.
- The original character's and host body's resource records remain distinct. Transfer must not overwrite, duplicate, or silently merge either record.
- Resource consumption, recovery, regeneration, conversion, and derived limits continue to be governed by the rules engine and applicable instance rules. The AI GM must not arbitrarily change resource values or classifications.


## 104. Resistance inheritance during soul transfer

When a character enters an instance through soul transfer, resistances are classified by their actual source and mechanism:

- Soul-, mind-, spirit-, and will-based resistances remain those of the original character. This includes relevant defenses against mental intrusion, fear, charm, possession, soul damage, and spiritual corruption when those defenses are genuinely based on the original character's soul, mind, spirit, or will.
- Bodily, physiological, biological, and organ-dependent resistances use the host body's actual properties. This includes relevant resistance to toxins, disease, pathogens, physical environmental hazards, and other effects resisted through bodily functions.
- Resistances against curses, holy effects, elemental forces, magic, or other supernatural effects must be classified by the actual mechanism of the resistance, not by the name of the incoming effect. A curse resisted by soul protection uses the original character's soul-based resistance; a toxin resisted by bodily metabolism uses the host body's biological resistance.
- Hybrid resistances must be evaluated by their separate components and requirements. The system must not automatically apply the full original resistance or host-body resistance when only part of its prerequisites are present.
- Original-character and host-body resistance records remain distinct and must not overwrite or merge with one another during transfer.
- The rules engine determines resistance values and checks. The AI GM must not arbitrarily grant, remove, or reclassify resistances.


## 105. Title and achievement inheritance during soul transfer

When a character enters an instance through soul transfer:

- All titles, achievements, honors, milestones, and recorded accomplishments belonging to the original character remain fully retained and recognized as the character's own.
- Their records, descriptions, acquisition history, and any intrinsic mechanical effects remain attached to the original character and are not replaced by the host body's titles or achievements.
- Any title or achievement effects that are defined as intrinsic to the character continue to apply during the instance, subject to their recorded rules and the instance's applicable rules.
- Recognition by NPCs, institutions, factions, or societies is not automatically transferred. Whether others know or acknowledge a title must still follow their actual knowledge, evidence, and the instance's world context; retaining a title does not grant the host body an invented reputation.
- Titles and achievements belonging to the host body remain separate and are not merged into the original character's record.
- The rules engine governs mechanical effects, while NPC knowledge and recognition follow established information-access rules. The AI GM must not fabricate recognition or arbitrarily remove retained titles and achievements.


## 106. Language proficiency during soul transfer

When a character enters an instance through soul transfer:

- All languages the original character has genuinely learned or can use remain known to that character, including spoken, written, signed, constructed, ancient, and supernatural languages where applicable.
- The host body's language knowledge does not replace or erase the original character's language proficiency.
- Languages known only by the host body are not automatically inherited by the transferred character.
- The character does not automatically understand or speak languages they have never learned, including languages unique to the instance, unless a separately applicable ability, translation effect, or instance rule provides that capability.
- Language comprehension and communication must respect the character's actual proficiency level and the medium involved; knowing a spoken language does not automatically grant literacy, and literacy does not automatically grant fluent speech unless the recorded proficiency includes both.
- The rules engine and recorded character knowledge determine language capabilities. The AI GM must not invent language proficiency or grant universal translation without an applicable rule.


## 107. Memory inheritance during soul transfer

Memory inheritance during soul transfer is determined by the individual instance's explicitly defined soul-transfer rules:

- Each instance must define its memory-transfer policy before the relevant character begins the instance. The policy must specify whether original memories are fully accessible, partially sealed or restricted, merged with host-body memories, or handled through another explicitly defined mechanism.
- The policy must distinguish the original character's memories from any memories belonging to the host body. The system must preserve their provenance and must not silently attribute one person's memories or experiences to the other.
- Any sealing, restriction, merging, alteration, or restoration of memories must follow the instance's defined rules and be recorded as an auditable state change.
- The AI GM must not arbitrarily reveal, erase, fabricate, merge, or restrict memories beyond the authorized instance policy and applicable mechanics.
- If an instance's memory-transfer policy has not been defined, the system must not assume a default outcome or silently choose one. The missing rule must be resolved through the authorized instance setup process before it affects play.


## 108. 魂穿時原角色靈魂形態與外觀完整保留

- 當角色以魂穿方式進入副本時，原角色的靈魂本質、靈魂種類、靈魂形態、靈魂外觀及其固有特徵完整保留，不因寄宿身體的種族、血統、生理構造或外觀而自動改變。
- 保留範圍包括但不限於：人類、天使、惡魔、龍等靈魂種類；靈魂的形狀、輪廓、色彩、光環、印記、紋路、靈魂特徵及其他已登錄的固有表現。
- 寄宿身體不會覆蓋、替換、同化或重新定義角色原有的靈魂形態；寄宿身體自身若具有靈魂特徵，應與角色原有靈魂資料分開記錄，不得直接混合。
- 靈魂形態是否能被特定角色、NPC、能力或儀器觀測，以及觀測者能取得多少資訊，仍須依該副本世界觀、觀測能力、感知條件與實際資訊來源判定。靈魂形態完整保留，不代表所有人都能看見或辨識。
- 若副本規則明確涉及靈魂偽裝、封印、遮蔽、變形或其他暫時性效果，僅能依該效果的合法規則改變其可見表現或狀態，不得因此直接改寫角色原始靈魂資料；效果解除後依規則恢復。
- 原始靈魂資料與副本內受到的靈魂層面變化分開保存，所有變更須有合法事件來源及紀錄；AI GM 不得自行改寫、刪除或替換角色原有靈魂形態。


## 109. 魂穿時靈魂相關能力完整保留

- 角色進行魂穿時，所有以角色自身靈魂為來源、核心或作用機制的能力，均完整保留，不因寄宿身體的種類、種族、血統、器官、體質或能力上限而被覆蓋、降級或移除。
- 保留範圍包括但不限於靈魂感知、靈魂操控、靈魂攻擊、靈魂防禦、靈魂移動、靈魂溝通、靈魂修復、靈魂轉移及其他經規則認定屬於靈魂系統的能力。
- 上述能力的原有等級、熟練度、成長紀錄、效果參數及已取得的能力特徵一併保留；其使用仍須遵守原能力明定的消耗、冷卻、前置條件與限制。
- 能力是否能在特定副本世界生效，仍受該副本已明確設定的世界法則、位面規則及有效封印或禁制約束；不得僅因寄宿身體不具備相應生理構造，就判定純靈魂能力無法使用。
- 同時依賴靈魂與肉體、生理器官、血統或外部媒介的混合能力，須按實際作用機制拆分判定：靈魂部分完整保留，肉體或生理部分依寄宿身體及該能力的明確規則判定。
- 系統須將能力來源、作用機制及依賴條件結構化記錄；AI GM 不得自行把肉體能力歸類為靈魂能力，亦不得將靈魂能力錯誤地歸類為肉體能力。分類不明時須交由規則資料或有權限的 GM 確認，不得自行刪除或改寫能力。


## 110. 魂穿時原角色靈魂資源完整保留

- 角色進行魂穿時，所有歸屬於其原有靈魂的能量、資源與容量資料均完整保留，不因寄宿身體的種類、種族、血統、體質、生理構造或資源上限而改變。
- 保留項目包括但不限於靈魂力量、靈魂能量、靈魂容量、靈魂核心、靈魂儲備，以及角色既有設定中其他明確歸屬於靈魂的資源。
- 每項靈魂資源的原始數值、最大上限、當前存量、恢復速率、消耗紀錄及相關狀態均完整繼承；不得自動按比例縮放、重設、合併或以寄宿身體的數值取代。
- 寄宿身體本身具有的能量或資源，與角色原有靈魂資源分開記錄，不因魂穿而自動合併或互相轉換。
- 使用靈魂資源時，依該資源及相關能力原本的消耗、恢復、轉換與限制規則處理；副本世界法則、明確有效的封印或禁制仍可依其規則限制資源的使用或恢復，但不得因此改寫角色原始資源資料。
- 系統須明確標記資源來源及歸屬。AI GM 不得擅自調整靈魂資源數值、上限或恢復規則；任何變更均須有明確規則依據並留下可追溯紀錄。


## 111. 魂穿時所有靈魂類屬性與效果一律保留

- 魂穿時，凡經系統規則認定屬於角色自身靈魂的性質、能力、資源、狀態、效果及防護，均一律完整保留，不限於本文件前述已列舉的項目。
- 保留範圍包括但不限於靈魂形態與外觀、靈魂印記與特徵、靈魂能力、靈魂資源、靈魂防護、靈魂屏障、靈魂抗性、靈魂免疫、靈魂修復能力，以及其他以角色自身靈魂為來源或承載主體的屬性與效果。
- 上述項目的原有數值、等級、上限、當前狀態、持續時間、成長紀錄及既有附帶效果，均依其原始規則與資料完整繼承；不得因寄宿身體不同而自動替換、削弱、重設、縮放或移除。
- 本條作為魂穿時靈魂類項目的總則；本文件其他魂穿條款應與本條一致解釋。若個別項目已有更具體的保留規則，依其具體規則補充，不得將其解釋為縮減本條的完整保留原則。
- 純粹屬於肉體、生理器官或寄宿身體自身的項目，不因本條而轉化為角色原有的靈魂項目。靈魂與肉體混合型項目須依實際作用機制拆分：靈魂部分完整保留，非靈魂部分依相應魂穿規則判定。
- 副本世界法則、明確有效的封印、禁制或其他已設定規則，仍可限制相關靈魂項目的顯現、使用或生效；但除非規則明確造成永久改變，限制不得被當作刪除或改寫角色原始靈魂資料。
- 系統須記錄靈魂項目的來源、分類、原始資料及受到的限制。AI GM 不得自行縮減保留範圍、變更分類或改寫數值；分類不明時須依規則資料或交由有權限的 GM 確認，不得自行作出不利於角色的推定。


## 112. 魂穿時神性、神格與位格依副本規則決定

- 角色進行魂穿時，其原有神性、神格、神職、神位、神之權能、天使位階、惡魔位階及其他具有超自然位階或神聖／神性權限的設定，須依該副本在開局前明確制定的繼承規則處理。
- 副本規則須明確說明各項神性與位格資料在該副本中的保留、可用性、顯現方式、權能範圍及限制；可依副本世界觀設定為完整保留、部分保留、封印、暫不可用或其他具體且可執行的方式，不得只以「依世界觀」等模糊描述帶過。
- 同一角色的神性、神格、神職、位階與各項權能可以分別設定，不要求全部採用相同處理方式；規則須說明其彼此依賴、衝突或替代關係。
- 本條是神性與神格相關項目的特別規則，優先於第 111 節對一般靈魂類項目的完整保留原則；但不代表角色原始資料遭到刪除。系統仍須完整保存角色原有的神性、神格、位格及權能資料，並將副本內的實際可用狀態另行記錄。
- 副本對神性或權能的封印、限制及解除，必須有明確世界法則、事件或規則依據，並記錄其來源與生效範圍；不得由 AI GM 任意增減或永久改寫角色原始資料。
- 神性或位格是否能被 NPC、勢力、神祇或世界機制感知與辨識，仍依其實際感知能力、資訊來源及副本規則判定，不因角色原本具有該身分就讓所有存在自動知曉。
- 若副本未在開局前定義相關繼承方式，須先補足規則並經有權限者確認，才能開始涉及該項目的遊戲流程；AI GM 不得自行猜測處理方式。


## 113. 魂穿時靈魂契約、連結與羈絆完整保留

- 角色進行魂穿時，所有以角色自身靈魂為締結基礎、連結媒介或羈絆核心的契約與關係均完整保留，跨越副本及世界轉移後仍持續存在，不因魂穿、世界隔離或更換寄宿身體而自動解除、失效或暫停。
- 保留範圍包括但不限於靈魂契約、主僕契約、靈魂伴侶關係、靈魂連結、召喚契約、靈魂羈絆、靈魂誓約，以及其他依角色靈魂建立的約定或連結。
- 契約與連結的原始內容、締約對象、雙方權利義務、觸發條件、持續時間、代價、違約後果、連結狀態及既有附帶效果均完整保留；不得因魂穿而自動重設或改寫。
- 契約對象不因角色進入新副本而自動被複製、召喚、傳送或帶入該副本。對象仍依其原本所在位置、世界規則及契約內容存在；跨世界能否通訊、感知、召喚或實際履行契約，依契約本身的明確條件及相關世界法則判定，但不得將暫時無法互動視為契約解除。
- 契約或連結若具有持續消耗、感應、遠距通訊、召喚、共享傷害或其他效果，應依原契約條款及實際可達條件處理；不得自行新增跨世界效果，也不得僅因跨世界而任意取消原有權利義務。
- 契約的解除、修改、轉讓或終止，只能透過原契約明定的條件、所有相關方有效同意，或具有明確規則依據的合法事件完成，並須記錄事件與結果。AI GM 不得單方面替任何一方解除、改寫或偽造契約狀態。
- 系統須分別記錄契約存在狀態、雙方身分、所在世界、當前可互動性及各項效果是否可執行，避免將「契約持續有效」錯誤等同於「所有效果在任何世界都必然可用」。


## 114. 魂穿時原角色的靈魂記憶完整保留，但可依既有規則封印

- 角色進行魂穿時，所有歸屬於其原有靈魂的記憶均完整保留，不因寄宿身體、世界轉移或副本切換而自動遺失、改寫或被寄宿身體的記憶覆蓋。
- 保留範圍包括但不限於前世記憶、靈魂深處的記憶、靈魂傳承、前世經歷，以及其他明確儲存於角色靈魂中的記憶。
- 記憶資料完整保留不代表角色在任何時刻都能自由存取。原本已存在的封印、阻隔或存取條件繼續有效；副本若要新增記憶封印或限制，必須在開局規則中明確定義其適用對象、範圍、觸發條件、解除方式及是否影響記憶存取，不得因此刪除或改寫記憶本體。
- 記憶封印只能限制記憶的讀取、回想或特定使用方式；除非另有明確且合法的規則效果，不能將封印視為記憶已不存在，也不能把封印造成的無法回憶當作角色從未經歷該事件。
- 靈魂記憶與寄宿身體原有記憶分開保存，並標記來源、形成時間、經歷者及可信狀態；兩者不自動融合、互相覆蓋或轉化為對方的親身經歷。
- 本條是魂穿時靈魂記憶的專項規則；與第 107 節的整體記憶繼承政策併行適用。第 107 節決定副本中的記憶存取政策，本條確保原角色靈魂記憶資料完整保留；任何封印或存取限制均須符合兩節規則並留下可追溯紀錄。
- AI GM 不得自行創造角色未曾擁有的靈魂記憶、刪除既有記憶、解除或新增封印，亦不得把推測或 NPC 提供的資訊寫入角色記憶並當作親身經歷。


## 115. 魂穿時原角色的靈魂詛咒與污染完整保留

- 角色進行魂穿時，所有附著、作用或寄生於其原有靈魂的詛咒、污染、腐化、侵蝕及其他負面靈魂狀態均完整保留，不因更換寄宿身體、跨越世界或進入新副本而自動解除、減弱、重置或轉化。
- 保留範圍包括但不限於靈魂詛咒、靈魂腐化、深淵污染、神聖污染、靈魂寄生、靈魂侵蝕，以及其他經規則認定以角色靈魂為作用對象的負面效果。
- 各項狀態的來源、施加者、成因、等級、累積程度、當前數值、持續時間、觸發條件、具體效果、解除條件及既有進展均完整保留；有剩餘持續時間者沿用原有剩餘時間，不因魂穿重新計時。
- 靈魂詛咒與污染在新副本中的作用，原則上沿用其既有規則及效果，不因世界轉移而任意改寫。若其效果確實涉及新副本不存在的法則、媒介或作用對象，須依副本開局前已明確制定的相容性規則處理；不得藉此刪除或降低原始狀態。
- 詛咒或污染的封印、抑制、淨化、解除及轉移，必須符合該狀態本身的規則、有效世界法則或具權限者核准的處理方式，並記錄處理前後狀態與依據。魂穿本身不構成治療、淨化或解除條件。
- 靈魂詛咒與污染須與寄宿身體原有的疾病、毒素、生理異常或身體詛咒分開記錄；混合型效果按實際作用機制拆分，靈魂部分完整保留，非靈魂部分依相應身體繼承規則處理。
- AI GM 不得擅自新增、移除、減輕、加重或改寫角色的靈魂詛咒與污染，也不得將其錯誤歸類為普通身體傷害而在副本結束時清除。


## 116. 魂穿時原角色的靈魂傷勢與損傷完整保留

- 角色進行魂穿時，所有已存在於其原有靈魂的傷勢、損傷及結構性缺陷均完整保留，不因更換寄宿身體、跨越世界或進入新副本而自動治癒、減輕、重置或消失。
- 保留範圍包括但不限於靈魂裂痕、靈魂破碎、靈魂缺損、靈魂衰弱、靈魂核心受損、靈魂結構異常，以及其他經規則認定直接作用於靈魂本體的傷害。
- 各項損傷的部位、範圍、程度、數值、形成原因、發生時間、持續狀態、功能影響及既有修復進度均完整保留；若原規則有持續惡化、恢復或其他時間性變化，則依原規則繼續處理，不因魂穿而重新計算起點。
- 靈魂傷勢與寄宿身體的物理傷勢分開記錄。魂穿不會把原有靈魂損傷轉換成身體傷害，也不會因新身體健康而自動修復靈魂。
- 靈魂傷勢在新副本中的具體功能影響，原則上沿用原有規則；若涉及新世界特有或不存在的法則，須依副本開局前明確制定的相容性規則處理，但不得因此刪除、減輕或重設原始損傷資料。
- 靈魂傷勢只能透過符合其規則的治療、修復、替換或其他合法方式改變；任何治療結果均須記錄處理方式、依據及前後狀態。魂穿本身不構成治療或修復。
- AI GM 不得擅自新增、移除、減輕、加重或改寫角色的靈魂傷勢，也不得將靈魂損傷誤判為不保留的普通身體傷害。


## 117. 魂穿繼承總則：靈魂相關保留，身體相關不保留

- 本節統一確立魂穿時的繼承原則：凡屬於角色自身靈魂的資料、特徵、能力、資源、狀態、效果、成長成果及損傷，原則上完整保留；凡屬於原身體的資料、特徵、能力、資源、狀態、效果及損傷，原則上不隨魂穿帶入寄宿身體。
- 靈魂相關保留範圍不限於本文件已列舉項目，亦不限於角色當前是否能使用或感知；只要依系統規則判定其本質及歸屬為角色自身靈魂，即適用完整保留原則。既有封印、詛咒、污染、傷勢、持續時間及其他狀態依其原規則保留。
- 身體相關不保留範圍包括原身體的外觀、生理構造、種族或血統的肉體特徵、器官能力、身體屬性、身體資源、身體傷勢、疾病及其他依附原身體而存在的資料；魂穿後，相關身體條件以寄宿身體為準，不得把原身體的優勢或損傷直接套用至寄宿身體。
- 靈魂資料與身體資料須分開建檔；混合型項目依實際來源與作用機制拆分，靈魂部分保留，身體部分不保留並依寄宿身體重新判定。不得只因能力名稱含有「靈魂」或「身體」字樣就直接分類，須以其實際本質、來源及依賴條件判定。
- 第 112 節所述神性、神格、神職、神位及神性權能仍屬特別分類，依該節規定由副本開局規則明確設定；不得以本節一般原則跳過其專項設定。
- 本節與既有魂穿專項條款共同適用；既有條款提供具體項目的執行細節，本節提供未列舉項目的統一分類原則。若條款間出現衝突，優先遵守明確的專項規則，並保留原始資料與變更紀錄。
- 副本必須在開局前完成必要的魂穿繼承分類與規則設定。分類不明或規則缺漏時，須由有權限者確認，不得由 AI GM 自行推定為對角色不利的結果。
- 本節確立後，不再逐項向使用者詢問魂穿時其他靈魂或身體項目的繼承選項；後續設計直接依本節及既有專項規則處理。只有在規則彼此矛盾、無法分類或確實需要使用者決定新的例外時，才可提出必要澄清。


## 118. 進入副本時非靈魂類物品依副本規則決定

- 角色進入副本時，原本持有或保管的非靈魂類物品，其是否能攜帶、帶入方式、數量、種類、狀態及使用限制，均由該副本在開局前明確制定的物品繼承規則決定。
- 適用範圍包括但不限於武器、防具、衣物、飾品、消耗品、工具、魔法物品、科技設備、材料、貨幣、容器、載具及其他非靈魂類物品。
- 副本規則須明確列出可攜帶、禁止攜帶、受限攜帶及需轉換形式的物品類別，並說明數量或重量上限、攜帶位置、物品狀態是否保留、能否使用、是否需要通關或檢查，以及物品被限制時的處理方式。不得只以「依副本設定」等模糊文字代替可執行規則。
- 原則上，未獲副本規則允許的物品不得直接帶入副本；其原始所有權、存放位置、完整狀態及歸屬紀錄仍須保留，不得因未能攜帶而被刪除、複製、沒收或視為不存在。
- 若物品因副本規則而被封存、暫存、轉換或限制使用，系統須記錄原物品識別、原始狀態、處理方式、限制條件及返還或解除條件。除規則明確允許外，不得產生物品複製或無來源轉換。
- 物品若具有靈魂綁定、靈魂契約或其他靈魂關聯，不因此自動視為可攜帶；其靈魂關聯依靈魂相關規則保留，物品本身能否進入副本仍依本節及副本物品規則判定。
- 副本必須在開局前完成物品攜帶政策設定，並讓玩家在進入前得知適用限制及其對物品的處理結果。若規則未定義或彼此衝突，須由有權限者確認後才能執行，不得由 AI GM 臨時猜測。
- AI GM 不得擅自增刪物品、改變物品所有權、複製物品或改寫其原始狀態；所有物品轉移、封存、轉換及返還均須經規則驗證並留下可追溯紀錄。


## 119. 原有貨幣與財產留在原世界

- 角色進入副本時，其在原世界持有的貨幣與財產一律留在原世界，不會自動轉移、複製、兌換或轉化為副本內可使用的資產。
- 適用範圍包括但不限於現實世界貨幣、銀行存款、現金、電子支付餘額、證券、債權、房產、土地、企業股份、其他世界的貨幣、貴重資產及其他具有經濟價值或所有權的財產。
- 原有財產的所有權、持有人、數量、位置、權利負擔、保管狀態及其他有效紀錄均持續保留；角色進入副本不構成放棄、轉讓、凍結或註銷原世界財產。
- 原世界財產在副本內不可直接支付、交易、抵押、提領或作為副本經濟系統的資源；除非另有明確且經授權的跨世界交易規則，不得將原世界資產轉換成副本貨幣或購買力。
- 副本內取得的貨幣、積分、財產及其他經濟資產，與角色原世界財產分開記錄，不自動匯入原世界，也不自動取得跨副本通用性。
- 若角色返回原世界，原有財產依其原始紀錄及原世界實際發生的合法事件處理；副本期間不得憑空推定原世界財產已被使用、轉移或增減。
- AI GM 不得擅自轉移、兌換、扣除、沒收或改寫角色原有財產；任何原世界財產變動均須有可驗證的事件、規則依據及完整紀錄。


## 120. 主神空間的人際關係與組織自由

- 主神空間允許角色自由建立、維持及發展長期人際關係，包括但不限於朋友、盟友、戀愛關係、伴侶及其他由角色自主形成的關係。
- 主神空間允許角色自由成立、加入、退出及管理組織或勢力，包括公會、團隊、商業組織、研究團體、社群及其他玩家自創團體。
- 上述關係與組織不受預設的類型或規模限制；其實際成立、成員、權限、資產、設施及影響力，須透過遊戲內有效行動與規則建立，不因單純宣稱而自動取得。
- NPC 對角色及組織的態度、信任、忠誠、合作或拒絕，依其身分、知識、經歷、利益、目標及行為邏輯判定，不因玩家提出要求而無條件服從。
- 主神空間內建立的關係與組織，於角色進入副本時不自動複製成副本當地的人際關係、社會身分或組織；副本中的對應設定依該副本規則處理。
- 角色返回主神空間後，原有關係與組織紀錄及其有效狀態應予保留；除非遊戲事件或明確規則造成變更，不得任意抹除或改寫。


## 121. 主神空間自由交易與系統商店

- 主神空間允許玩家自由交易物品、裝備、材料、貨幣、服務、情報及其他可合法轉讓的內容；玩家可自行協商交易對象、價格、數量、交付方式與交易條件。
- 玩家間交易不得繞過系統既有的物品所有權、持有狀態、交易限制及事件驗證；交易成立與交付須由伺服器驗證並留下可追溯紀錄。
- 主神系統設有官方商店及服務供應機制，向玩家提供裝備、物品及其他可購買內容，也可提供魔法、法術、戰技、武技及其他能力的教授、學習或解鎖服務。
- 系統商店與教學服務的價格及可供應項目由系統規則與內容設定決定；購買或學習須符合該項目的前置條件，並支付指定貨幣。
- 系統商店及服務所使用的貨幣，主要為玩家完成副本並經結算後獲得的獎勵貨幣。副本獎勵須先經正式結算入帳，才可用於主神空間的購買與服務。
- 玩家交易貨幣與系統商店貨幣使用同一套經伺服器記錄的貨幣帳戶及交易驗證機制；除非另有明確規則，不得複製、透支或任意創造貨幣。
- 玩家可自由協商交易，但不得以交易約定要求系統忽略能力前置條件、強制改寫角色資料，或授予交易雙方原本不具備的系統權限。


## 122. 系統商店定期輪替

- 主神系統商店的商品與教學服務採定期更新及輪替制，不保證所有商品或教學內容永久維持上架。
- 每次輪替可更新可購買的裝備、物品、材料，以及可教授或解鎖的魔法、法術、戰技、武技等能力內容。
- 輪替週期與每次供應的品項由主神空間的系統設定決定，並須在玩家可查閱的商店介面標示目前供應內容及下一次更新時間；若尚未確定更新時間，須明確標示而不得虛構倒數。
- 商品輪替只影響未來的購買機會，不得任意收回玩家已購得的物品、已支付的服務或已正式學會的能力。
- 玩家在輪替前已完成付款的購買或教學交易，仍須依交易成立時的內容履行；不得因商店更新而單方面取消或改寫。
- 商店輪替不代表商品必然重新上架；過去曾上架的內容可在後續輪替中再次出現，也可不再供應，依系統內容安排決定。


## 123. 主神空間私人住所自由建置

- 玩家可在主神空間購買、取得、建造、擴建、改造及裝飾個人私人住所或其他私人空間，不限於系統預設房型。
- 私人空間可依遊戲提供的建置規則配置房間、格局、家具、設備、收納空間及裝飾；若系統支援，也可設置工作區、訓練區、展示區或其他功能性設施。
- 玩家可透過系統商店、玩家交易或遊戲內其他合法方式取得建置所需的土地使用權、空間、材料、家具、設備及服務；各項成本依其內容與規模判定。
- 私人住所的建置與改造須透過有效遊戲行動及伺服器驗證完成；不得僅以文字宣稱便取得未支付、未取得或未建成的資產。
- 私人空間的所有權、使用權、訪客權限、共同居住者及管理權限由玩家設定；玩家可邀請他人進入，也可設定限制或撤銷訪問權。
- 私人住所及其內部資產屬於主神空間中的持有物，不會因玩家進入副本而自動帶入副本；返回主神空間後仍保留其有效狀態。
- 系統不得任意刪除、搬移、改造或剝奪玩家已合法取得的私人空間及資產；若遊戲規則允許相關事件，必須有明確條件、事件紀錄及可追溯的狀態變更。


## 124. 主神空間不開放正式商業經營

- 主神空間允許玩家依第 121 節進行個人間的自由交易，包括物品、裝備、材料、貨幣、服務及情報等內容。
- 玩家間交易以個別協商及個別交易為限；玩家不得在主神空間建立或經營正式商業機構、常設商店、店面、企業或其他以持續營業為目的的商業組織。
- 玩家不得以雇用 NPC 或其他玩家的方式建立常態營業團隊，亦不得建立正式的商業服務網絡或以商業機構名義持續對外營運。
- 本節限制的是正式、持續性的商業經營，不禁止玩家成立非營利公會、社團、研究團體、冒險團隊或其他非商業組織；亦不影響玩家依第 120 節建立人際關係及一般組織。
- 玩家可在個別交易中協商服務內容、報酬及交付條件，但不得藉由拆分交易或更換名義，實質規避正式商業經營的限制。
- 主神系統官方商店及系統提供的教學、服務不受本節限制，仍依第 121 節及第 122 節運作。


## 124. 玩家商業活動限制與系統商人收購

- 主神空間不開放玩家建立正式商業店鋪、企業或以持續營利為目的的系統化商業組織；玩家仍可依第 121 節進行自由的個人交易、交換及服務協議。
- 玩家可向主神空間的系統商人提出出售物品或裝備；提出出售不代表系統商人必須收購，商人可依商品類型、需求、庫存、品質、狀態、稀有度及系統商店政策決定是否收購。
- 系統商人拒絕收購時，物品所有權仍歸玩家，不得因提出出售而自動扣除或轉移。
- 系統商人同意收購時，須在交易確認前向玩家顯示收購品項、數量及收購價格；玩家確認後才可完成交易並轉移物品所有權及支付貨幣。
- 系統商人收購的物品可納入系統商店庫存，並以高於收購成本的價格重新上架出售；實際售價依商品價值、供需、稀有度及商店定價規則決定，不要求所有商品採相同加價比例。
- 系統商人收購與轉售屬於主神系統的商店經營機制，不因此賦予玩家開設正式商店或控制系統商店定價、庫存及銷售的權限。
- 玩家向系統商人出售物品及系統商店重新上架商品，均須記錄交易來源、物品狀態、數量、價格及所有權變更，避免物品複製或重複出售。


## 125. 主神空間訓練設施與解鎖

- 主神空間提供玩家可使用的基礎訓練設施，供角色進行一般體能訓練、武器與戰技練習、魔法施放練習及其他基礎能力訓練。
- 基礎設施的具體項目、可訓練內容與使用方式由主神空間設施設定決定；玩家可查閱設施功能及使用條件，不得將未提供的功能視為既有服務。
- 高級訓練設施及特殊訓練功能須透過系統商店購買、支付使用費或符合明確解鎖條件後才能使用；解鎖條件及費用須在使用前清楚顯示。
- 高級設施可依其功能提供更進階或特殊的訓練方式，例如高階戰鬥模擬、特殊環境訓練、魔法控制訓練及其他經系統明確支援的項目。
- 訓練設施只提供其規格明確支援的效果；不得保證訓練必然提升能力，也不得跳過角色能力前置條件、訓練時間、資源消耗或既有成長規則。
- 訓練造成的能力變化、經驗、消耗、傷勢及其他狀態，須依遊戲規則判定並由伺服器記錄；模擬訓練是否造成真實傷害，依該設施明確設定處理。
- 玩家仍可自行安排符合遊戲規則的訓練方式；訓練設施是可用選項，不是唯一訓練途徑。


## 126. 主神空間競技與切磋系統

- 主神空間設有完整的玩家競技與切磋機制，玩家可在符合場地及活動規則的情況下自由發起切磋、約戰、競賽或正式比賽。
- 系統提供競技場及可配置的競技場地，並支援玩家自行組織或參加競技活動；活動可設定參賽資格、隊伍形式、勝負條件、場地規則、時間及獎勵。
- 玩家可建立或參加正式競技賽事，系統可依賽事規則記錄結果、勝敗紀錄、積分、排名及歷史賽事資料。
- 排名與積分依各競技模式或賽事分別計算；不得將不同規則、不同組別或不同競技項目的結果混為同一排名，除非賽事明確採用統一計分規則。
- 競技開始前須明確告知參與者適用的規則、場地效果、勝負條件及傷害處理方式；正式競技的參與者須確認參賽，未同意者不得被強制加入。
- 切磋及競技是否造成真實傷害、死亡、資源消耗或裝備損耗，依該場地與賽事事先公布的規則處理；不得在開始後追溯變更。
- 系統可提供安全模擬、非致命切磋及允許真實傷害的不同模式，但各模式必須清楚區分並在開始前確認。
- 競技結果、排名變動、獎勵及相關狀態變更須由伺服器驗證並記錄；不得由玩家端自行指定或修改結果。
- 玩家可自由觀戰或舉辦活動；觀戰權限、場地使用、報名及獎勵分配依個別活動設定處理。


## 127. 小型多人跑團平台定位與規模

- 本平台定位為小型多人 TRPG／跑團平台，而非大型 MMORPG；主神空間及整體系統設計以約 1 至 10 名玩家同時參與為主要規模，並應能支援少於此人數的遊玩情境。
- 此人數為產品設計與資源配置的目標規模，不構成玩家人數硬性上限；若未來有實際需求，可另行評估擴充。
- 主神空間採功能集中、空間精簡的設計，將商店、訓練設施、競技場、休息與社交空間等必要功能整合於有限且易於理解的區域，不以大型城市或廣闊無縫世界為目標。
- NPC 依實際功能與劇情需求配置，例如系統商人、設施管理者及必要服務角色；不要求建立大量常駐 NPC、人潮模擬或大型城市生活模擬。
- 玩家社交、交易、組織、私人住所、訓練及競技等既定功能仍予保留；小規模定位只影響呈現方式、系統複雜度與資源配置，不得任意刪除已確立的玩法。
- 系統架構優先確保小規模房間、玩家狀態同步、權限管理、事件紀錄及 AI GM 流程穩定；不得為追求大型網遊規模而引入不必要的高併發、巨量世界模擬或複雜經濟系統。
- 主神空間的公共設施以能支援實際玩家互動及跑團流程為原則；不要求為每一類休閒活動建立獨立的大型場景或完整模擬系統。


## 128. 主神空間採功能分頁呈現

- 主神空間採功能分頁式介面，不要求以可探索的實際地圖或場景呈現。
- 玩家透過清楚的功能入口切換主神空間服務，例如系統商店、能力教學、訓練設施、競技系統、私人住所管理、玩家交易及角色社交資訊。
- 各功能頁面應呈現其必要資料、操作選項、使用條件、費用及結果；涉及狀態變更的操作仍須經伺服器驗證並記錄。
- 玩家間社交與互動不因採用分頁介面而取消；平台應提供玩家名單、角色資訊、聯絡或互動入口，以及進行交易、組隊、切磋等操作的適當介面。
- 私人住所可透過獨立管理頁面檢視及編輯；若住所需要呈現空間配置，使用專屬的平面配置或編輯介面，不要求將整個主神空間改為地圖探索模式。
- 主神空間的功能分頁應保持一致的導覽結構，支援桌面及行動裝置操作，避免玩家必須在大量場景或地圖中尋找功能。


## 129. 完整個人資料頁與資訊可見權限

- 每名玩家角色均設有完整的個人資料頁面，作為查看角色資訊及管理可見內容的集中入口。
- 個人資料頁可整合顯示角色基本資料、屬性、能力、技能、裝備、持有物、貨幣與財產、成就、經歷、社交關係及其他已建立的角色資料；實際欄位依角色系統已支援的資料類型呈現。
- 玩家可分別設定個人資料欄位或資料類別的可見權限，例如僅自己可見、指定玩家可見、隊伍或組織成員可見，以及所有玩家可見；系統應提供清楚的權限設定與預覽。
- 未經玩家授權，其他玩家不得透過個人資料頁直接查看被設為私密或受限的資訊；但角色在遊戲中實際展示、使用、公開陳述或被其他角色合法觀察得知的資訊，仍可依遊戲內知識與事件規則被知悉，不因資料頁隱私設定而抹除。
- 個人資料頁的可見權限只控制平台資料頁的直接展示，不會改變角色實際擁有的能力、物品、關係、經歷或其他遊戲狀態。
- 系統管理員及 GM 因執行管理、裁定或遊戲主持職責而需要查看資料時，依既定權限制度處理；不得將管理權限視為一般玩家的公開查看權限。
- 個人資料頁及其權限變更須由伺服器驗證並保存；玩家可隨時調整可見設定，變更不得追溯改寫已合法發生的遊戲事件或其他角色已取得的知識。


## 130. 玩家間角色資料查看限制

- 玩家查看其他玩家角色資料時，只能透過個人資料頁查看對方主動設定為公開的資訊。
- 未公開、僅自己可見或限制特定對象查看的欄位，不得因雙方是隊友、朋友、組織成員或具有其他關係而自動開放。
- 玩家可依第 129 節設定及變更各項資料的可見範圍；其他玩家的查看結果須即時遵守當前有效的公開權限。
- 角色在遊戲中實際觀察、遭遇、聽聞或由對方主動展示而取得的資訊，仍依遊戲內知識來源與 NPC／角色知識規則處理；個人資料頁的隱私限制不會抹除已合法取得的遊戲內知識。
- GM、系統管理員及具備明確職責權限者，依既定管理與主持權限處理；此例外不得擴張為一般玩家可查看未公開資料。


## 131. 完整聊天系統與副本內場內／場外分流

- 平台提供完整聊天系統，至少支援一對一私聊、多人群組聊天、隊伍頻道及組織頻道；各頻道依成員資格與權限控制可讀取及發言範圍。
- 副本介面中的交流明確分為「場內指令／交流區」與「場外聊天區」，兩者在介面、訊息類型及遊戲處理流程上分開。
- 場內指令／交流區用於玩家提交會被視為遊戲行動或角色內交流的內容，例如移動、攻擊、使用能力、調查、互動及角色對話；系統與 GM 依遊戲規則解析、驗證及處理。
- 場外聊天區供玩家進行與當前副本無關的閒聊、討論、詢問規則及玩家間協調；其訊息預設不屬於角色行動、不消耗遊戲時間、不改變副本狀態，也不得被 NPC 或副本角色當成角色已說出口的內容。
- 玩家不得僅因在場外聊天區提及某項行動，就視為已向副本提交或完成該行動；需要執行的遊戲行動必須透過場內指令／交流區正式提交。
- 場內角色對話與場外玩家聊天須有清楚標示，避免 GM、AI 或其他玩家將玩家閒聊誤認為角色發言，或將角色發言誤認為場外討論。
- 場外聊天不會自動向副本 NPC、角色或其他遊戲內資訊接收者公開；場內內容是否能被其他角色知悉，仍依其位置、感官、通訊能力及既定知識來源規則判定。
- 主神空間及副本外的聊天介面亦可使用私聊、群組、隊伍及組織等頻道；副本結束或玩家離開副本，不得使其有權存取的聊天紀錄與頻道關係無故消失。
- 聊天訊息與遊戲指令應使用不同的資料類型及處理路徑；場外聊天不得觸發遊戲事件，場內指令則須經伺服器驗證、權限檢查及事件紀錄。


## 132. GM 公告與系統通知分流

- 平台提供獨立的 GM 公告區與系統通知區，兩者在介面及訊息類型上明確區分。
- GM 公告區由具備該房間 GM 權限的人員發布，用於發布跑團安排、規則說明、劇情外提醒、活動時間、房間公告及其他由 GM 提供的資訊。
- 系統通知區由平台或遊戲系統自動產生，用於通知副本邀請、加入或離開房間、結算結果、交易結果、能力學習結果、系統商店更新、權限變更及其他已定義的系統事件。
- 一般玩家不得冒用 GM 或系統身分發布公告或系統通知；一般聊天訊息亦不得被偽裝成正式公告或系統通知。
- GM 公告與系統通知應具有不同的訊息來源標示及視覺識別，並可連結至相關副本、玩家、交易或系統事件的詳細頁面。
- 系統通知須由實際發生且經伺服器確認的事件產生，不得由客戶端自行偽造；GM 公告則須記錄發布者、發布時間及編輯紀錄。
- 玩家可查看其有權存取的公告及通知紀錄；通知不得因玩家當下離線而無故遺失。


## 133. 不設獨立好友系統

- 平台不建立獨立的好友申請、好友名單、好友分組或好友狀態管理系統；以本平台預期的小規模玩家人數而言，無須增加此類社交管理功能。
- 玩家可透過房間成員名單、隊伍與組織成員資訊，以及既有聊天系統辨識並聯絡其他玩家。
- 一對一私聊及群組聊天依既有頻道權限運作，不以雙方先成為好友為前提；玩家仍可使用平台既有的訊息管理或管理權限處理不受歡迎的互動。
- 不設好友系統不影響玩家建立遊戲內人際關係、組隊、組織或其他已確立的社交玩法。


## 134. 副本開始後禁止中途加入

- 副本正式開始後，禁止新的玩家角色中途加入該副本；此規則適用於一般玩家自行加入及 GM 邀請加入。
- 玩家名單、角色參與資格及初始配置須在副本正式開始前完成確認；副本開始後不得透過新增玩家角色改變既定參與名單。
- 副本開始前，GM 可依房間權限及既定流程調整參與者；正式開始後則鎖定本次副本的參與名單。
- 玩家中途離線或暫時無法操作，不視為新玩家加入；其角色如何暫停、託管或處理，依既有離線及角色行動規則執行，不得藉此建立新的參與者身分。
- 若需讓新玩家參與，應另行建立新的副本場次，或在本次副本結束後安排後續場次；不得以臨時加入方式破壞副本內既有事件、資訊及公平性。


## 135. 副本進行中的玩家退出限制

- 玩家可在副本進行期間主動退出，但戰鬥進行中或 GM 已標記為重要劇情階段時，不允許玩家直接執行正常退出流程。
- 「戰鬥進行中」以戰鬥遭遇開始至該遭遇正式結束為準；「重要劇情階段」須由 GM 在階段開始前或依明確劇情事件標記，並向玩家顯示目前處於退出限制狀態及其原因。
- 不得將一般探索、日常對話或未被標記的重要場景任意視為重要劇情階段，以免無限制阻止玩家退出。
- 退出限制解除後，玩家可正常提出退出；系統依既有退出及離線角色處理規則處理其角色，不得將退出申請視為角色已在遊戲世界中瞬間消失。
- 若玩家因斷線、裝置故障或其他非自願因素離開，應視為非自願離線，而非主動退出；其角色依既有離線規則處理，不得因退出限制而被視為違規主動退出。
- GM 可依房間管理權限處理特殊情況，但不得藉由任意標記戰鬥或重要劇情階段，永久剝奪玩家正常離開副本的權利。


## 136. 玩家 AFK 時的角色處理

- 玩家主動標記暫時離開（AFK）時，其角色立即進入暫停狀態，不再自行提交新行動、移動、對話或其他需要玩家決策的行為。
- AFK 角色不得由 GM、AI GM 或其他玩家代替作出自主決策；除非玩家事先明確授權某項有限操作，否則不得推定玩家同意任何行動。
- 若當前場景允許安全暫停，副本流程應等待該玩家返回後再繼續涉及其角色的部分。
- AFK 不等同於退出副本，也不會自動移除角色、解除隊伍關係或觸發角色離場。
- 若角色正處於戰鬥或其他無法安全暫停的情況，系統仍須保留其玩家控制權；該角色不執行新的主動行動，並依既有戰鬥與時間規則處理其未行動回合及可能承受的環境後果，不得由 GM 擅自替玩家選擇行動。
- AFK 狀態應向同場玩家顯示，玩家返回後可解除 AFK 並恢復操作。


## 137. 副本內死亡與復活規則

- 每個副本必須在正式開始前，明確定義角色死亡後的處理方式，以及是否存在復活機制。
- 復活是否可行、可使用的技能／道具／儀式、必要條件、限制、代價與時限，均由該副本規則決定。
- 若副本未明確提供復活方式，GM、AI GM 與玩家不得自行假設存在可用的復活機制。
- 副本規則可以設定完全不可復活、有限條件復活，或存在多種復活途徑；不得因玩家提出要求而臨時改寫既定規則。
- 死亡與復活的結果必須依副本規則記錄，並與既有靈魂保留、身體傷害及跨副本繼承規則保持一致。
- 副本開始後，除非原規則明確授權動態變更，否則不得追溯修改死亡與復活條件。


## 138. 副本全滅與立即結束

- 當副本內所有仍具備參與資格的玩家角色均死亡，且不存在仍在場或可繼續行動的玩家角色時，判定為玩家全滅。
- 判定全滅後，副本立即進入結束流程，不自動追加被俘虜、救援或其他團滅後續劇情。
- 系統停止該副本的一般遊戲流程，鎖定最終狀態並執行既定結算。
- 結算內容依副本開始前公布的規則處理，包括任務結果、獎勵、懲罰、死亡及跨副本保留事項。
- 若副本存在明確定義的復活機制，應先依該機制判定角色是否仍可復活或繼續參與；只有確認所有玩家角色均無法繼續參與時，才成立全滅。
- GM 不得在全滅後臨時創造救援或復活事件，以撤銷已成立的全滅結果。


## 139. 副本結束後的完整紀錄查閱

- 副本正式結束並完成結算後，所有參與該副本的玩家均可查閱該副本的完整紀錄。
- 完整紀錄包含玩家提交的行動、角色對話、骰子結果與判定過程、戰鬥回合、傷害與狀態變化、NPC 行動、事件觸發、任務進度及最終結算。
- 紀錄應保留事件發生順序與必要時間資訊，並能區分玩家行動、GM 裁定、系統規則判定及 AI GM 生成內容。
- 副本進行期間仍依原有資訊可見性與角色知識規則運作；完整紀錄權限僅在副本結束後開放，不代表角色在副本中曾經知曉所有資訊。
- 完整紀錄不得因 GM 或 AI GM 的事後整理而任意刪改；若需更正技術性錯誤，必須保留更正前內容、修正內容及更正原因。
- 玩家只能查閱自己曾參與的副本紀錄；不得因此取得未參與副本的私人紀錄。


## 140. 副本結束後的戰鬥紀錄呈現方式

- 副本結束後提供文字形式的完整紀錄，不提供可播放、逐格重現或可操作的戰鬥回放。
- 戰鬥文字紀錄應保留回合順序、參與角色、行動內容、骰值與判定結果、位置或距離變化、傷害、狀態效果及回合結束狀態等已記錄資訊。
- 紀錄以事件時間順序呈現，並可按回合或事件類型查閱。
- 不得為了製作文字紀錄而省略第 139 節要求公開的完整副本資訊。
- 本規則僅限制戰鬥回放功能，不影響副本結束後完整文字紀錄的查閱權限。


## 141. 副本紀錄註記功能

- 平台不提供在副本紀錄中新增個人註記、評論或標記的功能。
- 玩家仍可查閱第 139 節規定的完整副本文字紀錄，但不得在平台內修改紀錄或附加註記。
- 此限制不影響一般聊天功能，也不影響 GM 依既有權限發布公告或系統通知。


## 142. 副本房間、開團申請、觀察員與房間 AI GM 金鑰

- 平台採用「一個副本一間獨立房間」的運作模式。每間房間具有獨立的成員名單、房間狀態、劇本設定、聊天區、參與者與副本紀錄。
- 所有玩家均可提出開團申請並建立副本房間，不以管理員或固定 GM 身分作為申請前提。開團申請須填寫該副本開始所需的基本設定，並依平台既有規則完成開始前確認。
- 平台允許多間副本房間同時存在並各自進行。各房間的遊戲狀態、時間流程、成員、AI GM 設定與紀錄彼此隔離，不因其他房間的活動而互相干擾。
- 玩家可以申請加入房間成為正式參與者，也可以申請成為觀察員。是否接受申請及房間名額等條件由該房間的開團設定決定。
- 觀察員不列入副本玩家名單，不建立或操作副本角色，不提交遊戲行動、不參與判定或投票，也不影響副本時間與遊戲狀態。觀察員僅能查看房間授權其觀看的副本進行資訊；不得取得超出觀察權限的 GM 秘密資料或未公開資訊。
- 房間須提供 AI GM API 金鑰輸入欄位。副本正式開始前，房間內任何人均可提交可用的 API 金鑰，供該副本的 AI GM 使用；提交者不因此自動取得 GM 權限或改變房間既有權限。
- API 金鑰須經有效性檢查後，才能設定為該副本的 AI GM 金鑰。若有多個金鑰提交，系統須明確顯示目前採用的金鑰設定，並以最後一次成功驗證且被房間採用的設定為準；不得在副本進行中因其他房間或未授權操作而更換。
- AI GM 金鑰設定屬於單一副本房間的獨立設定，不得自動套用至其他房間。副本正式開始後鎖定該副本的 AI GM 金鑰設定；若未提供有效金鑰，該房間依平台既有不使用該 AI GM 金鑰的備援方式運作，不得偽稱 AI GM 已成功啟用。
- API 金鑰屬於敏感憑證。介面不得向房間其他成員公開完整金鑰；不得寫入公開副本紀錄、一般聊天或客戶端持久儲存。金鑰僅能在執行 AI GM 請求所需的受控伺服器端流程中使用，並遵守既有金鑰不長期保存的安全原則。
- 房間可在副本正式開始前管理參與者與觀察員名單。副本正式開始後，依既有規則鎖定玩家名單，不允許新玩家中途加入；觀察員亦不得在開始後藉由轉換身分而成為該副本玩家。


## 143. AI GM 權限、最高管理者覆核與玩家否決指令

- 使用房間 API 金鑰啟用 AI GM 後，AI GM 為該副本的主要劇情主持與裁定執行者；房間建立者不會因此自動取得真人 GM 權限，僅保有一般房間管理權，例如管理房間資訊、申請名單及開團前設定。
- 平台帳號身分具有「最高管理者」權限者，擁有跨房間的最高管理權，可隨時檢視、修正、撤銷或要求 AI GM 重新生成其內容與裁定。此權限不受房間建立者、AI GM 或一般房間設定限制。
- 最高管理者對 AI GM 的修改必須透過平台授權的管理介面或管理指令執行，並記錄操作者、時間、修改前內容、修改後內容及原因；不得將最高管理者的修改偽裝成 AI GM 原始輸出。
- 正式參與副本的玩家可以使用平台指定的「否決／覆核」指令，對其認為不符合副本設定、既有世界觀、已知事實或已公布規則的 AI GM 輸出提出異議。
- 玩家提出否決後，系統暫停執行該項有爭議的 AI GM 輸出及其後續依賴行動，將原輸出、相關副本設定、事件紀錄與玩家異議一併交由 AI GM 重新檢視。
- AI GM 重新檢視時，必須核對副本既定設定、已發生事件、角色可知資訊、規則及因果一致性；不得只因玩家提出否決就無條件接受玩家主張，也不得忽略異議而直接沿用原輸出。
- 重新檢視後，AI GM 必須給出修正後結果，或說明原輸出仍符合設定與規則的理由。若確認原輸出錯誤，須修正副本狀態並保留更正紀錄；若確認原輸出正確，則可依規則繼續執行。
- 玩家否決指令只會觸發覆核，不會直接賦予玩家 GM 權限，也不允許玩家藉此任意改寫劇情、規則或其他角色行動。
- 否決與覆核應針對具體輸出或裁定，並留下提出者、時間、爭議內容、覆核結果及狀態變更紀錄。覆核期間不得先行套用尚未確認的爭議結果。
- 觀察員不得使用玩家否決指令；只有正式參與該副本的玩家可以提出覆核。


## 144. 玩家否決 AI GM 輸出的使用次數

- 正式參與副本的玩家提出 AI GM 輸出否決／覆核的次數不設上限。
- 玩家只要對具體輸出或裁定存在合理疑慮，即可提出覆核，不得以每場次、每人次數或固定額度為由拒絕。
- 每次否決仍須遵守第 143 節的覆核流程，並指出欲覆核的具體輸出或裁定；系統應自動附上相關副本設定及事件脈絡，降低玩家重複整理資料的負擔。
- 不得因玩家曾多次提出覆核，就降低其後續覆核的優先級或直接忽略其異議。
- 若玩家反覆針對同一內容提出完全相同的覆核，系統可以提示已有覆核結果並提供查看紀錄的方式，但不得因此取消玩家再次提出異議的權利。
- 無次數上限不代表玩家可以直接中止整個副本或改寫遊戲狀態；每次覆核僅依第 143 節處理其指定的爭議內容。


## 145. AI GM 覆核後的最終處理與最高管理者申訴

- AI GM 完成玩家否決／覆核程序後，可以維持原判，但必須提供清楚的理由，並指出所依據的副本設定、既有事件、角色可知資訊或規則。
- 若 AI GM 認定原輸出有誤，應修正輸出及受影響的副本狀態，並保留修正前後紀錄。
- 玩家對覆核結果仍不認同時，可以隨時向平台最高管理者提出申訴，不限申訴次數。
- 申訴應附帶原始 AI GM 輸出、玩家提出的異議、AI GM 覆核理由及相關事件紀錄，供最高管理者檢視。
- 最高管理者可以維持 AI GM 原判、要求重新檢視、直接修正錯誤內容，或撤銷不符合副本設定與規則的裁定。
- 最高管理者的申訴裁定為平台層級的最終處理結果；AI GM 必須依裁定更新或維持副本狀態。
- 申訴期間，除非最高管理者要求暫停，副本可依 AI GM 當前有效裁定繼續進行；若申訴涉及可能造成不可逆狀態變更的重大爭議，最高管理者可先行要求暫停相關行動。
- 所有申訴與處理結果均須記錄提出者、時間、爭議內容、裁定理由及狀態變更；不得將最高管理者的介入偽裝成 AI GM 原始判斷。


## 146. 副本開始後的房間設定鎖定與最高管理者例外

- 副本正式開始後，房間建立者及一般房間成員不得修改該副本的房間設定、劇本設定、遊戲規則、參與者名單或其他會影響副本運作的設定。
- 副本開始前完成的設定於正式開始時鎖定；一般房間管理權不包含副本開始後變更已鎖定設定的權限。
- 帳號具有「最高管理者」身分者不受上述設定鎖定限制，可以在副本進行期間隨時修改房間設定、劇本內容、規則及其他副本資料。
- 最高管理者的修改權限不代表可以中途加入副本成為正式玩家或操作玩家角色。最高管理者在副本開始後進入該房間時，只能以觀察員身分觀看，不列入玩家名單、不提交角色行動、不參與遊戲判定，也不影響副本時間。
- 最高管理者即使以觀察員身分進入，仍保有其平台層級的管理權限，可透過管理介面執行前述設定修改及 AI GM 覆核／修正；此類管理操作不得被視為玩家角色行動。
- 最高管理者對副本所做的任何修改，均須留下操作者、時間、修改前後內容及原因，並清楚區分於 AI GM 原始輸出與一般遊戲事件紀錄。
- 最高管理者的觀察員身分不會授予其角色內知識；其平台管理權限與副本角色可知資訊必須分開處理。


## 147. 副本房間人數上限

- 每間副本房間由開團者在正式開團前自行設定正式玩家人數上限。
- 房間建立時應提供人數上限設定；開團者可依劇本需求設定適當名額，不受平台統一固定玩家人數上限限制。
- 正式玩家名額與觀察員名額分開計算；玩家人數上限只計算正式參與副本的玩家，不將觀察員計入。
- 房間應清楚顯示目前正式玩家人數、玩家上限、已申請名額及觀察員人數。
- 當正式玩家名額已滿時，不得再接受新的正式玩家加入申請；觀察員申請則依房間另行設定的觀察權限及容量處理。
- 人數上限及已接受的玩家名單於副本正式開始時鎖定；開始後不得由開團者或一般成員增減名額或加入新玩家。最高管理者仍依第 146 節保有平台管理權限。


## 148. 觀察員申請與房間批准

- 任何使用者均可向副本房間提出觀察員申請；提出申請不代表立即取得房間觀看權限。
- 觀察員必須經該房間開團者批准後，才能進入房間並觀看副本。
- 開團者可以接受或拒絕觀察員申請，並可在副本開始前管理已批准的觀察員名單。
- 觀察員申請與正式玩家申請分開處理；批准成為觀察員不會占用正式玩家名額，也不會賦予玩家身分或遊戲參與權。
- 副本開始後，觀察員名單依既有房間規則鎖定；不得藉由新申請或身分轉換加入成為正式玩家。最高管理者依第 146 節可直接以觀察員身分進入，不受一般申請批准流程限制。


## 149. 副本房間公開列表與進入權限

- 所有副本房間均公開顯示於平台房間列表，使用者可以搜尋及瀏覽房間。
- 房間列表與未進入房間時可查看的資訊，僅顯示公開資訊，例如房間名稱、劇本簡介、目前狀態、玩家名額、觀察員申請方式及開團者設定為公開的其他資訊。
- 房間公開顯示不代表任何人都能直接進入。正式玩家仍須依房間的玩家申請與批准流程取得參與資格；觀察員仍須依第 148 節取得開團者批准。
- 未獲批准者不得進入房間內部頁面、聊天區或副本即時內容，也不得查看未公開的角色資料、劇本細節、GM 資訊及房間內部紀錄。
- 房間列表應清楚標示目前是否招募玩家、是否接受觀察員申請，以及名額是否已滿，避免使用者將「公開可搜尋」誤認為「可自由進入」。
- 本平台不提供隱藏房間或私人房間模式；所有房間均可被搜尋發現，但實際進入權限仍由房間批准規則控制。


## 150. 公開房間列表的副本狀態顯示

- 公開房間列表必須顯示每間房間目前的副本狀態，使用者無須進入房間即可辨識其狀態。
- 狀態至少包含「準備中」、「招募中」、「進行中」及「已結束」。
- 「準備中」表示房間已建立，開團者仍在設定劇本、規則、AI GM 或其他開團條件，尚未正式開放招募或開始副本。
- 「招募中」表示房間已開放正式玩家申請，且副本尚未正式開始。
- 「進行中」表示副本已正式開始，玩家名單及一般房間設定已鎖定，不再接受新玩家加入。
- 「已結束」表示副本已結束並進入結算或結算完成狀態；列表可另外顯示是否已完成結算。
- 房間狀態由系統依實際房間流程更新，不得只依開團者手動輸入而與實際狀態不符。
- 房間列表可同時顯示玩家名額使用情況及是否接受觀察員申請，但不得因此公開房間內部資訊。


## 151. 已結束副本房間的保留期限與封存

- 副本結束並完成結算後，房間不立即刪除；系統保留房間及其完整紀錄一段固定期限，期限屆滿後自動封存。
- 封存期限採平台統一設定，適用於所有已結束副本，不由個別開團者自行延長或縮短。
- 保留期間，原參與者及已獲准的觀察員可以重新進入房間查看副本完整文字紀錄及結算結果；不得重新開始或修改已結束的副本。
- 封存後，房間不再出現在一般進行中房間列表，也不再提供一般房間互動；完整紀錄依平台的紀錄保存政策轉入封存查閱方式。
- 封存不代表立即刪除紀錄；封存資料的後續保存期限、存取權限及最終刪除方式由平台資料保存政策另行規範。
- 封存期限及封存狀態由系統自動管理，並向參與者顯示預定封存時間。


## 152. 已結束副本房間的保留期限

- 已結束副本房間的保留期限固定為 3 天，自副本完成結算並正式標記為「已結束」時起算。
- 三天期限內，原參與玩家及已獲准的觀察員可以重新進入房間查看完整紀錄與結算結果。
- 三天期限屆滿後，系統自動將房間轉為封存狀態，並依第 151 節規則停止一般房間互動及一般列表顯示。
- 若副本已結束但尚未完成結算，保留期限尚不開始計算；系統應在結算完成、狀態正式轉為「已結束」時開始計時。
- 房間頁面應顯示剩餘保留時間或預定封存時間。


## 153. 封存副本紀錄的雙重查閱入口

- 副本房間依第 152 節於結算完成三天後自動封存；封存不刪除紀錄。
- 平台同時提供兩種查閱入口：
  1. **個人副本紀錄頁**：每位玩家可查看自己曾正式參與的副本；觀察員可查看自己曾獲准觀察的副本，並清楚標示其觀察員身分。
  2. **封存副本列表**：原正式參與者及曾獲准觀察的使用者，可從封存列表重新進入該副本的唯讀紀錄頁。
- 兩種入口指向同一份封存紀錄，不建立重複副本或不同版本。
- 查閱權限以該副本結束時的正式玩家名單及觀察員名單為準；未曾獲准進入該房間的使用者不得藉由列表或個人頁取得紀錄。
- 封存後房間內容、結算結果及完整紀錄均為唯讀；不得重新開團、提交遊戲行動或修改紀錄。
- 最高管理者仍依平台管理權限查閱及管理封存資料，相關管理操作須留下紀錄。


## 154. 封存副本紀錄下載

- 封存副本提供完整紀錄下載功能，支援 TXT 與 PDF 格式。
- 下載權限適用於該副本結束時名單內的正式參與玩家及已獲准觀察員。
- 下載內容包含副本基本資訊、參與者與觀察員名單、依時間排序的完整紀錄、骰值與判定、戰鬥紀錄、事件、AI GM 輸出、覆核與申訴結果、結算內容，以及必要的系統狀態變更紀錄。
- 匯出內容須保留時間順序、事件來源與說話者身分，並區分玩家行動、GM 裁定、AI GM 生成內容及系統紀錄。
- 匯出檔案應標示副本名稱、識別碼、結束時間、匯出時間及格式版本，方便辨識與保存。
- 下載檔案為唯讀副本，不得回傳匯入以修改平台內的原始紀錄。
- 不得因提供下載而洩漏使用者原本無權查看的隱藏資訊、其他副本資料、API 金鑰或平台機密；匯出範圍依該副本授權查閱內容決定。
- 下載行為不改變封存資料及其保存期限。


## 155. 副本紀錄瀏覽方式

- 副本紀錄不提供全文搜尋、關鍵字搜尋或進階篩選功能。
- 使用者透過時間順序瀏覽完整紀錄，系統依事件發生順序呈現內容。
- 紀錄頁可按既有時間順序分段載入或分頁，以避免一次載入大量內容；分段載入不得改變事件排序或省略紀錄。
- TXT 與 PDF 匯出檔同樣依時間順序排列，不額外提供搜尋索引或篩選結果。
- 本節僅限制副本紀錄的查閱介面，不影響遊戲進行中的必要即時訊息、通知或系統管理功能。


## 156. 玩家個人資料的副本經歷展示

- 玩家個人資料頁可公開顯示該玩家曾正式參與的副本名稱。
- 不公開副本結果、通關狀態、成就、獲得物品、角色表現、完整紀錄或其他副本內細節。
- 觀察員經歷不列入正式參與副本經歷，避免將觀看誤認為實際參與。
- 副本名稱以該副本正式結束時的名稱為準；若副本尚未結束，不列入已完成經歷。
- 此展示僅呈現副本名稱，不代表其他使用者因此取得該副本房間、參與者資料或紀錄的查閱權限。


## 157. 副本經歷公開設定限制

- 玩家個人資料中符合第 156 節條件的正式參與副本名稱一律公開。
- 玩家不能隱藏全部或個別副本經歷，也不能自行切換其公開狀態。
- 公開範圍僅限副本名稱；副本結果、成就、獲得物品、角色表現及內部紀錄仍不得公開。
- 觀察員經歷不列入正式參與經歷。
- 系統不得因副本名稱公開而擴大其他使用者對副本房間或紀錄的存取權限。


## 158. 玩家副本參與次數公開展示

- 玩家個人資料公開顯示正式參與過的副本總次數。
- 每個正式開團且玩家已列入正式玩家名單的副本，計為一次參與；僅申請、旁觀、未獲批准或開團前取消者不計入。
- 同一副本無論玩家進出房間、斷線重連或重複查看紀錄，均只計算一次。
- 副本是否成功完成、失敗、全滅或中途結束，不影響參與次數；本欄位只呈現總參與次數，不拆分勝敗或完成次數。
- 參與次數於副本正式開始時登記，並以平台副本識別碼去重。


## 159. 玩家累積遊戲時數的個人資料展示

- 玩家個人資料不公開顯示累積遊戲時數。
- 個人資料頁不提供總遊戲時數、單一副本遊玩時數或平均遊玩時數等公開統計。
- 平台如因營運、除錯或系統管理需要記錄時間資料，該資料仍屬內部資料，不得因此自動顯示於玩家個人資料。
- 本節不限制副本內的遊戲時間、回合時間或事件時間戳記等必要功能。


## 160. 玩家最近登入時間的個人資料展示

- 玩家個人資料不公開顯示最近一次登入時間或日期。
- 個人資料不提供可推算最近登入時間的相對狀態，例如「剛剛上線」、「數小時前登入」或「最後活躍於」。
- 本節僅限制個人資料的公開展示，不妨礙平台為登入安全、工作階段管理及營運維護而在內部處理必要的登入資料。
- 本節不決定玩家是否在線上的即時狀態是否能在其他介面顯示；該項目如有需要另行規範。


## 161. 玩家在線狀態的公開展示

- 平台不在玩家個人資料或其他一般使用者可見的公開介面顯示在線／離線狀態。
- 不提供「目前在線」、「離線」或其他可直接判斷玩家即時連線狀態的公開標記。
- 本節不影響副本房間內為執行遊戲所必須顯示的角色可操作狀態、AFK 狀態或連線中斷提示；此類資訊僅依既有房間權限向相關成員呈現。
- 平台可在內部處理連線狀態，以維持即時通訊、工作階段與斷線恢復功能。


## 162. 玩家帳號註冊日期的公開展示

- 玩家個人資料不公開顯示帳號註冊日期、註冊年份或加入平台時長。
- 不提供可由公開資料推算帳號建立時間的提示或標籤。
- 平台仍可在內部保留必要的帳號建立時間資料，以供帳號管理、安全稽核及系統維護使用。


## 163. 特殊稱號的個人資料展示設定

- 平台管理者授予玩家的特殊稱號，是否展示於個人資料由玩家自行選擇。
- 玩家可逐一設定每個已持有特殊稱號的公開／隱藏狀態，不影響稱號本身的持有、效果或有效性。
- 新獲得的特殊稱號預設為隱藏，玩家主動開啟展示後才會公開。
- 玩家只能設定自己持有的稱號；不得藉由展示設定修改稱號名稱、來源、授予者或效果。
- 隱藏稱號不得出現在其他一般使用者可見的個人資料、公開列表或展示介面；最高管理者仍可依平台管理權限查看完整資料。
- 稱號在副本內是否生效及其他角色能否得知，依該稱號規則與副本內資訊可見性判定，不由個人資料展示設定決定。


## 164. 玩家個人資料自我介紹欄位

- 玩家個人資料不提供自我介紹欄位。
- 玩家不能在個人資料中自行輸入自由文字簡介、個人宣言或其他同類型介紹內容。
- 本規則不限制玩家在平台聊天、私人訊息、組織或副本場外聊天區正常發言；這些內容不會自動成為個人資料介紹。
- 個人資料僅展示平台既定欄位及依各自規則允許公開的資料。


## 165. 個人資料頭像採用角色立繪

- 玩家個人資料不使用獨立的帳號頭像；頭像直接採用玩家角色的立繪。
- 玩家可從自己擁有且已建立立繪的角色中，選擇一名作為個人資料的代表角色，其立繪即顯示為個人頭像。
- 頭像顯示使用角色資料中已登記的立繪，不另行要求玩家上傳一張獨立頭像。
- 更換個人資料代表角色只改變公開頭像，不會變更角色所有權、角色狀態或副本內角色。
- 若玩家尚無可用角色立繪，系統顯示統一預設圖示；不得擅自生成或套用其他玩家的角色立繪。
- 角色立繪的公開展示仍須遵守角色資料及個人資料的既有可見性規則。


## 166. 每位玩家限有一名角色

- 平台採一名玩家帳號對應一名正式角色的制度；每位玩家只能建立及持有一名角色。
- 玩家個人資料頭像直接使用該名角色的立繪，不需要也不提供多角色代表角色選擇功能。
- 角色立繪更新後，個人資料頭像同步使用最新有效立繪。
- 玩家不能透過建立分身角色、額外角色欄位或切換角色的方式繞過一人一名角色限制。
- 角色死亡、退出副本或副本結束，不會自動產生第二名角色；角色死亡後的處理依平台既定死亡、復活及角色延續規則辦理。
- 最高管理者依平台管理權限處理帳號或角色異常，但不得將一般玩家的一人一角色制度默認為多角色制度。


## 167. 角色投稿時提交立繪

- 玩家建立並投稿角色時，必須一併提供該角色的立繪；立繪屬於角色投稿資料的一部分。
- 角色投稿通過並建立正式角色後，投稿時附帶的立繪即作為該玩家個人資料頭像及角色主要展示立繪。
- 不另設獨立帳號頭像上傳流程，也不要求玩家在角色建立後再次選擇代表角色。
- 立繪須符合平台圖片格式、檔案大小及內容規範；不符合規範時，系統應提示投稿者修正，不能擅自以其他角色圖片替代。
- 若角色投稿尚未通過，該立繪不得作為正式公開頭像；投稿者可依角色投稿流程修正或重新提交。
- 角色立繪後續如需更換，應透過角色資料修訂流程處理，並保留必要的審核及變更紀錄。


## 168. 角色立繪修改權限

- 角色投稿通過並建立正式角色後，角色立繪固定，普通玩家不得自行替換、修改或重新上傳立繪。
- 只有平台最高管理者可以修改正式角色立繪。
- 最高管理者修改立繪時，須透過管理介面執行，並記錄操作者、修改時間、修改前後的立繪版本及修改原因。
- 修改後的立繪同步作為角色主要展示立繪及玩家個人資料頭像。
- 立繪修改不得藉此變更角色的種族、外觀設定以外的角色資料、能力、背景或其他遊戲數值；如需修改其他角色資料，依相應規則另行處理。
- 最高管理者不得以修改立繪為由，擅自變更角色在副本中的既有狀態或遊戲紀錄。


## 169. 個人資料中的角色基本資訊展示

- 玩家個人資料不公開顯示角色的基本資訊欄位，包括但不限於種族、性別、年齡、職業、等級及能力數值。
- 一般使用者在個人資料頁只能看到角色立繪，以及依第 156 至 158 節規則公開的副本經歷名稱與正式參與總次數。
- 不因角色立繪、公開副本名稱或參與次數而推導、補充或展示未允許公開的角色基本資訊。
- 本節僅限制公開個人資料頁；副本內角色資訊的可見性仍依角色觀察、角色知識及該副本既定規則判定。
- 最高管理者仍可依平台管理權限查看角色完整資料，但不得將管理介面中的資訊自動公開給一般使用者。


## 170. 玩家查閱其他玩家角色資料的權限

- 一般玩家只能查看其他玩家個人資料中依第 156 至 169 節明確允許公開的內容。
- 一般玩家不得透過個人資料頁、角色頁、公開列表、前端請求或其他一般介面取得未公開的角色基本資料、能力數值、背景、隱藏稱號或其他私人欄位。
- 前端隱藏欄位不視為存取控制；伺服器必須依使用者身分及資料可見性規則限制回傳內容。
- 副本內因實際觀察、互動或既定規則而取得的角色資訊，依該副本的資訊可見性規則處理，不代表可查看角色完整資料。
- 最高管理者依平台管理權限查看完整角色資料；一般玩家不得藉由房間權限或觀察員身分取得管理者專用資料。


## 171. 玩家查閱自身完整角色資料的權限

- 玩家可以查看自己所持有角色的完整角色資料，包括不對其他玩家公開的隱藏欄位。
- 可查閱範圍包含角色基本資訊、背景、屬性與能力、技能、特質、狀態、角色經歷，以及角色資料中記載的其他內容。
- 玩家查閱自身資料不受個人資料公開展示設定限制；公開展示規則只限制其他一般使用者能看到的內容。
- 角色資料頁應清楚區分「本人可見資料」與「其他玩家可見資料」，避免玩家誤以為隱藏欄位已公開。
- 本權限不包含平台內部管理資料，例如 API 金鑰、伺服器機密、管理者專用稽核資料、其他玩家私人資料或未授權的系統安全資訊。
- 玩家只能查看自己的完整角色資料，不因此取得修改受限欄位或查看其他玩家隱藏資料的權限；修改權限依各角色資料欄位及既定管理規則判定。


## 172. 玩家自身角色的完整歷史紀錄

- 玩家可以查看自己角色的完整歷史紀錄，平台應持續保存角色資料的重要變化及其事件來源。
- 紀錄範圍包含但不限於：屬性與能力變化、技能及特質取得或變更、物品獲得／失去／轉移、傷勢與狀態變化、靈魂相關變化、詛咒、契約、角色經歷及其他重要事件。
- 每筆紀錄應保留事件發生時間、變化項目、變化前後內容（適用時）、變化原因及來源，例如玩家操作、系統結算、GM／AI GM 裁定或最高管理者修正。
- 歷史紀錄依事件時間順序呈現，不得因角色目前狀態改變而覆寫或抹除先前紀錄。
- 玩家可查看自身角色的完整歷史，但不得因此修改、刪除或偽造歷史紀錄；需要更正錯誤時，應透過既有覆核或管理修正流程新增更正紀錄，並保留原始紀錄。
- 本節的完整查閱權限僅適用於角色本人；其他玩家仍依公開資料及副本資訊可見性規則查閱。
- 歷史紀錄不包含平台機密、API 金鑰、其他玩家私人資料或無權揭露的管理者內部安全資訊。


## 173. 角色歷史紀錄的匯出限制

- 玩家可以在網站內查閱自己角色的完整歷史紀錄，但平台不提供將角色歷史紀錄下載或匯出的功能。
- 不提供 TXT、PDF、CSV、JSON 或其他檔案格式的歷史紀錄匯出。
- 網站內的歷史紀錄仍須依第 172 節完整保存，並按事件時間順序呈現。
- 本限制只適用於角色歷史紀錄，不影響其他已明確允許下載的資料，例如已結束副本的副本紀錄。
- 最高管理者因平台維運、稽核或資料處理所需的內部存取，依管理權限及稽核規則辦理；不得因此向一般玩家提供匯出功能。


## 174. 玩家自身角色狀態效果的完整資訊與認知限制

- 玩家查看自身角色狀態效果時，採完整詳細資訊原則；對角色已知且已察覺的狀態效果，介面應提供可取得的完整資料，包括效果名稱、描述、來源、具體影響、持續時間或剩餘時間、觸發條件、解除條件，以及其他已確認資訊。
- 完整資訊原則不代表角色或玩家具有全知能力。狀態效果是否能顯示，必須同時遵守角色在當前世界／副本中的認知、察覺與鑑定結果。
- 角色尚未察覺、尚未發現或尚未辨識的狀態效果，不得在一般角色狀態頁、效果列表、提示、通知或可供玩家查看的紀錄中直接揭露。
- 對角色已察覺但尚未確認來源、機制或解除方式的效果，只顯示已知部分；未知欄位應標示為未知、未確認或不顯示，不得由系統介面直接洩漏答案。
- 隱藏狀態可以在伺服器端正常存在並持續運作，其效果與判定不因玩家介面未顯示而停止；伺服器不得將隱藏狀態的完整資料傳送至未獲授權的玩家端。
- 當角色透過觀察、受害後察覺、技能、道具、NPC 說明或其他合法方式發現／辨識狀態效果時，系統依事件更新角色可知資訊，並顯示新獲得的內容。
- 狀態效果被解除或結束後，若角色曾經察覺，仍依第 172 節的完整歷史紀錄規則保留其可知歷史；若角色從未察覺，玩家不得僅因查看自身歷史紀錄而取得該隱藏效果的資訊。
- 最高管理者可依管理權限查閱完整狀態資料，包括角色未知或未察覺的隱藏效果；此管理權限不會自動賦予一般玩家或角色相關知識。
- 角色狀態介面必須區分「角色實際承受的狀態」與「角色目前知道的狀態」，以伺服器端權限與知識資料控制顯示，不得只靠前端隱藏欄位。


## 175. 角色隱藏屬性的玩家端展示限制

- 角色的隱藏屬性不在玩家角色資料頁、狀態頁或一般角色資訊介面中直接展示。
- 隱藏屬性包含但不限於隱藏幸運修正、未公開抗性、血脈潛力、靈魂特性、特殊適性、未覺醒能力及其他由系統或副本規則定義為隱藏的角色參數。
- 玩家不得透過一般角色資料查閱、歷史紀錄、前端請求或其他非授權介面取得隱藏屬性的名稱、數值、欄位是否存在或內部計算內容。
- 隱藏屬性即使已被角色察覺其影響，也不因此自動公開其底層欄位或數值；角色可以透過實際事件、敘事回饋、檢定結果或合法鑑定得知可被揭露的現象，但不直接取得隱藏屬性的完整資料。
- 若某項原本隱藏的屬性經副本事件或正式規則明確轉為公開資訊，系統只能展示該事件明確揭露的內容；不得因此連帶公開其他隱藏欄位。
- 隱藏屬性仍由伺服器端保存並參與適用的計算、判定及效果處理；不展示不代表屬性不存在或不生效。
- 最高管理者可依管理權限查看隱藏屬性的完整資料；一般玩家與角色不得取得管理者專用資料。
- 隱藏屬性與公開角色資料必須在伺服器端分層授權，不能只以隱藏前端欄位的方式實作。


## 176. 角色技能資料的認知式展示

- 玩家可以查看自己角色已取得且有權查看的技能資料，但技能詳細資訊必須遵守角色目前已知、已理解及已發現的範圍。
- 已知且已理解的技能資訊可顯示，包括技能名稱、效果、使用方式、消耗、冷卻、限制、等級及已確認的升級條件。
- 角色尚未發現、尚未理解或尚未經合法方式確認的技能機制，不得直接顯示；未知欄位不得以完整說明、提示文字或介面資訊洩漏。
- 對已取得但尚未完全理解的技能，只顯示角色目前能確認的部分；未理解的進階效果、隱藏條件、特殊副作用及其他秘密機制保持隱藏。
- 技能資訊的可見程度以角色的認知狀態為準，不以玩家本人在其他副本、其他角色或平台外取得的知識自動解鎖。
- 角色可透過實際使用、訓練、研究、鑑定、師承、NPC 說明或副本事件，逐步取得技能資訊；系統應記錄資訊來源及解鎖時間。
- 技能實際效果、消耗、判定及限制由伺服器端規則執行；玩家介面只呈現已授權且角色已知的資訊，不能因資訊未顯示而改變技能運作。
- 最高管理者可依管理權限查看技能完整資料，包括角色未知的機制、隱藏效果與內部設定；此權限不會自動賦予一般玩家或角色。
- 技能資料的認知權限必須由伺服器端驗證，不能只靠前端隱藏欄位。


## 177. 玩家自身角色已知屬性數值的完整展示

- 玩家可以查看自身角色所有已公開、已知且有權查看的屬性精確數值。
- 展示範圍包含基本屬性數值，以及由已知屬性與公開規則計算得出的衍生數值、修正值和目前可用數值。
- 適用屬性包含力量、敏捷、體質、智力、意志（WIL）、運氣（Luck）及後續規則定義的其他非隱藏屬性。
- 若數值會隨狀態、裝備、技能、環境或其他效果變動，介面應區分基礎值、目前值與已確認的修正來源，避免將暫時修正誤認為基礎屬性。
- 玩家可查看數值的計算結果與已知計算來源；尚未發現的隱藏屬性、隱藏修正、秘密公式或未公開機制仍依第 175 節及角色認知限制處理，不因本節而揭露。
- 若某項衍生數值依賴隱藏因素，玩家只可查看其已獲授權的結果或可見部分，不得藉由介面取得隱藏因素本身。
- 屬性數值的讀取不代表玩家可自行修改；數值變更必須經由合法遊戲事件、規則判定或具權限的管理操作完成。
- 角色屬性資料由伺服器端保存並計算，玩家端不得自行提交或覆寫權威數值。


## 178. 玩家自身角色物品清單的認知式展示

- 玩家可以查看自身角色目前持有且有權查看的物品清單；物品資訊依角色已發現、已辨識及已理解的程度展示。
- 已辨識物品可顯示角色已知的名稱、種類、數量、重量、耐久、用途、效果、來源及其他已確認資訊；實際展示欄位依該物品資料與角色認知狀態決定。
- 尚未發現或未被角色察覺的物品，不得出現在一般物品清單、搜尋結果、提示、通知或其他玩家可讀取的介面中。
- 已發現但尚未辨識的物品，可以顯示外觀、暫用名稱或角色已知的基本特徵；未知的真實名稱、效果、價值、來源、特殊能力及隱藏屬性不得直接揭露。
- 物品已被辨識不代表其所有秘密均已揭露；未經合法鑑定、研究、使用或其他事件確認的隱藏效果與特殊條件仍保持隱藏。
- 角色可透過觀察、拾取、鑑定、研究、NPC 說明、交易檢查或其他合法方式逐步取得物品資訊；系統應記錄資訊取得來源與時間。
- 物品的實際持有、數量、效果、耐久、交易及使用結果由伺服器端權威資料控制；玩家介面不得因資訊未顯示而改變物品實際狀態。
- 物品清單不得洩漏角色未察覺的隱藏容器內容、被封印物品、偽裝物品或其他秘密資料。
- 最高管理者可依管理權限查閱完整物品資料，包括角色未知、未發現或未辨識的內容；一般玩家與角色不得因此取得管理者專用資訊。
- 物品資訊的可見性必須由伺服器端授權與角色知識資料驗證，不得只依賴前端隱藏欄位。


## 179. 玩家自身角色貨幣與資產明細的完整查閱

- 玩家可以在網站內查看自身角色所有已登記且有權查看的貨幣與資產明細，包含主神空間貨幣、副本貨幣、存款、房產、土地、個人財產及其他可歸屬於角色的資產。
- 資產明細應顯示資產名稱、類型、所屬世界或帳戶、目前數量／餘額、已確認價值、持有狀態及其他適用欄位。
- 玩家可以查看完整交易與資產異動歷史，包括取得、消耗、購買、出售、轉移、贈與、存入、提領、扣除及系統結算等紀錄。
- 每筆異動紀錄應保留時間、異動類型、異動前後數量或餘額、交易對象（若適用）、所屬世界／帳戶、事件來源及原因；不得只顯示無法追溯的最終餘額。
- 不同世界、主神空間與副本的貨幣及資產必須分帳管理；不得因統一展示而自動合併、兌換或跨世界轉移。跨世界資產流動仍須符合既有副本規則與轉移條件。
- 對尚未發現、尚未辨識或角色無權知悉的秘密資產資訊，仍遵守角色認知與資訊權限限制；本節的完整查閱權不構成全知或越權查閱。
- 尚未確認或無法可靠估值的資產，應標示未知／未估價，不得捏造市價；系統可以顯示可確認的數量與持有狀態。
- 資產與交易資料由伺服器端權威保存，玩家只能查閱，不得直接修改餘額、資產所有權或交易歷史。
- 交易錯誤或系統結算錯誤必須透過具權限的更正流程處理，並新增可稽核的更正紀錄，不得覆寫或抹除原始交易紀錄。
- 最高管理者可依管理權限查閱完整資產資料及異動紀錄；管理者操作仍須保留操作者、時間、理由與變更前後內容。


## 180. 玩家自身角色人際關係資料的展示方式

- 玩家可以在角色資料介面查看角色目前已建立且有權知悉的人際關係項目。
- 關係以名稱或類型呈現，例如朋友、敵對、師徒、契約、盟友、組織成員、雇傭或其他已成立的關係。
- 一般玩家介面不顯示關係數值、好感度、信任度、仇恨值、忠誠度等內部量化參數。
- 不提供關係變化的完整歷史、數值變動原因或系統內部判定紀錄。
- 尚未被角色發現或確認的秘密立場、隱藏關係、偽裝身份及未公開契約，不得出現在玩家可查看的關係列表中。
- 關係名稱與類型仍須遵守角色認知及資訊權限；角色尚未知道的關係不得因為資料庫已建立而自動顯示。
- 人際關係的實際數值與狀態仍由伺服器端保存，供 NPC 行為、事件判定、對話反應及其他遊戲規則使用；不向玩家展示數值不代表系統不追蹤。
- 玩家不能直接修改關係資料；關係建立、變更或解除必須透過合法遊戲事件、互動結果或具權限的管理操作完成。
- 最高管理者可依管理權限查看完整關係資料及內部數值；一般玩家僅能查看符合本節與角色認知限制的關係名稱或類型。


## 181. 角色任務紀錄的認知式展示

- 角色任務介面只列出角色已接取、已發現或已透過合法方式得知的任務與目標。
- 任務列表可依任務狀態分類，例如進行中、已完成、失敗、已放棄；狀態分類不得揭露角色尚未知悉的任務。
- 已知任務可顯示角色已掌握的任務名稱、委託來源、已知目標、目前進度、已確認期限、已知獎勵及其他已取得資訊。
- 尚未發現、尚未觸發或尚未被角色得知的隱藏任務，不得提前出現在任務列表、提示、通知或搜尋結果中。
- 已發現但尚未完全理解的任務，只顯示角色目前知道的部分；未揭露的真正目的、隱藏目標、額外條件、秘密獎勵及幕後委託者資訊不得直接顯示。
- 任務資訊可透過 NPC 對話、探索、線索、事件、組織通知或其他合法遊戲行為逐步更新；系統應保留角色取得任務知識的來源與時間。
- 任務實際條件、進度、成功／失敗判定與獎勵由伺服器端權威資料處理；玩家介面僅呈現角色有權知悉的內容。
- 任務完成或失敗後，若角色曾知悉該任務，可依其已知內容保留於任務紀錄；不得因查看歷史而揭露從未發現的隱藏任務內容。
- 最高管理者可依管理權限查看完整任務資料，包括隱藏任務、未揭露目標、秘密獎勵及內部條件；一般玩家與角色不得取得管理者專用資訊。
- 任務資訊的存取控制必須由伺服器端執行，不得只在前端隱藏未授權內容。


## 182. 角色重大里程碑紀錄

- 平台不設傳統成就清單、成就點數、成就等級或以大量條件解鎖為核心的成就系統；改以角色重大里程碑紀錄呈現重要經歷。
- 重大里程碑由明確定義的重大事件觸發，例如擊敗重要強敵、完成大型任務、建立或領導組織、締結重大契約、達成世界級事件或其他經管理規則認定的重要成果。
- 一般日常行為、重複刷取、單純累積數量或無實質意義的操作，不應自動生成重大里程碑。
- 每筆里程碑應保存事件名稱、發生時間、所屬世界／副本、簡短描述及可公開或可供角色查閱的相關資訊；只有事件確實具有該欄位時才顯示，不得虛構內容。
- 里程碑以實際事件結果為依據，不得僅因玩家申請、任務接取或尚未完成的目標而提前記錄為已達成。
- 里程碑是否對角色可見，仍須遵守角色認知與資訊權限；角色未發現的秘密事件或隱藏成果不得直接揭露。
- 里程碑只作為角色經歷與重要事件的紀錄，不自動提供能力、屬性、貨幣、物品或其他遊戲獎勵；若事件本身另有獎勵，依該事件既定規則處理。
- 里程碑一經正式記錄，不得由玩家自行修改或刪除；錯誤須透過具權限的更正流程新增更正紀錄並保留原始稽核軌跡。
- 最高管理者可依管理權限檢視及管理里程碑資料，所有人工新增、修正或撤銷操作均須留下操作者、時間與理由。


## 183. 角色技能與能力成長紀錄的展示方式

- 玩家角色介面只展示技能與能力目前的等級、階段或當前狀態，不另設技能升級／能力成長歷史頁。
- 不向一般玩家展示每次升級的時間、升級前後數值、累積成長過程、升級所耗資源或內部成長判定紀錄。
- 目前等級或階段的可見性仍須遵守第 176 節的角色認知限制；角色尚未發現或理解的技能機制、隱藏能力及未覺醒內容不得因此揭露。
- 目前技能與能力的實際數值及效果仍由伺服器端保存並依遊戲規則運作；不展示成長歷史不影響技能使用、判定或角色成長。
- 第 172 節定義的完整角色歷史紀錄仍可在網站內保留；本節僅限制玩家介面不另行提供技能成長歷史展示，不代表刪除伺服器端必要的事件、稽核或角色歷史資料。
- 最高管理者可依管理權限查閱必要的完整成長資料與內部紀錄。


## 184. 角色資料頁面的統一版面

- 所有玩家的角色資料頁面採用平台統一設計的固定版面，不提供個人自訂版面功能。
- 玩家不能自行調整資料區塊順序、欄位排列、分類方式、版面配置或資訊顯示層級。
- 角色資料頁面依平台定義的固定分類與順序呈現，確保不同玩家查閱角色資料時具有一致的操作方式。
- 固定版面不代表所有玩家都能看到相同內容；實際欄位與資料仍依角色認知、資料公開設定及存取權限決定，隱藏資訊不得因固定版面而洩漏。
- 平台可因可用性、無障礙、裝置尺寸或正式版本更新調整統一版面，但不得提供玩家個別覆寫配置的功能。
- 響應式排版可依桌面與行動裝置尺寸自動調整，不視為玩家自訂版面。


## 185. 角色資料頁面的副本結束後更新

- 玩家角色資料頁面不因副本進行中的一般狀態變化而即時更新；副本期間的即時狀態以副本內角色介面及副本即時資料為準。
- 副本正式結束並完成結算後，系統才將依副本規則應保留的角色變更寫入主角色資料，並更新角色資料頁面。
- 更新內容包含本次副本結束後應保留的屬性、技能、物品、貨幣、狀態效果、靈魂相關資料、人際關係、任務與其他符合繼承規則的資料；各項是否保留仍以既有跨副本繼承及副本結算規則為準，不得因本節而擴大保留範圍。
- 副本內不應保留至主角色的身體傷害或其他已明確規定不繼承的資料，不得因結算更新而錯誤寫入主角色資料。
- 結算更新必須以伺服器端正式結算結果為依據，採一致性處理；若結算失敗或尚未完成，角色資料頁面不得顯示部分套用的結果，並應在修復／重試成功後完成更新。
- 更新完成後，玩家重新開啟或刷新角色資料頁面即可查看最新資料；平台可透過通知提示結算與資料更新已完成，但不要求角色資料頁面在副本期間同步變動。
- 本節只規範主角色資料頁面的更新時機，不限制副本內戰鬥、狀態、物品與行動介面的即時更新，也不影響主神空間中非副本活動依其自身規則更新資料。


## 186. 副本結束後角色資料更新通知

- 副本結束並完成結算後，系統依第 185 節更新主角色資料，但不主動向玩家發送角色資料更新通知。
- 不因屬性、技能、物品、貨幣、靈魂資料或其他可繼承資料發生變化而產生推播、彈窗或獨立通知。
- 玩家可自行進入角色資料頁面查看結算後的最新資料。
- 本規則僅限制角色資料更新通知，不影響副本結算結果、系統必要通知、管理公告或其他既有通知。


## 187. 角色資料頁面的最後更新時間

- 角色資料頁面不顯示最後更新日期、時間或距離上次更新的相對時間。
- 副本結算後更新角色資料時，不額外標示更新時間。
- 本規則僅限制玩家端角色資料頁面的時間展示；伺服器仍可為資料同步、稽核、除錯及資料一致性保存必要的內部時間戳記。
- 內部時間戳記不得因此自動公開給一般玩家。


## 188. 角色資料頁面的搜尋功能

- 角色資料頁面不提供全域搜尋、分類搜尋或欄位內搜尋功能。
- 玩家透過平台固定版面及既定分類瀏覽角色資料。
- 不提供以關鍵字查找技能、物品、屬性、狀態效果或其他角色資料的輸入框及搜尋操作。
- 本規則僅適用於角色資料頁面，不限制其他系統原有且獨立的搜尋功能。
- 不得以搜尋結果或其他替代入口繞過角色資料認知限制及存取權限。


## 189. 角色資料頁面的分頁呈現

- 角色資料中可能累積大量項目的分類，採用分頁方式呈現。
- 每頁顯示固定數量的項目；每個分類可依資料型態設定合適的固定頁面筆數，並由平台統一管理，不提供玩家自行修改。
- 玩家可透過上一頁、下一頁及頁碼控制瀏覽，不提供關鍵字搜尋。
- 切換頁面不得改變角色資料、遊戲狀態或資料權限。
- 分頁資料必須遵守角色認知限制及存取權限；未發現或無權查看的內容不得因切換頁面而洩漏。
- 資料更新後，分頁內容以伺服器最新且已授權的資料為準；若原頁碼已超出範圍，回到該分類最後一個有效頁面。


## 190. 角色資料頁面的分類順序

- 角色資料頁面採用平台統一的固定分類順序，所有玩家使用相同排列。
- 分類順序由平台規格定義，不依玩家個人偏好、資料重要性、角色狀態或目前副本內容動態變動。
- 玩家不得自行拖曳、重新排序或建立個人分類順序。
- 分類內的資料項目仍依各自既定規則呈現，並遵守分頁、認知限制及存取權限。
- 桌面與行動裝置可因版面寬度調整視覺呈現，但不得改變分類的邏輯順序。


## 191. 角色資料數值變化的顏色提示

- 角色資料頁面及適用的角色狀態介面，對可見數值提供一致的變化顏色提示。
- 數值增加使用正向提示色，數值減少使用負向提示色；異常、警告或非正常狀態使用警示提示色。
- 顏色只表示數值變化方向或狀態類型，不代表變化原因、效果來源、嚴重程度或角色尚未認知的隱藏資訊。
- 未發現、未理解或無權查看的數值與效果，不得因顏色提示而洩漏其存在或內容。
- 顏色提示須搭配文字、符號或其他可辨識標記，避免只依賴顏色傳達資訊，並兼顧色覺差異及無障礙閱讀。
- 數值以伺服器確認的最新資料為準；副本中的暫時變化依副本介面呈現，主角色資料仍依副本結束結算後更新的規則處理。


## 192. 角色資料數值變化動畫

- 角色資料數值發生變化時，僅對變化的數字提供簡單、短暫的高亮提示。
- 數值增加、減少或異常均可觸發相同類型的短暫高亮；變化方向仍以第 191 節的顏色及文字／符號提示區分。
- 不使用數字跳動、閃爍、縮放、粒子、彈出或其他複雜動畫。
- 高亮效果結束後回復一般顯示，不改變數值本身及伺服器狀態。
- 不得因動畫顯示未發現、未理解或無權查看的隱藏數值或效果。
- 動畫應短暫且低干擾；使用者啟用減少動態效果的系統偏好時，停用高亮動畫但保留文字及顏色提示。
