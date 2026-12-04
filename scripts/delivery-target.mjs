import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { pathToFileURL } from 'node:url';

export const repository = 'HonorableLordFishy/Elsepin';
const targets = {
  108: {
    sourceBranch: 'codex/build108-phone-feedback',
    deliveryBranch: 'codex/build108-encrypted-delivery',
    deliveryWorkflow: 'build108-encrypted-delivery.yml',
    nativeWorkflow: 'validate-ios26-functional.yml',
  },
  109: {
    sourceBranch: 'codex/development-tunnel-settings',
    deliveryBranch: 'codex/build109-vpn-private',
    deliveryWorkflow: 'build109-vpn-private.yml',
    nativeWorkflow: 'check-development-tunnel.yml',
  },
  110: {
    sourceBranch: 'codex/development-tunnel-map',
    deliveryBranch: 'codex/build110-vpn-private',
    deliveryWorkflow: 'build110-vpn-private.yml',
    nativeWorkflow: 'check-development-tunnel.yml',
  },
  111: {
    sourceBranch: 'codex/build111-route-map',
    deliveryBranch: 'codex/build111-vpn-private',
    deliveryWorkflow: 'build111-vpn-private.yml',
    nativeWorkflow: 'check-development-tunnel.yml',
  },
};
export const build = process.env.ELSEPIN_DELIVERY_BUILD ?? '108';
assert(Object.hasOwn(targets, build), 'Unknown encrypted delivery build');
const target = targets[build];
export const { sourceBranch, deliveryBranch } = target;
export const version = '2.6.1';
export const envelopeName = `Elsepin-${version}-build-${build}.encrypted`;
export const artifactName = `Elsepin-${build}-encrypted-pickup`;
export const deliveryWorkflow = `.github/workflows/${target.deliveryWorkflow}`;
export const nativeWorkflow = `.github/workflows/${target.nativeWorkflow}`;

export async function loadNativeBinding() {
  const binding = JSON.parse(await readFile(new URL(`../.github/delivery/build${build}-native.json`, import.meta.url), 'utf8'));
  assert.deepEqual(Object.keys(binding).sort(), ['native_run', 'source']);
  assert(typeof binding.source === 'string' && /^[0-9a-f]{40}$/.test(binding.source) &&
    binding.source !== '0'.repeat(40), `Build ${build} native source is not bound`);
  assert(typeof binding.native_run === 'string' && /^[1-9][0-9]*$/.test(binding.native_run),
    `Build ${build} native run is not bound`);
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
