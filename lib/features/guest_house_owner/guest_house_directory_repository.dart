import 'dart:async';

import '../../core/async/map_concurrent.dart';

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
        .get()
        .timeout(const Duration(seconds: 15));
    final properties = <DemoProperty>[];
    try {
      return await mapConcurrent(snapshot.docs, (document) async {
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
        properties.add(property);
        final roomsFuture = _rooms
            .loadRooms(document.id, activeOnly: true)
            .timeout(const Duration(seconds: 15));
        final reviewFuture = () async {
          try {
            final reviews = await _firestore
                .collection('businessProfiles')
                .doc(document.id)
                .collection('reviews')
                .where('status', whereIn: const ['published', 'reported'])
                .get()
                .timeout(const Duration(seconds: 15));
            property.restoreReviewAggregate(
              reviews.docs.map(GuestHouseReview.fromSnapshot),
            );
          } catch (_) {
            // Listings remain available while reviews are empty or rules are being updated.
          }
        };
        final loaded = await (roomsFuture, reviewFuture()).wait;
        property.restoreRooms(loaded.$1);
        return property;
      });
    } catch (_) {
      for (final property in properties) {
        property.dispose();
      }
      rethrow;
    }
  }
}
