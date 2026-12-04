import http from "node:http";
import crypto from "node:crypto";
import { pathToFileURL } from "node:url";

const json = (res, status, payload, extra = {}) => {
  const body = JSON.stringify(payload);
  res.writeHead(status, {
    "content-type": "application/json; charset=utf-8",
    "content-length": Buffer.byteLength(body),
    "cache-control": "no-store",
    "x-content-type-options": "nosniff",
    ...extra,
  });
  res.end(body);
};

const isLoopback = (hostname) =>
  hostname === "localhost" ||
  hostname === "127.0.0.1" ||
  hostname === "::1" ||
  hostname === "[::1]";

function loadConfig(env = process.env) {
  const instanceId = env.IR_RELAY_INSTANCE_ID || "";
  const accessToken = env.IR_RELAY_ACCESS_TOKEN || "";
  const model = env.IR_MODEL_ID || "";
  const baseUrl = env.IR_MODEL_BASE_URL || "http://127.0.0.1:11434/v1";
  const origins = (env.IR_ALLOWED_ORIGINS || "https://appleton1539.github.io")
    .split(",").map((x) => x.trim()).filter(Boolean);
  let parsed;
  try { parsed = new URL(baseUrl); } catch { throw new Error("IR_MODEL_BASE_URL must be a valid URL"); }
  if (parsed.protocol !== "http:" || !isLoopback(parsed.hostname) ||
      parsed.username || parsed.password || parsed.search || parsed.hash ||
      !["/v1", "/v1/"].includes(parsed.pathname)) {
    throw new Error("Model URL must be HTTP loopback with the exact /v1 path");
  }
  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(instanceId)) {
    throw new Error("IR_RELAY_INSTANCE_ID must be a UUID");
  }
  if (accessToken.length < 32) throw new Error("IR_RELAY_ACCESS_TOKEN must be at least 32 characters");
  if (!model || model.length > 160) throw new Error("IR_MODEL_ID is required (max 160 characters)");
  if (!origins.length || origins.some((origin) => {
    try { const u = new URL(origin); return !["https:", "http:"].includes(u.protocol) || u.origin !== origin; }
    catch { return true; }
  })) throw new Error("IR_ALLOWED_ORIGINS must contain exact origins");
  const port = Number(env.IR_RELAY_PORT || 8787);
  if (!Number.isInteger(port) || port < 1 || port > 65535) throw new Error("Invalid IR_RELAY_PORT");
  const maxRequests = Number(env.IR_RELAY_MAX_REQUESTS_PER_MINUTE || 20);
  const maxConcurrent = Number(env.IR_RELAY_MAX_CONCURRENT || 2);
  const timeoutMs = Number(env.IR_RELAY_TIMEOUT_MS || 90000);
  if (![maxRequests, maxConcurrent, timeoutMs].every(Number.isInteger) ||
      maxRequests < 1 || maxConcurrent < 1 || timeoutMs < 1000) throw new Error("Invalid relay limits");
  return {
    instanceId, accessToken, model,
    modelUrl: new URL("chat/completions", parsed.href.endsWith("/") ? parsed : new URL(parsed.href + "/")).href,
    origins, port, maxRequests, maxConcurrent, timeoutMs,
    maxBodyBytes: 65536,
    maxResponseBytes: 1048576,
  };
}

function tokenMatches(candidate, expected) {
  if (typeof candidate !== "string") return false;
  const a = crypto.createHash("sha256").update(candidate).digest();
  const b = crypto.createHash("sha256").update(expected).digest();
  return crypto.timingSafeEqual(a, b);
}

async function readJson(req, maxBytes) {
  const chunks = [];
  let size = 0;
  for await (const chunk of req) {
    size += chunk.length;
    if (size > maxBytes) throw Object.assign(new Error("Request body too large"), { status: 413 });
    chunks.push(chunk);
  }
  try { return JSON.parse(Buffer.concat(chunks).toString("utf8")); }
  catch { throw Object.assign(new Error("Invalid JSON"), { status: 400 }); }
}

async function readLimited(response, maxBytes) {
  const reader = response.body?.getReader();
  if (!reader) return "";
  const chunks = [];
  let size = 0;
  while (true) {
    const { done, value } = await reader.read();
    if (done) break;
    size += value.byteLength;
    if (size > maxBytes) {
      await reader.cancel();
      throw new Error("Model response exceeded size limit");
    }
    chunks.push(Buffer.from(value));
  }
  return Buffer.concat(chunks).toString("utf8");
}

export function createRelayServer(config) {
  const rate = new Map();
  let active = 0;
  const server = http.createServer(async (req, res) => {
    const origin = req.headers.origin;
    if (origin && !config.origins.includes(origin)) return json(res, 403, { error: "Origin not allowed" });
    const cors = origin ? {
      "access-control-allow-origin": origin,
      "vary": "Origin",
      "access-control-allow-methods": "POST, GET, OPTIONS",
      "access-control-allow-headers": "Authorization, Content-Type",
      "access-control-max-age": "600",
    } : {};
    if (req.method === "OPTIONS") {
      res.writeHead(204, cors);
      return res.end();
    }
    const path = new URL(req.url, "http://relay.local").pathname;
    if (req.method === "GET" && path === "/health") {
      return json(res, 200, { ok: true, instance_id: config.instanceId }, cors);
    }
    if (req.method !== "POST" || path !== "/v1/chat/completions") {
      return json(res, 404, { error: "Not found" }, cors);
    }
    const authorization = req.headers.authorization || "";
    const candidate = authorization.startsWith("Bearer ") ? authorization.slice(7) : "";
    if (!tokenMatches(candidate, config.accessToken)) return json(res, 401, { error: "Unauthorized" }, cors);
    const ip = req.socket.remoteAddress || "unknown";
    const now = Date.now();
    const windowStart = now - 60000;
    if (!rate.has(ip) && rate.size >= 5000) return json(res, 503, { error: "Relay rate-limit capacity reached" }, cors);
    const timestamps = (rate.get(ip) || []).filter((t) => t > windowStart);
    if (timestamps.length >= config.maxRequests) return json(res, 429, { error: "Rate limit exceeded" }, cors);
    timestamps.push(now);
    rate.set(ip, timestamps);
    if (active >= config.maxConcurrent) return json(res, 503, { error: "Relay is busy; retry shortly" }, cors);
    if (Number(req.headers["content-length"] || 0) > config.maxBodyBytes) {
      return json(res, 413, { error: "Request body too large" }, cors);
    }
    active++;
    try {
      const input = await readJson(req, config.maxBodyBytes);
      if (!input || input.instance_id !== config.instanceId || !Array.isArray(input.messages) ||
          input.messages.length < 1 || input.messages.length > 20 || input.stream === true) {
        return json(res, 400, { error: "Invalid instance or chat request" }, cors);
      }
      let totalChars = 0;
      const messages = [];
      for (const message of input.messages) {
        if (!message || !["system", "user", "assistant"].includes(message.role) ||
            typeof message.content !== "string" || message.content.length > 12000) {
          return json(res, 400, { error: "Messages must contain plain text system/user/assistant entries" }, cors);
        }
        totalChars += message.content.length;
        if (totalChars > 48000) return json(res, 413, { error: "Conversation is too large" }, cors);
        messages.push({ role: message.role, content: message.content });
      }
      const controller = new AbortController();
      const timeout = setTimeout(() => controller.abort(), config.timeoutMs);
      let upstream;
      let text;
      try {
        upstream = await fetch(config.modelUrl, {
          method: "POST",
          headers: { "content-type": "application/json" },
          body: JSON.stringify({ model: config.model, messages, stream: false }),
          signal: controller.signal,
        });
        text = await readLimited(upstream, config.maxResponseBytes);
      } finally {
        clearTimeout(timeout);
      }
      if (!upstream.ok) return json(res, 502, { error: "Local model request failed", upstream_status: upstream.status }, cors);
      let payload;
      try { payload = JSON.parse(text); } catch { return json(res, 502, { error: "Local model returned invalid JSON" }, cors); }
      if (typeof payload?.choices?.[0]?.message?.content !== "string") {
        return json(res, 502, { error: "Local model response format is unsupported" }, cors);
      }
      return json(res, 200, payload, cors);
    } catch (error) {
      const status = error?.status || (error?.name === "AbortError" ? 504 : 502);
      return json(res, status, { error: status === 504 ? "Local model timed out" : status === 400 || status === 413 ? error.message : "Relay could not reach the local model" }, cors);
    } finally {
      active--;
    }
  });
  return server;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  try {
    const config = loadConfig();
    const server = createRelayServer(config);
    server.listen(config.port, "127.0.0.1", () => {
      console.log(`INFINITE REALM GM AI Relay listening on 127.0.0.1:${config.port} for instance ${config.instanceId}`);
      console.log("Only the relay port is intended for tunnel access; never expose the model server port.");
    });
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
}
