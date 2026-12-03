import assert from 'node:assert/strict';
import { test } from 'node:test';
import { deleteVerifiedPickup } from '../delete-verified-pickup.mjs';

const receipt = {
  verified_locally: true, source: 'b26d359959ce7f2adda74527772d6568a53241ad', version: '2.6.1', build: '107',
  run: '107000000', head: 'a'.repeat(40), sha256: 'b'.repeat(64), bytes: 1234,
  artifact_id: 12345, artifact_digest: 'sha256:' + 'c'.repeat(64),
};
const run = { id: Number(receipt.run), repository: { full_name: 'HonorableLordFishy/Elsepin' }, head_sha: receipt.head,
  head_branch: 'codex/build107-encrypted-delivery', event: 'push', path: '.github/workflows/build107-encrypted-delivery.yml',
  status: 'completed', conclusion: 'success' };
const artifact = { id: receipt.artifact_id, name: 'Elsepin-107-encrypted-pickup', digest: receipt.artifact_digest,
  workflow_run: { id: run.id, head_sha: run.head_sha, head_branch: run.head_branch }, expired: false };

function fixture(overrides = {}) {
  const calls = [];
  const responses = [
    { status: 200, body: overrides.run ?? run }, { status: 200, body: overrides.artifact ?? artifact },
    { status: overrides.deleteStatus ?? 204 }, { status: overrides.finalStatus ?? 404 },
  ];
  return { calls, request: async (url, options) => {
    calls.push({ url, method: options.method });
    assert.match(url, /^https:\/\/api\.github\.com\/repos\/HonorableLordFishy\/Elsepin\/actions\//);
    assert.equal(options.redirect, 'error');
    const response = responses.shift();
    assert(response, 'Unexpected extra API request');
    return { status: response.status, json: async () => response.body };
  } };
}

test('deletes only the verified matching artifact and confirms absence', async () => {
  const f = fixture();
  assert.deepEqual(await deleteVerifiedPickup(receipt, 'fixture-token', f.request), { artifact_id: receipt.artifact_id, run: receipt.run, deleted: true });
  assert.deepEqual(f.calls.map(c => c.method), ['GET', 'GET', 'DELETE', 'GET']);
  assert(f.calls.slice(1).every(c => c.url.endsWith('/artifacts/12345')));
});

test('missing local verification or a different source rejects before API calls', async () => {
  for (const changed of [{ verified_locally: false }, { source: 'd'.repeat(40) }, { artifact_id: -1 }]) {
    const f = fixture();
    await assert.rejects(deleteVerifiedPickup({ ...receipt, ...changed }, 'fixture-token', f.request));
    assert.equal(f.calls.length, 0);
  }
});

test('wrong run head, branch, repository, workflow or failed build never deletes', async () => {
  for (const changed of [{ head_sha: 'd'.repeat(40) }, { head_branch: 'main' }, { repository: { full_name: 'other/repo' } },
    { path: '.github/workflows/other.yml' }, { conclusion: 'failure' }]) {
    const f = fixture({ run: { ...run, ...changed } });
    await assert.rejects(deleteVerifiedPickup(receipt, 'fixture-token', f.request));
    assert(!f.calls.some(c => c.method === 'DELETE'));
  }
});

test('wrong artifact name, digest, identity or associated run never deletes', async () => {
  for (const changed of [{ name: 'other-app' }, { digest: 'sha256:' + 'd'.repeat(64) }, { id: 99 },
    { workflow_run: { ...artifact.workflow_run, id: 99 } }, { workflow_run: { ...artifact.workflow_run, head_sha: 'd'.repeat(40) } }]) {
    const f = fixture({ artifact: { ...artifact, ...changed } });
    await assert.rejects(deleteVerifiedPickup(receipt, 'fixture-token', f.request));
    assert(!f.calls.some(c => c.method === 'DELETE'));
  }
});

test('delete API failure is not reported as successful cleanup', async () => {
  const f = fixture({ deleteStatus: 403 });
  await assert.rejects(deleteVerifiedPickup(receipt, 'fixture-token', f.request));
  assert.equal(f.calls.length, 3);
});

test('remaining artifact is not reported as deleted', async () => {
  const f = fixture({ finalStatus: 200 });
  await assert.rejects(deleteVerifiedPickup(receipt, 'fixture-token', f.request));
  assert.equal(f.calls.length, 4);
});
