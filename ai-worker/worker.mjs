import { readFileSync } from 'node:fs';
import { setTimeout as sleep } from 'node:timers/promises';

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

const config = {
  coordinator: (process.env.IR_COORDINATOR_URL || '').replace(/\/$/, ''),
  workerId: process.env.IR_WORKER_ID || '',
  token: process.env.IR_WORKER_TOKEN || '',
  roles: (process.env.IR_WORKER_ROLES || 'primary_narrator,npc_dialogue,story_analyst,check_advisor,reviewer').split(',').map(x => x.trim()).filter(Boolean),
  provider: process.env.IR_PROVIDER || 'ollama',
  providerBaseUrl: (process.env.IR_PROVIDER_BASE_URL || 'http://127.0.0.1:11434').replace(/\/$/, ''),
  providerModel: process.env.IR_PROVIDER_MODEL || 'hf.co/gguf/Qwen3.5-2B-GGUF:Q4_K_M',
  providerApiKey: process.env.IR_PROVIDER_API_KEY || '',
  pollMs: Number(process.env.IR_WORKER_POLL_MS || 3000),
  timeoutMs: Number(process.env.IR_PROVIDER_TIMEOUT_MS || 120000),
  contextWindow: Number(process.env.IR_WORKER_CONTEXT_WINDOW || 4096)
};

function validateConfig() {
  if (!config.coordinator || !config.workerId || !/^[A-Za-z0-9._-]{8,200}$/.test(config.token)) {
    throw new Error('Set IR_COORDINATOR_URL, IR_WORKER_ID, and a scoped IR_WORKER_TOKEN in ai-worker/.env.');
  }
  const coordinator = new URL(config.coordinator);
  if (coordinator.protocol !== 'https:' && !['localhost', '127.0.0.1', '[::1]'].includes(coordinator.hostname)) {
    throw new Error('Coordinator URL must use HTTPS (HTTP is allowed only for localhost development).');
  }
  const provider = new URL(config.providerBaseUrl);
  if (provider.protocol !== 'https:' && !['localhost', '127.0.0.1', '[::1]'].includes(provider.hostname)) {
    throw new Error('Provider URL must use HTTPS (HTTP is allowed only for a local provider).');
  }
  if (!['ollama', 'openai-compatible'].includes(config.provider)) {
    throw new Error('IR_PROVIDER must be ollama or openai-compatible.');
  }
  if (!config.roles.length || config.roles.some(role => !/^[a-z][a-z0-9_]{1,63}$/.test(role))) {
    throw new Error('IR_WORKER_ROLES contains an invalid role.');
  }
  if (!Number.isInteger(config.pollMs) || config.pollMs < 1000 || config.pollMs > 60000) {
    throw new Error('IR_WORKER_POLL_MS must be between 1000 and 60000.');
  }
}
function safeLog(message) {
  // Never log credentials, provider prompts, or model output.
  console.log(new Date().toISOString(), message);
}
async function requestJson(url, { method = 'POST', body, timeoutMs = 15000 } = {}) {
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), timeoutMs);
  try {
    const response = await fetch(url, {
      method,
      headers: {
        Authorization: `Bearer ${config.token}`,
        'Content-Type': 'application/json',
        'Cache-Control': 'no-store'
      },
      body: body === undefined ? undefined : JSON.stringify(body),
      signal: controller.signal
    });
    const payload = await response.json().catch(() => ({}));
    if (!response.ok) {
      const error = new Error(payload.error || `Coordinator returned HTTP ${response.status}.`);
      error.status = response.status;
      throw error;
    }
    return payload;
  } finally {
    clearTimeout(timeout);
  }
}
function normalizeMessages(job) {
  const messages = job?.task?.messages;
  if (!Array.isArray(messages) || messages.length < 1 || messages.length > 30) {
    throw new Error('Job does not contain a valid task.messages array.');
  }
  let total = 0;
  for (const item of messages) {
    if (!item || !['system', 'user', 'assistant'].includes(item.role) || typeof item.content !== 'string') {
      throw new Error('Job contains an invalid message.');
    }
    if (item.content.length > 20000) throw new Error('Job message exceeds local size limit.');
    total += item.content.length;
  }
  if (total > 80000) throw new Error('Job prompt exceeds local size limit.');
  return messages;
}
async function callProvider(job) {
  const messages = normalizeMessages(job);
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), config.timeoutMs);
  try {
    let url;
    let headers = { 'Content-Type': 'application/json' };
    let body;
    if (config.provider === 'ollama') {
      url = `${config.providerBaseUrl}/api/chat`;
      body = {
        model: config.providerModel,
        messages,
        stream: false,
        options: { num_ctx: config.contextWindow, temperature: 0.65 }
      };
    } else {
      url = `${config.providerBaseUrl}/v1/chat/completions`;
      if (config.providerApiKey) headers.Authorization = `Bearer ${config.providerApiKey}`;
      body = {
        model: config.providerModel,
        messages,
        stream: false,
        temperature: 0.65
      };
    }
    const response = await fetch(url, {
      method: 'POST',
      headers,
      body: JSON.stringify(body),
      signal: controller.signal
    });
    const payload = await response.json().catch(() => ({}));
    if (!response.ok) throw new Error(payload.error?.message || payload.error || `Provider returned HTTP ${response.status}.`);
    const output = config.provider === 'ollama' ? payload.message?.content : payload.choices?.[0]?.message?.content;
    if (typeof output !== 'string' || !output.trim()) throw new Error('Provider returned an empty or invalid response.');
    return {
      role: job.role,
      provider: config.provider,
      model: config.providerModel,
      content: output,
      usage: payload.usage || {
        prompt_tokens: payload.prompt_eval_count || 0,
        completion_tokens: payload.eval_count || 0
      }
    };
  } finally {
    clearTimeout(timeout);
  }
}
async function heartbeat() {
  return requestJson(`${config.coordinator}/v1/workers/heartbeat`, {
    body: {
      worker_id: config.workerId,
      status: 'online',
      capabilities: {
        provider: config.provider,
        model: config.providerModel,
        roles: config.roles,
        context_window: config.contextWindow,
        structured_output: false
      }
    }
  });
}
async function claimJob() {
  return requestJson(`${config.coordinator}/v1/workers/jobs/claim`, {
    body: {
      worker_id: config.workerId,
      roles: config.roles,
      capabilities: { provider: config.provider, model: config.providerModel }
    }
  });
}
async function sendJobSignal(job, action, body) {
  return requestJson(`${config.coordinator}/v1/workers/jobs/${encodeURIComponent(job.id)}/${action}`, {
    body: { worker_id: config.workerId, lease_token: job.lease_token, idempotency_key: job.idempotency_key, ...body }
  });
}
async function processJob(job) {
  if (!job || typeof job.id !== 'string' || typeof job.lease_token !== 'string' ||
      typeof job.idempotency_key !== 'string' || !config.roles.includes(job.role)) {
    throw new Error('Coordinator returned an invalid job or an unauthorized role.');
  }
  safeLog(`Claimed job ${job.id} (${job.role}).`);
  let heartbeatRunning = false;
  const leaseHeartbeat = setInterval(async () => {
    if (heartbeatRunning) return;
    heartbeatRunning = true;
    try {
      await sendJobSignal(job, 'heartbeat', {});
    } catch {
      safeLog(`Lease heartbeat failed for job ${job.id}; completion may be rejected if the lease expires.`);
    } finally {
      heartbeatRunning = false;
    }
  }, 15000);
  try {
    const output = await callProvider(job);
    await sendJobSignal(job, 'complete', { output });
    safeLog(`Submitted job ${job.id}; coordinator decides whether it is accepted for review.`);
  } catch (error) {
    try {
      await sendJobSignal(job, 'fail', {
        retryable: true,
        error_code: error.name === 'AbortError' ? 'provider_timeout' : 'provider_error'
      });
    } catch {
      safeLog(`Could not report failure for job ${job.id}; its lease must expire server-side.`);
    }
    safeLog(`Job ${job.id} failed (${error.name || 'provider_error'}); details were intentionally omitted from logs.`);
  } finally {
    clearInterval(leaseHeartbeat);
  }
}

validateConfig();
safeLog(`Worker starting: id=${config.workerId}, provider=${config.provider}, model=${config.providerModel}, roles=${config.roles.join(',')}`);
safeLog('This is a client scaffold: the coordinator endpoints must be deployed before it can claim real game jobs.');

let stopping = false;
process.on('SIGINT', () => { stopping = true; safeLog('Shutdown requested; stopping after the current request.'); });
process.on('SIGTERM', () => { stopping = true; safeLog('Shutdown requested; stopping after the current request.'); });

while (!stopping) {
  try {
    await heartbeat();
    const result = await claimJob();
    if (result.job) await processJob(result.job);
    else await sleep(config.pollMs);
  } catch (error) {
    safeLog(`Coordinator unavailable: ${error.message}`);
    await sleep(Math.min(config.pollMs * 2, 30000));
  }
}
safeLog('Worker stopped.');
