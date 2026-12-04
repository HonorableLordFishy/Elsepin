import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { constants, createCipheriv, createHash, publicEncrypt, randomBytes } from 'node:crypto';
import { copyFile, mkdir, mkdtemp, readFile, rm, writeFile } from 'node:fs/promises';
import { dirname, join } from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

const scripts = fileURLToPath(new URL('..', import.meta.url));
const runID = '108000000';
const head = 'a'.repeat(40);
const hash = (bytes) => createHash('sha256').update(bytes).digest('hex');

function run(command, args, expectedStatus = 0, env = process.env) {
  const result = spawnSync(command, args, { encoding: 'utf8', env });
  if (result.error) throw result.error;
  assert.equal(result.status, expectedStatus, result.stderr);
  return result;
}

for (const build of ['108', '109', '110']) test(`build ${build} encrypted IPA acceptance and rejection boundaries`, async (t) => {
  const env = { ...process.env, ELSEPIN_DELIVERY_BUILD: build };
  const node = (args, status) => run(process.execPath, args, status, env);
  const directory = await mkdtemp(join(process.cwd(), 'delivery-test-'));
  try {
    const fixtureScripts = join(directory, 'scripts');
    const fixtureControls = join(directory, '.github', 'delivery');
    await mkdir(fixtureScripts);
    await mkdir(fixtureControls, { recursive: true });
    for (const filename of [
      'delivery-target.mjs', 'encrypted-ipa-delivery.mjs', 'verify-delivery-ipa.py', 'receive-verified-pickup.py',
    ]) {
      await copyFile(join(scripts, filename), join(fixtureScripts, filename));
    }
    const sourceCheckout = join(directory, 'source');
    const helperFolder = join(sourceCheckout, 'Elsepin', 'Resources');
    await mkdir(helperFolder, { recursive: true });
    for (const filename of ['Elsepin-Windows-Helper.zip', 'Elsepin-FindMy-Cloud.zip']) {
      await writeFile(join(helperFolder, filename), filename);
    }
    const git = (...args) => run('git', ['-C', sourceCheckout, ...args]);
    git('init', '--quiet');
    git('add', 'Elsepin');
    git('-c', 'user.name=Elsepin Fixture', '-c', 'user.email=fixture@example.invalid',
      '-c', 'commit.gpgsign=false', 'commit', '--quiet', '-m', 'Fixture');
    const source = git('rev-parse', 'HEAD').stdout.trim();
    const bindingPath = join(fixtureControls, `build${build}-native.json`);
    await writeFile(bindingPath, JSON.stringify({ source, native_run: runID }));
    const script = join(fixtureScripts, 'encrypted-ipa-delivery.mjs');
    const ipa = join(directory, 'original.ipa');
    const invalidIPA = join(directory, 'wrong-build.ipa');
    const duplicateIPA = join(directory, 'duplicates.ipa');
    const wrongID = join(directory, 'wrong-id.ipa');
    const withoutProvider = join(directory, 'no-provider.ipa');
    const simulatorIPA = join(directory, 'simulator.ipa');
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
import plistlib, struct, sys, zipfile
build = sys.argv[1]
vpn_package = build in {'109', '110'}
for index, path in enumerate(sys.argv[2:]):
    with zipfile.ZipFile(path, 'w') as archive:
        app = 'Payload/Elsepin.app'
        bundles = [
            (app, 'com.n3mostudio.shift' if index != 3 else 'com.invalid.app', None),
            (app + '/PlugIns/ElsepinActivity.appex', 'com.n3mostudio.shift.activity', {
                'NSExtensionPointIdentifier': 'com.apple.widgetkit-extension',
            }),
        ]
        if vpn_package and index != 4:
            bundles.append((app + '/PlugIns/ElsepinTunnelCheckProvider.appex', 'com.n3mostudio.shift.tunnelcheck', {
                'NSExtensionPointIdentifier': 'com.apple.networkextension.packet-tunnel',
                'NSExtensionPrincipalClass': 'ElsepinTunnelCheckProvider.PacketTunnelProvider',
            }))
        for bundle, identifier, extension in bundles:
            binary = bundle.rsplit('/', 1)[1].split('.')[0]
            contents = b'dummy executable'
            if vpn_package:
                platform = 7 if index == 5 and binary == 'ElsepinTunnelCheckProvider' else 2
                contents = struct.pack('<14I', 0xFEEDFACF, 0x0100000C, 0, 2, 1, 24, 0, 0,
                                       0x32, 24, platform, 18 << 16, 27 << 16, 0)
                archive.writestr(bundle + '/_CodeSignature/CodeResources', b'dummy signature resources')
            archive.writestr(bundle + '/' + binary, contents)
            bundle_build = '107' if index == 1 and binary == 'ElsepinActivity' else build
            plist = {'CFBundleExecutable': binary, 'CFBundleShortVersionString': '2.6.1',
                     'CFBundleVersion': bundle_build, 'CFBundleIdentifier': identifier}
            if extension:
                plist['NSExtension'] = extension
            archive.writestr(bundle + '/Info.plist', plistlib.dumps(plist, fmt=plistlib.FMT_BINARY))
        for helper in ['Elsepin-Windows-Helper.zip', 'Elsepin-FindMy-Cloud.zip']:
            archive.writestr('Payload/Elsepin.app/' + helper, helper.encode())
        if index == 2:
            archive.writestr('Payload/Elsepin.app/Info.plist', b'duplicate')
`, build, ipa, invalidIPA, duplicateIPA, wrongID, withoutProvider, simulatorIPA]);
    const bytes = await readFile(ipa);
    const digest = hash(bytes);
    node([script, 'keygen', publicKey, privateKey]);
    node([script, 'keygen', otherPublicKey, otherPrivateKey]);
    const seal = (input, output, status = 0) => node([script, 'seal', input, publicKey, output, runID, head], status);
    const retrieve = (target, options = {}) => node([script, 'open',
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
    if (build === '109' || build === '110') await t.test('rejects missing packet tunnel provider and simulator-only provider', async () => {
      for (const invalid of [withoutProvider, simulatorIPA]) {
        seal(invalid, envelope, 1);
        await assert.rejects(readFile(envelope), { code: 'ENOENT' });
      }
    });
    await t.test('round trip verifies exact bytes and trusted metadata', async () => {
      const result = JSON.parse(seal(ipa, envelope).stdout);
      assert.deepEqual(result, { source, version: '2.6.1', build, bytes: bytes.length, sha256: digest, run: runID, head });
      assert.deepEqual(JSON.parse(retrieve(recovered).stdout), result);
      assert.deepEqual(await readFile(recovered), bytes);
    });
    await t.test('an unbound native source cannot seal a package', async () => {
      const unboundEnvelope = join(directory, 'unbound.encrypted');
      await writeFile(bindingPath, JSON.stringify({ source: null, native_run: null }));
      try {
        seal(ipa, unboundEnvelope, 1);
        await assert.rejects(readFile(unboundEnvelope), { code: 'ENOENT' });
      } finally {
        await writeFile(bindingPath, JSON.stringify({ source, native_run: runID }));
      }
    });
    await t.test('pickup checks exact archive digest and helper bytes before permitting a receipt', async () => {
      const artifactZip = join(directory, 'exact-artifact.zip');
      const sealLog = join(directory, 'seal.json');
      const artifactLog = join(directory, 'artifact.json');
      const receipt = join(directory, 'receipt.json');
      const output = join(directory, 'pickup-candidate.ipa');
      await writeFile(sealLog, JSON.stringify({ source, version: '2.6.1', build, bytes: bytes.length,
        sha256: digest, run: runID, head }));
      run(python, ['-c', [
        'import sys, zipfile',
        'with zipfile.ZipFile(sys.argv[1], "w") as archive:',
        `    archive.write(sys.argv[2], "Elsepin-2.6.1-build-${build}.encrypted")`,
      ].join('\n'), artifactZip, envelope]);
      const originalZip = await readFile(artifactZip);
      const artifact_digest = 'sha256:' + hash(originalZip);
      await writeFile(artifactLog, JSON.stringify({ artifact_id: '12345', artifact_digest }));
      const receive = (status = 0) => run(python, [join(fixtureScripts, 'receive-verified-pickup.py'),
        '--build', build, '--node', process.execPath, '--ciphertext-zip', artifactZip, '--private-key', privateKey,
        '--source-checkout', sourceCheckout, '--sealing-log', sealLog, '--artifact-log', artifactLog,
        '--output', output, '--receipt', receipt], status);
      await writeFile(artifactZip, Buffer.concat([originalZip, Buffer.from([0])]));
      receive(1);
      await assert.rejects(readFile(receipt), { code: 'ENOENT' });
      await assert.rejects(readFile(output), { code: 'ENOENT' });
      await writeFile(artifactZip, originalZip);
      const helper = join(helperFolder, 'Elsepin-Windows-Helper.zip');
      await writeFile(helper, 'modified');
      receive(1);
      await assert.rejects(readFile(receipt), { code: 'ENOENT' });
      await assert.rejects(readFile(output), { code: 'ENOENT' });
      await writeFile(helper, 'Elsepin-Windows-Helper.zip');
      receive();
      assert.deepEqual(await readFile(output), bytes);
      assert.deepEqual(JSON.parse(await readFile(receipt)), {
        source, version: '2.6.1', build, bytes: bytes.length, sha256: digest, run: runID, head,
        artifact_id: 12345, artifact_digest, verified_locally: true,
      });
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
      retrieve(rejected, { run: '108000001', status: 1 });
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
      const header = Buffer.from(JSON.stringify({ format: 'elsepin-encrypted-ipa-2', source, version: '2.6.1', build,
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
