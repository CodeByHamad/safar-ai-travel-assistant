# Traveler live upgrade — 19 December 2026

## Implemented behavior

- Home rotates provider-uploaded banner images every seven seconds. Banners open the relevant service. Without live provider photos, the screen shows an empty state rather than a stock-photo advertisement.
- Home has a service search field. Search covers live stay, vehicle and package names, locations and provider names.
- **Guide** replaces **AI Planner**. It supports free-text conversation, budget/interests-based planning, live package search, package cards and Save Plan.
- Guide verifies Firebase ID tokens and completed Traveler roles in the Worker. It reads published packages with the traveler's Firestore access, excludes departed/full packages, ranks matches and uses a real Workers AI model. Client-supplied catalogs and system-role messages are rejected.
- Upcoming published agency deals are visible with a start-date label. The inspected deal begins **22 December 2026**; the previous active-only filter hid it. Discounts still respect their valid dates.
- Location pages show an interactive in-app map, address results, GPS/manual starting points, driving routes, distance/duration, route steps and foreground position guidance. Long-press adjusts a destination pin. This flow does not open Google Maps.
- Weather shows real current conditions, hourly forecasts and seven daily forecasts for the matched provider area. The traveler can select another matching place or search another region.
- Contact offers **Call Provider** and **Chat on WhatsApp**, with normalized international numbers. Calling opens the dialer; it does not place a call automatically. WhatsApp targets the provider's number.
- Seeded traveler reviews and fixed service scores are removed. Averages use actual persisted reviews. Guest reviews reuse the existing completed-stay backend. Rental/agency reviews require a completed booking and prevent duplicate reviews or owner edits to original ratings/comments.

## Provider contact consent

The user explicitly chose **not to bulk-publish existing provider contacts**. No bulk migration was applied, and the migration script was removed.

Each provider can open its **Property/Company Profile → Traveler Contact Details**, inspect the confirmation containing its own business number/address and choose **Publish**. Only then is `publicProviderProfiles/{uid}` created. Dashboard/login visits do not publish previously private contacts. Already-published records can be refreshed when the owner updates the business profile. Private account/owner emails are excluded.

A provider that has not published a usable number may show “no valid contact number yet.” That is an intentional consent boundary, not a fabricated WhatsApp destination.

## Services and limits

- Worker APIs: `/v1/guide/chat`, `/v1/travel/places`, `/v1/travel/route`, `/v1/travel/weather`.
- Workers AI model: `@cf/meta/llama-3.1-8b-instruct-fp8-fast`, using the server-side `AI` binding. No model key is in Flutter. Application limits are 20 Guide requests/user/hour and 100 globally/rolling day, plus Cloudflare's quota. [Cloudflare pricing](https://developers.cloudflare.com/workers-ai/platform/pricing/).
- Guide searches up to 1,000 published package records and gives the model ranked matches, reporting incomplete coverage if capped. It does not book, accept payments, browse the web or provide live road-condition guarantees. Booking rechecks price and availability. Chat context is kept on the device; no server chat-history database was added.
- D1 migration `0002_travel_usage.sql` stores disposable usage counters, not chat text, tokens or coordinate histories.
- Maps use cached OpenStreetMap tiles; Nominatim searches are explicit, cached and globally throttled. Routing uses OSRM; weather uses Open-Meteo. These public services suit the university/noncommercial prototype. Commercial launch requires appropriate plans or hosted services. Policies: [OSM tiles](https://operations.osmfoundation.org/policies/tiles/), [Nominatim](https://operations.osmfoundation.org/policies/nominatim/), [OSRM](https://github.com/Project-OSRM/osrm-backend/wiki/Demo-server), [Open-Meteo](https://open-meteo.com/en/docs).
- Provider addresses do not yet have verified GPS pins. Address matching can locate an area instead of a building, so the app asks the traveler to confirm/adjust the pin. Foreground guidance does not include voice prompts, traffic, background navigation or automatic off-route recalculation.
- Only native Android behavior is being built/installed here. Web use requires appropriate Worker CORS origins. The repository has no configured iOS runner.

## Validation evidence

- **192 Firestore emulator checks passed**, including provider-contact privacy, completed rental/trip reviews, duplicate prevention, unauthorized reviews and immutable ratings, plus existing business rules.
- **Five Worker test groups passed**, including auth, trusted catalog grounding, request validation, caching and image-upload regressions.
- **Eleven focused Flutter tests passed** before the final owner-publication UI additions; final checks are recorded below after rerun.
- Real geocoding returned results, routing returned a driving route and Open-Meteo returned seven forecast days.
- A real Workers AI call succeeded. A second real-model probe used administrator **read-only** catalog access, searched the available package and recommended the actual Skardu Adventures price. This is separate from an authenticated end-to-end phone test.
- Source analysis reported no errors; project warnings/informational lints remain. Older full-suite UI failures from the agency stage are not represented as passing here.
- Worker deployment version: `53821c31-1ca4-47fe-a02f-663ef9659fcd`. The D1 migration and Firestore rules deployment completed.

## Build environment recovery

C: reached zero free bytes while Gradle prepared native dependencies. All **38,021 generated cache files (5.31 GB)** were copied to `.build-cache/gradle-caches` on E: and checked by relative path and file size before deleting the original generated cache. `C:\Users\Ahsan\.gradle\caches` is now a junction to that directory. This freed approximately 5.5 GB on C: and preserves normal Flutter/Gradle commands. `.build-cache` is Git-ignored; keep it while the junction points to it. No app data or personal files were removed.

The new location dependency brought in `package_info_plus 10.2.2`, whose Kotlin build script failed with this project's Android setup. It is pinned to **10.1.0**, within the introducing package's `^10.0.0` constraint. This avoids changing the working Firebase/Android plugin configuration. Reassess the pin when upgrading Flutter/Android tooling. [Package changelog](https://pub.dev/packages/package_info_plus/changelog).

Initial builds failed on disk space and that plugin incompatibility. Gradle now uses one worker and in-process Kotlin compilation with a bounded JVM heap to fit this laptop's memory.

## Final build and phone verification

- Final focused Flutter rerun: **11 tests passed**, including the final owner-publication UI changes.
- Final analysis: **0 errors**, with 6 warnings and other informational lints (170 total findings).
- Debug APK built successfully with the configured Worker URL and installed successfully on the connected Infinix X6833B. APK: `build/app/outputs/flutter-apk/app-debug.apk`, built 19 December 2026 at 13:14 local time, 242,676,662 bytes.
- Android initially reported an application-focus timeout during startup while the phone's biometric lock was involved. No Flutter exception was captured. The user subsequently unlocked the app normally and explicitly confirmed **Safar opens and responds**. No biometric controls or phone security settings were bypassed or disabled.
- Individual authenticated Guide conversations, route tracking, weather pages, provider contact publication and completed-booking review submission still need hands-on acceptance testing on the phone. Successful installation and startup do not establish that every production workflow has been verified.
- Existing private contact records were not bulk-published. Each provider must explicitly publish its own contact details from the profile screen.
