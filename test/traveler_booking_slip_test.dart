import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar_ai/features/bookings/booking_model.dart';
import 'package:safar_ai/features/bookings/booking_pass.dart';
import 'package:qr_flutter/qr_flutter.dart';

DemoBooking booking(
  DemoBookingStatus status, {
  DateTime? paidAt,
  ReservationKind kind = ReservationKind.car,
}) {
  final dates = DateTimeRange(
    start: DateTime(2027, 1, 1, 9),
    end: DateTime(2027, 1, 3, 9),
  );
  final service = (
    kind: kind,
    name: 'Toyota Prado',
    provider: 'Test Rentals',
    location: 'Gilgit',
    image: '',
    rate: 10000,
    promotionPercent: 0,
    policy: '',
  );
  return DemoBooking(
    service: service.name,
    dates: dates,
    unitPrice: 10000,
    quantity: 2,
    unit: 'day',
    reference: 'TEST-RENTAL-1',
    initialStatus: status,
    paidAt: paidAt,
    details: ReservationDraft(
      service: service,
      dates: dates,
      option: 'Self-drive',
      traveler: 'Test Traveler',
      travelerPhone: '03001234567',
      specifications: ['Pickup: Gilgit Airport', 'Return: Gilgit'],
      requests: 'Morning pickup',
      inventoryUnits: 1,
      rate: 10000,
      quantity: 2,
      unit: 'day',
    ),
  );
}

void main() {
  test('booking QR requires confirmation and a verified payment timestamp', () {
    expect(booking(DemoBookingStatus.pending).hasDemoTicket, isFalse);
    expect(booking(DemoBookingStatus.awaitingPayment).hasDemoTicket, isFalse);
    expect(booking(DemoBookingStatus.confirmed).hasDemoTicket, isFalse);
    final confirmed = booking(
      DemoBookingStatus.confirmed,
      paidAt: DateTime(2026, 12, 19),
    );
    expect(confirmed.hasDemoTicket, isTrue);
    expect(confirmed.ticketPayload, 'SAFAR-RENTAL:TEST-RENTAL-1');
    expect(
      booking(
        DemoBookingStatus.cancelled,
        paidAt: DateTime.now(),
      ).hasDemoTicket,
      isFalse,
    );
  });

  testWidgets('confirmed traveler downloads complete booking details and QR', (
    tester,
  ) async {
    Map<dynamic, dynamic>? exported;
    const channel = MethodChannel('safar/rental_slip');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          expect(call.method, 'downloadTravelerPdf');
          exported = call.arguments as Map<dynamic, dynamic>;
          return 'Safar_Booking_TEST-RENTAL-1.pdf';
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    final confirmed = booking(
      DemoBookingStatus.confirmed,
      paidAt: DateTime(2026, 12, 19),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showBookingPass(context, confirmed),
              child: const Text('Show slip'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Show slip'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byType(QrImageView),
      350,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byType(QrImageView), findsOneWidget);
    await tester.tap(find.text('Download Booking Slip'));
    await tester.runAsync(() async {
      for (var i = 0; i < 50 && exported == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
    expect(exported?['bookingId'], 'TEST-RENTAL-1');
    expect((exported?['qrPng'] as Uint8List).isNotEmpty, isTrue);
    expect(
      String.fromCharCodes((exported?['pdfBytes'] as Uint8List).take(5)),
      '%PDF-',
    );
    expect(
      (exported?['sections'] as List).map(
        (dynamic section) => section['title'],
      ),
      containsAllInOrder([
        'Customer',
        'Vehicle',
        'Handover & Return',
        'Payment Summary',
      ]),
    );
    final rows = exported?['rows'] as List<dynamic>;
    expect(
      rows.singleWhere((dynamic row) => row['label'] == 'Total Paid')['value'],
      'PKR 20,000',
    );
    expect(
      rows.singleWhere(
        (dynamic row) => row['label'] == 'Special Requests',
      )['value'],
      'Morning pickup',
    );
    expect(tester.takeException(), isNull);
  });
  for (final kind in ReservationKind.values) {
    testWidgets(
      '$kind receipt groups details before QR and keeps download accessible',
      (tester) async {
        tester.view.physicalSize = const Size(320, 780);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final confirmed = booking(
          DemoBookingStatus.confirmed,
          paidAt: DateTime(2026, 12, 19),
          kind: kind,
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => showBookingPass(context, confirmed),
                  child: const Text('Show slip'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Show slip'));
        await tester.pumpAndSettle();
        expect(find.text('ONLINE BOOKING'), findsOneWidget);
        expect(find.text('Customer'), findsOneWidget);
        expect(
          find.text(
            kind == ReservationKind.car
                ? 'Vehicle'
                : kind == ReservationKind.stay
                ? 'Stay Details'
                : 'Trip Details',
          ),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
          find.byType(QrImageView),
          350,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          tester.getTopLeft(find.text('Payment Summary')).dy,
          lessThan(tester.getTopLeft(find.byType(QrImageView)).dy),
        );
        expect(
          find.widgetWithText(FilledButton, 'Download Booking Slip'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
