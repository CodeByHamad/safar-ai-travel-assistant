import 'package:flutter/material.dart';

import '../../core/theme/safar_tokens.dart';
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

enum _RoomAvailability {
  available('Available'),
  booked('Booked'),
  maintenance('Maintenance'),
  active('Active'),
  inactive('Inactive');

  const _RoomAvailability(this.label);
  final String label;
}

class _OwnerRoomsState extends State<OwnerRooms> {
  String _query = '';
  _RoomAvailability? _availability;
  RoomCategory? _category;
  int? _seats;

  @override
  Widget build(BuildContext context) {
    final records = widget.property.bookings(widget.repository);
    final now = DateTime.now();
    final query = _query.trim().toLowerCase();
    final rooms = widget.property.rooms.where((room) {
      final category =
          room.category ??
          switch (room.id) {
            'standard' => RoomCategory.standard,
            'deluxe' => RoomCategory.deluxe,
            'family' => RoomCategory.basic,
            _ => null,
          };
      if (!(room.name.toLowerCase().contains(query) ||
              (room.roomNumber?.toLowerCase().contains(query) ?? false)) ||
          (_category != null && category != _category) ||
          (_seats != null && room.capacity != _seats)) {
        return false;
      }
      final totals = widget.property.inventory(room, records, now, now);
      return switch (_availability) {
        null => true,
        _RoomAvailability.available => totals.available > 0,
        _RoomAvailability.booked => totals.reserved + totals.occupied > 0,
        _RoomAvailability.maintenance => totals.maintenance > 0,
        _RoomAvailability.active => room.active,
        _RoomAvailability.inactive => !room.active,
      };
    }).toList();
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
            FilledButton.tonalIcon(
              onPressed: _openFilters,
              icon: const Icon(Icons.tune, size: 18),
              label: const Text('Filters'),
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
              label: const Text('Manage maintenance'),
              onPressed: () =>
                  openMaintenance(context, widget.property, widget.repository),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_availability != null || _category != null || _seats != null)
          Wrap(
            spacing: 8,
            children: [
              if (_availability case final status?)
                InputChip(
                  label: Text(status.label),
                  onDeleted: () => setState(() => _availability = null),
                ),
              if (_category case final category?)
                InputChip(
                  label: Text(category.label),
                  onDeleted: () => setState(() => _category = null),
                ),
              if (_seats case final seats?)
                InputChip(
                  label: Text(_seatLabel(seats)),
                  onDeleted: () => setState(() => _seats = null),
                ),
            ],
          ),
        Text(
          '${rooms.length} room listings',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        if (rooms.isEmpty) const Text('No rooms match these filters.'),
        for (final room in rooms)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _roomCard(context, room, records, now),
          ),
      ],
    );
  }

  String _seatLabel(int seats) =>
      '${const {2: 'Two', 3: 'Three', 4: 'Four', 5: 'Five'}[seats]} Seater';

  Future<void> _openFilters() async {
    var availability = _availability;
    var category = _category;
    var seats = _seats;
    final result =
        await showModalBottomSheet<(_RoomAvailability?, RoomCategory?, int?)>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          showDragHandle: true,
          builder: (context) => StatefulBuilder(
            builder: (context, update) {
              final text = Theme.of(context).textTheme;
              return SafeArea(
                top: false,
                child: FractionallySizedBox(
                  heightFactor: .84,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Room filters',
                                style: text.headlineSmall,
                              ),
                            ),
                            TextButton(
                              onPressed: () => update(() {
                                availability = null;
                                category = null;
                                seats = null;
                              }),
                              child: const Text('Clear all'),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 8,
                          ),
                          children: [
                            Text('Availability today', style: text.titleMedium),
                            _filterOptions(
                              'Any status',
                              _RoomAvailability.values,
                              availability,
                              (status) => status.label,
                              (value) => update(() => availability = value),
                            ),
                            Text('Room type', style: text.titleMedium),
                            _filterOptions(
                              'Any type',
                              RoomCategory.values,
                              category,
                              (type) => type.label,
                              (value) => update(() => category = value),
                            ),
                            Text('Seating capacity', style: text.titleMedium),
                            _filterOptions(
                              'Any capacity',
                              const [2, 3, 4, 5],
                              seats,
                              _seatLabel,
                              (value) => update(() => seats = value),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                        child: FilledButton(
                          onPressed: () => Navigator.pop(context, (
                            availability,
                            category,
                            seats,
                          )),
                          child: const Text('Apply filters'),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
    if (!mounted || result == null) return;
    setState(() {
      _availability = result.$1;
      _category = result.$2;
      _seats = result.$3;
    });
  }

  Widget _filterOptions<T>(
    String all,
    List<T> options,
    T? selected,
    String Function(T) label,
    ValueChanged<T?> select,
  ) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 16),
    child: Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final option in <T?>[null, ...options])
          ChoiceChip(
            label: Text(option == null ? all : label(option)),
            selected: option == selected,
            onSelected: (_) => select(option),
          ),
      ],
    ),
  );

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
      child: InkWell(
        onTap: () => _details(room),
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
                        if (room.isPooled && room.roomNumber != null)
                          Text(
                            'Room ${room.roomNumber}',
                            style: theme.textTheme.labelMedium,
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
      ),
    );
  }

  void _details(RoomType room) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => _OwnerRoomDetails(
          roomId: room.id,
          property: widget.property,
          repository: widget.repository,
        ),
      ),
    );
  }
}

enum _RoomDetailAction { maintenance, listing }

class _OwnerRoomDetails extends StatelessWidget {
  const _OwnerRoomDetails({
    required this.roomId,
    required this.property,
    required this.repository,
  });

  final String roomId;
  final DemoProperty property;
  final DemoBookingRepository repository;

  Future<void> _toggleListing(BuildContext context, RoomType room) async {
    if (!room.active) {
      property.saveRoom(room.copyWith(active: true));
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Deactivate room listing?'),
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
      final current = property.rooms.firstWhere((room) => room.id == roomId);
      property.saveRoom(current.copyWith(active: false));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([property, repository]),
    builder: (context, child) {
      final room = property.rooms.firstWhere((room) => room.id == roomId);
      final theme = Theme.of(context);
      final colors = theme.colorScheme;
      final format = MaterialLocalizations.of(context);
      final today = DateUtils.dateOnly(DateTime.now());
      final records = property
          .bookings(repository)
          .where((booking) => property.matchesRoom(booking, room))
          .toList();
      final currentGuests = records.where(
        (booking) =>
            booking.status == DemoBookingStatus.ongoing &&
            booking.checkedInAt != null &&
            booking.checkedOutAt == null,
      );
      final confirmed =
          records
              .where(
                (booking) =>
                    booking.status == DemoBookingStatus.confirmed &&
                    !booking.dates.start.isBefore(today),
              )
              .toList()
            ..sort((a, b) => a.dates.start.compareTo(b.dates.start));
      final detailPhotos = {
        for (final photo in room.photos)
          if (photo != room.image) photo,
      }.take(4).toList();
      final gallery = [room.image, ...detailPhotos];
      final amenities = room.amenities
          .split(',')
          .map((amenity) => amenity.trim())
          .where((amenity) => amenity.isNotEmpty);
      return Scaffold(
        appBar: AppBar(
          title: Text(room.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          actions: [
            PopupMenuButton<_RoomDetailAction>(
              tooltip: 'More room actions',
              onSelected: (action) {
                switch (action) {
                  case _RoomDetailAction.maintenance:
                    openMaintenanceEditor(
                      context,
                      property,
                      repository,
                      roomId: roomId,
                    );
                  case _RoomDetailAction.listing:
                    _toggleListing(context, room);
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: _RoomDetailAction.maintenance,
                  child: Text('Add to maintenance'),
                ),
                PopupMenuItem(
                  value: _RoomDetailAction.listing,
                  child: Text(
                    room.active ? 'Deactivate listing' : 'Reactivate listing',
                  ),
                ),
              ],
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            _RoomPhoto(photos: gallery, index: 0, banner: true),
            _RoomDetailSection(
              title: 'Room details',
              icon: Icons.meeting_room_outlined,
              children: [
                Text(
                  'Rs. ${format.formatDecimal(room.rate)} / night',
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: colors.primary,
                  ),
                ),
                Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: _RoomFact(
                        Icons.tag,
                        'Room number',
                        room.roomNumber ?? 'Not set',
                      ),
                    ),
                    Expanded(
                      child: _RoomFact(
                        Icons.category_outlined,
                        'Room type',
                        room.category?.label ?? room.name,
                      ),
                    ),
                  ],
                ),
                Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: _RoomFact(Icons.bed_outlined, 'Beds', room.beds),
                    ),
                    Expanded(
                      child: _RoomFact(
                        Icons.groups_outlined,
                        'Capacity',
                        '${room.capacity} guests',
                      ),
                    ),
                  ],
                ),
                Text('${room.adults} adults · ${room.children} children'),
                if (room.description.trim().isNotEmpty) Text(room.description),
                if (room.policies.trim().isNotEmpty) ...[
                  Text('Room policies', style: theme.textTheme.titleSmall),
                  Text(room.policies),
                ],
              ],
            ),
            if (amenities.isNotEmpty)
              _RoomDetailSection(
                title: 'Amenities',
                icon: Icons.checklist_outlined,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final amenity in amenities)
                        Chip(
                          label: Text(
                            amenity,
                            style: theme.textTheme.bodyLarge,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            if (detailPhotos.isNotEmpty)
              _RoomDetailSection(
                title: 'Images',
                icon: Icons.photo_library_outlined,
                children: [
                  for (var index = 0; index < detailPhotos.length; index += 2)
                    Row(
                      spacing: 8,
                      children: [
                        Expanded(
                          child: _RoomPhoto(photos: gallery, index: index + 1),
                        ),
                        Expanded(
                          child: index + 1 < detailPhotos.length
                              ? _RoomPhoto(photos: gallery, index: index + 2)
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                ],
              ),
            _RoomDetailSection(
              title: 'Current guest',
              icon: Icons.person_pin_outlined,
              children: [
                if (currentGuests.isEmpty)
                  const Text('No guest is checked in.'),
                for (final (index, booking) in currentGuests.indexed) ...[
                  if (index > 0) const Divider(),
                  _RoomReservationCard(booking: booking, framed: false),
                ],
              ],
            ),
            _RoomDetailSection(
              title: 'Confirmed future bookings',
              icon: Icons.event_available_outlined,
              children: [
                if (confirmed.isEmpty)
                  const Text('No confirmed future bookings.'),
                for (final booking in confirmed)
                  _RoomReservationCard(booking: booking),
              ],
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Material(
            color: colors.surfaceContainerLow,
            elevation: 4,
            borderRadius: BorderRadius.circular(SafarCorners.feature),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: OverflowBar(
                alignment: MainAxisAlignment.spaceEvenly,
                overflowAlignment: OverflowBarAlignment.center,
                spacing: 8,
                overflowSpacing: 4,
                children: [
                  FilledButton.icon(
                    onPressed: () =>
                        openRoomEditor(context, property, room: room),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Edit Room'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => openOwnerCalendar(
                      context,
                      property,
                      repository,
                      roomId: roomId,
                    ),
                    icon: const Icon(Icons.calendar_month_outlined, size: 18),
                    label: const Text('Manage Availability'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _RoomPhoto extends StatelessWidget {
  const _RoomPhoto({
    required this.photos,
    required this.index,
    this.banner = false,
  });

  final List<String> photos;
  final int index;
  final bool banner;

  void _preview(BuildContext context) {
    var selected = index;
    showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => Dialog(
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: InteractiveViewer(
                  key: ValueKey(selected),
                  maxScale: 4,
                  child: SafarPhoto(
                    photos[selected],
                    width: double.infinity,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              if (photos.length > 1)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      tooltip: 'Previous photo',
                      onPressed: selected > 0
                          ? () => update(() => selected--)
                          : null,
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Text('${selected + 1} / ${photos.length}'),
                    IconButton(
                      tooltip: 'Next photo',
                      onPressed: selected + 1 < photos.length
                          ? () => update(() => selected++)
                          : null,
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Material(
    borderRadius: BorderRadius.circular(
      banner ? SafarCorners.feature : SafarCorners.control,
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => _preview(context),
      child: Stack(
        children: [
          SafarPhoto(
            photos[index],
            width: double.infinity,
            height: banner ? 218 : 112,
            semanticLabel: banner ? 'Room banner photo' : 'Room detail photo',
          ),
          if (banner)
            PositionedDirectional(
              bottom: 8,
              end: 8,
              child: FilledButton.tonalIcon(
                onPressed: () => _preview(context),
                icon: const Icon(Icons.fullscreen),
                label: Text(
                  photos.length == 1
                      ? 'View photo'
                      : 'View ${photos.length} photos',
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _RoomFact extends StatelessWidget {
  const _RoomFact(this.icon, this.label, this.value);

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 90),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(SafarCorners.control),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.primary),
          Text(label, style: theme.textTheme.labelMedium),
          Text(value, style: theme.textTheme.titleSmall),
        ],
      ),
    );
  }
}

class _RoomDetailSection extends StatelessWidget {
  const _RoomDetailSection({
    required this.title,
    required this.icon,
    required this.children,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card.outlined(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Row(
              spacing: 10,
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: colors.primaryContainer,
                  foregroundColor: colors.onPrimaryContainer,
                  child: Icon(icon, size: 18),
                ),
                Expanded(child: Text(title, style: theme.textTheme.titleLarge)),
              ],
            ),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _RoomReservationCard extends StatelessWidget {
  const _RoomReservationCard({required this.booking, this.framed = true});

  final DemoBooking booking;
  final bool framed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final draft = booking.details!;
    final format = MaterialLocalizations.of(context);
    String dateAndTime(DateTime date) =>
        '${format.formatMediumDate(date)} · ${TimeOfDay.fromDateTime(date).format(context)}';

    final content = Padding(
      padding: framed ? const EdgeInsets.all(12) : EdgeInsets.zero,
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
          ExpansionTile(
            key: PageStorageKey(booking.reference),
            tilePadding: EdgeInsets.zero,
            expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
            title: const Text('Reservation summary'),
            children: [
              Text('Total: Rs. ${format.formatDecimal(booking.total)}'),
              Text(
                booking.paidAt == null
                    ? 'Payment pending'
                    : 'Demo payment recorded',
              ),
              if (booking.assignedRoomNumbers.isNotEmpty)
                Text(
                  'Assigned rooms: ${booking.assignedRoomNumbers.join(', ')}',
                ),
              if (draft.requests.trim().isNotEmpty)
                Text('Guest requests: ${draft.requests}'),
            ],
          ),
        ],
      ),
    );
    return framed
        ? Card.outlined(margin: EdgeInsets.zero, child: content)
        : content;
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
