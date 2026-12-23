import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const supabaseUrl = "https://rblbxkupztphkehhzojr.supabase.co";
const supabasePublishableKey = "sb_publishable_95Ag0ojWMcrNltvb4EQKdw_sSVimPNO";
const db = createClient(supabaseUrl, supabasePublishableKey);

const authStatus = document.getElementById("authStatus");
const loginLinkRow = document.getElementById("loginLinkRow");
const createButton = document.getElementById("createInstanceBtn");
const scenarioSelect = document.getElementById("scenarioSelect");
const flowScenarioSelect = document.getElementById("flowScenarioSelect");
const flowScenarioField = document.getElementById("flowScenarioField");
const scenarioPreview = document.getElementById("scenarioPreview");
const scenarioLoadStatus = document.getElementById("scenarioLoadStatus");
const createStatus = document.getElementById("createInstanceStatus");
const form = document.getElementById("createInstanceForm");
let currentUser = null;
let currentRole = "player";
const publishedScripts = new Map();
let publishedScriptsLoaded = false;
let publishedScriptsLoadPromise = null;
let lastAutoDescription = "";

async function setAuthState(user) {
  currentUser = user ?? null;
  createButton.disabled = !currentUser;
  authStatus.dataset.state = currentUser ? "ready" : "error";
  loginLinkRow.hidden = Boolean(currentUser);
  if (!currentUser) {
    authStatus.textContent = "尚未登入；請先登入後再建立副本。";
    scenarioLoadStatus.textContent = "登入後載入已發布劇本。";
    return;
  }

  let profileName = "";
  let profileReadError = "";
  try {
    const { data, error } = await db
      .from("profiles")
      .select("display_name,role")
      .eq("id", currentUser.id)
      .maybeSingle();
    if (error) throw error;
    profileName = data?.display_name || "";
    currentRole = data?.role || "player";
    const modeField = document.getElementById("instanceModeField");
    if (modeField) modeField.hidden = !["admin", "super_admin"].includes(currentRole);
  } catch (error) {
    profileReadError = error.message || String(error);
  }
  const displayName = profileName || currentUser.user_metadata?.display_name ||
    currentUser.user_metadata?.name || currentUser.email;
  authStatus.dataset.state = profileReadError ? "warning" : "ready";
  authStatus.textContent =
    `已登入：${displayName || "帳號已確認"}。可以建立副本。` +
    (profileReadError ? `（暱稱讀取失敗：${profileReadError}）` : "");
  await loadPublishedScripts();
}

async function loadAuthState() {
  try {
    const { data, error } = await db.auth.getSession();
    if (error) throw error;
    await setAuthState(data?.session?.user);
  } catch (error) {
    authStatus.dataset.state = "error";
    authStatus.textContent = `讀取登入狀態失敗：${
      error.message || String(error)
    }`;
    createButton.disabled = true;
  }
}

async function loadPublishedScripts() {
  if (!currentUser || publishedScriptsLoaded) return;
  if (!publishedScriptsLoadPromise) {
    publishedScriptsLoadPromise = (async () => {
      try {
        const { data, error } = await db
          .from("published_knowledge")
          .select("entry_id,title,summary,structured_data")
          .eq("category", "scripts")
          .order("published_at", { ascending: false })
          .limit(200);

        if (error) throw error;

        for (const script of data || []) {
          publishedScripts.set(script.entry_id, script);
          const option = document.createElement("option");
          option.value = script.entry_id;
          option.textContent = script.title;
          scenarioSelect.append(option);
          const flowOption = document.createElement("option");
          flowOption.value = script.entry_id;
          flowOption.textContent = script.title;
          flowScenarioSelect.append(flowOption);
        }
        publishedScriptsLoaded = true;
        scenarioLoadStatus.textContent = publishedScripts.size
          ? `已載入 ${publishedScripts.size} 個已發布劇本。`
          : "目前沒有已發布劇本，可選擇測試流程範本。";
      } catch (error) {
        scenarioLoadStatus.textContent = `劇本載入失敗：${
          error.message || String(error)
        }`;
      } finally {
        publishedScriptsLoadPromise = null;
      }
    })();
  }
  await publishedScriptsLoadPromise;
}

function updateScenarioPreview() {
  const selection = scenarioSelect.value;
  const flow = selection === "__testing__";
  flowScenarioField.hidden = !flow;
  flowScenarioSelect.required = flow;
  const script = publishedScripts.get(selection);
  if (script) {
    const summary = String(
      script.structured_data?.intro || script.summary || "",
    );
    scenarioPreview.textContent = `${script.title}｜${
      summary || "此劇本尚未提供簡介。"
    }`;
    const descriptionInput = document.getElementById("newInstanceDescription");
    if (
      !descriptionInput.value.trim() ||
      descriptionInput.value === lastAutoDescription
    ) {
      descriptionInput.value = summary;
    }
    lastAutoDescription = summary;
    return;
  }
  if (selection === "__testing__") {
    const descriptionInput = document.getElementById("newInstanceDescription");
    lastAutoDescription = "測試流程範本，啟動時使用所選劇本。";
    descriptionInput.value = lastAutoDescription;
    scenarioPreview.textContent =
      "流程測試範本會驗證建立、招募與 Runtime 啟動。請選擇已發布劇本。";
    return;
  }
  scenarioPreview.textContent = "請選擇已發布劇本或測試流程範本。";
}

scenarioSelect.addEventListener("change", updateScenarioPreview);
const aiProviderSelect = document.getElementById("createAiProvider");
function updateCreateAiGuide() {
  const provider = aiProviderSelect?.value || "ollama-local";
  const ollama = document.getElementById("createOllamaGuide");
  const lmstudio = document.getElementById("createLmstudioGuide");
  const gemini = document.getElementById("createGeminiGuide");
  const guide = document.getElementById("createAiGuide");
  if (ollama) ollama.hidden = provider !== "ollama-local";
  if (lmstudio) lmstudio.hidden = provider !== "lmstudio-local";
  if (gemini) gemini.hidden = provider !== "gemini";
  if (guide) guide.hidden = provider === "openai-compatible";
}
aiProviderSelect?.addEventListener("change", updateCreateAiGuide);
updateCreateAiGuide();

async function createInstance(event) {
  event.preventDefault();
  if (!currentUser) {
    createStatus.dataset.state = "error";
    createStatus.textContent = "請先登入後再建立副本。";
    return;
  }

  const user = currentUser;
  const title = document.getElementById("newInstanceTitle").value.trim();
  const description = document.getElementById("newInstanceDescription").value
    .trim();
  const gmNotes = document.getElementById("newInstanceGmNotes").value.trim();
  const maxPlayers = Number(
    document.getElementById("newInstanceMaxPlayers").value,
  );
  const duration = Number(
    document.getElementById("newInstanceDuration").value,
  );
  const selection = scenarioSelect.value;
  const instanceMode = document.getElementById("newInstanceMode")?.value || "standard";

  if (title.length < 2 || title.length > 80) {
    createStatus.dataset.state = "error";
    createStatus.textContent = "副本名稱須為 2 至 80 個字元。";
    return;
  }
  if (!Number.isInteger(maxPlayers) || maxPlayers < 1 || maxPlayers > 10) {
    createStatus.dataset.state = "error";
    createStatus.textContent = "玩家名額必須是 1 至 10 的整數。";
    return;
  }
  if (!Number.isInteger(duration) || duration < 1 || duration > 336) {
    createStatus.dataset.state = "error";
    createStatus.textContent = "副本時長必須是 1 至 336 小時的整數。";
    return;
  }
  if (!selection) {
    createStatus.dataset.state = "error";
    createStatus.textContent = "請先選擇劇本。";
    return;
  }
  if (instanceMode === "developer_test" && !["admin", "super_admin"].includes(currentRole)) {
    createStatus.dataset.state = "error";
    createStatus.textContent = "只有管理員可以建立開發者測試副本。";
    return;
  }
  if (instanceMode === "developer_test" && (selection === "__testing__" || !selection)) {
    createStatus.dataset.state = "error";
    createStatus.textContent = "開發者測試副本必須選擇已發布劇本。";
    return;
  }

  if (
    selection && selection !== "__testing__" && !publishedScripts.has(selection)
  ) {
    createStatus.dataset.state = "error";
    createStatus.textContent = "所選劇本不是已載入的已發布劇本，請重新選擇。";
    return;
  }

  if (selection === "__testing__" && !publishedScripts.has(flowScenarioSelect.value)) {
    createStatus.dataset.state = "error";
    createStatus.textContent = "流程測試需要選擇已發布劇本。";
    return;
  }

  createButton.disabled = true;
  createStatus.dataset.state = "pending";
  createStatus.textContent = "正在建立副本…";

  let instanceCreated = false;
  try {
    if (instanceMode === "developer_test") {
      const { data: testCreated, error: testError } = await db.rpc("create_developer_test_instance", {
        p_title: title,
        p_description: description,
        p_scenario_entry_id: selection,
        p_duration_hours: duration
      });
      if (testError) throw testError;
      if (!testCreated?.instance_id) throw new Error("資料庫未回傳測試副本 ID。");
      createStatus.dataset.state = "success";
      createStatus.textContent = "開發者測試副本已建立並授權目前帳號。正在前往副本大廳…";
      createButton.disabled = true;
      window.setTimeout(() => window.location.assign("./play.html?instance=" + encodeURIComponent(testCreated.instance_id) + "&title=" + encodeURIComponent(title)), 500);
      return;
    }

    const instance = {
      title,
      description,
      created_by: user.id,
      gm_id: user.id,
      status: "draft",
      visibility: "public",
      max_players: maxPlayers,
      duration_hours: duration,
      is_flow_test: selection === "__testing__",
    };
    instance.scenario_entry_id = selection === "__testing__" ? flowScenarioSelect.value : selection;

    const { data, error } = await db
      .from("instances")
      .insert(instance)
      .select("id")
      .single();
    if (error) {
      if (
        error.code === "42501" ||
        /row-level security policy/i.test(error.message || "")
      ) {
        throw new Error(
          "資料庫拒絕建立副本。請先在 Supabase 套用 migration 20261219173500_add_private_instance_gm_notes.sql，再重試。",
        );
      }
      throw error;
    }
    instanceCreated = true;

    if (gmNotes) {
      const { error: notesError } = await db.from("instance_gm_notes").insert({
        instance_id: data.id,
        gm_id: user.id,
        notes: gmNotes,
      });
      if (notesError) {
        throw new Error(
          `副本已建立為草稿，但 GM 備註儲存失敗。請確認已套用副本 GM 備註權限 migration。資料庫訊息：${notesError.message}`,
        );
      }
    }

    const { error: publishError } = await db
      .from("instances")
      .update({ status: "recruiting" })
      .eq("id", data.id)
      .eq("created_by", user.id)
      .select("id")
      .single();
    if (publishError) {
      throw new Error(
        `副本已建立為草稿，但開放招募失敗：${publishError.message}`,
      );
    }

    createStatus.dataset.state = "success";
    createStatus.textContent =
      "副本建立成功，已開放公開招募。正在返回副本大廳…";
    createButton.disabled = true;
    window.setTimeout(() => {
      window.location.assign("./index.html#instances");
    }, 700);
  } catch (error) {
    createStatus.dataset.state = "error";
    createStatus.textContent = `建立失敗：${error.message || String(error)}`;
    createButton.disabled = instanceCreated || !currentUser;
  }
}

form.addEventListener("submit", createInstance);

db.auth.onAuthStateChange((_event, session) => {
  void setAuthState(session?.user).catch((error) => {
    authStatus.dataset.state = "error";
    authStatus.textContent = `讀取帳號資料失敗：${
      error.message || String(error)
    }`;
    createButton.disabled = true;
  });
});

await loadAuthState();
