import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'guest_house_room_repository.dart';
import 'owner_demo_data.dart';
import 'guest_house_review_repository.dart';

/// Loads the traveler-safe guest-house catalog and its active room inventory.
class GuestHouseDirectoryRepository {
  GuestHouseDirectoryRepository({
    FirebaseFirestore? firestore,
    GuestHouseRoomRepository? rooms,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _rooms = rooms ?? GuestHouseRoomRepository(firestore: firestore);

  final FirebaseFirestore _firestore;
  final GuestHouseRoomRepository _rooms;

  Future<List<DemoProperty>> loadPublished() async {
    final snapshot = await _firestore
        .collection('publicGuestHouses')
        .where('profileStatus', isEqualTo: 'complete')
        .get();
    final properties = <DemoProperty>[];
    for (final document in snapshot.docs) {
      final data = document.data();
      final property = DemoProperty(
        today: DateUtils.dateOnly(DateTime.now()),
        propertyId: document.id,
        persistRoom: (room) => _rooms.saveRoom(document.id, room),
      );
      property.restoreProfile((
        name: data['businessName'] as String? ?? 'Guest House',
        description: data['description'] as String? ?? '',
        address: data['address'] as String? ?? '',
        contact: data['phone'] as String? ?? '',
        email: data['email'] as String? ?? '',
        amenities: data['amenities'] as String? ?? '',
        policies: data['policies'] as String? ?? '',
        cover: data['coverImageRef'] as String? ?? 'guest_exterior',
      ));
      property.restoreRooms(
        await _rooms.loadRooms(document.id, activeOnly: true),
      );
      try {
        final reviews = await _firestore
            .collection('businessProfiles')
            .doc(document.id)
            .collection('reviews')
            .where('status', whereIn: const ['published', 'reported'])
            .get();
        property.restoreReviewAggregate(
          reviews.docs.map(GuestHouseReview.fromSnapshot),
        );
      } catch (_) {
        // Listings remain available while reviews are empty or rules are being updated.
      }
      properties.add(property);
    }
    return properties;
  }
}
