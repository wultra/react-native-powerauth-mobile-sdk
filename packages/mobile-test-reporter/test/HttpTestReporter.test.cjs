// Copyright 2026 Wultra s.r.o. Licensed under the Apache License, Version 2.0.

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { setImmediate } = require('node:timers/promises');
const { HttpTestReporter } = require('../dist');

async function startReporter(t, onEvents) {
  const requests = [];
  t.mock.method(globalThis, 'fetch', async (url, { body }) => {
    if (url.endsWith('/runs')) return Response.json({ runId: 'demo' });
    if (url.endsWith('/events')) {
      requests.push(JSON.parse(body).events.map(event => event.seq));
      return onEvents();
    }
    assert.ok(url.endsWith('/complete'));
    requests.push({ success: JSON.parse(body).success });
    return Response.json({ ok: true });
  });
  const reporter = new HttpTestReporter({
    collectorUrl: 'http://localhost:8137',
    runName: 'demo',
    client: { platformOS: 'ios', runtime: 'react-native' },
    batchSize: 2,
  });
  await reporter.startRun();
  return { reporter, requests };
}

function report(reporter, eventType) {
  reporter.reportEvent({ eventType, timestamp: new Date(), suite: 'demo', testName: 'example' });
}

test('completion waits for the active upload and the remaining partial batch', async t => {
  const first = Promise.withResolvers();
  const last = Promise.withResolvers();
  const { reporter, requests } = await startReporter(t, () => requests.length === 1 ? first.promise : last.promise);
  report(reporter, 'TEST_START');
  report(reporter, 'TEST_INFO');
  report(reporter, 'TEST_SUCCESS');
  const completion = reporter.completeRun(true);
  await setImmediate();
  assert.deepEqual(requests, [[1, 2]]);
  first.resolve(Response.json({ ok: true }));
  await setImmediate();
  assert.deepEqual(requests, [[1, 2], [3]]);
  last.resolve(Response.json({ ok: true }));
  await completion;
  assert.deepEqual(requests, [[1, 2], [3], { success: true }]);
});

test('a failed background upload marks the run failed and preserves the upload error', async t => {
  const { reporter, requests } = await startReporter(t, () => new Response('unavailable', { status: 503 }));
  report(reporter, 'TEST_START');
  report(reporter, 'TEST_SUCCESS');
  await setImmediate();
  await assert.rejects(reporter.completeRun(true), /rejected .*503/);
  assert.deepEqual(requests, [[1, 2], { success: false }]);
});
