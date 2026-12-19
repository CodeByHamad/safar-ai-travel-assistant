import 'package:cloud_firestore/cloud_firestore.dart';


class GuestHouseReview {
  const GuestHouseReview({
    required this.bookingId,
    required this.ownerUid,
    required this.travelerUid,
    required this.stars,
    required this.comment,
    required this.createdAt,
    required this.response,
    required this.reported,
    required this.status,
  });

  final String bookingId, ownerUid, travelerUid, comment, response, status;
  final int stars;
  final DateTime createdAt;
  final bool reported;

  factory GuestHouseReview.fromSnapshot(
    QueryDocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data();
    final created = data['createdAt'];
    return GuestHouseReview(
      bookingId: snapshot.id,
      ownerUid: data['ownerUid'] as String? ?? '',
      travelerUid: data['travelerUid'] as String? ?? '',
      stars: data['stars'] as int? ?? 0,
      comment: data['comment'] as String? ?? '',
      createdAt: created is Timestamp ? created.toDate() : DateTime.now(),
      response: data['response'] as String? ?? '',
      reported: data['reported'] as bool? ?? false,
      status: data['status'] as String? ?? 'published',
    );
  }
}

/// Reviews are keyed by booking ID, so Firestore's create-only rule prevents
/// duplicate reviews for one completed stay.
class GuestHouseReviewRepository {
  GuestHouseReviewRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _review(
    String ownerUid,
    String bookingId,
  ) => _firestore
      .collection('businessProfiles')
      .doc(ownerUid)
      .collection('reviews')
      .doc(bookingId);

  CollectionReference<Map<String, dynamic>> _reviews(String ownerUid) =>
      _firestore
          .collection('businessProfiles')
          .doc(ownerUid)
          .collection('reviews');

  Stream<List<GuestHouseReview>> watchOwner(String ownerUid) =>
      _reviews(ownerUid).snapshots().map(
        (snapshot) =>
            snapshot.docs.map(GuestHouseReview.fromSnapshot).toList()
              ..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
      );

  Future<GuestHouseReview?> loadForBooking(
    String ownerUid,
    String bookingId,
  ) async {
    final snapshot = await _review(ownerUid, bookingId).get();
    if (!snapshot.exists || snapshot.data() == null) return null;
    final data = snapshot.data()!;
    final created = data['createdAt'];
    return GuestHouseReview(
      bookingId: snapshot.id,
      ownerUid: data['ownerUid'] as String? ?? ownerUid,
      travelerUid: data['travelerUid'] as String? ?? '',
      stars: data['stars'] as int? ?? 0,
      comment: data['comment'] as String? ?? '',
      createdAt: created is Timestamp ? created.toDate() : DateTime.now(),
      response: data['response'] as String? ?? '',
      reported: data['reported'] as bool? ?? false,
      status: data['status'] as String? ?? 'published',
    );
  }

  Future<void> submit({
    required String ownerUid,
    required String bookingId,
    required String travelerUid,
    required int stars,
    required String comment,
  }) async {
    if (stars < 1 || stars > 5 || comment.trim().length > 500) {
      throw ArgumentError('Review rating or comment is invalid.');
    }
    final bookingRef = _firestore.collection('stayBookings').doc(bookingId);
    final reviewRef = _review(ownerUid, bookingId);
    await _firestore.runTransaction((transaction) async {
      final booking = await transaction.get(bookingRef);
      final oldReview = await transaction.get(reviewRef);
      if (!booking.exists || oldReview.exists) {
        throw StateError(
          'This booking already has a review or is unavailable.',
        );
      }
      final data = booking.data()!;
      if (data['ownerUid'] != ownerUid ||
          data['travelerUid'] != travelerUid ||
          data['status'] != 'completed') {
        throw StateError(
          'Only the traveler on a completed stay can review it.',
        );
      }
      transaction.set(reviewRef, {
        'ownerUid': ownerUid,
        'bookingId': bookingId,
        'travelerUid': travelerUid,
        'stars': stars,
        'comment': comment.trim(),
        'createdAt': FieldValue.serverTimestamp(),
        'response': '',
        'reported': false,
        'status': 'published',
      });
    });
  }

  Future<void> respond({
    required String ownerUid,
    required String bookingId,
    required String response,
  }) async {
    final text = response.trim();
    if (text.isEmpty || text.length > 600) {
      throw ArgumentError('Response must contain 1 to 600 characters.');
    }
    await _review(
      ownerUid,
      bookingId,
    ).update({'response': text, 'respondedAt': FieldValue.serverTimestamp()});
  }

  Future<void> report({required String ownerUid, required String bookingId}) =>
      _review(ownerUid, bookingId).update({
        'reported': true,
        'reportedAt': FieldValue.serverTimestamp(),
        'status': 'reported',
      });
}
