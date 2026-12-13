import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar_ai/core/theme/safar_theme.dart';
import 'package:safar_ai/main.dart';
import 'package:safar_ai/features/rental_company/rental_company_models.dart';
import 'package:safar_ai/features/rental_company/rental_company_auth.dart';
import 'package:safar_ai/features/rental_company/rental_company_repository.dart';
import 'package:safar_ai/features/rental_company/rental_company_shell.dart';
import 'package:safar_ai/features/rental_company/rental_company_screens.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Rental company registration collects business profile details', (
    tester,
  ) async {
    RentalCompanyRegistration? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () async {
                  result = await openRentalCompanyRegistration(context);
                },
                child: const Text('Start registration'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Start registration'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    const values = [
      'Sana Malik',
      'sana.malik@example.pk',
      '+923001112233',
      'Northern Rides',
      'Gilgit Main Road',
      'Comfortable local rentals for mountain travel.',
      '+925811123456',
      'Gilgit, Hunza, Skardu',
      '12',
      'sana@northernrides.pk',
      'MountainRoads123',
    ];
    for (var i = 0; i < values.length; i++) {
      await tester.ensureVisible(fields.at(i));
      await tester.enterText(fields.at(i), values[i]);
    }
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    final submit = find.ancestor(
      of: find.text('Register now'),
      matching: find.byType(FilledButton),
    );
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(result?.name, 'Northern Rides');
    expect(result?.operatingLocations, ['Gilgit', 'Hunza', 'Skardu']);
    expect(result?.fleetSize, 12);
  });

  testWidgets('Rental analytics matches the business dashboard layout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = RentalCompanyRepository();
    addTearDown(repository.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: safarTheme(Brightness.light),
        home: RentalAnalyticsScreen(repository: repository),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Revenue received'), findsOneWidget);
    expect(find.text('Business trends'), findsOneWidget);
    for (
      var i = 0;
      i < 4 && find.text('Fleet performance').evaluate().isEmpty;
      i++
    ) {
      await tester.drag(find.byType(ListView).first, const Offset(0, -540));
      await tester.pumpAndSettle();
    }
    expect(find.text('Fleet performance'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Fleet vehicle cards open details without exceptions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = RentalCompanyRepository();
    addTearDown(repository.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: safarTheme(Brightness.light),
        home: Scaffold(body: RentalFleetScreen(repository: repository)),
      ),
    );
    await tester.pumpAndSettle();
    for (final label in [
      'All',
      'Available',
      'Reserved',
      'Rented',
      'Maintenance',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('All vehicles'), findsNothing);
    for (
      var i = 0;
      i < 5 && find.text('Toyota Land Cruiser').evaluate().isEmpty;
      i++
    ) {
      await tester.drag(
        find.byType(CustomScrollView).first,
        const Offset(0, -500),
      );
      await tester.pumpAndSettle();
    }
    expect(find.text('Toyota Land Cruiser'), findsOneWidget);
    await tester.tap(find.text('Toyota Land Cruiser'));
    await tester.pumpAndSettle();
    expect(find.text('Vehicle details'), findsOneWidget);
    expect(find.text('Specifications'), findsOneWidget);
    for (var i = 0; i < 4 && find.text('Images').evaluate().isEmpty; i++) {
      await tester.drag(find.byType(ListView).last, const Offset(0, -420));
      await tester.pumpAndSettle();
    }
    expect(find.text('Images'), findsOneWidget);
    expect(find.text('Edit Vehicle'), findsOneWidget);
    expect(find.text('Change Status'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.drag(find.byType(ListView).last, const Offset(0, 1200));
    await tester.pumpAndSettle();
    expect(find.text('Pictures'), findsOneWidget);
    await tester.tap(find.text('Pictures'));
    await tester.pumpAndSettle();
    expect(find.text('1 / 2'), findsOneWidget);
    await tester.tap(find.byTooltip('Next photo'));
    await tester.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    for (
      var i = 0;
      i < 5 && find.text('Current Booking').evaluate().isEmpty;
      i++
    ) {
      await tester.drag(find.byType(ListView).last, const Offset(0, -480));
      await tester.pumpAndSettle();
    }
    expect(find.text('Current Booking'), findsOneWidget);
    expect(find.text('Omar Siddiqui'), findsOneWidget);
    expect(find.text('Check-in'), findsOneWidget);
    expect(find.text('Check-out'), findsOneWidget);
    expect(find.byType(CalendarDatePicker), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      MaterialApp(
        theme: safarTheme(Brightness.light),
        home: RentalVehicleDetails(repository: repository, vehicleId: 'v3'),
      ),
    );
    await tester.pumpAndSettle();
    for (
      var i = 0;
      i < 6 && find.text('Upcoming Bookings').evaluate().isEmpty;
      i++
    ) {
      await tester.drag(find.byType(ListView).last, const Offset(0, -420));
      await tester.pumpAndSettle();
    }
    expect(find.text('Upcoming Bookings'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Rental Company screens build without runtime exceptions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = RentalCompanyRepository();
    addTearDown(repository.dispose);
    final screens = <(String, Widget)>[
      ('Fleet', RentalFleetScreen(repository: repository)),
      (
        'Vehicle details',
        RentalVehicleDetails(repository: repository, vehicleId: 'v1'),
      ),
      ('Add vehicle', RentalVehicleEditor(repository: repository)),
      ('Bookings', RentalBookingsScreen(repository: repository)),
      (
        'Pending booking details',
        RentalBookingDetails(repository: repository, bookingId: 'SF-24081'),
      ),
      (
        'Confirmed booking details',
        RentalBookingDetails(repository: repository, bookingId: 'SF-24079'),
      ),
      (
        'Active booking details',
        RentalBookingDetails(repository: repository, bookingId: 'SF-24076'),
      ),
      (
        'Handover inspection',
        RentalInspectionWizard(
          repository: repository,
          bookingId: 'SF-24079',
          isReturn: false,
        ),
      ),
      ('Operations', RentalOperationsScreen(repository: repository)),
      ('Maintenance form', RentalMaintenanceForm(repository: repository)),
      ('Campaigns', RentalCampaignsScreen(repository: repository)),
      ('Campaign editor', RentalCampaignEditor(repository: repository)),
      ('Analytics', RentalAnalyticsScreen(repository: repository)),
      ('Notifications', RentalNotificationsScreen(repository: repository)),
      ('Company profile', RentalCompanyProfileScreen(repository: repository)),
      ('Company editor', RentalCompanyEditor(repository: repository)),
      ('Settings', RentalSettingsScreen(repository: repository)),
    ];
    for (final (name, screen) in screens) {
      await tester.pumpWidget(
        MaterialApp(
          theme: safarTheme(Brightness.light),
          home: Scaffold(body: screen),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$name screen');
    }
  });

  testWidgets('Car Rent access opens the Rental Company shell', (tester) async {
    const onboarding = MethodChannel('safar/onboarding');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      onboarding,
      (call) async => call.method == 'isComplete' ? false : null,
    );
    addTearDown(() => messenger.setMockMethodCallHandler(onboarding, null));

    await tester.pumpWidget(const SafarApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Car Rent'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'fleet@safar.demo');
    await tester.enterText(fields.at(1), 'Karakoram123');
    await tester.ensureVisible(find.text('Log in'));
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    expect(find.text('Good morning, Ahmad'), findsOneWidget);
    expect(find.text('Fleet overview'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Rental Company dashboard and fleet navigation fit a phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = RentalCompanyRepository();
    addTearDown(repository.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: safarTheme(Brightness.light),
        home: RentalCompanyShell(
          repository: repository,
          onSignOut: () {},
          onSwitchToTraveler: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Good morning, Ahmad'), findsOneWidget);
    expect(find.text('Fleet overview'), findsOneWidget);
    expect(tester.takeException(), isNull);

    for (var i = 0; i < 5 && find.text('Ayesha Khan').evaluate().isEmpty; i++) {
      await tester.drag(find.byType(ListView).first, const Offset(0, -480));
      await tester.pumpAndSettle();
    }
    expect(find.text('Ayesha Khan'), findsWidgets);
    await tester.tap(find.text('Ayesha Khan').first);
    await tester.pumpAndSettle();
    expect(find.text('Customer contact'), findsOneWidget);
    expect(find.text('ayesha@example.com'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(NavigationDestination, 'Fleet'));
    await tester.pumpAndSettle();
    expect(find.text('Fleet control'), findsOneWidget);
    expect(find.text('Add vehicle to fleet'), findsOneWidget);
    await tester.tap(find.text('Add vehicle to fleet'));
    await tester.pumpAndSettle();
    for (
      var i = 0;
      i < 5 && find.text('Upload advertisement photo').evaluate().isEmpty;
      i++
    ) {
      await tester.drag(find.byType(ListView).last, const Offset(0, -560));
      await tester.pumpAndSettle();
    }
    expect(find.text('Upload advertisement photo'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -420));
    await tester.pumpAndSettle();
    expect(find.textContaining('Detail photos ('), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Rental Company dashboard adapts to compact phones and tablets', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = RentalCompanyRepository();
    addTearDown(repository.dispose);
    for (final size in [const Size(320, 640), const Size(768, 1024)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(
        MaterialApp(
          theme: safarTheme(Brightness.light),
          home: RentalCompanyShell(
            repository: repository,
            onSignOut: () {},
            onSwitchToTraveler: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Good morning, Ahmad'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'Layout at $size');
      await tester.tap(find.widgetWithText(NavigationDestination, 'Fleet'));
      await tester.pumpAndSettle();
      expect(find.text('Fleet control'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'Fleet layout at $size');
      await tester.tap(find.widgetWithText(NavigationDestination, 'Dashboard'));
      await tester.pumpAndSettle();
    }
  });

  test('Booking, handover, return, and maintenance share demo state', () {
    final repository = RentalCompanyRepository();
    addTearDown(repository.dispose);
    final booking = repository.booking('SF-24081')!;
    expect(repository.vehicle('v2').status, RentalVehicleStatus.available);
    expect(repository.accept(booking.id), isTrue);
    expect(booking.status, RentalBookingStatus.confirmed);
    expect(repository.vehicle('v2').status, RentalVehicleStatus.reserved);

    final handover = VehicleInspection(
      bookingId: booking.id,
      odometer: 40100,
      fuelPercent: 85,
      exterior: 'Good',
      interior: 'Good',
      damage: 'None',
      accessories: ['Toolkit', 'Jack'],
      notes: 'Handover checked.',
      createdAt: DateTime.now(),
    );
    expect(repository.confirmHandover(booking.id, handover), isTrue);
    expect(repository.vehicle('v2').status, RentalVehicleStatus.rented);

    final returned = VehicleInspection(
      bookingId: booking.id,
      odometer: 40500,
      fuelPercent: 55,
      exterior: 'Fair',
      interior: 'Good',
      damage: 'New door scratch',
      accessories: ['Toolkit'],
      notes: 'Return inspection completed.',
      createdAt: DateTime.now(),
    );
    expect(repository.completeReturn(booking.id, returned), isTrue);
    expect(booking.status, RentalBookingStatus.completed);
    expect(booking.extraCharges, 15500);
    expect(repository.vehicle('v2').status, RentalVehicleStatus.available);

    final maintenance = MaintenanceRecord(
      id: 'test-maintenance',
      vehicleId: 'v2',
      title: 'Oil service',
      date: DateTime.now().add(const Duration(days: 8)),
      odometer: 40500,
      estimatedCost: 8000,
      status: 'Scheduled',
    );
    expect(repository.addMaintenance(maintenance), isTrue);
    expect(repository.vehicle('v2').status, RentalVehicleStatus.maintenance);
    repository.completeMaintenance(maintenance.id);
    expect(repository.vehicle('v2').status, RentalVehicleStatus.available);
  });
}
