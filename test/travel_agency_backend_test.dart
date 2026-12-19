import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar_ai/features/bookings/booking_model.dart';
import 'package:safar_ai/features/travel_agency/travel_agency_firestore_repository.dart';
import 'package:safar_ai/features/travel_agency/travel_agency_models.dart';
import 'package:safar_ai/features/travel_agency/travel_agency_repository.dart';

void main() {
  test(
    'Firestore package decoding preserves identity, photos and seat holds',
    () {
      final start = DateTime(2027, 1, 10, 8), end = DateTime(2027, 1, 14, 17);
      final p = TravelAgencyFirestoreRepository.packageFrom('p1', {
        'title': 'Hunza',
        'destination': 'Gilgit',
        'description': 'Guided tour',
        'image': 'https://example.test/main.jpg',
        'images': ['detail1', 'detail2'],
        'startAt': Timestamp.fromDate(start),
        'endAt': Timestamp.fromDate(end),
        'price': 45000,
        'capacity': 12,
        'reservedSeats': 5,
        'inclusions': ['Transport', 'Guide'],
        'status': 'published',
      });
      expect(p.id, 'p1');
      expect(p.start, start);
      expect(p.end, end);
      expect(p.images, ['detail1', 'detail2']);
      expect(p.capacity - p.reservedSeats, 7);
    },
  );

  test(
    'owner booking decoding preserves payment verification and traveler UID',
    () {
      final now = DateTime(2027, 1, 1);
      final b = TravelAgencyFirestoreRepository.bookingFrom('booking1', {
        'packageId': 'p1',
        'customer': 'Ali',
        'phone': '03001234567',
        'email': '',
        'travelers': 2,
        'amount': 90000,
        'paymentStatus': 'Payment verified',
        'status': 'confirmed',
        'createdAt': Timestamp.fromDate(now),
        'paidAt': Timestamp.fromDate(now),
        'travelerUid': 'traveler1',
        'seatsHeld': true,
        'discountAmount': 0,
        'source': 'online',
        'paymentMethod': 'Online',
        'paymentReference': 'checked-by-owner',
        'startAt': Timestamp.fromDate(now),
        'endAt': Timestamp.fromDate(now.add(const Duration(days: 4))),
        'unitPrice': 45000,
        'serviceSnapshot': {
          'name': 'Original package name',
          'location': 'Gilgit',
          'image': 'original.jpg',
          'specifications': ['Guide'],
        },
      });
      expect(b.travelerUid, 'traveler1');
      expect(b.paidAt, now);
      expect(b.packageSnapshot!.title, 'Original package name');
      expect(b.packageSnapshot!.price, 45000);
      expect(b.seatsHeld, isTrue);
      expect(b.status, AgencyBookingStatus.confirmed);
    },
  );

  test('agency booking slip remains locked until payment is verified', () {
    final service = (
      kind: ReservationKind.tour,
      name: 'Hunza',
      provider: 'Agency',
      location: 'Gilgit',
      image: 'package',
      rate: 45000,
      promotionPercent: 0,
      policy: '',
    );
    final dates = DateTimeRange(
      start: DateTime(2027, 1, 10),
      end: DateTime(2027, 1, 14),
    );
    final draft = ReservationDraft(
      service: service,
      dates: dates,
      propertyId: 'agency1',
      roomTypeId: 'package1',
      traveler: 'Ali',
      travelerPhone: '03001234567',
      option: 'Scheduled departure',
      guideName: '',
      specifications: ['Transport'],
      requests: '',
      inventoryUnits: 2,
      rate: 45000,
      quantity: 2,
      unit: 'person',
    );
    DemoBooking make(DemoBookingStatus status, {DateTime? paidAt}) =>
        DemoBooking(
          service: service.name,
          dates: dates,
          unitPrice: 45000,
          quantity: 2,
          unit: 'person',
          reference: 'TA-1',
          details: draft,
          remote: true,
          initialStatus: status,
          paidAt: paidAt,
        );
    expect(make(DemoBookingStatus.pending).needsOwnerApproval, isTrue);
    expect(make(DemoBookingStatus.awaitingPayment).hasDemoTicket, isFalse);
    expect(make(DemoBookingStatus.confirmed).hasDemoTicket, isFalse);
    final paid = make(
      DemoBookingStatus.confirmed,
      paidAt: DateTime(2027, 1, 2),
    );
    expect(paid.hasDemoTicket, isTrue);
    expect(paid.ticketPayload, 'SAFAR-AGENCY:TA-1');
  });

  test('unverified agency booking revenue is excluded', () {
    final repo = TravelAgencyRepository();
    repo.bookings.clear();
    AgencyBooking booking(String id, DateTime? paidAt) => AgencyBooking(
      id: id,
      packageId: 'p1',
      customer: 'Ali',
      phone: '12345678',
      email: '',
      travelers: 1,
      amount: 45000,
      paymentStatus: 'Pending verification',
      status: AgencyBookingStatus.confirmed,
      bookedAt: DateTime.now(),
      paidAt: paidAt,
    );
    repo.bookings.addAll([
      booking('unverified', null),
      booking('verified', DateTime.now()),
    ]);
    expect(repo.monthlyRevenue, 45000);
    repo.dispose();
  });
}
