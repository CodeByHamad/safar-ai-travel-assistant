import 'package:flutter/material.dart';

import '../../core/theme/safar_tokens.dart';
import '../../core/widgets/safar_photo.dart';
import 'rental_company_models.dart';
import 'rental_company_repository.dart';

class RentalCompanyDashboard extends StatelessWidget {
  const RentalCompanyDashboard({
    super.key,
    required this.repository,
    required this.onNavigate,
    required this.onVehicle,
    required this.onBooking,
    required this.onCampaigns,
    required this.onWalkIn,
  });
  final RentalCompanyRepository repository;
  final ValueChanged<int> onNavigate;
  final ValueChanged<RentalVehicle> onVehicle;
  final ValueChanged<RentalBooking> onBooking;
  final VoidCallback onCampaigns;
  final VoidCallback onWalkIn;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final liveCampaigns = repository.campaigns
        .where((campaign) => campaign.isLiveAt(DateTime.now()))
        .toList();
    final metrics = <(String, String, IconData, Color, VoidCallback)>[
      (
        '${repository.totalVehicles}',
        'Total fleet',
        Icons.directions_car_outlined,
        c.primary,
        () => onNavigate(1),
      ),
      (
        '${repository.count(RentalVehicleStatus.available)}',
        'Available',
        Icons.key_outlined,
        const Color(0xFF1E7A52),
        () => onNavigate(1),
      ),
      (
        '${repository.count(RentalVehicleStatus.rented)}',
        'On the road',
        Icons.route_outlined,
        const Color(0xFF4C5E85),
        () => onNavigate(1),
      ),
      (
        '${repository.count(RentalVehicleStatus.reserved)}',
        'Reserved',
        Icons.event_available_outlined,
        c.primary,
        () => onNavigate(2),
      ),
      (
        '${repository.count(RentalVehicleStatus.maintenance)}',
        'In service',
        Icons.build_outlined,
        const Color(0xFFB86A12),
        () => onNavigate(3),
      ),
      (
        '${repository.vehicles.where((v) => v.status != RentalVehicleStatus.maintenance && v.odometer - v.lastServiceOdometer >= 7000).length}',
        'Service due',
        Icons.car_repair_outlined,
        const Color(0xFFB86A12),
        () => onNavigate(3),
      ),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        Text(
          'Good morning, ${repository.company.ownerName.trim().split(' ').firstOrNull ?? 'Owner'}',
          style: t.headlineSmall,
        ),
        Text(
          repository.companyName,
          style: t.bodyMedium?.copyWith(color: c.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        _companyBanner(context),
        const SizedBox(height: 22),
        _heading(context, 'Fleet overview', 'View fleet', () => onNavigate(1)),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, box) {
            return Card.outlined(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Your vehicles, at a glance',
                            style: t.titleMedium,
                          ),
                        ),
                        Icon(
                          Icons.directions_car_filled_outlined,
                          color: c.primary,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    LayoutBuilder(
                      builder: (context, inner) {
                        const columns = 2;
                        final width =
                            (inner.maxWidth - 8 * (columns - 1)) / columns;
                        return Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (var i = 0; i < metrics.length; i++)
                              SizedBox(
                                width: width,
                                child: _metricCard(context, metrics[i]),
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 22),
        _heading(
          context,
          'Booking overview',
          'View bookings',
          () => onNavigate(2),
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, _) {
            final items = <(String, String, IconData, Color)>[
              (
                '${repository.pending.length}',
                'Pending requests',
                Icons.pending_actions,
                const Color(0xFFB86A12),
              ),
              (
                '${repository.confirmed.length}',
                'Confirmed',
                Icons.event_available_outlined,
                c.primary,
              ),
              (
                '${repository.active.length}',
                'Active rentals',
                Icons.route_outlined,
                const Color(0xFF4C5E85),
              ),
              (
                '${repository.overdue.length}',
                'Overdue returns',
                Icons.alarm_outlined,
                c.error,
              ),
            ];
            return Card(
              color: c.surfaceContainerLow,
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Reservations and handovers',
                            style: t.titleMedium,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      childAspectRatio: 2.1,
                      children: [
                        for (final item in items)
                          _bookingMetricCard(context, item),
                      ],
                    ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: onWalkIn,
                      icon: const Icon(Icons.person_add_alt_1_outlined),
                      label: const Text('Register walk-in rental'),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 20),
        _heading(
          context,
          'Bookings that need attention',
          'All bookings',
          () => onNavigate(2),
        ),
        const SizedBox(height: 8),
        if (repository.pending.isEmpty)
          _emptyCard(
            context,
            Icons.task_alt,
            'You’re all caught up',
            'New booking requests will appear here.',
          )
        else
          for (final b in repository.pending.take(2))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _bookingRequest(context, b),
            ),
        const SizedBox(height: 14),
        _heading(
          context,
          'Fleet availability',
          'Manage fleet',
          () => onNavigate(1),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: wide ? 236 : 222,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: repository.vehicles.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, i) => SizedBox(
              width: wide ? 300 : 270,
              child: _vehicleCard(context, repository.vehicles[i]),
            ),
          ),
        ),
        const SizedBox(height: 20),
        _heading(
          context,
          'Today’s operations',
          'View operations',
          () => onNavigate(3),
        ),
        const SizedBox(height: 8),
        if (repository.todayOperations.isEmpty)
          _emptyCard(
            context,
            Icons.event_available_outlined,
            'No scheduled handovers today',
            'Upcoming pickups and returns will show here.',
          )
        else
          for (final b in repository.todayOperations) _operationRow(context, b),
        if (repository.todayOperations.isEmpty &&
            (repository.upcoming.isNotEmpty ||
                repository.active.isNotEmpty)) ...[
          const SizedBox(height: 8),
          for (final b in [
            ...repository.upcoming,
            ...repository.active,
          ].take(3))
            _operationRow(context, b),
        ],
        if (repository.overdue.isNotEmpty) ...[
          const SizedBox(height: 8),
          _alertCard(
            context,
            '${repository.overdue.length} overdue rental${repository.overdue.length == 1 ? '' : 's'}',
            'Follow up on vehicles that have passed their return time.',
            Icons.warning_amber_rounded,
            () => onNavigate(2),
          ),
        ],
        const SizedBox(height: 20),
        _performance(context),
        const SizedBox(height: 20),
        _heading(
          context,
          'Maintenance alerts',
          'Open operations',
          () => onNavigate(3),
        ),
        const SizedBox(height: 8),
        for (final m
            in repository.maintenance
                .where((x) => x.status != 'Completed')
                .take(2))
          _maintenanceRow(context, m),
        const SizedBox(height: 20),
        _heading(context, 'Active campaigns', 'View all', onCampaigns),
        const SizedBox(height: 8),
        if (liveCampaigns.isEmpty)
          _emptyCard(
            context,
            Icons.local_offer_outlined,
            'No live campaigns today',
            'Scheduled and draft offers remain in Campaigns.',
          )
        else
          SizedBox(
            height: 120,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: liveCampaigns.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, i) {
                final campaign = liveCampaigns[i];
                return SizedBox(
                  width: wide ? 330 : 290,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(SafarCorners.card),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        SafarPhoto(campaign.image),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                              colors: [Color(0xE60B3F46), Color(0x160B3F46)],
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text(
                                '${campaign.discount}% OFF',
                                style: t.labelLarge?.copyWith(
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                campaign.title,
                                style: t.titleMedium?.copyWith(
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _companyBanner(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(SafarCorners.feature),
      child: SizedBox(
        height: 218,
        child: Stack(
          fit: StackFit.expand,
          children: [
            SafarPhoto(repository.company.coverImage),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x05101C1F), Color(0xCC0B3F46)],
                  stops: [.35, 1],
                ),
              ),
            ),
            Positioned(
              top: 14,
              left: 14,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .94),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      repository.company.verified
                          ? Icons.verified
                          : Icons.hourglass_top_rounded,
                      color: repository.company.verified
                          ? const Color(0xFF1E7A52)
                          : const Color(0xFFB86A12),
                      size: 16,
                    ),
                    SizedBox(width: 5),
                    Text(
                      repository.company.verified
                          ? 'Verified partner'
                          : 'Verification pending',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 14,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          repository.companyName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: t.titleLarge?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          repository.location,
                          style: t.bodySmall?.copyWith(
                            color: Colors.white.withValues(alpha: .9),
                          ),
                        ),
                        const SizedBox(height: 7),
                        Row(
                          children: [
                            const Icon(
                              Icons.star,
                              color: Color(0xFFFFC247),
                              size: 18,
                            ),
                            const SizedBox(width: 4),
                            const Text(
                              '4.8',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(width: 5),
                            const Flexible(
                              child: Text(
                                '(186 reviews)',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton.filledTonal(
                    onPressed: () => onNavigate(4),
                    icon: const Icon(Icons.arrow_forward_rounded),
                    tooltip: 'Company profile',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heading(
    BuildContext context,
    String title,
    String action,
    VoidCallback onTap,
  ) => Row(
    children: [
      Expanded(
        child: Text(title, style: Theme.of(context).textTheme.titleLarge),
      ),
      TextButton(onPressed: onTap, child: Text(action)),
    ],
  );

  Widget _metricCard(
    BuildContext context,
    (String, String, IconData, Color, VoidCallback) metric,
  ) => Card.outlined(
    margin: EdgeInsets.zero,
    color: Color.alphaBlend(
      metric.$4.withValues(alpha: .045),
      Theme.of(context).colorScheme.surface,
    ),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(SafarCorners.control),
      side: BorderSide(color: metric.$4.withValues(alpha: .24)),
    ),
    child: InkWell(
      onTap: metric.$5,
      borderRadius: BorderRadius.circular(SafarCorners.control),
      child: Padding(
        padding: const EdgeInsets.all(9),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: metric.$4.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(metric.$3, color: metric.$4, size: 21),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    metric.$1,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text(
                    metric.$2,
                    style: Theme.of(context).textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: metric.$4.withValues(alpha: .8),
              size: 17,
            ),
          ],
        ),
      ),
    ),
  );

  Widget _bookingMetricCard(
    BuildContext context,
    (String, String, IconData, Color) item,
  ) => Card.outlined(
    margin: EdgeInsets.zero,
    color: Color.alphaBlend(
      item.$4.withValues(alpha: .035),
      Theme.of(context).colorScheme.surface,
    ),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(SafarCorners.control),
      side: BorderSide(color: item.$4.withValues(alpha: .22)),
    ),
    child: InkWell(
      onTap: () => onNavigate(2),
      borderRadius: BorderRadius.circular(SafarCorners.control),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: item.$4.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(item.$3, color: item.$4, size: 19),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.$1, style: Theme.of(context).textTheme.titleLarge),
                  Text(
                    item.$2,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: item.$4.withValues(alpha: .8),
              size: 17,
            ),
          ],
        ),
      ),
    ),
  );

  Widget _bookingRequest(BuildContext context, RentalBooking b) {
    final v = repository.vehicle(b.vehicleId);
    final t = Theme.of(context).textTheme;
    final c = Theme.of(context).colorScheme;
    return Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onBooking(b),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: c.primaryContainer,
                    child: Icon(Icons.person_outline, color: c.primary),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(b.customer, style: t.titleMedium),
                        Text(
                          '${v.name} · ${b.days} days',
                          style: t.bodySmall?.copyWith(
                            color: c.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _statusPill(context, 'New request', const Color(0xFFB86A12)),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(Icons.calendar_month_outlined, size: 16),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${_date(b.start)} – ${_date(b.end)}',
                      style: t.bodySmall,
                    ),
                  ),
                  Text(
                    'Rs ${_money(v.dailyRate * b.days)}',
                    style: t.titleMedium,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _confirmAction(
                        context,
                        'Reject booking?',
                        () => repository.reject(b.id),
                      ),
                      child: const Text('Reject'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        final ok = repository.accept(b.id);
                        if (!ok)
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'This vehicle has an overlapping reservation.',
                              ),
                            ),
                          );
                      },
                      child: const Text('Accept'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmAction(
    BuildContext context,
    String title,
    VoidCallback action,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: const Text('The customer request will be marked rejected.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep request'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    if (ok == true) action();
  }

  Widget _vehicleCard(BuildContext context, RentalVehicle v) => Card.outlined(
    margin: EdgeInsets.zero,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => onVehicle(v),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                SafarPhoto(v.image),
                Positioned(
                  left: 8,
                  top: 8,
                  child: _statusPill(
                    context,
                    v.status.label,
                    v.status.color(Theme.of(context).colorScheme),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(11, 8, 11, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  v.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  '${v.year} · ${v.registration} · ${v.seats} seats',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Icon(
                            Icons.settings_outlined,
                            size: 14,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                          const SizedBox(width: 3),
                          Flexible(
                            child: Text(
                              v.transmission,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Rs ${_money(v.dailyRate)} /day',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _operationRow(BuildContext context, RentalBooking b) {
    final v = repository.vehicle(b.vehicleId);
    final isPickup = b.status == RentalBookingStatus.confirmed;
    return Card.outlined(
      margin: const EdgeInsets.only(bottom: 7),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Theme.of(context).colorScheme.primaryContainer,
          child: Icon(
            isPickup ? Icons.key_outlined : Icons.assignment_return_outlined,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        title: Text(
          isPickup ? 'Pickup · ${b.customer}' : 'Return · ${b.customer}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text('${v.name} · ${isPickup ? b.pickup : b.dropoff}'),
        trailing: Text(
          isPickup ? '10:00' : '16:00',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        onTap: () => onBooking(b),
      ),
    );
  }

  Widget _performance(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final type = Theme.of(context).textTheme;
    return Card(
      color: colors.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Performance this month', style: type.titleLarge),
            const SizedBox(height: 8),
            Text(
              'Rs. ${_money(repository.monthlyRevenue)}',
              style: type.headlineSmall?.copyWith(color: colors.primary),
            ),
            Text(
              'Demo revenue · ${repository.monthlyBookings} bookings',
              style: type.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => onNavigate(4),
                icon: const Icon(Icons.insights_outlined),
                label: const Text('View analytics'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _maintenanceRow(BuildContext context, MaintenanceRecord m) {
    final v = repository.vehicle(m.vehicleId);
    return Card.outlined(
      margin: const EdgeInsets.only(bottom: 7),
      child: ListTile(
        leading: const Icon(
          Icons.build_circle_outlined,
          color: Color(0xFFB86A12),
        ),
        title: Text('${v.name} · ${m.title}'),
        subtitle: Text(
          '${m.status} · ${_date(m.date)} · Rs ${_money(m.estimatedCost)}',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => onNavigate(3),
      ),
    );
  }

  Widget _alertCard(
    BuildContext context,
    String title,
    String subtitle,
    IconData icon,
    VoidCallback action,
  ) => Card(
    color: Theme.of(context).colorScheme.errorContainer.withValues(alpha: .35),
    child: ListTile(
      leading: Icon(icon, color: Theme.of(context).colorScheme.error),
      title: Text(title, style: Theme.of(context).textTheme.titleMedium),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: action,
    ),
  );
  Widget _emptyCard(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
  ) => Card.outlined(
    child: ListTile(
      leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
      title: Text(title),
      subtitle: Text(subtitle),
    ),
  );
  Widget _statusPill(BuildContext context, String text, Color color) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface.withValues(alpha: .94),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          text,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: color, fontWeight: FontWeight.w800),
        ),
      );
  String _date(DateTime d) => '${d.day}/${d.month}';
  String _money(int n) => n.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
}
