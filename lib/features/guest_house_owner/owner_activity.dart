import 'package:flutter/material.dart';

import '../bookings/booking_model.dart';
import 'owner_demo_data.dart';
import 'owner_front_desk.dart';
import 'owner_operations.dart';

class OwnerActivity extends StatelessWidget {
  const OwnerActivity({
    super.key,
    required this.property,
    required this.repository,
  });
  final DemoProperty property;
  final DemoBookingRepository repository;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Activity history')),
    body: ListenableBuilder(
      listenable: Listenable.merge([property, repository]),
      builder: (context, child) {
        final events = <OwnerEvent>[
          ...property.events,
          for (final booking in property.bookings(repository)) ...[
            if (booking.source == DemoBookingSource.online)
              (
                label: 'Booking requested · ${booking.reference}',
                actor: 'demo-traveler',
                date: booking.requestedAt,
                staffId: null,
              ),
            if (booking.paidAt case final date?)
              (
                label: 'Demo payment received · ${booking.reference}',
                actor: 'demo-payment',
                date: date,
                staffId: null,
              ),
            if (booking.source == DemoBookingSource.walkIn)
              (
                label: 'Walk-in registered · ${booking.reference}',
                actor: 'demo-owner',
                date: booking.requestedAt,
                staffId: null,
              ),
            if (booking.acceptedAt case final date?
                when booking.acceptedBy == null ||
                    booking.acceptedBy == 'demo-owner')
              (
                label: 'Booking accepted · ${booking.reference}',
                actor: 'demo-owner',
                date: date,
                staffId: null,
              ),
            if (booking.rejectedAt case final date?
                when booking.rejectedBy == null ||
                    booking.rejectedBy == 'demo-owner')
              (
                label: 'Booking rejected · ${booking.reference}',
                actor: 'demo-owner',
                date: date,
                staffId: null,
              ),
            if (booking.checkedInAt case final date?)
              (
                label: 'Guest checked in · ${booking.reference}',
                actor: booking.checkedInBy ?? 'demo-owner',
                date: date,
                staffId: null,
              ),
            if (booking.checkedOutAt case final date?)
              (
                label: 'Guest checked out · ${booking.reference}',
                actor: booking.checkedOutBy ?? 'demo-owner',
                date: date,
                staffId: null,
              ),
          ],
        ]..sort((a, b) => b.date.compareTo(a.date));
        return OwnerEventList(events: events);
      },
    ),
  );
}

class OwnerEventList extends StatelessWidget {
  const OwnerEventList({super.key, required this.events});
  final List<OwnerEvent> events;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      if (events.isEmpty)
        const ListTile(title: Text('No activity recorded yet')),
      for (final event in events)
        Card.outlined(
          child: ListTile(
            leading: const Icon(Icons.history),
            title: Text(event.label),
            subtitle: Text(
              '${ownerDateTime(context, event.date)} · ${event.actor}',
            ),
          ),
        ),
    ],
  );
}
