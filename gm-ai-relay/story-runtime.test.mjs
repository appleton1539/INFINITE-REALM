import assert from "node:assert/strict";
import http from "node:http";
import test from "node:test";
import { createRelayServer } from "./server.mjs";

const userId = "11111111-1111-4111-8111-111111111111";
const instanceId = "22222222-2222-4222-8222-222222222222";
const relayToken = "a".repeat(64);
const privateGmContext = {
  truth: "private scenario truth",
  clues: { medical_log: { requires: ["medical_terminal"] } },
};

function response(payload, status = 200) {
  return new Response(JSON.stringify(payload), {
    status,
    headers: { "content-type": "application/json" },
  });
}

function postJson(port, path, body = {}) {
  return new Promise((resolve, reject) => {
    const request = http.request({
      hostname: "127.0.0.1",
      port,
      path,
      method: "POST",
      headers: {
        "content-type": "application/json",
        "content-length": Buffer.byteLength(JSON.stringify(body)),
        authorization: "Bearer test-user-jwt",
        "x-ir-relay-token": relayToken,
      },
    }, (res) => {
      const chunks = [];
      res.on("data", (chunk) => chunks.push(chunk));
      res.on("end", () => {
        const text = Buffer.concat(chunks).toString("utf8");
        resolve({ status: res.statusCode, body: JSON.parse(text) });
      });
    });
    request.on("error", reject);
    request.end(JSON.stringify(body));
  });
}

function mockSupabaseFetch(calls) {
  return async (input, options = {}) => {
    const url = String(input);
    calls.push({ url, headers: options.headers || {}, body: options.body ? JSON.parse(options.body) : null });
    if (url.endsWith("/auth/v1/user")) return response({ id: userId });
    if (url.endsWith("/rpc/validate_ai_relay_session")) {
      return response({ ok: true, user_id: userId, member_role: "gm" });
    }
    if (url.endsWith("/rpc/get_ai_story_context")) {
      return response({
        status: "story_context_loaded",
        instance: { id: instanceId, title: "Story test" },
        scenario: { title: "Ash Observatory", version_label: "v0.3-dev" },
        runtime: {
          current_scene_key: "S0",
          story_state: { scene_flags: {}, clues: {}, objectives: {}, npcs: {} },
          gm_context: privateGmContext,
          revision: 4,
        },
        recent_events: [],
      });
    }
    if (url.endsWith("/rpc/save_ai_story_state")) {
      return response({
        instance_id: instanceId,
        revision: 5,
        current_scene_key: "S1",
      });
    }
    return response({ message: "Unexpected mocked Supabase request" }, 500);
  };
}

const config = {
  instanceId,
  model: "test-model",
  modelUrl: "http://127.0.0.1:11434/v1/chat/completions",
  supabaseUrl: "https://supabase.test",
  supabaseKey: "sb_publishable_test",
  serviceRoleKey: "sb_secret_test",
  requireStoryContext: true,
  origins: [],
  maxBodyBytes: 65536,
  maxResponseBytes: 1048576,
  maxRequests: 20,
  maxConcurrent: 1,
  authTimeoutMs: 2000,
  timeoutMs: 2000,
};

test("GM story status omits private GM context from the browser response", async () => {
  const originalFetch = globalThis.fetch;
  const calls = [];
  globalThis.fetch = mockSupabaseFetch(calls);
  const server = createRelayServer(config);
  await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
  try {
    const port = server.address().port;
    const result = await postJson(port, "/v1/story/status");
    assert.equal(result.status, 200);
    assert.equal(result.body.story_runtime.current_scene_key, "S0");
    assert.equal(result.body.story_runtime.revision, 4);
    assert.equal(JSON.stringify(result.body).includes("private scenario truth"), false);
    const storyCall = calls.find((call) => call.url.endsWith("/rpc/get_ai_story_context"));
    assert.equal(storyCall.headers.apikey, "sb_secret_test");
    assert.equal(storyCall.headers.authorization, undefined);
  } finally {
    await new Promise((resolve) => server.close(resolve));
    globalThis.fetch = originalFetch;
  }
});

test("saving player-facing story state preserves server-side GM context", async () => {
  const originalFetch = globalThis.fetch;
  const calls = [];
  globalThis.fetch = mockSupabaseFetch(calls);
  const server = createRelayServer(config);
  await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
  try {
    const port = server.address().port;
    const result = await postJson(port, "/v1/story/state", {
      current_scene_key: "S1",
      story_state: { scene_flags: { reception_entered: true }, clues: {}, objectives: {}, npcs: {} },
      expected_revision: 4,
    });
    assert.equal(result.status, 200);
    assert.equal(result.body.story_runtime.revision, 5);
    const saveCall = calls.find((call) => call.url.endsWith("/rpc/save_ai_story_state"));
    assert.deepEqual(saveCall.body.p_gm_context, privateGmContext);
    assert.equal(saveCall.body.p_expected_revision, 4);
    assert.equal(saveCall.headers.apikey, "sb_secret_test");
    assert.equal(saveCall.headers.authorization, undefined);
  } finally {
    await new Promise((resolve) => server.close(resolve));
    globalThis.fetch = originalFetch;
  }
});
