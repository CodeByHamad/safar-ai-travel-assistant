import '../traveler/provider_reviews.dart';
import '../bookings/booking_model.dart' show ReservationKind;

import 'package:flutter/material.dart';

import '../../core/theme/safar_tokens.dart';
import '../../core/widgets/safar_photo.dart';
import 'travel_agency_models.dart';
import 'travel_agency_repository.dart';

String _money(int amount) => amount.toString().replaceAllMapped(
  RegExp(r'\B(?=(\d{3})+(?!\d))'),
  (_) => ',',
);

String _date(DateTime value) =>
    '${value.day} ${const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][value.month - 1]}';

class AgencyDashboard extends StatelessWidget {
  const AgencyDashboard({
    super.key,
    required this.repository,
    required this.onNavigate,
    required this.onBookings,
    required this.onPackages,
    required this.onPackageDetails,
    required this.onDeparture,
    required this.onWalkIn,
    required this.onActivity,
    required this.onPackageFilter,
    required this.onUpcomingPackages,
    required this.onOperations,
    required this.onBookingFilter,
    required this.onAnalytics,
  });

  final TravelAgencyRepository repository;
  final ValueChanged<int> onNavigate;
  final VoidCallback onBookings;
  final VoidCallback onPackages;
  final ValueChanged<AgencyPackage> onPackageDetails;
  final ValueChanged<AgencyPackage> onDeparture;
  final VoidCallback onWalkIn;
  final VoidCallback onActivity;
  final ValueChanged<AgencyPackageStatus?> onPackageFilter;
  final VoidCallback onUpcomingPackages;
  final VoidCallback onOperations;
  final ValueChanged<AgencyBookingStatus?> onBookingFilter;
  final VoidCallback onAnalytics;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: repository,
    builder: (context, _) {
      final colors = Theme.of(context).colorScheme;
      final type = Theme.of(context).textTheme;
      final profile = repository.profile;
      final published =
          repository.packages
              .where(
                (package) => package.status == AgencyPackageStatus.published,
              )
              .toList()
            ..sort((a, b) => a.start.compareTo(b.start));
      final upcoming = published
          .where(
            (package) =>
                !DateUtils.dateOnly(package.end)
                    .isBefore(DateUtils.dateOnly(DateTime.now())),
          )
          .toList();
      final drafts = repository.packages
          .where((package) => package.status == AgencyPackageStatus.draft)
          .length;
      final confirmedTravelers = published.fold<int>(
        0,
        (sum, p) => sum + repository.seatsReserved(p.id),
      );
      final totalCapacity = published.fold<int>(
        0,
        (sum, package) => sum + package.capacity,
      );
      final remainingSeats = (totalCapacity - confirmedTravelers).clamp(
        0,
        totalCapacity,
      );
      final activities = repository.notifications.toList()
        ..sort((a, b) => b.time.compareTo(a.time));
      final packageStats = <_AgencyStat>[
        _AgencyStat(
          '${repository.packages.length}',
          'Total packages',
          Icons.luggage_outlined,
          colors.primary,
          () => onPackageFilter(null),
        ),
        _AgencyStat(
          '${published.length}',
          'Published',
          Icons.public_outlined,
          const Color(0xFF1E7A52),
          () => onPackageFilter(AgencyPackageStatus.published),
        ),
        _AgencyStat(
          '${repository.upcomingDepartures}',
          'Upcoming tours',
          Icons.route_outlined,
          const Color(0xFF4C5E85),
          onUpcomingPackages,
        ),
        _AgencyStat(
          '$drafts',
          'Drafts',
          Icons.edit_note_rounded,
          const Color(0xFFB86A12),
          () => onPackageFilter(AgencyPackageStatus.draft),
        ),
      ];
      final bookingStats = <_AgencyStat>[
        _AgencyStat(
          '${repository.pendingCount}',
          'Pending requests',
          Icons.pending_actions_outlined,
          const Color(0xFFB86A12),
          () => onBookingFilter(AgencyBookingStatus.pending),
        ),
        _AgencyStat(
          '${repository.confirmedCount}',
          'Confirmed trips',
          Icons.event_available_outlined,
          colors.primary,
          () => onBookingFilter(AgencyBookingStatus.confirmed),
        ),
        _AgencyStat(
          '${repository.completedCount}',
          'Completed trips',
          Icons.task_alt_outlined,
          const Color(0xFF1E7A52),
          () => onBookingFilter(AgencyBookingStatus.completed),
        ),
        _AgencyStat(
          '${repository.bookings.where((b) => b.status == AgencyBookingStatus.cancelled).length}',
          'Cancelled',
          Icons.event_busy_outlined,
          colors.error,
          () => onBookingFilter(AgencyBookingStatus.cancelled),
        ),
      ];

      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Text(
            'Good morning, ${profile.ownerName.trim().split(' ').firstOrNull ?? 'Owner'}',
            style: type.headlineSmall,
          ),
          Text(
            profile.name,
            style: type.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          _AgencyBusinessBanner(
            repository: repository,
            onProfile: () => onNavigate(4),
          ),
          const SizedBox(height: 22),
          _section(context, 'Package overview', 'View packages', onPackages),
          const SizedBox(height: 10),
          _overviewPanel(
            context,
            'Your journeys, at a glance',
            Icons.explore_outlined,
            packageStats,
          ),
          const SizedBox(height: 22),
          _section(context, 'Booking overview', 'View bookings', onBookings),
          if (repository.lastError != null)
            const ListTile(
              leading: Icon(Icons.info_outline),
              title: Text(
                'Some agency records could not be refreshed. Check your connection and sign in again.',
              ),
            ),
          const SizedBox(height: 8),
          Card(
            color: colors.surfaceContainerLow,
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Traveler reservations and trip status',
                    style: type.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                    mainAxisExtent: 88,
                    children: [
                      for (final stat in bookingStats)
                        _BookingStatCard(stat: stat),
                    ],
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: onOperations,
                    icon: const Icon(Icons.route_outlined),
                    label: const Text('Open trip operations'),
                  ),
                  FilledButton.icon(
                    onPressed: onWalkIn,
                    icon: const Icon(Icons.person_add_alt_1_outlined),
                    label: const Text('Register walk-in booking'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          _section(context, 'Package inventory', 'Manage packages', onPackages),
          const SizedBox(height: 8),
          _AgencyInventoryCard(
            published: published.length,
            drafts: drafts,
            confirmedTravelers: confirmedTravelers,
            totalCapacity: totalCapacity,
            onTap: onPackages,
          ),
          const SizedBox(height: 18),
          _section(context, 'Upcoming schedule', 'View all', onOperations),
          const SizedBox(height: 8),
          Card(
            color: colors.surfaceContainerLow,
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Departures & guest lists',
                              style: type.titleLarge,
                            ),
                            Text(
                              '${upcoming.length} upcoming published trips',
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
                        extendedPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                        ),
                        onPressed: onOperations,
                        label: const Text('View all'),
                        icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (upcoming.isEmpty)
                    const Text(
                      'No upcoming trips. Publish a package to schedule a departure.',
                    )
                  else
                    SizedBox(
                      height: 174,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: upcoming.length > 5 ? 5 : upcoming.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final package = upcoming[index];
                          final confirmedTravelers = repository.seatsReserved(
                            package.id,
                          );
                          return SizedBox(
                            width: 230,
                            child: _AgencyScheduleCard(
                              package: package,
                              confirmedTravelers: confirmedTravelers,
                              onTap: () => onDeparture(package),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          _AgencyPerformanceCard(repository: repository, onTap: onAnalytics),
          const SizedBox(height: 18),
          _section(
            context,
            'Package availability',
            'Manage packages',
            onPackages,
          ),
          const SizedBox(height: 8),
          if (upcoming.isEmpty)
            _emptyCard(
              context,
              Icons.map_outlined,
              'No published journeys',
              'Publish a package so travelers can discover it.',
            )
          else
            SizedBox(
              height: 218,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: upcoming.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, index) => _JourneyCard(
                  package: upcoming[index],
                  onTap: () => onPackageDetails(upcoming[index]),
                ),
              ),
            ),
          const SizedBox(height: 18),
          _AgencyTripOperationsCard(
            confirmedTravelers: confirmedTravelers,
            remainingSeats: remainingSeats,
            totalCapacity: totalCapacity,
            departureCount: upcoming.length,
            onTap: onOperations,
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
                        child: Text(
                          'Recent activities',
                          style: type.titleLarge,
                        ),
                      ),
                      TextButton(
                        onPressed: onActivity,
                        child: const Text('View history'),
                      ),
                    ],
                  ),
                  if (activities.isEmpty)
                    const ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('No recent agency activity'),
                    ),
                  for (final activity in activities.take(5))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: colors.primaryContainer,
                        foregroundColor: colors.onPrimaryContainer,
                        child: Icon(activity.icon, size: 19),
                      ),
                      title: Text(activity.title, style: type.titleMedium),
                      subtitle: Text(
                        '${activity.message} · ${_date(activity.time)}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: onActivity,
                    ),
                ],
              ),
            ),
          ),
        ],
      );
    },
  );

  Widget _overviewPanel(
    BuildContext context,
    String title,
    IconData icon,
    List<_AgencyStat> stats,
  ) {
    final colors = Theme.of(context).colorScheme;
    final type = Theme.of(context).textTheme;
    return Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: type.titleMedium)),
                Icon(icon, color: colors.primary),
              ],
            ),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              mainAxisExtent: 88,
              children: [
                for (final stat in stats) _OverviewStatCard(stat: stat),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(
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
}

class _AgencyInventoryCard extends StatelessWidget {
  const _AgencyInventoryCard({
    required this.published,
    required this.drafts,
    required this.confirmedTravelers,
    required this.totalCapacity,
    required this.onTap,
  });
  final int published, drafts, confirmedTravelers, totalCapacity;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final fill = totalCapacity == 0
        ? 0.0
        : (confirmedTravelers / totalCapacity).clamp(0.0, 1.0);
    final available = (totalCapacity - confirmedTravelers).clamp(
      0,
      totalCapacity,
    );
    return Card.outlined(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(SafarCorners.control),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Published journeys', style: text.titleLarge),
                        const SizedBox(height: 4),
                        Text(
                          '$published live packages · $drafts drafts',
                          style: text.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        TextButton(
                          onPressed: onTap,
                          child: const Text('View packages'),
                        ),
                      ],
                    ),
                  ),
                  SizedBox.square(
                    dimension: 78,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned.fill(
                          child: CircularProgressIndicator(
                            value: fill,
                            strokeWidth: 7,
                            strokeCap: StrokeCap.round,
                            backgroundColor: colors.surfaceContainerHigh,
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${(fill * 100).round()}%',
                              style: text.titleLarge,
                            ),
                            Text('filled', style: text.labelSmall),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: fill,
                  minHeight: 8,
                  backgroundColor: colors.surfaceContainerHigh,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(Icons.circle, size: 8, color: colors.primary),
                  const SizedBox(width: 5),
                  Text('Reserved $confirmedTravelers', style: text.labelMedium),
                  const SizedBox(width: 14),
                  const Icon(Icons.circle, size: 8, color: Color(0xFF1E7A52)),
                  const SizedBox(width: 5),
                  Text('Open seats $available', style: text.labelMedium),
                  const Spacer(),
                  Text('of $totalCapacity', style: text.labelMedium),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AgencyScheduleCard extends StatelessWidget {
  const _AgencyScheduleCard({
    required this.package,
    required this.confirmedTravelers,
    required this.onTap,
  });
  final AgencyPackage package;
  final int confirmedTravelers;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final progress = package.capacity == 0
        ? 0.0
        : (confirmedTravelers / package.capacity).clamp(0.0, 1.0);
    return Card.outlined(
      margin: EdgeInsets.zero,
      color: colors.surfaceContainerLow,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(SafarCorners.control),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.luggage_outlined, color: colors.primary, size: 19),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _date(package.start),
                      style: text.labelLarge?.copyWith(color: colors.primary),
                    ),
                  ),
                  Text('${package.durationDays} days', style: text.labelSmall),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                package.title,
                style: text.titleMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                package.destination,
                style: text.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const Spacer(),
              Row(
                children: [
                  Expanded(
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$confirmedTravelers/${package.capacity}',
                    style: text.labelMedium,
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                'confirmed travelers',
                style: text.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AgencyPerformanceCard extends StatelessWidget {
  const _AgencyPerformanceCard({required this.repository, required this.onTap});
  final TravelAgencyRepository repository;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Card(
      color: colors.surfaceContainerLow,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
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
                        Text('Performance', style: text.titleLarge),
                        Text(
                          '${repository.monthlyBookings} booking requests this month',
                          style: text.bodySmall?.copyWith(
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
                style: text.headlineSmall?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                'Verified trip revenue',
                style: text.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: onTap,
                icon: const Icon(Icons.arrow_forward_rounded),
                label: const Text('View business analytics'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AgencyTripOperationsCard extends StatelessWidget {
  const _AgencyTripOperationsCard({
    required this.confirmedTravelers,
    required this.remainingSeats,
    required this.totalCapacity,
    required this.departureCount,
    required this.onTap,
  });
  final int confirmedTravelers, remainingSeats, totalCapacity, departureCount;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFF4C5E85).withValues(alpha: .13),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.route_outlined,
                  color: Color(0xFF4C5E85),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Trip operations', style: text.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      '$departureCount upcoming trips · $confirmedTravelers confirmed travelers · $remainingSeats of $totalCapacity seats open',
                      style: text.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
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
}

class _AgencyBusinessBanner extends StatelessWidget {
  const _AgencyBusinessBanner({
    required this.repository,
    required this.onProfile,
  });
  final TravelAgencyRepository repository;
  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) {
    final profile = repository.profile;
    final type = Theme.of(context).textTheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(SafarCorners.feature),
      child: SizedBox(
        height: 218,
        child: Stack(
          fit: StackFit.expand,
          children: [
            SafarPhoto(profile.coverImage),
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
                      profile.verified
                          ? Icons.verified
                          : Icons.hourglass_top_rounded,
                      color: profile.verified
                          ? const Color(0xFF1E7A52)
                          : const Color(0xFFB86A12),
                      size: 16,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      profile.verified
                          ? 'Verified partner'
                          : 'Verification pending',
                      style: const TextStyle(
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
              right: 12,
              bottom: 14,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profile.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: type.titleLarge?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          profile.operatingAreas.join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: type.bodySmall?.copyWith(
                            color: Colors.white.withValues(alpha: .9),
                          ),
                        ),
                        const SizedBox(height: 7),
                        ProviderRating(
                          ownerUid: repository.ownerUid,
                          kind: ReservationKind.tour,
                          color: Colors.amber,
                        ),
                      ],
                    ),
                  ),
                  IconButton.filledTonal(
                    onPressed: onProfile,
                    icon: const Icon(Icons.arrow_forward_rounded),
                    tooltip: 'Agency profile',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AgencyStat {
  const _AgencyStat(this.value, this.label, this.icon, this.color, this.onTap);
  final String value;
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
}

class _OverviewStatCard extends StatelessWidget {
  const _OverviewStatCard({required this.stat});
  final _AgencyStat stat;
  @override
  Widget build(BuildContext context) =>
      _statCard(context, stat, compact: false);
}

class _BookingStatCard extends StatelessWidget {
  const _BookingStatCard({required this.stat});
  final _AgencyStat stat;
  @override
  Widget build(BuildContext context) => _statCard(context, stat, compact: true);
}

Widget _statCard(
  BuildContext context,
  _AgencyStat stat, {
  required bool compact,
}) => Card.outlined(
  margin: EdgeInsets.zero,
  color: Color.alphaBlend(
    stat.color.withValues(alpha: compact ? .035 : .045),
    Theme.of(context).colorScheme.surface,
  ),
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(SafarCorners.control),
    side: BorderSide(color: stat.color.withValues(alpha: compact ? .22 : .24)),
  ),
  child: InkWell(
    onTap: stat.onTap,
    borderRadius: BorderRadius.circular(SafarCorners.control),
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: compact ? 7 : 9, vertical: 7),
      child: Row(
        children: [
          Container(
            width: compact ? 32 : 34,
            height: compact ? 32 : 34,
            decoration: BoxDecoration(
              color: stat.color.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(stat.icon, color: stat.color, size: compact ? 19 : 21),
          ),
          SizedBox(width: compact ? 6 : 7),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(stat.value, style: Theme.of(context).textTheme.titleLarge),
                Text(
                  stat.label,
                  maxLines: compact ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            color: stat.color.withValues(alpha: .8),
            size: 17,
          ),
        ],
      ),
    ),
  ),
);

Widget _statusPill(BuildContext context, String text, Color color) => Container(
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

class _JourneyCard extends StatelessWidget {
  const _JourneyCard({required this.package, required this.onTap});
  final AgencyPackage package;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: MediaQuery.sizeOf(context).width >= 700 ? 300 : 270,
    child: Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  SafarPhoto(package.image),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x16000000), Color(0xB00B3F46)],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 10,
                    top: 10,
                    child: _statusPill(
                      context,
                      package.status.label,
                      const Color(0xFF1E7A52),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    bottom: 10,
                    right: 10,
                    child: Text(
                      package.destination,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(11),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    package.title,
                    style: Theme.of(context).textTheme.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Icon(
                        Icons.calendar_month_outlined,
                        size: 16,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          '${_date(package.start)} · ${package.durationDays} days',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ),
                      Text(
                        'Rs ${_money(package.price)}',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w800,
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
    ),
  );
}
