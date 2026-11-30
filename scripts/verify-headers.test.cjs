'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const { verifyForwardedHostResponse } = require('./verify-headers.cjs');
test('direct gateway rejects a forged forwarded host', () => {
  assert.equal(verifyForwardedHostResponse({ publicProbe: false, origin: 'http://127.0.0.1:18747', status: 421, error: 'Invalid forwarded host' }), 'invalid forwarded host rejected');
  assert.throws(() => verifyForwardedHostResponse({ publicProbe: false, origin: 'http://127.0.0.1:18747', status: 405, error: 'SSE is not available' }));
});
test('Funnel normalizes forwarded host but an unrelated 405 is not proof', () => {
  assert.equal(verifyForwardedHostResponse({ publicProbe: true, origin: 'https://node.example-tailnet.ts.net', status: 405, error: 'SSE is not available' }), 'Funnel normalizes forwarded host');
  assert.throws(() => verifyForwardedHostResponse({ publicProbe: true, origin: 'https://node.example-tailnet.ts.net', status: 405, error: 'Method not allowed' }));
  assert.throws(() => verifyForwardedHostResponse({ publicProbe: true, origin: 'https://node.example-tailnet.ts.net', status: 200, error: 'SSE is not available' }));
});
