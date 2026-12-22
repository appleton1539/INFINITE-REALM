import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
import test from 'node:test';
const require = createRequire(import.meta.url);
const { validateAiEndpoint } = require('./ai_endpoint.js');

test('accepts supported cloud and local endpoints', () => {
  assert.equal(validateAiEndpoint('gemini', 'https://generativelanguage.googleapis.com/v1beta/'),
    'https://generativelanguage.googleapis.com/v1beta');
  assert.equal(validateAiEndpoint('ollama-local', 'http://127.0.0.1:11434/v1'),
    'http://127.0.0.1:11434/v1');
  assert.equal(validateAiEndpoint('lmstudio', 'http://[::1]:1234/v1'), 'http://[::1]:1234/v1');
  assert.equal(validateAiEndpoint('openai', 'https://example.org/v1'), 'https://example.org/v1');
});
test('rejects key destinations outside the selected provider', () => {
  for (const [provider, url] of [
    ['gemini', 'https://generativelanguage.googleapis.com.evil.example/v1'],
    ['gemini', 'https://generativelanguage.googleapis.com:8443/v1'],
    ['openai', 'http://example.org/v1'],
    ['ollama', 'http://example.org/v1'],
    ['lmstudio', 'https://localhost/v1'],
    ['openai', 'https://user:password@example.org/v1'],
    ['gemini', 'https://generativelanguage.googleapis.com/v1?key=value'],
    ['unknown', 'https://example.org/v1']
  ]) assert.throws(() => validateAiEndpoint(provider, url));
});
