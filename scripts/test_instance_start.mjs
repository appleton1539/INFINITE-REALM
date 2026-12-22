import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import vm from 'node:vm';
import test from 'node:test';
const html = await readFile(new URL('../index.html', import.meta.url), 'utf8');
function extract(start, end) {
  const a = html.indexOf(start), b = html.indexOf(end, a);
  assert.ok(a >= 0 && b > a);
  return html.slice(a, b);
}
const source = extract('async function startInstance(', 'function findInstanceStartStatus');
function setup({ previewFails = false, runtime = { status: 'active', current_scene_key: 'S0' } } = {}) {
  const calls = [], alerts = [];
  const instance = { id: 'i', title: 'test', gm_id: 'gm', status: 'recruiting',
    test_mode: true, is_flow_test: false, max_players: 1 };
  const db = { from(name) {
    let update = false;
    const chain = { select() { return this; }, eq() { return this; },
      update() { update = true; calls.push('update'); return this; },
      async single() { return { data: instance }; },
      async maybeSingle() { return { data: { id: 'i', status: 'active' } }; },
      then(resolve) { resolve({ data: [{ id: 'm', member_role: 'player', status: 'approved' }] }); }
    };
    return chain;
  } };
  const ctx = { db, currentUser: { id: 'gm' }, confirm: () => true, alert: x => alerts.push(x),
    window: { location: { href: '' }, irAIKeys: { previewRoomStory: async () => {
      calls.push('preview');
      if (previewFails) throw Error('offline');
      return { script_context_loaded: true, model_preflight: 'passed', scenario: { scene_keys: ['S0'] } };
    } } },
    findInstanceStartStatus: () => ({ textContent: '' }),
    document: { querySelector: () => null }, CSS: { escape: x => x },
    irStoryRpcRequest: async () => { calls.push('initialize'); return { story_runtime: runtime }; },
    irLoadStoryRuntime: async () => {}, loadInstanceLobby: async () => {},
    instanceGameHref: () => 'play.html', console };
  vm.createContext(ctx); vm.runInContext(source, ctx);
  return { ctx, calls, alerts };
}
test('preflight failure never changes instance status', async () => {
  const h = setup({ previewFails: true });
  await h.ctx.startInstance('i');
  assert.deepEqual(h.calls, ['preview']);
  assert.equal(h.ctx.window.location.href, '');
  assert.match(h.alerts[0], /尚未啟動/);
});
test('valid runtime confirmation permits navigation', async () => {
  const h = setup();
  await h.ctx.startInstance('i');
  assert.deepEqual(h.calls, ['preview', 'update', 'initialize']);
  assert.equal(h.ctx.window.location.href, 'play.html');
});
test('unconfirmed runtime does not navigate to gameplay', async () => {
  const h = setup({ runtime: {} });
  await h.ctx.startInstance('i');
  assert.equal(h.ctx.window.location.href, '');
  assert.match(h.alerts[0], /初始化失敗/);
});
