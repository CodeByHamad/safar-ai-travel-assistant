# Safar — Travel Assistant

[![Web deployment](https://github.com/CodeByHamad/safar-ai-travel-assistant/actions/workflows/pages.yml/badge.svg)](https://github.com/CodeByHamad/safar-ai-travel-assistant/actions/workflows/pages.yml)

A Flutter application that connects travelers with guest houses, rental-car companies and travel agencies. Safar brings service discovery, booking requests, provider approval and booking records into one application for Android and the web.

[Open the web app](https://codebyhamad.github.io/safar-ai-travel-assistant/) · [Download the Android APK](https://github.com/CodeByHamad/safar-ai-travel-assistant/releases/latest/download/Safar-v1.1.1.apk) · [Release notes](https://github.com/CodeByHamad/safar-ai-travel-assistant/releases/latest)

## What Safar does

| Account | Main workflows |
| --- | --- |
| Traveler | Find rooms, vehicles and tour packages; browse provider deals; request bookings; track approval and payment status; download eligible booking receipts with QR codes; submit eligible reviews; edit a personal profile. |
| Guest House | Manage rooms and photos, availability, maintenance, deals, booking requests, stays, walk-in registrations and receipts. |
| Rental Company | Manage a fleet and vehicle photos, rentals, maintenance, campaigns, booking requests, walk-in registrations and receipts. |
| Travel Agency | Manage tour packages and photos, deals, trip bookings, departures, guest lists, walk-in registrations and receipts. |

The web interface uses a navigation drawer and adapts to laptop and smaller browser windows. Android uses a floating navigation bar. Home recommendations display two cards per row, and the greeting uses the signed-in traveler's saved name.

## Live data and accounts

The published web app and Android release disable the development demo entry point. Sign in or register for the appropriate role to use Firebase-backed records. Listings, availability and booking records depend on what providers have actually published; an empty catalog is not replaced with invented listings.

- Firebase Authentication manages accounts. Email/password supports the four roles; Google sign-in is available for Travelers.
- Cloud Firestore stores account profiles, business profiles and the implemented booking and management records.
- An authenticated Cloudflare Worker handles ImageKit image uploads. Private image-service credentials remain on the server.
- A booking request requires provider approval before the payment stage. Receipt/QR availability follows the existing payment-confirmation checks.
- The Guide feature uses an external AI service. Its guidance is separate from the provider catalog and is not proof of a reservation, payment or verified business claim.

No account password, private signing key or administrator credential is included in this repository. Live records are protected by the project's authentication and security rules; publishing this source does not make private account documents public.

## Interface previews

These are screenshots of the running application. Intro and login screens are shown here without exposing customer accounts or booking records.

| Introduction | Traveler sign-in |
| --- | --- |
| ![Safar introduction](docs/screenshots/intro-mobile.png) | ![Traveler login](docs/screenshots/traveler-login.png) |

Earlier development screenshots and verification notes remain in [docs](docs/). Some historical dashboard screenshots use explicitly labeled sample data and are not evidence of live bookings.

<details>
<summary>Laptop sign-in preview</summary>

![Safar running in a laptop browser](docs/screenshots/tasneem-web-login.png)

</details>

## Technology

- **Application:** Flutter and Dart; shared Android/web code, responsive layouts and bundled Inter typography.
- **Identity and data:** Firebase Authentication and Cloud Firestore.
- **Images:** Cloudflare Workers and ImageKit.
- **Travel tools:** Flutter Map/OpenStreetMap, Nominatim, OSRM and Open-Meteo integrations.
- **Receipts:** PDF generation and booking QR codes, with Android and browser downloads.
- **Delivery:** GitHub Actions and GitHub Pages; downloadable APK through GitHub Releases.

```text
lib/
  core/                         Configuration, theme, widgets and platform adapters
  features/
    auth/                       Accounts and user/business profiles
    traveler/                   Discovery, provider details, Guide, maps and weather
    bookings/                   Booking models, flows, persistence and receipts
    guest_house_owner/          Guest-house management
    rental_company/             Rental-company management
    travel_agency/              Travel-agency management
worker/                         Cloudflare Worker source, migrations and tests
web/                            Browser entry point and application manifest
android/                        Android runner and native integrations
test/                           Flutter, repository and security tests
docs/                           Setup notes, verification records and screenshots
.github/workflows/              Automated web testing and deployment
```

## Run locally

The CI configuration pins Flutter **3.47.3**. Install a compatible Flutter SDK, Chrome for web development, and the Android SDK for Android builds.

```bash
git clone https://github.com/CodeByHamad/safar-ai-travel-assistant.git
cd safar-ai-travel-assistant
flutter pub get
flutter devices
```

Use your device identifier in place of `DEVICE_ID`:

```bash
flutter run -d DEVICE_ID --dart-define=SAFAR_ENABLE_DEMO=false --dart-define=SAFAR_IMAGE_WORKER_URL=https://safar-imagekit-auth-staging.malikhammad3889.workers.dev
```

For a local browser:

```bash
flutter run -d chrome --web-port=7357 --dart-define=SAFAR_ENABLE_DEMO=false --dart-define=SAFAR_IMAGE_WORKER_URL=https://safar-imagekit-auth-staging.malikhammad3889.workers.dev
```

Omitting `SAFAR_ENABLE_DEMO=false` enables the existing development-only demo entry points. The published workflow explicitly disables them.

### Backend configuration

The existing Firebase project is `safar-travel-assistant`; the Android application ID is `com.example.safar_ai`. Firebase client identifiers are present for application initialization and are not administrator credentials.

For an independent deployment, configure your own Firebase project, generate FlutterFire configuration, enable the required sign-in providers, register your Android signing-certificate fingerprints and review the included Firestore/Storage rules. Add your web host to Firebase Authentication's authorized domains and the Worker's exact CORS origin allowlist.

Keep ImageKit private keys and other backend secrets in Cloudflare secret storage. Do not place secrets in Dart, `--dart-define` values, screenshots or Git history. See [Worker setup](worker/README.md), [authentication setup](docs/authentication_social_setup.md) and the example [Worker configuration](worker/wrangler.example.jsonc).

## Build and publish

[The Pages workflow](.github/workflows/pages.yml) runs the focused Flutter regression suite, tests the public-build configuration, builds the release web application and deploys it to GitHub Pages.

```bash
flutter build web --release --base-href=/safar-ai-travel-assistant/ --dart-define=SAFAR_ENABLE_DEMO=false --dart-define=SAFAR_IMAGE_WORKER_URL=https://safar-imagekit-auth-staging.malikhammad3889.workers.dev
flutter build apk --release --dart-define=SAFAR_ENABLE_DEMO=false --dart-define=SAFAR_IMAGE_WORKER_URL=https://safar-imagekit-auth-staging.malikhammad3889.workers.dev
```

Outputs are `build/web/` and `build/app/outputs/flutter-apk/app-release.apk`. This academic Android distribution uses the existing development signing configuration. A Play Store release needs a separately managed production signing key and matching Firebase configuration.

## Verification

```bash
flutter analyze
flutter test test/premium_profile_test.dart test/premium_intro_test.dart test/premium_dashboard_test.dart test/authentication_upgrade_test.dart test/social_navigation_test.dart test/web_platform_test.dart test/traveler_live_features_test.dart test/travel_agency_backend_test.dart test/traveler_booking_slip_test.dart
flutter test --dart-define=SAFAR_ENABLE_DEMO=false test/published_build_test.dart
node --test worker/test/registration-cover.test.mjs worker/test/travel.test.mjs
```

Focused regression checks are not a claim that every historical UI test passes. Emulator security tests require the local Firebase emulators. Real account sign-in, email delivery, uploads and complete booking journeys require authenticated acceptance tests; a successful build alone does not verify those external services.

See the [publication verification record](docs/tasneem_publication_verification.md) for deployment and browser-check evidence.

## Latest Android update

Version 1.1.1 adds shared name, email and phone validation, loads role dashboards on demand, opens the application while Firebase initializes, and reduces oversized catalog image downloads. These changes target responsiveness; they are not a benchmark or proof that every device interaction is fast.

Six-digit email verification is prepared but **disabled** in this release. Resend sender-domain verification, backend secrets and IAM, D1 provisioning, deployment, security-rule review and real delivery/recovery tests remain required. Registration currently does not verify email ownership. See [OTP activation prerequisites](worker/email-otp/README.md).

## Current limitations

- **Payments:** no connected merchant gateway or automatic Easypaisa/JazzCash transfer. Development/manual provider confirmation remains; the app must not be presented as processing real in-app wallet transfers.
- **Apple sign-in:** external Apple Developer/Firebase configuration is still required. A native iPhone runner is not configured.
- **Staff and notifications:** staff invitations do not by themselves provision authenticated staff access; persistent in-app notifications are separate from push delivery.
- **Maps and weather:** external services have availability and quota limits. Provider GPS pins need verification; routing does not include live traffic, voice guidance or background navigation.
- **Privacy:** providers control publication of contact details. Private contacts and account records are not bulk-published for this release.
- **Production readiness:** this is an academic project with remaining lint findings and service acceptance work, not a claim of an independently audited production system.

## Project links

- Repository: https://github.com/CodeByHamad/safar-ai-travel-assistant
- Live web application: https://codebyhamad.github.io/safar-ai-travel-assistant/
- Android releases: https://github.com/CodeByHamad/safar-ai-travel-assistant/releases

The existing development history is preserved. Inter is bundled under the [SIL Open Font License](assets/fonts/Inter-OFL.txt). Other services and dependencies retain their respective licenses and terms.
