import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../auth/firebase_image_storage.dart';
import '../auth/registration_cover_uploader.dart';
import 'owner_demo_data.dart';
import 'owner_operations.dart';
import 'property_deal.dart';

class GuestHouseNotification {
  const GuestHouseNotification({
    required this.id,
    required this.title,
    required this.detail,
    required this.topic,
    required this.createdAt,
    required this.read,
    this.bookingId,
    this.roomId,
    this.dealId,
  });
  final String id, title, detail, topic;
  final DateTime createdAt;
  final bool read;
  final String? bookingId, roomId, dealId;

  factory GuestHouseNotification.fromSnapshot(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    final timestamp = data['createdAt'];
    return GuestHouseNotification(
      id: document.id,
      title: data['title'] as String? ?? 'Update',
      detail: data['detail'] as String? ?? '',
      topic: data['topic'] as String? ?? 'property',
      createdAt: timestamp is Timestamp ? timestamp.toDate() : DateTime.now(),
      read: data['read'] as bool? ?? false,
      bookingId: data['bookingId'] as String?,
      roomId: data['roomId'] as String?,
      dealId: data['dealId'] as String?,
    );
  }
}

/// Persistence for owner-managed guest-house data outside room inventory and
/// stay bookings. Every path is scoped to the authenticated business owner.
class GuestHouseManagementRepository {
  GuestHouseManagementRepository({
    required this.ownerUid,
    FirebaseFirestore? firestore,
    FirebaseImageStorage? imageStorage,
    RegistrationCoverUploader? photoUploader,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _imageStorage = imageStorage ?? FirebaseImageStorage(),
       _photoUploader = photoUploader ?? RegistrationCoverUploader();

  final String ownerUid;
  final FirebaseFirestore _firestore;
  final FirebaseImageStorage _imageStorage;
  final RegistrationCoverUploader _photoUploader;

  DocumentReference<Map<String, dynamic>> get _business =>
      _firestore.collection('businessProfiles').doc(ownerUid);

  CollectionReference<Map<String, dynamic>> _collection(String name) =>
      _business.collection(name);

  Future<List<MaintenanceBlock>> loadMaintenance() async {
    final snapshot = await _collection('maintenance').get();
    return snapshot.docs.map((doc) {
      final data = doc.data();
      return MaintenanceBlock(
        id: doc.id,
        room: data['roomId'] as String? ?? '',
        units: data['units'] as int? ?? 1,
        reason: data['reason'] as String? ?? '',
        notes: data['notes'] as String? ?? '',
        start: _date(data['startAt']),
        expectedEnd: _date(data['expectedEndAt']),
        completedAt: data['completedAt'] == null
            ? null
            : _date(data['completedAt']),
        cost: data['cost'] as int? ?? 0,
      );
    }).toList()..sort((a, b) => b.start.compareTo(a.start));
  }

  Future<void> saveMaintenance(MaintenanceBlock block) async {
    final ref = _collection('maintenance').doc(block.id);
    final exists = (await ref.get()).exists;
    await ref.set({
      'ownerUid': ownerUid,
      'roomId': block.room,
      'units': block.units,
      'reason': block.reason,
      'notes': block.notes,
      'cost': block.cost,
      'startAt': Timestamp.fromDate(block.start),
      'expectedEndAt': Timestamp.fromDate(block.expectedEnd),
      'completedAt': block.completedAt == null
          ? null
          : Timestamp.fromDate(block.completedAt!),
      'updatedAt': FieldValue.serverTimestamp(),
      if (!exists) 'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> completeMaintenance(MaintenanceBlock block, DateTime at) =>
      _collection('maintenance').doc(block.id).update({
        'completedAt': Timestamp.fromDate(at),
        'updatedAt': FieldValue.serverTimestamp(),
      });

  Future<List<PropertyDeal>> loadDeals() async {
    final snapshot = await _collection('deals').get();
    return snapshot.docs.map((doc) {
      final data = doc.data();
      return (
        id: doc.id,
        title: data['title'] as String? ?? '',
        description: data['description'] as String? ?? '',
        image: data['image'] as String? ?? '',
        roomIds: ((data['roomIds'] as List<dynamic>?) ?? const [])
            .whereType<String>()
            .toSet(),
        kind: data['kind'] == 'fixed'
            ? DealDiscount.fixed
            : DealDiscount.percent,
        value: data['value'] as int? ?? 0,
        start: _date(data['startAt']),
        end: _date(data['endAt']),
        minNights: data['minNights'] as int? ?? 1,
        minRooms: data['minRooms'] as int? ?? 1,
        limit: data['limit'] as int?,
        stayStart: data['stayStart'] == null ? null : _date(data['stayStart']),
        stayEnd: data['stayEnd'] == null ? null : _date(data['stayEnd']),
        terms: data['terms'] as String? ?? '',
        published: data['published'] as bool? ?? false,
      );
    }).toList()..sort((a, b) => b.start.compareTo(a.start));
  }

  Future<PropertyDeal> saveDeal(PropertyDeal deal) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.uid != ownerUid) {
      throw const RegistrationCoverException(
        'Sign in as the guest house owner to save this deal.',
      );
    }
    final doc = _collection('deals').doc(deal.id);
    final old = await doc.get();
    final image = await _photoUploader.uploadDealBanner(
      user,
      deal.image,
      dealId: deal.id,
    );
    await doc.set({
      'ownerUid': ownerUid,
      'propertyId': ownerUid,
      'title': deal.title,
      'description': deal.description,
      'image': image,
      'roomIds': deal.roomIds.toList(),
      'kind': deal.kind.name,
      'value': deal.value,
      'startAt': Timestamp.fromDate(deal.start),
      'endAt': Timestamp.fromDate(deal.end),
      'minNights': deal.minNights,
      'minRooms': deal.minRooms,
      'limit': deal.limit,
      'stayStart': deal.stayStart == null
          ? null
          : Timestamp.fromDate(deal.stayStart!),
      'stayEnd': deal.stayEnd == null
          ? null
          : Timestamp.fromDate(deal.stayEnd!),
      'terms': deal.terms,
      'published': deal.published,
      'status': deal.published ? 'active' : 'draft',
      'updatedAt': FieldValue.serverTimestamp(),
      if (!old.exists) 'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    return (
      id: deal.id,
      title: deal.title,
      description: deal.description,
      image: image,
      roomIds: deal.roomIds,
      kind: deal.kind,
      value: deal.value,
      start: deal.start,
      end: deal.end,
      minNights: deal.minNights,
      minRooms: deal.minRooms,
      limit: deal.limit,
      stayStart: deal.stayStart,
      stayEnd: deal.stayEnd,
      terms: deal.terms,
      published: deal.published,
    );
  }

  Future<void> endDeal(String id) => _collection('deals').doc(id).update({
    'published': false,
    'status': 'ended',
    'endedAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
  });

  Future<List<Receptionist>> loadStaff() async {
    final snapshot = await _collection('staff').get();
    return snapshot.docs.map((doc) {
      final data = doc.data();
      return (
        id: doc.id,
        name: data['name'] as String? ?? '',
        email: data['email'] as String? ?? '',
        phone: data['phone'] as String? ?? '',
        propertyId: ownerUid,
        joined: _date(data['createdAt']),
        enabled: data['enabled'] as bool? ?? false,
      );
    }).toList();
  }

  Future<void> saveStaff(Receptionist person) => _collection('staff')
      .doc(person.id)
      .set({
        'ownerUid': ownerUid,
        'name': person.name,
        'email': person.email,
        'phone': person.phone,
        'enabled': person.enabled,
        'status': 'invited',
        'permissions': const [
          'availability',
          'bookings',
          'checkIn',
          'checkOut',
        ],
        'createdAt': Timestamp.fromDate(person.joined),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

  Future<void> setStaffEnabled(String id, bool enabled) {
    if (enabled) {
      throw UnsupportedError(
        'Enabling staff login requires trusted server provisioning.',
      );
    }
    return _collection('staff').doc(id).update({
      'enabled': enabled,
      'status': 'disabled',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> removeStaff(String id) => _collection('staff').doc(id).update({
    'enabled': false,
    'status': 'revoked',
    'updatedAt': FieldValue.serverTimestamp(),
  });

  Future<Map<String, dynamic>> loadSettings() async {
    final snapshot = await _business.get();
    final data = snapshot.data() ?? const <String, dynamic>{};
    return {
      'ownerName': data['ownerName'] ?? '',
      'ownerEmail': data['ownerEmail'] ?? '',
      'walkInAccount': data['walkInAccount'] ?? '',
      'walkInQr': data['walkInQr'] ?? '',
      'mutedAlerts': data['mutedAlerts'] ?? const <String>[],
      'readAlertIds': data['readAlertIds'] ?? const <String>[],
    };
  }

  Future<void> saveAccount(String name, String email) => _business.update({
    'ownerName': name.trim(),
    'ownerEmail': email.trim(),
    'updatedAt': FieldValue.serverTimestamp(),
  });

  Future<String?> savePaymentDetails(String account, String? qr) async {
    final previous = (await _business.get()).data()?['walkInQr'] as String?;
    final uploadedQr = qr == null
        ? null
        : await _imageStorage.uploadBusinessImage(
            ownerUid,
            'payment',
            qr,
            fileName: 'bank_qr',
          );
    await _business.update({
      'walkInAccount': account.trim(),
      'walkInQr': uploadedQr ?? FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    if (previous != null && previous != uploadedQr) {
      await _imageStorage.deleteRemoteImage(previous);
    }
    return uploadedQr;
  }

  Future<void> saveMutedAlerts(Set<OwnerAlertTopic> muted) => _business.update({
    'mutedAlerts': muted.map((item) => item.name).toList(),
    'updatedAt': FieldValue.serverTimestamp(),
  });

  Future<void> saveReadAlertIds(Set<String> ids) => _business.update({
    'readAlertIds': ids.toList(),
    'updatedAt': FieldValue.serverTimestamp(),
  });

  Future<List<OwnerEvent>> loadActivity() async {
    final snapshot = await _collection('activity')
        .orderBy('at', descending: true)
        .limit(200)
        .get();
    return snapshot.docs.map((doc) {
      final data = doc.data();
      return (
        label: data['label'] as String? ?? '',
        actor: data['actor'] as String? ?? 'owner',
        date: _date(data['at']),
        staffId: data['staffId'] as String?,
      );
    }).toList();
  }

  Stream<List<GuestHouseNotification>> watchNotifications() =>
      _collection('notifications')
          .orderBy('createdAt', descending: true)
          .limit(300)
          .snapshots()
          .map(
            (snapshot) =>
                snapshot.docs.map(GuestHouseNotification.fromSnapshot).toList(),
          );

  Future<void> createNotification({
    required String id,
    required String title,
    required String detail,
    required String topic,
    String? bookingId,
    String? roomId,
    String? dealId,
  }) async {
    final ref = _collection('notifications').doc(id);
    await _firestore.runTransaction((transaction) async {
      if ((await transaction.get(ref)).exists) return;
      transaction.set(ref, {
        'ownerUid': ownerUid,
        'title': title,
        'detail': detail,
        'topic': topic,
        if (bookingId != null) 'bookingId': bookingId,
        if (roomId != null) 'roomId': roomId,
        if (dealId != null) 'dealId': dealId,
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> markNotificationRead(String id) =>
      _collection('notifications')
          .doc(id)
          .update({'read': true, 'readAt': FieldValue.serverTimestamp()});

  Future<void> markAllNotificationsRead(Iterable<String> ids) async {
    final batch = _firestore.batch();
    for (final id in ids) {
      batch.update(_collection('notifications').doc(id), {
        'read': true,
        'readAt': FieldValue.serverTimestamp(),
      });
    }
    if (ids.isNotEmpty) await batch.commit();
  }

  Future<void> recordActivity(
    String label, {
    String? staffId,
    String actor = 'owner',
  }) async {
    final batch = _firestore.batch();
    final activity = _collection('activity').doc();
    final notification = _collection('notifications').doc();
    batch.set(activity, {
      'ownerUid': ownerUid,
      'label': label,
      'actor': actor,
      if (staffId != null) 'staffId': staffId,
      'at': FieldValue.serverTimestamp(),
    });
    batch.set(notification, {
      'ownerUid': ownerUid,
      'title': _notificationTitle(label),
      'detail': label,
      'topic': label.toLowerCase().contains('review') ? 'reviews' : 'property',
      'read': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  String _notificationTitle(String label) {
    if (label.toLowerCase().contains('maintenance'))
      return 'Maintenance update';
    if (label.toLowerCase().contains('deal')) return 'Deal update';
    if (label.toLowerCase().contains('staff')) return 'Staff update';
    return 'Guest house activity';
  }

  DateTime _date(Object? value) =>
      value is Timestamp ? value.toDate() : DateTime.now();
}
