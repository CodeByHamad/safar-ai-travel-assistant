# Travel Agency backend

Implemented on 19 December 2026. Existing screens and routes are retained.

## Data and lifecycle

- `users/{uid}` and `businessProfiles/{uid}` retain the existing authentication and registration schema. The business role is `travelAgency`.
- `businessProfiles/{uid}/packages/{id}` stores package details, departure/return timestamps, price, capacity, reserved seats, inclusions, one advertisement image and up to four supporting images. Published packages supply the traveler catalog; drafts and archived listings remain private.
- `businessProfiles/{uid}/agencyDeals/{id}` stores dates, eligible packages, fixed/percentage discount, minimum travelers, redemption limit, supporting images and publication/end state. Approved redemptions use a transaction counter. Ending a deal retains its history.
- `agencyBookings/{id}` is shared between the owning agency and the booking traveler. Walk-in bookings have no traveler UID and are private to the agency. Records include immutable customer, package, schedule and price snapshots.
- `businessProfiles/{uid}/agencySettings/company` stores company/contact settings, payment account/QR and notification preferences. Profile contact changes also update the existing business profile.
- `businessProfiles/{uid}/agencyNotifications/{id}` stores booking event history and read state. IDs combine booking reference and status to avoid duplicate notifications when a subscription reconnects. The UI loads the most recent 300 records.

Signed-in agencies replace the preview fixtures with Firestore subscriptions. Preview fixtures are not uploaded to production.

Online requests begin `pending` without holding seats. Agency approval changes them to `awaitingPayment` and atomically reserves seats. Owner payment verification changes them to `confirmed`; only then can the traveler generate the booking slip/QR. Completed trips and cancellations release held seats atomically. A completed trip cannot be recorded before its return date. Pending requests do not guarantee seats; approval rechecks capacity.

Walk-ins require verified advance receipt. Saving the confirmed booking and reserving its seats happen together before opening its receipt. The existing Android PDF download implementation is reused. Receipts use original booking snapshots rather than subsequently edited package prices.

Packages with held seats cannot be archived or rescheduled until their reservations have been resolved. Package removal archives the listing rather than deleting booking history.

## Images

The existing authenticated Cloudflare/ImageKit proxy now supports agency package, deal and payment-setting images. The Worker verifies a Firebase ID token and the owner's completed `travelAgency` user/business profiles. The authenticated UID determines the storage folder; the client cannot select another owner's folder. The existing JPEG/PNG/WebP checks, 5 MB limit and server-side ImageKit metadata verification are reused.

Build/run with:

```powershell
flutter run -d 102752538O022416 --dart-define=SAFAR_IMAGE_WORKER_URL=https://safar-imagekit-auth-staging.malikhammad3889.workers.dev
```

## Validation

- Firestore emulator: **174 allowed/denied checks passed** across Guest House, Rental Company and Travel Agency. The agency suite covers 60 checks, including ownership, private drafts/settings, catalog/deal queries, price/discount/payment tampering, atomic seat holds, cancellation/completion release and capacity enforcement.
- Worker: **2 test groups passed**, including valid agency upload slots, role denial, token checks, metadata verification and existing provider upload regressions.
- Focused Flutter agency/receipt tests: **6 passed**.
- Full Flutter suite: **33 passed, 5 failed**. Failures are older screen expectations for vehicle specifications, room gallery labels, edited room price visibility, rental detail navigation and the demo scheduled-tour form. Full output: `build/agency_flutter_test.log`.
- Flutter analysis: **0 errors; 7 warnings and 138 informational findings** across the project. Output: `build/agency_analyze.log`.
- Debug APK built successfully with the image Worker URL. Output: `build/agency_apk_build.log`.

Firestore rules/indexes were deployed to `safar-travel-assistant` after emulator validation. The agency deal and package catalog indexes were subsequently checked through the Firestore Admin API and are **READY**. The image Worker was deployed as version `1fa31bbb-4e34-4105-8abe-3e96ba573248`; live unauthenticated agency upload requests returned 401, and an invalid fifth supporting-image slot returned 404. These probes did not upload files.

The debug APK was installed successfully on connected Infinix device `102752538O022416`. Safar was launched; the inspected startup log contained no Flutter/Android runtime exception. This startup check is not a real-account end-to-end acceptance test.

Emulator scripts use a `demo-` Firebase project and do not create production fixtures. The agency completion test uses an emulator administrator fixture solely to simulate a departure ending.

## Remaining limitations / acceptance checks

1. Real Easypaisa/JazzCash checkout, settlement, webhooks, automatic refunds and reconciliation remain unavailable without merchant/API integration. Owner confirmation is a development/manual workflow and does not prove a gateway transaction occurred.
2. Firebase/Firestore and ImageKit behavior has not been exercised end-to-end using two real agency/traveler accounts in this change. On the phone, create a package with photos, restart/sign in again, request it as a traveler, approve it as the agency and confirm that both interfaces update. Verify a walk-in slip downloads to Android Downloads.
3. In-app booking notifications are materialized while the agency session observes booking records. There is no trusted background delivery, push notification service, scheduled departure reminders or automatic seat-hold expiry. Notification preference values persist; storing a reminder preference does not schedule a reminder.
4. Agency service reviews/ratings in the traveler frontend are not yet a persistent verified-stay review system. The agency banner no longer displays the former fictitious 4.8/124-review claim.
5. Image replacement persists the new URLs, but automatic removal of abandoned/replaced ImageKit files is not implemented. Upload failures before a Firestore commit can leave orphaned files. No Firebase Storage changes are required for these ImageKit routes.
6. Deals are revalidated when an online booking is approved. A pending request can lose eligibility if the deal expires, is ended or reaches its redemption limit; the owner gets an error instead of an invalid discounted confirmation. Counters track consumed approved/walk-in redemptions and are not decremented by cancellation. The older UI's redemption summary counts non-cancelled bookings and can differ from this historical counter.
7. Existing account-setting email fields update contact information, not the Firebase Authentication login email. Automated refunds and paid-booking cancellation reconciliation need a later payment workflow.
8. Company name/contact changes reach newly saved package snapshots; already published package metadata is refreshed when those packages are saved again.

## Principal implementation files

- `lib/features/travel_agency/travel_agency_firestore_repository.dart`: owner persistence, images, transactions and model decoding.
- `lib/features/travel_agency/travel_agency_repository.dart`: existing UI adapter, subscriptions and persisted mutations.
- `lib/features/bookings/firestore_agency_booking_repository.dart`: traveler submissions, live booking retrieval and cancellation.
- `lib/features/traveler/agency_directory_repository.dart`: published agency package catalog.
- `lib/features/traveler/traveler_offer_repository.dart`: published agency deals.
- `lib/main.dart`: authenticated session attachment and subscription cleanup.
- `lib/features/bookings/reservation_flow.dart`: actual agency departure, capacity and discount selection.
- `firestore.rules`, `firestore.indexes.json`: authorization and traveler catalog indexes.
- `worker/src/index.mjs`, `worker/src/firebase.mjs`: authenticated agency photo routes.
- `test/agency_firestore_rules_test.js`, `test/travel_agency_backend_test.dart`, `worker/test/registration-cover.test.mjs`: backend/security checks.
