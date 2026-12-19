import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../auth/firebase_image_storage.dart';
import '../auth/registration_cover_uploader.dart';
import 'owner_demo_data.dart';

/// Firestore data access for room inventory owned by one guest-house account.
/// Uploaded local image paths are intentionally omitted; use Storage references.
class GuestHouseRoomRepository {
  GuestHouseRoomRepository({
    FirebaseFirestore? firestore,
    FirebaseImageStorage? imageStorage,
    RegistrationCoverUploader? photoUploader,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _imageStorage = imageStorage ?? FirebaseImageStorage(),
       _photoUploader = photoUploader ?? RegistrationCoverUploader();

  final FirebaseFirestore _firestore;
  final FirebaseImageStorage _imageStorage;
  final RegistrationCoverUploader _photoUploader;

  CollectionReference<Map<String, dynamic>> _rooms(String ownerUid) =>
      _firestore
          .collection('businessProfiles')
          .doc(ownerUid)
          .collection('rooms');

  Future<List<RoomType>> loadRooms(
    String ownerUid, {
    bool activeOnly = false,
  }) async {
    final collection = _rooms(ownerUid);
    final snapshot = activeOnly
        ? await collection.where('active', isEqualTo: true).get()
        : await collection.get();
    final rooms = snapshot.docs
        .map((document) => _decode(document.id, document.data()))
        .toList();
    rooms.sort(
      (a, b) => (a.roomNumber ?? a.name).compareTo(b.roomNumber ?? b.name),
    );
    return rooms;
  }

  Future<RoomType> saveRoom(String ownerUid, RoomType room) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.uid != ownerUid) {
      throw const RegistrationCoverException(
        'Sign in as the guest house owner to save this room.',
      );
    }
    if (room.photos.length > 4) {
      throw const RegistrationCoverException(
        'Choose up to four supporting photos.',
      );
    }
    final document = _rooms(ownerUid).doc(room.id);
    final existing = await document.get();
    final now = FieldValue.serverTimestamp();
    final uploadedPhotos = [
      for (var index = 0; index < room.photos.length; index++)
        await _photoUploader.uploadRoomPhoto(
          user,
          room.photos[index],
          roomId: room.id,
          slot: 'supporting${index + 1}',
        ),
    ];
    final uploadedAdvertisement = room.advertisementPhoto == null
        ? null
        : await _photoUploader.uploadRoomPhoto(
            user,
            room.advertisementPhoto!,
            roomId: room.id,
            slot: 'main',
          );
    final roomData = <String, dynamic>{
      'ownerUid': ownerUid,
      'name': room.name,
      'units': room.units,
      'rate': room.rate,
      'adults': room.adults,
      'children': room.children,
      'beds': room.beds,
      'description': room.description,
      'amenities': room.amenities,
      'policies': room.policies,
      'active': room.active,
      'roomNumber': room.roomNumber,
      'isPooled': room.isPooled,
      if (room.category != null) 'category': room.category!.name,
      'photos': uploadedPhotos,
      if (_isRemoteReference(uploadedAdvertisement))
        'advertisementPhoto': uploadedAdvertisement,
    };
    await document.set({
      ...roomData,
      if (!roomData.containsKey('advertisementPhoto'))
        'advertisementPhoto': FieldValue.delete(),
      'updatedAt': now,
      if (!existing.exists) 'createdAt': now,
    }, SetOptions(merge: true));
    final retained = uploadedPhotos.toSet();
    for (final oldPhoto
        in (existing.data()?['photos'] as List<dynamic>? ?? const [])
            .whereType<String>()) {
      if (!retained.contains(oldPhoto) && oldPhoto != uploadedAdvertisement) {
        await _deleteLegacyPhoto(oldPhoto);
      }
    }
    final oldAdvertisement = existing.data()?['advertisementPhoto'] as String?;
    if (oldAdvertisement != null &&
        oldAdvertisement != uploadedAdvertisement &&
        !retained.contains(oldAdvertisement)) {
      await _deleteLegacyPhoto(oldAdvertisement);
    }
    return _decode(room.id, roomData);
  }

  Future<void> _deleteLegacyPhoto(String photo) async {
    if (Uri.tryParse(photo)?.host != 'firebasestorage.googleapis.com') return;
    try {
      await _imageStorage.deleteRemoteImage(photo);
    } on Exception {
      debugPrint(
        'The room was saved, but a legacy image could not be deleted.',
      );
    }
  }

  RoomType _decode(String id, Map<String, dynamic> data) {
    final categoryName = data['category'] as String?;
    final category = RoomCategory.values
        .where((item) => item.name == categoryName)
        .firstOrNull;
    return RoomType(
      id: id,
      name: data['name'] as String? ?? 'Guest room',
      units: data['units'] as int? ?? 1,
      rate: data['rate'] as int? ?? 0,
      adults: data['adults'] as int? ?? 1,
      children: data['children'] as int? ?? 0,
      beds: data['beds'] as String? ?? '1 bed',
      photos: (data['photos'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(),
      description: data['description'] as String? ?? '',
      amenities: data['amenities'] as String? ?? '',
      policies: data['policies'] as String? ?? '',
      active: data['active'] as bool? ?? true,
      roomNumber: data['roomNumber'] as String?,
      isPooled: data['isPooled'] as bool? ?? false,
      category: category,
      advertisementPhoto: data['advertisementPhoto'] as String?,
    );
  }

  bool _isRemoteReference(String? value) =>
      value != null &&
      (value.startsWith('gs://') || value.startsWith('https://'));
}
