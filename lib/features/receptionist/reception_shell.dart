import 'package:flutter/material.dart';

import '../bookings/booking_model.dart';
import '../guest_house_owner/owner_front_desk.dart';
import '../guest_house_owner/owner_operations.dart';
import 'reception_desk.dart';

enum _Tab { dashboard, bookings, scan, rooms, profile }

enum _Queue {
  arrivals('Arrivals'),
  departures('Departures'),
  pending('Pending'),
  inHouse('In house'),
  overdue('Overdue'),
  walkIns('Walk-ins');

  const _Queue(this.label);
  final String label;
}

class ReceptionShell extends StatefulWidget {
  const ReceptionShell({
    super.key,
    required this.desk,
    required this.active,
    required this.onExit,
  });
  final ReceptionDesk desk;
  final bool active;
  final VoidCallback onExit;

  @override
  State<ReceptionShell> createState() => _ReceptionShellState();
}

class _ReceptionShellState extends State<ReceptionShell> {
  _Tab _tab = _Tab.dashboard;
  _Queue? _queue;

  List<DemoBooking> _filter(_Queue? queue, DateTime now) {
    final records = widget.desk.bookings;
    final today = DateUtils.dateOnly(now);
    return records
        .where(
          (booking) => switch (queue) {
            _Queue.arrivals =>
              booking.status == DemoBookingStatus.confirmed &&
                  !DateUtils.dateOnly(booking.dates.start).isBefore(today),
            _Queue.departures => booking.status == DemoBookingStatus.ongoing,
            _Queue.pending => booking.status == DemoBookingStatus.pending,
            _Queue.inHouse => booking.status == DemoBookingStatus.ongoing,
            _Queue.overdue =>
              booking.status == DemoBookingStatus.ongoing &&
                  booking.dates.end.isBefore(now),
            _Queue.walkIns => booking.source == DemoBookingSource.walkIn,
            null => true,
          },
        )
        .toList()
      ..sort(
        (a, b) => switch (queue) {
          _Queue.departures ||
          _Queue.overdue => a.dates.end.compareTo(b.dates.end),
          _Queue.arrivals => a.dates.start.compareTo(b.dates.start),
          _ => b.requestedAt.compareTo(a.requestedAt),
        },
      );
  }

  void _showQueue(_Queue queue) => setState(() {
    _queue = queue;
    _tab = _Tab.bookings;
  });

  void _select(_Tab tab) => setState(() => _tab = tab);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.desk.changes,
    builder: (context, child) {
      final employee = widget.desk.employee;
      if (employee == null) return _blocked(context);
      final now = DateTime.now();
      return PopScope(
        canPop: !widget.active || _tab == _Tab.dashboard,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && widget.active) _select(_Tab.dashboard);
        },
        child: Scaffold(
          appBar: AppBar(
            title: _tab == _Tab.dashboard
                ? const Row(
                    children: [
                      Icon(Icons.terrain),
                      SizedBox(width: 8),
                      Text('Safar AI'),
                    ],
                  )
                : Text(switch (_tab) {
                    _Tab.bookings => 'Bookings',
                    _Tab.rooms => 'Room availability',
                    _Tab.scan => 'Scan booking QR',
                    _Tab.profile => 'Receptionist profile',
                    _ => 'Front desk',
                  }),
            actions: [
              if (_tab == _Tab.dashboard)
                IconButton(
                  tooltip: 'Operational alerts',
                  icon: const Icon(Icons.notifications_none),
                  onPressed: () => _showQueue(_Queue.overdue),
                ),
            ],
          ),
          body: IndexedStack(
            index: _tab.index,
            children: [
              _dashboard(context, employee, now),
              _bookings(context, now),
              _scanPreview(context),
              _rooms(context, now),
              _profile(context, employee),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab.index,
            onDestinationSelected: (index) => _select(_Tab.values[index]),
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.dashboard_outlined),
                label: 'Dashboard',
              ),
              const NavigationDestination(
                icon: Icon(Icons.event_note_outlined),
                label: 'Bookings',
              ),
              NavigationDestination(
                icon: CircleAvatar(
                  radius: 17,
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Theme.of(context).colorScheme.onPrimary,
                  child: const Icon(Icons.qr_code_scanner, size: 19),
                ),
                label: 'Scan QR',
              ),
              const NavigationDestination(
                icon: Icon(Icons.bed_outlined),
                label: 'Rooms',
              ),
              const NavigationDestination(
                icon: Icon(Icons.person_outline),
                label: 'Profile',
              ),
            ],
          ),
        ),
      );
    },
  );

  Widget _blocked(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Receptionist access')),
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_outline, size: 42),
            const SizedBox(height: 12),
            Text(switch (widget.desk.access) {
              ReceptionAccess.disabled => 'This account is disabled',
              ReceptionAccess.wrongProperty =>
                'This employee belongs to another guest house',
              ReceptionAccess.removed => 'This staff account was removed',
              ReceptionAccess.active => 'Employee details are unavailable',
            }, textAlign: TextAlign.center),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: widget.onExit,
              child: const Text('Return to demo'),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _dashboard(BuildContext context, Receptionist employee, DateTime now) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final rooms = widget.desk.rooms(now);
    final arrivals = _filter(_Queue.arrivals, now);
    final departures = _filter(_Queue.departures, now);
    final overdue = _filter(_Queue.overdue, now).length;
    final pending = _filter(_Queue.pending, now).length;
    final arrivalToday = arrivals
        .where((booking) => DateUtils.isSameDay(booking.dates.start, now))
        .length;
    final departureToday = departures
        .where((booking) => DateUtils.isSameDay(booking.dates.end, now))
        .length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
      children: [
        Card(
          color: colors.primaryContainer,
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(17),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: colors.primary,
                  foregroundColor: colors.onPrimary,
                  child: const Icon(Icons.badge_outlined),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Front desk',
                        style: text.titleSmall?.copyWith(
                          color: colors.onPrimaryContainer,
                        ),
                      ),
                      Text(
                        employee.name,
                        style: text.headlineSmall?.copyWith(
                          color: colors.onPrimaryContainer,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        widget.desk.propertyName ?? '',
                        style: TextStyle(color: colors.onPrimaryContainer),
                      ),
                      Text(
                        MaterialLocalizations.of(context).formatFullDate(now),
                        style: text.bodySmall?.copyWith(
                          color: colors.onPrimaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, area) => Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (label, amount, icon) in [
                (
                  'Available',
                  rooms.fold<int>(0, (sum, room) => sum + room.available),
                  Icons.bed_outlined,
                ),
                (
                  'Occupied',
                  rooms.fold<int>(0, (sum, room) => sum + room.occupied),
                  Icons.people_outline,
                ),
                (
                  'Reserved',
                  rooms.fold<int>(0, (sum, room) => sum + room.reserved),
                  Icons.event_available_outlined,
                ),
                (
                  'Maintenance',
                  rooms.fold<int>(0, (sum, room) => sum + room.maintenance),
                  Icons.build_outlined,
                ),
              ])
                SizedBox(
                  width: (area.maxWidth - 8) / 2,
                  child: Card.outlined(
                    margin: EdgeInsets.zero,
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => _select(_Tab.rooms),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Icon(icon, size: 19, color: colors.primary),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '$amount',
                                    style: text.titleLarge?.copyWith(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(label, style: text.bodySmall),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text('Today’s desk', style: text.titleLarge),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            ActionChip(
              avatar: const Icon(Icons.login, size: 18),
              label: Text('$arrivalToday arrivals'),
              onPressed: () => _showQueue(_Queue.arrivals),
            ),
            ActionChip(
              avatar: const Icon(Icons.logout, size: 18),
              label: Text('$departureToday departures'),
              onPressed: () => _showQueue(_Queue.departures),
            ),
            ActionChip(
              avatar: const Icon(Icons.pending_actions, size: 18),
              label: Text('$pending pending'),
              onPressed: () => _showQueue(_Queue.pending),
            ),
            ActionChip(
              avatar: Icon(
                Icons.schedule,
                size: 18,
                color: overdue > 0 ? colors.error : null,
              ),
              label: Text('$overdue overdue'),
              onPressed: () => _showQueue(_Queue.overdue),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text('Quick actions', style: text.titleLarge),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            FilledButton.icon(
              onPressed: () => _select(_Tab.scan),
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('Scan booking QR'),
            ),
            OutlinedButton.icon(
              onPressed: () => _showQueue(_Queue.walkIns),
              icon: const Icon(Icons.person_add_alt_1_outlined),
              label: const Text('Walk-ins'),
            ),
            OutlinedButton.icon(
              onPressed: () => _showQueue(_Queue.arrivals),
              icon: const Icon(Icons.login),
              label: const Text('Check-in queue'),
            ),
            OutlinedButton.icon(
              onPressed: () => _showQueue(_Queue.departures),
              icon: const Icon(Icons.logout),
              label: const Text('Checkout queue'),
            ),
            OutlinedButton.icon(
              onPressed: () => _showQueue(_Queue.inHouse),
              icon: const Icon(Icons.people_outline),
              label: const Text('Current guests'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (overdue > 0)
          Card(
            color: colors.errorContainer,
            child: ListTile(
              leading: Icon(
                Icons.priority_high,
                color: colors.onErrorContainer,
              ),
              title: Text(
                '$overdue overdue ${overdue == 1 ? 'stay' : 'stays'}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _showQueue(_Queue.overdue),
            ),
          ),
        _agenda(context, 'Upcoming arrivals', arrivals, _Queue.arrivals),
        _agenda(
          context,
          'Upcoming departures',
          departures
              .where((booking) => !booking.dates.end.isBefore(now))
              .toList(),
          _Queue.departures,
        ),
        const SizedBox(height: 12),
        Text('Recent personal activity', style: text.titleLarge),
        if (widget.desk.activity.isEmpty)
          const ListTile(title: Text('No personal activity yet')),
        for (final event in widget.desk.activity.take(3))
          ListTile(
            leading: const Icon(Icons.history),
            title: Text(event.label),
            subtitle: Text(ownerDateTime(context, event.date)),
          ),
      ],
    );
  }

  Widget _agenda(
    BuildContext context,
    String title,
    List<DemoBooking> records,
    _Queue queue,
  ) => Card.outlined(
    child: Column(
      children: [
        ListTile(
          title: Text(title),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _showQueue(queue),
        ),
        if (records.isEmpty) const ListTile(title: Text('Nothing scheduled')),
        for (final booking in records.take(2))
          ListTile(
            title: Text(booking.details!.traveler),
            subtitle: Text(
              '${booking.details!.option} · ${ownerDateTime(context, queue == _Queue.arrivals ? booking.dates.start : booking.dates.end)}',
            ),
          ),
      ],
    ),
  );

  Widget _bookings(BuildContext context, DateTime now) {
    final records = _filter(_queue, now);
    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (final queue in <_Queue?>[null, ..._Queue.values])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(queue?.label ?? 'All'),
                    selected: _queue == queue,
                    onSelected: (_) => setState(() => _queue = queue),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (records.isEmpty)
                const Center(child: Text('No bookings in this queue')),
              for (final booking in records)
                Card.outlined(
                  child: ListTile(
                    leading: const Icon(Icons.event_note_outlined),
                    title: Text(booking.details!.traveler),
                    subtitle: Text(
                      '${booking.details!.option} · ${booking.reference}\n${ownerDateTime(context, booking.dates.start)} – ${ownerDateTime(context, booking.dates.end)}',
                    ),
                    isThreeLine: true,
                    trailing: Text(booking.status.label),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _rooms(BuildContext context, DateTime now) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Text(
        MaterialLocalizations.of(context).formatFullDate(now),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 8),
      if (widget.desk.rooms(now).isEmpty)
        const ListTile(title: Text('No room inventory available')),
      for (final room in widget.desk.rooms(now))
        Card.outlined(
          child: ListTile(
            leading: const Icon(Icons.bed_outlined),
            title: Text(room.name),
            subtitle: Text(
              '${room.available} available · ${room.occupied} occupied\n${room.reserved} reserved · ${room.maintenance} maintenance',
            ),
            isThreeLine: true,
          ),
        ),
    ],
  );

  Widget _scanPreview(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.qr_code_scanner,
            size: 54,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: 12),
          Text(
            'Booking verification',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          const Text(
            'Camera and manual ticket verification arrive in Stage 5.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          OutlinedButton(
            onPressed: () => _showQueue(_Queue.arrivals),
            child: const Text('View arrivals'),
          ),
        ],
      ),
    ),
  );

  Widget _profile(BuildContext context, Receptionist employee) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Card.outlined(
        child: ListTile(
          leading: const CircleAvatar(child: Icon(Icons.badge_outlined)),
          title: Text(employee.name),
          subtitle: Text('Receptionist · Active\n${employee.email}'),
          isThreeLine: true,
        ),
      ),
      ListTile(
        leading: const Icon(Icons.house_outlined),
        title: Text(widget.desk.propertyName ?? ''),
        subtitle: const Text('Assigned guest house'),
      ),
      ListTile(
        leading: const Icon(Icons.calendar_today_outlined),
        title: Text(ownerDateTime(context, employee.joined)),
        subtitle: const Text('Joined'),
      ),
      OutlinedButton(
        onPressed: widget.onExit,
        child: const Text('Exit receptionist demo'),
      ),
    ],
  );
}
