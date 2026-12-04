# Elsepin 110 VPN phone-test pickup

Build 110 uses 2.6.1 and carries the Elsepin host, the Live Activity extension and
the development packet-tunnel provider. It uses the same verified pickup and
minimal re-signing claims as build 109. The workflow publishes no release.

1. Confirm that `check-development-tunnel.yml` on `codex/development-tunnel-map`
   succeeded for the exact full source SHA. Both `compile_signing_check` and
   `settings_ui` must succeed in the completed run attempt.
2. Set `source` to that SHA and `native_run` to the run ID as a string in
   `.github/delivery/build110-native.json`. Commit and push the binding on
   `codex/build110-vpn-private`. Only binding changes on that branch trigger
   `build110-vpn-private.yml`. The workflow checks the source and native jobs
   independently.
3. Match the completed package run to the activation commit and collect its
   `seal.json` and `artifact.json` lines. Verify the artifact ID, digest,
   packaging run and head SHA in the Actions API. Download the exact ZIP for
   `Elsepin-110-encrypted-pickup`. Its sole member is
   `Elsepin-2.6.1-build-110.encrypted`. Use the
   [existing ZIP download procedure](BUILD109-VPN-PICKUP.md#receive-and-clean-up).
4. Run the receiver from the delivery checkout with the existing local recipient
   key and the verified source checkout.

```sh
python scripts/receive-verified-pickup.py --build 110 \
  --ciphertext-zip pickup.zip \
  --private-key /path/to/existing-local-receiver-key.pem \
  --source-checkout /path/to/exact-verified-source \
  --sealing-log seal.json \
  --artifact-log artifact.json \
  --output .build/artifacts/Elsepin-2.6.1-build-110-VPN-Test.ipa \
  --receipt .github/delivery/verified-vpn110-pickup.json
```

After verified local receipt, push only the receipt file in a new commit on
`codex/build110-vpn-private`. The cleanup workflow deletes the one matched
ciphertext artifact and confirms HTTP 404. Keep the IPA, ciphertext ZIP,
private key and local logs out of Git. Verify provisioning, VPN activation
and Live Activity on the phone after FlareStore signing.
