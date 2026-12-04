import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { setTimeout as sleep } from 'node:timers/promises';
import { pathToFileURL } from 'node:url';

import { artifactName, build, deliveryBranch, deliveryWorkflow, loadNativeBinding, repository, version } from './delivery-target.mjs';

export async function deleteVerifiedPickup(receipt, token, request = fetch, nativeBinding = null, wait = sleep) {
  // This receipt is committed only after local decrypt + digest + IPA verification.
  assert.equal(receipt.verified_locally, true);
  const { source } = nativeBinding ?? await loadNativeBinding();
  assert.equal(receipt.source, source);
  assert.equal(receipt.version, version);
  assert.equal(receipt.build, build);
  assert.match(receipt.run, /^[1-9][0-9]*$/);
  assert.match(receipt.head, /^[0-9a-f]{40}$/);
  assert.match(receipt.sha256, /^[0-9a-f]{64}$/);
  assert.match(receipt.artifact_digest, /^sha256:[0-9a-f]{64}$/);
  assert(Number.isSafeInteger(receipt.bytes) && receipt.bytes > 0);
  assert(Number.isSafeInteger(receipt.artifact_id) && receipt.artifact_id > 0);
  assert(token, 'The cleanup requires the workflow Actions token');
  const api = `https://api.github.com/repos/${repository}`;
  const options = (method = 'GET') => ({ method, redirect: 'error', signal: AbortSignal.timeout(30_000),
    headers: { Authorization: `Bearer ${token}`, Accept: 'application/vnd.github+json', 'X-GitHub-Api-Version': '2026-03-10' } });
  const runResponse = await request(`${api}/actions/runs/${receipt.run}`, options());
  assert.equal(runResponse.status, 200, 'Cannot verify packaging run');
  const run = await runResponse.json();
  assert.equal(String(run.id), receipt.run);
  assert.equal(run.repository?.full_name, repository);
  assert.equal(run.head_sha, receipt.head);
  assert.equal(run.head_branch, deliveryBranch);
  assert.equal(run.event, 'push');
  assert.equal(run.path, deliveryWorkflow);
  assert.equal(run.status, 'completed');
  assert.equal(run.conclusion, 'success');
  const artifactURL = `${api}/actions/artifacts/${receipt.artifact_id}`;
  const artifactResponse = await request(artifactURL, options());
  assert.equal(artifactResponse.status, 200, 'Cannot verify exact ciphertext artifact');
  const artifact = await artifactResponse.json();
  assert.equal(artifact.id, receipt.artifact_id);
  assert.equal(artifact.name, artifactName);
  assert.equal(artifact.digest, receipt.artifact_digest);
  assert.equal(String(artifact.workflow_run?.id), receipt.run);
  assert.equal(artifact.workflow_run?.head_sha, receipt.head);
  assert.equal(artifact.workflow_run?.head_branch, deliveryBranch);
  assert.equal(artifact.expired, false);
  const deletion = await request(artifactURL, options('DELETE'));
  assert.equal(deletion.status, 204, 'GitHub did not confirm artifact deletion');
  let absent = await request(artifactURL, options());
  for (const delay of [500, 1500, 3000, 6000, 12000]) {
    if (absent.status !== 200) break;
    await wait(delay);
    absent = await request(artifactURL, options());
  }
  assert.equal(absent.status, 404, 'Artifact still exists after deletion');
  return { artifact_id: receipt.artifact_id, run: receipt.run, deleted: true };
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  try {
    assert.equal(process.argv.length, 3, 'Usage: delete-verified-pickup RECEIPT_JSON');
    const receipt = JSON.parse(await readFile(process.argv[2], 'utf8'));
    console.log(JSON.stringify(await deleteVerifiedPickup(receipt, process.env.GH_TOKEN)));
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
}
