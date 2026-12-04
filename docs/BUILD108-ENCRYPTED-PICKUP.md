# Build 108 encrypted pickup

This branch prepares delivery controls. The native binding stays empty until the
exact Build 108 app source passes native verification. The Build 107 checkpoint is
historical and remains available in its branch.

## Activate after native validation

1. Match the successful `validate-ios26-functional.yml` run to the full source SHA
   on `codex/build108-phone-feedback`. Confirm `production_compile` and
   `functional_ios26` both completed successfully in the latest run attempt.
2. On the delivery controls branch, fill only `source` and `native_run` in
   `.github/delivery/build108-native.json` with that full SHA and the run ID as a
   string. Keep the controls and application in separate checkouts.
3. After review and while the local receiver can complete pickup, activate
   `codex/build108-encrypted-delivery` with that binding commit. Only a binding file
   change on that branch starts the package job. The runner independently
   validates the bound run and both jobs, checks out the exact source and verifies
   bundle versions and identifiers, helper archives and live Rust exports before
   its single ciphertext upload. The inherited Build 107 package trigger is absent
   from this controls branch.
4. Match the completed package run to the activation commit. Save only the exact
   JSON output line of the seal command as `seal.json` and the artifact recording
   step's JSON line as `artifact.json`. Confirm the artifact metadata returned by
   GitHub agrees on artifact ID, digest, workflow run, head and name
   `Elsepin-108-encrypted-pickup`.

Use the exact ciphertext ZIP archive returned by the artifact download endpoint
`GET /repos/HonorableLordFishy/Elsepin/actions/artifacts/<artifact-id>/zip`. Keep the
ZIP bytes as returned. Extraction with `gh run download` loses the outer archive
needed for the digest comparison. With an already authenticated GitHub CLI,
the captured byte stream can be written without shell text redirection:

```sh
python -c 'import subprocess, sys; with_file = open(sys.argv[2], "xb"); subprocess.run(["gh", "api", "repos/HonorableLordFishy/Elsepin/actions/artifacts/" + sys.argv[1] + "/zip"], stdout=with_file, check=True)' ARTIFACT_ID pickup.zip
```

## Receive and clean up

Run from the controls checkout. Keep the existing receiver private key in its
ignored local location. The tracked Build 108 public PEM is byte-for-byte identical
to the successful Build 107 receiver public PEM. No new key is required.

```sh
python scripts/receive-verified-pickup.py \
  --ciphertext-zip pickup.zip \
  --private-key /path/to/existing-local-receiver-key.pem \
  --source-checkout /path/to/exact-verified-source \
  --sealing-log seal.json \
  --artifact-log artifact.json \
  --output Elsepin-2.6.1-build-108.ipa \
  --receipt .github/delivery/verified-pickup.json
```

On Windows use the local Python and Node executable paths, with the same arguments
on a single PowerShell line or PowerShell backtick continuations. The optional
`--node` argument accepts the full Node executable path. The candidate destination
must be under the current controls checkout and cannot already exist. The receiver
hashes the ciphertext ZIP, checks its single envelope, authenticates/decrypts
against the sealing log, validates the app and extension executable identities,
versions and helper bytes against the exact source checkout, and writes the receipt
only after verification. Do not commit the ZIP, key, candidate, or local logs.

Commit only `.github/delivery/verified-pickup.json` and push that receipt to
`codex/build108-encrypted-delivery` after the verified IPA is available locally.
The cleanup workflow validates the receipt against the bound source, successful
package run and exact artifact ID/digest, deletes only that ciphertext artifact,
and requires a subsequent HTTP 404. Record the cleanup run and verify absence.
The receipt push does not start a package run. Use the authorized local delivery
folder only after the candidate is verified.
