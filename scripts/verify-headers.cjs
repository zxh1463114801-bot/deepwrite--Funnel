'use strict';
const assert = require('node:assert/strict');
function verifyForwardedHostResponse({ publicProbe, origin, status, error }) {
  const normalized = publicProbe && new URL(origin).hostname.endsWith('.ts.net');
  assert.equal(status, normalized ? 405 : 421);
  assert.equal(error, normalized ? 'SSE is not available' : 'Invalid forwarded host');
  return normalized ? 'Funnel normalizes forwarded host' : 'invalid forwarded host rejected';
}
module.exports = { verifyForwardedHostResponse };
