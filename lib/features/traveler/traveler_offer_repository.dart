import 'package:cloud_firestore/cloud_firestore.dart';

class TravelerOffer {
  const TravelerOffer({
    this.agency = false,
    this.minimumTravelers = 1,
    required this.id,
    required this.ownerUid,
    required this.rental,
    required this.title,
    required this.description,
    required this.image,
    required this.value,
    required this.percent,
    required this.start,
    required this.end,
    required this.eligibleIds,
    required this.vehicleTypes,
    required this.minNights,
    required this.minRooms,
    required this.terms,
  });
  final String id, ownerUid, title, description, image, terms;
  final bool rental, percent, agency;
  final int minimumTravelers;
  final int value, minNights, minRooms;
  final DateTime start, end;
  final List<String> eligibleIds, vehicleTypes;

  bool activeAt(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    return !today.isBefore(DateTime(start.year, start.month, start.day)) &&
        !today.isAfter(DateTime(end.year, end.month, end.day));
  }

  String get savings => percent ? '$value% off' : 'PKR $value off';
}

class TravelerOfferRepository {
  Stream<List<TravelerOffer>> watch({
    required bool rental,
    bool agency = false,
  }) {
    Query<Map<String, dynamic>> query = FirebaseFirestore.instance
        .collectionGroup(
          agency
              ? 'agencyDeals'
              : rental
              ? 'campaigns'
              : 'deals',
        );
    query = agency
        ? query
              .where('published', isEqualTo: true)
              .where('ended', isEqualTo: false)
        : rental
        ? query.where('active', isEqualTo: true)
        : query
              .where('published', isEqualTo: true)
              .where('status', isEqualTo: 'active');
    return query.snapshots().map(
      (snapshot) => [
        for (final document in snapshot.docs)
          if (document.reference.parent.parent?.parent.id == 'businessProfiles')
            _decode(document, rental, agency),
      ],
    );
  }

  TravelerOffer _decode(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
    bool rental,
    bool agency,
  ) {
    final d = doc.data();
    return TravelerOffer(
      id: doc.id,
      ownerUid: doc.reference.parent.parent!.id,
      rental: rental,
      agency: agency,
      minimumTravelers: d['minimumTravelers'] as int? ?? 1,
      title: d['title'] as String? ?? '',
      description: d['description'] as String? ?? '',
      image: d['image'] as String? ?? '',
      value:
          (d[agency
                      ? 'discountValue'
                      : rental
                      ? 'discount'
                      : 'value']
                  as num?)
              ?.toInt() ??
          0,
      percent:
          rental ||
          (agency ? d['discountType'] == 'percent' : d['kind'] == 'percent'),
      start: (d['startAt'] as Timestamp).toDate(),
      end: (d['endAt'] as Timestamp).toDate(),
      eligibleIds:
          (d[agency ? 'packageIds' : 'roomIds'] as List<dynamic>? ?? [])
              .whereType<String>()
              .toList(),
      vehicleTypes: (d['vehicleTypes'] as List<dynamic>? ?? [])
          .whereType<String>()
          .toList(),
      minNights: d['minNights'] as int? ?? 1,
      minRooms: d['minRooms'] as int? ?? 1,
      terms: d['terms'] as String? ?? '',
    );
  }
}
