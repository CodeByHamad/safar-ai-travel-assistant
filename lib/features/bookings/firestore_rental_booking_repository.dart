import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'booking_model.dart';

class FirestoreRentalBookingRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _bookings =>
      _db.collection('rentalBookings');

  Future<void> create(DemoBooking booking, String travelerUid) async {
    final draft = booking.details!;
    final ownerUid = draft.propertyId;
    final vehicleId = draft.roomTypeId;
    if (ownerUid == null ||
        vehicleId == null ||
        FirebaseAuth.instance.currentUser?.uid != travelerUid) {
      throw StateError('Choose a published vehicle and sign in again.');
    }
    String location(String prefix) =>
        draft.specifications
            .where((line) => line.startsWith(prefix))
            .map((line) => line.substring(prefix.length).trim())
            .firstOrNull ??
        '';
    final ref = _bookings.doc(booking.reference);
    await _db.runTransaction((tx) async {
      final existing = await tx.get(ref);
      if (existing.exists) {
        if (existing.data()?['travelerUid'] == travelerUid) return;
        throw StateError('Booking reference already exists.');
      }
      final vehicle = await tx.get(
        _db
            .collection('businessProfiles')
            .doc(ownerUid)
            .collection('vehicles')
            .doc(vehicleId),
      );
      if (vehicle.data()?['status'] != 'available' ||
          vehicle.data()?['dailyRate'] != draft.rate) {
        throw StateError(
          'This vehicle is no longer available at the selected price.',
        );
      }
      tx.set(ref, {
        'bookingId': booking.reference,
        'ownerUid': ownerUid,
        'travelerUid': travelerUid,
        'customer': draft.traveler,
        'phone': draft.travelerPhone,
        'email': FirebaseAuth.instance.currentUser?.email ?? '',
        'vehicleId': vehicleId,
        'pickup': location('Pickup:'),
        'dropoff': location('Return:'),
        'startAt': Timestamp.fromDate(draft.dates.start),
        'endAt': Timestamp.fromDate(draft.dates.end),
        'status': 'pending',
        'paymentStatus': 'Pending approval',
        'paymentMethod': 'Online',
        'paymentReference': '',
        'source': 'online',
        'withDriver':
            draft.option.toLowerCase().contains('driver') &&
            !draft.option.toLowerCase().contains('self'),
        'startOdometer': null,
        'endOdometer': null,
        'handoverNotes': '',
        'returnNotes': '',
        'extraCharges': 0,
        'dailyRate': draft.rate,
        'days': draft.quantity,
        'serviceSnapshot': {
          'name': draft.service.name,
          'provider': draft.service.provider,
          'image': draft.service.image,
          'location': draft.service.location,
          'specifications': draft.specifications,
          'requests': draft.requests,
          'guideName': draft.guideName,
          'option': draft.option,
        },
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
    booking.remote = true;
  }

  Stream<List<DemoBooking>> watchTraveler(String uid) => _bookings
      .where('travelerUid', isEqualTo: uid)
      .snapshots()
      .map(
        (snapshot) => snapshot.docs.map((doc) {
          final d = doc.data();
          final view = Map<String, dynamic>.from(
            d['serviceSnapshot'] as Map? ?? {},
          );
          final start = (d['startAt'] as Timestamp).toDate();
          final end = (d['endAt'] as Timestamp).toDate();
          final rate = (d['dailyRate'] as num? ?? 0).toInt();
          final days = (d['days'] as num? ?? 1).toInt();
          final status = switch (d['status']) {
            'awaitingPayment' => DemoBookingStatus.awaitingPayment,
            'confirmed' => DemoBookingStatus.confirmed,
            'active' => DemoBookingStatus.ongoing,
            'completed' => DemoBookingStatus.completed,
            'cancelled' => DemoBookingStatus.cancelled,
            'rejected' => DemoBookingStatus.rejected,
            _ => DemoBookingStatus.pending,
          };
          final service = (
            kind: ReservationKind.car,
            name: view['name'] as String? ?? 'Vehicle',
            provider: view['provider'] as String? ?? 'Rental Company',
            image: view['image'] as String? ?? '',
            location: view['location'] as String? ?? '',
            rate: rate,
            promotionPercent: 0,
            policy: '',
          );
          final draft = ReservationDraft(
            service: service,
            dates: DateTimeRange(start: start, end: end),
            propertyId: d['ownerUid'] as String,
            roomTypeId: d['vehicleId'] as String,
            option: view['option'] as String? ?? '',
            traveler: d['customer'] as String? ?? '',
            travelerPhone: d['phone'] as String? ?? '',
            guideName: view['guideName'] as String? ?? '',
            specifications: (view['specifications'] as List<dynamic>? ?? [])
                .whereType<String>()
                .toList(),
            requests: view['requests'] as String? ?? '',
            inventoryUnits: 1,
            rate: rate,
            quantity: days,
            unit: 'day',
          );
          return DemoBooking(
            service: service.name,
            dates: draft.dates,
            unitPrice: rate,
            quantity: days,
            unit: 'day',
            reference: doc.id,
            details: draft,
            remote: true,
            initialStatus: status,
            guestPhone: draft.travelerPhone,
            requestedAt: (d['createdAt'] as Timestamp?)?.toDate(),
            acceptedAt: (d['acceptedAt'] as Timestamp?)?.toDate(),
            paidAt: (d['paidAt'] as Timestamp?)?.toDate(),
            checkedInAt: status == DemoBookingStatus.ongoing
                ? (d['updatedAt'] as Timestamp?)?.toDate()
                : null,
            rejectionReason: status == DemoBookingStatus.rejected
                ? 'The rental company declined this request.'
                : null,
          );
        }).toList(),
      );

  Future<bool> cancel(DemoBooking booking) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final ref = _bookings.doc(booking.reference);
    return _db.runTransaction((tx) async {
      final snapshot = await tx.get(ref);
      final d = snapshot.data();
      if (d == null ||
          d['travelerUid'] != uid ||
          !['pending', 'awaitingPayment', 'confirmed'].contains(d['status']))
        return false;
      if (d['status'] == 'confirmed' &&
          !(d['startAt'] as Timestamp).toDate().isAfter(DateTime.now()))
        return false;
      final vehicle = _db
          .collection('businessProfiles')
          .doc(d['ownerUid'] as String)
          .collection('vehicles')
          .doc(d['vehicleId'] as String);
      DocumentSnapshot<Map<String, dynamic>>? car;
      if (d['status'] != 'pending') car = await tx.get(vehicle);
      tx.update(ref, {
        'status': 'cancelled',
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (car?.data()?['currentBookingId'] == booking.reference) {
        tx.update(vehicle, {
          'status': 'available',
          'currentBookingId': null,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      return true;
    });
  }
}
