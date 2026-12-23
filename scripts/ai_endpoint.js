(function (root) {
  'use strict';
  function validateAiEndpoint(provider, raw) {
    const local = ['ollama', 'lmstudio', 'ollama-local', 'lmstudio-local'].includes(provider);
    const cloud = ['openai', 'openai-compatible', 'gemini'].includes(provider);
    if (!local && !cloud) throw new Error('請先選擇 AI 類型。');
    let url;
    try { url = new URL(String(raw || '').trim()); }
    catch { throw new Error('API Base URL 格式不正確。'); }
    if (url.username || url.password || url.search || url.hash)
      throw new Error('API Base URL 不可包含帳密、查詢參數或片段。');
    const loopback = ['localhost', '127.0.0.1', '[::1]', '::1'].includes(url.hostname);
    if (local && (url.protocol !== 'http:' || !loopback))
      throw new Error('本機模型僅允許 HTTP loopback 位址。');
    if (cloud && url.protocol !== 'https:') throw new Error('雲端 API 必須使用 HTTPS。');
    if (provider === 'gemini' && (url.hostname !== 'generativelanguage.googleapis.com' || url.port))
      throw new Error('Gemini Base URL 必須使用 generativelanguage.googleapis.com。');
    return url.origin + url.pathname.replace(/\/+$/, '');
  }
  root.irValidateAiEndpoint = validateAiEndpoint;
  if (typeof module !== 'undefined' && module.exports) module.exports = { validateAiEndpoint };
})(globalThis);
