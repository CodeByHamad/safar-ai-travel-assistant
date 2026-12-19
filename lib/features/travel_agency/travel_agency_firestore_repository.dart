import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../auth/registration_cover_uploader.dart';
import 'travel_agency_models.dart';

/// Agency records are scoped to the authenticated business. Bookings are shared
/// documents; package seat holds and booking transitions commit together.
class TravelAgencyFirestoreRepository {
  TravelAgencyFirestoreRepository(this.ownerUid);
  final String ownerUid;
  final _db = FirebaseFirestore.instance;
  final _uploader = RegistrationCoverUploader();
  DocumentReference<Map<String, dynamic>> get business =>
      _db.collection('businessProfiles').doc(ownerUid);
  CollectionReference<Map<String, dynamic>> collection(String name) =>
      business.collection(name);
  CollectionReference<Map<String, dynamic>> get bookings =>
      _db.collection('agencyBookings');

  User get owner {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.uid != ownerUid) {
      throw StateError('Sign in as this travel agency owner.');
    }
    return user;
  }

  Stream<List<AgencyPackage>> watchPackages() =>
      collection('packages')
          .snapshots()
          .map((s) => s.docs.map((d) => packageFrom(d.id, d.data())).toList());
  Stream<List<AgencyDeal>> watchDeals() =>
      collection('agencyDeals')
          .snapshots()
          .map((s) => s.docs.map((d) => dealFrom(d.id, d.data())).toList());
  Stream<List<AgencyBooking>> watchBookings() => bookings
      .where('ownerUid', isEqualTo: ownerUid)
      .snapshots()
      .map(
        (s) =>
            s.docs.map((d) => bookingFrom(d.id, d.data())).toList()
              ..sort((a, b) => b.bookedAt.compareTo(a.bookedAt)),
      );
  Stream<List<AgencyNotification>> watchNotifications() =>
      collection('agencyNotifications')
          .orderBy('createdAt', descending: true)
          .limit(300)
          .snapshots()
          .map(
            (s) => s.docs.map((d) {
              final v = d.data();
              return AgencyNotification(
                id: d.id,
                title: v['title'] as String,
                message: v['message'] as String,
                time: date(v['createdAt']),
                icon: Icons.notifications_outlined,
                bookingId: v['bookingId'] as String?,
                packageId: v['packageId'] as String?,
                dealId: v['dealId'] as String?,
                read: v['read'] == true,
              );
            }).toList(),
          );

  Future<AgencyPackage> savePackage(AgencyPackage p) async {
    final user = owner;
    if (p.images.length > 4 ||
        p.capacity < 1 ||
        p.price < 1 ||
        !p.end.isAfter(p.start)) {
      throw StateError('Check the package dates, price, capacity and images.');
    }
    final image = await _uploader.uploadAgencyPhoto(
      user,
      p.image,
      resource: 'packages',
      id: p.id,
      slot: 'main',
    );
    final images = <String>[];
    for (var i = 0; i < p.images.length; i++) {
      images.add(
        await _uploader.uploadAgencyPhoto(
          user,
          p.images[i],
          resource: 'packages',
          id: p.id,
          slot: 'supporting${i + 1}',
        ),
      );
    }
    final profile = (await business.get()).data()!;
    final ref = collection('packages').doc(p.id);
    await _db.runTransaction((tx) async {
      final existing = await tx.get(ref);
      final old = existing.data();
      final held = (old?['reservedSeats'] as num? ?? 0).toInt();
      if (p.capacity < held)
        throw StateError('Capacity cannot be below reserved seats.');
      if (held > 0 &&
          (date(old!['startAt']) != p.start || date(old['endAt']) != p.end)) {
        throw StateError(
          'A departure with reservations cannot be rescheduled.',
        );
      }
      tx.set(ref, {
        'ownerUid': ownerUid,
        'title': p.title,
        'destination': p.destination,
        'description': p.description,
        'image': image,
        'images': images,
        'startAt': Timestamp.fromDate(p.start),
        'endAt': Timestamp.fromDate(p.end),
        'price': p.price,
        'capacity': p.capacity,
        'reservedSeats': held,
        'lastBookingId': old?['lastBookingId'],
        'inclusions': p.inclusions,
        'status': p.status.name,
        'agencyName': profile['businessName'],
        'agencyPhone': profile['phone'],
        'agencyAddress': profile['address'],
        'createdAt': old?['createdAt'] ?? FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
    return packageFrom(p.id, (await ref.get()).data()!);
  }

  Future<void> packageStatus(String id, AgencyPackageStatus status) async {
    owner;
    final current = (await collection('packages').doc(id).get()).data();
    if ((current?['reservedSeats'] as num? ?? 0) > 0 &&
        current?['status'] != status.name)
      throw StateError(
        'This departure has reserved seats. Complete or cancel its bookings first.',
      );
    await collection('packages').doc(id).update({
      'status': status.name,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Preserve package and price history even when the owner removes a listing.
  Future<void> removePackage(String id) =>
      packageStatus(id, AgencyPackageStatus.archived);

  Future<AgencyDeal> saveDeal(AgencyDeal d) async {
    final user = owner;
    if (d.images.length > 4)
      throw StateError('Choose up to four supporting images.');
    final image = await _uploader.uploadAgencyPhoto(
      user,
      d.image,
      resource: 'deals',
      id: d.id,
      slot: 'main',
    );
    final images = <String>[];
    for (var i = 0; i < d.images.length; i++) {
      images.add(
        await _uploader.uploadAgencyPhoto(
          user,
          d.images[i],
          resource: 'deals',
          id: d.id,
          slot: 'supporting${i + 1}',
        ),
      );
    }
    final ref = collection('agencyDeals').doc(d.id);
    await _db.runTransaction((tx) async {
      final old = await tx.get(ref);
      if (d.redemptionLimit != null &&
          d.redemptionLimit! < (old.data()?['redemptions'] as num? ?? 0))
        throw StateError(
          'The redemption limit is below the number already used.',
        );
      tx.set(ref, {
        'ownerUid': ownerUid,
        'title': d.title,
        'description': d.description,
        'image': image,
        'images': images,
        'terms': d.terms,
        'packageIds': d.packageIds.toList(),
        'discountType': d.discountType.name,
        'discountValue': d.discountValue,
        'minimumTravelers': d.minimumTravelers,
        'redemptionLimit': d.redemptionLimit,
        'redemptions': old.data()?['redemptions'] ?? 0,
        'published': d.published,
        'ended': d.ended,
        'startAt': Timestamp.fromDate(d.start),
        'endAt': Timestamp.fromDate(d.end),
        'createdAt': old.data()?['createdAt'] ?? FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
    return dealFrom(d.id, (await ref.get()).data()!);
  }

  Future<void> endDeal(String id) async {
    owner;
    await collection('agencyDeals')
        .doc(id)
        .update({'ended': true, 'updatedAt': FieldValue.serverTimestamp()});
  }

  Future<void> updateBooking(String id, AgencyBookingStatus target) async {
    owner;
    await _db.runTransaction((tx) async {
      final ref = bookings.doc(id);
      final d = (await tx.get(ref)).data();
      if (d == null || d['ownerUid'] != ownerUid)
        throw StateError('Booking not found.');
      final current = d['status'];
      final next = target.name;
      if (!((current == 'pending' && next == 'awaitingPayment') ||
          (current == 'awaitingPayment' && next == 'confirmed') ||
          (current == 'confirmed' && next == 'completed') ||
          (['pending', 'awaitingPayment', 'confirmed'].contains(current) &&
              next == 'cancelled'))) {
        throw StateError(
          'This booking has changed. Refresh before trying again.',
        );
      }
      final pkgRef = collection('packages').doc(d['packageId'] as String);
      final p = (await tx.get(pkgRef)).data();
      if (p == null) throw StateError('Package no longer exists.');
      var held = (p['reservedSeats'] as num).toInt();
      final count = (d['travelers'] as num).toInt();
      var seatsHeld = d['seatsHeld'] == true;
      if (next == 'awaitingPayment') {
        if (p['status'] != 'published' ||
            !date(p['startAt']).isAfter(DateTime.now()) ||
            held + count > (p['capacity'] as num)) {
          throw StateError(
            'There are not enough available seats for this departure.',
          );
        }
        if (date(p['startAt']) != date(d['startAt']) ||
            date(p['endAt']) != date(d['endAt'])) {
          throw StateError(
            'This departure has changed. Ask the traveler to submit a new request.',
          );
        }
        if (d['dealId'] != null) {
          final dealRef = collection('agencyDeals').doc(d['dealId'] as String);
          final offer = (await tx.get(dealRef)).data();
          if (offer == null)
            throw StateError('The booking deal no longer exists.');
          final deal = dealFrom(dealRef.id, offer);
          final used = (offer['redemptions'] as num? ?? 0).toInt();
          if (deal.statusAt(DateTime.now()) != AgencyDealStatus.active ||
              (deal.redemptionLimit != null && used >= deal.redemptionLimit!))
            throw StateError('The booking deal is no longer eligible.');
          tx.update(dealRef, {
            'redemptions': used + 1,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
        held += count;
        seatsHeld = true;
      } else if (['cancelled', 'completed'].contains(next) && seatsHeld) {
        held -= count;
        seatsHeld = false;
      }
      if (next == 'completed' && date(d['endAt']).isAfter(DateTime.now())) {
        throw StateError('This trip has not finished yet.');
      }
      if (held != p['reservedSeats']) {
        tx.update(pkgRef, {
          'reservedSeats': held,
          'lastBookingId': id,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      tx.update(ref, {
        'status': next,
        'seatsHeld': seatsHeld,
        'paymentStatus': next == 'confirmed'
            ? 'Payment verified'
            : next == 'awaitingPayment'
            ? 'Awaiting payment'
            : d['paymentStatus'],
        if (next == 'awaitingPayment')
          'acceptedAt': FieldValue.serverTimestamp(),
        if (next == 'confirmed') ...{
          'paidAt': FieldValue.serverTimestamp(),
          'paymentVerifiedBy': ownerUid,
        },
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> saveWalkIn(AgencyBooking b) async {
    owner;
    final ref = bookings.doc(b.id);
    await _db.runTransaction((tx) async {
      final prior = await tx.get(ref);
      if (prior.exists) return;
      final pkgRef = collection('packages').doc(b.packageId);
      final p = (await tx.get(pkgRef)).data();
      if (p == null ||
          p['status'] != 'published' ||
          !date(p['startAt']).isAfter(DateTime.now()) ||
          (p['reservedSeats'] as num) + b.travelers > (p['capacity'] as num)) {
        throw StateError('This departure has insufficient available seats.');
      }
      if (b.amount + b.discountAmount != (p['price'] as num) * b.travelers)
        throw StateError(
          'The package price has changed. Review the booking again.',
        );
      if (b.dealId != null) {
        final deal = (await tx.get(collection('agencyDeals').doc(b.dealId)))
            .data();
        if (deal == null) throw StateError('The selected deal is unavailable.');
        final d = dealFrom(b.dealId!, deal);
        if (d.statusAt(DateTime.now()) != AgencyDealStatus.active ||
            (d.packageIds.isNotEmpty && !d.packageIds.contains(b.packageId)) ||
            b.travelers < d.minimumTravelers)
          throw StateError('The deal is no longer eligible.');
        // Redemption limits require a shared counter; enforce atomically.
        final used = (deal['redemptions'] as num? ?? 0).toInt();
        if (d.redemptionLimit != null && used >= d.redemptionLimit!) {
          throw StateError('The deal redemption limit has been reached.');
        }
        tx.update(collection('agencyDeals').doc(b.dealId), {
          'redemptions': used + 1,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      tx.set(ref, {
        'ownerUid': ownerUid,
        'travelerUid': null,
        'packageId': b.packageId,
        'customer': b.customer,
        'phone': b.phone,
        'email': b.email,
        'travelers': b.travelers,
        'amount': b.amount,
        'unitPrice': p['price'],
        'discountAmount': b.discountAmount,
        'dealId': b.dealId,
        'status': 'confirmed',
        'seatsHeld': true,
        'source': 'walkIn',
        'startAt': p['startAt'],
        'endAt': p['endAt'],
        'serviceSnapshot': {
          'name': p['title'],
          'provider': p['agencyName'],
          'image': p['image'],
          'location': p['destination'],
          'specifications': p['inclusions'],
        },
        'paymentMethod': b.paymentMethod,
        'paymentReference': b.paymentReference,
        'paymentStatus': 'Payment verified',
        'paymentVerifiedBy': ownerUid,
        'paidAt': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      tx.update(pkgRef, {
        'reservedSeats': (p['reservedSeats'] as num) + b.travelers,
        'lastBookingId': b.id,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> saveSettings(Map<String, dynamic> values) async {
    final user = owner;
    if (values['walkInBankQr'] is String) {
      values['walkInBankQr'] = await _uploader.uploadAgencyPhoto(
        user,
        values['walkInBankQr'] as String,
        resource: 'settings',
        id: 'payment',
        slot: 'main',
      );
    }
    final batch = _db.batch();
    batch.set(collection('agencySettings').doc('company'), {
      'ownerUid': ownerUid,
      ...values,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    final publicUpdates = <String, dynamic>{};
    const mapping = {
      'name': 'businessName',
      'address': 'address',
      'phone': 'phone',
      'email': 'email',
      'description': 'description',
      'areas': 'operatingAreas',
      'ownerName': 'ownerName',
      'ownerPhone': 'ownerPhone',
      'ownerEmail': 'ownerEmail',
    };
    for (final entry in mapping.entries) {
      if (values.containsKey(entry.key))
        publicUpdates[entry.value] = values[entry.key];
    }
    if (publicUpdates.isNotEmpty)
      batch.update(business, {
        ...publicUpdates,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    await batch.commit();
  }

  Future<void> notifyBooking(AgencyBooking b) async {
    owner;
    final ref = collection('agencyNotifications')
        .doc('${b.id}-${b.status.name}');
    await _db.runTransaction((tx) async {
      if ((await tx.get(ref)).exists) return;
      tx.set(ref, {
        'ownerUid': ownerUid,
        'title': 'Booking ${b.status.label}',
        'message': '${b.customer} · ${b.id}',
        'bookingId': b.id,
        'packageId': b.packageId,
        'dealId': b.dealId,
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> markRead(Iterable<AgencyNotification> values) async {
    owner;
    final pending = values.where((n) => n.id.isNotEmpty && !n.read).toList();
    for (var i = 0; i < pending.length; i += 400) {
      final batch = _db.batch();
      for (final n in pending.skip(i).take(400)) {
        batch.update(collection('agencyNotifications').doc(n.id), {
          'read': true,
        });
      }
      await batch.commit();
    }
  }

  static DateTime date(dynamic value) => value is Timestamp
      ? value.toDate()
      : DateTime.fromMillisecondsSinceEpoch(0);
  static List<String> strings(dynamic v) =>
      (v as List? ?? []).whereType<String>().toList();
  static AgencyPackage packageFrom(String id, Map<String, dynamic> d) =>
      AgencyPackage(
        id: id,
        title: d['title'] as String,
        destination: d['destination'] as String,
        description: d['description'] as String,
        image: d['image'] as String,
        images: strings(d['images']),
        start: date(d['startAt']),
        end: date(d['endAt']),
        price: (d['price'] as num).toInt(),
        capacity: (d['capacity'] as num).toInt(),
        reservedSeats: (d['reservedSeats'] as num? ?? 0).toInt(),
        inclusions: strings(d['inclusions']),
        status: AgencyPackageStatus.values.byName(d['status'] as String),
      );
  static AgencyDeal dealFrom(String id, Map<String, dynamic> d) => AgencyDeal(
    id: id,
    title: d['title'] as String,
    description: d['description'] as String,
    image: d['image'] as String,
    images: strings(d['images']),
    terms: d['terms'] as String,
    packageIds: strings(d['packageIds']).toSet(),
    discountType: AgencyDealDiscount.values.byName(d['discountType'] as String),
    discountValue: (d['discountValue'] as num).toInt(),
    minimumTravelers: (d['minimumTravelers'] as num).toInt(),
    redemptionLimit: (d['redemptionLimit'] as num?)?.toInt(),
    start: date(d['startAt']),
    end: date(d['endAt']),
    published: d['published'] == true,
  )..ended = d['ended'] == true;
  static AgencyBooking bookingFrom(String id, Map<String, dynamic> d) =>
      AgencyBooking(
        id: id,
        packageId: d['packageId'] as String,
        customer: d['customer'] as String,
        phone: d['phone'] as String,
        email: d['email'] as String,
        travelers: (d['travelers'] as num).toInt(),
        amount: (d['amount'] as num).toInt(),
        paymentStatus: d['paymentStatus'] as String,
        status: AgencyBookingStatus.values.byName(d['status'] as String),
        bookedAt: date(d['createdAt']),
        packageSnapshot: AgencyPackage(
          id: d['packageId'] as String,
          title: (d['serviceSnapshot'] as Map)['name'] as String,
          destination: (d['serviceSnapshot'] as Map)['location'] as String,
          description: '',
          image: (d['serviceSnapshot'] as Map)['image'] as String,
          start: date(d['startAt']),
          end: date(d['endAt']),
          price: (d['unitPrice'] as num).toInt(),
          capacity: (d['travelers'] as num).toInt(),
          inclusions: strings((d['serviceSnapshot'] as Map)['specifications']),
        ),
        travelerUid: d['travelerUid'] as String?,
        seatsHeld: d['seatsHeld'] == true,
        paidAt: (d['paidAt'] as Timestamp?)?.toDate(),
        dealId: d['dealId'] as String?,
        discountAmount: (d['discountAmount'] as num? ?? 0).toInt(),
        source: AgencyBookingSource.values.byName(d['source'] as String),
        paymentMethod: d['paymentMethod'] as String,
        paymentReference: d['paymentReference'] as String,
      );
}
