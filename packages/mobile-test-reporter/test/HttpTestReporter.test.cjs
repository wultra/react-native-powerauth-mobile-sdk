// Copyright 2026 Wultra s.r.o. Licensed under the Apache License, Version 2.0.

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { setImmediate } = require('node:timers/promises');
const { HttpTestReporter } = require('../dist');

async function startReporter(t, onEvents, onComplete = () => Response.json({ ok: true })) {
  const requests = [];
  const errors = [];
  t.mock.method(globalThis, 'fetch', async (url, { body, signal }) => {
    if (url.endsWith('/runs')) return Response.json({ runId: 'demo' });
    if (url.endsWith('/events')) {
      requests.push(JSON.parse(body).events.map(event => event.seq));
      return onEvents(signal);
    }
    assert.ok(url.endsWith('/complete'));
    const { success, error } = JSON.parse(body);
    requests.push(error ? { success, error } : { success });
    return onComplete();
  });
  const reporter = new HttpTestReporter({
    collectorUrl: 'http://localhost:8137',
    runName: 'demo',
    client: { platformOS: 'ios', runtime: 'react-native' },
    batchSize: 2,
    logger: { info() {}, warn() {}, error: message => errors.push(message) },
  });
  await reporter.startRun();
  return { reporter, requests, errors };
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

test('a failed upload fails the run without losing later results', async t => {
  const { reporter, requests, errors } = await startReporter(t, () =>
    requests.length === 1 ? new Response('unavailable', { status: 503 }) : Response.json({ ok: true })
  );
  report(reporter, 'TEST_START');
  report(reporter, 'TEST_SUCCESS');
  await setImmediate();
  report(reporter, 'TEST_START');
  report(reporter, 'TEST_FAIL');
  await setImmediate();
  report(reporter, 'TEST_INFO');
  await assert.rejects(reporter.completeRun(true), /rejected .*503.*unavailable/);
  assert.deepEqual(requests, [[1, 2], [3, 4], [5], { success: false, error: 'Error: Collector rejected /events (503): unavailable' }]);
  assert.equal(errors.length, 1);
  assert.match(errors[0], /503.*unavailable/);
});

test('an upload failure is preserved when completion also fails', async t => {
  const { reporter, errors } = await startReporter(
    t,
    () => new Response('unavailable', { status: 503 }),
    () => new Response('broken', { status: 500 })
  );
  report(reporter, 'TEST_START');
  await assert.rejects(reporter.completeRun(true), /rejected \/events .*503/);
  assert.match(errors[1], /rejected \/complete .*500/);
});

test('a completion failure alone is propagated', async t => {
  const { reporter } = await startReporter(
    t,
    () => Response.json({ ok: true }),
    () => new Response('broken', { status: 500 })
  );
  report(reporter, 'TEST_START');
  await assert.rejects(reporter.completeRun(true), /rejected \/complete .*500/);
});

test('a stalled upload times out instead of blocking completion', async t => {
  t.mock.timers.enable({ apis: ['setTimeout'] });
  const { reporter, requests } = await startReporter(t, signal => new Promise((_, reject) => {
    signal.addEventListener('abort', () => reject(signal.reason));
  }));
  report(reporter, 'TEST_START');
  const completion = assert.rejects(reporter.completeRun(true), /did not respond to \/events/);
  await setImmediate();
  assert.deepEqual(requests, [[1]]);
  t.mock.timers.tick(30_000);
  await completion;
  assert.deepEqual(requests, [[1], { success: false, error: 'Error: Collector did not respond to /events within 30 seconds.' }]);
});
