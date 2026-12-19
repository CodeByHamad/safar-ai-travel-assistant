import '../traveler/provider_reviews.dart';
import '../bookings/booking_model.dart' show ReservationKind;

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
    required this.onCampaign,
    required this.onFleetFilter,
    required this.onBookingFilter,
    required this.onOverdueBookings,
    required this.onWalkIn,
    required this.onScanQr,
    required this.onActivity,
    required this.onAnalytics,
  });
  final RentalCompanyRepository repository;
  final ValueChanged<int> onNavigate;
  final ValueChanged<RentalVehicle> onVehicle;
  final ValueChanged<RentalBooking> onBooking;
  final VoidCallback onCampaigns;
  final ValueChanged<RentalCampaign> onCampaign;
  final ValueChanged<String> onFleetFilter;
  final ValueChanged<RentalBookingStatus?> onBookingFilter;
  final VoidCallback onOverdueBookings;
  final VoidCallback onWalkIn;
  final VoidCallback onScanQr;
  final VoidCallback onActivity;
  final VoidCallback onAnalytics;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final liveCampaigns = repository.campaigns
        .where((campaign) => campaign.isLiveAt(DateTime.now()))
        .toList();
    final recentActivities = repository.notifications.toList()
      ..sort((a, b) => b.time.compareTo(a.time));
    final todaySchedule = repository.todayOperations.toList()
      ..sort((a, b) {
        final aTime = a.status == RentalBookingStatus.confirmed
            ? a.start
            : a.end;
        final bTime = b.status == RentalBookingStatus.confirmed
            ? b.start
            : b.end;
        return aTime.compareTo(bTime);
      });
    final metrics = <(String, String, IconData, Color, VoidCallback)>[
      (
        '${repository.totalVehicles}',
        'Total fleet',
        Icons.directions_car_outlined,
        c.primary,
        () => onFleetFilter('All'),
      ),
      (
        '${repository.count(RentalVehicleStatus.available)}',
        'Available',
        Icons.key_outlined,
        const Color(0xFF1E7A52),
        () => onFleetFilter('Available'),
      ),
      (
        '${repository.count(RentalVehicleStatus.rented)}',
        'On the road',
        Icons.route_outlined,
        const Color(0xFF4C5E85),
        () => onFleetFilter('Rented'),
      ),
      (
        '${repository.count(RentalVehicleStatus.reserved)}',
        'Reserved',
        Icons.event_available_outlined,
        c.primary,
        () => onFleetFilter('Reserved'),
      ),
      (
        '${repository.count(RentalVehicleStatus.maintenance)}',
        'In service',
        Icons.build_outlined,
        const Color(0xFFB86A12),
        () => onFleetFilter('Maintenance'),
      ),
      (
        '${repository.vehicles.where((v) => v.status != RentalVehicleStatus.maintenance && v.odometer - v.lastServiceOdometer >= 7000).length}',
        'Service due',
        Icons.car_repair_outlined,
        const Color(0xFFB86A12),
        () => onFleetFilter('Service due'),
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
            final items = <(String, String, IconData, Color, VoidCallback)>[
              (
                '${repository.pending.length}',
                'Pending requests',
                Icons.pending_actions,
                const Color(0xFFB86A12),
                () => onBookingFilter(RentalBookingStatus.pending),
              ),
              (
                '${repository.confirmed.length}',
                'Confirmed',
                Icons.event_available_outlined,
                c.primary,
                () => onBookingFilter(RentalBookingStatus.confirmed),
              ),
              (
                '${repository.active.length}',
                'Active rentals',
                Icons.route_outlined,
                const Color(0xFF4C5E85),
                () => onBookingFilter(RentalBookingStatus.active),
              ),
              (
                '${repository.overdue.length}',
                'Overdue returns',
                Icons.alarm_outlined,
                c.error,
                onOverdueBookings,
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
                    GridView.builder(
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisExtent: 82,
                            crossAxisSpacing: 8,
                            mainAxisSpacing: 8,
                          ),
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: items.length,
                      itemBuilder: (context, index) =>
                          _bookingMetricCard(context, items[index]),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: onScanQr,
                      icon: const Icon(Icons.qr_code_scanner_rounded),
                      label: const Text('Scan Booking QR'),
                    ),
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
        _heading(context, 'Fleet inventory', 'View fleet', () => onNavigate(1)),
        const SizedBox(height: 8),
        _fleetInventoryCard(context),
        const SizedBox(height: 18),
        _heading(context, 'Today’s schedule', 'View all', () => onNavigate(3)),
        Card(
          color: c.surfaceContainerLow,
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Pickups and returns', style: t.titleLarge),
                          Text(
                            '${todaySchedule.where((b) => b.status == RentalBookingStatus.confirmed).length} pickups · ${todaySchedule.where((b) => b.status == RentalBookingStatus.active).length} returns today',
                            style: t.bodySmall?.copyWith(
                              color: c.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    FloatingActionButton.extended(
                      heroTag: null,
                      extendedPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                      ),
                      onPressed: () => onNavigate(3),
                      label: const Text('View all'),
                      icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (todaySchedule.isEmpty)
                  const Text('No pickups or returns scheduled today.')
                else
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final booking in todaySchedule)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: SizedBox(
                              width: 220,
                              child: _scheduleCard(context, booking),
                            ),
                          ),
                      ],
                    ),
                  ),
                if (repository.overdue.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _alertCard(
                    context,
                    '${repository.overdue.length} overdue rental${repository.overdue.length == 1 ? '' : 's'}',
                    'Follow up on vehicles that have passed their return time.',
                    Icons.warning_amber_rounded,
                    () => onNavigate(2),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        _performance(context),
        const SizedBox(height: 18),
        _heading(
          context,
          'Fleet availability',
          'Manage fleet',
          () => onNavigate(1),
        ),
        const SizedBox(height: 8),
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
        const SizedBox(height: 18),
        _maintenanceSummary(context),
        const SizedBox(height: 14),
        Card.outlined(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('Active campaigns', style: t.titleLarge),
                    ),
                    TextButton(
                      onPressed: onCampaigns,
                      child: const Text('View all'),
                    ),
                  ],
                ),
                if (liveCampaigns.isEmpty)
                  const ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('No active campaigns'),
                  )
                else
                  SingleChildScrollView(
                    key: const ValueKey('rental-campaign-carousel'),
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final campaign in liveCampaigns)
                          Padding(
                            padding: const EdgeInsets.only(top: 10, right: 8),
                            child: SizedBox(
                              width: liveCampaigns.length == 1
                                  ? 300
                                  : (MediaQuery.sizeOf(context).width - 76)
                                        .clamp(230.0, 320.0),
                              child: Material(
                                color: c.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(
                                  SafarCorners.control,
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: () => onCampaign(campaign),
                                  child: Row(
                                    children: [
                                      SafarPhoto(
                                        campaign.image,
                                        width: 72,
                                        height: 88,
                                      ),
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.all(10),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                campaign.title,
                                                style: t.titleMedium,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              Text(
                                                '${campaign.discount}% off',
                                                style: t.labelLarge?.copyWith(
                                                  color: c.primary,
                                                ),
                                              ),
                                              Text(
                                                'Ends ${_date(campaign.end)}',
                                                style: t.bodySmall,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          right: 8,
                                        ),
                                        child: Icon(
                                          Icons.chevron_right,
                                          color: c.onSurfaceVariant,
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
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        Card.outlined(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('Recent activities', style: t.titleLarge),
                    ),
                    TextButton(
                      onPressed: onActivity,
                      child: const Text('View history'),
                    ),
                  ],
                ),
                if (recentActivities.isEmpty)
                  const ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('No recent rental activity'),
                  ),
                for (final activity in recentActivities.take(5))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: c.primaryContainer,
                      foregroundColor: c.onPrimaryContainer,
                      child: Icon(activity.icon, size: 19),
                    ),
                    title: Text(activity.title, style: t.titleMedium),
                    subtitle: Text(
                      '${activity.body} · ${_dateTime(context, activity.time)}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: onActivity,
                  ),
              ],
            ),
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
                        ProviderRating(
                          ownerUid: repository.ownerUid,
                          kind: ReservationKind.car,
                          color: Colors.amber,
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

  Widget _fleetInventoryCard(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final type = Theme.of(context).textTheme;
    final total = repository.totalVehicles;
    final available = repository.count(RentalVehicleStatus.available);
    final statuses = <(String, int, Color)>[
      ('Available', available, const Color(0xFF1E7A52)),
      (
        'Reserved',
        repository.count(RentalVehicleStatus.reserved),
        colors.primary,
      ),
      (
        'Rented',
        repository.count(RentalVehicleStatus.rented),
        const Color(0xFF4C5E85),
      ),
      (
        'Maintenance',
        repository.count(RentalVehicleStatus.maintenance),
        const Color(0xFFB86A12),
      ),
    ];
    return Card.outlined(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Fleet inventory', style: type.titleLarge),
                      const SizedBox(height: 6),
                      Text(
                        '$available of $total vehicles available',
                        style: type.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      TextButton(
                        onPressed: () => onNavigate(1),
                        child: const Text('View fleet'),
                      ),
                    ],
                  ),
                ),
                SizedBox.square(
                  dimension: 82,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned.fill(
                        child: CircularProgressIndicator(
                          value: repository.utilization.clamp(0.0, 1.0),
                          strokeWidth: 7,
                          strokeCap: StrokeCap.round,
                          backgroundColor: colors.surfaceContainerHigh,
                          semanticsLabel: 'Fleet utilization',
                        ),
                      ),
                      ExcludeSemantics(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${(repository.utilization * 100).round()}%',
                              style: type.titleLarge,
                            ),
                            Text('in use', style: type.labelSmall),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 8,
                child: ColoredBox(
                  color: colors.surfaceContainerHigh,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (_, count, color) in statuses)
                        if (count > 0 && total > 0)
                          Expanded(
                            flex: count,
                            child: ColoredBox(color: color),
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
                for (final (label, count, color) in statuses)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.circle, size: 8, color: color),
                      const SizedBox(width: 5),
                      Text('$label $count', style: type.labelMedium),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _scheduleCard(BuildContext context, RentalBooking booking) {
    final vehicle = repository.vehicle(booking.vehicleId);
    final isPickup = booking.status == RentalBookingStatus.confirmed;
    final time = isPickup ? booking.start : booking.end;
    final place = isPickup ? booking.pickup : booking.dropoff;
    final colors = Theme.of(context).colorScheme;
    final type = Theme.of(context).textTheme;
    final accent = isPickup ? colors.primary : const Color(0xFF4C5E85);
    return Card.outlined(
      margin: EdgeInsets.zero,
      color: colors.surfaceContainerLow,
      child: InkWell(
        onTap: () => onBooking(booking),
        borderRadius: BorderRadius.circular(SafarCorners.control),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    isPickup
                        ? Icons.key_outlined
                        : Icons.assignment_return_outlined,
                    color: accent,
                    size: 19,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      isPickup ? 'Vehicle pickup' : 'Vehicle return',
                      style: type.labelLarge?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    TimeOfDay.fromDateTime(time).format(context),
                    style: type.labelLarge,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                booking.customer,
                style: type.titleMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                vehicle.name,
                style: type.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const Divider(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.location_on_outlined, size: 16),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      place,
                      style: type.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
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

  Widget _maintenanceSummary(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final type = Theme.of(context).textTheme;
    final maintenanceCount = repository.count(RentalVehicleStatus.maintenance);
    final serviceDue = repository.vehicles
        .where(
          (vehicle) =>
              vehicle.status != RentalVehicleStatus.maintenance &&
              vehicle.odometer - vehicle.lastServiceOdometer >= 7000,
        )
        .length;
    final detail = maintenanceCount == 0 && serviceDue == 0
        ? 'No vehicles currently need service'
        : '${maintenanceCount} under maintenance · $serviceDue service due';
    return Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onNavigate(3),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFB86A12).withValues(alpha: .13),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.build_outlined,
                  color: Color(0xFFB86A12),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Maintenance', style: type.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      detail,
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
    (String, String, IconData, Color, VoidCallback) item,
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
      onTap: item.$5,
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

  Widget _performance(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final type = Theme.of(context).textTheme;
    return Card(
      color: colors.surfaceContainerLow,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(Icons.insights_outlined, color: colors.primary),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Performance this month', style: type.titleLarge),
                      Text(
                        '${repository.monthlyBookings} rental bookings',
                        style: type.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'Rs. ${_money(repository.monthlyRevenue)}',
              style: type.headlineSmall?.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              'Monthly rental revenue',
              style: type.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: onAnalytics,
              icon: const Icon(Icons.arrow_forward_rounded),
              label: const Text('View analytics'),
            ),
          ],
        ),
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
  String _dateTime(BuildContext context, DateTime d) =>
      '${_date(d)} · ${TimeOfDay.fromDateTime(d).format(context)}';
  String _money(int n) => n.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
}
