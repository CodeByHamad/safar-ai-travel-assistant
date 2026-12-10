import 'package:flutter/material.dart';

import '../../core/widgets/safar_photo.dart';
import '../bookings/booking_model.dart';
import 'numbered_room_editor.dart';
import 'owner_maintenance.dart';
import 'owner_demo_data.dart';

class OwnerRooms extends StatefulWidget {
  const OwnerRooms({
    super.key,
    required this.property,
    required this.repository,
  });
  final DemoProperty property;
  final DemoBookingRepository repository;

  @override
  State<OwnerRooms> createState() => _OwnerRoomsState();
}

class _OwnerRoomsState extends State<OwnerRooms> {
  String _query = '';
  String _filter = 'All';

  @override
  Widget build(BuildContext context) {
    final records = widget.property.bookings(widget.repository);
    final now = DateTime.now();
    final rooms = widget.property.rooms.where(
      (room) =>
          room.name.toLowerCase().contains(_query.trim().toLowerCase()) &&
          (_filter == 'All' || (_filter == 'Active') == room.active),
    );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                onChanged: (value) => setState(() => _query = value),
                decoration: const InputDecoration(
                  hintText: 'Search room types',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: 'Add Room',
              onPressed: () => openRoomEditor(context, widget.property),
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          children: [
            for (final label in ['All', 'Active', 'Inactive'])
              ChoiceChip(
                label: Text(label),
                selected: _filter == label,
                onSelected: (_) => setState(() => _filter = label),
              ),
            ActionChip(
              avatar: const Icon(Icons.calendar_month_outlined, size: 16),
              label: const Text('Calendar'),
              onPressed: () => openOwnerCalendar(
                context,
                widget.property,
                widget.repository,
              ),
            ),
            ActionChip(
              avatar: const Icon(Icons.build_outlined, size: 16),
              label: const Text('Maintenance'),
              onPressed: () =>
                  openMaintenance(context, widget.property, widget.repository),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (rooms.isEmpty) const Text('No room types match this filter.'),
        for (final room in rooms)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _roomCard(context, room, records, now),
          ),
      ],
    );
  }

  Widget _roomCard(
    BuildContext context,
    RoomType room,
    Iterable<DemoBooking> records,
    DateTime now,
  ) {
    final totals = widget.property.inventory(room, records, now, now);
    final theme = Theme.of(context);
    return Card.outlined(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SafarPhoto(
                    room.image,
                    width: 100,
                    height: 94,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        room.name,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${room.capacity} guests · ${room.beds}',
                        style: theme.textTheme.bodySmall,
                      ),
                      Text(room.amenities, style: theme.textTheme.bodySmall),
                      const SizedBox(height: 4),
                      Text(
                        'Rs. ${room.rate} / night',
                        style: theme.textTheme.labelLarge,
                      ),
                      Text(
                        room.active
                            ? 'Active · ${room.units} total units'
                            : 'Inactive · ${room.units} units',
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${totals.available} available · ${totals.occupied} occupied · ${totals.reserved} reserved · ${totals.maintenance} maintenance',
              style: theme.textTheme.bodySmall,
            ),
            Wrap(
              spacing: 6,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.tune, size: 16),
                  onPressed: () => _details(room),
                  label: const Text('Manage'),
                ),
                FilledButton.icon(
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  onPressed: () =>
                      openRoomEditor(context, widget.property, room: room),
                  label: const Text('Edit'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _details(RoomType room) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => ListenableBuilder(
          listenable: Listenable.merge([widget.property, widget.repository]),
          builder: (context, child) {
            final current = widget.property.rooms.firstWhere(
              (item) => item.id == room.id,
            );
            final records = widget.property
                .bookings(widget.repository)
                .where(
                  (booking) => widget.property.matchesRoom(booking, current),
                )
                .toList();
            return Scaffold(
              appBar: AppBar(title: Text(current.name)),
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  for (final photo in [
                    ?current.advertisementPhoto,
                    ...current.photos,
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SafarPhoto(
                          photo,
                          height: 132,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  Text(
                    current.description.isEmpty
                        ? current.beds
                        : current.description,
                  ),
                  Text(
                    '${current.adults} adults · ${current.children} children per room',
                  ),
                  Text(current.amenities),
                  Text(current.policies),
                  Text('Rs. ${current.rate} / night'),
                  const SizedBox(height: 14),
                  Card.outlined(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Room actions',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              FilledButton.tonalIcon(
                                icon: const Icon(
                                  Icons.calendar_month_outlined,
                                  size: 18,
                                ),
                                label: const Text('Manage Availability'),
                                onPressed: () => openOwnerCalendar(
                                  context,
                                  widget.property,
                                  widget.repository,
                                  roomId: current.id,
                                ),
                              ),
                              FilledButton.icon(
                                icon: const Icon(Icons.edit_outlined, size: 18),
                                label: const Text('Edit Room'),
                                onPressed: () => openRoomEditor(
                                  context,
                                  widget.property,
                                  room: current,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Room reservations',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    '${records.length} reservations · ${records.where((b) => b.paidAt != null).length} paid',
                  ),
                  if (records.isEmpty)
                    const Text('No reservations for this room type.'),
                  for (final booking in records)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: _RoomReservationCard(booking: booking),
                    ),
                  if (current.active)
                    OutlinedButton(
                      onPressed: () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: const Text('Deactivate room type?'),
                            content: const Text(
                              'The room will stop accepting new requests. Existing bookings and history are kept.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: const Text('Cancel'),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(context, true),
                                child: const Text('Deactivate'),
                              ),
                            ],
                          ),
                        );
                        if (context.mounted && confirmed == true) {
                          widget.property.saveRoom(
                            current.copyWith(active: false),
                          );
                        }
                      },
                      child: const Text('Deactivate listing'),
                    )
                  else
                    OutlinedButton(
                      onPressed: () => widget.property.saveRoom(
                        current.copyWith(active: true),
                      ),
                      child: const Text('Reactivate listing'),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _RoomReservationCard extends StatelessWidget {
  const _RoomReservationCard({required this.booking});

  final DemoBooking booking;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final draft = booking.details!;
    final format = MaterialLocalizations.of(context);
    String dateAndTime(DateTime date) =>
        '${format.formatMediumDate(date)} · ${TimeOfDay.fromDateTime(date).format(context)}';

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
                  radius: 18,
                  backgroundColor: colors.primaryContainer,
                  foregroundColor: colors.onPrimaryContainer,
                  child: const Icon(Icons.person_outline, size: 20),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        draft.traveler,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(booking.reference, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${draft.inventoryUnits} room(s)${draft.guestCount == null ? '' : ' · ${draft.guestCount} guests'} · ${booking.source.label}',
              style: theme.textTheme.bodySmall,
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Chip(label: Text(booking.status.label)),
            ),
            const Divider(height: 12),
            _stayTime(
              context,
              icon: Icons.login,
              label: 'Check-in',
              scheduled: dateAndTime(booking.dates.start),
              actual: booking.checkedInAt == null
                  ? null
                  : dateAndTime(booking.checkedInAt!),
            ),
            const SizedBox(height: 8),
            _stayTime(
              context,
              icon: Icons.logout,
              label: 'Check-out',
              scheduled: dateAndTime(booking.dates.end),
              actual: booking.checkedOutAt == null
                  ? null
                  : dateAndTime(booking.checkedOutAt!),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stayTime(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String scheduled,
    String? actual,
  }) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: theme.colorScheme.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: theme.textTheme.labelLarge),
              Text('Scheduled: $scheduled'),
              if (actual != null) Text('Actual: $actual'),
            ],
          ),
        ),
      ],
    );
  }
}

Future<void> openRoomEditor(
  BuildContext context,
  DemoProperty property, {
  RoomType? room,
}) => Navigator.push<void>(
  context,
  MaterialPageRoute(
    builder: (context) => NumberedRoomEditor(property: property, room: room),
  ),
);

Future<void> openOwnerCalendar(
  BuildContext context,
  DemoProperty property,
  DemoBookingRepository repository, {
  String? roomId,
}) => Navigator.push<void>(
  context,
  MaterialPageRoute(
    builder: (context) => _OwnerCalendar(
      property: property,
      repository: repository,
      roomId: roomId,
    ),
  ),
);

class _OwnerCalendar extends StatefulWidget {
  const _OwnerCalendar({
    required this.property,
    required this.repository,
    this.roomId,
  });
  final DemoProperty property;
  final DemoBookingRepository repository;
  final String? roomId;

  @override
  State<_OwnerCalendar> createState() => _OwnerCalendarState();
}

enum _CalendarMode { day, week, month }

class _OwnerCalendarState extends State<_OwnerCalendar> {
  late String? _roomId = widget.roomId;
  DateTime _selected = DateUtils.dateOnly(DateTime.now());
  _CalendarMode _mode = _CalendarMode.week;

  void _move(int direction) => setState(() {
    _selected = _mode == _CalendarMode.month
        ? DateTime(_selected.year, _selected.month + direction)
        : DateTime(
            _selected.year,
            _selected.month,
            _selected.day + direction * (_mode == _CalendarMode.week ? 7 : 1),
          );
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final format = MaterialLocalizations.of(context);
    final records = widget.property.bookings(widget.repository).toList();
    final rooms = widget.property.rooms.where(
      (room) => _roomId == null || room.id == _roomId,
    );
    final now = DateTime.now();
    final days = switch (_mode) {
      _CalendarMode.day => [_selected],
      _CalendarMode.week => [
        for (var i = 0; i < 7; i++)
          DateTime(
            _selected.year,
            _selected.month,
            _selected.day - _selected.weekday + 1 + i,
          ),
      ],
      _CalendarMode.month => [
        for (
          var i = 1;
          i <= DateUtils.getDaysInMonth(_selected.year, _selected.month);
          i++
        )
          DateTime(_selected.year, _selected.month, i),
      ],
    };
    final relevant = records.where(
      (booking) =>
          rooms.any((room) => widget.property.matchesRoom(booking, room)) &&
          (DateUtils.isSameDay(booking.dates.start, _selected) ||
              DateUtils.isSameDay(booking.dates.end, _selected) ||
              (!booking.dates.start.isAfter(_selected) &&
                  booking.dates.end.isAfter(_selected)) ||
              (booking.status == DemoBookingStatus.ongoing &&
                  booking.dates.end.isBefore(now) &&
                  !_selected.isBefore(DateUtils.dateOnly(now)))),
    );
    return Scaffold(
      appBar: AppBar(
        title: const Text('Availability Calendar'),
        actions: [
          TextButton(
            onPressed: () =>
                setState(() => _selected = DateUtils.dateOnly(DateTime.now())),
            child: const Text('Today'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<_CalendarMode>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: _CalendarMode.day, label: Text('Day')),
              ButtonSegment(value: _CalendarMode.week, label: Text('Week')),
              ButtonSegment(value: _CalendarMode.month, label: Text('Month')),
            ],
            selected: {_mode},
            onSelectionChanged: (value) => setState(() => _mode = value.single),
          ),
          DropdownButtonFormField<String>(
            initialValue: _roomId ?? '',
            decoration: const InputDecoration(labelText: 'Room type'),
            items: [
              const DropdownMenuItem(value: '', child: Text('All room types')),
              for (final room in widget.property.rooms)
                DropdownMenuItem(value: room.id, child: Text(room.name)),
            ],
            onChanged: (value) =>
                setState(() => _roomId = value == '' ? null : value),
          ),
          Row(
            children: [
              IconButton(
                tooltip: 'Previous dates',
                onPressed: () => _move(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  format.formatMonthYear(_selected),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: 'Next dates',
                onPressed: () => _move(1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          if (_mode != _CalendarMode.day)
            Wrap(
              spacing: 6,
              children: [
                for (final date in days)
                  ChoiceChip(
                    label: Text(
                      '${date.day} · ${rooms.fold(0, (sum, room) => sum + widget.property.inventory(room, records, date, now).available)}',
                    ),
                    selected: DateUtils.isSameDay(date, _selected),
                    onSelected: (_) => setState(() => _selected = date),
                  ),
              ],
            ),
          const SizedBox(height: 12),
          Text(
            format.formatFullDate(_selected),
            style: theme.textTheme.titleMedium,
          ),
          for (final room in rooms)
            Builder(
              builder: (context) {
                final inventory = widget.property.inventory(
                  room,
                  records,
                  _selected,
                  now,
                );
                return Card.outlined(
                  child: ListTile(
                    title: Text(room.name),
                    subtitle: Text(
                      '${inventory.available} available · ${inventory.reserved} reserved · ${inventory.occupied} occupied · ${inventory.maintenance} maintenance',
                    ),
                  ),
                );
              },
            ),
          const SizedBox(height: 12),
          Text(
            'Arrivals, departures and reservations',
            style: theme.textTheme.titleMedium,
          ),
          if (relevant.isEmpty) const Text('No bookings on this date.'),
          for (final booking in relevant)
            ListTile(
              title: Text(booking.reference),
              subtitle: Text(
                '${booking.details!.option} · ${booking.status.label}',
              ),
              trailing: Text(
                DateUtils.isSameDay(booking.dates.start, _selected)
                    ? 'Arrival'
                    : DateUtils.isSameDay(booking.dates.end, _selected)
                    ? 'Departure'
                    : 'Stay',
              ),
            ),
          for (final block in widget.property.maintenance.where(
            (block) =>
                rooms.any((room) => room.id == block.room) &&
                DateUtils.dateOnly(block.start).compareTo(_selected) <= 0 &&
                block.end.isAfter(_selected),
          ))
            ListTile(
              leading: const Icon(Icons.build_outlined),
              title: Text(block.reason),
              subtitle: Text('${block.units} rooms blocked'),
            ),
        ],
      ),
    );
  }
}
