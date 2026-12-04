# Elsepin 109 VPN phone-test pickup

The package is 2.6.1 build 109 and contains the Elsepin host, Live Activity
extension and development packet-tunnel provider. The usual app identifier is
preserved. Keep build 107's IPA and leave build 108 on hold. This is a separate
phone-test file and the workflow does not create a release.

## Activate the exact verified source

1. Confirm the native workflow `check-development-tunnel.yml` on
   `codex/development-tunnel-settings` finished successfully for the intended
   full commit SHA. Both `compile_signing_check` and `settings_ui` must have
   succeeded in the completed run attempt.
2. In the delivery controls checkout, set `source` to that full SHA and
   `native_run` to the native run ID as a string in
   `.github/delivery/build109-native.json`. Commit the binding on
   `codex/build109-vpn-private` and push the bound commit when the receiver is
   available. The branch and binding-file filter select only the VPN packaging
   workflow. The runner rechecks the workflow, source and successful jobs before
   building the opt-in project from the exact commit.
3. Check that the completed `build109-vpn-private.yml` run used the activation
   commit. Copy the JSON line containing `source`, `sha256`, `run` and `head`
   from the build/seal step to `seal.json`. Copy the artifact recording step's
   JSON line to `artifact.json`. Match the recorded artifact ID, digest,
   packaging run and head SHA in the Actions API, and confirm the name is
   `Elsepin-109-encrypted-pickup`.

The host and provider both request the packet tunnel and shared group in the private IPA. The host's debugger entitlement is omitted for Basic distribution signing.
The build checks the staged signatures and required app-group and VPN
entitlements, Rust linkage, helper archives, bundle identities and version,
resource appearance, and iOS device executables. The runner uploads the
encrypted envelope for one day using the existing recipient public key.

## Receive and clean up

Download the exact ZIP bytes from
`GET /repos/HonorableLordFishy/Elsepin/actions/artifacts/<artifact-id>/zip`.
The outer ZIP is hashed during pickup, so preserve it as delivered by the API.
With authenticated GitHub CLI access, this command writes the byte stream
directly to the file on Windows or macOS:

```sh
python -c 'import subprocess, sys; with_file = open(sys.argv[2], "xb"); subprocess.run(["gh", "api", "repos/HonorableLordFishy/Elsepin/actions/artifacts/" + sys.argv[1] + "/zip"], stdout=with_file, check=True)' ARTIFACT_ID pickup.zip
```

Run the receiver from the delivery controls checkout. Create
`.build/artifacts` if needed and keep the recipient private key in its existing
local location. The optional `--node` argument accepts a full Node path.

```sh
python scripts/receive-verified-pickup.py --build 109 \
  --ciphertext-zip pickup.zip \
  --private-key /path/to/existing-local-receiver-key.pem \
  --source-checkout /path/to/exact-verified-source \
  --sealing-log seal.json \
  --artifact-log artifact.json \
  --output .build/artifacts/Elsepin-2.6.1-build-109-VPN-Test.ipa \
  --receipt .github/delivery/verified-vpn109-pickup.json
```

On Windows put the arguments on one PowerShell line or use PowerShell
continuations. The receiver checks the exact source and helper bytes, hashes
the ciphertext ZIP, authenticates the package metadata and plaintext, checks
bundle versions and iOS device binaries, then writes the local receipt.

After verifying the IPA is available locally, commit only
`.github/delivery/verified-vpn109-pickup.json` and push the receipt to
`codex/build109-vpn-private`. The cleanup workflow checks the receipt against
the bound source and exact successful packaging run, matches the artifact ID,
digest and workflow head, deletes that one artifact and confirms HTTP 404.
The raw IPA, ciphertext ZIP, private key and local logs stay out of Git.

The IPA carries ad hoc signature placeholders. Test with FlareStore on the
owner's device and confirm its provisioning and re-signing preserve the host
and provider packet-tunnel capability, as well as the Live Activity extension.
Compilation and simulator settings tests cover the stated build and app
behavior. Device signing and VPN activation are phone checks.
