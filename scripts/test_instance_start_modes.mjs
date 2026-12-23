import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
import test from 'node:test';
const require = createRequire(import.meta.url);
const { instanceMode, startInstanceRuntime } = require('./instance_start.js');
for (const [mode, flags] of [
  ['standard', { test_mode: false, is_flow_test: false }],
  ['flow', { test_mode: false, is_flow_test: true }],
  ['developer', { test_mode: true, is_flow_test: false }]
]) {
  test(mode + ' uses one atomic RPC and accepts an idempotent retry', async () => {
    const calls = [];
    const db = { rpc: async (name, args) => {
      calls.push([name, args]);
      return { data: { status: 'active', current_scene_key: calls.length === 1 ? 'S0' : 'S2',
        revision: calls.length === 1 ? 0 : 4, scenario_version_id: 'v',
        already_initialized: calls.length > 1 } };
    } };
    const instance = { id: 'i', scenario_entry_id: 's', ...flags };
    assert.equal(instanceMode(instance), mode);
    assert.equal((await startInstanceRuntime(db, instance)).current_scene_key, 'S0');
    const retry = await startInstanceRuntime(db, instance);
    assert.equal(retry.current_scene_key, 'S2');
    assert.equal(retry.revision, 4);
    assert.deepEqual(calls, Array(2).fill(['start_instance_with_runtime', { p_instance_id: 'i' }]));
  });
}
test('missing scenario and conflicting modes never call the server', async () => {
  const db = { rpc: async () => { throw Error('unexpected call'); } };
  await assert.rejects(startInstanceRuntime(db, { id: 'i', is_flow_test: true }), /綁定劇本/);
  await assert.rejects(startInstanceRuntime(db, { id: 'i', test_mode: true, is_flow_test: true }), /模式衝突/);
});
test('server failure and incomplete replies are not treated as success', async () => {
  const instance = { id: 'i', scenario_entry_id: 's' };
  await assert.rejects(startInstanceRuntime({ rpc: async () => ({ error: Error('offline') }) }, instance), /offline/);
  await assert.rejects(startInstanceRuntime({ rpc: async () => ({ data: { status: 'active' } }) }, instance), /無法確認/);
});
