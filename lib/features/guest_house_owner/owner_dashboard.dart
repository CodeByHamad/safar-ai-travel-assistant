import 'package:flutter/material.dart';

import '../../core/theme/safar_theme.dart';
import '../../core/theme/safar_tokens.dart';
import '../../core/widgets/safar_photo.dart';
import '../bookings/booking_model.dart';
import 'owner_demo_data.dart';
import 'property_deal.dart';

enum OwnerDashboardAction {
  bookings,
  checkIns,
  checkOuts,
  overdue,
  rooms,
  availableRooms,
  maintenance,
  deals,
  activeCampaigns,
  addRoom,
  walkIn,
  scan,
  calendar,
  analytics,
  notifications,
  activity,
}

class OwnerDashboard extends StatelessWidget {
  const OwnerDashboard({
    super.key,
    required this.data,
    required this.onAction,
    required this.onBooking,
    required this.onDeal,
  });

  final OwnerDashboardData data;
  final ValueChanged<OwnerDashboardAction> onAction;
  final ValueChanged<DemoBooking> onBooking;
  final ValueChanged<PropertyDeal> onDeal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final type = theme.textTheme;
    final format = MaterialLocalizations.of(context);
    final status =
        theme.extension<SafarStatusColors>() ??
        (theme.brightness == Brightness.light
            ? SafarStatusColors.light
            : SafarStatusColors.dark);
    final inventory = [
      ('Available', data.availableUnits, status.success),
      ('Occupied', data.occupiedUnits, status.occupied),
      ('Reserved', data.reservedUnits, status.reserved),
      ('Maintenance', data.maintenanceUnits, status.warning),
      if (data.inactiveUnits > 0)
        ('Inactive', data.inactiveUnits, colors.outline),
    ];
    final occupancy = data.totalUnits == 0
        ? 0.0
        : (data.occupiedUnits / data.totalUnits).clamp(0.0, 1.0);
    final schedule = [
      for (final booking in data.arrivals) (booking, booking.dates.start, true),
      for (final booking in data.departures)
        (booking, booking.dates.end, false),
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    final priorities = [
      if (data.roomTypeConflicts > 0)
        (
          Icons.warning_amber,
          '${data.roomTypeConflicts} room types over capacity',
          'Review room inventory',
          status.warning,
          OwnerDashboardAction.rooms,
        ),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        Text('Hello! ${data.property.ownerName}', style: type.headlineSmall),
        Text(
          'Manage your rooms, reservations and guest services.',
          style: type.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        _property(context),
        const SizedBox(height: 18),
        Align(
          alignment: Alignment.centerLeft,
          child: Text('Quick actions', style: type.titleLarge),
        ),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: MediaQuery.sizeOf(context).width >= 1200 ? 3 : 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          mainAxisExtent: 104,
          children: [
            for (final (count, label, icon, tint, onTap) in [
              (
                data.arrivals.length,
                'Check-ins\nToday',
                Icons.login,
                status.success,
                () => onAction(OwnerDashboardAction.checkIns),
              ),
              (
                data.departures.length,
                'Check-outs\nToday',
                Icons.logout,
                colors.error,
                () => onAction(OwnerDashboardAction.checkOuts),
              ),
              (
                data.availableUnits,
                'Rooms\nAvailable Now',
                Icons.bed_outlined,
                status.success,
                () => onAction(OwnerDashboardAction.availableRooms),
              ),
              (
                data.overdue.length,
                'Overdue\nStays',
                Icons.schedule,
                colors.error,
                () => onAction(OwnerDashboardAction.overdue),
              ),
              (
                data.activeCampaigns.length,
                'Active Deals',
                Icons.local_offer_outlined,
                colors.primary,
                () => onAction(OwnerDashboardAction.activeCampaigns),
              ),
              (
                data.pending.length,
                'Pending\nRequests',
                Icons.pending_actions,
                status.warning,
                () => onAction(OwnerDashboardAction.bookings),
              ),
            ])
              Card.outlined(
                margin: EdgeInsets.zero,
                color: icon == Icons.schedule
                    ? Color.alphaBlend(
                        tint.withValues(alpha: .06),
                        colors.surface,
                      )
                    : colors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(SafarCorners.control),
                  side: BorderSide(color: colors.outlineVariant),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onTap,
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: tint.withValues(alpha: .12),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Icon(icon, color: tint, size: 21),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                count.toString(),
                                style: type.titleLarge?.copyWith(
                                  color: icon == Icons.schedule
                                      ? tint
                                      : colors.onSurface,
                                  height: 1.1,
                                ),
                              ),
                              Text(label, style: type.bodySmall),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            OutlinedButton.icon(
              onPressed: () => onAction(OwnerDashboardAction.scan),
              icon: const Icon(Icons.qr_code_scanner_rounded),
              label: const Text('Scan Booking QR'),
            ),
            FilledButton.icon(
              onPressed: () => onAction(OwnerDashboardAction.walkIn),
              icon: const Icon(Icons.person_add_alt_1_outlined),
              label: const Text('Register Walk-in'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        if (priorities.isNotEmpty) ...[
          Text('Needs attention', style: type.titleLarge),
          const SizedBox(height: 8),
          Card.outlined(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(SafarCorners.card),
              side: BorderSide(color: colors.outlineVariant),
            ),
            child: Column(
              children: [
                for (final (icon, title, subtitle, tint, action) in priorities)
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: tint.withValues(alpha: .13),
                      foregroundColor: tint,
                      child: Icon(icon, size: 20),
                    ),
                    title: Text(title, style: type.titleMedium),
                    subtitle: Text(subtitle),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => onAction(action),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
        ],
        _panel(context, [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Room inventory', style: type.titleLarge),
                    const SizedBox(height: 6),
                    Text(
                      '${data.availableUnits} of ${data.totalUnits} rooms available',
                      style: type.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    TextButton(
                      onPressed: () => onAction(OwnerDashboardAction.rooms),
                      child: const Text('View rooms'),
                    ),
                  ],
                ),
              ),
              SizedBox.square(
                dimension: 82,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: occupancy),
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : SafarMotion.entrance,
                  curve: SafarMotion.enterCurve,
                  builder: (context, value, child) => Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned.fill(
                        child: CircularProgressIndicator(
                          value: value,
                          strokeWidth: 7,
                          strokeCap: StrokeCap.round,
                          backgroundColor: colors.surfaceContainerHigh,
                          semanticsLabel: 'Occupancy',
                        ),
                      ),
                      child!,
                    ],
                  ),
                  child: ExcludeSemantics(
                    child: Text(
                      '${(occupancy * 100).round()}%',
                      style: type.titleLarge,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 8,
              child: ColoredBox(
                color: colors.surfaceContainerHigh,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (_, count, tint) in inventory)
                      if (count > 0)
                        Expanded(
                          flex: count,
                          child: ColoredBox(color: tint),
                        ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              for (final (label, count, tint) in inventory)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.circle, size: 8, color: tint),
                    const SizedBox(width: 5),
                    Text('$label $count', style: type.labelMedium),
                  ],
                ),
            ],
          ),
        ]),
        const SizedBox(height: 18),
        _panel(context, [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Today’s schedule', style: type.titleLarge),
                    Text(
                      '${data.arrivals.length} arrivals · ${data.departures.length} departures',
                      style: type.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FloatingActionButton.extended(
                heroTag: null,
                extendedPadding: const EdgeInsets.symmetric(horizontal: 12),
                onPressed: () => _openSchedule(context, schedule),
                label: const Text('View all'),
                icon: const Icon(Icons.arrow_forward_rounded, size: 17),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (schedule.isEmpty)
            const Text('No arrivals or departures today.')
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final event in schedule)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: SizedBox(
                        width: 190,
                        child: _ScheduleCard(
                          event: event,
                          onTap: () => onBooking(event.$1),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ]),
        const SizedBox(height: 18),
        _panel(context, [
          Text('Performance this month', style: type.titleLarge),
          const SizedBox(height: 8),
          Text(
            'Rs. ${_amount(data.monthlyRevenue)}',
            style: type.headlineSmall?.copyWith(color: colors.primary),
          ),
          Text(
            'Owner-verified payments · ${data.monthlyBookings} bookings',
            style: type.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => onAction(OwnerDashboardAction.analytics),
              icon: const Icon(Icons.insights_outlined),
              label: const Text('View analytics'),
            ),
          ),
        ], color: colors.surfaceContainerLow),
        const SizedBox(height: 18),
        Card.outlined(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onAction(OwnerDashboardAction.maintenance),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: status.warning.withValues(alpha: .13),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(Icons.build_outlined, color: status.warning),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Maintenance', style: type.titleMedium),
                        const SizedBox(height: 2),
                        Text(
                          data.maintenanceUnits == 0
                              ? 'No rooms currently under maintenance'
                              : '${data.maintenanceUnits} ${data.maintenanceUnits == 1 ? 'room' : 'rooms'} currently under maintenance',
                          style: type.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        _panel(context, [
          Row(
            children: [
              Expanded(child: Text('Active campaigns', style: type.titleLarge)),
              TextButton(
                onPressed: () => onAction(OwnerDashboardAction.activeCampaigns),
                child: const Text('View all'),
              ),
            ],
          ),
          if (data.expiringCampaigns > 0)
            Text(
              '${data.expiringCampaigns} ending soon',
              style: type.labelLarge?.copyWith(color: status.warning),
            ),
          if (data.activeCampaigns.isEmpty)
            const ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('No active campaigns'),
            ),
          if (data.activeCampaigns.isNotEmpty)
            LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                key: const ValueKey('owner-campaign-carousel'),
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final deal in data.activeCampaigns)
                      Padding(
                        padding: const EdgeInsets.only(top: 10, right: 8),
                        child: SizedBox(
                          width: data.activeCampaigns.length == 1
                              ? constraints.maxWidth - 8
                              : (constraints.maxWidth - 28).clamp(0.0, 320.0),
                          child: Material(
                            color: colors.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(
                              SafarCorners.control,
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => onDeal(deal),
                              child: Row(
                                children: [
                                  SafarPhoto(deal.image, width: 72, height: 88),
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.all(10),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            deal.title,
                                            style: type.titleMedium,
                                          ),
                                          Text(
                                            deal.kind == DealDiscount.percent
                                                ? '${deal.value}% off'
                                                : 'PKR ${deal.value} off',
                                            style: type.labelLarge?.copyWith(
                                              color: colors.primary,
                                            ),
                                          ),
                                          Text(
                                            'Ends ${format.formatMediumDate(deal.end)}',
                                            style: type.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: Icon(
                                      Icons.chevron_right,
                                      color: colors.onSurfaceVariant,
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
            ),
        ]),
        const SizedBox(height: 18),
        _panel(context, [
          Row(
            children: [
              Expanded(child: Text('Recent activity', style: type.titleLarge)),
              TextButton(
                onPressed: () => onAction(OwnerDashboardAction.activity),
                child: const Text('View history'),
              ),
            ],
          ),
          if (data.activity.isEmpty)
            const ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('No recent booking activity'),
            ),
          for (final event in data.activity)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: colors.primaryContainer,
                foregroundColor: colors.onPrimaryContainer,
                child: Icon(event.icon, size: 19),
              ),
              title: Text(event.label, style: type.titleMedium),
              subtitle: Text(
                '${event.booking.reference} · ${format.formatMediumDate(event.date)} · ${TimeOfDay.fromDateTime(event.date).format(context)}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => onBooking(event.booking),
            ),
        ]),
      ],
    );
  }

  void _openSchedule(
    BuildContext context,
    List<(DemoBooking, DateTime, bool)> schedule,
  ) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(
            title: const Text('Today’s schedule'),
            actions: [
              IconButton(
                tooltip: 'Reservation calendar',
                icon: const Icon(Icons.calendar_month_outlined),
                onPressed: () => onAction(OwnerDashboardAction.calendar),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(SafarSpacing.page),
            children: [
              Text(
                MaterialLocalizations.of(context).formatFullDate(data.now),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              if (schedule.isEmpty)
                const Text('No arrivals or departures today.'),
              for (final event in schedule)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _ScheduleCard(
                    event: event,
                    onTap: () => onBooking(event.$1),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showStays(
    BuildContext context,
    String title,
    Iterable<DemoBooking> stays,
  ) async {
    final booking = await showModalBottomSheet<DemoBooking>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            if (stays.isEmpty)
              const ListTile(title: Text('Nothing scheduled today')),
            for (final stay in stays)
              ListTile(
                title: Text(stay.details!.traveler),
                subtitle: Text(stay.details!.option),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.pop(context, stay),
              ),
          ],
        ),
      ),
    );
    if (context.mounted && booking != null) onBooking(booking);
  }

  Widget _property(BuildContext context) {
    final profile = data.property.profile;
    return ClipRRect(
      borderRadius: BorderRadius.circular(SafarCorners.feature),
      child: Stack(
        children: [
          Positioned.fill(child: SafarPhoto(profile.cover)),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: .12),
                    safarDarkTeal.withValues(alpha: .98),
                  ],
                ),
              ),
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 250),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    profile.name,
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(color: Colors.white),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 12,
                    runSpacing: 5,
                    children: [
                      _propertyLabel(
                        data.property.isDemoProperty
                            ? Icons.verified_outlined
                            : Icons.pending_outlined,
                        data.property.isDemoProperty
                            ? 'Verified demo property'
                            : 'Verification pending',
                      ),
                      if (data.property.isDemoProperty || data.reviewCount > 0)
                        _propertyLabel(
                          Icons.star_rounded,
                          '${data.rating.toStringAsFixed(1)} (${data.reviewCount} reviews)',
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _propertyLabel(IconData icon, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, color: Colors.white, size: 15),
      const SizedBox(width: 4),
      Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
  );

  Widget _panel(BuildContext context, List<Widget> children, {Color? color}) =>
      Card.outlined(
        color: color,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SafarCorners.card),
          side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      );

  String _amount(int value) => value.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
}

class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({required this.event, required this.onTap});

  final (DemoBooking, DateTime, bool) event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (booking, date, arrival) = event;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tint = arrival ? colors.primary : colors.tertiary;
    final draft = booking.details!;
    return Card.outlined(
      margin: EdgeInsets.zero,
      color: Color.alphaBlend(tint.withValues(alpha: .06), colors.surface),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(SafarCorners.card),
        side: BorderSide(color: tint.withValues(alpha: .24)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 15,
                    backgroundColor: tint.withValues(alpha: .12),
                    child: Icon(
                      arrival ? Icons.login : Icons.logout,
                      size: 16,
                      color: tint,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      arrival ? 'Arrival' : 'Departure',
                      style: theme.textTheme.labelLarge?.copyWith(color: tint),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    size: 18,
                    color: colors.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                draft.traveler,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium,
              ),
              Text(
                draft.option,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                TimeOfDay.fromDateTime(date).format(context),
                style: theme.textTheme.labelLarge?.copyWith(color: tint),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
