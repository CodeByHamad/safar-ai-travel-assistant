# Safar - Travel Assistant

A Flutter travel app connecting travelers with guest houses, rental companies and travel agencies. A Mobile Computing university project using Firebase Authentication, Cloud Firestore and Cloudflare Workers.

- **Live web app:** https://codebyhamad.github.io/safar-ai-travel-assistant/
- **Android APK release:** https://github.com/CodeByHamad/safar-ai-travel-assistant/releases/tag/v1.0.0
- **Repository:** https://github.com/CodeByHamad/safar-ai-travel-assistant
- **UI branch:** https://github.com/CodeByHamad/safar-ai-travel-assistant/tree/feature-ui

## Features

| Role | Main workflows |
| --- | --- |
| Traveler | Search stays, vehicles and packages; booking requests/status; deals; completed-booking reviews; Guide; maps and weather |
| Guest House | Rooms/images, maintenance, deals, invitations, reservations, stays, walk-ins and receipts |
| Rental Company | Fleet/images, availability, campaigns, rentals, walk-ins and receipts |
| Travel Agency | Packages/images, deals, trip bookings, guest lists, departures, walk-ins and receipts |

Email/password supports all roles. Google sign-in supports Travelers. Apple code requires external configuration. Forgot Password sends Firebase reset-email links.

## Responsive design and profile editing

Laptop browsers use a persistent sidebar; smaller browser windows use a menu drawer. Android uses a floating glass tab bar, Cupertino-style search and Inter typography with Safar's teal identity. Intro text is centered and Replay Intro is removed.

Traveler profiles support saved names, contact phone numbers and profile photos. Email changes require Firebase verification and, when required, recent sign-in. No passwords are stored in Firestore. The Guest House Owner demo shortcut is removed from the Traveler profile.

| Laptop home | Profile editor |
| --- | --- |
| ![Laptop sidebar](docs/screenshots/traveler-desktop.png) | ![Profile editor with sample data](docs/screenshots/edit-profile-desktop.png) |

| Centered intro on mobile | Centered intro on desktop |
| --- | --- |
| ![Mobile intro](docs/screenshots/intro-mobile.png) | ![Desktop intro](docs/screenshots/intro-desktop.png) |

See [implementation and verification](docs/premium_responsive_upgrade.md). Inter is bundled under the [SIL Open Font License](assets/fonts/Inter-OFL.txt), with no runtime font download.

## Screenshots

Actual browser screenshots. Dashboard screenshots use the explicitly selectable **Explore demo** mode and sample data, not live customer bookings.

The `feature-ui` change adds a branded browser loading screen, visible progress, reduced-motion support and a retry action. It waits for Flutter's first frame before revealing the app.

![Safar browser launch screen](docs/screenshots/web-launch.png)

| Role selection | Traveler login |
| --- | --- |
| ![Role selection](docs/screenshots/role-selection.png) | ![Traveler login](docs/screenshots/traveler-login.png) |

| Traveler | Guest House |
| --- | --- |
| ![Traveler demo](docs/screenshots/traveler-home.png) | ![Guest house demo](docs/screenshots/guest-house-dashboard.png) |

| Rental Company | Travel Agency |
| --- | --- |
| ![Rental demo](docs/screenshots/rental-dashboard.png) | ![Agency demo](docs/screenshots/agency-dashboard.png) |

## Architecture

Flutter/Dart and Material UI; Firebase Auth/Firestore; authenticated Cloudflare Worker/ImageKit uploads; Workers AI Guide; OpenStreetMap/Flutter Map, Nominatim, OSRM and Open-Meteo. Android platform channels have browser adapters for photos, contact actions and PDF downloads.

```text
lib/core/                 Theme, widgets and platform adapters
lib/features/auth/        Authentication and user/business profiles
lib/features/traveler/    Search, details, Guide, maps and weather
lib/features/bookings/    Reservations, repositories and receipts
lib/features/guest_house_owner/
lib/features/rental_company/
lib/features/travel_agency/
web/                      Browser runner
worker/                   Backend source, migrations and tests
test/                     Flutter and security-rule tests
docs/                     Setup, verification and screenshots
```

## Run locally

Use **Flutter 3.47.3 / Dart 3.13.3**, Chrome for web and a configured Android SDK for Android.

```bash
flutter pub get
flutter devices
flutter run -d DEVICE_ID --dart-define=SAFAR_IMAGE_WORKER_URL=https://safar-imagekit-auth-staging.malikhammad3889.workers.dev
```

Replace `DEVICE_ID` with your connected phone. For web:

```bash
flutter run -d chrome --web-port=7357 --dart-define=SAFAR_IMAGE_WORKER_URL=https://safar-imagekit-auth-staging.malikhammad3889.workers.dev
```

Additional deployment hosts must be explicitly allowed by Firebase Authentication and Worker CORS. Local port 7357 and the Pages origin are configured. Deployed camera/GPS requires HTTPS and permission.

### Backend setup

Firebase project: `safar-travel-assistant`; Android package: `com.example.safar_ai`. Public client configuration is in `lib/firebase_options.dart` and `android/app/google-services.json`. Access still requires authentication and security rules. For independent development, use your own Firebase project, generate FlutterFire configuration, enable providers, register the Android signing SHA-1 and review/deploy the supplied rules.

See [Worker setup](worker/README.md), [social sign-in setup](docs/authentication_social_setup.md), and [traveler feature notes](docs/traveler_live_upgrade.md). Keep private ImageKit credentials in Cloudflare secrets. Do not commit private credentials, local deployment state or signing keys. Firebase client API keys are public identifiers, not administrator credentials.

## Build and deployment

[Pages workflow](.github/workflows/pages.yml) tests and deploys web on pushes to `main` or manual dispatch. The `feature-ui` branch contains the browser launch-screen improvement.

```bash
flutter build web --release --base-href=/safar-ai-travel-assistant/ --dart-define=SAFAR_IMAGE_WORKER_URL=https://safar-imagekit-auth-staging.malikhammad3889.workers.dev
flutter build apk --release --dart-define=SAFAR_IMAGE_WORKER_URL=https://safar-imagekit-auth-staging.malikhammad3889.workers.dev
```

Outputs: `build/web/` and `build/app/outputs/flutter-apk/app-release.apk`. The university APK uses the project's development signing configuration, not a Play Store production key. Different signing certificates must be registered for Google login; replacing an app with a differently signed APK can require uninstalling it and losing local data.

## Verification

```bash
flutter analyze
flutter test test/premium_profile_test.dart test/premium_intro_test.dart test/premium_dashboard_test.dart test/authentication_upgrade_test.dart test/social_navigation_test.dart test/web_platform_test.dart test/traveler_live_features_test.dart test/travel_agency_backend_test.dart test/traveler_booking_slip_test.dart
node --test worker/test/registration-cover.test.mjs worker/test/travel.test.mjs
```

CI runs the focused suite above. Older UI tests also exist; passing focused tests does not claim every historical test passes. Security-rule tests require local emulators. Automated tests do not prove actual Google account access or reset-email delivery.

## Known limitations

- No connected payment gateway or real in-app Easypaisa/JazzCash transfer. Development/manual confirmation remains.
- Apple authentication requires Apple Developer/Firebase setup. No native iPhone runner is configured.
- Real authentication, uploads and booking operations need hands-on account acceptance testing.
- Staff invitations alone do not grant authenticated staff access. Push delivery is not configured.
- Provider contact publication is owner-controlled; private records are not bulk-published.
- Guide/travel APIs depend on external services and quotas. Provider GPS pins are not verified building-level coordinates. Routing has no traffic, voice or background navigation.
- Browser downloads follow browser settings. Calling needs a compatible dialer. Camera/GPS needs permission.
- This is an academic prototype with remaining lint findings and production acceptance work.

## Lab submission

1. Repository: https://github.com/CodeByHamad/safar-ai-travel-assistant
2. Live app: https://codebyhamad.github.io/safar-ai-travel-assistant/
3. APK release: https://github.com/CodeByHamad/safar-ai-travel-assistant/releases/tag/v1.0.0

Inspect the commit history and `feature-ui` branch for the meaningful commits and UI change.
