import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar_ai/main.dart';
import 'package:safar_ai/features/bookings/reservation_flow.dart';
import 'package:safar_ai/features/guest_house_owner/owner_demo_data.dart';
import 'package:safar_ai/features/guest_house_owner/owner_analytics.dart';
import 'package:safar_ai/features/guest_house_owner/owner_business_stats.dart';
import 'package:safar_ai/features/guest_house_owner/owner_notifications.dart';
import 'package:safar_ai/features/guest_house_owner/owner_operations.dart';
import 'package:safar_ai/features/guest_house_owner/property_deal.dart';
import 'package:safar_ai/features/receptionist/reception_desk.dart';
import 'package:safar_ai/features/traveler/traveler_home.dart';
import 'package:safar_ai/features/traveler/traveler_tabs.dart';

void main() {
  test('Reception desk rejects inactive and foreign access at the shared booking boundary', () {
    final property = DemoProperty(
      today: DateUtils.dateOnly(DateTime.now()),
      seedReceptionists: true,
    );
    final repository = DemoBookingRepository(
      ownerSamples: property.seedBookings(),
    );
    addTearDown(property.dispose);
    addTearDown(repository.dispose);
    final booking = property
        .bookings(repository)
        .firstWhere((item) => item.status == DemoBookingStatus.pending);
    final active = ReceptionDesk(property, repository, 'demo-reception-active');
    final disabled = ReceptionDesk(
      property,
      repository,
      'demo-reception-disabled',
    );
    final foreign = ReceptionDesk(property, repository, 'demo-reception-other');
    expect(active.bookings, contains(booking));
    expect(active.can(ReceptionPermission.prices), isFalse);
    expect(active.can(ReceptionPermission.finances), isFalse);
    expect(disabled.reject(booking, 'No capacity'), isFalse);
    expect(foreign.bookings, isEmpty);
    expect(foreign.accept(booking), isFalse);
    expect(active.reject(booking, 'No capacity'), isTrue);
    expect(booking.rejectedBy, active.staffId);
    expect(property.events.single.actor, active.staffId);
    property.removeReceptionist(active.staffId);
    expect(active.access, ReceptionAccess.removed);
    expect(active.bookings, isEmpty);
    expect(
      property.events.any((event) => event.actor == active.staffId),
      isTrue,
    );
  });

  testWidgets(
    'Owner demo opens only an active assigned receptionist dashboard',
    (tester) async {
      await tester.pumpWidget(const SafarApp());
      Future<void> tapLabel(String label) async {
        final finder = find.text(label);
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tapLabel('Profile');
      await tapLabel('Guest House Owner (demo)');
      await tapLabel('More');
      await tapLabel('Switch to Receptionist (demo)');
      expect(
        tester
            .widget<ListTile>(find.widgetWithText(ListTile, 'Bilal Noor'))
            .enabled,
        isFalse,
      );
      expect(
        tester
            .widget<ListTile>(find.widgetWithText(ListTile, 'Sara Ali'))
            .enabled,
        isFalse,
      );
      await tapLabel('Amina Karim');
      expect(find.text('Front desk'), findsOneWidget);
      expect(find.text('Scan QR'), findsOneWidget);
      expect(find.text('Business analytics'), findsNothing);
    },
  );
  test('Business totals use payment dates and notifications honor read and mute state', () {
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    final property = DemoProperty(today: today);
    final repository = DemoBookingRepository();
    addTearDown(property.dispose);
    addTearDown(repository.dispose);
    final booking = repository.submit(property.seedBookings().first.details!);
    final range = DateTimeRange(start: today, end: today);
    expect(repository.acceptStay(booking, hasAvailability: () => true), isTrue);
    var stats = OwnerBusinessStats(property, repository, range, now);
    expect(stats.pending, booking.total);
    expect(stats.revenue, 0);
    repository.updateStatus(booking, DemoBookingStatus.confirmed);
    stats = OwnerBusinessStats(property, repository, range, now);
    expect(stats.revenue, booking.total);
    expect(stats.completed, 0);
    expect(stats.daily.single.revenue, booking.total);
    expect(stats.online, 1);
    final alerts = ownerAlerts(property, repository, now);
    final paid = alerts.singleWhere(
      (alert) => alert.title == 'Payment confirmed',
    );
    property.readAlerts([paid.id]);
    expect(property.isAlertRead(paid.id), isTrue);
    property.setAlertsEnabled(OwnerAlertTopic.bookings, false);
    expect(
      ownerAlerts(
        property,
        repository,
        now,
      ).any((alert) => alert.id == paid.id),
      isFalse,
    );
  });

  testWidgets('Owner analytics changes date range and chart series', (
    tester,
  ) async {
    final property = DemoProperty(today: DateUtils.dateOnly(DateTime.now()));
    final repository = DemoBookingRepository(
      ownerSamples: property.seedBookings(),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: OwnerAnalytics(property: property, repository: repository),
      ),
    );
    await tester.tap(find.widgetWithText(ChoiceChip, 'Today'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Today'))
          .selected,
      isTrue,
    );
    final occupancy = find.widgetWithText(ChoiceChip, 'Occupancy');
    await tester.scrollUntilVisible(
      occupancy,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(occupancy);
    await tester.pumpAndSettle();
    expect(tester.widget<ChoiceChip>(occupancy).selected, isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    repository.dispose();
    property.dispose();
  });
  test(
    'Receptionist permissions follow account status and retain an audit trail',
    () {
      final property = DemoProperty(today: DateUtils.dateOnly(DateTime.now()));
      addTearDown(property.dispose);
      expect(
        property.addReceptionist('Amina', 'amina@example.com', ''),
        isTrue,
      );
      expect(
        property.addReceptionist('Duplicate', 'AMINA@example.com', ''),
        isFalse,
      );
      final id = property.staff.single.id;
      expect(property.receptionistCan(id, ReceptionPermission.checkIn), isTrue);
      expect(property.receptionistCan(id, ReceptionPermission.prices), isFalse);
      property.setReceptionistEnabled(id, false);
      expect(
        property.receptionistCan(id, ReceptionPermission.checkIn),
        isFalse,
      );
      property.setReceptionistEnabled(id, true);
      expect(property.receptionistCan(id, ReceptionPermission.checkIn), isTrue);
      property.removeReceptionist(id);
      expect(
        property.receptionistCan(id, ReceptionPermission.checkIn),
        isFalse,
      );
      expect(property.events.map((event) => event.staffId), [id, id, id, id]);
    },
  );
  testWidgets('Owner publishes a deal that opens from Traveler Home', (
    tester,
  ) async {
    await tester.pumpWidget(const SafarApp());
    Future<void> tapText(String label) async {
      final target = find.text(label);
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tapText('Profile');
    await tapText('Guest House Owner (demo)');
    await tapText('Deals');
    await tapText('Create Deal');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Campaign title'),
      'Balcony Weekend',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Description'),
      'Save on a Hunza stay.',
    );
    await tapText('Publish Deal');
    expect(find.text('Seasonal deals'), findsOneWidget);
    final traveler = tester.widget<TravelerHome>(
      find.byType(TravelerHome, skipOffstage: false),
    );
    expect(traveler.property.campaigns.last.title, 'Balcony Weekend');
    await tapText('More');
    await tapText('Switch to Traveler (demo)');
    await tapText('Home');
    final card = find
        .ancestor(
          of: find.textContaining('Balcony Weekend'),
          matching: find.byType(Column),
        )
        .first;
    final view = find.descendant(of: card, matching: find.text('View Offer →'));
    await tester.ensureVisible(view);
    await tester.pumpAndSettle();
    await tester.tap(view);
    await tester.pumpAndSettle();
    expect(find.text('Save on a Hunza stay.'), findsOneWidget);
  });

  test('Stay promotions enforce eligibility and preserve booked prices', () {
    final now = DateTime(2026, 12, 8, 12);
    final property = DemoProperty(today: DateUtils.dateOnly(now));
    final repository = DemoBookingRepository();
    addTearDown(property.dispose);
    addTearDown(repository.dispose);
    final room = property.rooms.first;
    final dates = DateTimeRange(
      start: DateTime(2026, 12, 9),
      end: DateTime(2026, 12, 11),
    );
    PropertyDeal offer(int amount, {bool published = true}) => (
      id: 'fixed',
      title: 'Winter Deal',
      description: 'Two-night stay',
      image: 'baltit',
      roomIds: {room.id},
      kind: DealDiscount.fixed,
      value: amount,
      start: now,
      end: now.add(const Duration(days: 1)),
      minNights: 2,
      minRooms: 1,
      limit: 1,
      stayStart: dates.start,
      stayEnd: dates.end,
      terms: '',
      published: published,
    );
    PropertyDeal? best(int nights, {DateTime? at}) =>
        property.bestDeal(room, dates, nights, 1, repository, at ?? now);
    property.saveDeal(offer(2000, published: false));
    expect(best(2)?.id, 'summer-demo');
    property.saveDeal(offer(2000));
    expect(best(1)?.id, 'summer-demo');
    expect(
      best(2, at: now.subtract(const Duration(minutes: 1)))?.id,
      'summer-demo',
    );
    expect(best(2, at: now.add(const Duration(days: 1)))?.id, 'summer-demo');
    final selected = best(2)!;
    expect(selected.id, 'fixed');
    final booking = repository.submit(
      ReservationDraft(
        service: property.seedBookings().first.details!.service,
        dates: dates,
        option: room.name,
        traveler: 'Demo Guest',
        propertyId: DemoProperty.id,
        roomTypeId: room.id,
        specifications: const [],
        requests: '',
        inventoryUnits: 1,
        rate: room.rate,
        quantity: 2,
        unit: 'room-night',
        promotionId: selected.id,
        promotionTitle: selected.title,
        discountSnapshot: dealSavings(selected, room.rate, 2),
      ),
    );
    expect(best(2)?.id, 'summer-demo');
    property.saveDeal(offer(2500));
    expect(booking.discount, 4000);
  });
  test('Demo QR verification prevents a second check-in and checkout releases a room', () {
    final now = DateTime.now();
    final property = DemoProperty(today: DateUtils.dateOnly(now));
    final repository = DemoBookingRepository();
    addTearDown(repository.dispose);
    final room = property.rooms.first;
    final dates = DateTimeRange(
      start: now,
      end: now.add(const Duration(days: 2)),
    );
    final booking = repository.submit(
      ReservationDraft(
        service: property.seedBookings().first.details!.service,
        dates: dates,
        option: room.name,
        traveler: 'Demo Guest',
        propertyId: DemoProperty.id,
        roomTypeId: room.id,
        guestCount: 2,
        specifications: const [],
        requests: '',
        inventoryUnits: 1,
        rate: room.rate,
        quantity: 2,
        unit: 'room-night',
      ),
    );
    expect(
      repository.verifyTicket(booking, belongsToProperty: property.ownsBooking),
      DemoTicketStatus.unpaid,
    );
    expect(repository.acceptStay(booking, hasAvailability: () => true), isTrue);
    repository.updateStatus(booking, DemoBookingStatus.confirmed);
    expect(repository.findTicket(booking.ticketPayload), same(booking));
    expect(
      repository.verifyTicket(booking, belongsToProperty: (_) => false),
      DemoTicketStatus.wrongProperty,
    );
    expect(
      repository.checkIn(
        booking,
        belongsToProperty: property.ownsBooking,
        hasCapacity: () => property.canCheckIn(booking, repository, now),
      ),
      isTrue,
    );
    expect(
      repository.verifyTicket(booking, belongsToProperty: property.ownsBooking),
      DemoTicketStatus.used,
    );
    expect(
      repository.checkOut(booking, belongsToProperty: property.ownsBooking),
      isTrue,
    );
    expect(
      property
          .inventory(room, property.bookings(repository), now, now)
          .occupied,
      0,
    );
    expect(repository.submitStayReview(booking, 5, 'Comfortable room'), isTrue);
    expect(repository.submitStayReview(booking, 3, 'Duplicate'), isFalse);
    expect(
      repository.respondToStayReview(booking, 'Thank you for staying.'),
      isTrue,
    );
    expect(repository.reportStayReview(booking), isTrue);
    expect(repository.reportStayReview(booking), isFalse);
    expect(booking.review?.comment, 'Comfortable room');
    expect(booking.ownerReviewResponse, 'Thank you for staying.');
  });

  test('Maintenance blocks cannot displace a paid walk-in', () {
    final now = DateTime.now();
    final property = DemoProperty(today: DateUtils.dateOnly(now));
    final repository = DemoBookingRepository();
    addTearDown(repository.dispose);
    final room = property.rooms.last;
    final dates = DateTimeRange(
      start: now,
      end: now.add(const Duration(days: 2)),
    );
    final walkIn = repository.registerWalkIn(
      ReservationDraft(
        service: property.seedBookings().first.details!.service,
        dates: dates,
        option: room.name,
        traveler: 'Demo Guest',
        propertyId: DemoProperty.id,
        roomTypeId: room.id,
        guestCount: 2,
        specifications: const [],
        requests: '',
        inventoryUnits: 1,
        rate: room.rate,
        quantity: 2,
        unit: 'room-night',
      ),
      phone: '0300 0000000',
      payment: WalkInPayment.cash,
    );
    expect(walkIn.source, DemoBookingSource.walkIn);
    expect(walkIn.paidAt, isNotNull);
    expect(repository.records, isEmpty);
    final tooLarge = MaintenanceBlock(
      id: 'test',
      room: room.id,
      units: room.units,
      reason: 'Repair',
      start: dates.start,
      expectedEnd: dates.end,
    );
    expect(property.saveMaintenance(tooLarge, repository), isFalse);
    final block = MaintenanceBlock(
      id: 'test',
      room: room.id,
      units: 1,
      reason: 'Repair',
      start: dates.start,
      expectedEnd: dates.end,
    );
    expect(property.saveMaintenance(block, repository), isTrue);
    expect(
      property
          .inventory(room, property.bookings(repository), now, now)
          .maintenance,
      1,
    );
    property.completeMaintenance(block);
    expect(
      property
          .inventory(room, property.bookings(repository), now, now)
          .maintenance,
      0,
    );
  });

  testWidgets(
    'Advertised numbered room appears in Traveler and books that room',
    (tester) async {
      await tester.pumpWidget(const SafarApp());
      final property = tester
          .widget<TravelerHome>(find.byType(TravelerHome))
          .property;
      property.saveRoom(
        const RoomType(
          id: '',
          name: 'Deluxe Room 204',
          roomNumber: '204',
          category: RoomCategory.deluxe,
          units: 1,
          rate: 11000,
          adults: 4,
          children: 0,
          beds: '4-seater',
          description: 'A private room with a balcony.',
          amenities: 'Wi-Fi, Balcony',
          advertisementPhoto: 'guest_exterior',
          photos: ['guest_room', 'guest_terrace'],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(NavigationDestination, 'Explore'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '204');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      final listing = find.text('Deluxe Room 204');
      await tester.ensureVisible(listing);
      await tester.tap(listing);
      await tester.pumpAndSettle();
      expect(find.text('A private room with a balcony.'), findsOneWidget);
      expect(find.text('Room photo 2'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('service-details-book-now')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Up to 4 guests'), findsOneWidget);
    },
  );

  test('Owner dashboard keeps overdue rooms occupied and pending requests unreserved', () {
    final today = DateTime(2026, 12, 15);
    final property = DemoProperty(today: today);
    final bookings = property.seedBookings();
    final stats = OwnerDashboardData(
      property,
      bookings,
      DateTime(2026, 12, 15, 16),
    );

    expect(stats.totalUnits, 40);
    expect(stats.occupiedUnits, 8);
    expect(stats.reservedUnits, 4);
    expect(stats.maintenanceUnits, 2);
    expect(stats.availableUnits, 26);
    expect(stats.overdue.length, 2);
    expect(stats.pending.length, 2);
    expect(stats.occupancyPercent, 20);
    expect(stats.monthlyRevenue, 226000);
    final standard = property.rooms.first;
    final standardToday = property.inventory(
      standard,
      bookings,
      today,
      DateTime(2026, 12, 15, 16),
    );
    expect(standardToday, (
      occupied: 3,
      reserved: 3,
      maintenance: 2,
      available: 12,
    ));
    expect(
      property.minimumUnits(standard, bookings, DateTime(2026, 12, 15, 16)),
      8,
    );
    property.saveRoom(standard.copyWith(active: false));
    expect(stats.availableUnits, 14);
    expect(stats.inactiveUnits, 12);
  });

  testWidgets(
    'Owner role sees the same guest house booking and preserves tabs',
    (tester) async {
      await tester.pumpWidget(const SafarApp());
      final traveler = tester.widget<TravelerHome>(find.byType(TravelerHome));
      final repository = traveler.bookingRepository;
      final arrival = DateTime.now().add(const Duration(days: 10));
      final booking = repository.submit(
        ReservationDraft(
          service: (
            kind: ReservationKind.stay,
            name: 'Hunza Valley Guest House',
            provider: 'Hunza Valley Hospitality',
            location: 'Hunza',
            image: 'guest_house',
            rate: 6500,
            promotionPercent: 20,
            policy: 'Demo cancellation policy.',
          ),
          dates: DateTimeRange(
            start: arrival,
            end: arrival.add(const Duration(days: 2)),
          ),
          option: 'Standard Room',
          traveler: 'Demo Guest',
          specifications: const [],
          requests: '',
          inventoryUnits: 1,
          rate: 6500,
          quantity: 2,
          unit: 'room-night',
        ),
      );
      await tester.pumpAndSettle();
      Future<void> selectTab(String label) async {
        await tester.tap(find.widgetWithText(NavigationDestination, label));
        await tester.pumpAndSettle();
      }

      await selectTab('Profile');
      await tester.tap(find.text('Guest House Owner (demo)'));
      await tester.pumpAndSettle();
      expect(find.text('Guest House Dashboard'), findsOneWidget);
      await selectTab('Rooms');
      expect(find.text('Search room types'), findsOneWidget);
      await tester.tap(find.text('Calendar'));
      await tester.pumpAndSettle();
      expect(find.text('Availability Calendar'), findsOneWidget);
      await tester.tap(find.text('Month'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pageBack();
      await tester.pumpAndSettle();
      final manage = find.text('Manage').first;
      await tester.ensureVisible(manage);
      await tester.pumpAndSettle();
      await tester.tap(manage);
      await tester.pumpAndSettle();
      expect(find.text('Manage Availability'), findsOneWidget);
      final edit = find.text('Edit Room');
      await tester.ensureVisible(edit);
      await tester.pumpAndSettle();
      await tester.tap(edit);
      await tester.pumpAndSettle();
      expect(find.text('Edit Room'), findsOneWidget);
      expect(find.text('Room number'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Room number'),
        'A-12',
      );
      expect(find.text('Seating capacity'), findsOneWidget);
      expect(find.text('Total units'), findsNothing);
      final price = find.widgetWithText(TextFormField, 'Price per night (PKR)');
      await tester.scrollUntilVisible(
        price,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.widget<TextFormField>(price).controller!.text, '6500');
      await tester.enterText(price, '7000');
      await tester.tap(find.text('Save Room'));
      await tester.pumpAndSettle();
      expect(traveler.property.rooms.first.rate, 7000);
      expect(traveler.property.rooms.first.units, 20);
      expect(traveler.property.rooms.first.roomNumber, 'A-12');
      expect(traveler.property.rooms.first.isPooled, isTrue);
      final guest = find.text('Ayesha R.');
      await tester.scrollUntilVisible(guest, 240);
      final reservation = find.ancestor(of: guest, matching: find.byType(Card));
      expect(
        find.descendant(of: reservation, matching: find.text('Check-in')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: reservation, matching: find.text('Check-out')),
        findsOneWidget,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      await selectTab('Deals');
      expect(find.text('Seasonal deals'), findsOneWidget);
      await selectTab('Bookings');
      expect(find.textContaining(booking.reference), findsOneWidget);
      final review = find.text('Review Request').first;
      await tester.ensureVisible(review);
      await tester.pumpAndSettle();
      await tester.tap(review);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Accept Request'));
      await tester.pumpAndSettle();
      expect(booking.status, DemoBookingStatus.awaitingPayment);
      expect(booking.paymentDeadline, isNotNull);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await selectTab('More');
      await tester.tap(find.text('Switch to Traveler (demo)'));
      await tester.pumpAndSettle();
      expect(find.text('Edit Profile'), findsOneWidget);
      await selectTab('Bookings');
      expect(find.text(booking.service), findsOneWidget);
      final pay = find.text('Pay Now');
      await tester.ensureVisible(pay);
      await tester.pumpAndSettle();
      await tester.tap(pay);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simulate Payment'));
      await tester.pumpAndSettle();
      expect(booking.status, DemoBookingStatus.confirmed);
      expect(repository.records.single, same(booking));
    },
  );

  test(
    'Owner approval holds a booking until expiry and rejects with a reason',
    () {
      final property = DemoProperty(today: DateUtils.dateOnly(DateTime.now()));
      final repository = DemoBookingRepository();
      addTearDown(repository.dispose);
      final draft = property.seedBookings().first.details!;
      final waiting = repository.submit(draft);
      expect(
        repository.acceptStay(waiting, hasAvailability: () => false),
        isFalse,
      );
      expect(
        repository.acceptStay(waiting, hasAvailability: () => true),
        isTrue,
      );
      repository.refreshExpired(at: waiting.paymentDeadline!);
      repository.updateStatus(waiting, DemoBookingStatus.confirmed);
      expect(waiting.status, DemoBookingStatus.expired);
      expect(waiting.paidAt, isNull);
      final rejected = repository.submit(draft);
      expect(repository.rejectStay(rejected, '  '), isFalse);
      expect(repository.rejectStay(rejected, 'Room is unavailable'), isTrue);
      expect(rejected.status, DemoBookingStatus.rejected);
      expect(rejected.rejectionReason, 'Room is unavailable');
    },
  );

  testWidgets('Rental fleet filters and books the selected vehicle', (
    tester,
  ) async {
    await tester.pumpWidget(const SafarApp());
    await tester.tap(find.text('Explore'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Corolla');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    final listing = find.text('Toyota Corolla (Self-Drive)');
    await tester.ensureVisible(listing);
    await tester.tap(listing);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Services'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'With driver'));
    await tester.pumpAndSettle();
    expect(find.text('Suzuki Alto'), findsNothing);
    final view = find.descendant(
      of: find.byKey(const ValueKey('Gilgit-02')),
      matching: find.text('View Details'),
    );
    await tester.ensureVisible(view);
    await tester.pumpAndSettle();
    await tester.tap(view);
    await tester.pumpAndSettle();
    expect(find.text('Vehicle specifications'), findsOneWidget);
    expect(find.text('Images'), findsOneWidget);
    expect(find.text('Other options'), findsNothing);
    expect(find.text('Gilgit Drive Rentals'), findsWidgets);
    expect(find.text('Services'), findsOneWidget);
    expect(find.text('Contact'), findsOneWidget);
    expect(find.text('Reviews · 4.7'), findsOneWidget);
    expect(find.text('Close-up'), findsNothing);
    final book = find.byKey(const ValueKey('service-details-book-now'));
    await tester.ensureVisible(book);
    await tester.pumpAndSettle();
    await tester.tap(book);
    await tester.pumpAndSettle();
    expect(find.text('Toyota Corolla Cross'), findsOneWidget);
    expect(find.text('Chauffeur-driven'), findsOneWidget);
    expect(find.text('Chauffeur: PKR 3000 per day'), findsOneWidget);
    final pickup = find.text('Choose from maps');
    await tester.ensureVisible(pickup);
    await tester.pumpAndSettle();
    await tester.tap(pickup);
    await tester.pumpAndSettle();
    expect(find.text('Open Google Maps'), findsOneWidget);
    await tester.enterText(
      find.byType(TextFormField),
      'https://maps.app.goo.gl/demo-pin',
    );
    await tester.tap(find.text('Use this map pin'));
    await tester.pumpAndSettle();
    expect(find.text('Google Maps pin added'), findsOneWidget);
    final address = find.widgetWithText(
      TextFormField,
      'Address or nearby landmark',
    );
    await tester.ensureVisible(address);
    await tester.enterText(address, 'Gilgit Airport, arrivals');
    expect(find.text('Gilgit Airport, arrivals'), findsOneWidget);
  });

  testWidgets('Scheduled tour submits a discounted pending request', (
    tester,
  ) async {
    final repository = DemoBookingRepository();
    await tester.pumpWidget(
      MaterialApp(
        home: ReservationFlow(
          service: (
            kind: ReservationKind.tour,
            name: 'Hunza Explorer',
            provider: 'Demo Tours',
            location: 'Gilgit',
            image: 'package',
            rate: 48000,
            promotionPercent: 10,
            policy: 'Demo cancellation policy.',
          ),
          repository: repository,
          traveler: 'Traveler',
        ),
      ),
    );
    final review = find.text('Review Booking');
    await tester.drag(find.byType(ListView), const Offset(0, -420));
    await tester.pumpAndSettle();
    await tester.tap(review);
    await tester.pumpAndSettle();
    final submit = find.text('Submit Booking Request');
    await tester.drag(find.byType(ListView), const Offset(0, -420));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(
            find.ancestor(of: submit, matching: find.byType(FilledButton)),
          )
          .onPressed,
      isNull,
    );
    final terms = find.byType(CheckboxListTile);
    expect(
      tester.widget<CheckboxListTile>(terms).controlAffinity,
      ListTileControlAffinity.leading,
    );
    await tester.tap(terms);
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(repository.records.single.total, 43200);
    expect(repository.records.single.status, DemoBookingStatus.pending);
    expect(find.text('Pending Approval'), findsOneWidget);
  });

  testWidgets(
    'Demo payment retries after failure and confirms with a receipt',
    (tester) async {
      final booking = DemoBooking(
        service: 'Hunza Stay',
        dates: DateTimeRange(
          start: DateTime(2027, 1, 1),
          end: DateTime(2027, 1, 3),
        ),
        unitPrice: 6500,
        quantity: 2,
        unit: 'night',
        reference: 'DEMO-1',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => BookingsTab(
                bookings: [booking],
                onStatusChanged: (booking, status) =>
                    setState(() => booking.advance(status)),
                onExplore: () {},
              ),
            ),
          ),
        ),
      );
      expect(find.text('Pay Now'), findsNothing);
      await tester.tap(find.text('Simulate Approval'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pay Now'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Total: PKR 13000'), findsOneWidget);
      await tester.tap(find.text('Simulate Failure'));
      await tester.pumpAndSettle();
      expect(booking.status, DemoBookingStatus.awaitingPayment);
      await tester.tap(find.text('Pay Now'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simulate Payment'));
      await tester.pumpAndSettle();
      expect(booking.status, DemoBookingStatus.confirmed);
      expect(find.text('Demo receipt'), findsOneWidget);
    },
  );

  testWidgets('Traveler can save a draft and open bookings and profile', (
    tester,
  ) async {
    await tester.pumpWidget(const SafarApp());
    expect(find.text('Hello, Traveler!'), findsOneWidget);

    await tester.tap(find.text('AI Planner'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Draft Itinerary'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save Itinerary'));
    await tester.tap(find.text('Save Itinerary'));
    await tester.pumpAndSettle();
    expect(find.text('Saved itineraries'), findsOneWidget);

    await tester.tap(find.text('Bookings'));
    await tester.pumpAndSettle();
    expect(find.text('You have no booking requests yet.'), findsOneWidget);

    await tester.tap(find.widgetWithText(NavigationDestination, 'Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit Profile'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Ahsan');
    await tester.tap(find.text('Save Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Ahsan'), findsOneWidget);
    final history = find.text('Travel History');
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(history);
    await tester.pumpAndSettle();
    expect(find.textContaining('Attabad Lake'), findsOneWidget);
    expect(find.text('No booking requests yet.'), findsOneWidget);
  });

  testWidgets('Home feature and deal rows scroll horizontally', (tester) async {
    await tester.pumpWidget(const SafarApp());
    final features = find.byKey(const ValueKey('traveler-feature-row'));
    final deals = find.byKey(const ValueKey('traveler-deals-row'));

    await tester.ensureVisible(features);
    await tester.drag(features, const Offset(-1200, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Historical Places').hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('Baltit Fort'), findsOneWidget);

    await tester.ensureVisible(deals);
    await tester.drag(deals, const Offset(-1400, 0));
    await tester.pumpAndSettle();
    expect(find.text('10% Off Hunza Tours').hitTestable(), findsOneWidget);
  });

  testWidgets('Traveler can open Explore and search demo services', (
    tester,
  ) async {
    await tester.pumpWidget(const SafarApp());

    expect(find.text('Safar AI'), findsOneWidget);
    await tester.tap(find.text('Explore'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Corolla');
    await tester.pumpAndSettle();
    expect(find.text('Toyota Corolla (Self-Drive)'), findsOneWidget);
    expect(find.text('Hunza Valley Guest House'), findsNothing);

    await tester.enterText(find.byType(TextField), 'no matching service');
    await tester.pumpAndSettle();
    expect(find.text('No services match your search.'), findsOneWidget);
  });
}
