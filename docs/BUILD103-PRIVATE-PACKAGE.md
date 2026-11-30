# Build 103 — private device-test package

Packaged 29 November 2026 (Pacific) from source `984685245be4d2ae6f0862890bf3a7465275a7f9`.
App changes match `875fb6fd5a7a963164c63ab0044a38bf64cc20eb`; only the build number advances from 102 to 103 for packaging.

- Version: 2.6.1 (103), app and Live Activity extension aligned.
- Successful packaging run: https://github.com/HonorableLordFishy/Elsepin/actions/runs/46332916684
- 697 Swift tests passed; Python resource/helper tests, app identities, bundled helper checks, native Release build and IPA appearance/signature validation passed.
- The final normal-motion simulator run 46312165809 and large-accessibility-text run 46311985112 passed before packaging. No additional simulator runs were needed for the build-number change.
- IPA: `Elsepin-2.6.1-build-103.ipa`, 19,665,041 bytes.
- SHA-256: `e11eecb34ab12d287cc2c32c8abf0009b1cebaa6da1d6232ebbaf3b24748f70d`.

The IPA was transferred directly to the owner's private ChatGPT download. The GitHub run has zero uploaded artifacts and no release was published. The one-shot transfer workflow and encrypted mailbox have been removed from the branch after successful delivery. A future private build must arrange a fresh destination and ephemeral transfer keys; do not run the older upload-artifact workflow without renewed artifact-sharing authorization.

Ad-hoc signatures are placeholders. Installation still requires the owner's sideload signer, retaining the extension. Physical-device pairing, movement/Stop and provider behavior remain device checks. The Windows desktop was unavailable for automatic placement in the usual IPA folder.
