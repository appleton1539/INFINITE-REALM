import { createClient } from "npm:@supabase/supabase-js@2";

const supabaseUrl = Deno.env.get("SUPABASE_URL") || "";
const anonKey = Deno.env.get("SUPABASE_ANON_KEY") || Deno.env.get("SUPABASE_PUBLISHABLE_KEY") || "";
const primaryKey = Deno.env.get("IR_AI_PROVIDER_PRIMARY_KEY") || "";
const primaryModel = Deno.env.get("IR_AI_PROVIDER_PRIMARY_MODEL") || "";
const MAX_BODY_BYTES = 64 * 1024;
const allowedOrigins = new Set([
  "https://appleton1539.github.io",
  "http://localhost:5500",
  "http://127.0.0.1:5500",
]);

if (!supabaseUrl || !anonKey) {
  throw new Error("AI GM coordinator requires Supabase URL and publishable/anon key.");
}

const authClient = createClient(supabaseUrl, anonKey, {
  auth: { persistSession: false, autoRefreshToken: false },
});

function responseHeaders(origin: string | null): Headers {
  const headers = new Headers({
    "Content-Type": "application/json; charset=utf-8",
    "Cache-Control": "no-store",
    "X-Content-Type-Options": "nosniff",
    "Vary": "Origin",
  });
  if (origin && allowedOrigins.has(origin)) {
    headers.set("Access-Control-Allow-Origin", origin);
    headers.set("Access-Control-Allow-Methods", "GET, POST, OPTIONS");
    headers.set("Access-Control-Allow-Headers", "authorization, content-type");
    headers.set("Access-Control-Max-Age", "600");
  }
  return headers;
}

function reply(status: number, payload: Record<string, unknown>, origin: string | null): Response {
  return new Response(JSON.stringify(payload), { status, headers: responseHeaders(origin) });
}

function routePath(url: URL): string {
  const marker = "/ai-gm";
  const index = url.pathname.indexOf(marker);
  return index >= 0 ? url.pathname.slice(index + marker.length) || "/" : url.pathname;
}

function bearer(req: Request): string | null {
  const match = /^Bearer\s+(.+)$/i.exec(req.headers.get("authorization") || "");
  return match?.[1]?.trim() || null;
}

async function authenticate(req: Request): Promise<{ id: string } | null> {
  const token = bearer(req);
  if (!token || token.length > 8192) return null;
  const { data, error } = await authClient.auth.getUser(token);
  if (error || !data.user?.id) return null;
  return { id: data.user.id };
}

async function readJson(req: Request): Promise<Record<string, unknown> | null> {
  const length = Number(req.headers.get("content-length") || 0);
  if (Number.isFinite(length) && length > MAX_BODY_BYTES) return null;
  const raw = await req.text();
  if (new TextEncoder().encode(raw).byteLength > MAX_BODY_BYTES) return null;
  try {
    const value: unknown = JSON.parse(raw);
    if (!value || typeof value !== "object" || Array.isArray(value)) return null;
    return value as Record<string, unknown>;
  } catch {
    return null;
  }
}

Deno.serve(async (req: Request) => {
  const origin = req.headers.get("origin");
  if (req.method === "OPTIONS") {
    if (origin && !allowedOrigins.has(origin)) {
      return new Response(null, { status: 403, headers: responseHeaders(null) });
    }
    return new Response(null, { status: 204, headers: responseHeaders(origin) });
  }

  if (origin && !allowedOrigins.has(origin)) {
    return reply(403, { ok: false, error: "origin_not_allowed" }, null);
  }

  const user = await authenticate(req);
  if (!user) return reply(401, { ok: false, error: "authentication_required" }, origin);

  const path = routePath(new URL(req.url));
  if (req.method === "GET" && path === "/status") {
    return reply(200, {
      ok: true,
      coordinator: "cloud",
      authenticated: true,
      provider_configured: Boolean(primaryKey && primaryModel),
      shared_provider_ready: false,
      stage: "bootstrap_only",
      message: "Cloud AI GM 尚未完成副本權限與劇情上下文整合，目前不可用於正式遊戲。",
    }, origin);
  }

  if (req.method !== "POST") {
    return reply(405, { ok: false, error: "method_not_allowed" }, origin);
  }

  const body = await readJson(req);
  if (!body) return reply(400, { ok: false, error: "invalid_json_or_request_too_large" }, origin);

  if (path === "/preview" || path === "/chat" || path === "/proposals/validate" || path === "/session/reset") {
    return reply(501, {
      ok: false,
      error: "cloud_ai_route_not_ready",
      stage: "bootstrap_only",
      request_actor: user.id,
      message: "此端點已建立安全的 JWT 入口；副本席位驗證、上下文組裝與權威 RPC 尚未接入，因此暫不執行。",
    }, origin);
  }

  return reply(404, { ok: false, error: "route_not_found" }, origin);
});
