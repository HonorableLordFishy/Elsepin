import assert from 'node:assert/strict';
import { test } from 'node:test';
import { deleteVerifiedPickup } from '../delete-verified-pickup.mjs';

const source = '1'.repeat(40);
const build = process.env.ELSEPIN_DELIVERY_BUILD ?? '108';
const targets = {
  108: ['codex/build108-encrypted-delivery', 'build108-encrypted-delivery.yml'],
  109: ['codex/build109-vpn-private', 'build109-vpn-private.yml'],
  110: ['codex/build110-vpn-private', 'build110-vpn-private.yml'],
  111: ['codex/build111-vpn-private', 'build111-vpn-private.yml'],
};
const [branch, workflow] = targets[build];
const binding = { source, native_run: `${build}000100` };
const receipt = {
  verified_locally: true, source, version: '2.6.1', build,
  run: `${build}000000`, head: 'a'.repeat(40), sha256: 'b'.repeat(64), bytes: 1234,
  artifact_id: 12345, artifact_digest: 'sha256:' + 'c'.repeat(64),
};
const run = { id: Number(receipt.run), repository: { full_name: 'HonorableLordFishy/Elsepin' }, head_sha: receipt.head,
  head_branch: branch, event: 'push', path: `.github/workflows/${workflow}`,
  status: 'completed', conclusion: 'success' };
const artifact = { id: receipt.artifact_id, name: `Elsepin-${build}-encrypted-pickup`, digest: receipt.artifact_digest,
  workflow_run: { id: run.id, head_sha: run.head_sha, head_branch: run.head_branch }, expired: false };

function fixture(overrides = {}) {
  const calls = [];
  const responses = [
    { status: 200, body: overrides.run ?? run }, { status: 200, body: overrides.artifact ?? artifact },
    { status: overrides.deleteStatus ?? 204 }, ...(overrides.visibility ?? [404]).map(status => ({ status })),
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
  assert.deepEqual(await deleteVerifiedPickup(receipt, 'fixture-token', f.request, binding), { artifact_id: receipt.artifact_id, run: receipt.run, deleted: true });
  assert.deepEqual(f.calls.map(c => c.method), ['GET', 'GET', 'DELETE', 'GET']);
  assert(f.calls.slice(1).every(c => c.url.endsWith('/artifacts/12345')));
});

test('missing local verification or a different source rejects before API calls', async () => {
  for (const changed of [{ verified_locally: false }, { source: 'd'.repeat(40) }, { artifact_id: -1 }]) {
    const f = fixture();
    await assert.rejects(deleteVerifiedPickup({ ...receipt, ...changed }, 'fixture-token', f.request, binding));
    assert.equal(f.calls.length, 0);
  }
});

test('wrong run head, branch, repository, workflow or failed build never deletes', async () => {
  for (const changed of [{ head_sha: 'd'.repeat(40) }, { head_branch: 'main' }, { repository: { full_name: 'other/repo' } },
    { path: '.github/workflows/other.yml' }, { conclusion: 'failure' }]) {
    const f = fixture({ run: { ...run, ...changed } });
    await assert.rejects(deleteVerifiedPickup(receipt, 'fixture-token', f.request, binding));
    assert(!f.calls.some(c => c.method === 'DELETE'));
  }
});

test('wrong artifact name, digest, identity or associated run never deletes', async () => {
  for (const changed of [{ name: 'other-app' }, { digest: 'sha256:' + 'd'.repeat(64) }, { id: 99 },
    { workflow_run: { ...artifact.workflow_run, id: 99 } }, { workflow_run: { ...artifact.workflow_run, head_sha: 'd'.repeat(40) } }]) {
    const f = fixture({ artifact: { ...artifact, ...changed } });
    await assert.rejects(deleteVerifiedPickup(receipt, 'fixture-token', f.request, binding));
    assert(!f.calls.some(c => c.method === 'DELETE'));
  }
});

test('delete API failure is not reported as successful cleanup', async () => {
  const f = fixture({ deleteStatus: 403 });
  await assert.rejects(deleteVerifiedPickup(receipt, 'fixture-token', f.request, binding));
  assert.equal(f.calls.length, 3);
});

test('delayed deletion retries only the visibility check', async () => {
  const f = fixture({ visibility: [200, 200, 404] });
  await deleteVerifiedPickup(receipt, 'fixture-token', f.request, binding, async () => {});
  assert.deepEqual(f.calls.map(c => c.method), ['GET', 'GET', 'DELETE', 'GET', 'GET', 'GET']);
});

test('remaining artifact is not reported as deleted', async () => {
  const f = fixture({ visibility: Array(6).fill(200) });
  await assert.rejects(deleteVerifiedPickup(receipt, 'fixture-token', f.request, binding, async () => {}), /still exists/);
  assert.equal(f.calls.length, 9);
});
