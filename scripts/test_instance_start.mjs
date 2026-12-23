import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import vm from 'node:vm';
import test from 'node:test';
import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);
const start = require('./instance_start.js');
const html = await readFile(new URL('../index.html', import.meta.url), 'utf8');
const a = html.indexOf('async function startInstance('), b = html.indexOf('function findInstanceStartStatus', a);
assert.ok(a >= 0 && b > a);
const source = html.slice(a, b);
function setup(flags, { previewFails = false, rpcFails = false, scenario = 's' } = {}) {
  const calls = [], alerts = [];
  const instance = { id: 'i', title: 'test', gm_id: 'gm', status: 'recruiting',
    scenario_entry_id: scenario, max_players: 3, ...flags };
  const db = {
    from: () => ({ select() { return this; }, eq() { return this; }, single: async () => ({ data: instance }) }),
    rpc: async (name, args) => {
      calls.push([name, args]);
      return rpcFails ? { error: Error('offline') } :
        { data: { status: 'active', current_scene_key: 'S0', scenario_version_id: 'v' } };
    }
  };
  const ctx = { db, currentUser: { id: 'gm' }, confirm: () => true, alert: x => alerts.push(x),
    window: { location: { href: '' }, irInstanceStart: start, irAIKeys: { previewRoomStory: async () => {
      calls.push(['preview']);
      if (previewFails) throw Error('offline');
      return { script_context_loaded: true, model_preflight: 'passed', scenario: { scene_keys: ['S0'] } };
    } } }, findInstanceStartStatus: () => ({ textContent: '' }), instanceGameHref: () => 'play.html' };
  vm.createContext(ctx); vm.runInContext(source, ctx);
  return { ctx, calls, alerts };
}
for (const [name, flags, preflight] of [
  ['standard', { test_mode: false, is_flow_test: false }, true],
  ['flow', { test_mode: false, is_flow_test: true }, false],
  ['developer', { test_mode: true, is_flow_test: false }, true]
]) test(name + ' starts through the atomic RPC', async () => {
  const h = setup(flags);
  await h.ctx.startInstance('i');
  assert.equal(h.ctx.window.location.href, 'play.html');
  assert.deepEqual(h.calls.map(x => x[0]), [...(preflight ? ['preview'] : []), 'start_instance_with_runtime']);
});
test('failed preflight and RPC never navigate', async () => {
  const h = setup({}, { previewFails: true });
  await h.ctx.startInstance('i');
  assert.deepEqual(h.calls.map(x => x[0]), ['preview']);
  assert.equal(h.ctx.window.location.href, '');
  const f = setup({ is_flow_test: true }, { rpcFails: true });
  await f.ctx.startInstance('i');
  assert.equal(f.ctx.window.location.href, '');
  assert.match(f.alerts[0], /未確認/);
});
test('unbound flow cannot skip runtime initialization', async () => {
  const h = setup({ is_flow_test: true }, { scenario: null });
  await h.ctx.startInstance('i');
  assert.equal(h.calls.length, 0);
  assert.equal(h.ctx.window.location.href, '');
});
