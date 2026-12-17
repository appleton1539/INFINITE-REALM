import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
import test from 'node:test';

const require = createRequire(import.meta.url);
const { callOpenAiCompatible, normalizeOpenAiEndpoint } = require('./training_ai_api.js');

test('normalizes a Base URL and sends a non-streaming Chat Completions request', async () => {
  let request;
  const answer = await callOpenAiCompatible(
    {
      baseUrl: 'https://host.example/v1',
      model: 'example-model',
      apiKey: 'test-key'
    },
    [{ role: 'user', content: 'hello' }],
    async (url, options) => {
      request = { url, options };
      return {
        ok: true,
        json: async () => ({ choices: [{ message: { content: '  hi there  ' } }] })
      };
    }
  );

  assert.equal(request.url, 'https://host.example/v1/chat/completions');
  assert.equal(request.options.method, 'POST');
  assert.equal(request.options.credentials, 'omit');
  assert.equal(request.options.headers.Authorization, 'Bearer test-key');
  assert.deepEqual(JSON.parse(request.options.body), {
    model: 'example-model',
    messages: [{ role: 'user', content: 'hello' }],
    stream: false
  });
  assert.equal(answer, 'hi there');
});

test('does not append chat/completions to a complete endpoint', () => {
  assert.equal(
    normalizeOpenAiEndpoint('https://host.example/v1/chat/completions'),
    'https://host.example/v1/chat/completions'
  );
});

test('rejects remote HTTP before making a request', async () => {
  let requested = false;
  await assert.rejects(
    callOpenAiCompatible(
      { baseUrl: 'http://host.example/v1', model: 'model', apiKey: 'test-key' },
      [],
      async () => {
        requested = true;
      }
    ),
    /必須使用 HTTPS/
  );
  assert.equal(requested, false);
});

test('allows HTTP for loopback endpoints', () => {
  assert.equal(
    normalizeOpenAiEndpoint('http://localhost:1234/v1'),
    'http://localhost:1234/v1/chat/completions'
  );
});

test('reports HTTP and malformed response errors without exposing the key', async () => {
  const settings = {
    baseUrl: 'https://host.example/v1',
    model: 'example-model',
    apiKey: 'secret-test-key'
  };
  await assert.rejects(
    callOpenAiCompatible(settings, [], async () => ({
      ok: false,
      status: 401,
      json: async () => ({ error: { message: 'secret-test-key rejected' } })
    })),
    (error) => error.message.includes('HTTP 401') && !error.message.includes(settings.apiKey)
  );
  await assert.rejects(
    callOpenAiCompatible(settings, [], async () => ({
      ok: true,
      json: async () => ({ choices: [] })
    })),
    /回應格式無效/
  );
});

test('reports connection, CORS, and timeout failures clearly', async () => {
  const settings = {
    baseUrl: 'https://host.example/v1',
    model: 'example-model',
    apiKey: 'test-key'
  };
  await assert.rejects(
    callOpenAiCompatible(settings, [], async () => {
      throw new TypeError('network failure');
    }),
    /CORS/
  );
  await assert.rejects(
    callOpenAiCompatible(settings, [], async () => {
      throw Object.assign(new Error('aborted'), { name: 'AbortError' });
    }),
    /逾時（90 秒）/
  );
});
