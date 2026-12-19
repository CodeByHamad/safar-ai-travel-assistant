import 'package:cloud_firestore/cloud_firestore.dart';

import '../travel_agency/travel_agency_models.dart';
import '../travel_agency/travel_agency_firestore_repository.dart';

class AgencyTourListing {
  const AgencyTourListing({
    required this.ownerUid,
    required this.agencyName,
    required this.phone,
    required this.package,
  });
  final String ownerUid, agencyName, phone;
  final AgencyPackage package;
}

class AgencyDirectoryRepository {
  Stream<List<AgencyTourListing>> watchListed() => FirebaseFirestore.instance
      .collectionGroup('packages')
      .where('status', isEqualTo: 'published')
      .snapshots()
      .map(
        (s) => s.docs
            .where(
              (d) => d.reference.parent.parent?.parent.id == 'businessProfiles',
            )
            .map(
              (d) => AgencyTourListing(
                ownerUid: d.reference.parent.parent!.id,
                agencyName:
                    d.data()['agencyName'] as String? ?? 'Travel Agency',
                phone: d.data()['agencyPhone'] as String? ?? '',
                package: TravelAgencyFirestoreRepository.packageFrom(
                  d.id,
                  d.data(),
                ),
              ),
            )
            .where(
              (v) =>
                  v.package.start.isAfter(DateTime.now()) &&
                  v.package.reservedSeats < v.package.capacity,
            )
            .toList(),
      );
}
