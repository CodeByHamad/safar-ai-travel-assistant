import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../bookings/booking_model.dart';
import 'owner_demo_data.dart';
import 'owner_stay_actions.dart';

enum _BookingSection {
  requests('Requests'),
  upcoming('Upcoming'),
  inHouse('In-house'),
  completed('Completed'),
  cancelled('Cancelled');

  const _BookingSection(this.label);
  final String label;
}

class OwnerBookings extends StatefulWidget {
  const OwnerBookings({
    super.key,
    required this.property,
    required this.repository,
  });
  final DemoProperty property;
  final DemoBookingRepository repository;

  @override
  State<OwnerBookings> createState() => _OwnerBookingsState();
}

class _OwnerBookingsState extends State<OwnerBookings> {
  _BookingSection _section = _BookingSection.requests;
  DemoBookingStatus? _status;
  String? _room;
  DateTime? _date;
  bool _overdueOnly = false;
  DemoBookingSource? _source;

  Iterable<DemoBookingStatus> get _states => switch (_section) {
    _BookingSection.requests => [DemoBookingStatus.pending],
    _BookingSection.upcoming => [
      DemoBookingStatus.awaitingPayment,
      DemoBookingStatus.confirmed,
    ],
    _BookingSection.inHouse => [DemoBookingStatus.ongoing],
    _BookingSection.completed => [DemoBookingStatus.completed],
    _BookingSection.cancelled => [
      DemoBookingStatus.cancelled,
      DemoBookingStatus.rejected,
      DemoBookingStatus.expired,
    ],
  };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.repository, widget.property]),
    builder: (context, child) {
      final theme = Theme.of(context);
      final format = MaterialLocalizations.of(context);
      final now = DateTime.now();
      final results = widget.property
          .bookings(widget.repository)
          .where(
            (booking) =>
                _states.contains(booking.status) &&
                (_status == null || booking.status == _status) &&
                (_room == null ||
                    widget.property.roomFor(booking)?.id == _room) &&
                (_source == null || booking.source == _source) &&
                (!_overdueOnly || booking.dates.end.isBefore(now)) &&
                (_date == null ||
                    (!DateUtils.dateOnly(booking.dates.start).isAfter(_date!) &&
                        !DateUtils.dateOnly(booking.dates.end)
                            .isBefore(_date!))),
          );
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Bookings & Operations', style: theme.textTheme.titleLarge),
          Text(widget.property.profile.name),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final section in _BookingSection.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(section.label),
                      selected: _section == section,
                      onSelected: (_) => setState(() {
                        _section = section;
                        _status = null;
                        _overdueOnly = false;
                      }),
                    ),
                  ),
              ],
            ),
          ),
          Wrap(
            spacing: 6,
            children: [
              if (_states.length > 1)
                for (final status in _states)
                  FilterChip(
                    label: Text(status.label),
                    selected: _status == status,
                    onSelected: (selected) =>
                        setState(() => _status = selected ? status : null),
                  ),
              if (_section == _BookingSection.inHouse)
                FilterChip(
                  label: const Text('Overdue'),
                  selected: _overdueOnly,
                  onSelected: (selected) =>
                      setState(() => _overdueOnly = selected),
                ),
              for (final source in DemoBookingSource.values)
                FilterChip(
                  label: Text(source.label),
                  selected: _source == source,
                  onSelected: (selected) =>
                      setState(() => _source = selected ? source : null),
                ),
              ActionChip(
                avatar: const Icon(Icons.calendar_today_outlined, size: 16),
                label: Text(
                  _date == null
                      ? 'Reservation date'
                      : format.formatMediumDate(_date!),
                ),
                onPressed: _selectDate,
              ),
              if (_date != null)
                IconButton(
                  tooltip: 'Clear date filter',
                  onPressed: () => setState(() => _date = null),
                  icon: const Icon(Icons.close),
                ),
            ],
          ),
          DropdownButtonFormField<String>(
            initialValue: _room ?? '',
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Room type'),
            items: [
              const DropdownMenuItem(value: '', child: Text('All room types')),
              for (final room in widget.property.rooms)
                DropdownMenuItem(value: room.id, child: Text(room.name)),
            ],
            onChanged: (id) => setState(() => _room = id == '' ? null : id),
          ),
          const SizedBox(height: 12),
          if (results.isEmpty)
            const Card.outlined(
              child: ListTile(
                leading: Icon(Icons.event_available_outlined),
                title: Text('No matching reservations'),
                subtitle: Text(
                  'Change the filters or choose another booking tab.',
                ),
              ),
            ),
          for (final booking in results)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _bookingCard(context, booking),
            ),
        ],
      );
    },
  );

  Future<void> _selectDate() async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2, 12, 31),
      initialDate: _date ?? now,
    );
    if (mounted && selected != null) setState(() => _date = selected);
  }

  Widget _bookingCard(BuildContext context, DemoBooking booking) {
    final theme = Theme.of(context);
    final format = MaterialLocalizations.of(context);
    final draft = booking.details!;
    final overdue =
        booking.status == DemoBookingStatus.ongoing &&
        booking.dates.end.isBefore(DateTime.now());
    return Card.outlined(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: theme.colorScheme.primaryContainer,
                  foregroundColor: theme.colorScheme.onPrimaryContainer,
                  child: const Icon(Icons.person_outline),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    draft.traveler,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                Text('Rs. ${booking.total}', style: theme.textTheme.labelLarge),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${draft.option} · ${draft.inventoryUnits} room(s) · ${_nights(booking)} night(s)',
            ),
            Text(
              '${format.formatMediumDate(booking.dates.start)} – ${format.formatMediumDate(booking.dates.end)}',
            ),
            Text(
              '${booking.reference} · ${booking.source.label}${draft.guestCount == null ? '' : ' · ${draft.guestCount} guests'}',
              style: theme.textTheme.bodySmall,
            ),
            Wrap(
              spacing: 6,
              children: [
                Chip(label: Text(overdue ? 'Overdue' : booking.status.label)),
                Chip(
                  label: Text(booking.paidAt == null ? 'Unpaid' : 'Demo paid'),
                ),
                if (booking.discount > 0)
                  Chip(label: Text('Saved Rs. ${booking.discount}')),
              ],
            ),
            OutlinedButton(
              onPressed: () => Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (context) => _OwnerBookingDetails(
                    booking: booking,
                    property: widget.property,
                    repository: widget.repository,
                  ),
                ),
              ),
              child: Text(
                booking.status == DemoBookingStatus.pending
                    ? 'Review Request'
                    : 'View Booking',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

int _nights(DemoBooking booking) {
  final start = booking.dates.start;
  final end = booking.dates.end;
  return DateTime.utc(
    end.year,
    end.month,
    end.day,
  ).difference(DateTime.utc(start.year, start.month, start.day)).inDays;
}

Future<void> openOwnerBookingDetails(
  BuildContext context,
  DemoBooking booking,
  DemoProperty property,
  DemoBookingRepository repository,
) => Navigator.push<void>(
  context,
  MaterialPageRoute(
    builder: (context) => _OwnerBookingDetails(
      booking: booking,
      property: property,
      repository: repository,
    ),
  ),
);

class _OwnerBookingDetails extends StatelessWidget {
  const _OwnerBookingDetails({
    required this.booking,
    required this.property,
    required this.repository,
  });
  final DemoBooking booking;
  final DemoProperty property;
  final DemoBookingRepository repository;

  Future<void> _reject(BuildContext context) async {
    final form = GlobalKey<FormState>();
    var reason = '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reject booking request?'),
        content: Form(
          key: form,
          child: TextFormField(
            maxLines: 3,
            maxLength: 250,
            decoration: const InputDecoration(
              labelText: 'Reason shown to traveler',
            ),
            onChanged: (value) => reason = value,
            validator: (value) =>
                (value ?? '').trim().isEmpty ? 'Enter a reason' : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Keep Request'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(context, true);
            },
            child: const Text('Reject Request'),
          ),
        ],
      ),
    );
    if (!context.mounted || confirmed != true) return;
    final rejected = repository.rejectStay(booking, reason);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          rejected
              ? 'Request rejected. The traveler can see your reason.'
              : 'This request has already changed.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([repository, property]),
    builder: (context, child) {
      final draft = booking.details!;
      final theme = Theme.of(context);
      final format = MaterialLocalizations.of(context);
      final room = property.roomFor(booking);
      final available = room == null
          ? 0
          : property.availableForStay(
              room,
              property.bookings(repository),
              booking.dates,
              DateTime.now(),
            );
      String timestamp(DateTime date) =>
          '${format.formatMediumDate(date)} · ${TimeOfDay.fromDateTime(date).format(context)}';
      return Scaffold(
        appBar: AppBar(
          title: Text(
            booking.status == DemoBookingStatus.pending
                ? 'Review Request'
                : 'Booking Details',
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(draft.traveler, style: theme.textTheme.headlineSmall),
            Text(booking.reference),
            const SizedBox(height: 10),
            Card.outlined(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.bed_outlined),
                    title: Text(draft.option),
                    subtitle: Text(
                      '${draft.inventoryUnits} room(s) · ${_nights(booking)} night(s)${draft.guestCount == null ? '' : ' · ${draft.guestCount} guests'}',
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.login),
                    title: const Text('Check-in'),
                    subtitle: Text(timestamp(booking.dates.start)),
                  ),
                  ListTile(
                    leading: const Icon(Icons.logout),
                    title: const Text('Check-out'),
                    subtitle: Text(timestamp(booking.dates.end)),
                  ),
                  if (draft.requests.isNotEmpty)
                    ListTile(
                      title: const Text('Special requests'),
                      subtitle: Text(draft.requests),
                    ),
                  if (booking.status == DemoBookingStatus.pending)
                    ListTile(
                      title: const Text('Availability for these dates'),
                      subtitle: Text('$available room(s) available'),
                    ),
                ],
              ),
            ),
            Card.outlined(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Price and payment',
                      style: theme.textTheme.titleMedium,
                    ),
                    Text('Base: Rs. ${draft.base}'),
                    if (booking.discount > 0)
                      Text(
                        '${draft.promotionTitle ?? 'Promotion'} · −Rs. ${booking.discount}',
                      ),
                    if (booking.additionalCharges > 0)
                      Text(
                        'Additional charges: Rs. ${booking.additionalCharges}',
                      ),
                    Text(
                      'Total: Rs. ${booking.total}',
                      style: theme.textTheme.titleSmall,
                    ),
                    Text(
                      booking.paidAt == null
                          ? 'Unpaid'
                          : 'Demo payment received',
                    ),
                    if (booking.status == DemoBookingStatus.awaitingPayment &&
                        booking.paymentDeadline != null)
                      Text(
                        'Payment deadline: ${timestamp(booking.paymentDeadline!)}',
                      ),
                    const Divider(),
                    Text(draft.service.policy),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text('Booking Timeline', style: theme.textTheme.titleMedium),
            for (final (event, time) in [
              ('Booking requested', booking.requestedAt),
              if (booking.acceptedAt case final date?)
                ('Request accepted', date),
              if (booking.paidAt case final date?)
                ('Demo payment received', date),
              if (booking.checkedInAt case final date?)
                ('Guest checked in', date),
              if (booking.checkedOutAt case final date?)
                ('Guest checked out', date),
              if (booking.rejectedAt case final date?)
                ('Request rejected', date),
              if (booking.status == DemoBookingStatus.expired &&
                  booking.paymentDeadline != null)
                ('Payment window expired', booking.paymentDeadline!),
            ])
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(
                  Icons.check_circle_outline,
                  color: theme.colorScheme.primary,
                ),
                title: Text(event),
                subtitle: Text(timestamp(time)),
              ),
            if (booking.guestPhone case final phone?)
              Text('Guest phone: $phone'),
            if (booking.walkInPayment case final payment?)
              Text('Payment arrangement: ${payment.label}'),
            if (booking.checkoutCharges > 0)
              Text('Approved checkout charges: PKR ${booking.checkoutCharges}'),
            OwnerStayActions(
              booking: booking,
              property: property,
              repository: repository,
            ),
            if (booking.rejectionReason case final reason?)
              Text('Rejection reason: $reason'),
            OutlinedButton.icon(
              icon: const Icon(Icons.person_outline),
              onPressed: () => showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  title: Text(draft.traveler),
                  content: Text(
                    'No phone or email is stored for this demo traveler.\n\nBooking reference: ${booking.reference}',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: booking.reference),
                        );
                        if (context.mounted) Navigator.pop(context);
                      },
                      child: const Text('Copy Reference'),
                    ),
                  ],
                ),
              ),
              label: const Text('Contact Traveler'),
            ),
          ],
        ),
        bottomNavigationBar: booking.status != DemoBookingStatus.pending
            ? null
            : SafeArea(
                minimum: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 8,
                  children: [
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: theme.colorScheme.error,
                      ),
                      onPressed: () => _reject(context),
                      child: const Text('Reject Request'),
                    ),
                    FilledButton(
                      onPressed: () {
                        final accepted = repository.acceptStay(
                          booking,
                          hasAvailability: () => property.canAccept(
                            booking,
                            repository,
                            DateTime.now(),
                          ),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              accepted
                                  ? 'Request accepted. The room is held until the payment deadline.'
                                  : 'This request cannot be accepted. Check the dates and room availability.',
                            ),
                          ),
                        );
                      },
                      child: const Text('Accept Request'),
                    ),
                  ],
                ),
              ),
      );
    },
  );
}
