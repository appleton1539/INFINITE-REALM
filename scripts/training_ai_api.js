(function (root) {
  'use strict';

  function normalizeOpenAiEndpoint(raw) {
    let url;
    try {
      url = new URL(String(raw || '').trim());
    } catch {
      throw new Error('OpenAI-compatible API 網址格式不正確。');
    }

    const loopbackHosts = ['localhost', '127.0.0.1', '[::1]', '::1'];
    const isLoopback = loopbackHosts.includes(url.hostname.toLowerCase());
    if (
      url.username ||
      url.password ||
      url.search ||
      url.hash ||
      !(url.protocol === 'https:' || (url.protocol === 'http:' && isLoopback))
    ) {
      throw new Error('API 網址必須使用 HTTPS；只有 localhost、127.0.0.1 或 ::1 可使用 HTTP。');
    }

    const path = url.pathname.replace(/\/+$/, '');
    url.pathname = path.endsWith('/chat/completions')
      ? path
      : path + '/chat/completions';
    return url.href;
  }

  async function callOpenAiCompatible(settings, messages, fetchImpl) {
    const model = String(settings?.model || '').trim();
    const apiKey = String(settings?.apiKey || '').trim();
    if (!model) throw new Error('請先填入模型 ID。');
    if (!apiKey) throw new Error('請先輸入 API Key，並重新啟用訓練場 AI。');

    const endpoint = normalizeOpenAiEndpoint(settings?.baseUrl);
    const requestFetch = fetchImpl || root.fetch;
    if (typeof requestFetch !== 'function') throw new Error('目前環境無法發送 API 請求。');

    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 90000);
    try {
      let response;
      try {
        response = await requestFetch(endpoint, {
          method: 'POST',
          credentials: 'omit',
          headers: {
            'Content-Type': 'application/json',
            Authorization: 'Bearer ' + apiKey
          },
          body: JSON.stringify({ model, messages, stream: false }),
          signal: controller.signal
        });
      } catch (error) {
        if (error?.name === 'AbortError') {
          throw new Error('OpenAI-compatible API 連線逾時（90 秒）。');
        }
        if (error instanceof TypeError) {
          throw new Error('無法連線 OpenAI-compatible API。請確認網址、服務狀態及是否允許本網站來源的 CORS 請求。');
        }
        throw error;
      }

      let payload;
      try {
        payload = await response.json();
      } catch (error) {
        if (error?.name === 'AbortError') {
          throw new Error('OpenAI-compatible API 連線逾時（90 秒）。');
        }
        if (!response.ok) {
          throw new Error('OpenAI-compatible API 回應 HTTP ' + response.status + '。');
        }
        throw new Error('OpenAI-compatible API 未回傳有效 JSON。');
      }
      if (!response.ok) {
        throw new Error('OpenAI-compatible API 回應 HTTP ' + response.status + '。');
      }

      const answer = payload?.choices?.[0]?.message?.content;
      if (typeof answer !== 'string' || !answer.trim()) {
        throw new Error('OpenAI-compatible API 回應格式無效，或沒有文字內容。');
      }
      return answer.trim();
    } finally {
      clearTimeout(timeout);
    }
  }

  const api = { normalizeOpenAiEndpoint, callOpenAiCompatible };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  if (root.window) root.window.irTrainingAiApi = api;
})(typeof globalThis !== 'undefined' ? globalThis : this);
