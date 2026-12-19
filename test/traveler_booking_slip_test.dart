import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar_ai/features/bookings/booking_model.dart';
import 'package:safar_ai/features/bookings/booking_pass.dart';
import 'package:qr_flutter/qr_flutter.dart';

DemoBooking booking(DemoBookingStatus status, {DateTime? paidAt}) {
  final dates = DateTimeRange(
    start: DateTime(2027, 1, 1, 9),
    end: DateTime(2027, 1, 3, 9),
  );
  final service = (
    kind: ReservationKind.car, name: 'Toyota Prado',
    provider: 'Test Rentals', location: 'Gilgit', image: '',
    rate: 10000, promotionPercent: 0, policy: '',
  );
  return DemoBooking(
    service: service.name, dates: dates, unitPrice: 10000,
    quantity: 2, unit: 'day', reference: 'TEST-RENTAL-1',
    initialStatus: status, paidAt: paidAt,
    details: ReservationDraft(
      service: service, dates: dates, option: 'Self-drive',
      traveler: 'Test Traveler', travelerPhone: '03001234567',
      specifications: ['Pickup: Gilgit Airport', 'Return: Gilgit'],
      requests: 'Morning pickup', inventoryUnits: 1, rate: 10000,
      quantity: 2, unit: 'day',
    ),
  );
}

void main() {
  test('booking QR requires confirmation and a verified payment timestamp', () {
    expect(booking(DemoBookingStatus.pending).hasDemoTicket, isFalse);
    expect(booking(DemoBookingStatus.awaitingPayment).hasDemoTicket, isFalse);
    expect(booking(DemoBookingStatus.confirmed).hasDemoTicket, isFalse);
    final confirmed = booking(DemoBookingStatus.confirmed, paidAt: DateTime(2026, 12, 19));
    expect(confirmed.hasDemoTicket, isTrue);
    expect(confirmed.ticketPayload, 'SAFAR-RENTAL:TEST-RENTAL-1');
    expect(booking(DemoBookingStatus.cancelled, paidAt: DateTime.now()).hasDemoTicket, isFalse);
  });

  testWidgets('confirmed traveler downloads complete booking details and QR', (tester) async {
    Map<dynamic, dynamic>? exported;
    const channel = MethodChannel('safar/rental_slip');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'downloadTravelerPdf');
      exported = call.arguments as Map<dynamic, dynamic>;
      return 'Safar_Booking_TEST-RENTAL-1.pdf';
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    final confirmed = booking(DemoBookingStatus.confirmed, paidAt: DateTime(2026, 12, 19));
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) =>
      Scaffold(body: TextButton(
        onPressed: () => showBookingPass(context, confirmed),
        child: const Text('Show slip'),
      )),
    )));
    await tester.tap(find.text('Show slip'));
    await tester.pumpAndSettle();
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
    final rows = exported?['rows'] as List<dynamic>;
    expect(rows.singleWhere((dynamic row) => row['label'] == 'Total Paid')['value'], 'PKR 20,000');
    expect(rows.singleWhere((dynamic row) => row['label'] == 'Special Requests')['value'], 'Morning pickup');
    expect(tester.takeException(), isNull);
  });
}
