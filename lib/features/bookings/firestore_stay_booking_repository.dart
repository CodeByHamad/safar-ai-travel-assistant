import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'booking_model.dart';

/// Firestore persistence for traveler guest-house requests and owner decisions.
/// Approval reserves room units per night in one transaction.
class FirestoreStayBookingRepository {
  FirestoreStayBookingRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _bookings =>
      _firestore.collection('stayBookings');

  Future<void> create(
    DemoBooking booking, {
    required String travelerUid,
  }) async {
    final draft = booking.details;
    final ownerUid = draft?.propertyId;
    final roomId = draft?.roomTypeId;
    if (draft == null ||
        draft.service.kind != ReservationKind.stay ||
        ownerUid == null ||
        roomId == null ||
        travelerUid.isEmpty) {
      throw ArgumentError(
        'A stay request requires a traveler, owner and room.',
      );
    }
    await _bookings.doc(booking.reference).set({
      ..._encode(booking),
      'travelerUid': travelerUid,
      'ownerUid': ownerUid,
      'roomId': roomId,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    booking.remote = true;
  }

  Future<bool> createWalkIn(DemoBooking booking) async {
    final uid = _auth.currentUser?.uid;
    final draft = booking.details;
    final roomId = draft?.roomTypeId;
    if (uid == null ||
        draft?.propertyId != uid ||
        roomId == null ||
        draft == null ||
        booking.source != DemoBookingSource.walkIn ||
        booking.paidAt == null ||
        booking.walkInPayment == null) {
      return false;
    }
    final reference = _bookings.doc(booking.reference);
    final roomRef = _firestore
        .collection('businessProfiles')
        .doc(uid)
        .collection('rooms')
        .doc(roomId);
    final nights = _inventoryDates(booking.dates.start, booking.dates.end);
    if (nights.isEmpty) return false;
    final inventoryRefs = [
      for (final day in nights)
        roomRef.collection('inventory').doc(_dateKey(day)),
    ];
    final saved = await _firestore.runTransaction<bool>((transaction) async {
      final existing = await transaction.get(reference);
      final roomSnapshot = await transaction.get(roomRef);
      if (existing.exists || !roomSnapshot.exists) return false;
      final room = roomSnapshot.data()!;
      final capacity = (room['units'] as num? ?? 0).toInt();
      final units = draft.inventoryUnits;
      if (room['active'] != true ||
          room['rate'] != draft.rate ||
          units < 1 ||
          units > capacity) {
        return false;
      }
      final inventorySnapshots = <DocumentSnapshot<Map<String, dynamic>>>[];
      for (final inventoryRef in inventoryRefs) {
        inventorySnapshots.add(await transaction.get(inventoryRef));
      }
      for (final inventory in inventorySnapshots) {
        final reserved = (inventory.data()?['reserved'] as num? ?? 0).toInt();
        if (reserved + units > capacity) return false;
      }
      transaction.set(reference, {
        ..._encode(booking),
        'travelerUid': null,
        'ownerUid': uid,
        'roomId': roomId,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      for (var index = 0; index < inventoryRefs.length; index++) {
        final previous = inventorySnapshots[index].data();
        final reservations = Map<String, dynamic>.from(
          previous?['reservations'] as Map? ?? const {},
        )..[booking.reference] = units;
        transaction.set(inventoryRefs[index], {
          'ownerUid': uid,
          'roomId': roomId,
          'date': _dateKey(nights[index]),
          'capacity': capacity,
          'reserved': ((previous?['reserved'] as num? ?? 0).toInt()) + units,
          'reservations': reservations,
          'lastBookingId': booking.reference,
          'updatedAt': FieldValue.serverTimestamp(),
          if (previous == null) 'createdAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
      return true;
    });
    if (saved) booking.remote = true;
    return saved;
  }

  Stream<List<DemoBooking>> watchTraveler(String uid) => _bookings
      .where('travelerUid', isEqualTo: uid)
      .snapshots()
      .map(_decodeSnapshot);

  Stream<List<DemoBooking>> watchOwner(String uid) => _bookings
      .where('ownerUid', isEqualTo: uid)
      .snapshots()
      .map(_decodeSnapshot);

  List<DemoBooking> _decodeSnapshot(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) =>
      snapshot.docs.map((doc) => _decode(doc.id, doc.data())).toList()
        ..sort((a, b) => b.requestedAt.compareTo(a.requestedAt));

  Future<bool> approve(DemoBooking booking) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return false;
    final reference = _bookings.doc(booking.reference);
    final snapshot = await reference.get();
    final data = snapshot.data();
    if (!snapshot.exists || data == null || data['ownerUid'] != uid) {
      return false;
    }
    final roomId = data['roomId'] as String?;
    if (roomId == null) return false;
    final roomRef = _firestore
        .collection('businessProfiles')
        .doc(uid)
        .collection('rooms')
        .doc(roomId);
    final start = _date(data['startAt']);
    final end = _date(data['endAt']);
    final nights = _inventoryDates(start, end);
    if (nights.isEmpty) return false;
    final inventoryRefs = [
      for (final day in nights)
        roomRef.collection('inventory').doc(_dateKey(day)),
    ];
    final now = DateTime.now();
    final paymentDeadline = now.add(const Duration(minutes: 30));
    return _firestore.runTransaction<bool>((transaction) async {
      final bookingSnapshot = await transaction.get(reference);
      final roomSnapshot = await transaction.get(roomRef);
      if (!bookingSnapshot.exists || !roomSnapshot.exists) return false;
      final current = bookingSnapshot.data()!;
      final room = roomSnapshot.data()!;
      if (current['ownerUid'] != uid ||
          current['status'] != DemoBookingStatus.pending.name ||
          room['active'] != true ||
          room['rate'] != current['rate'] ||
          (room['units'] as num? ?? 0) < 1) {
        return false;
      }
      final capacity = (room['units'] as num).toInt();
      final quantity = (current['inventoryUnits'] as num? ?? 0).toInt();
      if (quantity < 1 || quantity > capacity) return false;
      final inventorySnapshots = <DocumentSnapshot<Map<String, dynamic>>>[];
      for (final inventoryRef in inventoryRefs) {
        inventorySnapshots.add(await transaction.get(inventoryRef));
      }
      for (final inventory in inventorySnapshots) {
        final reserved = (inventory.data()?['reserved'] as num? ?? 0).toInt();
        if (reserved + quantity > capacity) return false;
      }
      transaction.update(reference, {
        'status': DemoBookingStatus.awaitingPayment.name,
        'acceptedAt': Timestamp.fromDate(now),
        'acceptedBy': uid,
        'paymentDeadline': Timestamp.fromDate(paymentDeadline),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      for (var index = 0; index < inventoryRefs.length; index++) {
        final previous = inventorySnapshots[index].data();
        final reservations = Map<String, dynamic>.from(
          previous?['reservations'] as Map? ?? const {},
        )..[booking.reference] = quantity;
        transaction.set(inventoryRefs[index], {
          'ownerUid': uid,
          'roomId': roomId,
          'date': _dateKey(nights[index]),
          'capacity': capacity,
          'reserved': ((previous?['reserved'] as num? ?? 0).toInt()) + quantity,
          'reservations': reservations,
          'lastBookingId': booking.reference,
          'updatedAt': FieldValue.serverTimestamp(),
          if (previous == null) 'createdAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
      return true;
    });
  }

  Future<bool> verifyPayment(DemoBooking booking) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return false;
    final reference = _bookings.doc(booking.reference);
    return _firestore.runTransaction<bool>((transaction) async {
      final snapshot = await transaction.get(reference);
      final data = snapshot.data();
      if (!snapshot.exists ||
          data == null ||
          data['ownerUid'] != uid ||
          data['status'] != DemoBookingStatus.awaitingPayment.name ||
          (data['paymentDeadline'] is Timestamp &&
              (data['paymentDeadline'] as Timestamp).toDate().isBefore(
                DateTime.now(),
              ))) {
        return false;
      }
      transaction.update(reference, {
        'status': DemoBookingStatus.confirmed.name,
        'paidAt': FieldValue.serverTimestamp(),
        'paymentVerifiedBy': uid,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return true;
    });
  }

  Future<bool> reject(DemoBooking booking, String reason) async {
    final uid = _auth.currentUser?.uid;
    final cleanReason = reason.trim();
    if (uid == null || cleanReason.isEmpty) return false;
    final reference = _bookings.doc(booking.reference);
    return _firestore.runTransaction<bool>((transaction) async {
      final snapshot = await transaction.get(reference);
      final data = snapshot.data();
      if (!snapshot.exists ||
          data == null ||
          data['ownerUid'] != uid ||
          data['status'] != DemoBookingStatus.pending.name) {
        return false;
      }
      transaction.update(reference, {
        'status': DemoBookingStatus.rejected.name,
        'rejectionReason': cleanReason,
        'rejectedAt': FieldValue.serverTimestamp(),
        'rejectedBy': uid,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return true;
    });
  }

  Future<bool> checkIn(DemoBooking booking, DateTime at) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return false;
    final reference = _bookings.doc(booking.reference);
    return _firestore.runTransaction<bool>((transaction) async {
      final snapshot = await transaction.get(reference);
      final data = snapshot.data();
      if (!snapshot.exists ||
          data == null ||
          data['ownerUid'] != uid ||
          data['status'] != DemoBookingStatus.confirmed.name ||
          data['paidAt'] == null) {
        return false;
      }
      transaction.update(reference, {
        'status': DemoBookingStatus.ongoing.name,
        'checkedInAt': Timestamp.fromDate(at),
        'checkedInBy': uid,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return true;
    });
  }

  Future<bool> checkOut(DemoBooking booking, DateTime at, int charges) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null || charges < 0) return false;
    final reference = _bookings.doc(booking.reference);
    final ownerUid = booking.details?.propertyId;
    final roomId = booking.details?.roomTypeId;
    if (ownerUid != uid || roomId == null) return false;
    final roomRef = _firestore
        .collection('businessProfiles')
        .doc(uid)
        .collection('rooms')
        .doc(roomId);
    final end = DateUtils.dateOnly(booking.dates.end);
    final inventoryRefs = <DocumentReference<Map<String, dynamic>>>[];
    for (
      var day = DateUtils.dateOnly(at);
      day.isBefore(end);
      day = day.add(const Duration(days: 1))
    ) {
      inventoryRefs.add(roomRef.collection('inventory').doc(_dateKey(day)));
    }
    return _firestore.runTransaction<bool>((transaction) async {
      final snapshot = await transaction.get(reference);
      final data = snapshot.data();
      if (!snapshot.exists ||
          data == null ||
          data['ownerUid'] != uid ||
          data['status'] != DemoBookingStatus.ongoing.name ||
          data['checkedInAt'] == null ||
          at.isBefore(_date(data['checkedInAt']))) {
        return false;
      }
      final inventorySnapshots = <DocumentSnapshot<Map<String, dynamic>>>[];
      for (final inventoryRef in inventoryRefs) {
        inventorySnapshots.add(await transaction.get(inventoryRef));
      }
      transaction.update(reference, {
        'status': DemoBookingStatus.completed.name,
        'checkedOutAt': Timestamp.fromDate(at),
        'checkedOutBy': uid,
        'checkoutCharges': charges,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      for (var index = 0; index < inventoryRefs.length; index++) {
        final previous = inventorySnapshots[index].data();
        if (previous == null) continue;
        final reservations = Map<String, dynamic>.from(
          previous['reservations'] as Map? ?? const {},
        );
        final held = (reservations.remove(booking.reference) as num?)?.toInt();
        if (held == null) continue;
        final reserved = (previous['reserved'] as num? ?? 0).toInt();
        transaction.update(inventoryRefs[index], {
          'reserved': (reserved - held).clamp(0, 1 << 30),
          'reservations': reservations,
          'lastBookingId': booking.reference,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      return true;
    });
  }

  Future<StayExtension?> extendStay(
    DemoBooking booking,
    int nights,
    DateTime expectedCheckout,
  ) async {
    final uid = _auth.currentUser?.uid;
    final draft = booking.details;
    final roomId = draft?.roomTypeId;
    if (uid == null ||
        draft?.propertyId != uid ||
        roomId == null ||
        nights < 1) {
      return null;
    }
    final reference = _bookings.doc(booking.reference);
    final roomRef = _firestore
        .collection('businessProfiles')
        .doc(uid)
        .collection('rooms')
        .doc(roomId);
    final newCheckout = expectedCheckout.add(Duration(days: nights));
    final extensionNights = _inventoryDates(expectedCheckout, newCheckout);
    if (extensionNights.isEmpty) return null;
    final inventoryRefs = [
      for (final day in extensionNights)
        roomRef.collection('inventory').doc(_dateKey(day)),
    ];
    return _firestore.runTransaction<StayExtension?>((transaction) async {
      final bookingSnapshot = await transaction.get(reference);
      final roomSnapshot = await transaction.get(roomRef);
      if (!bookingSnapshot.exists || !roomSnapshot.exists) return null;
      final current = bookingSnapshot.data()!;
      final room = roomSnapshot.data()!;
      if (current['ownerUid'] != uid ||
          current['status'] != DemoBookingStatus.ongoing.name ||
          current['checkedInAt'] == null ||
          !_date(current['endAt']).isAtSameMomentAs(expectedCheckout) ||
          room['active'] != true) {
        return null;
      }
      final units = (current['inventoryUnits'] as num? ?? 0).toInt();
      final capacity = (room['units'] as num? ?? 0).toInt();
      if (units < 1 || units > capacity) return null;
      final inventorySnapshots = <DocumentSnapshot<Map<String, dynamic>>>[];
      for (final inventoryRef in inventoryRefs) {
        inventorySnapshots.add(await transaction.get(inventoryRef));
      }
      for (final inventory in inventorySnapshots) {
        final reserved = (inventory.data()?['reserved'] as num? ?? 0).toInt();
        if (reserved + units > capacity) return null;
      }
      final extensionData = (current['extensions'] as List<dynamic>? ?? [])
          .whereType<Map>()
          .map(Map<String, dynamic>.from)
          .toList();
      final slip = (
        reference: '${booking.reference}-EXT-${extensionData.length + 1}',
        dates: DateTimeRange(start: expectedCheckout, end: newCheckout),
        nights: nights,
        rooms: units,
        nightlyRate: (current['unitPrice'] as num? ?? 0).toInt(),
      );
      extensionData.add({
        'reference': slip.reference,
        'startAt': Timestamp.fromDate(slip.dates.start),
        'endAt': Timestamp.fromDate(slip.dates.end),
        'nights': slip.nights,
        'rooms': slip.rooms,
        'nightlyRate': slip.nightlyRate,
      });
      transaction.update(reference, {
        'endAt': Timestamp.fromDate(newCheckout),
        'extensions': extensionData,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      for (var index = 0; index < inventoryRefs.length; index++) {
        final previous = inventorySnapshots[index].data();
        final reservations = Map<String, dynamic>.from(
          previous?['reservations'] as Map? ?? const {},
        )..[booking.reference] = units;
        transaction.set(inventoryRefs[index], {
          'ownerUid': uid,
          'roomId': roomId,
          'date': _dateKey(extensionNights[index]),
          'capacity': capacity,
          'reserved': ((previous?['reserved'] as num? ?? 0).toInt()) + units,
          'reservations': reservations,
          'lastBookingId': booking.reference,
          'updatedAt': FieldValue.serverTimestamp(),
          if (previous == null) 'createdAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
      return slip;
    });
  }

  Future<bool> updateTravelerStatus(
    DemoBooking booking,
    DemoBookingStatus next,
  ) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null ||
        (next != DemoBookingStatus.cancelled &&
            next != DemoBookingStatus.expired)) {
      return false;
    }
    final reference = _bookings.doc(booking.reference);
    final initial = await reference.get();
    final data = initial.data();
    if (!initial.exists || data == null) {
      return false;
    }
    final oldStatus = DemoBookingStatus.values.byName(data['status'] as String);
    if (next == DemoBookingStatus.expired) {
      final deadline = _optionalDate(data['paymentDeadline']);
      if ((data['travelerUid'] != uid && data['ownerUid'] != uid) ||
          oldStatus != DemoBookingStatus.awaitingPayment ||
          deadline == null ||
          DateTime.now().isBefore(deadline)) {
        return false;
      }
    } else {
      if (data['travelerUid'] != uid) return false;
      if (next == DemoBookingStatus.confirmed &&
          oldStatus != DemoBookingStatus.awaitingPayment) {
        return false;
      }
      if (next == DemoBookingStatus.cancelled &&
          oldStatus != DemoBookingStatus.pending &&
          oldStatus != DemoBookingStatus.awaitingPayment &&
          oldStatus != DemoBookingStatus.confirmed) {
        return false;
      }
    }
    final ownerUid = data['ownerUid'] as String;
    final roomId = data['roomId'] as String;
    final roomRef = _firestore
        .collection('businessProfiles')
        .doc(ownerUid)
        .collection('rooms')
        .doc(roomId);
    final inventoryRefs =
        (next == DemoBookingStatus.cancelled ||
                next == DemoBookingStatus.expired) &&
            oldStatus != DemoBookingStatus.pending
        ? [
            for (final day in _inventoryDates(
              _date(data['startAt']),
              _date(data['endAt']),
            ))
              roomRef.collection('inventory').doc(_dateKey(day)),
          ]
        : <DocumentReference<Map<String, dynamic>>>[];
    return _firestore.runTransaction<bool>((transaction) async {
      final snapshot = await transaction.get(reference);
      if (!snapshot.exists) return false;
      final current = snapshot.data()!;
      final isExpired = next == DemoBookingStatus.expired;
      final actorCanUpdate = isExpired
          ? (current['travelerUid'] == uid || current['ownerUid'] == uid)
          : current['travelerUid'] == uid;
      final deadline = _optionalDate(current['paymentDeadline']);
      if (!actorCanUpdate ||
          current['status'] != oldStatus.name ||
          (isExpired &&
              (deadline == null || DateTime.now().isBefore(deadline)))) {
        return false;
      }
      final inventorySnapshots = <DocumentSnapshot<Map<String, dynamic>>>[];
      for (final inventoryRef in inventoryRefs) {
        inventorySnapshots.add(await transaction.get(inventoryRef));
      }
      transaction.update(reference, {
        'status': next.name,
        if (next == DemoBookingStatus.confirmed)
          'paidAt': FieldValue.serverTimestamp(),
        if (next == DemoBookingStatus.cancelled)
          'cancelledAt': FieldValue.serverTimestamp(),
        if (next == DemoBookingStatus.expired)
          'expiredAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (inventoryRefs.isNotEmpty) {
        for (var index = 0; index < inventoryRefs.length; index++) {
          final previous = inventorySnapshots[index].data();
          if (previous == null) continue;
          final reservations = Map<String, dynamic>.from(
            previous['reservations'] as Map? ?? const {},
          );
          final held = (reservations.remove(booking.reference) as num?)
              ?.toInt();
          if (held == null) continue;
          final reserved = (previous['reserved'] as num? ?? 0).toInt();
          transaction.update(inventoryRefs[index], {
            'reserved': (reserved - held).clamp(0, 1 << 30),
            'reservations': reservations,
            'lastBookingId': booking.reference,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      }
      return true;
    });
  }

  Map<String, dynamic> _encode(DemoBooking booking) {
    final draft = booking.details!;
    return {
      'reference': booking.reference,
      'service': booking.service,
      'kind': draft.service.kind.name,
      'provider': draft.service.provider,
      'location': draft.service.location,
      'image': draft.service.image,
      'promotionPercent': draft.service.promotionPercent,
      'policy': draft.service.policy,
      'startAt': Timestamp.fromDate(booking.originalDates.start),
      'endAt': Timestamp.fromDate(booking.dates.end),
      'originalEndAt': Timestamp.fromDate(booking.originalDates.end),
      'option': draft.option,
      'traveler': draft.traveler,
      'guideName': draft.guideName,
      'propertyId': draft.propertyId,
      'roomTypeId': draft.roomTypeId,
      'guestCount': draft.guestCount,
      'promotionId': draft.promotionId,
      'promotionTitle': draft.promotionTitle,
      'discountSnapshot': draft.discountSnapshot,
      'specifications': draft.specifications,
      'requests': draft.requests,
      'inventoryUnits': draft.inventoryUnits,
      'rate': draft.rate,
      'quantity': draft.quantity,
      'unit': draft.unit,
      'additionalCharges': draft.additionalCharges,
      'unitPrice': booking.unitPrice,
      'discount': booking.discount,
      'additionalBookingCharges': booking.additionalCharges,
      'status': booking.status.name,
      'requestedAt': Timestamp.fromDate(booking.requestedAt),
      'acceptedAt': _timestamp(booking.acceptedAt),
      'rejectedAt': _timestamp(booking.rejectedAt),
      'cancelledAt': _timestamp(booking.cancelledAt),
      'rejectionReason': booking.rejectionReason,
      'acceptedBy': booking.acceptedBy,
      'rejectedBy': booking.rejectedBy,
      'paymentDeadline': _timestamp(booking.paymentDeadline),
      'paidAt': _timestamp(booking.paidAt),
      if (booking.paymentVerifiedBy != null)
        'paymentVerifiedBy': booking.paymentVerifiedBy,
      'checkedInAt': _timestamp(booking.checkedInAt),
      'checkedOutAt': _timestamp(booking.checkedOutAt),
      'checkedInBy': booking.checkedInBy,
      'checkedOutBy': booking.checkedOutBy,
      'checkoutCharges': booking.checkoutCharges,
      'source': booking.source.name,
      'walkInPayment': booking.walkInPayment?.name,
      'guestPhone': booking.guestPhone,
      'paymentReference': booking.paymentReference,
      'assignedRoomNumbers': booking.assignedRoomNumbers,
      'extensions': [
        for (final extension in booking.extensions)
          {
            'reference': extension.reference,
            'startAt': Timestamp.fromDate(extension.dates.start),
            'endAt': Timestamp.fromDate(extension.dates.end),
            'nights': extension.nights,
            'rooms': extension.rooms,
            'nightlyRate': extension.nightlyRate,
          },
      ],
    };
  }

  DemoBooking _decode(String id, Map<String, dynamic> data) {
    final kind = ReservationKind.values.byName(data['kind'] as String);
    final start = _date(data['startAt']);
    final end = _date(data['endAt']);
    final originalEnd = _optionalDate(data['originalEndAt']) ?? end;
    final service = (
      kind: kind,
      name: data['service'] as String? ?? 'Guest House',
      provider: data['provider'] as String? ?? '',
      location: data['location'] as String? ?? '',
      image: data['image'] as String? ?? 'guest_exterior',
      rate: (data['rate'] as num? ?? 0).toInt(),
      promotionPercent: (data['promotionPercent'] as num? ?? 0).toInt(),
      policy: data['policy'] as String? ?? '',
    );
    final draft = ReservationDraft(
      service: service,
      dates: DateTimeRange(start: start, end: originalEnd),
      option: data['option'] as String? ?? 'Room',
      traveler: data['traveler'] as String? ?? 'Traveler',
      travelerPhone: data['guestPhone'] as String? ?? '',
      guideName: data['guideName'] as String? ?? '',
      propertyId: data['propertyId'] as String?,
      roomTypeId: data['roomTypeId'] as String?,
      guestCount: (data['guestCount'] as num?)?.toInt(),
      promotionId: data['promotionId'] as String?,
      promotionTitle: data['promotionTitle'] as String?,
      discountSnapshot: (data['discountSnapshot'] as num?)?.toInt(),
      specifications: (data['specifications'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(),
      requests: data['requests'] as String? ?? '',
      inventoryUnits: (data['inventoryUnits'] as num? ?? 1).toInt(),
      rate: (data['rate'] as num? ?? 0).toInt(),
      quantity: (data['quantity'] as num? ?? 1).toInt(),
      unit: data['unit'] as String? ?? 'room',
      additionalCharges: (data['additionalCharges'] as num? ?? 0).toInt(),
    );
    final booking =
        DemoBooking(
            service: data['service'] as String? ?? 'Guest House',
            dates: DateTimeRange(start: start, end: originalEnd),
            unitPrice: (data['unitPrice'] as num? ?? 0).toInt(),
            quantity: (data['quantity'] as num? ?? 1).toInt(),
            unit: data['unit'] as String? ?? 'room',
            reference: id,
            details: draft,
            remote: true,
            discount: (data['discount'] as num? ?? 0).toInt(),
            additionalCharges: (data['additionalBookingCharges'] as num? ?? 0)
                .toInt(),
            initialStatus: DemoBookingStatus.values.byName(
              data['status'] as String? ?? DemoBookingStatus.pending.name,
            ),
            requestedAt: _date(data['requestedAt']),
            acceptedAt: _optionalDate(data['acceptedAt']),
            rejectedAt: _optionalDate(data['rejectedAt']),
            cancelledAt: _optionalDate(data['cancelledAt']),
            rejectionReason: data['rejectionReason'] as String?,
            acceptedBy: data['acceptedBy'] as String?,
            rejectedBy: data['rejectedBy'] as String?,
            paymentDeadline: _optionalDate(data['paymentDeadline']),
            paidAt: _optionalDate(data['paidAt']),
            paymentVerifiedBy: data['paymentVerifiedBy'] as String?,
            checkedInAt: _optionalDate(data['checkedInAt']),
            checkedOutAt: _optionalDate(data['checkedOutAt']),
            source: DemoBookingSource.values.byName(
              data['source'] as String? ?? DemoBookingSource.online.name,
            ),
            walkInPayment: data['walkInPayment'] == null
                ? null
                : WalkInPayment.values.byName(data['walkInPayment'] as String),
            guestPhone: data['guestPhone'] as String?,
            paymentReference: data['paymentReference'] as String?,
            assignedRoomNumbers:
                (data['assignedRoomNumbers'] as List<dynamic>? ?? const [])
                    .whereType<String>()
                    .toList(),
          )
          ..checkedInBy = data['checkedInBy'] as String?
          ..checkedOutBy = data['checkedOutBy'] as String?
          ..checkoutCharges = (data['checkoutCharges'] as num? ?? 0).toInt()
          ..restoreExtensions(_decodeExtensions(data['extensions']));
    return booking;
  }

  List<DateTime> _inventoryDates(DateTime start, DateTime end) {
    var date = DateUtils.dateOnly(start);
    final finalDate = DateUtils.dateOnly(end);
    final days = <DateTime>[];
    while (date.isBefore(finalDate)) {
      days.add(date);
      date = date.add(const Duration(days: 1));
    }
    return days;
  }

  String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}'
      '${date.month.toString().padLeft(2, '0')}'
      '${date.day.toString().padLeft(2, '0')}';

  Timestamp? _timestamp(DateTime? date) =>
      date == null ? null : Timestamp.fromDate(date);

  DateTime _date(Object? value) =>
      value is Timestamp ? value.toDate() : value as DateTime;

  DateTime? _optionalDate(Object? value) => value == null ? null : _date(value);

  List<StayExtension> _decodeExtensions(Object? value) =>
      (value as List<dynamic>? ?? const []).whereType<Map>().map((entry) {
        final data = Map<String, dynamic>.from(entry);
        return (
          reference: data['reference'] as String,
          dates: DateTimeRange(
            start: _date(data['startAt']),
            end: _date(data['endAt']),
          ),
          nights: (data['nights'] as num).toInt(),
          rooms: (data['rooms'] as num).toInt(),
          nightlyRate: (data['nightlyRate'] as num).toInt(),
        );
      }).toList();
}
