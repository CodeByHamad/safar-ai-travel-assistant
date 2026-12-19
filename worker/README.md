# Safar registration cover Worker

This first milestone handles one registration cover for a pending Guest House,
Car Rental, or Travel Agency account. It uses the caller's Firebase ID token to
read their Firestore user document and keeps upload state in D1. Other image
workflows continue to use their existing upload paths.

## Local verification

From the repository root, run `node --test worker/test/registration-cover.test.mjs`
with Node.js 24 or later. The tests generate signing keys, execute the migration
in SQLite, and mock provider calls. They do not contact Safar's live accounts.

`wrangler.example.jsonc` is a template. A future staging setup needs a D1
binding named `MEDIA_DB` with the migration applied, the ImageKit public key,
and the existing private key as a Worker secret. Keep the private key out of
the config file and Flutter. The template has no browser origins enabled.

The Android build receives only the HTTPS Worker origin through
`--dart-define=SAFAR_IMAGE_WORKER_URL=https://your-worker-host`. Firebase can
leave the account pending if uploading or saving the business profile fails.
Retry with the same email, password, and role. A cover verified before a
profile save failure can be reused during that retry.

## Staging acceptance checks

1. Verify ImageKit V2 accepts the signed form fields, rejects a modified folder
   or overwrite flag, and enforces the signed MIME type and size checks.
2. Register with a new business test account and confirm that the Worker can
   read its pending Firestore user document and that the app persists the
   verified URL before completing registration.
3. Check that a Traveler, a different account, and a completed account cannot
   use the registration cover route to upload or claim another account's photo.
4. Check retry behavior after an interrupted upload and a failed profile write.

An interrupted upload can leave an untracked file after its session expires.
Cleanup for those files, galleries, replacement, and deletion are separate
milestones. Keep this configuration in staging until the provider checks pass.
