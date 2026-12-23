# Email OTP integration (not active)

This isolated Worker and the Flutter OTP screens are preparation only. No D1 database, Resend sender, Firebase administrator identity or live deployment has been provisioned for this integration. Current Android and web builds use `SAFAR_REQUIRE_EMAIL_OTP=false`; registration does not yet establish email ownership.

The Worker verifies Firebase ID tokens independently, binds challenges to the authenticated UID and current Auth email, and stores HMAC digests rather than plaintext codes. Challenges expire after five minutes, with resend cooldowns, attempt limits and project/user/IP send limits. Successful verification updates Firebase Authentication through a trusted administrator identity; it does not accept role changes.

## Activation prerequisites

1. Verify a domain you control in Resend and choose a sender on it, such as `verification@your-domain.example`. A Gmail address is not a domain you can verify in Resend.
2. Create an isolated D1 database, copy `wrangler.example.jsonc` to a local ignored configuration, replace the placeholder database ID and apply the included migration.
3. Configure `OTP_FROM_EMAIL` and exact browser origins. Store `RESEND_API_KEY`, `OTP_HMAC_SECRET`, and `FIREBASE_SERVICE_ACCOUNT_JSON` directly in Cloudflare secret storage. Never place secret values in source, Flutter defines, logs or chat.
4. Use a dedicated Firebase administrator identity with only the required Auth account lookup/update permissions. Review its IAM permissions before granting access; client Firestore rules do not constrain this identity.
5. Run `npm test`, test allowed and denied HTTP requests and concurrency against D1, and verify real email delivery, expiration, retry, cancellation, account switching and recovery with test accounts.
6. Review and emulator-test verified-email enforcement in Firestore and other trusted backends, including incomplete-profile recovery. The current Flutter gate alone is not authorization enforcement.
7. Deploy this separate Worker only after review. Configure `SAFAR_OTP_WORKER_URL`, then enable both the Worker and `SAFAR_REQUIRE_EMAIL_OTP` in a coordinated release after acceptance testing. Do not change the existing image Worker to serve OTP requests.

No email delivery, administrator update or production OTP security claim follows from the mocked unit tests. Push notifications and SMS verification are outside this module.
