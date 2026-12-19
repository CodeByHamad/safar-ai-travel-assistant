import 'package:cloud_firestore/cloud_firestore.dart';

import '../bookings/rental_vehicle.dart';

class RentalDirectoryRepository {
  Stream<List<RentalVehicle>> watchListed() => FirebaseFirestore.instance
      .collectionGroup('vehicles')
      .where('status', isEqualTo: 'available')
      .snapshots()
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs)
            if (doc.reference.parent.parent?.parent.id == 'businessProfiles')
              _decode(doc),
        ],
      );

  RentalVehicle _decode(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    final ownerUid = doc.reference.parent.parent!.id;
    return RentalVehicle(
      id: doc.id,
      ownerUid: ownerUid,
      companyName: data['companyName'] as String? ?? 'Rental Company',
      location: data['location'] as String? ?? '',
      description: data['description'] as String? ?? '',
      category: data['category'] as String? ?? '',
      name: data['name'] as String? ?? '',
      image: data['image'] as String? ?? '',
      dailyRate: data['dailyRate'] as int? ?? 0,
      seats: data['seats'] as int? ?? 1,
      transmission: data['transmission'] as String? ?? '',
      fuel: data['fuel'] as String? ?? '',
      selfDrive: true,
      chauffeurCharge: null,
      photos: (data['photos'] as List<dynamic>? ?? [])
          .whereType<String>()
          .toList(),
    );
  }
}
