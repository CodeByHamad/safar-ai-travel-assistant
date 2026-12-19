# Web support and lab submission verification

## Changes

- Added the Flutter web runner and registered a Web application in the existing Firebase project. Android Firebase identifiers were preserved.
- Added `codebyhamad.github.io` and local test hosts to Firebase authorized domains. Worker CORS now permits only the configured Pages origin and localhost port 7357; unrelated origins remain denied. Firestore rules were not changed or deployed in this stage.
- Google uses Firebase popup authentication in browsers and the installed Google Sign-In 7 API on Android. Its explicit public server client ID matches the existing Firebase Google provider. Initialization can be retried after failure.
- Fixed two social-login navigation problems: successful provider login now closes the login routes, and the welcome screen remains mounted while authentication runs. Previously replacing it with a progress screen could dispose the caller before authentication/navigation finished. Errors expose useful non-sensitive categories rather than hiding every failure behind one message.
- Added browser photo selection/preview, bounded image-byte reading, PDF receipts with booking information/QR, onboarding persistence and contact actions. Android continues to use its existing native channels.
- Created the exact `feature-ui` branch for a branded web launch screen with the existing mountain-route design, accessible status, reduced-motion support, retry action and first-frame handover. Screens inside the app retain their existing layouts.
- Added the Pages deployment workflow and a README with screenshots, setup, limitations and submission links.

## Evidence gathered locally

- Release web build succeeded before the launch-screen improvement. Chrome rendered the actual introductory UI.
- Chrome tested role selection, Traveler login, password-reset validation, the real Google account popup host (`accounts.google.com`), cancellation and subsequent demo navigation. No JavaScript exceptions remained in that test.
- All four role dashboards rendered in Chrome without captured JavaScript exceptions. Screenshots are explicitly demo-mode views; they contain no real customer records.
- Browser registration selected and previewed an image through the real file chooser without submitting registration or uploading the image.
- The branded launch screen was tested against the compiled application: it disappeared on Flutter's first frame, and the actual introduction became accessible, with no captured JavaScript exceptions.
- The latest focused Flutter regression run passed **27 tests**. Five Worker test groups passed. A source analysis run reported **0 errors**, 6 existing warnings and other informational findings; newly added brace-style findings were subsequently corrected. This does not claim the entire older UI test suite passes.
- Live Worker preflights returned 204 for the Pages/local origins and 403 for an unrelated origin.
- The debug Android APK built successfully and was installed on the connected Infinix with app data preserved. The user plans to test real Google sign-in; successful phone Google authentication is not yet verified.

## Android build compatibility

The resolved scanner releases using Kotlin DSL failed with unresolved Gradle/Kotlin accessors in this project's legacy Android DSL configuration. The checked Groovy-based `mobile_scanner 7.3.0` builds successfully in debug mode and retains the scanner API used by Safar. It is pinned for reproducibility. An ML Kit reflection keep rule is included for release shrinking.

The app's own Kotlin DSL script also failed on release recompilation, so it was replaced with an equivalent Groovy script. Package name, SDK versions, Java/Kotlin target, Firebase/Flutter plugins and existing development signing remain the same. Revisit the scanner pin and legacy Kotlin settings during a coordinated toolchain migration.

## Manual acceptance still needed

Actual Google account completion on the phone/browser, reset-email delivery, authenticated production image uploads from a browser, complete booking lifecycles, camera QR scanning and GPS permission/navigation need hands-on checks with authorized accounts and device permissions. Public browser rendering and automated tests are not proof that every live workflow has been exercised. Apple provider configuration and real payment gateways remain incomplete as documented in the README.

## Deployment and release

The public repository is `CodeByHamad/safar-ai-travel-assistant`. The required `feature-ui` branch has been pushed. Local history includes the original two commits and three meaningful new implementation, documentation/deployment and UI commits. Further build/release fixes may add more commits; no history was fabricated or force-pushed.

Pages target: https://codebyhamad.github.io/safar-ai-travel-assistant/

Release target: https://github.com/CodeByHamad/safar-ai-travel-assistant/releases/tag/v1.0.0

### Final verification

- GitHub Actions run [50521834660](https://github.com/CodeByHamad/safar-ai-travel-assistant/actions/runs/50521834660) completed successfully: dependencies, all 27 focused tests, final web compilation, artifact upload and Pages deployment passed on a clean Linux runner.
- Chrome tested the actual public Pages URL. Role selection, login/reset validation, Google account-popup launch, cancellation and subsequent demo navigation worked with no captured JavaScript exceptions. Google's popup emitted its usual cross-origin window-close warning; the tested cancellation flow still completed.
- Final focused analysis of the new platform/auth files and tests: **no issues found**.
- Final release APK build succeeded in 593.7 seconds. APK size: **89,170,321 bytes**. Package `com.example.safar_ai`, version `1.0.0` (code 1), minimum Android API 24; ABIs `arm64-v8a`, `armeabi-v7a`, `x86_64`.
- Android `apksigner verify` succeeded. The development signing SHA-1 matches the Android SHA-1 registered in Firebase, so no certificate mismatch was found.
- APK SHA-256: `3d97b680b78fc9ebfb9f0a4ec0d60df627cb05d54dc4c4fd19a7100e95955335`.
- The installed debug update contains the mobile Google-navigation fix. Actual sign-in using the user's Google account remains pending their hands-on test; no credentials were requested or submitted by automation.

The release APK is **published** under tag `v1.0.0`: [Download Safar-v1.0.0.apk](https://github.com/CodeByHamad/safar-ai-travel-assistant/releases/download/v1.0.0/Safar-v1.0.0.apk). GitHub reports state `uploaded`, size 89,170,321 bytes, and the exact SHA-256 listed above. It uses the existing development signing key, not a production Play Store key.

A real published provider cover also returned HTTP 200 with `Access-Control-Allow-Origin: *`, confirming the image CDN permits browser rendering. No private records were published by this check.
