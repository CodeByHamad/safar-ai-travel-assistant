import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../bookings/booking_model.dart';
import '../guest_house_owner/guest_house_review_repository.dart';

class ProviderReviewsRepository {
  ProviderReviewsRepository(this.ownerUid, this.kind);
  final String ownerUid;
  final ReservationKind kind;
  String get bookingsCollection => switch (kind) {
    ReservationKind.stay => 'stayBookings',
    ReservationKind.car => 'rentalBookings',
    ReservationKind.tour => 'agencyBookings',
  };
  CollectionReference<Map<String, dynamic>> get reviews => FirebaseFirestore
      .instance
      .collection('businessProfiles')
      .doc(ownerUid)
      .collection(kind == ReservationKind.stay ? 'reviews' : 'serviceReviews');
  Stream<List<Map<String, dynamic>>> watch() => reviews
      .where('status', whereIn: ['published', 'reported'])
      .snapshots()
      .map(
        (s) => s.docs.map((d) => {'id': d.id, ...d.data()}).toList()
          ..sort(
            (a, b) =>
                ((b['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0)
                    .compareTo(
                      (a['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ??
                          0,
                    ),
          ),
      );
  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> eligible() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw StateError('Sign in to write a review.');
    final bookings = await FirebaseFirestore.instance
        .collection(bookingsCollection)
        .where('travelerUid', isEqualTo: uid)
        .get();
    final existing = await reviews.where('travelerUid', isEqualTo: uid).get();
    final reviewed = existing.docs.map((d) => d.id).toSet();
    return bookings.docs
        .where(
          (b) =>
              b.data()['ownerUid'] == ownerUid &&
              b.data()['status'] == 'completed' &&
              !reviewed.contains(b.id),
        )
        .toList();
  }

  Future<void> submit(String bookingId, int stars, String comment) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || stars < 1 || stars > 5 || comment.trim().length > 500)
      throw StateError('Check your review and sign in again.');
    if (kind == ReservationKind.stay) {
      await GuestHouseReviewRepository().submit(
        ownerUid: ownerUid,
        bookingId: bookingId,
        travelerUid: uid,
        stars: stars,
        comment: comment,
      );
      return;
    }
    await reviews.doc(bookingId).set({
      'ownerUid': ownerUid,
      'bookingId': bookingId,
      'travelerUid': uid,
      'bookingKind': kind.name,
      'stars': stars,
      'comment': comment.trim(),
      'createdAt': FieldValue.serverTimestamp(),
      'response': '',
      'reported': false,
      'status': 'published',
    });
  }
}

class ProviderRating extends StatefulWidget {
  const ProviderRating({
    super.key,
    required this.ownerUid,
    required this.kind,
    this.color,
    this.onTap,
  });
  final String? ownerUid;
  final ReservationKind kind;
  final Color? color;
  final VoidCallback? onTap;
  @override
  State<ProviderRating> createState() => _ProviderRatingState();
}

class _ProviderRatingState extends State<ProviderRating> {
  Stream<List<Map<String, dynamic>>>? _reviews;
  String? get ownerUid => widget.ownerUid;
  ReservationKind get kind => widget.kind;
  Color? get color => widget.color;
  VoidCallback? get onTap => widget.onTap;
  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  @override
  void didUpdateWidget(covariant ProviderRating oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ownerUid != ownerUid || oldWidget.kind != kind) _subscribe();
  }

  void _subscribe() {
    _reviews = ownerUid == null || Firebase.apps.isEmpty
        ? null
        : ProviderReviewsRepository(ownerUid!, kind).watch();
  }

  @override
  Widget build(BuildContext context) {
    Widget label(String text) => InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.star_rounded,
              color: color ?? Colors.amber.shade700,
              size: 18,
            ),
            const SizedBox(width: 4),
            Text(
              text,
              style: TextStyle(color: color, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
    if (_reviews == null) return label('New');
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _reviews,
      builder: (context, s) {
        final items = s.data ?? [];
        return label(
          s.hasError
              ? '—'
              : items.isEmpty
              ? 'New'
              : (items.fold<int>(0, (v, r) => v + (r['stars'] as num).toInt()) /
                        items.length)
                    .toStringAsFixed(1),
        );
      },
    );
  }
}

class ProviderReviewsSection extends StatefulWidget {
  const ProviderReviewsSection({
    super.key,
    required this.ownerUid,
    required this.kind,
  });
  final String? ownerUid;
  final ReservationKind kind;
  @override
  State<ProviderReviewsSection> createState() => _ProviderReviewsSectionState();
}

class _ProviderReviewsSectionState extends State<ProviderReviewsSection> {
  bool _opening = false;
  Future<void> _write() async {
    if (_opening || widget.ownerUid == null) return;
    setState(() => _opening = true);
    try {
      final repository = ProviderReviewsRepository(
        widget.ownerUid!,
        widget.kind,
      );
      final eligible = await repository.eligible();
      if (!mounted) return;
      if (eligible.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'You can review this provider after completing a booking. Each booking can be reviewed once.',
            ),
          ),
        );
        return;
      }
      var booking = eligible.first.id, stars = 0;
      var comment = '';
      var saving = false;
      await showDialog<void>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, change) => AlertDialog(
            title: const Text('Review your experience'),
            scrollable: true,
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: booking,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Completed booking',
                  ),
                  items: [
                    for (final b in eligible)
                      DropdownMenuItem(
                        value: b.id,
                        child: Text(b.id, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: saving ? null : (v) => change(() => booking = v!),
                ),
                const SizedBox(height: 16),
                Wrap(
                  children: [
                    for (var i = 1; i <= 5; i++)
                      IconButton(
                        tooltip: '$i stars',
                        onPressed: saving
                            ? null
                            : () => change(() => stars = i),
                        icon: Icon(
                          stars >= i
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          color: Colors.amber,
                        ),
                      ),
                  ],
                ),
                TextField(
                  maxLines: 3,
                  maxLength: 500,
                  enabled: !saving,
                  decoration: const InputDecoration(
                    labelText: 'Share your experience',
                  ),
                  onChanged: (v) => comment = v,
                ),
                const Text(
                  'Reviews come from completed Safar bookings.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: stars == 0 || saving
                    ? null
                    : () async {
                        change(() => saving = true);
                        try {
                          await repository.submit(booking, stars, comment);
                          if (ctx.mounted) Navigator.pop(ctx);
                        } catch (e) {
                          if (ctx.mounted) {
                            change(() => saving = false);
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(
                                content: Text('Review could not be saved: $e'),
                              ),
                            );
                          }
                        }
                      },
                child: Text(saving ? 'Saving…' : 'Post Review'),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Reviews could not be opened: $e')),
        );
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.ownerUid == null || Firebase.apps.isEmpty)
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(18),
          child: Text(
            'No reviews yet. Reviews are available for registered Safar providers.',
          ),
        ),
      );
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: ProviderReviewsRepository(widget.ownerUid!, widget.kind).watch(),
      builder: (context, s) {
        final items = s.data ?? [];
        final average = items.isEmpty
            ? 0
            : items.fold<int>(0, (v, r) => v + (r['stars'] as num).toInt()) /
                  items.length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card.filled(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      color: Colors.amber,
                      size: 36,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            items.isEmpty
                                ? 'No reviews yet'
                                : '${average.toStringAsFixed(1)} / 5',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          Text(
                            s.hasError
                                ? 'Reviews could not be loaded. Try reopening this screen.'
                                : '${items.length} verified review${items.length == 1 ? '' : 's'}',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            OutlinedButton.icon(
              onPressed: _opening ? null : _write,
              icon: const Icon(Icons.rate_review_outlined),
              label: const Text('Write a Review'),
            ),
            for (final r in items)
              Card.outlined(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const CircleAvatar(
                            radius: 17,
                            child: Icon(Icons.person_outline, size: 20),
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'Verified Traveler',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                          Text(
                            '★ ${r['stars']}',
                            style: const TextStyle(
                              color: Colors.orange,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      if ((r['comment'] as String? ?? '').isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(r['comment'] as String),
                        ),
                      if ((r['response'] as String? ?? '').isNotEmpty)
                        Container(
                          margin: const EdgeInsets.only(top: 10),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .surfaceContainerLow,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text('Provider response\n${r['response']}'),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
