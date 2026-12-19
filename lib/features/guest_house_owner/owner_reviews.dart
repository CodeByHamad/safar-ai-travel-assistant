import 'package:flutter/material.dart';

import '../bookings/booking_model.dart';
import 'owner_demo_data.dart';
import 'guest_house_review_repository.dart';

class OwnerReviews extends StatefulWidget {
  const OwnerReviews({
    super.key,
    required this.property,
    required this.repository,
  });
  final DemoProperty property;
  final DemoBookingRepository repository;

  @override
  State<OwnerReviews> createState() => _OwnerReviewsState();
}

class _OwnerReviewsState extends State<OwnerReviews> {
  int _rating = 0;
  String? _room;

  Future<void> _respond(DemoBooking booking) async {
    var response = booking.ownerReviewResponse ?? '';
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Business response'),
        content: TextFormField(
          initialValue: response,
          onChanged: (value) => response = value,
          maxLines: 4,
          maxLength: 600,
          decoration: const InputDecoration(labelText: 'Response'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, response),
            child: const Text('Save Response'),
          ),
        ],
      ),
    );
    if (!mounted || value == null) return;
    if (!await widget.repository.respondToStayReview(booking, value)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a response before saving.')),
      );
    }
  }

  Future<void> _report(DemoBooking booking) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Report this review?'),
        content: const Text(
          'Flag this content for simulated moderation. The review stays visible.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Report'),
          ),
        ],
      ),
    );
    if (mounted && confirmed == true) {
      await widget.repository.reportStayReview(booking);
    }
  }

  String _roomType(DemoBooking booking) {
    final room = widget.property.roomFor(booking);
    return room?.category?.label ?? room?.name ?? booking.details!.option;
  }

  String _roomLabel(DemoBooking booking) =>
      widget.property.roomFor(booking)?.name ?? booking.details!.option;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Customer reviews')),
    body: StreamBuilder<List<GuestHouseReview>>(
      stream: widget.property.reviewRepository?.watchOwner(
        widget.property.propertyId,
      ),
      builder: (context, snapshot) {
        final remoteReviews = snapshot.data;
        if (remoteReviews != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            for (final review in remoteReviews) {
              final booking = widget.property
                  .bookings(widget.repository)
                  .where((item) => item.reference == review.bookingId)
                  .firstOrNull;
              if (booking == null ||
                  (booking.review?.stars == review.stars &&
                      booking.review?.comment == review.comment &&
                      booking.ownerReviewResponse == review.response &&
                      booking.reviewReported == review.reported)) {
                continue;
              }
              widget.repository.restoreRemoteReview(
                bookingId: review.bookingId,
                stars: review.stars,
                comment: review.comment,
                at: review.createdAt,
                response: review.response,
                reported: review.reported,
              );
            }
          });
        }
        if (snapshot.hasError) {
          return const Center(child: Text('Reviews could not be loaded.'));
        }
        return _buildReviews(context);
      },
    ),
  );

  Widget _buildReviews(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.property, widget.repository]),
    builder: (context, child) {
      final reviews =
          widget.property
              .bookings(widget.repository)
              .where(
                (booking) =>
                    booking.remote &&
                    booking.status == DemoBookingStatus.completed &&
                    booking.review != null,
              )
              .toList()
            ..sort((a, b) => b.review!.at.compareTo(a.review!.at));
      // A business report flags content for moderation; it must not change
      // public visibility or remove ratings from the aggregate.
      final publishedReviews = reviews;
      final counts = List<int>.filled(6, 0);
      final roomTypes = <String>{};
      for (final booking in publishedReviews) {
        counts[booking.review!.stars]++;
        roomTypes.add(_roomType(booking));
      }
      final ratingTotal = publishedReviews.fold(
        0,
        (sum, booking) => sum + booking.review!.stars,
      );
      final average = publishedReviews.isEmpty
          ? '—'
          : (ratingTotal / publishedReviews.length).toStringAsFixed(1);
      final filtered = reviews.where(
        (booking) =>
            (_rating == 0 || booking.review!.stars == _rating) &&
            (_room == null || _roomType(booking) == _room),
      );
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card.outlined(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$average / 5',
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                  Text('${publishedReviews.length} published reviews'),
                  const SizedBox(height: 10),
                  for (var star = 5; star >= 1; star--)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Text('$star ★'),
                          const SizedBox(width: 8),
                          Expanded(
                            child: LinearProgressIndicator(
                              value: publishedReviews.isEmpty
                                  ? 0
                                  : counts[star] / publishedReviews.length,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text('${counts[star]}'),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          DropdownButtonFormField<int>(
            initialValue: _rating,
            decoration: const InputDecoration(labelText: 'Rating'),
            items: [
              const DropdownMenuItem(value: 0, child: Text('All ratings')),
              for (var star = 5; star >= 1; star--)
                DropdownMenuItem(value: star, child: Text('$star stars')),
            ],
            onChanged: (value) => setState(() => _rating = value ?? 0),
          ),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _room ?? '',
            decoration: const InputDecoration(labelText: 'Room type'),
            items: [
              const DropdownMenuItem(value: '', child: Text('All rooms')),
              for (final type in roomTypes)
                DropdownMenuItem(value: type, child: Text(type)),
            ],
            onChanged: (value) =>
                setState(() => _room = value == '' ? null : value),
          ),
          const SizedBox(height: 12),
          if (filtered.isEmpty)
            ListTile(
              title: Text(
                reviews.isEmpty
                    ? 'No verified reviews yet'
                    : 'No reviews match these filters',
              ),
            ),
          for (final booking in filtered)
            Card.outlined(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      booking.details!.traveler,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text('${booking.review!.stars} ★ · Verified stay'),
                    Text(
                      '${_roomLabel(booking)} · ${MaterialLocalizations.of(context).formatMediumDate(booking.review!.at)}',
                    ),
                    if (booking.review!.comment.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(booking.review!.comment),
                      ),
                    if (booking.ownerReviewResponse case final response?)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Business response'),
                        subtitle: Text(response),
                      ),
                    Wrap(
                      spacing: 8,
                      children: [
                        OutlinedButton(
                          onPressed: () => _respond(booking),
                          child: Text(
                            booking.ownerReviewResponse == null
                                ? 'Respond'
                                : 'Edit Response',
                          ),
                        ),
                        TextButton(
                          onPressed: booking.reviewReported
                              ? null
                              : () => _report(booking),
                          child: Text(
                            booking.reviewReported ? 'Reported' : 'Report',
                          ),
                        ),
                      ],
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
