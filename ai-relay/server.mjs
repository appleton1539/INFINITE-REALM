import { createServer } from 'node:http';
import { readFileSync } from 'node:fs';
import { randomUUID, timingSafeEqual } from 'node:crypto';

// Load a local .env file without adding a runtime dependency. Existing process
// environment variables always take precedence.
try {
  const envText = readFileSync(new URL('./.env', import.meta.url), 'utf8');
  for (const rawLine of envText.split('\n')) {
    const line = rawLine.trim();
    if (!line || line.startsWith('#')) continue;
    const separator = line.indexOf('=');
    if (separator < 1) continue;
    const key = line.slice(0, separator).trim();
    if (!/^[A-Z0-9_]+$/.test(key) || key in process.env) continue;
    let value = line.slice(separator + 1).trim();
    if ((value.startsWith('"') && value.endsWith('"')) || (value.startsWith("'") && value.endsWith("'"))) value = value.slice(1, -1);
    process.env[key] = value;
  }
} catch (error) {
  if (error.code !== 'ENOENT') throw error;
}

const HOST = process.env.IR_RELAY_HOST || '127.0.0.1';
const PORT = Number(process.env.IR_RELAY_PORT || 8787);
const TOKEN = process.env.IR_RELAY_TOKEN || '';
const OLLAMA_BASE_URL = (process.env.OLLAMA_BASE_URL || 'http://127.0.0.1:11434').replace(/\/$/, '');
const OLLAMA_MODEL = process.env.OLLAMA_MODEL || 'hf.co/gguf/Qwen3.5-2B-GGUF:Q4_K_M';
const ALLOWED_ORIGINS = new Set((process.env.ALLOWED_ORIGINS || 'https://appleton1539.github.io').split(',').map(x => x.trim()).filter(Boolean));
const MAX_BODY_BYTES = 64 * 1024;
const MAX_MESSAGES = 20;
const MAX_MESSAGE_CHARS = 12000;

if (!/^[a-f0-9]{64}$/.test(TOKEN)) {
  console.error('IR_RELAY_TOKEN must be a 64-character lowercase hexadecimal secret. Copy .env.example to .env and set it.');
  process.exit(1);
}
if (!Number.isInteger(PORT) || PORT < 1 || PORT > 65535) {
  console.error('IR_RELAY_PORT must be a valid TCP port.');
  process.exit(1);
}

function send(res, status, payload) {
  res.writeHead(status, { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store' });
  res.end(JSON.stringify(payload));
}
function allowedOrigin(req, res) {
  const origin = req.headers.origin;
  if (!origin) return true; // Local PowerShell smoke tests.
  if (!ALLOWED_ORIGINS.has(origin)) return false;
  res.setHeader('Access-Control-Allow-Origin', origin);
  res.setHeader('Vary', 'Origin');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');
  return true;
}
function authorized(req) {
  const header = req.headers.authorization || '';
  const supplied = header.startsWith('Bearer ') ? header.slice(7) : '';
  if (supplied.length !== TOKEN.length) return false;
  return timingSafeEqual(Buffer.from(supplied), Buffer.from(TOKEN));
}
async function readJson(req) {
  const chunks = [];
  let size = 0;
  for await (const chunk of req) {
    size += chunk.length;
    if (size > MAX_BODY_BYTES) throw Object.assign(new Error('Request body is too large.'), { status: 413 });
    chunks.push(chunk);
  }
  try { return JSON.parse(Buffer.concat(chunks).toString('utf8')); }
  catch { throw Object.assign(new Error('Request body must be valid JSON.'), { status: 400 }); }
}
function validateMessages(messages) {
  if (!Array.isArray(messages) || messages.length < 1 || messages.length > MAX_MESSAGES) {
    throw Object.assign(new Error(`messages must contain 1-${MAX_MESSAGES} entries.`), { status: 400 });
  }
  let total = 0;
  for (const item of messages) {
    if (!item || !['system', 'user', 'assistant'].includes(item.role) || typeof item.content !== 'string') {
      throw Object.assign(new Error('Each message must have a supported role and string content.'), { status: 400 });
    }
    if (item.content.length > MAX_MESSAGE_CHARS) throw Object.assign(new Error('A message is too long.'), { status: 400 });
    total += item.content.length;
  }
  if (total > 40000) throw Object.assign(new Error('Combined message content is too large.'), { status: 400 });
}
const server = createServer(async (req, res) => {
  if (!allowedOrigin(req, res)) return send(res, 403, { error: 'Origin is not allowed.' });
  if (req.method === 'OPTIONS') { res.writeHead(204); return res.end(); }
  const url = new URL(req.url || '/', `http://${HOST}:${PORT}`);
  if (req.method === 'GET' && url.pathname === '/health') {
    return send(res, 200, { ok: true, service: 'infinite-realm-local-ai-relay', model: OLLAMA_MODEL });
  }
  if (req.method !== 'POST' || url.pathname !== '/v1/chat/completions') {
    return send(res, 404, { error: 'Not found.' });
  }
  if (!authorized(req)) return send(res, 401, { error: 'Invalid local Relay token.' });
  try {
    const body = await readJson(req);
    validateMessages(body.messages);
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 120000);
    let upstream;
    try {
      upstream = await fetch(`${OLLAMA_BASE_URL}/api/chat`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          model: OLLAMA_MODEL,
          messages: body.messages,
          stream: false,
          options: { temperature: 0.65, num_ctx: 4096 }
        }),
        signal: controller.signal
      });
    } finally { clearTimeout(timeout); }
    const result = await upstream.json().catch(() => null);
    if (!upstream.ok) return send(res, 502, { error: result?.error || `Ollama returned HTTP ${upstream.status}.` });
    const content = result?.message?.content;
    if (typeof content !== 'string') return send(res, 502, { error: 'Ollama returned an invalid chat response.' });
    return send(res, 200, {
      id: `chatcmpl-${randomUUID()}`,
      object: 'chat.completion',
      created: Math.floor(Date.now() / 1000),
      model: OLLAMA_MODEL,
      choices: [{ index: 0, message: { role: 'assistant', content }, finish_reason: 'stop' }],
      usage: { prompt_tokens: result.prompt_eval_count || 0, completion_tokens: result.eval_count || 0, total_tokens: (result.prompt_eval_count || 0) + (result.eval_count || 0) }
    });
  } catch (error) {
    const status = error.status || (error.name === 'AbortError' ? 504 : 500);
    return send(res, status, { error: error.name === 'AbortError' ? 'Ollama request timed out.' : error.message || 'Relay request failed.' });
  }
});
server.listen(PORT, HOST, () => {
  console.log(`INFINITE REALM local AI Relay listening at http://${HOST}:${PORT}`);
  console.log(`Ollama: ${OLLAMA_BASE_URL} | Model: ${OLLAMA_MODEL}`);
  console.log('Local-only binding is enabled. Do not expose this service directly to the public internet.');
});
