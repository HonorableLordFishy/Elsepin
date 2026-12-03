import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { constants, createCipheriv, createHash, publicEncrypt, randomBytes } from 'node:crypto';
import { mkdtemp, readFile, rm, writeFile } from 'node:fs/promises';
import { dirname, join } from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

const script = fileURLToPath(new URL('../encrypted-ipa-delivery.mjs', import.meta.url));
const runID = '107000000';
const head = 'a'.repeat(40);
const source = 'a90f248c6043846979ba6a338c5236d847643468';
const hash = (bytes) => createHash('sha256').update(bytes).digest('hex');

function run(command, args, expectedStatus = 0) {
  const result = spawnSync(command, args, { encoding: 'utf8' });
  if (result.error) throw result.error;
  assert.equal(result.status, expectedStatus, result.stderr);
  return result;
}

test('encrypted IPA acceptance and rejection boundaries', async (t) => {
  const directory = await mkdtemp(join(process.cwd(), 'delivery-test-'));
  try {
    const ipa = join(directory, 'original.ipa');
    const invalidIPA = join(directory, 'wrong-build.ipa');
    const duplicateIPA = join(directory, 'duplicates.ipa');
    const wrongID = join(directory, 'wrong-id.ipa');
    const publicKey = join(directory, 'dummy-public.pem');
    const privateKey = join(directory, 'dummy-private.pem');
    const otherPublicKey = join(directory, 'other-public.pem');
    const otherPrivateKey = join(directory, 'other-private.pem');
    const envelope = join(directory, 'sealed.encrypted');
    const changedEnvelope = join(directory, 'changed.encrypted');
    const recovered = join(directory, 'recovered.ipa');
    const rejected = join(directory, 'rejected.ipa');
    const python = process.env.ELSEPIN_PYTHON || 'python3';
    run(python, ['-c', `
import plistlib, sys, zipfile
for index, path in enumerate(sys.argv[1:]):
    with zipfile.ZipFile(path, 'w') as archive:
        for bundle, identifier, build in [
            ('Payload/Locus.app', 'com.n3mostudio.shift' if index != 3 else 'com.invalid.app', '107'),
            ('Payload/Locus.app/PlugIns/LocusActivity.appex', 'com.n3mostudio.shift.activity', '106' if index == 1 else '107'),
        ]:
            plist = {'CFBundleShortVersionString': '2.6.1', 'CFBundleVersion': build, 'CFBundleIdentifier': identifier}
            archive.writestr(bundle + '/Info.plist', plistlib.dumps(plist, fmt=plistlib.FMT_BINARY))
        if index == 2:
            archive.writestr('Payload/Locus.app/Info.plist', b'duplicate')
`, ipa, invalidIPA, duplicateIPA, wrongID]);
    const bytes = await readFile(ipa);
    const digest = hash(bytes);
    run(process.execPath, [script, 'keygen', publicKey, privateKey]);
    run(process.execPath, [script, 'keygen', otherPublicKey, otherPrivateKey]);
    const seal = (input, output, status = 0) => run(process.execPath, [script, 'seal', input, publicKey, output, runID, head], status);
    const retrieve = (target, options = {}) => run(process.execPath, [script, 'open',
      options.envelope ?? envelope, options.key ?? privateKey, target,
      String(options.bytes ?? bytes.length), options.digest ?? digest, options.run ?? runID, options.head ?? head,
    ], options.status ?? 0);
    const absent = () => assert.rejects(readFile(rejected), { code: 'ENOENT' });

    await t.test('rejects wrong extension build, app identity and duplicate ZIP names before encryption', async () => {
      for (const invalid of [invalidIPA, duplicateIPA, wrongID]) {
        seal(invalid, envelope, 1);
        await assert.rejects(readFile(envelope), { code: 'ENOENT' });
      }
    });
    await t.test('round trip verifies exact bytes and trusted metadata', async () => {
      const result = JSON.parse(seal(ipa, envelope).stdout);
      assert.deepEqual(result, { source, version: '2.6.1', build: '107', bytes: bytes.length, sha256: digest, run: runID, head });
      assert.deepEqual(JSON.parse(retrieve(recovered).stdout), result);
      assert.deepEqual(await readFile(recovered), bytes);
    });
    await t.test('preserves pre-existing destination', async () => {
      retrieve(recovered, { status: 1 });
      assert.deepEqual(await readFile(recovered), bytes);
    });
    await t.test('rejects unexpected size or digest', async () => {
      retrieve(rejected, { bytes: bytes.length + 1, status: 1 });
      retrieve(rejected, { digest: '0'.repeat(64), status: 1 });
      await absent();
    });
    await t.test('rejects substitution from another workflow run or commit', async () => {
      retrieve(rejected, { run: '107000001', status: 1 });
      retrieve(rejected, { head: 'b'.repeat(40), status: 1 });
      await absent();
    });
    await t.test('rejects the wrong recipient private key', async () => {
      retrieve(rejected, { key: otherPrivateKey, status: 1 });
      await absent();
    });
    const original = await readFile(envelope);
    const headerEnd = original.indexOf(10);
    await t.test('authenticates header fields in addition to checking the expected fields', async () => {
      const header = JSON.parse(original.subarray(0, headerEnd));
      header.untrustedExtra = 'modified';
      await writeFile(changedEnvelope, Buffer.concat([Buffer.from(JSON.stringify(header) + '\n'), original.subarray(headerEnd + 1)]));
      retrieve(rejected, { envelope: changedEnvelope, status: 1 });
      await absent();
    });
    await t.test('rejects altered authentication tag and ciphertext', async () => {
      for (const offset of [headerEnd + 1, original.length - 1]) {
        const changed = Buffer.from(original);
        changed[offset] ^= 1;
        await writeFile(changedEnvelope, changed);
        retrieve(rejected, { envelope: changedEnvelope, status: 1 });
        await absent();
      }
    });
    await t.test('rejects truncated or appended envelopes', async () => {
      for (const changed of [original.subarray(0, original.length - 1), Buffer.concat([original, Buffer.from([0])])]) {
        await writeFile(changedEnvelope, changed);
        retrieve(rejected, { envelope: changedEnvelope, status: 1 });
        await absent();
      }
    });
    await t.test('rejects authenticated plaintext that is not a valid expected IPA', async () => {
      const plaintext = await readFile(invalidIPA);
      const key = randomBytes(32);
      const iv = randomBytes(12);
      const wrappedKey = publicEncrypt({ key: await readFile(publicKey), padding: constants.RSA_PKCS1_OAEP_PADDING, oaepHash: 'sha256' }, key);
      const header = Buffer.from(JSON.stringify({ format: 'elsepin-encrypted-ipa-2', source, version: '2.6.1', build: '107',
        bytes: plaintext.length, sha256: hash(plaintext), run: runID, head, iv: iv.toString('base64'), wrappedKey: wrappedKey.toString('base64') }));
      const cipher = createCipheriv('aes-256-gcm', key, iv);
      cipher.setAAD(header);
      const ciphertext = Buffer.concat([cipher.update(plaintext), cipher.final()]);
      await writeFile(changedEnvelope, Buffer.concat([header, Buffer.from('\n'), cipher.getAuthTag(), ciphertext]));
      retrieve(rejected, { envelope: changedEnvelope, bytes: plaintext.length, digest: hash(plaintext), status: 1 });
      await absent();
    });
    await t.test('rejects output outside the current workspace before writing', () => {
      retrieve(join(dirname(process.cwd()), 'outside-elsepin-test.ipa'), { status: 1 });
    });
  } finally {
    assert.equal(dirname(directory), process.cwd());
    await rm(directory, { recursive: true, force: true });
  }
});
