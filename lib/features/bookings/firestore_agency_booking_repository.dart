import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'booking_model.dart';

class FirestoreAgencyBookingRepository {
  final _db = FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _records =>
      _db.collection('agencyBookings');
  Future<void> create(DemoBooking booking, String uid) async {
    final d = booking.details!;
    if (FirebaseAuth.instance.currentUser?.uid != uid ||
        d.propertyId == null ||
        d.roomTypeId == null) {
      throw StateError('Choose a published package and sign in again.');
    }
    final ref = _records.doc(booking.reference);
    await _db.runTransaction((tx) async {
      final old = await tx.get(ref);
      if (old.exists) {
        if (old.data()?['travelerUid'] == uid) return;
        throw StateError('Booking reference already exists.');
      }
      final p = (await tx.get(
        _db
            .collection('businessProfiles')
            .doc(d.propertyId)
            .collection('packages')
            .doc(d.roomTypeId),
      )).data();
      if (p == null ||
          p['status'] != 'published' ||
          p['price'] != d.rate ||
          (p['startAt'] as Timestamp).toDate() != d.dates.start ||
          (p['endAt'] as Timestamp).toDate() != d.dates.end ||
          (p['reservedSeats'] as num) + d.quantity > (p['capacity'] as num)) {
        throw StateError('This package has changed or has insufficient seats.');
      }
      var discount = 0;
      if (d.promotionId != null) {
        final offer = (await tx.get(
          _db
              .collection('businessProfiles')
              .doc(d.propertyId)
              .collection('agencyDeals')
              .doc(d.promotionId),
        )).data();
        if (offer == null ||
            offer['published'] != true ||
            offer['ended'] != false ||
            d.quantity < (offer['minimumTravelers'] as num) ||
            ((offer['packageIds'] as List).isNotEmpty &&
                !(offer['packageIds'] as List).contains(d.roomTypeId)) ||
            (offer['startAt'] as Timestamp).toDate().isAfter(DateTime.now()) ||
            (offer['endAt'] as Timestamp)
                .toDate()
                .add(const Duration(days: 1))
                .isBefore(DateTime.now())) {
          throw StateError(
            'The selected deal is no longer available. Review the booking again.',
          );
        }
        final value = (offer['discountValue'] as num).toInt();
        discount =
            (offer['discountType'] == 'percent'
                    ? d.rate * d.quantity * value ~/ 100
                    : value * d.quantity)
                .clamp(0, d.rate * d.quantity);
      }
      if (discount != (d.discountSnapshot ?? 0))
        throw StateError(
          'The package discount has changed. Review your booking again.',
        );
      tx.set(ref, {
        'ownerUid': d.propertyId,
        'travelerUid': uid,
        'packageId': d.roomTypeId,
        'customer': d.traveler,
        'phone': d.travelerPhone,
        'email': FirebaseAuth.instance.currentUser?.email ?? '',
        'travelers': d.quantity,
        'unitPrice': d.rate,
        'amount': d.rate * d.quantity - discount,
        'discountAmount': discount,
        'dealId': d.promotionId,
        'status': 'pending',
        'seatsHeld': false,
        'source': 'online',
        'startAt': p['startAt'],
        'endAt': p['endAt'],
        'paymentMethod': 'Online',
        'paymentReference': '',
        'paymentStatus': 'Pending approval',
        'serviceSnapshot': {
          'name': p['title'],
          'provider': p['agencyName'],
          'image': p['image'],
          'location': p['destination'],
          'specifications': p['inclusions'],
          'requests': d.requests,
          'guideName': d.guideName,
        },
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
    booking.remote = true;
  }

  Stream<List<DemoBooking>> watchTraveler(String uid) => _records
      .where('travelerUid', isEqualTo: uid)
      .snapshots()
      .map(
        (s) => s.docs.map((doc) {
          final d = doc.data();
          final v = Map<String, dynamic>.from(d['serviceSnapshot'] as Map);
          final rate = (d['unitPrice'] as num).toInt();
          final count = (d['travelers'] as num).toInt();
          final dates = DateTimeRange(
            start: (d['startAt'] as Timestamp).toDate(),
            end: (d['endAt'] as Timestamp).toDate(),
          );
          final service = (
            kind: ReservationKind.tour,
            name: v['name'] as String,
            provider: v['provider'] as String,
            image: v['image'] as String,
            location: v['location'] as String,
            rate: rate,
            promotionPercent: 0,
            policy: '',
          );
          final draft = ReservationDraft(
            service: service,
            dates: dates,
            propertyId: d['ownerUid'] as String,
            roomTypeId: d['packageId'] as String,
            traveler: d['customer'] as String,
            travelerPhone: d['phone'] as String,
            promotionId: d['dealId'] as String?,
            discountSnapshot: (d['discountAmount'] as num).toInt(),
            option: 'Scheduled departure',
            guideName: v['guideName'] as String? ?? '',
            specifications: (v['specifications'] as List? ?? [])
                .whereType<String>()
                .toList(),
            requests: v['requests'] as String? ?? '',
            inventoryUnits: count,
            rate: rate,
            quantity: count,
            unit: 'person',
          );
          return DemoBooking(
            service: service.name,
            dates: dates,
            unitPrice: rate,
            quantity: count,
            unit: 'person',
            discount: (d['discountAmount'] as num).toInt(),
            reference: doc.id,
            remote: true,
            details: draft,
            initialStatus: DemoBookingStatus.values.byName(
              d['status'] as String,
            ),
            guestPhone: draft.travelerPhone,
            requestedAt: (d['createdAt'] as Timestamp?)?.toDate(),
            acceptedAt: (d['acceptedAt'] as Timestamp?)?.toDate(),
            paidAt: (d['paidAt'] as Timestamp?)?.toDate(),
          );
        }).toList(),
      );

  Future<bool> cancel(DemoBooking booking) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return _db.runTransaction((tx) async {
      final ref = _records.doc(booking.reference);
      final b = (await tx.get(ref)).data();
      if (b == null ||
          b['travelerUid'] != uid ||
          !['pending', 'awaitingPayment', 'confirmed'].contains(b['status']) ||
          !(b['startAt'] as Timestamp).toDate().isAfter(DateTime.now()))
        return false;
      final p = _db
          .collection('businessProfiles')
          .doc(b['ownerUid'] as String)
          .collection('packages')
          .doc(b['packageId'] as String);
      final data = b['seatsHeld'] == true ? (await tx.get(p)).data() : null;
      tx.update(ref, {
        'status': 'cancelled',
        'seatsHeld': false,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (data != null)
        tx.update(p, {
          'reservedSeats':
              (data['reservedSeats'] as num) - (b['travelers'] as num),
          'lastBookingId': booking.reference,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      return true;
    });
  }
}
