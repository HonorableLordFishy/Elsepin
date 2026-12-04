import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import {
  constants, createCipheriv, createDecipheriv, createHash, generateKeyPairSync,
  privateDecrypt, publicEncrypt, randomBytes, randomUUID,
} from 'node:crypto';
import { open as openFile, readFile, realpath, rm, writeFile } from 'node:fs/promises';
import { basename, dirname, isAbsolute, join, relative, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { build, loadNativeBinding, version } from './delivery-target.mjs';

const format = 'elsepin-encrypted-ipa-2';

const rsaOptions = { padding: constants.RSA_PKCS1_OAEP_PADDING, oaepHash: 'sha256' };
const verifier = fileURLToPath(new URL('./verify-delivery-ipa.py', import.meta.url));

function verify(ipa) {
  const python = process.env.ELSEPIN_PYTHON || 'python3';
  const result = spawnSync(python, [verifier, ipa, version, build], { encoding: 'utf8' });
  if (result.error) throw result.error;
  if (result.status !== 0) throw new Error(result.stderr.trim() || 'IPA verification failed');
  return JSON.parse(result.stdout);
}

function verifyRun(run, head) {
  assert.match(run, /^[1-9][0-9]*$/);
  assert.match(head, /^[0-9a-f]{40}$/);
}

async function seal(ipa, publicKeyPath, output, run, head) {
  verifyRun(run, head);
  const { source } = await loadNativeBinding();
  const { bytes, sha256 } = verify(ipa);
  const plaintext = await readFile(ipa);
  assert.equal(plaintext.length, bytes);
  assert.equal(createHash('sha256').update(plaintext).digest('hex'), sha256);
  const publicKey = await readFile(publicKeyPath);
  const key = randomBytes(32);
  const iv = randomBytes(12);
  const wrappedKey = publicEncrypt({ ...rsaOptions, key: publicKey }, key);
  const header = Buffer.from(JSON.stringify({
    format, source, version, build, bytes, sha256, run, head,
    iv: iv.toString('base64'), wrappedKey: wrappedKey.toString('base64'),
  }));
  const cipher = createCipheriv('aes-256-gcm', key, iv);
  cipher.setAAD(header);
  const ciphertext = Buffer.concat([cipher.update(plaintext), cipher.final()]);
  await writeFile(output, Buffer.concat([header, Buffer.from('\n'), cipher.getAuthTag(), ciphertext]), { flag: 'wx' });
  console.log(JSON.stringify({ source, version, build, bytes, sha256, run, head }));
}

async function open(envelope, privateKeyPath, output, expectedBytes, expectedSha256, run, head) {
  verifyRun(run, head);
  const { source } = await loadNativeBinding();
  // The trusted digest and size must be read from the exact successful packaging job.
  assert.match(expectedSha256, /^[0-9a-f]{64}$/);
  assert(Number.isSafeInteger(expectedBytes) && expectedBytes > 0);
  const requested = resolve(output);
  const destination = join(await realpath(dirname(requested)), basename(requested));
  const insideWorkspace = relative(await realpath(process.cwd()), destination);
  assert(insideWorkspace && !isAbsolute(insideWorkspace) && !insideWorkspace.split(/[\\/]/).includes('..'),
    'The candidate destination must be inside the current workspace directory');
  const encoded = await readFile(envelope);
  const headerEnd = encoded.indexOf(10);
  assert(headerEnd > 0 && headerEnd <= 4096 && encoded.length === headerEnd + 17 + expectedBytes,
    'Invalid encrypted IPA size');
  const header = encoded.subarray(0, headerEnd);
  const metadata = JSON.parse(header.toString('utf8'));
  const expected = { format, source, version, build, bytes: expectedBytes, sha256: expectedSha256, run, head };
  for (const [name, value] of Object.entries(expected)) assert.equal(metadata[name], value, `Unexpected ${name}`);
  const iv = Buffer.from(metadata.iv, 'base64');
  assert.equal(iv.length, 12);
  const privateKey = await readFile(privateKeyPath);
  const wrappedKey = Buffer.from(metadata.wrappedKey, 'base64');
  const key = privateDecrypt({ ...rsaOptions, key: privateKey }, wrappedKey);
  assert.equal(key.length, 32);
  const decipher = createDecipheriv('aes-256-gcm', key, iv);
  decipher.setAAD(header);
  decipher.setAuthTag(encoded.subarray(headerEnd + 1, headerEnd + 17));
  const plaintext = Buffer.concat([decipher.update(encoded.subarray(headerEnd + 17)), decipher.final()]);
  assert.equal(createHash('sha256').update(plaintext).digest('hex'), expectedSha256);

  const temporary = join(dirname(destination), `.elsepin-${randomUUID()}.ipa`);
  try {
    await writeFile(temporary, plaintext, { flag: 'wx', mode: 0o600 });
    assert.deepEqual(verify(temporary), { bytes: expectedBytes, sha256: expectedSha256 });
    // Install exclusively after checks, so a pre-existing candidate is preserved.
    const candidate = await openFile(destination, 'wx', 0o600);
    try {
      try {
        await candidate.writeFile(plaintext);
        await candidate.sync();
      } finally {
        await candidate.close();
      }
      assert.deepEqual(verify(destination), { bytes: expectedBytes, sha256: expectedSha256 });
    } catch (error) {
      await rm(destination, { force: true });
      throw error;
    }
  } finally {
    await rm(temporary, { force: true });
  }
  console.log(JSON.stringify({ source, version, build, bytes: expectedBytes, sha256: expectedSha256, run, head }));
}

async function keygen(publicKeyPath, privateKeyPath) {
  const { publicKey, privateKey } = generateKeyPairSync('rsa', {
    modulusLength: 4096,
    publicKeyEncoding: { type: 'spki', format: 'pem' },
    privateKeyEncoding: { type: 'pkcs8', format: 'pem' },
  });
  await writeFile(privateKeyPath, privateKey, { flag: 'wx', mode: 0o600 });
  await writeFile(publicKeyPath, publicKey, { flag: 'wx' });
}

const [command, ...args] = process.argv.slice(2);
try {
  if (command === 'seal' && args.length === 5) await seal(...args);
  else if (command === 'open' && args.length === 7) await open(...args.slice(0, 3), Number(args[3]), ...args.slice(4));
  else if (command === 'keygen' && args.length === 2) await keygen(...args);
  else throw new Error('Usage: keygen PUBLIC_PEM PRIVATE_PEM | seal IPA PUBLIC_PEM ENVELOPE RUN HEAD | open ENVELOPE PRIVATE_PEM IPA BYTES SHA256 RUN HEAD');
} catch (error) {
  console.error(error.message);
  process.exitCode = 1;
}
