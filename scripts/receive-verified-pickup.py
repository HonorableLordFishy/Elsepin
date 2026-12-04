"""Open one verified Elsepin pickup and write a minimal cleanup receipt."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
HELPERS = ['Elsepin/Resources/Elsepin-Windows-Helper.zip', 'Elsepin/Resources/Elsepin-FindMy-Cloud.zip']


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha256(path):
    with path.open('rb') as file:
        return hashlib.file_digest(file, 'sha256').hexdigest()


def command(args, *, env=None):
    result = subprocess.run(args, capture_output=True, text=True, env=env, timeout=90)
    require(result.returncode == 0, 'Local verification command failed')
    return result.stdout.strip()


def read_trusted_metadata(seal_log, artifact_log, binding_path, build):
    sealed = json.loads(seal_log.read_bytes())
    artifact = json.loads(artifact_log.read_bytes())
    binding = json.loads(binding_path.read_bytes())
    require(set(sealed) == {'source', 'version', 'build', 'bytes', 'sha256', 'run', 'head'},
            'Unexpected sealing metadata fields')
    require(set(artifact) == {'artifact_id', 'artifact_digest'}, 'Unexpected artifact metadata fields')
    require(sealed['version'] == '2.6.1' and sealed['build'] == build, 'Unexpected build')
    for key, pattern in {'source': r'[0-9a-f]{40}', 'head': r'[0-9a-f]{40}', 'run': r'[1-9][0-9]*',
                         'sha256': r'[0-9a-f]{64}'}.items():
        require(isinstance(sealed[key], str) and re.fullmatch(pattern, sealed[key]),
                f'Invalid {key} in sealing metadata')
    require(sealed['source'] == binding['source'] and
            isinstance(binding['native_run'], str) and re.fullmatch(r'[1-9][0-9]*', binding['native_run']),
            'Source does not match the active native verification binding')
    require(type(sealed['bytes']) is int and 0 < sealed['bytes'] <= 2**53 - 1, 'Invalid IPA size')
    require(isinstance(artifact['artifact_id'], str) and re.fullmatch(r'[1-9][0-9]*', artifact['artifact_id']),
            'Invalid artifact identifier')
    artifact['artifact_id'] = int(artifact['artifact_id'])
    require(artifact['artifact_id'] <= 2**53 - 1, 'Invalid artifact identifier')
    require(isinstance(artifact['artifact_digest'], str) and re.fullmatch(r'sha256:[0-9a-f]{64}', artifact['artifact_digest']),
            'Invalid artifact digest')
    return sealed, artifact


def unpack_envelope(artifact_zip, artifact_digest, expected_ipa_size, target):
    require('sha256:' + sha256(artifact_zip) == artifact_digest, 'Downloaded ciphertext ZIP digest differs')
    with zipfile.ZipFile(artifact_zip) as archive:
        members = archive.infolist()
        require(len(members) == 1 and members[0].filename == target.name, 'Expected only the encrypted build envelope')
        require(expected_ipa_size < members[0].file_size <= expected_ipa_size + 4113,
                'Ciphertext envelope length is outside the expected range')
        with archive.open(members[0]) as source, target.open('xb') as destination:
            shutil.copyfileobj(source, destination)


def receive(args):
    binding_path = ROOT / '.github/delivery' / f'build{args.build}-native.json'
    sealed, artifact = read_trusted_metadata(args.sealing_log, args.artifact_log, binding_path, args.build)
    require(not args.receipt.exists(), 'Receipt path already exists')
    require(not args.output.exists(), 'IPA path already exists')
    source_root = args.source_checkout.resolve()
    require(command(['git', '-C', str(source_root), 'rev-parse', 'HEAD']) == sealed['source'],
            'Source checkout does not match the verified application commit')
    command(['git', '-C', str(source_root), 'diff', '--quiet', sealed['source'], '--', *HELPERS])
    with tempfile.TemporaryDirectory(prefix='encrypted-pickup-', dir=Path.cwd()) as directory:
        envelope = Path(directory) / f'Elsepin-{sealed["version"]}-build-{args.build}.encrypted'
        unpack_envelope(args.ciphertext_zip, artifact['artifact_digest'], sealed['bytes'], envelope)
        env = {**os.environ, 'ELSEPIN_PYTHON': sys.executable, 'ELSEPIN_DELIVERY_BUILD': args.build}
        opened = json.loads(command([args.node, str(ROOT / 'scripts/encrypted-ipa-delivery.mjs'), 'open',
                                     str(envelope), str(args.private_key.resolve()), str(args.output),
                                     str(sealed['bytes']), sealed['sha256'], sealed['run'], sealed['head']], env=env))
    try:
        require(opened == sealed, 'Authenticated package output does not match the sealing log')
        verified = json.loads(command([sys.executable, str(ROOT / 'scripts/verify-delivery-ipa.py'),
                                       str(args.output), sealed['version'], sealed['build'], str(source_root)]))
        require(verified == {'bytes': sealed['bytes'], 'sha256': sealed['sha256']},
                'IPA bytes or hash differ from the verified packaging log')
    except (OSError, ValueError, subprocess.SubprocessError):
        # The crypto tool created this candidate exclusively for this invocation.
        args.output.unlink(missing_ok=True)
        raise
    receipt = {**sealed, **artifact, 'verified_locally': True}
    with args.receipt.open('x', encoding='utf-8', newline='\n') as destination:
        json.dump(receipt, destination, indent=2)
        destination.write('\n')
    print(json.dumps(receipt))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--build', choices=('108', '109', '110', '111'), default='108')
    parser.add_argument('--node', default='node')
    for argument in ('ciphertext-zip', 'private-key', 'source-checkout', 'sealing-log', 'artifact-log', 'output', 'receipt'):
        parser.add_argument('--' + argument, type=Path, required=True)
    args = parser.parse_args()
    try:
        receive(args)
    except (OSError, ValueError, KeyError, TypeError, zipfile.BadZipFile, subprocess.SubprocessError):
        print('Pickup verification failed. No cleanup receipt was produced.', file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
