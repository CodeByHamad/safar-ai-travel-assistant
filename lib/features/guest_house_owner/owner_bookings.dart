import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/safar_tokens.dart';
import '../../core/widgets/safar_photo.dart';
import '../bookings/booking_model.dart';
import '../bookings/stay_booking_actions.dart';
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
    required this.onWalkIn,
    this.initialOverdue = false,
  });
  final bool initialOverdue;
  final VoidCallback onWalkIn;
  final DemoProperty property;
  final DemoBookingRepository repository;

  @override
  State<OwnerBookings> createState() => _OwnerBookingsState();
}

class _OwnerBookingsState extends State<OwnerBookings> {
  late _BookingSection _section = widget.initialOverdue
      ? _BookingSection.inHouse
      : _BookingSection.requests;
  DemoBookingStatus? _status;
  String? _room;
  DateTime? _date;
  late bool _overdueOnly = widget.initialOverdue;
  DemoBookingSource? _source;

  List<DemoBookingStatus> _statesFor(_BookingSection section) =>
      switch (section) {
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

  bool get _hasFilters =>
      _status != null ||
      _room != null ||
      _date != null ||
      _source != null ||
      _overdueOnly;

  void _clearFilters() => setState(() {
    _status = null;
    _room = null;
    _date = null;
    _source = null;
    _overdueOnly = false;
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.repository, widget.property]),
    builder: (context, child) {
      final theme = Theme.of(context);
      final colors = theme.colorScheme;
      final format = MaterialLocalizations.of(context);
      final now = DateTime.now();
      final bookings = widget.property.bookings(widget.repository).toList();
      final states = _statesFor(_section);
      final results = bookings
          .where(
            (booking) =>
                states.contains(booking.status) &&
                (_status == null || booking.status == _status) &&
                (_room == null ||
                    widget.property.roomFor(booking)?.id == _room) &&
                (_source == null || booking.source == _source) &&
                (!_overdueOnly || booking.dates.end.isBefore(now)) &&
                (_date == null ||
                    (!DateUtils.dateOnly(booking.dates.start).isAfter(_date!) &&
                        !DateUtils.dateOnly(booking.dates.end)
                            .isBefore(_date!))),
          )
          .toList();
      final filterLabels = [
        if (_status != null) _status!.label,
        if (_source != null) _source!.label,
        if (_date != null) format.formatMediumDate(_date!),
        if (_room != null)
          (widget.property.rooms
                  .where((room) => room.id == _room)
                  .firstOrNull
                  ?.name ??
              _room!),
      ];
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              borderRadius: BorderRadius.circular(SafarCorners.feature),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: colors.surface,
                        foregroundColor: colors.primary,
                        child: const Icon(Icons.calendar_month_outlined),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          widget.property.profile.name,
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: colors.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: widget.onWalkIn,
                    icon: const Icon(Icons.person_add_alt_1_outlined),
                    label: const Text('Register Walk-in'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              spacing: 8,
              children: [
                for (final section in _BookingSection.values)
                  ChoiceChip(
                    label: Text(section.label),
                    avatar: Text(
                      format.formatDecimal(
                        bookings
                            .where(
                              (booking) =>
                                  _statesFor(section).contains(booking.status),
                            )
                            .length,
                      ),
                      style: theme.textTheme.labelMedium,
                    ),
                    showCheckmark: false,
                    selected: _section == section,
                    onSelected: (_) => setState(() {
                      _section = section;
                      _status = null;
                      _overdueOnly = false;
                    }),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text(
                '${format.formatDecimal(results.length)} ${results.length == 1 ? 'reservation' : 'reservations'}',
                style: theme.textTheme.titleMedium,
              ),
              OutlinedButton.icon(
                onPressed: _showFilters,
                icon: const Icon(Icons.tune_rounded, size: 18),
                label: Text(
                  filterLabels.isEmpty
                      ? 'Filters'
                      : 'Filters (${filterLabels.length})',
                ),
              ),
            ],
          ),
          if (filterLabels.isNotEmpty || _section == _BookingSection.inHouse)
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (_section == _BookingSection.inHouse)
                  FilterChip(
                    label: const Text('Overdue'),
                    selected: _overdueOnly,
                    onSelected: (selected) =>
                        setState(() => _overdueOnly = selected),
                  ),
                for (final label in filterLabels) Chip(label: Text(label)),
              ],
            ),
          const SizedBox(height: 10),
          if (results.isEmpty)
            Card.outlined(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Icon(
                      Icons.event_available_outlined,
                      size: 32,
                      color: colors.primary,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'No matching reservations',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _hasFilters
                          ? 'Clear your filters to see more reservations.'
                          : 'Choose another booking tab to see other reservations.',
                      textAlign: TextAlign.center,
                    ),
                    if (_hasFilters)
                      TextButton(
                        onPressed: _clearFilters,
                        child: const Text('Clear filters'),
                      ),
                  ],
                ),
              ),
            ),
          for (final booking in results)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _bookingCard(context, booking, now),
            ),
        ],
      );
    },
  );

  Future<void> _showFilters() async {
    var status = _status;
    var source = _source;
    var room = _room;
    var date = _date;
    final states = _statesFor(_section);
    final filters =
        await showModalBottomSheet<
          (DemoBookingStatus?, DemoBookingSource?, String?, DateTime?)
        >(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          showDragHandle: true,
          builder: (context) => StatefulBuilder(
            builder: (context, update) {
              final format = MaterialLocalizations.of(context);
              return SafeArea(
                top: false,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 12,
                    children: [
                      Text(
                        'Booking filters',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      if (states.length > 1)
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final value in states)
                              FilterChip(
                                label: Text(value.label),
                                selected: status == value,
                                onSelected: (selected) => update(
                                  () => status = selected ? value : null,
                                ),
                              ),
                          ],
                        ),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final value in DemoBookingSource.values)
                            FilterChip(
                              label: Text(value.label),
                              selected: source == value,
                              onSelected: (selected) => update(
                                () => source = selected ? value : null,
                              ),
                            ),
                        ],
                      ),
                      DropdownButtonFormField<String>(
                        key: ValueKey(room),
                        initialValue: room ?? '',
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Room type',
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: '',
                            child: Text('All room types'),
                          ),
                          for (final value in widget.property.rooms)
                            DropdownMenuItem(
                              value: value.id,
                              child: Text(value.name),
                            ),
                        ],
                        onChanged: (value) =>
                            update(() => room = value == '' ? null : value),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final now = DateTime.now();
                          final selected = await showDatePicker(
                            context: context,
                            firstDate: DateTime(now.year - 1),
                            lastDate: DateTime(now.year + 2, 12, 31),
                            initialDate: date ?? now,
                          );
                          if (context.mounted && selected != null) {
                            update(() => date = selected);
                          }
                        },
                        icon: const Icon(
                          Icons.calendar_today_outlined,
                          size: 18,
                        ),
                        label: Text(
                          date == null
                              ? 'Reservation date'
                              : format.formatMediumDate(date!),
                        ),
                      ),
                      OverflowBar(
                        alignment: MainAxisAlignment.end,
                        spacing: 8,
                        children: [
                          TextButton(
                            onPressed: () => update(() {
                              status = null;
                              source = null;
                              room = null;
                              date = null;
                            }),
                            child: const Text('Reset'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(context, (
                              status,
                              source,
                              room,
                              date,
                            )),
                            child: const Text('Apply filters'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
    if (!mounted || filters == null) return;
    setState(() {
      _status = filters.$1;
      _source = filters.$2;
      _room = filters.$3;
      _date = filters.$4;
    });
  }

  Widget _bookingCard(BuildContext context, DemoBooking booking, DateTime now) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final format = MaterialLocalizations.of(context);
    final draft = booking.details!;
    final nights = _nights(booking);
    final overdue =
        booking.status == DemoBookingStatus.ongoing &&
        booking.dates.end.isBefore(now);
    final request = booking.status == DemoBookingStatus.pending;
    final (statusBackground, statusForeground) = overdue
        ? (colors.errorContainer, colors.onErrorContainer)
        : switch (booking.status) {
            DemoBookingStatus.pending || DemoBookingStatus.awaitingPayment => (
              colors.tertiaryContainer,
              colors.onTertiaryContainer,
            ),
            DemoBookingStatus.confirmed || DemoBookingStatus.ongoing => (
              colors.primaryContainer,
              colors.onPrimaryContainer,
            ),
            _ => (colors.surfaceContainerHigh, colors.onSurfaceVariant),
          };

    return Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: colors.primaryContainer,
                  foregroundColor: colors.onPrimaryContainer,
                  child: const Icon(Icons.person_outline),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(draft.traveler, style: theme.textTheme.titleMedium),
                      Text(
                        '${booking.reference} · ${booking.source.label}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                _BookingLabel(
                  icon: overdue
                      ? Icons.warning_amber_rounded
                      : Icons.event_note_outlined,
                  label: overdue ? 'Overdue' : booking.status.label,
                  background: statusBackground,
                  foreground: statusForeground,
                ),
                _BookingLabel(
                  icon: booking.paidAt == null
                      ? Icons.schedule
                      : Icons.check_circle_outline,
                  label: booking.paidAt == null ? 'Unpaid' : 'Demo paid',
                  background: colors.surfaceContainerLow,
                  foreground: colors.onSurfaceVariant,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(draft.option, style: theme.textTheme.titleSmall),
            Text(
              [
                if (booking.assignedRoomNumbers.isNotEmpty)
                  '${booking.assignedRoomNumbers.length == 1 ? 'Room' : 'Rooms'} ${booking.assignedRoomNumbers.join(', ')}'
                else
                  '${draft.inventoryUnits} ${draft.inventoryUnits == 1 ? 'room' : 'rooms'}',
                '$nights ${nights == 1 ? 'night' : 'nights'}',
                if (draft.guestCount != null)
                  '${draft.guestCount} ${draft.guestCount == 1 ? 'guest' : 'guests'}',
              ].join(' · '),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(SafarCorners.control),
              ),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _BookingStayDate(
                        label: 'Check-in',
                        date: booking.dates.start,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        size: 18,
                        color: colors.primary,
                      ),
                    ),
                    Expanded(
                      child: _BookingStayDate(
                        label: 'Check-out',
                        date: booking.dates.end,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Rs. ${format.formatDecimal(booking.total)}',
                      style: theme.textTheme.titleMedium,
                    ),
                    if (booking.discount > 0)
                      Text(
                        'Saved Rs. ${format.formatDecimal(booking.discount)}',
                        style: theme.textTheme.bodySmall,
                      ),
                  ],
                ),
                FilledButton.tonalIcon(
                  onPressed: () => openOwnerBookingDetails(
                    context,
                    booking,
                    widget.property,
                    widget.repository,
                  ),
                  icon: Icon(
                    request ? Icons.fact_check_outlined : Icons.chevron_right,
                  ),
                  label: Text(request ? 'Review Request' : 'View Booking'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class OwnerTodaySchedule extends StatelessWidget {
  const OwnerTodaySchedule({
    super.key,
    required this.property,
    required this.repository,
    required this.arrivals,
  });

  final DemoProperty property;
  final DemoBookingRepository repository;
  final bool arrivals;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([property, repository]),
    builder: (context, _) {
      final today = DateUtils.dateOnly(DateTime.now());
      final stays =
          property.bookings(repository).where((booking) {
            if (arrivals) {
              return (booking.status == DemoBookingStatus.confirmed ||
                      booking.status == DemoBookingStatus.ongoing) &&
                  DateUtils.isSameDay(booking.dates.start, today);
            }
            return (booking.status == DemoBookingStatus.ongoing ||
                    booking.status == DemoBookingStatus.completed) &&
                DateUtils.isSameDay(booking.dates.end, today);
          }).toList()..sort((a, b) {
            final first = arrivals ? a.dates.start : a.dates.end;
            final second = arrivals ? b.dates.start : b.dates.end;
            return first.compareTo(second);
          });
      final title = arrivals ? 'Check-ins today' : 'Check-outs today';
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final booking in stays)
              Card.outlined(
                margin: const EdgeInsets.only(bottom: 9),
                child: ListTile(
                  leading: CircleAvatar(
                    child: Icon(
                      arrivals ? Icons.login_rounded : Icons.logout_rounded,
                    ),
                  ),
                  title: Text(booking.details?.traveler ?? 'Guest'),
                  subtitle: Text(
                    '${booking.details?.option ?? 'Room'} · ${MaterialLocalizations.of(context).formatMediumDate(arrivals ? booking.dates.start : booking.dates.end)}\n${booking.assignedRoomNumbers.isEmpty ? 'Room assignment pending' : 'Room ${booking.assignedRoomNumbers.join(', ')}'}',
                  ),
                  isThreeLine: true,
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => openOwnerBookingDetails(
                    context,
                    booking,
                    property,
                    repository,
                  ),
                ),
              ),
            if (stays.isEmpty)
              const Card.outlined(
                child: Padding(
                  padding: EdgeInsets.all(22),
                  child: Center(child: Text('No stays scheduled for today.')),
                ),
              ),
          ],
        ),
      );
    },
  );
}

class _BookingLabel extends StatelessWidget {
  const _BookingLabel({
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(SafarCorners.control),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      child: Wrap(
        spacing: 5,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Icon(icon, size: 15, color: foreground),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: foreground),
          ),
        ],
      ),
    ),
  );
}

class _BookingStayDate extends StatelessWidget {
  const _BookingStayDate({required this.label, required this.date});

  final String label;
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final format = MaterialLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.bodySmall),
        Text(format.formatMediumDate(date), style: theme.textTheme.labelLarge),
        Text(
          format.formatTimeOfDay(TimeOfDay.fromDateTime(date)),
          style: theme.textTheme.bodySmall,
        ),
      ],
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
    var rejected = false;
    try {
      rejected = await repository.rejectStayPersisted(booking, reason);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save the rejection. Try again.'),
          ),
        );
      }
      return;
    }
    if (!context.mounted) return;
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

  Future<void> _verifyPayment(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Verify payment received?'),
        content: const Text(
          'Confirm only after checking the guest house account or bank transfer outside the app. This will confirm the booking and record the payment as verified.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Verify & Confirm'),
          ),
        ],
      ),
    );
    if (!context.mounted || confirmed != true) return;
    try {
      final saved = await repository.verifyStayPaymentPersisted(booking);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            saved ? 'Payment verified and booking confirmed.' : 'Could not verify payment. It may be expired or already updated.',
          ),
        ),
      );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save payment verification. Try again.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([repository, property]),
    builder: (context, child) {
      final draft = booking.details!;
      final theme = Theme.of(context);
      final colors = theme.colorScheme;
      final pending = booking.status == DemoBookingStatus.pending;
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
          actions: [
            IconButton(
              tooltip: 'Copy booking reference',
              icon: const Icon(Icons.copy_outlined),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: booking.reference));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Booking reference copied')),
                  );
                }
              },
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              margin: EdgeInsets.zero,
              color: colors.primaryContainer,
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SafarPhoto(room?.image ?? draft.service.image, height: 132),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          booking.status.label,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: colors.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          draft.traveler,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: colors.onPrimaryContainer,
                          ),
                        ),
                        Text(
                          booking.reference,
                          style: TextStyle(color: colors.onPrimaryContainer),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (pending) ...[
              const SizedBox(height: 12),
              Card(
                margin: EdgeInsets.zero,
                color: available >= draft.inventoryUnits
                    ? colors.surfaceContainerHigh
                    : colors.errorContainer,
                child: ListTile(
                  leading: Icon(
                    available >= draft.inventoryUnits
                        ? Icons.event_available_outlined
                        : Icons.event_busy_outlined,
                  ),
                  title: const Text('Availability for these dates'),
                  subtitle: Text(
                    '$available available · ${draft.inventoryUnits} requested',
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            if (!pending &&
                (booking.status == DemoBookingStatus.confirmed ||
                    booking.status == DemoBookingStatus.ongoing)) ...[
              const SizedBox(height: 14),
              OwnerStayActions(
                booking: booking,
                property: property,
                repository: repository,
              ),
            ],
            const SizedBox(height: 16),
            Text('Stay details', style: theme.textTheme.titleLarge),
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
                  if (property.roomNumbersFor(booking).isNotEmpty)
                    ListTile(
                      leading: const Icon(Icons.meeting_room_outlined),
                      title: const Text('Assigned room numbers'),
                      subtitle: Text(
                        property.roomNumbersFor(booking).join(', '),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final width = constraints.maxWidth >= 280
                            ? (constraints.maxWidth - 8) / 2
                            : constraints.maxWidth;
                        return Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final (label, date, icon) in [
                              ('Check-in', booking.dates.start, Icons.login),
                              ('Check-out', booking.dates.end, Icons.logout),
                            ])
                              SizedBox(
                                width: width,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: colors.surfaceContainerHigh,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Icon(
                                          icon,
                                          size: 18,
                                          color: colors.primary,
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          label,
                                          style: theme.textTheme.labelLarge,
                                        ),
                                        Text(format.formatMediumDate(date)),
                                        Text(
                                          TimeOfDay.fromDateTime(date)
                                              .format(context),
                                          style: theme.textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                  if (draft.requests.isNotEmpty)
                    ListTile(
                      title: const Text('Special requests'),
                      subtitle: Text(draft.requests),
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
                    const Divider(),
                    Text(
                      '${booking.extensions.isEmpty ? 'Total' : 'Original booking total'}: Rs. ${booking.total}',
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: colors.primary,
                      ),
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
            Text('Booking Timeline', style: theme.textTheme.titleLarge),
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
              if (booking.cancelledAt case final date?)
                ('Booking cancelled', date),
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
            if (booking.paymentReference case final reference?)
              Text('Transfer reference: $reference'),
            if (booking.checkoutCharges > 0)
              Text('Approved checkout charges: PKR ${booking.checkoutCharges}'),
            StayExtensionSlips(booking: booking),
            if (booking.rejectionReason case final reason?)
              Text('Rejection reason: $reason'),
            OutlinedButton.icon(
              icon: const Icon(Icons.person_outline),
              onPressed: () => showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  title: Text(draft.traveler),
                  content: Text(
                    '${booking.guestPhone ?? 'No phone or email is stored for this demo traveler.'}\n\nBooking reference: ${booking.reference}',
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
        bottomNavigationBar:
            booking.status != DemoBookingStatus.pending &&
                booking.status != DemoBookingStatus.awaitingPayment
            ? null
            : Material(
                color: colors.surface,
                elevation: 3,
                child: SafeArea(
                  minimum: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 8,
                    children: [
                      if (booking.status == DemoBookingStatus.pending)
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: theme.colorScheme.error,
                          ),
                          onPressed: () => _reject(context),
                          child: const Text('Reject Request'),
                        ),
                      if (booking.status == DemoBookingStatus.awaitingPayment)
                        FilledButton.icon(
                          icon: const Icon(Icons.verified_outlined),
                          onPressed: () => _verifyPayment(context),
                          label: const Text('Verify Payment & Confirm'),
                        ),
                      if (booking.status == DemoBookingStatus.pending)
                        FilledButton(
                          onPressed: () async {
                            var accepted = false;
                            try {
                              accepted = await repository.acceptStayPersisted(
                                booking,
                                hasAvailability: () => property.canAccept(
                                  booking,
                                  repository,
                                  DateTime.now(),
                                ),
                              );
                            } catch (_) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Could not save approval. Check your connection and try again.',
                                    ),
                                  ),
                                );
                              }
                              return;
                            }
                            if (!context.mounted) return;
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
              ),
      );
    },
  );
}
