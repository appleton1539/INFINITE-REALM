import { readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, resolve } from 'node:path';

const envPath = resolve(dirname(fileURLToPath(import.meta.url)), '.env');
let envText = readFileSync(envPath, 'utf8');

function readEnv(key, fallback = '') {
  const line = envText.split(/\r?\n/).find((item) => item.trim().startsWith(key + '='));
  if (!line) return process.env[key] ?? fallback;
  const value = line.slice(line.indexOf('=') + 1).trim();
  return value.replace(/^(['"])(.*)\1$/, '$2') || process.env[key] || fallback;
}
function setEnv(key, value) {
  const escaped = key.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  const pattern = new RegExp('^' + escaped + '=.*$', 'm');
  const line = key + '=' + value;
  if (pattern.test(envText)) envText = envText.replace(pattern, line);
  else envText = envText.trimEnd() + '\n' + line + '\n';
}

const coordinator = readEnv('IR_COORDINATOR_URL', 'https://rblbxkupztphkehhzojr.supabase.co/functions/v1/ai-worker').replace(/\/$/, '');
const pairingCode = readEnv('IR_PAIRING_CODE');
const displayName = readEnv('IR_WORKER_NAME', 'My Local AI Worker');
const provider = readEnv('IR_PROVIDER', 'ollama');
const providerKind = readEnv('IR_PROVIDER_KIND', provider === 'ollama' ? 'ollama' : 'openai_compatible');
const providerModel = readEnv('IR_PROVIDER_MODEL', 'hf.co/gguf/Qwen3.5-2B-GGUF:Q4_K_M');
const capabilities = readEnv('IR_WORKER_ROLES', 'primary_narrator,npc_dialogue,story_analyst,check_advisor,reviewer')
  .split(',').map((item) => item.trim()).filter(Boolean);

if (!pairingCode || !/^[0-9a-f]{64}$/.test(pairingCode)) {
  throw new Error('Set the one-time 64-character IR_PAIRING_CODE in ai-worker/.env first.');
}
const endpoint = new URL(coordinator);
if (endpoint.protocol !== 'https:' && !['localhost', '127.0.0.1'].includes(endpoint.hostname)) {
  throw new Error('Coordinator must use HTTPS (HTTP is allowed only for localhost).');
}
if (!['ollama', 'lmstudio', 'openai_compatible'].includes(providerKind)) {
  throw new Error('IR_PROVIDER_KIND must be ollama, lmstudio, or openai_compatible.');
}
if (!displayName.trim() || displayName.length > 80 || !providerModel.trim() || providerModel.length > 160
  || capabilities.length < 1 || capabilities.length > 5) {
  throw new Error('Worker name, model, or role configuration is invalid.');
}

const response = await fetch(coordinator + '/v1/workers/pair', {
  method: 'POST',
  headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' },
  body: JSON.stringify({
    pairing_code: pairingCode,
    display_name: displayName.trim(),
    provider_kind: providerKind,
    provider_model: providerModel.trim(),
    capabilities,
  }),
});
const result = await response.json().catch(() => ({}));
if (!response.ok || !result.ok || typeof result.worker_id !== 'string'
  || typeof result.worker_token !== 'string' || !/^[0-9a-f]{64}$/.test(result.worker_token)) {
  throw new Error('Pairing failed. Check that the code is valid, unused, and not expired.');
}

setEnv('IR_WORKER_ID', result.worker_id);
setEnv('IR_WORKER_TOKEN', result.worker_token);
setEnv('IR_PAIRING_CODE', '');
writeFileSync(envPath, envText, { encoding: 'utf8', mode: 0o600 });
console.log('Worker paired successfully.');
console.log('Worker ID:', result.worker_id);
console.log('Credential hint:', result.credential_hint || result.worker_token.slice(0, 8));
console.log('The full credential was saved only to ai-worker/.env. Do not share or commit that file.');
console.log('Next: node ai-worker/worker.mjs');
