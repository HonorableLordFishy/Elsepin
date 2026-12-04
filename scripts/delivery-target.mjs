import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { pathToFileURL } from 'node:url';

export const repository = 'HonorableLordFishy/Elsepin';
export const sourceBranch = 'codex/build108-phone-feedback';
export const deliveryBranch = 'codex/build108-encrypted-delivery';
export const version = '2.6.1';
export const build = '108';
export const envelopeName = 'Elsepin-2.6.1-build-108.encrypted';
export const artifactName = 'Elsepin-108-encrypted-pickup';
export const deliveryWorkflow = '.github/workflows/build108-encrypted-delivery.yml';
export const nativeWorkflow = '.github/workflows/validate-ios26-functional.yml';

export async function loadNativeBinding() {
  const binding = JSON.parse(await readFile(new URL('../.github/delivery/build108-native.json', import.meta.url), 'utf8'));
  assert.deepEqual(Object.keys(binding).sort(), ['native_run', 'source']);
  assert(typeof binding.source === 'string' && /^[0-9a-f]{40}$/.test(binding.source) &&
    binding.source !== '0'.repeat(40), 'Build 108 native source is not bound');
  assert(typeof binding.native_run === 'string' && /^[1-9][0-9]*$/.test(binding.native_run),
    'Build 108 native run is not bound');
  return binding;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  try {
    const { source, native_run } = await loadNativeBinding();
    console.log(`source=${source}\nnative_run=${native_run}`);
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
}
