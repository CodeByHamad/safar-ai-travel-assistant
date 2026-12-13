# Safar AI Development Progress

## Guest House Owner Stage 1

The Traveler and Guest House Owner share a single observable demo booking repository for the lifetime of a demo session. The app opens as Traveler. Switch roles from Traveler Profile or Owner More. The owner shell keeps Dashboard, Rooms, Bookings, Deals, and More tabs available. Android Back on an owner tab returns to Dashboard. Switching roles preserves the reservation records and tab state.

### Files

- `lib/main.dart` owns the demo session, theme, role selection, and booking repository.
- `lib/features/bookings/booking_model.dart` exposes the shared booking list and status updates.
- `lib/features/traveler/traveler_home.dart` and `lib/features/traveler/traveler_tabs.dart` use the shared repository and expose the demo role switch.
- `lib/features/guest_house_owner/owner_shell.dart` provides the owner tabs, read-only guest house bookings, and the More menu.
- `test/widget_test.dart` covers both roles reading the same demo booking.

### Verification commands

    flutter analyze
    flutter test
    flutter run -d emulator-5554

Submit a guest house request as Traveler. Open Profile, select Guest House Owner (demo), then open Bookings. The owner sees the same reference and pending status. Switch back from More to continue in Traveler.

### Viva

- Why is the repository app-scoped? Both roles read the same booking, and switching screens does not recreate it.
- Why use the existing model? Both roles use the same reservation reference, status, and price snapshot.

### Pending

Stage 2 builds the dashboard and derives its statistics from mock records. Rooms, campaigns, analytics, and operations remain scheduled for later stages. Bookings are currently session-only. No additional packages were required for Stage 1.

## Guest House Owner Stage 2

The dashboard follows the guest-house PDF composition. It shows the property banner, verification and rating, daily operational cards, pooled inventory breakdown, revenue and occupancy, alerts, campaigns, and recent booking activity. Demo owner reservations live in the existing shared repository and stay out of the Traveler's personal bookings list.

### Files and architecture

- `lib/features/guest_house_owner/owner_dashboard.dart` renders the dashboard and its reusable metric cards.
- `lib/features/guest_house_owner/owner_demo_data.dart` derives the dashboard metrics from reservation, room, maintenance, campaign, and rating records.
- `lib/features/guest_house_owner/owner_shell.dart` connects dashboard actions to the owner tabs and later-stage destinations.
- `lib/main.dart` seeds the demo property and shared booking repository.
- `lib/features/bookings/booking_model.dart` stores demo booking event and payment dates and supports owner sample records.
- `test/widget_test.dart` checks inventory, revenue, overdue stays, and shared role behavior.

### Verification commands

    flutter analyze
    flutter test
    flutter run -d emulator-5554

Open Traveler Profile, tap Guest House Owner (demo), and inspect Dashboard. Tap Pending Requests to see the owner bookings list. Submit a new guest house request as Traveler and revisit Dashboard to see the pending count increase.

### Viva

- Why does an overdue stay reduce availability? The guest still physically occupies the room until checkout.
- Why is revenue based on payment dates? A reservation's quoted amount is expected value until a demo payment has been recorded.

### Pending

Stage 3 covers property profiles, room management, and the availability calendar. Dashboard shortcuts for later operations open their labeled destinations while editing, scanning, walk-ins, and campaign publishing await their respective stages. Stage 2 introduces no package dependencies.

## Guest House Owner Stage 3

The Rooms tab follows the PDF's photo-led room cards and supports search, active/inactive filters, room details, editing, local photo selection and ordering, and soft deactivation. The property profile supports editing public information and the cover. The daily, weekly, and monthly calendar reads shared booking and maintenance data. Owners cannot lower inventory below the peak of existing commitments.

- `lib/features/guest_house_owner/owner_rooms.dart` contains room management and the availability calendar.
- `lib/features/guest_house_owner/owner_property.dart` contains the public property profile and editor.
- `lib/features/guest_house_owner/owner_demo_data.dart` provides shared room and property records and computes inventory.
- `lib/features/bookings/booking_model.dart` and `lib/features/bookings/reservation_flow.dart` link bookings to stable property and room IDs and use current room options, capacity, and nightly rates.
- `lib/main.dart`, the owner shell and dashboard, and the Traveler listing and detail screens share property updates in the current demo session.

Run `flutter analyze` and `flutter test`, then `flutter run -d emulator-5554`. Edit a room's nightly price and verify it in the Traveler reservation form. Open Rooms > Calendar and compare the available, reserved, occupied, and maintenance counts for the same date.

Viva question: why use a room ID instead of the room name? An owner can rename a room without breaking its booking history or inventory commitments.

No packages were added. Photo selection uses bundled demo assets. Room and profile changes are in memory. Maintenance editing, owner booking operations, payment expiry, and live promotion eligibility remain scheduled for later stages.

### Numbered rooms and advertisements

New room listings record the room number, category (Standard, Deluxe, Basic), seating capacity, description, selected amenities, nightly rate, and ordered photos. Each numbered listing represents one reservable room. The room number is unique within the property, while its internal ID remains stable when the listing changes. The first image role is advertisement and supplies the Traveler card; up to four detail images appear only in the room gallery.

For the future database, store one room record under its property with `id`, `roomNumber`, `category`, `capacity`, `description`, `amenityIds`, `nightlyPricePkr`, `active`, `advertisementPhotoId`, and an ordered list of `detailPhotoIds`. A media record should carry the property and room IDs, storage reference, display order, and image role. Reservations refer to the stable room ID and keep the quoted rate as a snapshot. The existing pooled records and newly numbered rooms coexist in the demo.

The Android system picker copies photos to the app cache for the current demo. There is no cloud upload or persisted listing data in this stage.

## Guest House Owner Stage 4

The Bookings tab follows the PDF's operations layout. It separates Requests, Upcoming, In-house, Completed, and Cancelled records, with status, room type, date, and overdue filters. A booking detail screen shows the guest, dates, room quantity, price snapshot, policies, and available timeline events.

- `lib/features/guest_house_owner/owner_bookings.dart` implements the operations dashboard and owner decisions.
- `lib/features/bookings/booking_model.dart` stores approval, rejection, and expiry on the shared reservation. It schedules expiry from the original deadline.
- `lib/features/guest_house_owner/owner_demo_data.dart` checks capacity and available inventory across the stay before accepting.
- `lib/features/bookings/reservation_flow.dart` records the guest count and reuses the same availability calculation.
- `lib/features/traveler/traveler_tabs.dart` and `lib/features/traveler/traveler_home.dart` show the deadline, rejection reason, simulated checkout, and booking notifications.

Run `flutter analyze` and `flutter test`, then `flutter run -d emulator-5554`. Submit a guest-house reservation as Traveler, switch to the owner, and accept it from **Bookings → Requests → Review Request**. Switch back to Traveler, open Bookings, and simulate payment. The owner sees the same booking as confirmed and paid under Upcoming. A rejected booking displays its reason to the traveler, and an unpaid request expires after 30 minutes.

Viva question: why is payment expiry stored as a timestamp? Opening a different screen or switching roles must not renew the hold.

No new packages. Bookings and notifications are still demo data in memory. Walk-ins, check-in and checkout actions, and QR verification follow in Stage 5. Contact Traveler opens the reservation reference because demo traveler records do not yet include phone or email.

### Room management refinements

Manage Room now gives Manage Availability and Edit Room dedicated buttons. The add and edit workflows share one form, and edit preloads room details, amenities, photos, and price. Existing pooled room types keep their inventory quantity, bed configuration, and policies when edited through the same Add Room layout. Availability and listing activation stay on Manage Room. Saving retains the room ID and committed reservations. Room reservation cards group guest identity, room and guest counts, booking source, and scheduled and recorded check-in and check-out times.

## Guest House Owner Stage 5

The owner dashboard now opens walk-in registration and the booking scanner. The Rooms tab opens maintenance management. A confirmed, paid guest-house booking has a unique demo QR pass containing only its booking reference. Owners can also verify that reference manually. Check-in and checkout require confirmation and update the existing reservation. Checkout releases the occupied inventory and makes the traveler eligible to leave one review.

- `lib/features/guest_house_owner/owner_front_desk.dart` provides walk-in registration and scanning or manual reference entry.
- `lib/features/guest_house_owner/owner_stay_actions.dart` handles the confirmation dialogs for check-in, checkout, and cash received.
- `lib/features/guest_house_owner/owner_maintenance.dart` provides maintenance block creation, editing, and completion.
- `lib/features/guest_house_owner/owner_demo_data.dart` checks room capacity and availability before check-in or maintenance changes.
- `lib/features/bookings/booking_model.dart` owns verification, operational timestamps, walk-in source and payment arrangement, and review eligibility.
- `lib/features/bookings/booking_pass.dart` renders a unique demo pass with QR Flutter. The Android scanner uses Mobile Scanner and asks for camera access when opened.
- `test/widget_test.dart` covers duplicate check-in, checkout releases, review eligibility, and maintenance conflicts.

Run `flutter pub get`, `flutter analyze`, and `flutter test`, then `flutter run -d emulator-5554`. To try the full flow, accept and pay a guest-house reservation starting today. Copy its reference from the Traveler Booking Pass, switch to the owner role, and use Dashboard > Scan Booking QR > Verify Reference. Confirm check-in, then check out from Owner Bookings > In-house. The same reference should show Completed in Traveler Bookings.

Viva question: why does QR scanning still ask for confirmation? A readable code identifies a booking; the repository checks property, payment, date, and prior use, and the operator explicitly authorizes the check-in.

Dependencies: `qr_flutter 4.1.0` and `mobile_scanner 7.5.0`. Demo data remains in memory. Camera access depends on the emulator or device; manual verification uses the same rules. Checkout charges are recorded as demo adjustments. Stage 6 covers publishing and sharing eligible promotions across roles.

Android build note: `android/gradle.properties` disables Kotlin incremental compilation because the Windows project and scanner plugin cache are on different drives. This avoids the Kotlin path-relativization failure when compiling the scanner dependency.

## Stage 6 — Guest house promotions

- Owners can create, preview, edit, publish, and unpublish offers from Deals. Save as Draft to remove an offer from Traveler Home. Published campaigns appear as Scheduled, Active, or Expired based on their dates.
- Campaigns support percentage and fixed PKR discounts per room-night, banner photos, room restrictions, eligible stay dates, minimum nights and rooms, redemption limits, and terms. The deal details show usage, paid bookings, and their total discount.
- Traveler Home displays active offers from the same demo property. View Offer shows eligible room rates and opens booking for a selected room. The booking review applies the largest eligible discount without stacking. The quote records the campaign and savings when submitted, so editing the campaign preserves existing booking prices.
- Walk-ins use the same promotion rules. Discounts are applied before the existing demo tax and fee calculation.

To try it, open **Guest House Owner → Deals → Create Deal**, enter a title and description, and publish an offer. Switch back to **Traveler → Home → Deals → View Offer** and choose an eligible stay. Review the discount before submitting. Edit or unpublish the offer as the owner and check the price on the existing booking.

Campaigns and bookings use the shared in-memory demo data. They reset when the app process restarts.

## Stage 7 — Receptionists, reviews, and activity history

- **More → Staff management** creates local receptionist accounts with an assigned property and a fixed permission set. Staff profiles show their status, permissions, and account activity. Owners can disable, re-enable, or remove accounts. Disabled and removed accounts fail the simulated permission check.
- **More → Customer reviews** shows verified reviews from completed bookings with an average, rating distribution, and rating and room type filters. Owners can respond or flag a review for simulated moderation. Travelers can read the business response in their booking.
- **More → Activity history** shows staff changes, booking decisions, check-ins, checkouts, walk-ins, room price changes, maintenance creation, and deal publication with timestamps and demo actor IDs.

The staff accounts and moderation flags are in-memory demo records. Stage 8 covers owner notifications and business analytics.

## Stage 8 — Analytics, notifications, and settings

- **Owner → More → Business analytics** and the dashboard's **View analytics** action open the same report. Date chips and a custom date picker filter the cards and charts. Tap or drag a trend chart to inspect a day, switch between revenue, bookings, and occupancy, or use the arrow controls. Room and campaign comparisons have their own filters.
- Analytics use shared reservation records. The report separates payments received, confirmed booking value, completed paid stays, and payments still due. Occupancy uses recorded check-in and checkout dates with current room counts and maintenance blocks. The demo has no refund transactions.
- The dashboard bell and **More → Notifications** show booking and payment updates, cancellations, arrival and checkout reminders, maintenance completion, deal expiry, and verified reviews. An unread filter, badge, and mark-all-as-read action share the same read state. Notification cards open their related screens.
- **More → Account settings** saves the demo owner's display name and email, changes the existing app theme, and manages which alert categories appear. These settings and notification read states are stored in the demo session. No push notification service is connected.

Stage 9 covers full integration testing, UI consistency, and bug fixes.

## Receptionist frontend — Stage 1 assessment

`lib/main.dart` creates one `DemoProperty` and one `DemoBookingRepository` for both current roles. Role switching preserves them. The existing role selector distinguishes Traveler and Owner with a boolean. Staff records already carry a property ID and an enabled flag. The staff permission helper currently uses enum ordering, and operational repository methods have no receptionist session guard. Check-in and checkout accept an actor ID. Booking decisions and walk-in registration still need staff attribution.

### Reuse plan

| Existing code | Receptionist use |
| --- | --- |
| `owner_bookings.dart`, `owner_stay_actions.dart` | Booking lists, detail cards, decisions and stay actions. Restrict views and actions by permission and hide owner financial summaries. |
| `owner_front_desk.dart` | QR scanner, manual ticket entry and walk-in form. Keep ticket validation, booking lifecycle and inventory checks in the existing domain logic. |
| `owner_rooms.dart`, `DemoProperty.inventory` | Read-only room and date availability, with overdue guests counted as physically occupying rooms until checkout. |
| `owner_notifications.dart`, `owner_activity.dart`, `owner_staff.dart` | Reuse alert presentation and activity cards. Scope alerts to operational events and personal activity to the employee. Show those same events in the owner's staff history. |
| `safar_theme.dart` and the existing Android photo picker | Consistent Material 3 light and dark themes, touch targets, and employee photo selection. |

### Authorization and repository changes

- Replace the owner-mode flag with an explicit demo role and selected employee ID. Keep receptionist entry in the development-only account picker and preserve the shared property and booking instances when switching roles. Public registration remains unchanged.
- Define allowed permissions explicitly. A conservative, default-deny check resolves the current employee and their assigned property before any receptionist route, read, or operation. Distinguish active, disabled, removed, and wrong-property membership. Recheck permissions when a dialog or asynchronous scanner operation completes.
- Give receptionist screens a narrow property-scoped operations API. Guard the shared repository entry points used for booking decisions, check-in, checkout, QR lookup, and walk-ins. Make prohibited price, inventory, maintenance, staff, campaign, refund, and financial operations unavailable to receptionist sessions. Direct tests will exercise repository enforcement and cross-property access.
- Attribute successful operations and verification outcomes to immutable employee IDs in shared activity data. Preserve historical events when an account is removed. Reuse the existing booking availability checks, references, payments, and traveler status updates.

### Screen inventory and implementation order

1. **Assessment.** Review architecture, permission gaps, and reusable paths.
2. **Permissions and routing.** Centralize membership and permission checks. Add development-only entry for an active employee. Cover disabled, removed, and wrong-property accounts with tests.
3. **Shell and dashboard.** Build Dashboard, Bookings, Scan QR, Rooms and Profile tabs. Highlight Scan QR and add quick links for today's arrivals and departures, pending requests, current guests, overdue stays, walk-ins and notifications.
4. **Bookings.** Adapt lists, detail, accept, reject and operational contact actions.
5. **Verification and stay operations.** Adapt QR and manual verification, check-in, and checkout.
6. **Rooms and walk-ins.** Add read-only availability, walk-in registration, and overdue guest handling.
7. **Employee tools.** Add operational notifications, personal history, profile photo and contact editing, preferences, and logout.
8. **Account revocation UX.** Handle accounts disabled or removed while the employee is already signed in, including open detail pages and dialogs.
9. **Integration testing.** Verify Traveler, Owner, and Receptionist see consistent booking state and enforce access restrictions in repository tests.
10. **UI review.** Verify Android navigation and light and dark layouts, then resolve defects.

No new dependency is planned. The existing scanner, QR pass generator, Android photo picker, and Flutter widgets cover the proposed scope. Sessions, permission checks, and payment arrangements are local simulations. Backend enforcement belongs to the backend phase.

## Receptionist frontend — Stages 2 and 3

- `lib/main.dart`, `owner_shell.dart`, and `reception_picker.dart` add the development-only employee selector under **Guest House Owner → More → Switch to Receptionist (demo)**. Amina Karim is the active account for Hunza Valley Guest House. Bilal Noor is disabled, and Sara Ali is assigned to another demonstration property. Changing roles preserves the property and booking repository.
- `owner_operations.dart`, `owner_demo_data.dart`, and `reception_desk.dart` define explicit permissions and validate live property membership for reads and booking decisions. The receptionist operations API exposes property-scoped data and preserves staff attribution on decisions. `booking_model.dart` records the acting employee, and `owner_activity.dart` and `owner_staff.dart` preserve shared audit history.
- `reception_shell.dart` provides the themed front desk, booking queues, room availability summary, elevated Scan QR tab, and read-only employee profile. The dashboard uses shared inventory and booking data for current counts. Booking actions, camera verification, walk-in registration, notifications, and profile editing are scheduled in later stages.
- `test/widget_test.dart` covers blocked accounts, scoped booking decisions, audit retention, and opening the receptionist dashboard.

PowerShell verification

```powershell
flutter analyze --no-pub
flutter test --no-pub
flutter run -d emulator-5554
```

Expected result: Only Amina can open the receptionist dashboard from the three supplied demo accounts. Dashboard queue and inventory counts reflect the shared bookings. Local permission checks are simulated. Stage 4 adapts booking details and request management for the receptionist.

Viva questions: How does the app check property membership on an already open screen? Why is the receptionist operations API narrower than the owner repository?

## Receptionist frontend — Stage 4

- `reception_shell.dart` adds searchable booking queues and filters for room, status, source, payment, and overlapping stay dates. Booking cards open details with the selected guest, stay dates, and operational status.
- `owner_bookings.dart` reuses the existing booking detail and timeline for staff. Receptionists can see the quoted price, promotion, policy, and available rooms, and can accept or reject pending requests. A rejection requires a reason. Staff actions update the shared booking and appear in the traveler and owner workflows.
- `reception_desk.dart` checks live staff membership for booking access and uses the shared availability engine. Accepted requests hold inventory during the demo payment window. The existing booking status checks prevent duplicate decisions. `test/widget_test.dart` exercises the receptionist search and approval flow.

PowerShell verification

```powershell
flutter analyze --no-pub
flutter test --no-pub
flutter run -d emulator-5554
```

Expected result: In Amina Karim's receptionist demo, select Pending and open a request. Approval changes it to Awaiting payment and displays the payment deadline. Rejection records the supplied reason. Guest contact is available only when the shared booking stores contact data. QR verification and stay actions are Stage 5.

Viva questions: Why is availability checked again at the time of approval? How does one shared booking record keep the traveler, owner, and receptionist views synchronized?

## Premium UI and motion — Stage 1

- `lib/core/theme/safar_theme.dart` refines the Material 3 light and dark palettes, preserves the existing font family, and sets a shared visual hierarchy for headings, cards, buttons, fields, chips, and navigation. These defaults apply to all roles because Safar uses one application theme.
- `lib/core/theme/safar_tokens.dart` adds shared spacing, corner radii, semantic status colors, and named motion durations and curves. The owner inventory legend now uses semantic colors in both themes. The motion tokens prepare the reusable animated components in Stage 2.
- The audit identified repetitive card treatments, inconsistent control styling, and different owner and receptionist dashboard layouts. Shared dashboard composition and role-aware motion remain scheduled for later stages.

Verification uses `flutter analyze --no-pub`, `flutter test --no-pub`, and a Pixel 7 preview. The theme upgrade introduces no new packages or booking behavior changes.

### Guest House Owner dashboard redesign

- The owner overview uses the current property photo, a compact operational priorities list, and direct scanner and walk-in actions. The overdue and pending alerts open their corresponding booking queues.
- A reduced-motion-aware occupancy ring and labelled inventory bar use the existing room counts. Today’s horizontal schedule opens individual booking details. Monthly performance links to the existing report, with campaigns and recent activity lower on the screen.
- The new composition is applied to the owner dashboard.

### Role navigation update

The standalone Receptionist interface and the demo role switch were removed. Safar opens the Traveler and Guest House Owner interfaces. Owners still manage receptionists under **More → Staff management**, and staff permission checks and booking attribution remain available in the shared logic.

### Individual room setup

The first save under **Guest House Owner → More → Property profile → Edit Business Profile** asks for the total number of guest rooms and opens **Room setup**. The setup counts individual rooms and uses the existing editor for room number, photos, description, amenities, and nightly rate. The seeded shared room pools remain separate demo inventory. Individual room listings use the same booking and availability model as walk-ins and online reservations. Live backend storage and migration of demo inventory are deferred until the frontend is complete.
