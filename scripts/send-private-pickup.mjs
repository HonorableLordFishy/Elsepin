import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { constants, createHash, publicEncrypt } from 'node:crypto';
import { readFile } from 'node:fs/promises';

const [client, packagePath, transferName, recipientPath, source] = process.argv.slice(2);
const { GH_TOKEN, GITHUB_SHA, GITHUB_RUN_ID, ...clientEnvironment } = process.env;
assert(GH_TOKEN, 'The pickup check requires the workflow token');
assert.match(GITHUB_SHA, /^[0-9a-f]{40}$/);
assert.match(GITHUB_RUN_ID, /^[0-9]+$/);
assert.match(source, /^[0-9a-f]{40}$/);
assert.match(transferName, /^(Elsepin-2\.6\.1-build-107\.ipa|Elsepin-relay-probe\.txt)$/);
const isIPA = transferName.endsWith('.ipa');
const transferDeadline = (isIPA ? 21 : 4) * 60_000;

const [recipient, bytes] = await Promise.all([readFile(recipientPath), readFile(packagePath)]);
const digest = createHash('sha256').update(bytes).digest('hex');
const sender = spawn(client, [
  'send', '--no-color', '--no-qr', '--code-length', '8', '--force-relay',
  '--rendezvous-server', 'wss://mailbox.mw.leastauthority.com/v1',
  '--relay-server', 'tcp://relay.mw.leastauthority.com:4001',
  '--rename', transferName, packagePath,
], { env: clientEnvironment, stdio: ['ignore', 'pipe', 'pipe'] });

try {
  const code = await new Promise((resolve, reject) => {
    let pending = '';
    const setupTimer = setTimeout(() => reject(new Error('Relay did not allocate a pickup in 90 seconds')), 90_000);
    const onData = (chunk) => {
      pending = (pending + chunk.toString()).slice(-4096);
      const match = pending.match(/\b[0-9]+(?:-[a-z]+){8}\b/i);
      if (match) {
        clearTimeout(setupTimer);
        sender.stdout.off('data', onData);
        sender.stderr.off('data', onData);
        sender.stdout.resume();
        sender.stderr.resume();
        resolve(match[0]);
      }
    };
    sender.stdout.on('data', onData);
    sender.stderr.on('data', onData);
    sender.once('error', () => {
      clearTimeout(setupTimer);
      reject(new Error('Relay sender could not start'));
    });
    sender.once('exit', (status) => {
      clearTimeout(setupTimer);
      const categories = [
        [/tls.{0,30}(not compiled|not enabled|unsupported)/i, 'tls_unavailable'],
        [/certificate|unknown issuer/i, 'tls_certificate'],
        [/unexpected argument|invalid value/i, 'arguments'],
        [/rendezvous|websocket|connection|socket/i, 'rendezvous_connection'],
      ];
      const category = categories.find(([pattern]) => pattern.test(pending))?.[1] ?? 'unclassified';
      reject(new Error(`Relay sender exited before pickup (${category}; status ${status ?? 'signal'})`));
    });
  });

  const receipt = Buffer.from(JSON.stringify({
    code, digest, bytes: bytes.length, source, run: GITHUB_RUN_ID, head: GITHUB_SHA, file: transferName,
    version: isIPA ? '2.6.1' : 'probe', build: isIPA ? '107' : 'probe',
  }));
  const sealed = publicEncrypt({
    key: recipient, padding: constants.RSA_PKCS1_OAEP_PADDING, oaepHash: 'sha256',
  }, receipt).toString('base64');
  const response = await fetch('https://api.github.com/repos/HonorableLordFishy/Elsepin/check-runs', {
    method: 'POST',
    signal: AbortSignal.timeout(30_000),
    headers: { Authorization: `Bearer ${GH_TOKEN}`, Accept: 'application/vnd.github+json', 'Content-Type': 'application/json' },
    body: JSON.stringify({
      name: 'Private device pickup', head_sha: GITHUB_SHA, status: 'completed', conclusion: 'neutral',
      external_id: GITHUB_RUN_ID,
      details_url: `https://github.com/HonorableLordFishy/Elsepin/actions/runs/${GITHUB_RUN_ID}`,
      output: { title: 'Encrypted pickup receipt', summary: sealed },
    }),
  });
  assert.equal(response.status, 201, 'GitHub did not accept the encrypted pickup receipt');
  console.log(`Private pickup ready. Bytes: ${bytes.length}. SHA-256: ${digest}`);

  await new Promise((resolve, reject) => {
    const transferTimer = setTimeout(() => reject(new Error('The private pickup expired')), transferDeadline);
    const done = (status) => {
      clearTimeout(transferTimer);
      if (status === 0) resolve();
      else reject(new Error('Private relay transfer did not complete'));
    };
    if (sender.exitCode !== null || sender.signalCode !== null) done(sender.exitCode);
    else sender.once('exit', done);
  });
  console.log('Private transfer finished.');
} finally {
  if (sender.exitCode === null && sender.signalCode === null) sender.kill();
}
