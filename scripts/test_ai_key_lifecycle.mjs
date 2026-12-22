import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import vm from 'node:vm';
import test from 'node:test';
const html = await readFile(new URL('../index.html', import.meta.url), 'utf8');
const start = html.indexOf('// Only non-secret provider settings survive');
const end = html.indexOf('let irTrainingAiKey=', start);
assert.ok(start >= 0 && end > start);
const source = html.slice(start, end);
function setup() {
  const storage = new Map([
    ['ir_room_ai_v1:cloud', JSON.stringify({ key: 'fixture-secret', provider: { protocol: 'gemini' }, enabled: true })],
    ['ir_room_ai_v1:local', JSON.stringify({ provider: { protocol: 'ollama-local' }, enabled: true })]
  ]);
  const sessionStorage = { get length() { return storage.size; }, key: i => [...storage.keys()][i],
    getItem: k => storage.get(k), setItem: (k, v) => storage.set(k, v), removeItem: k => storage.delete(k) };
  const ctx = { sessionStorage, IR_ROOM_AI_SESSION_PREFIX: 'ir_room_ai_v1:',
    irAiRoomKeys: new Map(), irAiRoomProviders: new Map(), irAiRoomModes: new Set(),
    irNormalizeProviderSettings: p => p, irProviderNeedsKey: p => p.protocol === 'gemini', console };
  vm.createContext(ctx); vm.runInContext(source, ctx);
  return { ctx, storage };
}
test('legacy cloud keys are removed and must be re-entered', () => {
  const { ctx, storage } = setup();
  assert.equal(ctx.irAiRoomKeys.size, 0);
  assert.equal(ctx.irAiRoomModes.has('cloud'), false);
  assert.equal(ctx.irAiRoomModes.has('local'), true);
  assert.doesNotMatch(storage.get('ir_room_ai_v1:cloud'), /fixture-secret/);
});
test('saving settings never stores an API key', () => {
  const { ctx, storage } = setup();
  ctx.irAiRoomKeys.set('cloud', 'fixture-secret');
  ctx.irAiRoomModes.add('cloud');
  ctx.irSaveRoomAiSession('cloud');
  assert.doesNotMatch(storage.get('ir_room_ai_v1:cloud'), /fixture-secret/);
  assert.equal(JSON.parse(storage.get('ir_room_ai_v1:cloud')).enabled, false);
});
