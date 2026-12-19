import { createClient } from "npm:@supabase/supabase-js@2";

const supabaseUrl = Deno.env.get("SUPABASE_URL");
const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
if (!supabaseUrl || !serviceRoleKey) {
  throw new Error("Missing Supabase Edge Function environment.");
}

const db = createClient(supabaseUrl, serviceRoleKey, {
  auth: { persistSession: false, autoRefreshToken: false },
});

const allowedOrigins = new Set([
  "https://appleton1539.github.io",
  "http://localhost:5500",
  "http://127.0.0.1:5500",
]);
const pairingAttempts = new Map<string, { count: number; resetAt: number }>();
const MAX_BODY_BYTES = 96 * 1024;
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
const TOKEN_RE = /^[0-9a-f]{64}$/;

function headersFor(origin: string | null): Headers {
  const headers = new Headers({
    "Content-Type": "application/json; charset=utf-8",
    "Cache-Control": "no-store",
    "X-Content-Type-Options": "nosniff",
    "Vary": "Origin",
  });
  if (origin && allowedOrigins.has(origin)) {
    headers.set("Access-Control-Allow-Origin", origin);
    headers.set("Access-Control-Allow-Methods", "POST, OPTIONS");
    headers.set("Access-Control-Allow-Headers", "authorization, content-type");
    headers.set("Access-Control-Max-Age", "600");
  }
  return headers;
}

function respond(status: number, body: Record<string, unknown>, origin: string | null): Response {
  return new Response(JSON.stringify(body), { status, headers: headersFor(origin) });
}

function getRoutePath(url: URL): string {
  const marker = "/ai-worker";
  const index = url.pathname.indexOf(marker);
  return index >= 0 ? url.pathname.slice(index + marker.length) || "/" : url.pathname;
}

async function readJson(req: Request): Promise<Record<string, unknown> | null> {
  const contentLength = Number(req.headers.get("content-length") || 0);
  if (contentLength > MAX_BODY_BYTES) return null;
  const raw = await req.text();
  if (new TextEncoder().encode(raw).byteLength > MAX_BODY_BYTES) return null;
  try {
    const value = JSON.parse(raw);
    if (!value || typeof value !== "object" || Array.isArray(value)) return null;
    return value as Record<string, unknown>;
  } catch {
    return null;
  }
}

function bearer(req: Request): string | null {
  const value = req.headers.get("authorization") || "";
  const match = /^Bearer ([0-9a-f]{64})$/i.exec(value);
  return match ? match[1].toLowerCase() : null;
}

function allowPairingAttempt(req: Request): boolean {
  const ip = req.headers.get("cf-connecting-ip") || req.headers.get("x-forwarded-for")?.split(",")[0]?.trim() || "unknown";
  const now = Date.now();
  const entry = pairingAttempts.get(ip);
  if (!entry || entry.resetAt <= now) {
    pairingAttempts.set(ip, { count: 1, resetAt: now + 60_000 });
    return true;
  }
  if (entry.count >= 10) return false;
  entry.count += 1;
  return true;
}

function rpcError(status: number, code: string, origin: string | null): Response {
  return respond(status, { ok: false, error: code }, origin);
}

Deno.serve(async (req: Request) => {
  const origin = req.headers.get("origin");
  if (req.method === "OPTIONS") {
    if (origin && !allowedOrigins.has(origin)) {
      return new Response(null, { status: 403, headers: headersFor(null) });
    }
    return new Response(null, { status: 204, headers: headersFor(origin) });
  }
  if (req.method !== "POST") return rpcError(405, "method_not_allowed", origin);

  const path = getRoutePath(new URL(req.url));
  const body = await readJson(req);
  if (!body) return rpcError(400, "invalid_json_or_request_too_large", origin);

  if (path === "/v1/workers/pair") {
    if (!allowPairingAttempt(req)) return rpcError(429, "pairing_rate_limited", origin);
    const pairingCode = body.pairing_code;
    const displayName = body.display_name;
    const providerKind = body.provider_kind;
    const providerModel = body.provider_model;
    const capabilities = body.capabilities;
    if (typeof pairingCode !== "string" || !TOKEN_RE.test(pairingCode)
      || typeof displayName !== "string" || displayName.trim().length < 1 || displayName.trim().length > 80
      || !["ollama", "lmstudio", "openai_compatible"].includes(String(providerKind))
      || typeof providerModel !== "string" || providerModel.trim().length < 1 || providerModel.trim().length > 160
      || !Array.isArray(capabilities) || capabilities.length < 1 || capabilities.length > 5
      || capabilities.some((role) => typeof role !== "string")) {
      return rpcError(400, "invalid_pairing_request", origin);
    }

    const { data, error } = await db.rpc("exchange_ai_worker_pairing_code", {
      p_pairing_code: pairingCode,
      p_display_name: displayName.trim(),
      p_provider_kind: providerKind,
      p_provider_model: providerModel.trim(),
      p_capabilities: capabilities,
    });
    if (error || !data?.ok) return rpcError(401, "pairing_code_invalid_or_expired", origin);
    return respond(200, data, origin);
  }

  const workerToken = bearer(req);
  const workerId = body.worker_id;
  if (!workerToken || typeof workerId !== "string" || !UUID_RE.test(workerId)) {
    return rpcError(401, "worker_authentication_required", origin);
  }

  if (path === "/v1/workers/heartbeat") {
    const { data, error } = await db.rpc("ai_worker_heartbeat", {
      p_worker_id: workerId,
      p_worker_token: workerToken,
    });
    if (error) return rpcError(500, "worker_heartbeat_failed", origin);
    return respond(data?.ok ? 200 : 401, data || { ok: false }, origin);
  }

  if (path === "/v1/workers/jobs/claim") {
    const { data, error } = await db.rpc("ai_worker_claim_job", {
      p_worker_id: workerId,
      p_worker_token: workerToken,
    });
    if (error) return rpcError(500, "job_claim_failed", origin);
    return respond(data?.ok ? 200 : 401, data || { ok: false }, origin);
  }

  const match = /^\/v1\/workers\/jobs\/([0-9a-f-]{36})\/(heartbeat|complete|fail)$/.exec(path);
  if (!match || !UUID_RE.test(match[1])) return rpcError(404, "route_not_found", origin);

  const jobId = match[1];
  const action = match[2];
  const leaseToken = body.lease_token;
  if (typeof leaseToken !== "string" || !TOKEN_RE.test(leaseToken)) {
    return rpcError(400, "invalid_lease_token", origin);
  }

  if (action === "heartbeat") {
    const { data, error } = await db.rpc("ai_worker_renew_job_lease", {
      p_worker_id: workerId,
      p_worker_token: workerToken,
      p_job_id: jobId,
      p_lease_token: leaseToken,
    });
    if (error) return rpcError(500, "lease_renewal_failed", origin);
    return respond(data?.ok ? 200 : 409, data || { ok: false }, origin);
  }

  if (action === "complete") {
    if (typeof body.idempotency_key !== "string" || !body.output
      || typeof body.output !== "object" || Array.isArray(body.output)) {
      return rpcError(400, "invalid_completion_payload", origin);
    }
    const { data, error } = await db.rpc("ai_worker_complete_job", {
      p_worker_id: workerId,
      p_worker_token: workerToken,
      p_job_id: jobId,
      p_lease_token: leaseToken,
      p_idempotency_key: body.idempotency_key,
      p_output: body.output,
    });
    if (error) return rpcError(500, "job_completion_failed", origin);
    return respond(data?.ok ? 200 : 409, data || { ok: false }, origin);
  }

  if (action === "fail") {
    if (typeof body.idempotency_key !== "string" || typeof body.retryable !== "boolean"
      || typeof body.error_code !== "string") {
      return rpcError(400, "invalid_failure_payload", origin);
    }
    const { data, error } = await db.rpc("ai_worker_fail_job", {
      p_worker_id: workerId,
      p_worker_token: workerToken,
      p_job_id: jobId,
      p_lease_token: leaseToken,
      p_idempotency_key: body.idempotency_key,
      p_retryable: body.retryable,
      p_error_code: body.error_code,
    });
    if (error) return rpcError(500, "job_failure_report_failed", origin);
    return respond(data?.ok ? 200 : 409, data || { ok: false }, origin);
  }

  return rpcError(404, "route_not_found", origin);
});
