import test from "node:test";
import assert from "node:assert/strict";
import { runAiWorkerJob } from "./server.mjs";

const instanceId = "13b2168c-fd3f-45d8-9508-c75255b14a24";
const userId = "a0c0fcf7-163f-4e26-8205-c46932756e0d";
const jobId = "2c7f5e12-7e5a-4c5f-a6b1-0b4f6c9a8d10";

function response(payload) {
  return new Response(JSON.stringify(payload), {
    status: 200,
    headers: { "content-type": "application/json" },
  });
}

test("dispatches a player-safe job and returns only the completed worker draft", async (t) => {
  const originalFetch = globalThis.fetch;
  const requests = [];
  globalThis.fetch = async (url, options) => {
    const body = JSON.parse(options.body);
    requests.push({ url: String(url), body, headers: options.headers });
    if (String(url).endsWith("/rpc/ai_worker_enqueue_job")) {
      return response({ status: "queued", job_id: jobId, job_status: "queued" });
    }
    if (String(url).endsWith("/rpc/ai_worker_get_job_result")) {
      return response({
        status: "completed",
        job_id: jobId,
        review_status: "pending",
        output: {
          role: "primary_narrator",
          provider: "ollama",
          model: "test-local-model",
          content: '{"narration":"門後傳來微弱的敲擊聲。","actions":[],"needs_clarification":false,"clarification_question":null,"story_update":null}',
        },
      });
    }
    throw new Error("Unexpected URL " + url);
  };
  t.after(() => { globalThis.fetch = originalFetch; });

  const result = await runAiWorkerJob({
    instanceId,
    supabaseUrl: "https://example.supabase.co",
    serviceRoleKey: "sb_secret_test",
    authTimeoutMs: 1000,
    workerWaitMs: 1000,
    maxResponseBytes: 10000,
  }, { userId, memberRole: "player" }, [
    { role: "system", content: "player-safe rules" },
    { role: "user", content: "Listen at the door." },
  ], "11111111-1111-4111-8111-111111111111", "player_safe");

  assert.equal(result.jobId, jobId);
  assert.match(result.output.content, /門後傳來微弱的敲擊聲/);
  assert.equal(requests[0].body.p_created_by, userId);
  assert.equal(requests[0].body.p_context_scope, "player_safe");
  assert.equal(requests[0].body.p_role, "primary_narrator");
  assert.equal(requests[0].body.p_job_type, "narration");
  assert.equal(requests[0].body.p_payload.task.messages.length, 2);
  assert.equal(requests[1].body.p_created_by, userId);
  assert.equal(requests[0].headers.apikey, "sb_secret_test");
});

test("does not fall back when no eligible worker completes the queued job", async (t) => {
  const originalFetch = globalThis.fetch;
  let enqueueCount = 0;
  let pauseAlertCount = 0;
  globalThis.fetch = async (url, options) => {
    if (String(url).endsWith("/rpc/ai_worker_enqueue_job")) {
      enqueueCount += 1;
      return response({ status: "queued", job_id: jobId, job_status: "queued" });
    }
    if (String(url).endsWith("/rpc/ai_worker_get_job_result")) {
      return response({ status: "queued", job_id: jobId });
    }
    if (String(url).endsWith("/rpc/ai_worker_record_dispatch_pause")) {
      pauseAlertCount += 1;
      const body = JSON.parse(options.body);
      assert.equal(body.p_job_id, jobId);
      assert.equal(body.p_created_by, userId);
      assert.equal(body.p_last_status, "queued");
      return response({ ok: true, status: "alert_recorded" });
    }
    throw new Error("Unexpected URL " + url);
  };
  t.after(() => { globalThis.fetch = originalFetch; });

  await assert.rejects(
    runAiWorkerJob({
      instanceId,
      supabaseUrl: "https://example.supabase.co",
      serviceRoleKey: "sb_secret_test",
      authTimeoutMs: 1000,
      workerWaitMs: 20,
      maxResponseBytes: 10000,
    }, { userId, memberRole: "player" }, [
      { role: "system", content: "safe context" },
    ], "22222222-2222-4222-8222-222222222222", "player_safe"),
    (error) => error.status === 503 &&
      error.workerJobId === jobId &&
      error.workerStatus === "queued"
  );
  assert.equal(enqueueCount, 1);
  assert.equal(pauseAlertCount, 1);
});

test("rejects oversized context before writing a Worker job", async (t) => {
  const originalFetch = globalThis.fetch;
  let called = false;
  globalThis.fetch = async () => {
    called = true;
    throw new Error("Database must not be called for an oversized payload");
  };
  t.after(() => { globalThis.fetch = originalFetch; });

  await assert.rejects(
    runAiWorkerJob({
      instanceId,
      supabaseUrl: "https://example.supabase.co",
      serviceRoleKey: "sb_secret_test",
      authTimeoutMs: 1000,
      workerWaitMs: 1000,
      maxResponseBytes: 10000,
    }, { userId, memberRole: "gm" }, [
      { role: "system", content: "x".repeat(61000) },
    ], "33333333-3333-4333-8333-333333333333", "gm_private"),
    (error) => error.status === 413
  );
  assert.equal(called, false);
});


test("dispatches an optional reviewer role without recording a required-task pause alert", async (t) => {
  const originalFetch = globalThis.fetch;
  const requests = [];
  globalThis.fetch = async (url, options) => {
    const body = JSON.parse(options.body);
    requests.push({ url: String(url), body });
    if (String(url).endsWith("/rpc/ai_worker_enqueue_job")) {
      return response({ status: "queued", job_id: jobId, job_status: "queued" });
    }
    if (String(url).endsWith("/rpc/ai_worker_get_job_result")) {
      return response({
        status: "completed",
        job_id: jobId,
        output: { content: '{"approved":true,"concerns":[],"rationale":"未發現明確違規。"}' },
      });
    }
    throw new Error("Unexpected URL " + url);
  };
  t.after(() => { globalThis.fetch = originalFetch; });

  const result = await runAiWorkerJob({
    instanceId,
    supabaseUrl: "https://example.supabase.co",
    serviceRoleKey: "sb_secret_test",
    authTimeoutMs: 1000,
    workerWaitMs: 1000,
    maxResponseBytes: 10000,
  }, { userId, memberRole: "gm" }, [
    { role: "system", content: "review context" },
    { role: "user", content: "review this candidate" },
  ], "44444444-4444-4444-8444-444444444444", "gm_private", {
    role: "reviewer",
    jobType: "review",
    waitMs: 1000,
    recordPause: false,
  });

  assert.equal(result.jobId, jobId);
  assert.equal(requests[0].body.p_role, "reviewer");
  assert.equal(requests[0].body.p_job_type, "review");
  assert.equal(requests[0].body.p_context_scope, "gm_private");
  assert.equal(requests.some(request => request.url.endsWith("/rpc/ai_worker_record_dispatch_pause")), false);
});


test("dispatches a story analyst advisory job with the specialist role", async (t) => {
  const originalFetch = globalThis.fetch;
  const requests = [];
  globalThis.fetch = async (url, options) => {
    const body = JSON.parse(options.body);
    requests.push({ url: String(url), body });
    if (String(url).endsWith("/rpc/ai_worker_enqueue_job")) {
      return response({ status: "queued", job_id: jobId, job_status: "queued" });
    }
    if (String(url).endsWith("/rpc/ai_worker_get_job_result")) {
      return response({
        status: "completed",
        job_id: jobId,
        output: { content: '{"observations":["場景狀態與已公開線索一致。"],"unresolved_questions":[],"rationale":"依目前可見資料判斷。"}' },
      });
    }
    throw new Error("Unexpected URL " + url);
  };
  t.after(() => { globalThis.fetch = originalFetch; });

  const result = await runAiWorkerJob({
    instanceId,
    supabaseUrl: "https://example.supabase.co",
    serviceRoleKey: "sb_secret_test",
    authTimeoutMs: 1000,
    workerWaitMs: 1000,
    maxResponseBytes: 10000,
  }, { userId, memberRole: "gm" }, [
    { role: "system", content: "private story context" },
    { role: "user", content: "check continuity" },
  ], "55555555-5555-4555-8555-555555555555", "gm_private", {
    role: "story_analyst",
    jobType: "story_analysis",
    waitMs: 1000,
    recordPause: false,
  });

  assert.equal(result.jobId, jobId);
  assert.equal(requests[0].body.p_role, "story_analyst");
  assert.equal(requests[0].body.p_job_type, "story_analysis");
  assert.equal(requests[0].body.p_context_scope, "gm_private");
  assert.equal(requests.some(request => request.url.endsWith("/rpc/ai_worker_record_dispatch_pause")), false);
});
