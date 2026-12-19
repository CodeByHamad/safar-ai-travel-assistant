import 'package:flutter/material.dart';

import '../bookings/booking_model.dart';
import 'owner_bookings.dart';
import 'owner_deals.dart';
import 'owner_demo_data.dart';
import 'owner_front_desk.dart';
import 'owner_maintenance.dart';
import 'owner_operations.dart';
import 'owner_reviews.dart';
import 'guest_house_management_repository.dart';

typedef OwnerAlert = ({
  String id,
  String title,
  String detail,
  DateTime date,
  OwnerAlertTopic topic,
  DemoBooking? booking,
  String? roomId,
  String? dealId,
  bool read,
  bool persistent,
});

List<OwnerAlert> ownerAlerts(
  DemoProperty property,
  DemoBookingRepository repository,
  DateTime now,
) {
  final result = <OwnerAlert>[];
  const bookings = OwnerAlertTopic.bookings;
  const reminders = OwnerAlertTopic.reminders;
  for (final booking in property.bookings(repository)) {
    void add(
      String event,
      String title,
      DateTime? date, [
      OwnerAlertTopic topic = bookings,
    ]) {
      if (date == null) return;
      result.add((
        id: '${booking.reference}-$event',
        title: title,
        detail: '${booking.details!.traveler} · ${booking.reference}',
        date: date,
        topic: topic,
        booking: booking,
        roomId: null,
        dealId: null,
        read: property.isAlertRead('${booking.reference}-$event'),
        persistent: false,
      ));
    }

    if (booking.source == DemoBookingSource.online) {
      add('request', 'Booking request', booking.requestedAt);
    }
    add('accept', 'Booking accepted', booking.acceptedAt);
    add('paid', 'Payment confirmed', booking.paidAt);
    add('cancel', 'Booking cancelled', booking.cancelledAt);
    add(
      'review',
      'New verified review',
      booking.review?.at,
      OwnerAlertTopic.reviews,
    );
    final soon = now.add(const Duration(days: 2));
    if (booking.status == DemoBookingStatus.confirmed &&
        !booking.dates.start.isBefore(DateUtils.dateOnly(now)) &&
        booking.dates.start.isBefore(soon)) {
      add('arrival', 'Upcoming guest arrival', booking.dates.start, reminders);
    }
    if (booking.status == DemoBookingStatus.ongoing) {
      final end = booking.dates.end;
      if (end.isBefore(now)) {
        add('overdue', 'Overdue checkout', end, reminders);
      } else if (end.isBefore(soon)) {
        add('checkout', 'Upcoming checkout', end, reminders);
      }
    }
  }
  for (final block in property.maintenance) {
    if (block.completedAt case final date?) {
      result.add((
        id: '${block.id}-complete',
        title: 'Maintenance completed',
        detail: block.reason,
        date: date,
        topic: OwnerAlertTopic.property,
        booking: null,
        roomId: block.room,
        dealId: null,
        read: property.isAlertRead('${block.id}-complete'),
        persistent: false,
      ));
    }
  }
  for (final deal in property.campaigns.where(
    (deal) =>
        deal.published &&
        !property.isDealEnded(deal.id) &&
        !deal.start.isAfter(now) &&
        deal.end.isBefore(now.add(const Duration(days: 3))),
  )) {
    final expired = !deal.end.isAfter(now);
    result.add((
      id: '${deal.id}-${expired ? 'expired' : 'expiring'}-${deal.end.millisecondsSinceEpoch}',
      title: expired ? 'Deal expired' : 'Deal expiring soon',
      detail: deal.title,
      date: deal.end,
      topic: OwnerAlertTopic.property,
      booking: null,
      roomId: null,
      dealId: deal.id,
      read: property.isAlertRead(
        '${deal.id}-${expired ? 'expired' : 'expiring'}-${deal.end.millisecondsSinceEpoch}',
      ),
      persistent: false,
    ));
  }
  return result.where((alert) => property.alertsEnabled(alert.topic)).toList()
    ..sort((a, b) => b.date.compareTo(a.date));
}

class OwnerNotifications extends StatefulWidget {
  const OwnerNotifications({
    super.key,
    required this.property,
    required this.repository,
  });
  final DemoProperty property;
  final DemoBookingRepository repository;

  @override
  State<OwnerNotifications> createState() => _OwnerNotificationsState();
}

class _OwnerNotificationsState extends State<OwnerNotifications> {
  bool _unreadOnly = false;

  Future<void> _open(OwnerAlert alert) async {
    final property = widget.property;
    final repository = widget.repository;
    try {
      if (alert.persistent) {
        await property.managementRepository?.markNotificationRead(alert.id);
      } else {
        await property.readAlerts([alert.id]);
      }
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Notification state could not be saved.'),
          ),
        );
    }
    if (!mounted) return;
    if (alert.topic == OwnerAlertTopic.reviews) {
      Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (context) =>
              OwnerReviews(property: property, repository: repository),
        ),
      );
    } else if (alert.booking case final booking?) {
      openOwnerBookingDetails(context, booking, property, repository);
    } else if (alert.roomId case final roomId?) {
      openMaintenance(context, property, repository, roomId: roomId);
    } else {
      Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (context) => Scaffold(
            appBar: AppBar(title: const Text('Deals')),
            body: OwnerDeals(property: property, repository: repository),
          ),
        ),
      );
    }
  }

  Future<void> _markAllRead(Iterable<OwnerAlert> alerts) async {
    try {
      final persistent = alerts.where((alert) => alert.persistent).toList();
      await widget.property.managementRepository?.markAllNotificationsRead(
        persistent.map((alert) => alert.id),
      );
      await widget.property.readAlerts(
        alerts.where((alert) => !alert.persistent).map((alert) => alert.id),
      );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Notifications could not be updated.')),
        );
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => StreamBuilder<List<GuestHouseNotification>>(
    stream: widget.property.managementRepository?.watchNotifications(),
    builder: (context, notificationSnapshot) => ListenableBuilder(
      listenable: Listenable.merge([widget.property, widget.repository]),
      builder: (context, child) {
        final stored =
            notificationSnapshot.data ?? const <GuestHouseNotification>[];
        final persistentAlerts = stored.map((notification) {
          final booking = notification.bookingId == null
              ? null
              : widget.property
                    .bookings(widget.repository)
                    .where((item) => item.reference == notification.bookingId)
                    .firstOrNull;
          final topic =
              OwnerAlertTopic.values
                  .where((item) => item.name == notification.topic)
                  .firstOrNull ??
              OwnerAlertTopic.property;
          return (
            id: notification.id,
            title: notification.title,
            detail: notification.detail,
            date: notification.createdAt,
            topic: topic,
            booking: booking,
            roomId: notification.roomId,
            dealId: notification.dealId,
            read: notification.read,
            persistent: true,
          );
        });
        final dynamicAlerts = ownerAlerts(
          widget.property,
          widget.repository,
          DateTime.now(),
        );
        final alerts = [...persistentAlerts, ...dynamicAlerts]
          ..sort((a, b) => b.date.compareTo(a.date));
        final unread = alerts.where((alert) => !alert.read).toList();
        final visible = _unreadOnly ? unread : alerts;
        final colors = Theme.of(context).colorScheme;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Notifications'),
            actions: [
              IconButton(
                tooltip: 'Mark all as read',
                onPressed: unread.isEmpty ? null : () => _markAllRead(unread),
                icon: const Icon(Icons.done_all),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('All'),
                    selected: !_unreadOnly,
                    onSelected: (_) => setState(() => _unreadOnly = false),
                  ),
                  ChoiceChip(
                    label: Text('Unread (${unread.length})'),
                    selected: _unreadOnly,
                    onSelected: (_) => setState(() => _unreadOnly = true),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (visible.isEmpty)
                ListTile(
                  title: Text(
                    _unreadOnly ? 'You’re all caught up' : 'No notifications',
                  ),
                ),
              for (final alert in visible)
                Card.outlined(
                  color: alert.read ? null : colors.secondaryContainer,
                  child: ListTile(
                    onTap: () => _open(alert),
                    leading: CircleAvatar(
                      child: Icon(switch (alert.topic) {
                        OwnerAlertTopic.bookings => Icons.event_note_outlined,
                        OwnerAlertTopic.reminders => Icons.alarm,
                        OwnerAlertTopic.property => Icons.house_outlined,
                        OwnerAlertTopic.reviews => Icons.star_outline,
                      }),
                    ),
                    title: Text(
                      alert.title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${alert.detail}\n${ownerDateTime(context, alert.date)}',
                    ),
                    isThreeLine: true,
                    trailing: const Icon(Icons.chevron_right),
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}
