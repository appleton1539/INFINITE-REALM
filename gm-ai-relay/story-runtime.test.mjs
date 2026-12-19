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
  npc: { lin_che: { display_name: "林澈" } },
  npc_runtime_defaults: {
    lin_che: { status: "trapped", relationship: "wary", location: "S2", memory: [], last_action: null },
  },
  npc_action_rules: { actions_by_npc: { lin_che: ["wait", "move", "investigate", "assist", "speak", "interact", "withdraw"] } },
  npc_movement_rules: { scene_adjacency: { S0: ["S1"], S1: ["S0", "S2"], S2: ["S1", "S3"], S3: ["S2", "S4"], S4: ["S3", "S5"], S5: ["S4"] } },
};

function response(payload, status = 200) {
  return new Response(JSON.stringify(payload), {
    status,
    headers: { "content-type": "application/json" },
  });
}

function postJson(port, path, body = {}, extraHeaders = {}) {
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
        ...extraHeaders,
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

function mockSupabaseFetch(calls, memberRole = "gm") {
  return async (input, options = {}) => {
    const url = String(input);
    calls.push({ url, headers: options.headers || {}, body: options.body ? JSON.parse(options.body) : null });
    if (url.endsWith("/auth/v1/user")) return response({ id: userId });
    if (url.endsWith("/rpc/validate_ai_relay_session")) {
      return response({ ok: true, user_id: userId, member_role: memberRole });
    }
    if (url.endsWith("/rpc/get_ai_story_preview_context")) {
      return response({
        status: "story_preview_context_loaded",
        scenario: {
          title: "Ash Observatory",
          version_label: "v0.3-dev",
          content_md: "Opening scene data",
          structured_data: { player_visible: { scenes: [{ key: "S0" }, { key: "S1" }, { key: "S2" }] } },
        },
        gm_context: privateGmContext,
      });
    }
    if (url.endsWith("/rpc/get_ai_story_context")) {
      return response({
        status: "story_context_loaded",
        instance: { id: instanceId, title: "Story test" },
        scenario: {
          title: "Ash Observatory", version_label: "v0.3-dev",
          structured_data: { player_visible: {
            scenes: [{ key: "S0" }, { key: "S1" }, { key: "S2" }],
            objectives: [{ key: "signal_source" }, { key: "star_core_record" }],
          } },
        },
        runtime: {
          current_scene_key: "S0",
          story_state: { scene_flags: {}, clues: {}, objectives: {}, npcs: {
            lin_che: { status: "trapped", relationship: "wary", location: "S2", memory: [], last_action: null },
          } },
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
 
test("AI story update is stored as a private proposal and excluded from player chat history", async () => {
  const originalFetch = globalThis.fetch;
  const calls = [];
  globalThis.fetch = async (input, options = {}) => {
    const url = String(input);
    if (url.endsWith("/chat/completions")) {
      calls.push({ url, headers: options.headers || {}, body: JSON.parse(options.body) });
      return response({ choices: [{ message: { role: "assistant", content: JSON.stringify({
        narration: "你讀取了醫療終端，取得一份紀錄。",
        actions: [],
        needs_clarification: false,
        clarification_question: null,
        story_update: {
          clues: { medical_log: true },
          objectives: { signal_source: "completed" },
          npc_updates: { lin_che: {
            status: "rescued", relationship: "wary", location: "S2",
            memory_note: "玩家解除門框阻擋並救出林澈。",
            action: "wait",
            action_note: "林澈仍在維修通道，先留在原地等待玩家確認後續安排。",
          } },
          rationale: "玩家已完成終端讀取並確認內容。",
        },
      }) } }] });
    }
    if (url.endsWith("/rest/v1/combat_encounters?select=id,title,round_number,active_turn_index,grid_cell_meters,started_at&instance_id=eq." + instanceId + "&status=eq.active&order=started_at.desc&limit=10")) {
      return response([]);
    }
    if (url.endsWith("/rpc/create_ai_story_proposal")) {
      calls.push({ url, headers: options.headers || {}, body: JSON.parse(options.body) });
      return response({ proposal_id: "33333333-3333-4333-8333-333333333333", status: "pending", base_revision: 4 });
    }
    if (url.endsWith("/rpc/append_ai_story_exchange")) {
      calls.push({ url, body: JSON.parse(options.body) });
      return response({ event_id: 9 });
    }
    return mockSupabaseFetch(calls, "player")(input, options);
  };
  const server = createRelayServer(config);
  await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
  try {
    const result = await postJson(server.address().port, "/v1/chat/completions", {
      instance_id: instanceId,
      message: "讀取醫療終端",
      provider: { protocol: "openai-compatible", baseUrl: "https://api.openai.com/v1", model: "gpt-test" },
    }, { "x-ir-model-api-key": "sk-test-chat" });
    assert.equal(result.status, 200);
    assert.equal(result.body.ir_story_proposal.status, "pending");
    assert.equal(result.body.ir_action_plan.story_update, undefined);
    const modelCall = calls.find((call) => call.url.endsWith("/chat/completions"));
    assert.equal(modelCall.headers.authorization, "Bearer sk-test-chat");
    assert.equal(modelCall.body.model, "gpt-test");
    assert.equal(modelCall.body.messages.some((message) => message.content.includes("private scenario truth")), true);
    const systemPrompt = modelCall.body.messages.find((message) => message.role === "system")?.content || "";
    assert.match(systemPrompt, /不得描述尚未抵達的未來場景/);
    assert.match(systemPrompt, /玩家猜測正確、要求你劇透/);
    assert.match(systemPrompt, /story_update.rationale 是 GM 私有內容/);
    assert.match(systemPrompt, /npc_dialogue/);
    assert.match(systemPrompt, /npc_movement_rules/);
    assert.match(systemPrompt, /受困 NPC 不可移動/);
    assert.match(systemPrompt, /information_ceiling/);
    assert.match(systemPrompt, /錄音與文件片段必須逐段依 requires 解鎖/);
    assert.match(systemPrompt, /任何持久狀態改變都只能提出可審核提案/);
    const proposalCall = calls.find((call) => call.url.endsWith("/rpc/create_ai_story_proposal"));
    assert.deepEqual(proposalCall.body.p_proposal.clues, { medical_log: true });
    assert.deepEqual(proposalCall.body.p_proposal.npc_updates.lin_che, {
      status: "rescued", relationship: "wary", location: "S2",
      memory_note: "玩家解除門框阻擋並救出林澈。",
      action: "wait",
      action_note: "林澈仍在維修通道，先留在原地等待玩家確認後續安排。",
    });
    assert.equal(proposalCall.body.p_base_revision, 4);
    const exchangeCall = calls.find((call) => call.url.endsWith("/rpc/append_ai_story_exchange"));
    assert.equal(exchangeCall.body.p_ai_response.includes("story_update"), false);
    assert.equal(exchangeCall.body.p_ai_response.includes("medical_log"), false);
    assert.equal(proposalCall.headers.apikey, "sb_secret_test");
    assert.equal(proposalCall.headers.authorization, undefined);
  } finally {
    await new Promise((resolve) => server.close(resolve));
    globalThis.fetch = originalFetch;
  }
});

test("only GM can list and approve proposals; review uses optimistic revision", async () => {
  const originalFetch = globalThis.fetch;
  const calls = [];
  globalThis.fetch = async (input, options = {}) => {
    const url = String(input);
    if (url.endsWith("/rest/v1/instance_story_proposals?select=id,base_revision,proposal,status,created_at,review_note&instance_id=eq." + instanceId + "&status=eq.pending&order=created_at.asc")) {
      calls.push({ url, headers: options.headers || {} });
      return response([{ id: "33333333-3333-4333-8333-333333333333", base_revision: 4, proposal: { clues: { medical_log: true } }, status: "pending" }]);
    }
    if (url.endsWith("/rpc/review_ai_story_proposal")) {
      calls.push({ url, body: JSON.parse(options.body) });
      return response({ proposal_id: "33333333-3333-4333-8333-333333333333", status: "approved", revision: 5, state_changed: true });
    }
    return mockSupabaseFetch(calls, "gm")(input, options);
  };
  const server = createRelayServer(config);
  await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
  try {
    const port = server.address().port;
    const listed = await postJson(port, "/v1/story/proposals", { action: "list" });
    assert.equal(listed.status, 200);
    assert.equal(listed.body.proposals.length, 1);
    const approved = await postJson(port, "/v1/story/proposals", {
      action: "approve",
      proposal_id: "33333333-3333-4333-8333-333333333333",
      expected_revision: 4,
      note: "前置條件已確認",
    });
    assert.equal(approved.status, 200);
    assert.equal(approved.body.review.status, "approved");
    const reviewCall = calls.find((call) => call.url.endsWith("/rpc/review_ai_story_proposal"));
    assert.equal(reviewCall.body.p_expected_revision, 4);
    assert.equal(reviewCall.body.p_decision, "approve");
  } finally {
    await new Promise((resolve) => server.close(resolve));
    globalThis.fetch = originalFetch;
  }
});

test("a player cannot list or review GM-only story proposals", async () => {
  const originalFetch = globalThis.fetch;
  const calls = [];
  globalThis.fetch = mockSupabaseFetch(calls, "player");
  const server = createRelayServer(config);
  await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
  try {
    const result = await postJson(server.address().port, "/v1/story/proposals", { action: "list" });
    assert.equal(result.status, 403);
    assert.equal(calls.some((call) => call.url.includes("instance_story_proposals")), false);
    assert.equal(calls.some((call) => call.url.endsWith("/rpc/review_ai_story_proposal")), false);
  } finally {
    await new Promise((resolve) => server.close(resolve));
    globalThis.fetch = originalFetch;
  }
});

test("pre-start script preflight sends private context to the selected model but returns no secrets", async () => {
  const originalFetch = globalThis.fetch;
  const calls = [];
  const supabaseFetch = mockSupabaseFetch(calls);
  globalThis.fetch = async (input, options = {}) => {
    const url = String(input);
    if (url === "https://api.openai.com/v1/chat/completions") {
      const body = JSON.parse(options.body);
      calls.push({ url, headers: options.headers, body });
      const supplied = body.messages.find((message) => message.role === "user")?.content || "";
      assert.match(supplied, /private scenario truth/);
      return response({ choices: [{ message: { content: JSON.stringify({
        ready: true,
        title: "Ash Observatory",
        version_label: "v0.3-dev",
        scene_keys: ["S0", "S1", "S2"],
      }) } }] });
    }
    return supabaseFetch(input, options);
  };
  const server = createRelayServer(config);
  await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
  try {
    const result = await postJson(server.address().port, "/v1/story/preview", {
      provider: {
        protocol: "openai-compatible",
        baseUrl: "https://api.openai.com/v1",
        model: "gpt-test",
      },
    }, { "x-ir-model-api-key": "sk-test-preflight" });
    assert.equal(result.status, 200, JSON.stringify(result.body));
    assert.equal(result.body.script_context_loaded, true);
    assert.equal(result.body.model_preflight, "passed");
    assert.deepEqual(result.body.scenario.scene_keys, ["S0", "S1", "S2"]);
    assert.equal(JSON.stringify(result.body).includes("private scenario truth"), false);
    const modelCall = calls.find((call) => call.url === "https://api.openai.com/v1/chat/completions");
    assert.equal(modelCall.headers.authorization, "Bearer sk-test-preflight");
    const rpcCall = calls.find((call) => call.url.endsWith("/rpc/get_ai_story_preview_context"));
    assert.equal(rpcCall.headers.apikey, "sb_secret_test");
    assert.equal(rpcCall.headers.authorization, undefined);
  } finally {
    await new Promise((resolve) => server.close(resolve));
    globalThis.fetch = originalFetch;
  }
});

test("pre-start script preflight rejects unapproved provider hosts", async () => {
  const originalFetch = globalThis.fetch;
  const calls = [];
  globalThis.fetch = mockSupabaseFetch(calls);
  const server = createRelayServer(config);
  await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
  try {
    const result = await postJson(server.address().port, "/v1/story/preview", {
      provider: {
        protocol: "openai-compatible",
        baseUrl: "https://attacker.example/v1",
        model: "model",
      },
    }, { "x-ir-model-api-key": "sk-test" });
    assert.equal(result.status, 400);
    assert.match(result.body.error, /allowlist/);
  } finally {
    await new Promise((resolve) => server.close(resolve));
    globalThis.fetch = originalFetch;
  }
});

test("NPC movement proposals cannot teleport or move while trapped", async () => {
  const originalFetch = globalThis.fetch;
  const calls = [];
  const fallback = mockSupabaseFetch(calls, "player");
  globalThis.fetch = async (input, options = {}) => {
    const url = String(input);
    if (url.endsWith("/chat/completions")) {
      return response({ choices: [{ message: { content: JSON.stringify({
        narration: "林澈似乎想離開維修走廊。",
        actions: [],
        needs_clarification: false,
        clarification_question: null,
        story_update: {
          npc_updates: {
            lin_che: {
              action: "move",
              action_note: "林澈自行前往中央觀測室。",
              location: "S4",
            },
          },
          rationale: "NPC 自主行動測試",
        },
      }) } }] });
    }
    if (url.includes("/rest/v1/combat_encounters?")) return response([]);
    return fallback(input, options);
  };
  const server = createRelayServer(config);
  await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
  try {
    const result = await postJson(server.address().port, "/v1/chat/completions", {
      instance_id: instanceId,
      message: "讓林澈自己移動到中央觀測室",
    });
    assert.equal(result.status, 502);
    assert.match(result.body.error, /failed validation/);
    assert.equal(calls.some((call) => call.url.endsWith("/rpc/create_ai_story_proposal")), false);
    assert.equal(calls.some((call) => call.url.endsWith("/rpc/append_ai_story_exchange")), false);
  } finally {
    await new Promise((resolve) => server.close(resolve));
    globalThis.fetch = originalFetch;
  }
});
