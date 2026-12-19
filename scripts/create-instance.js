import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const supabaseUrl = 'https://rblbxkupztphkehhzojr.supabase.co';
const supabasePublishableKey = 'sb_publishable_95Ag0ojWMcrNltvb4EQKdw_sSVimPNO';
const db = createClient(supabaseUrl, supabasePublishableKey);

const authStatus = document.getElementById('authStatus');
const loginLinkRow = document.getElementById('loginLinkRow');
const createButton = document.getElementById('createInstanceBtn');
const scenarioSelect = document.getElementById('scenarioSelect');
const scenarioPreview = document.getElementById('scenarioPreview');
const scenarioLoadStatus = document.getElementById('scenarioLoadStatus');
const createStatus = document.getElementById('createInstanceStatus');
const form = document.getElementById('createInstanceForm');
let currentUser = null;
const publishedScripts = new Map();

function setAuthState(user) {
  currentUser = user ?? null;
  createButton.disabled = !currentUser;
  authStatus.dataset.state = currentUser ? 'ready' : 'error';
  authStatus.textContent = currentUser
    ? `已登入：${currentUser.email || '帳號已確認'}。可以建立副本。`
    : '尚未登入；請先登入後再建立副本。';
  loginLinkRow.hidden = Boolean(currentUser);
}

async function loadAuthState() {
  try {
    const { data, error } = await db.auth.getSession();
    if (error) throw error;
    setAuthState(data?.session?.user);
  } catch (error) {
    authStatus.dataset.state = 'error';
    authStatus.textContent = `讀取登入狀態失敗：${error.message || String(error)}`;
    createButton.disabled = true;
  }
}

async function loadPublishedScripts() {
  try {
    const { data, error } = await db
      .from('published_knowledge')
      .select('entry_id,title,summary,structured_data')
      .eq('category', 'scripts')
      .order('published_at', { ascending: false })
      .limit(200);

    if (error) throw error;

    for (const script of data || []) {
      publishedScripts.set(script.entry_id, script);
      const option = document.createElement('option');
      option.value = script.entry_id;
      option.textContent = script.title;
      scenarioSelect.append(option);
    }
    scenarioLoadStatus.textContent = publishedScripts.size
      ? `已載入 ${publishedScripts.size} 個已發布劇本。`
      : '目前沒有已發布劇本，可選擇測試流程範本。';
  } catch (error) {
    scenarioLoadStatus.textContent = `劇本載入失敗：${error.message || String(error)}`;
  }
}

function updateScenarioPreview() {
  const selection = scenarioSelect.value;
  if (selection === '__testing__') {
    scenarioPreview.textContent = '流程測試範本：可用來驗證建立副本與公開招募流程；不會連結資料庫劇本，不代表可直接開始劇情。';
    return;
  }
  const script = publishedScripts.get(selection);
  scenarioPreview.textContent = script
    ? `${script.title}｜${script.summary || '此劇本尚未提供簡介。'}`
    : '請選擇已發布劇本或測試流程範本。';
}

scenarioSelect.addEventListener('change', updateScenarioPreview);

async function createInstance(event) {
  event.preventDefault();
  if (!currentUser) {
    createStatus.dataset.state = 'error';
    createStatus.textContent = '請先登入後再建立副本。';
    return;
  }

  const user = currentUser;
  const title = document.getElementById('newInstanceTitle').value.trim();
  const description = document.getElementById('newInstanceDescription').value.trim();
  const maxPlayers = Number(document.getElementById('newInstanceMaxPlayers').value);
  const selection = scenarioSelect.value;

  if (title.length < 2 || title.length > 80) {
    createStatus.dataset.state = 'error';
    createStatus.textContent = '副本名稱須為 2 至 80 個字元。';
    return;
  }
  if (!Number.isInteger(maxPlayers) || maxPlayers < 1 || maxPlayers > 10) {
    createStatus.dataset.state = 'error';
    createStatus.textContent = '玩家名額必須是 1 至 10 的整數。';
    return;
  }
  if (!selection) {
    createStatus.dataset.state = 'error';
    createStatus.textContent = '請先選擇劇本。';
    return;
  }
  if (selection && selection !== '__testing__' && !publishedScripts.has(selection)) {
    createStatus.dataset.state = 'error';
    createStatus.textContent = '所選劇本不是已載入的已發布劇本，請重新選擇。';
    return;
  }

  createButton.disabled = true;
  createStatus.dataset.state = 'pending';
  createStatus.textContent = '正在建立副本…';

  try {
    const instance = {
      title,
      description,
      created_by: user.id,
      gm_id: user.id,
      status: 'draft',
      visibility: 'public',
      max_players: maxPlayers
    };
    if (selection && selection !== '__testing__') {
      instance.scenario_entry_id = selection;
    }

    const { data, error } = await db
      .from('instances')
      .insert(instance)
      .select('id')
      .single();
    if (error) throw error;

    const { error: publishError } = await db
      .from('instances')
      .update({ status: 'recruiting' })
      .eq('id', data.id)
      .eq('created_by', user.id)
      .select('id')
      .single();
    if (publishError) {
      throw new Error(`副本已建立為草稿，但開放招募失敗：${publishError.message}`);
    }

    createStatus.dataset.state = 'success';
    createStatus.textContent = '副本建立成功，已開放公開招募。可返回副本大廳查看。';
  } catch (error) {
    createStatus.dataset.state = 'error';
    createStatus.textContent = `建立失敗：${error.message || String(error)}`;
    createButton.disabled = !currentUser;
  }
}

form.addEventListener('submit', createInstance);

db.auth.onAuthStateChange((_event, session) => setAuthState(session?.user));

await Promise.all([loadAuthState(), loadPublishedScripts()]);
