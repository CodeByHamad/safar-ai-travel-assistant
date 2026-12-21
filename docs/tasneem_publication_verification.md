# Safar 1.1 publication verification

The project is published at https://github.com/Tasneem-zafar/safar-travel-assistant with its existing development history and `feature-ui` branch preserved.

## Web deployment

- Source commit: `197c62cbdb2cd267f763eefa658e94b2eaac1062`.
- [GitHub Actions run](https://github.com/Tasneem-zafar/safar-travel-assistant/actions/runs/50900561248): focused regressions, public-build checks, release web build and Pages deployment succeeded.
- Public application: https://tasneem-zafar.github.io/safar-travel-assistant/.
- Chrome checks at 1440 × 960 and 390 × 844 returned HTTP 200, displayed the Traveler login and confirmed no demo entry. No JavaScript page exceptions were captured.
- Public builds explicitly set `SAFAR_ENABLE_DEMO=false`; local development can retain the existing demo interfaces.
- Five public-build tests passed, covering the four login entry points and clearing rental sample records before attaching real account data.

## Backend configuration

- Added only `tasneem-zafar.github.io` to Firebase Authentication's authorized domains, preserving existing domains.
- Added the new HTTPS origin to the existing Worker's allowlist; existing origins, private secrets and bindings were preserved.
- Worker version: `19d916b0-abe8-444b-90e3-f48036c38435`.
- Live CORS checks: new origin accepted with HTTP 204 and its exact allow-origin value; an unrelated origin rejected with HTTP 403 and no allow-origin header.
- An unauthenticated upload request from the allowed new origin was rejected with HTTP 401; adding the origin did not bypass Firebase authentication.
- Five Worker test groups passed. No Firestore or Storage rules were deployed; no customer or business records were created, edited or bulk-published for this publication.

## Android release

- Release-mode APK built successfully in 892.9 seconds with `SAFAR_ENABLE_DEMO=false` and the configured image Worker URL. Existing Java/Kotlin compatibility warnings were emitted; no build configuration was weakened to skip optimization.
- Package: `com.example.safar_ai`; Android version name `1.1.0`, version code `2`.
- APK signature verified with Android's `apksigner`. The existing development signing configuration is retained for academic distribution.
- APK size: 95,550,053 bytes. GitHub's stored asset digest matches the local SHA-256:

```text
a5c963144e6fc9c3a10f05bdcb6fe4c1fe626575ea3c4d5b00b4683ceb38c01e
```

- [Release page](https://github.com/Tasneem-zafar/safar-travel-assistant/releases/tag/v1.1.0).
- [Android APK](https://github.com/Tasneem-zafar/safar-travel-assistant/releases/download/v1.1.0/Safar-v1.1.0.apk).

## Verification limits

The browser checks covered the unauthenticated entry flow. Actual account sign-in, verification-email delivery, image uploads and complete booking journeys on the new host still require authenticated acceptance tests. Existing merchant-payment, Apple-configuration and staff/push limitations are documented in the README. Screenshots for this publication come from the actual rendered app and contain no customer records.
