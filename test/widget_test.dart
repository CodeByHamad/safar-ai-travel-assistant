import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import 'package:safar_ai/features/onboarding/safar_welcome.dart';
import 'package:safar_ai/core/widgets/safar_logo.dart';

Future<void> _startTraveler(WidgetTester tester) async {
  await tester.pumpWidget(const SafarApp());
  await tester.pumpAndSettle();
  await tester.tap(find.text('Skip'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Traveler'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Explore demo'));
  await tester.tap(find.text('Explore demo'));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const onboarding = MethodChannel('safar/onboarding');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUp(() {
    messenger.setMockMethodCallHandler(
      onboarding,
      (call) async => call.method == 'isComplete' ? false : null,
    );
  });
  tearDown(() => messenger.setMockMethodCallHandler(onboarding, null));

  testWidgets(
    'First launch introduces Safar and offers four role entry screens',
    (tester) async {
      await tester.pumpWidget(const SafarApp());
      await tester.pumpAndSettle();

      Future<void> tap(String label) async {
        final target = find.text(label);
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      expect(find.text('Discover Pakistan with Safar'), findsOneWidget);
      await tap('Next');
      expect(find.text('Welcome guests to your guest house'), findsOneWidget);
      await tap('Next');
      expect(find.text('Get your rental cars on the road'), findsOneWidget);
      await tap('Next');
      expect(find.text('Grow your travel agency'), findsOneWidget);
      await tap('Get started');

      for (final role in [
        'Traveler',
        'Guest House',
        'Car Rent',
        'Travel Agency',
      ]) {
        await tap(role);
        expect(find.widgetWithText(AppBar, role), findsOneWidget);
        expect(find.text('Welcome back'), findsOneWidget);
        expect(find.text('Continue with'), findsOneWidget);
        expect(find.text('Google'), findsOneWidget);
        final googleButton = tester.widget<OutlinedButton>(
          find.ancestor(
            of: find.text('Google'),
            matching: find.byType(OutlinedButton),
          ),
        );
        expect(googleButton.onPressed, role == 'Traveler' ? isNotNull : isNull);
        expect(find.text('Apple'), findsOneWidget);
        expect(find.text('Register now'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
      final replayIntro = find.byTooltip('Replay intro');
      await tester.ensureVisible(replayIntro);
      await tester.tap(replayIntro);
      await tester.pumpAndSettle();
      expect(find.text('Discover Pakistan with Safar'), findsOneWidget);
    },
  );

  testWidgets('The role login form calls authentication and closes on success', (
    tester,
  ) async {
    SafarRole? selectedRole;
    String? submittedEmail;
    var submissions = 0;
    await tester.pumpWidget(MaterialApp(home: SafarWelcome(
      onEnter: (_, _) {},
      onRegisterGuestHouse: (_) async => false,
      onRegisterRentalCompany: (_) async => false,
      onRegisterTravelAgency: (_) async => false,
      onLogin: ({required role, required email, required password}) async {
        selectedRole = role;
        submittedEmail = email;
        expect(password, 'example-password');
        return ++submissions == 1 ? 'Example login error' : null;
      },
      onTravelerRegister: ({
        required email, required password, required displayName, required phone,
      }) async => null,
      onGoogleTraveler: () async => null,
      onPasswordReset: (_) async => null,
    )));
    await tester.pumpAndSettle();
    Future<void> tap(String label) async {
      final target = find.text(label);
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap('Skip');
    await tap('Guest House');
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'owner@example.test');
    await tester.enterText(fields.at(1), 'example-password');
    await tap('Log in');
    expect(selectedRole, SafarRole.guestHouse);
    expect(submittedEmail, 'owner@example.test');
    expect(find.text('Example login error'), findsOneWidget);
    await tap('Log in');
    expect(submissions, 2);
    expect(find.text('Welcome back'), findsNothing);
  });

  testWidgets('Guest house registration returns to login with its profile', (
    tester,
  ) async {
    const picker = MethodChannel('safar/room_photos');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(picker, (_) async => 'guest_exterior');
    addTearDown(() => messenger.setMockMethodCallHandler(picker, null));

    await tester.pumpWidget(const SafarApp());

    Future<void> tap(String label) async {
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      final button = find.text(label);
      if (button.evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          button,
          260,
          scrollable: find.byType(Scrollable).first,
        );
      }
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    Future<void> enter(String label, String value) async {
      final field = find.widgetWithText(TextFormField, label);
      await tester.ensureVisible(field);
      await tester.enterText(field, value);
    }

    await tap('Skip');
    await tap('Guest House');
    await tap('Register now');
    await enter('Owner full name', 'Amina Khan');
    await enter('Owner email', 'amina@example.com');
    await enter('Guest house name', 'River View Guest House');
    await enter('Address', 'Aliabad, Hunza');
    await enter('Description', 'Guest house near the river');
    await enter('Phone / WhatsApp number', '+923001234567');
    await enter('Guest house email', 'contact@riverview.pk');
    await enter('Password', 'RiverView123');
    await tap('Upload guest house image');
    await tap('Register now');
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.textContaining('Guest house registered'), findsOneWidget);
  });

  test('Reception desk rejects inactive and foreign access at the shared booking boundary', () async {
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
    await property.removeReceptionist(active.staffId);
    expect(active.access, ReceptionAccess.removed);
    expect(active.bookings, isEmpty);
    expect(
      property.events.any((event) => event.actor == active.staffId),
      isTrue,
    );
  });

  testWidgets('Owner can manage staff without a standalone receptionist mode', (
    tester,
  ) async {
    await _startTraveler(tester);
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
    expect(find.text('Switch to Receptionist (demo)'), findsNothing);
    await tapLabel('Staff management');
    expect(find.text('Add Receptionist'), findsOneWidget);
    expect(find.text('Amina Karim'), findsOneWidget);
  });
  test('Business totals use payment dates and notifications honor read and mute state', () async {
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    final property = DemoProperty(today: today);
    final repository = DemoBookingRepository();
    addTearDown(property.dispose);
    addTearDown(repository.dispose);
    final booking = repository.submit(property.seedBookings().first.details!);
    booking.remote = true;
    final range = DateTimeRange(start: today, end: today);
    expect(repository.acceptStay(booking, hasAvailability: () => true), isTrue);
    var stats = OwnerBusinessStats(property, repository, range, now);
    expect(stats.pending, booking.total);
    expect(stats.revenue, 0);
    repository.persistStayPaymentVerification = (_) async => true;
    expect(await repository.verifyStayPaymentPersisted(booking), isTrue);
    booking.paymentVerifiedBy = 'verified-owner';
    stats = OwnerBusinessStats(property, repository, range, now);
    expect(stats.revenue, booking.total);
    expect(stats.completed, 0);
    expect(stats.daily.single.revenue, booking.total);
    expect(stats.online, 1);
    final alerts = ownerAlerts(property, repository, now);
    final paid = alerts.singleWhere(
      (alert) => alert.title == 'Payment confirmed',
    );
    await property.readAlerts([paid.id]);
    expect(property.isAlertRead(paid.id), isTrue);
    await property.setAlertsEnabled(OwnerAlertTopic.bookings, false);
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
    () async {
      final property = DemoProperty(today: DateUtils.dateOnly(DateTime.now()));
      addTearDown(property.dispose);
      expect(
        await property.addReceptionist('Amina', 'amina@example.com', ''),
        isTrue,
      );
      expect(
        await property.addReceptionist('Duplicate', 'AMINA@example.com', ''),
        isFalse,
      );
      final id = property.staff.single.id;
      expect(property.receptionistCan(id, ReceptionPermission.checkIn), isTrue);
      expect(property.receptionistCan(id, ReceptionPermission.prices), isFalse);
      await property.setReceptionistEnabled(id, false);
      expect(
        property.receptionistCan(id, ReceptionPermission.checkIn),
        isFalse,
      );
      await property.setReceptionistEnabled(id, true);
      expect(property.receptionistCan(id, ReceptionPermission.checkIn), isTrue);
      await property.removeReceptionist(id);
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
    await _startTraveler(tester);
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

  testWidgets(
    'Owner can swipe through campaigns and open the full active list',
    (tester) async {
      await _startTraveler(tester);
      final traveler = tester.widget<TravelerHome>(find.byType(TravelerHome));
      final now = DateTime.now();
      for (final (id, title, published) in [
        ('second', 'Second campaign', true),
        ('third', 'Third campaign', true),
        ('draft', 'Draft campaign', false),
      ]) {
        await traveler.property.saveDeal((
          id: id,
          title: title,
          description: 'Demo offer',
          image: 'baltit',
          roomIds: const <String>{},
          kind: DealDiscount.percent,
          value: 10,
          start: now.subtract(const Duration(days: 1)),
          end: now.add(const Duration(days: 1)),
          minNights: 1,
          minRooms: 1,
          limit: null,
          stayStart: null,
          stayEnd: null,
          terms: '',
          published: published,
        ));
      }
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(NavigationDestination, 'Profile'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guest House Owner (demo)'));
      await tester.pumpAndSettle();
      final carousel = find.byKey(const ValueKey('owner-campaign-carousel'));
      final vertical = find
          .byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down,
          )
          .first;
      await tester.scrollUntilVisible(carousel, 350, scrollable: vertical);
      await tester.pumpAndSettle();
      final third = find.text('Third campaign');
      expect(third.hitTestable(), findsNothing);
      await tester.drag(carousel, const Offset(-650, 0));
      await tester.pumpAndSettle();
      expect(third.hitTestable(), findsOneWidget);
      final panel = find
          .ancestor(of: carousel, matching: find.byType(Card))
          .first;
      final viewAll = find.descendant(
        of: panel,
        matching: find.text('View all'),
      );
      await tester.ensureVisible(viewAll);
      await tester.pumpAndSettle();
      await tester.tap(viewAll);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Active campaigns'), findsOneWidget);
      expect(find.text('Second campaign'), findsOneWidget);
      expect(find.text('Third campaign'), findsOneWidget);
      expect(find.text('Draft campaign'), findsNothing);

      await tester.tap(find.text('Second campaign'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Deal Details'), findsOneWidget);
      expect(find.text('Edit Deal'), findsOneWidget);
      await tester.tap(find.text('End Deal'));
      await tester.pumpAndSettle();
      final dialog = find.byType(AlertDialog);
      await tester.tap(
        find.descendant(of: dialog, matching: find.text('End Deal')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Deal Ended'), findsOneWidget);
      expect(
        traveler.property.publishedDeals(DateTime.now()).map((deal) => deal.id),
        isNot(contains('second')),
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Second campaign'), findsNothing);
    },
  );

  test(
    'Stay promotions enforce eligibility and preserve booked prices',
    () async {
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
      await property.saveDeal(offer(2000, published: false));
      expect(best(2)?.id, 'summer-demo');
      await property.saveDeal(offer(2000));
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
      await property.saveDeal(offer(2500));
      expect(booking.discount, 4000);
    },
  );
  test('Demo QR verification prevents a second check-in and checkout releases a room', () async {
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
    repository.updateStatus(booking, DemoBookingStatus.cancelled);
    expect(booking.status, DemoBookingStatus.ongoing);
    final originalTotal = booking.total;
    expect(
      repository.extendStay(
        booking,
        nights: 2,
        expectedCheckout: dates.end,
        hasAvailability: (_) => false,
      ),
      isNull,
    );
    final slip = repository.extendStay(
      booking,
      nights: 2,
      expectedCheckout: dates.end,
      hasAvailability: (_) => true,
    )!;
    expect(slip.nights * slip.rooms * slip.nightlyRate, room.rate * 2);
    expect(booking.dates.end, dates.end.copyWith(day: dates.end.day + 2));
    expect(booking.originalDates, dates);
    expect(booking.total, originalTotal);
    expect(
      repository.extendStay(
        booking,
        nights: 2,
        expectedCheckout: dates.end,
        hasAvailability: (_) => true,
      ),
      isNull,
    );
    expect(
      await repository.checkOutPersisted(
        booking,
        belongsToProperty: property.ownsBooking,
      ),
      isTrue,
    );
    expect(
      property
          .inventory(room, property.bookings(repository), now, now)
          .occupied,
      0,
    );
    expect(
      await repository.submitStayReview(booking, 5, 'Comfortable room'),
      isTrue,
    );
    expect(await repository.submitStayReview(booking, 3, 'Duplicate'), isFalse);
    expect(
      await repository.respondToStayReview(booking, 'Thank you for staying.'),
      isTrue,
    );
    expect(await repository.reportStayReview(booking), isTrue);
    expect(await repository.reportStayReview(booking), isFalse);
    expect(booking.review?.comment, 'Comfortable room');
    expect(booking.ownerReviewResponse, 'Thank you for staying.');
  });

  test('Cancelling a confirmed future stay invalidates its pass and releases inventory', () {
    final now = DateTime.now();
    final property = DemoProperty(today: DateUtils.dateOnly(now));
    final repository = DemoBookingRepository(
      ownerSamples: property.seedBookings(),
    );
    addTearDown(property.dispose);
    addTearDown(repository.dispose);
    final booking = property
        .bookings(repository)
        .firstWhere(
          (booking) =>
              booking.status == DemoBookingStatus.pending &&
              booking.dates.start.isAfter(now),
        );
    expect(repository.acceptStay(booking, hasAvailability: () => true), isTrue);
    repository.updateStatus(booking, DemoBookingStatus.confirmed);
    final room = property.roomFor(booking)!;
    int available() => property.availableForStay(
      room,
      property.bookings(repository),
      booking.dates,
      now,
    );
    final before = available();
    repository.updateStatus(booking, DemoBookingStatus.cancelled);
    expect(booking.status, DemoBookingStatus.cancelled);
    expect(booking.hasDemoTicket, isFalse);
    expect(available(), before + booking.details!.inventoryUnits);
    expect(
      repository.verifyTicket(booking, belongsToProperty: property.ownsBooking),
      DemoTicketStatus.inactive,
    );
  });

  test('Maintenance blocks cannot displace a paid walk-in', () async {
    final now = DateTime.now();
    final property = DemoProperty(today: DateUtils.dateOnly(now));
    final repository = DemoBookingRepository();
    addTearDown(repository.dispose);
    final room = property.rooms.last;
    final dates = DateTimeRange(
      start: now,
      end: now.add(const Duration(days: 2)),
    );
    final draft = ReservationDraft(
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
    );
    expect(
      repository.registerWalkIn(
        draft,
        phone: '0300 0000000',
        payment: WalkInPayment.cash,
        paymentReceived: false,
        roomNumbers: ['A-102'],
      ),
      isNull,
    );
    expect(
      repository.registerWalkIn(
        draft,
        phone: '0300 0000000',
        payment: WalkInPayment.online,
        paymentReceived: true,
        roomNumbers: ['A-102'],
      ),
      isNull,
    );
    expect(property.bookings(repository), isEmpty);
    final walkIn = repository.registerWalkIn(
      draft,
      phone: '0300 0000000',
      payment: WalkInPayment.cash,
      paymentReceived: true,
      roomNumbers: [' a-102 '],
    )!;
    expect(walkIn.source, DemoBookingSource.walkIn);
    expect(walkIn.paidAt, isNotNull);
    expect(walkIn.assignedRoomNumbers, ['A-102']);
    expect(
      property.roomNumbersAvailable(
        room,
        ['a-102'],
        property.bookings(repository),
        dates,
        now,
      ),
      isFalse,
    );
    expect(
      property.roomNumbersAvailable(
        room,
        ['A-103'],
        property.bookings(repository),
        dates,
        now,
      ),
      isTrue,
    );
    expect(repository.records, isEmpty);
    final tooLarge = MaintenanceBlock(
      id: 'test',
      room: room.id,
      units: room.units,
      reason: 'Repair',
      start: dates.start,
      expectedEnd: dates.end,
    );
    expect(await property.saveMaintenance(tooLarge, repository), isFalse);
    final block = MaintenanceBlock(
      id: 'test',
      room: room.id,
      units: 1,
      reason: 'Repair',
      start: dates.start,
      expectedEnd: dates.end,
    );
    expect(await property.saveMaintenance(block, repository), isTrue);
    expect(
      property
          .inventory(room, property.bookings(repository), now, now)
          .maintenance,
      1,
    );
    await property.completeMaintenance(block);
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
      await _startTraveler(tester);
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
    expect(stats.monthlyRevenue, 0);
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
      await _startTraveler(tester);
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
      expect(find.textContaining('Hello!'), findsOneWidget);
      expect(find.text('Guest House Dashboard'), findsNothing);
      final overdue = find.text('Overdue\nStays');
      await tester.scrollUntilVisible(
        overdue,
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(overdue);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilterChip>(find.widgetWithText(FilterChip, 'Overdue'))
            .selected,
        isTrue,
      );
      await selectTab('Dashboard');
      final pendingTile = find.text('Pending\nRequests');
      await tester.ensureVisible(pendingTile);
      await tester.tap(pendingTile);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Register Walk-in'));
      await tester.pumpAndSettle();
      expect(find.text('Register Walk-in Guest'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Requests'))
            .selected,
        isTrue,
      );
      await selectTab('Rooms');
      expect(find.text('Search room types'), findsOneWidget);
      await tester.tap(find.text('Filters'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Standard'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply filters'));
      await tester.pumpAndSettle();
      expect(find.text('Standard Room'), findsOneWidget);
      expect(find.text('Deluxe Room'), findsNothing);
      await tester.tap(
        find.descendant(
          of: find.widgetWithText(InputChip, 'Standard'),
          matching: find.byTooltip('Delete'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Calendar'));
      await tester.pumpAndSettle();
      expect(find.text('Availability Calendar'), findsOneWidget);
      await tester.tap(find.text('Month'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pageBack();
      await tester.pumpAndSettle();
      final deluxeCard = find.text('Deluxe Room').first;
      await tester.ensureVisible(deluxeCard);
      await tester.pumpAndSettle();
      await tester.tap(deluxeCard);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Deluxe Room'), findsOneWidget);
      expect(find.text('Rs. 8,000 / night'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Images'), 240);
      expect(find.text('Images'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      final roomCard = find.text('Standard Room').first;
      await tester.ensureVisible(roomCard);
      await tester.pumpAndSettle();
      await tester.tap(roomCard);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Standard Room'), findsOneWidget);
      expect(find.text('Rs. 6,500 / night'), findsOneWidget);
      expect(find.text('Availability today'), findsNothing);
      expect(find.text('Manage Availability'), findsOneWidget);
      await tester.tap(find.text('View 2 photos'));
      await tester.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsOneWidget);
      await tester.tap(find.byTooltip('Next photo'));
      await tester.pumpAndSettle();
      expect(find.text('2 / 2'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('More room actions'));
      await tester.pumpAndSettle();
      final maintenance = find.text('Add to maintenance');
      await tester.ensureVisible(maintenance);
      await tester.tap(maintenance);
      await tester.pumpAndSettle();
      expect(find.text('Add Maintenance Block'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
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
      await tester.scrollUntilVisible(
        guest,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      final reservation = find
          .ancestor(of: guest, matching: find.byType(Card))
          .first;
      expect(
        find.descendant(of: reservation, matching: find.text('Check-in')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: reservation, matching: find.text('Check-out')),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(find.text('Bilal A.'), 240);
      final confirmed = find.ancestor(
        of: find.text('Confirmed future bookings'),
        matching: find.byType(Card),
      );
      expect(
        find.descendant(of: confirmed, matching: find.text('Bilal A.')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: confirmed, matching: find.text('Sara M.')),
        findsNothing,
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
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await selectTab('More');
      await tester.tap(find.text('Switch to Traveler (demo)'));
      await tester.pumpAndSettle();
      expect(find.text('Edit Profile'), findsOneWidget);
      await selectTab('Bookings');
      expect(find.text(booking.service), findsOneWidget);
      expect(booking.status, DemoBookingStatus.awaitingPayment);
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
    await _startTraveler(tester);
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
          onViewBooking: (_) {},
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
    await tester.ensureVisible(review);
    await tester.pumpAndSettle();
    await tester.tap(review);
    await tester.pumpAndSettle();
    final submit = find.text('Submit request');
    await tester.scrollUntilVisible(
      find.text('I accept the reservation terms and cancellation policy.'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    final terms = find.byType(CheckboxListTile);
    expect(terms, findsOneWidget);
    await tester.pumpAndSettle();
    expect(submit, findsOneWidget);
    expect(
      tester.widget<CheckboxListTile>(terms).controlAffinity,
      ListTileControlAffinity.leading,
    );
    await tester.tap(terms);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      submit,
      260,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(repository.records.single.total, 43200);
    expect(repository.records.single.status, DemoBookingStatus.pending);
    expect(find.text('Pending Approval'), findsOneWidget);
  });

  test('Provider approval and traveler payment confirm a stay', () {
    final repository = DemoBookingRepository();
    addTearDown(repository.dispose);
    final booking = repository.submit(
      ReservationDraft(
        service: (
          kind: ReservationKind.stay,
          name: 'Hunza Stay',
          provider: 'Hunza Guest House',
          location: 'Hunza',
          image: 'guest_exterior',
          rate: 6500,
          promotionPercent: 0,
          policy: 'Demo cancellation policy.',
        ),
        dates: DateTimeRange(
          start: DateTime(2027, 1, 1),
          end: DateTime(2027, 1, 3),
        ),
        option: 'Standard room',
        traveler: 'Traveler',
        specifications: const [],
        requests: '',
        inventoryUnits: 1,
        rate: 6500,
        quantity: 2,
        unit: 'room-night',
      ),
    );
    expect(repository.acceptStay(booking, hasAvailability: () => true), isTrue);
    expect(booking.status, DemoBookingStatus.awaitingPayment);
    repository.updateStatus(booking, DemoBookingStatus.confirmed);
    expect(booking.status, DemoBookingStatus.confirmed);
  });

  testWidgets('Traveler can save a draft and open bookings and profile', (
    tester,
  ) async {
    await _startTraveler(tester);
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
    await _startTraveler(tester);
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
    await _startTraveler(tester);

    expect(find.byType(SafarLogo), findsOneWidget);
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
