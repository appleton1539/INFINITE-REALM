import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { createRequire } from 'node:module';
import { randomUUID } from 'node:crypto';
import vm from 'node:vm';
import test from 'node:test';
const require = createRequire(import.meta.url);
const { validateAiEndpoint } = require('./ai_endpoint.js');
const html = await readFile(new URL('../play.html', import.meta.url), 'utf8');
const extract = (start, end) => {
  const a = html.indexOf(start), b = html.indexOf(end, a);
  assert.ok(a >= 0 && b > a);
  return html.slice(a, b);
};
const source = extract('function parseAiPlan(', 'function renderPendingAi(')
  + extract('async function askAi(', 'async function executeAiActions(');

function harness(fail = false, provider = 'ollama') {
  const requests = [], calls = [];
  const state = { current_scene_key: 'S0', revision: 2,
    story_state: { npcs: { lin: { location: 'S0', status: 'trapped', memory: ['玩家曾提供協助'] } } },
    gm_context: { npc: { lin: { personality: '戒備' } } } };
  const story = { status: 'story_context_loaded', scenario: { player_visible: { scenes: [{ key: 'S0' }] } },
    runtime: { current_scene_key: 'S0', revision: 2 } };
  const fields = { aiProvider: provider,
    aiBaseUrl: provider === 'gemini' ? 'https://generativelanguage.googleapis.com/v1beta' : 'http://localhost:1234/v1',
    aiModel: 'mock', aiApiKey: provider === 'gemini' ? 'synthetic-test-key' : '',
    playerAction: '我問林澈是否需要幫忙。', aiPrompt: '' };
  const elements = {};
  const ctx = { URL, TypeError, AbortController, setTimeout, clearTimeout, crypto: { randomUUID },
    validateAiEndpoint, cleanGoogleApiKey: x => x.trim(),
    $: id => elements[id] ||= { value: fields[id] || '', className: '' },
    instance: { id: 'instance', gm_id: 'gm', test_mode: true }, user: { id: 'gm' }, isGm: true,
    storyContext: story, mapViewState: null, worldState: null, character: { id: 'character', character_data: {} },
    activeEncounterData: null, aiPending: null, aiRequestId: null, aiRequestPrompt: null, aiEntries: [],
    db: { auth: { getSession: async () => ({ data: { session: { access_token: 'mock' } } }) },
      rpc: async (name, args) => {
        calls.push({ name, args });
        if (name === 'get_ai_story_context') return { data: { status: 'story_context_loaded', runtime: state } };
        if (name === 'submit_browser_ai_story_proposal') return { data: { proposal_id: 'proposal' } };
        if (name === 'append_browser_ai_story_exchange') return { data: {} };
        throw Error('Unexpected RPC: ' + name);
      } },
    fetch: async (url, options) => {
      requests.push({ url, headers: options.headers, redirect: options.redirect, body: JSON.parse(options.body) });
      if (fail) throw new TypeError('offline');
      const content = JSON.stringify({
        narration: '林澈低聲說：「先幫我看看出口。」', actions: [],
        story_proposal: { scene_key: 'S1', rationale: '建議調查出口' }
      });
      return { ok: true, json: async () => provider === 'gemini'
        ? { candidates: [{ content: { parts: [{ text: content }] } }] }
        : { choices: [{ message: { content } }] } };
    },
    loadGmProposals: async () => {}, loadGmAiCheckSuggestions: async () => {},
    renderAiLog() {}, renderPendingAi() {}, setText() {}, loadStory: async () => {}
  };
  vm.createContext(ctx);
  vm.runInContext(source, ctx);
  return { ctx, requests, calls, state, story };
}

test('free action uses current NPC and scene; proposes changes without applying them', async () => {
  const h = harness();
  await h.ctx.askAi();
  const prompt = h.requests[0].body.messages[0].content;
  assert.match(prompt, /林澈/);
  assert.match(prompt, /"location":"S0"/);
  assert.match(prompt, /戒備/);
  assert.equal(h.requests[0].body.messages.at(-1).content, '我問林澈是否需要幫忙。');
  assert.deepEqual(h.calls.map(c => c.name), [
    'get_ai_story_context', 'append_browser_ai_story_exchange', 'submit_browser_ai_story_proposal'
  ]);
  assert.equal(h.calls.at(-1).args.p_base_revision, 2);
  assert.equal(h.calls.at(-1).args.p_proposal.scene_key, 'S1');
  assert.equal(h.state.current_scene_key, 'S0');
  assert.equal(h.story.runtime.revision, 2);
  // Simulate a subsequent server-approved snapshot, then verify the next turn uses it.
  h.state.current_scene_key = 'S1';
  h.state.story_state.npcs.lin.location = 'S1';
  h.story.runtime.current_scene_key = 'S1';
  h.story.runtime.revision = 3;
  await h.ctx.askAi('我觀察新的場景。');
  assert.match(h.requests[1].body.messages[0].content, /"current_scene_key":"S1"/);
  assert.match(h.requests[1].body.messages[0].content, /"location":"S1"/);
});

test('model failure does not save narration or submit a proposal', async () => {
  const h = harness(true);
  await assert.rejects(h.ctx.askAi(), /無法連接 AI/);
  assert.deepEqual(h.calls.map(c => c.name), ['get_ai_story_context']);
});
test('player dialogue uses only the server-projected NPC state', async () => {
  const h = harness();
  h.ctx.isGm = false;
  h.ctx.user.id = 'player';
  h.story.runtime.npcs = { lin: { location: 'S0', status: 'trapped' } };
  await h.ctx.askAi('我問林澈目前的情況。');
  const system = h.requests[0].body.messages[0].content;
  assert.match(system, /"gm_private_context":null/);
  assert.match(system, /"npcs":\{"lin":\{"location":"S0","status":"trapped"\}\}/);
  assert.deepEqual(h.calls.map(c => c.name), ['append_browser_ai_story_exchange', 'submit_browser_ai_story_proposal']);
});
for (const provider of ['gemini', 'ollama', 'lmstudio']) {
  test(provider + ' uses its configured endpoint and reports transport failure', async () => {
    const h = harness(false, provider);
    await h.ctx.askAi();
    const request = h.requests[0];
    assert.equal(request.redirect, 'error');
    if (provider === 'gemini') {
      assert.match(request.url, /^https:\/\/generativelanguage\.googleapis\.com\/v1beta\/models\/mock:generateContent$/);
      assert.equal(request.headers['x-goog-api-key'], 'synthetic-test-key');
    } else assert.match(request.url, /^http:\/\/localhost:1234\/v1\/chat\/completions$/);
    const failed = harness(true, provider);
    await assert.rejects(failed.ctx.askAi(), /無法連接 AI/);
    assert.deepEqual(failed.calls.map(c => c.name), ['get_ai_story_context']);
  });
}
