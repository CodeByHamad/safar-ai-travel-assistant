import '../../core/platform/safar_method_channel.dart';
import '../traveler/public_provider_repository.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'dart:ui' as ui;

import 'package:qr_flutter/qr_flutter.dart';

import '../../core/theme/safar_tokens.dart';
import '../../core/widgets/safar_photo.dart';
import 'travel_agency_deals.dart';
import 'travel_agency_models.dart';
import 'travel_agency_repository.dart';

String _agencyMoney(int value) => value.toString().replaceAllMapped(
  RegExp(r'\B(?=(\d{3})+(?!\d))'),
  (_) => ',',
);

String _agencyDate(DateTime value) =>
    '${value.day} ${const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][value.month - 1]} ${value.year}';

Future<bool> _agencyPersist(
  BuildContext context,
  Future<dynamic> Function() action,
) async {
  try {
    await action();
    return true;
  } catch (error) {
    if (context.mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Bad state: ', '')),
        ),
      );
    return false;
  }
}

void _agencyPush(BuildContext context, Widget screen) =>
    Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => screen));

class AgencyDashboard extends StatelessWidget {
  const AgencyDashboard({
    super.key,
    required this.repository,
    required this.onNavigate,
    required this.onBookings,
    required this.onPackages,
    required this.onNotifications,
    required this.onWalkIn,
  });

  final TravelAgencyRepository repository;
  final ValueChanged<int> onNavigate;
  final VoidCallback onBookings, onPackages, onNotifications, onWalkIn;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: repository,
    builder: (context, _) {
      final colors = Theme.of(context).colorScheme;
      final text = Theme.of(context).textTheme;
      final pending = repository.bookings
          .where((b) => b.status == AgencyBookingStatus.pending)
          .toList();
      final packages = repository.packages
          .where((p) => p.status == AgencyPackageStatus.published)
          .toList();
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Welcome back, ${repository.profile.ownerName.split(' ').first}',
                      style: text.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      repository.profile.name,
                      style: text.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton.filledTonal(
                onPressed: onNotifications,
                icon: Badge.count(
                  count: repository.unreadNotifications,
                  child: const Icon(Icons.notifications_none_rounded),
                ),
                tooltip: 'Notifications',
              ),
            ],
          ),
          const SizedBox(height: 14),
          _AgencyBanner(repository: repository),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Agency overview',
                  style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              TextButton(
                onPressed: () => onNavigate(2),
                child: const Text('Bookings'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, box) {
              final width = (box.maxWidth - 8) / 2;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SizedBox(
                    width: width,
                    child: _AgencyMetric(
                      value: '${repository.pendingCount}',
                      label: 'Pending requests',
                      icon: Icons.pending_actions_rounded,
                      color: const Color(0xFFB86A12),
                      onTap: onBookings,
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: _AgencyMetric(
                      value: '${repository.confirmedCount}',
                      label: 'Confirmed trips',
                      icon: Icons.event_available_outlined,
                      color: colors.primary,
                      onTap: onBookings,
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: _AgencyMetric(
                      value: '${repository.upcomingDepartures}',
                      label: 'Upcoming tours',
                      icon: Icons.luggage_outlined,
                      color: const Color(0xFF4C5E85),
                      onTap: onPackages,
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: _AgencyMetric(
                      value: '${repository.completedCount}',
                      label: 'Completed trips',
                      icon: Icons.task_alt_rounded,
                      color: const Color(0xFF1E7A52),
                      onTap: onBookings,
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          Card(
            color: colors.surfaceContainerLow,
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(Icons.payments_outlined, color: colors.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Bookings this month',
                          style: text.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        Text(
                          '${repository.monthlyBookings} bookings · Rs ${_agencyMoney(repository.monthlyRevenue)} confirmed',
                          style: text.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          _agencySectionHeading(
            context,
            'Bookings needing attention',
            'View all',
            onBookings,
          ),
          const SizedBox(height: 8),
          if (pending.isEmpty)
            const _AgencyEmpty(
              icon: Icons.task_alt_rounded,
              title: 'No requests waiting',
              subtitle: 'New customer enquiries and bookings will appear here.',
            )
          else
            for (final booking in pending.take(2))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _AgencyBookingCard(
                  repository: repository,
                  booking: booking,
                  compact: true,
                ),
              ),
          const SizedBox(height: 18),
          _agencySectionHeading(
            context,
            'Published journeys',
            'Manage packages',
            onPackages,
          ),
          const SizedBox(height: 8),
          if (packages.isEmpty)
            _AgencyEmpty(
              icon: Icons.map_outlined,
              title: 'No published journeys',
              subtitle: 'Publish a package to show travelers what your agency offers.',
            )
          else
            SizedBox(
              height: 188,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: packages.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, index) => SizedBox(
                  width: 270,
                  child: _AgencyPackageCard(
                    repository: repository,
                    package: packages[index],
                    compact: true,
                  ),
                ),
              ),
            ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onWalkIn,
              icon: const Icon(Icons.person_add_alt_1_outlined),
              label: const Text('Register walk-in booking'),
            ),
          ),
        ],
      );
    },
  );
}

class _AgencyBanner extends StatelessWidget {
  const _AgencyBanner({required this.repository});
  final TravelAgencyRepository repository;
  @override
  Widget build(BuildContext context) {
    final profile = repository.profile;
    final text = Theme.of(context).textTheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(SafarCorners.feature),
      child: SizedBox(
        height: 205,
        child: Stack(
          fit: StackFit.expand,
          children: [
            SafarPhoto(profile.coverImage),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00101C1F), Color(0xD0092D2E)],
                ),
              ),
            ),
            Positioned(
              top: 12,
              left: 12,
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
                          ? Icons.verified_rounded
                          : Icons.hourglass_top_rounded,
                      color: profile.verified
                          ? const Color(0xFF1E7A52)
                          : const Color(0xFFB86A12),
                      size: 16,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      profile.verified
                          ? 'Verified agency'
                          : 'Verification pending',
                      style: text.labelSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 15,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    profile.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    profile.operatingAreas.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(
                      color: Colors.white.withValues(alpha: .9),
                    ),
                  ),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        color: Color(0xFFFFC247),
                        size: 18,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'New',
                        style: text.labelLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Local travel specialists',
                        style: text.labelSmall?.copyWith(
                          color: Colors.white.withValues(alpha: .85),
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
  }
}

class _AgencyMetric extends StatelessWidget {
  const _AgencyMetric({
    required this.value,
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });
  final String value, label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Card.outlined(
    margin: EdgeInsets.zero,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(SafarCorners.card),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: color, size: 21),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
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

Widget _agencySectionHeading(
  BuildContext context,
  String title,
  String action,
  VoidCallback onTap,
) => Row(
  children: [
    Expanded(
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(fontWeight: FontWeight.w800),
      ),
    ),
    TextButton(onPressed: onTap, child: Text(action)),
  ],
);

class AgencyPackagesScreen extends StatefulWidget {
  const AgencyPackagesScreen({
    super.key,
    required this.repository,
    this.initialFilter,
    this.upcomingOnly = false,
  });
  final TravelAgencyRepository repository;
  final AgencyPackageStatus? initialFilter;
  final bool upcomingOnly;
  @override
  State<AgencyPackagesScreen> createState() => _AgencyPackagesScreenState();
}

class _AgencyPackagesScreenState extends State<AgencyPackagesScreen> {
  late AgencyPackageStatus? _filter = widget.initialFilter;
  late bool _upcomingOnly = widget.upcomingOnly;

  @override
  void didUpdateWidget(covariant AgencyPackagesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialFilter != widget.initialFilter ||
        oldWidget.upcomingOnly != widget.upcomingOnly) {
      _filter = widget.initialFilter;
      _upcomingOnly = widget.upcomingOnly;
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.repository,
    builder: (context, _) {
      final items = widget.repository.packages.where((package) {
        if (_upcomingOnly) {
          return package.status == AgencyPackageStatus.published &&
              !DateUtils.dateOnly(package.end)
                  .isBefore(DateUtils.dateOnly(DateTime.now()));
        }
        return _filter == null || package.status == _filter;
      }).toList();
      return CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Trips & packages',
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Create and maintain the journeys travelers can book.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () => _edit(),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Create trip package'),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  ChoiceChip(
                    label: const Text('All'),
                    selected: _filter == null && !_upcomingOnly,
                    onSelected: (_) => setState(() {
                      _filter = null;
                      _upcomingOnly = false;
                    }),
                  ),
                  const SizedBox(width: 7),
                  ChoiceChip(
                    label: const Text('Upcoming'),
                    selected: _upcomingOnly,
                    onSelected: (_) => setState(() {
                      _filter = AgencyPackageStatus.published;
                      _upcomingOnly = true;
                    }),
                  ),
                  const SizedBox(width: 7),
                  for (final status in AgencyPackageStatus.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 7),
                      child: ChoiceChip(
                        label: Text(status.label),
                        selected: _filter == status && !_upcomingOnly,
                        onSelected: (_) => setState(() {
                          _filter = status;
                          _upcomingOnly = false;
                        }),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (items.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: Text('No packages in this category.')),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverList.separated(
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) => _AgencyPackageCard(
                  repository: widget.repository,
                  package: items[index],
                  onDetails: () => _details(items[index]),
                  onEdit: () => _edit(items[index]),
                  onDelete: () => _remove(items[index]),
                ),
              ),
            ),
        ],
      );
    },
  );

  void _edit([AgencyPackage? package]) => _agencyPush(
    context,
    AgencyPackageEditor(repository: widget.repository, package: package),
  );

  void _details(AgencyPackage package) => _agencyPush(
    context,
    AgencyPackageDetails(repository: widget.repository, packageId: package.id),
  );

  Future<void> _remove(AgencyPackage package) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove package?'),
        content: const Text(
          'Packages with active customer bookings cannot be removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed == true)
      _agencyPersist(context, () async {
        await widget.repository.removePackage(package.id);
      });
  }
}

class _AgencyPackageCard extends StatelessWidget {
  const _AgencyPackageCard({
    required this.repository,
    required this.package,
    this.onDetails,
    this.compact = false,
    this.onEdit,
    this.onDelete,
  });
  final TravelAgencyRepository repository;
  final AgencyPackage package;
  final VoidCallback? onDetails;
  final bool compact;
  final VoidCallback? onEdit, onDelete;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final statusColor = package.status == AgencyPackageStatus.published
        ? const Color(0xFF1E7A52)
        : colors.primary;
    return Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onDetails ?? onEdit,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: compact ? 102 : 178,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  SafarPhoto(package.image),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x25000000), Color(0xA8092D2E)],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 10,
                    left: 10,
                    child: _agencyPill(
                      context,
                      package.status.label,
                      statusColor,
                    ),
                  ),
                  Positioned(
                    left: 13,
                    right: 12,
                    bottom: 10,
                    child: Text(
                      package.destination,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.labelLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (!compact && onEdit != null)
                    Positioned(
                      top: 1,
                      right: 0,
                      child: PopupMenuButton<String>(
                        onSelected: (value) {
                          if (value == 'edit') onEdit?.call();
                          if (value == 'delete') onDelete?.call();
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(
                            value: 'edit',
                            child: Text('Edit package'),
                          ),
                          const PopupMenuItem(
                            value: 'delete',
                            child: Text('Remove package'),
                          ),
                        ],
                        iconColor: Colors.white,
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.all(compact ? 11 : 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    package.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (!compact) ...[
                    const SizedBox(height: 5),
                    Text(
                      package.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      Icon(
                        Icons.calendar_month_outlined,
                        size: 16,
                        color: colors.primary,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          '${_agencyDate(package.start)} · ${package.durationDays} days',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.labelSmall,
                        ),
                      ),
                      Text(
                        'Rs ${_agencyMoney(package.price)}',
                        style: text.titleSmall?.copyWith(
                          color: colors.primary,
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
    );
  }
}

class AgencyPackageDetails extends StatelessWidget {
  const AgencyPackageDetails({
    super.key,
    required this.repository,
    required this.packageId,
  });
  final TravelAgencyRepository repository;
  final String packageId;

  Future<void> _endPackage(BuildContext context, AgencyPackage package) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('End this package?'),
        content: const Text(
          'This package will be archived and stop appearing as an available trip. Existing booking history will remain available.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep package'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('End package'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      _agencyPersist(context, () async {
        await repository.updatePackageStatus(
          package.id,
          AgencyPackageStatus.archived,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: repository,
    builder: (context, _) {
      final package = repository.package(packageId);
      if (package == null) {
        return const Scaffold(body: Center(child: Text('Package not found.')));
      }
      final bookings =
          repository.bookings
              .where((booking) => booking.packageId == package.id)
              .toList()
            ..sort((a, b) => b.bookedAt.compareTo(a.bookedAt));
      final travelers = bookings
          .where(
            (booking) =>
                booking.status == AgencyBookingStatus.confirmed ||
                booking.status == AgencyBookingStatus.completed,
          )
          .fold<int>(0, (sum, booking) => sum + booking.travelers);
      final packageDeals = repository.deals.where((deal) {
        final applies =
            deal.packageIds.isEmpty || deal.packageIds.contains(package.id);
        return applies &&
            deal.statusAt(DateTime.now()) != AgencyDealStatus.ended;
      }).toList();
      final colors = Theme.of(context).colorScheme;
      final text = Theme.of(context).textTheme;
      return Scaffold(
        appBar: AppBar(title: const Text('Package details')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(SafarCorners.feature),
              child: SizedBox(
                height: 238,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    SafarPhoto(package.image),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x0A000000), Color(0xC0092D2E)],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 15,
                      right: 15,
                      bottom: 15,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _agencyPill(
                            context,
                            package.status.label,
                            package.status == AgencyPackageStatus.published
                                ? const Color(0xFF1E7A52)
                                : colors.primary,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            package.title,
                            style: text.headlineSmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            package.destination,
                            style: text.bodyMedium?.copyWith(
                              color: Colors.white.withValues(alpha: .94),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Card.outlined(
              margin: const EdgeInsets.only(top: 12),
              child: Padding(
                padding: const EdgeInsets.all(13),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final factWidth = (constraints.maxWidth - 8) / 2;
                    return Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _packageFact(
                          context,
                          factWidth,
                          'Price per traveler',
                          'Rs ${_agencyMoney(package.price)}',
                          Icons.payments_outlined,
                        ),
                        _packageFact(
                          context,
                          factWidth,
                          'Group capacity',
                          '${package.capacity} travelers',
                          Icons.groups_outlined,
                        ),
                        _packageFact(
                          context,
                          factWidth,
                          'Duration',
                          '${package.durationDays} days',
                          Icons.timelapse_outlined,
                        ),
                        _packageFact(
                          context,
                          factWidth,
                          'Confirmed travelers',
                          '$travelers',
                          Icons.person_pin_outlined,
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
            _packageDetailPanel(
              context,
              title: 'About this journey',
              icon: Icons.info_outline_rounded,
              child: Text(package.description),
            ),
            _packageDetailPanel(
              context,
              title: 'Trip schedule',
              icon: Icons.calendar_month_outlined,
              child: Column(
                children: [
                  _agencyDetailRow(
                    context,
                    Icons.flight_takeoff_outlined,
                    'Departure',
                    _agencyDate(package.start),
                  ),
                  _agencyDetailRow(
                    context,
                    Icons.flight_land_outlined,
                    'Return',
                    _agencyDate(package.end),
                  ),
                ],
              ),
            ),
            _packageDetailPanel(
              context,
              title: 'What’s included',
              icon: Icons.checklist_rounded,
              child: Wrap(
                spacing: 7,
                runSpacing: 6,
                children: [
                  for (final inclusion in package.inclusions)
                    Chip(
                      avatar: Icon(
                        Icons.check_circle_outline,
                        size: 17,
                        color: colors.primary,
                      ),
                      label: Text(inclusion),
                    ),
                ],
              ),
            ),
            _packageDetailPanel(
              context,
              title: 'Related travel deals',
              icon: Icons.local_offer_outlined,
              child: packageDeals.isEmpty
                  ? const Text('There are no deals linked to this package.')
                  : Column(
                      children: [
                        for (final deal in packageDeals)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: CircleAvatar(
                              backgroundColor: colors.primaryContainer,
                              child: Icon(
                                Icons.local_offer_outlined,
                                color: colors.primary,
                              ),
                            ),
                            title: Text(deal.title),
                            subtitle: Text(
                              '${deal.discountType == AgencyDealDiscount.percent ? '${deal.discountValue}% off' : 'Rs ${_agencyMoney(deal.discountValue)} off per traveler'} · ${deal.statusAt(DateTime.now()).name}',
                            ),
                          ),
                      ],
                    ),
            ),
            _packageDetailPanel(
              context,
              title: 'Images',
              icon: Icons.photo_library_outlined,
              child: package.images.isEmpty
                  ? const Text('No additional images have been added.')
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final width = (constraints.maxWidth - 8) / 2;
                        return Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final image in package.images)
                              SizedBox(
                                width: width,
                                child: AspectRatio(
                                  aspectRatio: 1.12,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(
                                      SafarCorners.control,
                                    ),
                                    child: InkWell(
                                      onTap: () => showDialog<void>(
                                        context: context,
                                        builder: (context) => Dialog(
                                          clipBehavior: Clip.antiAlias,
                                          child: InteractiveViewer(
                                            child: SafarPhoto(
                                              image,
                                              fit: BoxFit.contain,
                                            ),
                                          ),
                                        ),
                                      ),
                                      child: SafarPhoto(image),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
            ),
            _packageDetailPanel(
              context,
              title: 'Bookings',
              icon: Icons.event_note_outlined,
              trailing: TextButton(
                onPressed: () => _agencyPush(
                  context,
                  AgencyBookingsScreen(
                    repository: repository,
                    packageId: package.id,
                  ),
                ),
                child: const Text('View all'),
              ),
              child: bookings.isEmpty
                  ? const Text('No bookings for this package yet.')
                  : Column(
                      children: [
                        for (final booking in bookings.take(4))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _AgencyBookingCard(
                              repository: repository,
                              booking: booking,
                              compact: true,
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _agencyPush(
                    context,
                    AgencyPackageEditor(
                      repository: repository,
                      package: package,
                    ),
                  ),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit package'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: package.status == AgencyPackageStatus.archived
                      ? null
                      : () => _endPackage(context, package),
                  icon: Icon(
                    package.status == AgencyPackageStatus.archived
                        ? Icons.check_circle_outline
                        : Icons.stop_circle_outlined,
                  ),
                  label: Text(
                    package.status == AgencyPackageStatus.archived
                        ? 'Ended'
                        : 'End package',
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

Widget _packageFact(
  BuildContext context,
  double width,
  String label,
  String value,
  IconData icon,
) => SizedBox(
  width: width,
  child: Card.filled(
    color: Theme.of(context).colorScheme.surfaceContainerLow,
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary, size: 19),
          const SizedBox(height: 6),
          Text(
            value,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    ),
  ),
);

Widget _packageDetailPanel(
  BuildContext context, {
  required String title,
  required IconData icon,
  required Widget child,
  Widget? trailing,
}) => Card.outlined(
  margin: const EdgeInsets.only(top: 12),
  child: Padding(
    padding: const EdgeInsets.all(15),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            if (trailing != null) trailing,
          ],
        ),
        const SizedBox(height: 10),
        child,
      ],
    ),
  ),
);

Widget _agencyPill(BuildContext context, String label, Color color) =>
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface.withValues(alpha: .95),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: color, fontWeight: FontWeight.w800),
      ),
    );

class AgencyPackageEditor extends StatefulWidget {
  const AgencyPackageEditor({
    super.key,
    required this.repository,
    this.package,
  });
  final TravelAgencyRepository repository;
  final AgencyPackage? package;
  @override
  State<AgencyPackageEditor> createState() => _AgencyPackageEditorState();
}

class _AgencyPackageEditorState extends State<AgencyPackageEditor> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.package?.title);
  late final _destination = TextEditingController(
    text: widget.package?.destination,
  );
  late final _description = TextEditingController(
    text: widget.package?.description,
  );
  late final _price = TextEditingController(
    text: widget.package?.price.toString(),
  );
  late final _capacity = TextEditingController(
    text: widget.package?.capacity.toString() ?? '12',
  );
  late final _inclusions = TextEditingController(
    text: widget.package?.inclusions.join(', '),
  );
  late DateTime _start =
      widget.package?.start ?? DateTime.now().add(const Duration(days: 14));
  late DateTime _end =
      widget.package?.end ?? DateTime.now().add(const Duration(days: 18));
  late AgencyPackageStatus _status =
      widget.package?.status ?? AgencyPackageStatus.published;
  late String _image = widget.package?.image ?? 'intro_agency';
  late final List<String> _images = [...?widget.package?.images]
      .take(4)
      .toList();
  bool _pickingImage = false;
  @override
  void dispose() {
    _title.dispose();
    _destination.dispose();
    _description.dispose();
    _price.dispose();
    _capacity.dispose();
    _inclusions.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.package == null ? 'Create trip package' : 'Edit trip package',
        ),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
          children: [
            Container(
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(SafarCorners.feature),
                gradient: LinearGradient(
                  colors: [
                    colors.primary,
                    colors.primary.withValues(alpha: .78),
                  ],
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.explore_rounded,
                    color: Colors.white,
                    size: 27,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Design a bookable journey',
                          style: text.titleMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Add the trip details travelers need before reserving.',
                          style: text.bodySmall?.copyWith(
                            color: Colors.white.withValues(alpha: .9),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 15),
            _agencyFormPanel(
              context,
              'Package details',
              'Describe the experience and destination.',
              Icons.map_outlined,
              [
                TextFormField(
                  controller: _title,
                  textCapitalization: TextCapitalization.sentences,
                  validator: _required,
                  decoration: const InputDecoration(
                    labelText: 'Trip title',
                    hintText: 'Hunza Valley Discovery',
                    prefixIcon: Icon(Icons.luggage_outlined),
                  ),
                ),
                const SizedBox(height: 11),
                TextFormField(
                  controller: _destination,
                  textCapitalization: TextCapitalization.words,
                  validator: _required,
                  decoration: const InputDecoration(
                    labelText: 'Destination',
                    hintText: 'Hunza · Gilgit-Baltistan',
                    prefixIcon: Icon(Icons.location_on_outlined),
                  ),
                ),
                const SizedBox(height: 11),
                TextFormField(
                  controller: _description,
                  minLines: 3,
                  maxLines: 5,
                  validator: _required,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    hintText: 'What will travelers see and experience?',
                    alignLabelWithHint: true,
                  ),
                ),
              ],
            ),
            _agencyFormPanel(
              context,
              'Dates, price & group size',
              'Set the departure period and per-person price.',
              Icons.calendar_month_outlined,
              [
                Row(
                  children: [
                    Expanded(
                      child: _dateCard(context, 'Departure', _start, true),
                    ),
                    const SizedBox(width: 9),
                    Expanded(child: _dateCard(context, 'Return', _end, false)),
                  ],
                ),
                if (!_end.isAfter(_start))
                  Padding(
                    padding: const EdgeInsets.only(top: 7),
                    child: Text(
                      'Return date must be after departure.',
                      style: text.bodySmall?.copyWith(color: colors.error),
                    ),
                  ),
                const SizedBox(height: 11),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _price,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        validator: (value) =>
                            (int.tryParse(value ?? '') ?? 0) < 1
                            ? 'Enter a price'
                            : null,
                        decoration: const InputDecoration(
                          labelText: 'Price per person',
                          prefixText: 'Rs ',
                          prefixIcon: Icon(Icons.payments_outlined),
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: TextFormField(
                        controller: _capacity,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        validator: (value) =>
                            (int.tryParse(value ?? '') ?? 0) < 1
                            ? 'Enter group size'
                            : null,
                        decoration: const InputDecoration(
                          labelText: 'Group capacity',
                          suffixText: 'people',
                          prefixIcon: Icon(Icons.groups_outlined),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            _agencyFormPanel(
              context,
              'What’s included?',
              'Separate inclusions with commas.',
              Icons.checklist_rounded,
              [
                TextFormField(
                  controller: _inclusions,
                  minLines: 2,
                  maxLines: 4,
                  validator: _required,
                  decoration: const InputDecoration(
                    labelText: 'Inclusions',
                    hintText: 'Local guide, accommodation, breakfast',
                    alignLabelWithHint: true,
                  ),
                ),
              ],
            ),
            _agencyFormPanel(
              context,
              'Visibility & banner',
              'Choose whether travelers can see this package.',
              Icons.photo_outlined,
              [
                DropdownButtonFormField<AgencyPackageStatus>(
                  initialValue: _status,
                  decoration: const InputDecoration(
                    labelText: 'Package status',
                  ),
                  items: [
                    for (final status in AgencyPackageStatus.values)
                      DropdownMenuItem(
                        value: status,
                        child: Text(status.label),
                      ),
                  ],
                  onChanged: (value) =>
                      setState(() => _status = value ?? _status),
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(SafarCorners.card),
                  child: SizedBox(
                    height: 150,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        SafarPhoto(_image),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                              colors: [Color(0xB0092D2E), Colors.transparent],
                            ),
                          ),
                        ),
                        Positioned(
                          left: 15,
                          bottom: 14,
                          child: Text(
                            _title.text.isEmpty
                                ? 'Package preview'
                                : _title.text,
                            style: text.titleLarge?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Positioned(
                          right: 8,
                          top: 8,
                          child: FilledButton.tonalIcon(
                            onPressed: _pickingImage
                                ? null
                                : () => _pickImage(advertisement: true),
                            icon: _pickingImage
                                ? const SizedBox.square(
                                    dimension: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.photo_camera_outlined),
                            label: const Text('Upload ad image'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final image in [
                      'intro_agency',
                      'intro_traveler',
                      'intro_plan',
                      'intro_discover',
                    ])
                      InkWell(
                        onTap: () => setState(() => _image = image),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: 72,
                          height: 58,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _image == image
                                  ? colors.primary
                                  : colors.outlineVariant,
                              width: _image == image ? 2 : 1,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(11),
                            child: SafarPhoto(image),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 15),
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(SafarCorners.card),
                    border: Border.all(color: colors.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: colors.primaryContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.photo_library_outlined,
                              color: colors.primary,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Package photo gallery',
                                  style: text.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  'Show travelers more moments from this trip.',
                                  style: text.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: colors.surface,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Text(
                              '${_images.length} / 4',
                              style: text.labelMedium?.copyWith(
                                color: colors.primary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 13),
                      Wrap(
                        spacing: 9,
                        runSpacing: 9,
                        children: [
                          for (var index = 0; index < _images.length; index++)
                            SizedBox(
                              width: 104,
                              height: 94,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(13),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    SafarPhoto(_images[index]),
                                    const DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            Color(0x00000000),
                                            Color(0x60000000),
                                          ],
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      left: 7,
                                      bottom: 6,
                                      child: Text(
                                        'Photo ${index + 1}',
                                        style: text.labelSmall?.copyWith(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      right: 4,
                                      top: 4,
                                      child: Material(
                                        color: colors.surface.withValues(
                                          alpha: .94,
                                        ),
                                        shape: const CircleBorder(),
                                        child: InkWell(
                                          customBorder: const CircleBorder(),
                                          onTap: () => setState(
                                            () => _images.removeAt(index),
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.all(5),
                                            child: Icon(
                                              Icons.close_rounded,
                                              size: 16,
                                              color: colors.onSurface,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if (_images.length < 4)
                            SizedBox(
                              width: 104,
                              height: 94,
                              child: OutlinedButton(
                                onPressed: _pickingImage
                                    ? null
                                    : () => _pickImage(advertisement: false),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.all(8),
                                  backgroundColor: colors.surface,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                  side: BorderSide(
                                    color: colors.outlineVariant,
                                  ),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (_pickingImage)
                                      const SizedBox.square(
                                        dimension: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    else
                                      Icon(
                                        Icons.add_photo_alternate_outlined,
                                        color: colors.primary,
                                      ),
                                    const SizedBox(height: 5),
                                    Text(
                                      'Add photo',
                                      style: text.labelSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      Text(
                        'Add up to four supporting photos. Your advertisement image remains the main package cover.',
                        style: text.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _pickingImage ? null : () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
                label: const Text('Cancel'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: _pickingImage || _saving ? null : _save,
                icon: Icon(
                  widget.package == null
                      ? Icons.publish_outlined
                      : Icons.save_outlined,
                ),
                label: Text(
                  widget.package == null ? 'Create package' : 'Save changes',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Required field' : null;

  Future<void> _pickImage({required bool advertisement}) async {
    if (!advertisement && _images.length >= 4) return;
    setState(() => _pickingImage = true);
    try {
      final source = await const SafarMethodChannel('safar/room_photos')
          .invokeMethod<String>('pickRoomPhoto');
      if (source == null || !mounted) return;
      setState(() {
        if (advertisement) {
          _image = source;
        } else if (!_images.contains(source) && _images.length < 4) {
          _images.add(source);
        }
      });
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to select this photo.')),
        );
      }
    } on MissingPluginException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Photo selection is available on Android.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _pickingImage = false);
    }
  }

  Widget _dateCard(
    BuildContext context,
    String label,
    DateTime date,
    bool start,
  ) => Expanded(
    child: Card.outlined(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        leading: const Icon(Icons.calendar_month_outlined),
        title: Text(label, style: Theme.of(context).textTheme.labelSmall),
        subtitle: Text(
          _agencyDate(date),
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        onTap: () async {
          final selected = await showDatePicker(
            context: context,
            initialDate: date,
            firstDate: DateUtils.dateOnly(
              DateTime.now().subtract(const Duration(days: 1)),
            ),
            lastDate: DateTime.now().add(const Duration(days: 730)),
          );
          if (selected != null)
            setState(() {
              if (start) {
                _start = selected;
              } else {
                _end = selected;
              }
            });
        },
      ),
    ),
  );
  bool _saving = false;
  Future<void> _save() async {
    if (_saving) return;
    if (!_form.currentState!.validate()) return;
    if (!_end.isAfter(_start)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose a return date after departure.')),
      );
      return;
    }
    final package = AgencyPackage(
      id: widget.package?.id ?? 'pkg-${DateTime.now().microsecondsSinceEpoch}',
      title: _title.text.trim(),
      destination: _destination.text.trim(),
      description: _description.text.trim(),
      image: _image,
      images: List.of(_images),
      start: _start,
      end: _end,
      price: int.parse(_price.text),
      capacity: int.parse(_capacity.text),
      inclusions: _inclusions.text
          .split(',')
          .map((v) => v.trim())
          .where((v) => v.isNotEmpty)
          .toList(),
      status: _status,
      reservedSeats: widget.package?.reservedSeats ?? 0,
    );
    setState(() => _saving = true);
    final ok = await _agencyPersist(
      context,
      () => widget.repository.savePackage(package),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.pop(context);
  }
}

Widget _agencyFormPanel(
  BuildContext context,
  String title,
  String subtitle,
  IconData icon,
  List<Widget> children,
) {
  final colors = Theme.of(context).colorScheme;
  return Card.outlined(
    margin: const EdgeInsets.only(bottom: 13),
    child: Padding(
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: colors.primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: colors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    ),
  );
}

class AgencyBookingsScreen extends StatefulWidget {
  const AgencyBookingsScreen({
    super.key,
    required this.repository,
    this.initialFilter,
    this.packageId,
  });
  final TravelAgencyRepository repository;
  final AgencyBookingStatus? initialFilter;
  final String? packageId;
  @override
  State<AgencyBookingsScreen> createState() => _AgencyBookingsScreenState();
}

class _AgencyBookingsScreenState extends State<AgencyBookingsScreen> {
  late AgencyBookingStatus? _filter = widget.initialFilter;

  @override
  void didUpdateWidget(covariant AgencyBookingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialFilter != widget.initialFilter) {
      _filter = widget.initialFilter;
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.repository,
    builder: (context, _) {
      final items =
          widget.repository.bookings
              .where((b) => _filter == null || b.status == _filter)
              .where(
                (b) =>
                    widget.packageId == null || b.packageId == widget.packageId,
              )
              .toList()
            ..sort((a, b) => b.bookedAt.compareTo(a.bookedAt));
      return CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Bookings',
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${widget.repository.pendingCount} customer requests to review',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  ChoiceChip(
                    label: const Text('All'),
                    selected: _filter == null,
                    onSelected: (_) => setState(() => _filter = null),
                  ),
                  const SizedBox(width: 7),
                  for (final status in AgencyBookingStatus.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 7),
                      child: ChoiceChip(
                        label: Text(status.label),
                        selected: _filter == status,
                        onSelected: (_) => setState(() => _filter = status),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (items.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: Text('No bookings in this category.')),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverList.separated(
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 9),
                itemBuilder: (context, index) => _AgencyBookingCard(
                  repository: widget.repository,
                  booking: items[index],
                  onTap: () => _agencyPush(
                    context,
                    AgencyBookingDetails(
                      repository: widget.repository,
                      bookingId: items[index].id,
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class AgencyBookingDetails extends StatelessWidget {
  const AgencyBookingDetails({
    super.key,
    required this.repository,
    required this.bookingId,
  });

  final TravelAgencyRepository repository;
  final String bookingId;

  Future<void> _cancel(BuildContext context, AgencyBooking booking) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel this booking?'),
        content: Text(
          'Cancel ${booking.customer}’s booking ${booking.id}? This changes its status to Cancelled.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep booking'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cancel booking'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      _agencyPersist(context, () async {
        await repository.updateBookingStatus(
          booking.id,
          AgencyBookingStatus.cancelled,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: repository,
    builder: (context, _) {
      final booking = repository.booking(bookingId);
      if (booking == null) {
        return const Scaffold(body: Center(child: Text('Booking not found.')));
      }
      final package =
          booking.packageSnapshot ?? repository.package(booking.packageId);
      final colors = Theme.of(context).colorScheme;
      final canCancel =
          booking.status == AgencyBookingStatus.awaitingPayment ||
          booking.status == AgencyBookingStatus.pending ||
          booking.status == AgencyBookingStatus.confirmed;
      final primaryLabel = switch (booking.status) {
        AgencyBookingStatus.pending => 'Approve request',
        AgencyBookingStatus.awaitingPayment => 'Confirm payment',
        AgencyBookingStatus.confirmed => 'Mark completed',
        AgencyBookingStatus.completed ||
        AgencyBookingStatus.cancelled => 'View package',
      };
      return Scaffold(
        appBar: AppBar(title: const Text('Booking details')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Card.outlined(
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 176,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (package != null)
                          SafarPhoto(package.image)
                        else
                          ColoredBox(color: colors.surfaceContainerHigh),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0x10000000), Color(0xC0092D2E)],
                            ),
                          ),
                        ),
                        Positioned(
                          left: 16,
                          right: 16,
                          bottom: 14,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _agencyPill(
                                context,
                                booking.status.label,
                                booking.status == AgencyBookingStatus.cancelled
                                    ? colors.error
                                    : colors.primary,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                booking.customer,
                                style: Theme.of(context).textTheme.headlineSmall
                                    ?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                    ),
                              ),
                              Text(
                                package?.title ?? 'Package unavailable',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(15),
                    child: Column(
                      children: [
                        _agencyDetailRow(
                          context,
                          Icons.confirmation_number_outlined,
                          'Booking ID',
                          booking.id,
                        ),
                        _agencyDetailRow(
                          context,
                          Icons.groups_outlined,
                          'Travelers',
                          '${booking.travelers}',
                        ),
                        _agencyDetailRow(
                          context,
                          Icons.phone_outlined,
                          'Phone',
                          booking.phone,
                        ),
                        _agencyDetailRow(
                          context,
                          Icons.mail_outline,
                          'Email',
                          booking.email,
                        ),
                        _agencyDetailRow(
                          context,
                          Icons.calendar_month_outlined,
                          'Departure',
                          package == null ? '—' : _agencyDate(package.start),
                        ),
                        _agencyDetailRow(
                          context,
                          Icons.event_available_outlined,
                          'Return',
                          package == null ? '—' : _agencyDate(package.end),
                        ),
                        _agencyDetailRow(
                          context,
                          Icons.schedule_outlined,
                          'Booked on',
                          '${_agencyDate(booking.bookedAt)} · ${booking.bookedAt.hour.toString().padLeft(2, '0')}:${booking.bookedAt.minute.toString().padLeft(2, '0')}',
                        ),
                        _agencyDetailRow(
                          context,
                          booking.source == AgencyBookingSource.walkIn
                              ? Icons.storefront_outlined
                              : Icons.public_outlined,
                          'Booking source',
                          booking.source == AgencyBookingSource.walkIn
                              ? 'Walk-in'
                              : 'Online',
                        ),
                        _agencyDetailRow(
                          context,
                          Icons.payments_outlined,
                          'Payment status',
                          booking.paymentStatus,
                        ),
                        _agencyDetailRow(
                          context,
                          Icons.account_balance_wallet_outlined,
                          'Payment method',
                          booking.paymentMethod,
                        ),
                        if (booking.paymentReference.isNotEmpty)
                          _agencyDetailRow(
                            context,
                            Icons.receipt_long_outlined,
                            'Transfer reference',
                            booking.paymentReference,
                          ),
                        if (booking.dealId != null)
                          _agencyDetailRow(
                            context,
                            Icons.local_offer_outlined,
                            'Deal applied',
                            repository.deal(booking.dealId!)?.title ??
                                'Travel deal',
                          ),
                        if (booking.discountAmount > 0)
                          _agencyDetailRow(
                            context,
                            Icons.savings_outlined,
                            'Deal savings',
                            'Rs ${_agencyMoney(booking.discountAmount)}',
                          ),
                        const Divider(height: 22),
                        _agencyDetailRow(
                          context,
                          Icons.receipt_long_outlined,
                          'Total amount',
                          'Rs ${_agencyMoney(booking.amount)}',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: canCancel ? () => _cancel(context, booking) : null,
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Cancel booking'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: switch (booking.status) {
                    AgencyBookingStatus.pending ||
                    AgencyBookingStatus.awaitingPayment => () => _agencyPersist(
                      context,
                      () async {
                        await repository.confirm(booking.id);
                      },
                    ),
                    AgencyBookingStatus.confirmed => () => _agencyPersist(
                      context,
                      () async {
                        await repository.updateBookingStatus(
                          booking.id,
                          AgencyBookingStatus.completed,
                        );
                      },
                    ),
                    AgencyBookingStatus.completed ||
                    AgencyBookingStatus.cancelled =>
                      package == null
                          ? null
                          : () => _agencyPush(
                              context,
                              AgencyPackageDetails(
                                repository: repository,
                                packageId: package.id,
                              ),
                            ),
                  },
                  icon: Icon(
                    booking.status == AgencyBookingStatus.pending
                        ? Icons.check_circle_outline
                        : booking.status == AgencyBookingStatus.confirmed
                        ? Icons.task_alt_outlined
                        : Icons.luggage_outlined,
                  ),
                  label: Text(primaryLabel),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _AgencyBookingCard extends StatelessWidget {
  const _AgencyBookingCard({
    required this.repository,
    required this.booking,
    this.compact = false,
    this.onTap,
  });
  final TravelAgencyRepository repository;
  final AgencyBooking booking;
  final bool compact;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final package = repository.package(booking.packageId);
    final colors = Theme.of(context).colorScheme;
    final tint = switch (booking.status) {
      AgencyBookingStatus.awaitingPayment => Colors.orange,
      AgencyBookingStatus.pending => const Color(0xFFB86A12),
      AgencyBookingStatus.confirmed => colors.primary,
      AgencyBookingStatus.completed => const Color(0xFF1E7A52),
      AgencyBookingStatus.cancelled => colors.error,
    };
    return Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap:
            onTap ??
            () => _agencyPush(
              context,
              AgencyBookingDetails(
                repository: repository,
                bookingId: booking.id,
              ),
            ),
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      booking.id,
                      style: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(color: colors.primary),
                    ),
                  ),
                  _agencyPill(context, booking.status.label, tint),
                ],
              ),
              const SizedBox(height: 9),
              Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    child: ClipOval(
                      child: package == null
                          ? const Icon(Icons.luggage_outlined)
                          : SafarPhoto(package.image, width: 44, height: 44),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          booking.customer,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        Text(
                          package?.title ?? 'Package unavailable',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${booking.travelers} pax',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ],
              ),
              if (!compact) ...[
                const Divider(height: 20),
                _agencyDetailRow(
                  context,
                  Icons.phone_outlined,
                  'Phone',
                  booking.phone,
                ),
                _agencyDetailRow(
                  context,
                  Icons.mail_outline,
                  'Email',
                  booking.email,
                ),
                _agencyDetailRow(
                  context,
                  Icons.calendar_month_outlined,
                  'Departure',
                  package == null ? '—' : _agencyDate(package.start),
                ),
                _agencyDetailRow(
                  context,
                  Icons.payments_outlined,
                  'Payment',
                  booking.paymentStatus,
                ),
                if (booking.dealId != null)
                  _agencyDetailRow(
                    context,
                    Icons.local_offer_outlined,
                    'Deal applied',
                    repository.deal(booking.dealId!)?.title ?? 'Travel deal',
                  ),
                if (booking.discountAmount > 0)
                  _agencyDetailRow(
                    context,
                    Icons.savings_outlined,
                    'Deal savings',
                    'Rs ${_agencyMoney(booking.discountAmount)}',
                  ),
              ],
              const Divider(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Total · Rs ${_agencyMoney(booking.amount)}',
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  if (booking.status == AgencyBookingStatus.pending)
                    TextButton(
                      onPressed: () => _agencyPersist(context, () async {
                        await repository.updateBookingStatus(
                          booking.id,
                          AgencyBookingStatus.cancelled,
                        );
                      }),
                      child: const Text('Decline'),
                    ),
                  if (booking.status == AgencyBookingStatus.pending)
                    const SizedBox(width: 6),
                  if (booking.status == AgencyBookingStatus.pending)
                    FilledButton(
                      onPressed: () => _agencyPersist(context, () async {
                        await repository.confirm(booking.id);
                      }),
                      child: const Text('Confirm'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _agencyDetailRow(
  BuildContext context,
  IconData icon,
  String label,
  String value,
) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 4),
  child: Row(
    children: [
      Icon(icon, size: 17, color: Theme.of(context).colorScheme.primary),
      const SizedBox(width: 8),
      SizedBox(
        width: 82,
        child: Text(label, style: Theme.of(context).textTheme.bodySmall),
      ),
      Expanded(
        child: Text(
          value,
          textAlign: TextAlign.end,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
    ],
  ),
);

class AgencyOperationsScreen extends StatelessWidget {
  const AgencyOperationsScreen({
    super.key,
    required this.repository,
    this.packageId,
  });
  final TravelAgencyRepository repository;
  final String? packageId;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: repository,
    builder: (context, _) {
      final upcoming =
          repository.packages
              .where(
                (p) =>
                    p.status == AgencyPackageStatus.published &&
                    p.end.isAfter(DateTime.now()),
              )
              .toList()
            ..sort((a, b) => a.start.compareTo(b.start));
      final selectedPackage = packageId == null
          ? null
          : repository.package(packageId!);
      final departures = selectedPackage == null ? upcoming : [selectedPackage];
      final guestBookings =
          repository.bookings
              .where(
                (booking) =>
                    (selectedPackage == null ||
                        booking.packageId == selectedPackage.id) &&
                    booking.status != AgencyBookingStatus.cancelled,
              )
              .toList()
            ..sort((a, b) => b.bookedAt.compareTo(a.bookedAt));
      final colors = Theme.of(context).colorScheme;
      return Scaffold(
        appBar: AppBar(
          title: Text(
            selectedPackage == null
                ? 'Departures & guest lists'
                : 'Departure details',
          ),
        ),
        body: selectedPackage == null && packageId != null
            ? const Center(child: Text('This trip could not be found.'))
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(SafarCorners.feature),
                      gradient: LinearGradient(
                        colors: [
                          colors.primary,
                          colors.primary.withValues(alpha: .78),
                        ],
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.route_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                selectedPackage == null
                                    ? 'Trip operations'
                                    : selectedPackage.title,
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                    ),
                              ),
                              Text(
                                selectedPackage == null
                                    ? 'Departures, guest lists and trip coordination'
                                    : selectedPackage.destination,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: Colors.white.withValues(
                                        alpha: .88,
                                      ),
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          selectedPackage == null
                              ? 'Departure schedule'
                              : 'Trip overview',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      Text(
                        '${departures.length} planned',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(color: colors.onSurfaceVariant),
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  if (departures.isEmpty)
                    const _AgencyEmpty(
                      icon: Icons.event_available_outlined,
                      title: 'No upcoming departures',
                      subtitle: 'Published trips will appear when ready.',
                    )
                  else
                    for (final package in departures)
                      Card.outlined(
                        margin: const EdgeInsets.only(bottom: 10),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: selectedPackage == null
                              ? () => _agencyPush(
                                  context,
                                  AgencyOperationsScreen(
                                    repository: repository,
                                    packageId: package.id,
                                  ),
                                )
                              : null,
                          child: Padding(
                            padding: const EdgeInsets.all(13),
                            child: Row(
                              children: [
                                Container(
                                  width: 45,
                                  height: 45,
                                  decoration: BoxDecoration(
                                    color: colors.primaryContainer,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Icon(
                                    Icons.luggage_outlined,
                                    color: colors.primary,
                                  ),
                                ),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        package.title,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w800,
                                            ),
                                      ),
                                      Text(
                                        '${_agencyDate(package.start)} · ${package.durationDays} days · ${package.destination}',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: colors.onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${repository.bookings.where((b) => b.packageId == package.id && b.status == AgencyBookingStatus.confirmed).fold(0, (sum, b) => sum + b.travelers)}/${package.capacity}',
                                  style: Theme.of(context).textTheme.titleSmall
                                      ?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        color: colors.primary,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  if (selectedPackage != null) ...[
                    Card.outlined(
                      margin: const EdgeInsets.only(top: 2, bottom: 10),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Package information',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 8),
                            Text(selectedPackage.description),
                            const SizedBox(height: 10),
                            _agencyDetailRow(
                              context,
                              Icons.payments_outlined,
                              'Price / traveler',
                              'Rs ${_agencyMoney(selectedPackage.price)}',
                            ),
                            _agencyDetailRow(
                              context,
                              Icons.groups_outlined,
                              'Capacity',
                              '${selectedPackage.capacity} travelers',
                            ),
                            _agencyDetailRow(
                              context,
                              Icons.calendar_month_outlined,
                              'Duration',
                              '${selectedPackage.durationDays} days',
                            ),
                            if (selectedPackage.inclusions.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                'Included',
                                style: Theme.of(context).textTheme.titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 5),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  for (final inclusion
                                      in selectedPackage.inclusions)
                                    Chip(
                                      visualDensity: VisualDensity.compact,
                                      label: Text(inclusion),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Text(
                    selectedPackage == null
                        ? 'Travelers on upcoming trips'
                        : 'Travelers on this package',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  if (guestBookings.isEmpty)
                    const _AgencyEmpty(
                      icon: Icons.groups_outlined,
                      title: 'No bookings for this trip yet',
                      subtitle: 'Customer bookings for this package will appear here.',
                    )
                  else
                    for (final booking in guestBookings)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 9),
                        child: _AgencyBookingCard(
                          repository: repository,
                          booking: booking,
                          compact: true,
                          onTap: () => _agencyPush(
                            context,
                            AgencyOperationsScreen(
                              repository: repository,
                              packageId: booking.packageId,
                            ),
                          ),
                        ),
                      ),
                ],
              ),
      );
    },
  );
}

class AgencyNotificationsScreen extends StatelessWidget {
  const AgencyNotificationsScreen({super.key, required this.repository});
  final TravelAgencyRepository repository;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: repository,
    builder: (context, _) => Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          TextButton(
            onPressed: repository.unreadNotifications == 0
                ? null
                : repository.markAllNotificationsRead,
            child: const Text('Mark all read'),
          ),
        ],
      ),
      body: repository.notifications.isEmpty
          ? const Center(child: Text('You are all caught up.'))
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                for (final item in repository.notifications)
                  Card.outlined(
                    color: item.read
                        ? null
                        : Theme.of(context).colorScheme.primaryContainer
                              .withValues(alpha: .38),
                    child: ListTile(
                      leading: CircleAvatar(child: Icon(item.icon)),
                      title: Text(item.title),
                      subtitle: Text(
                        '${item.message}\n${_agencyDate(item.time)} · ${item.time.hour.toString().padLeft(2, '0')}:${item.time.minute.toString().padLeft(2, '0')}',
                      ),
                      isThreeLine: true,
                      trailing: item.read
                          ? const Icon(Icons.chevron_right)
                          : const Icon(
                              Icons.circle,
                              size: 10,
                              color: Color(0xFF0E7C86),
                            ),
                      onTap: () {
                        _agencyPersist(context, () async {
                          await repository.markNotificationRead(item);
                        });
                        final booking = item.bookingId == null
                            ? null
                            : repository.booking(item.bookingId!);
                        if (booking != null) {
                          _agencyPush(
                            context,
                            AgencyBookingDetails(
                              repository: repository,
                              bookingId: booking.id,
                            ),
                          );
                        } else if (item.packageId != null &&
                            repository.package(item.packageId!) != null) {
                          _agencyPush(
                            context,
                            AgencyOperationsScreen(
                              repository: repository,
                              packageId: item.packageId,
                            ),
                          );
                        } else if (item.dealId != null) {
                          _agencyPush(
                            context,
                            AgencyDealsScreen(repository: repository),
                          );
                        } else {
                          _agencyPush(
                            context,
                            AgencyOperationsScreen(repository: repository),
                          );
                        }
                      },
                    ),
                  ),
              ],
            ),
    ),
  );
}

class AgencySettingsScreen extends StatefulWidget {
  const AgencySettingsScreen({
    super.key,
    required this.repository,
    required this.appearance,
    required this.onAppearanceChanged,
  });
  final TravelAgencyRepository repository;
  final ThemeMode appearance;
  final ValueChanged<ThemeMode> onAppearanceChanged;
  @override
  State<AgencySettingsScreen> createState() => _AgencySettingsScreenState();
}

class _AgencySettingsScreenState extends State<AgencySettingsScreen> {
  late final _ownerName = TextEditingController(
    text: widget.repository.profile.ownerName,
  );
  late final _ownerPhone = TextEditingController(
    text: widget.repository.profile.ownerPhone,
  );
  late final _ownerEmail = TextEditingController(
    text: widget.repository.profile.ownerEmail,
  );
  late bool _bookingRequests =
      widget.repository.preferences['bookingRequests'] as bool? ?? true;
  late bool _departureReminders =
      widget.repository.preferences['departureReminders'] as bool? ?? true;
  late bool _campaignUpdates =
      widget.repository.preferences['campaignUpdates'] as bool? ?? false;

  @override
  void dispose() {
    _ownerName.dispose();
    _ownerPhone.dispose();
    _ownerEmail.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Account settings')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card.outlined(
          child: ListTile(
            leading: const Icon(Icons.palette_outlined),
            title: const Text('Appearance'),
            subtitle: Text(switch (widget.appearance) {
              ThemeMode.system => 'Use device setting',
              ThemeMode.light => 'Light theme',
              ThemeMode.dark => 'Dark theme',
            }),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              final selected = await showModalBottomSheet<ThemeMode>(
                context: context,
                builder: (context) => SafeArea(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final mode in ThemeMode.values)
                        ListTile(
                          title: Text(switch (mode) {
                            ThemeMode.system => 'Use device setting',
                            ThemeMode.light => 'Light',
                            ThemeMode.dark => 'Dark',
                          }),
                          trailing: widget.appearance == mode
                              ? const Icon(Icons.check)
                              : null,
                          onTap: () => Navigator.pop(context, mode),
                        ),
                    ],
                  ),
                ),
              );
              if (selected != null) widget.onAppearanceChanged(selected);
            },
          ),
        ),
        Card.outlined(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Owner account',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 6),
                Text(widget.repository.profile.name),
                const SizedBox(height: 12),
                TextField(
                  controller: _ownerName,
                  decoration: const InputDecoration(labelText: 'Display name'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _ownerPhone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Contact number',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _ownerEmail,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Contact email'),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () async {
                    if (!await _agencyPersist(
                      context,
                      () => widget.repository.updateOwnerDetails(
                        name: _ownerName.text,
                        phone: _ownerPhone.text,
                        email: _ownerEmail.text,
                      ),
                    ))
                      return;
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Account settings saved.')),
                    );
                  },
                  child: const Text('Save account'),
                ),
              ],
            ),
          ),
        ),
        Card.outlined(
          child: Column(
            children: [
              const ListTile(
                leading: Icon(Icons.notifications_active_outlined),
                title: Text('Notification preferences'),
              ),
              SwitchListTile(
                title: const Text('Booking requests'),
                value: _bookingRequests,
                onChanged: (value) async {
                  if (await _agencyPersist(
                        context,
                        () => widget.repository.savePreferences(
                          'bookingRequests',
                          value,
                        ),
                      ) &&
                      mounted)
                    setState(() => _bookingRequests = value);
                },
              ),
              SwitchListTile(
                title: const Text('Departure reminders'),
                value: _departureReminders,
                onChanged: (value) async {
                  if (await _agencyPersist(
                        context,
                        () => widget.repository.savePreferences(
                          'departureReminders',
                          value,
                        ),
                      ) &&
                      mounted)
                    setState(() => _departureReminders = value);
                },
              ),
              SwitchListTile(
                title: const Text('Campaign updates'),
                value: _campaignUpdates,
                onChanged: (value) async {
                  if (await _agencyPersist(
                        context,
                        () => widget.repository.savePreferences(
                          'campaignUpdates',
                          value,
                        ),
                      ) &&
                      mounted)
                    setState(() => _campaignUpdates = value);
                },
              ),
            ],
          ),
        ),
        Card.outlined(
          child: const ListTile(
            leading: Icon(Icons.policy_outlined),
            title: Text('Booking policy'),
            subtitle: Text(
              'Confirm traveler details and advance payment before departure.',
            ),
          ),
        ),
        Card.outlined(
          child: ListTile(
            leading: const Icon(Icons.account_balance_outlined),
            title: const Text('Walk-in payment details'),
            subtitle: const Text(
              'Bank account and payment QR for online advances',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _agencyPush(
              context,
              AgencyPaymentSettingsScreen(repository: widget.repository),
            ),
          ),
        ),
      ],
    ),
  );
}

class AgencyPaymentSettingsScreen extends StatefulWidget {
  const AgencyPaymentSettingsScreen({super.key, required this.repository});
  final TravelAgencyRepository repository;

  @override
  State<AgencyPaymentSettingsScreen> createState() =>
      _AgencyPaymentSettingsScreenState();
}

class _AgencyPaymentSettingsScreenState
    extends State<AgencyPaymentSettingsScreen> {
  late final _account = TextEditingController(
    text: widget.repository.profile.walkInAccount,
  );
  late String? _qr = widget.repository.profile.walkInBankQr;
  bool _picking = false;

  @override
  void dispose() {
    _account.dispose();
    super.dispose();
  }

  Future<void> _pickQr() async {
    setState(() => _picking = true);
    try {
      final image = await const SafarMethodChannel('safar/room_photos')
          .invokeMethod<String>('pickRoomPhoto');
      if (mounted && image != null) setState(() => _qr = image);
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open the photo picker.')),
        );
      }
    } on MissingPluginException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Photo selection is available on Android.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Walk-in payment details')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: colors.primaryContainer,
            child: const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'These details are shown to staff when they register an online payment for a walk-in traveler.',
              ),
            ),
          ),
          Card.outlined(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _account,
                    decoration: const InputDecoration(
                      labelText: 'Bank account or IBAN',
                      prefixIcon: Icon(Icons.account_balance_outlined),
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (_qr case final qr?)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(SafarCorners.control),
                      child: SafarPhoto(
                        qr,
                        height: 190,
                        fit: BoxFit.contain,
                        semanticLabel: 'Agency bank payment QR code',
                      ),
                    )
                  else
                    Container(
                      height: 136,
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(
                          SafarCorners.control,
                        ),
                        border: Border.all(color: colors.outlineVariant),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.qr_code_2_rounded,
                            size: 34,
                            color: colors.primary,
                          ),
                          const SizedBox(height: 5),
                          const Text('No payment QR uploaded'),
                        ],
                      ),
                    ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _picking ? null : _pickQr,
                    icon: _picking
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.qr_code_2_rounded),
                    label: const Text('Upload bank-issued QR'),
                  ),
                  if (_qr != null)
                    TextButton.icon(
                      onPressed: _picking
                          ? null
                          : () => setState(() => _qr = null),
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Remove QR'),
                    ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: _picking
                        ? null
                        : () async {
                            if (!await _agencyPersist(
                              context,
                              () => widget.repository.saveWalkInPaymentDetails(
                                _account.text,
                                _qr,
                              ),
                            ))
                              return;
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Payment details saved.'),
                              ),
                            );
                          },
                    icon: const Icon(Icons.save_outlined),
                    label: const Text('Save payment details'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AgencyProfileScreen extends StatefulWidget {
  const AgencyProfileScreen({
    super.key,
    required this.repository,
    required this.appearance,
    required this.onAppearanceChanged,
    required this.onSignOut,
  });
  final TravelAgencyRepository repository;
  final ThemeMode appearance;
  final ValueChanged<ThemeMode> onAppearanceChanged;
  final VoidCallback onSignOut;
  @override
  State<AgencyProfileScreen> createState() => _AgencyProfileScreenState();
}

class _AgencyProfileScreenState extends State<AgencyProfileScreen> {
  late final _name = TextEditingController(
    text: widget.repository.profile.name,
  );
  late final _phone = TextEditingController(
    text: widget.repository.profile.phone,
  );
  late final _email = TextEditingController(
    text: widget.repository.profile.email,
  );
  late final _address = TextEditingController(
    text: widget.repository.profile.address,
  );
  late final _description = TextEditingController(
    text: widget.repository.profile.description,
  );
  late final _areas = TextEditingController(
    text: widget.repository.profile.operatingAreas.join(', '),
  );
  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _address.dispose();
    _description.dispose();
    _areas.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.repository,
    builder: (context, _) => Scaffold(
      appBar: AppBar(title: const Text('Company profile')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          const ProviderContactPublicationCard(),
          Card.outlined(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                SizedBox(
                  height: 155,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      SafarPhoto(widget.repository.profile.coverImage),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: [Color(0xB0092D2E), Colors.transparent],
                          ),
                        ),
                      ),
                      const Positioned(
                        left: 14,
                        bottom: 13,
                        child: _AgencyProfileHeroTitle(),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(15, 14, 15, 10),
                  child: Row(
                    children: [
                      CircleAvatar(
                        child: Icon(
                          widget.repository.profile.verified
                              ? Icons.verified_outlined
                              : Icons.pending_outlined,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.repository.profile.name,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            Text(
                              widget.repository.profile.verified
                                  ? 'Verified Safar travel partner'
                                  : 'Verification pending',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _name,
                        decoration: const InputDecoration(
                          labelText: 'Agency name',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _address,
                        decoration: const InputDecoration(labelText: 'Address'),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Phone / WhatsApp',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(labelText: 'Email'),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _areas,
                        decoration: const InputDecoration(
                          labelText: 'Operating areas',
                          helperText: 'Separate areas with commas',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _description,
                        minLines: 2,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          labelText: 'Description',
                        ),
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () async {
                            if (!await _agencyPersist(
                              context,
                              () => widget.repository.updateProfile(
                                name: _name.text,
                                address: _address.text,
                                phone: _phone.text,
                                email: _email.text,
                                description: _description.text,
                                areas: _areas.text
                                    .split(',')
                                    .map((area) => area.trim())
                                    .where((area) => area.isNotEmpty)
                                    .toList(),
                              ),
                            ))
                              return;
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Agency profile updated.'),
                              ),
                            );
                          },
                          icon: const Icon(Icons.save_outlined),
                          label: const Text('Save profile'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card.outlined(
            child: ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: const Text('Account settings'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _agencyPush(
                context,
                AgencySettingsScreen(
                  repository: widget.repository,
                  appearance: widget.appearance,
                  onAppearanceChanged: widget.onAppearanceChanged,
                ),
              ),
            ),
          ),
          Card.outlined(
            child: ListTile(
              leading: const Icon(Icons.tune_outlined),
              title: const Text('Booking preferences'),
              subtitle: const Text(
                'Account, payment details and notifications',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _agencyPush(
                context,
                AgencySettingsScreen(
                  repository: widget.repository,
                  appearance: widget.appearance,
                  onAppearanceChanged: widget.onAppearanceChanged,
                ),
              ),
            ),
          ),
          Card.outlined(
            child: ListTile(
              leading: const Icon(Icons.logout_rounded),
              title: const Text('Sign out'),
              onTap: widget.onSignOut,
            ),
          ),
        ],
      ),
    ),
  );
}

class _AgencyProfileHeroTitle extends StatelessWidget {
  const _AgencyProfileHeroTitle();

  @override
  Widget build(BuildContext context) => Text(
    'Travel agency profile',
    style: Theme.of(context).textTheme.titleLarge?.copyWith(
      color: Colors.white,
      fontWeight: FontWeight.w800,
      shadows: const [Shadow(color: Colors.black54, blurRadius: 8)],
    ),
  );
}

class AgencyWalkInScreen extends StatefulWidget {
  const AgencyWalkInScreen({super.key, required this.repository});
  final TravelAgencyRepository repository;
  @override
  State<AgencyWalkInScreen> createState() => _AgencyWalkInScreenState();
}

class _AgencyWalkInScreenState extends State<AgencyWalkInScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _paymentReference = TextEditingController();
  String? _packageId;
  String? _dealId;
  int _people = 1;
  String _paymentMethod = 'Cash';
  bool _advanceReceived = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _paymentReference.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final type = Theme.of(context).textTheme;
    final eligiblePackages = widget.repository.packages
        .where(
          (p) =>
              p.id == _packageId ||
              (p.status == AgencyPackageStatus.published &&
                  p.start.isAfter(DateTime.now()) &&
                  widget.repository.seatsReserved(p.id) < p.capacity),
        )
        .toList();
    final selectedPackage = _packageId == null
        ? null
        : widget.repository.package(_packageId!);
    final remainingSeats = selectedPackage == null
        ? 0
        : (selectedPackage.capacity -
                  widget.repository.seatsReserved(selectedPackage.id))
              .clamp(0, selectedPackage.capacity);
    final maxTravelers = remainingSeats.clamp(1, 12);
    final selectedDeal = _dealId == null
        ? null
        : widget.repository.deal(_dealId!);
    final savings = selectedPackage == null || selectedDeal == null
        ? 0
        : widget.repository.dealSavings(selectedDeal, selectedPackage, _people);
    final total = selectedPackage == null
        ? 0
        : (selectedPackage.price * _people - savings).clamp(0, 1 << 31);
    final hasOnlineDetails =
        widget.repository.profile.walkInAccount.isNotEmpty ||
        widget.repository.profile.walkInBankQr != null;

    return Scaffold(
      appBar: AppBar(title: const Text('Register walk-in booking')),
      body: Form(
        key: _form,
        onChanged: () {
          if (_advanceReceived) setState(() => _advanceReceived = false);
        },
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Card(
              color: colors.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: colors.onPrimaryContainer.withValues(
                        alpha: .1,
                      ),
                      foregroundColor: colors.onPrimaryContainer,
                      child: const Icon(Icons.person_add_alt_1_outlined),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'In-person traveler',
                            style: type.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colors.onPrimaryContainer,
                            ),
                          ),
                          Text(
                            'Record traveler details, select a trip, and verify the advance payment.',
                            style: type.bodySmall?.copyWith(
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
            _agencyFormPanel(
              context,
              'Traveler details',
              'Enter the lead traveler’s contact information.',
              Icons.person_outline_rounded,
              [
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Traveler name',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter traveler name'
                      : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Contact number',
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                  validator: (value) => value == null || value.trim().length < 7
                      ? 'Enter a valid phone number'
                      : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email (optional)',
                    prefixIcon: Icon(Icons.mail_outline),
                  ),
                  validator: (value) {
                    final email = (value ?? '').trim();
                    return email.isEmpty ||
                            RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                .hasMatch(email)
                        ? null
                        : 'Enter a valid email';
                  },
                ),
              ],
            ),
            _agencyFormPanel(
              context,
              'Trip & package',
              'Choose an available published journey and group size.',
              Icons.route_outlined,
              [
                if (eligiblePackages.isEmpty)
                  const _AgencyEmpty(
                    icon: Icons.event_busy_outlined,
                    title: 'No trips with seats available',
                    subtitle:
                        'Publish a package or check existing reservations.',
                  ),
                DropdownButtonFormField<String>(
                  initialValue: eligiblePackages.any((p) => p.id == _packageId)
                      ? _packageId
                      : null,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Select trip package',
                    prefixIcon: Icon(Icons.luggage_outlined),
                  ),
                  items: [
                    for (final package in eligiblePackages)
                      DropdownMenuItem(
                        value: package.id,
                        child: Text(
                          '${package.title} · Rs ${_agencyMoney(package.price)} / traveler',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: eligiblePackages.isEmpty
                      ? null
                      : (value) => setState(() {
                          _packageId = value;
                          _dealId = null;
                          _people = 1;
                          _advanceReceived = false;
                        }),
                  validator: (value) =>
                      value == null ? 'Select an available package' : null,
                ),
                if (selectedPackage != null) ...[
                  const SizedBox(height: 10),
                  Card.outlined(
                    color: colors.surfaceContainerLow,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: [
                          _agencyDetailRow(
                            context,
                            Icons.flight_takeoff_outlined,
                            'Departure',
                            _agencyDate(selectedPackage.start),
                          ),
                          _agencyDetailRow(
                            context,
                            Icons.flight_land_outlined,
                            'Return',
                            _agencyDate(selectedPackage.end),
                          ),
                          _agencyDetailRow(
                            context,
                            Icons.event_seat_outlined,
                            'Seats remaining',
                            '$remainingSeats of ${selectedPackage.capacity}',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 9),
                  DropdownButtonFormField<int>(
                    initialValue: _people <= maxTravelers ? _people : 1,
                    decoration: const InputDecoration(
                      labelText: 'Number of travelers',
                      prefixIcon: Icon(Icons.groups_outlined),
                    ),
                    items: [
                      for (var count = 1; count <= maxTravelers; count++)
                        DropdownMenuItem(
                          value: count,
                          child: Text(
                            '$count ${count == 1 ? 'traveler' : 'travelers'}',
                          ),
                        ),
                    ],
                    onChanged: (value) => setState(() {
                      _people = value ?? 1;
                      _advanceReceived = false;
                      if (!widget.repository
                          .eligibleDeals(selectedPackage, _people)
                          .any((deal) => deal.id == _dealId)) {
                        _dealId = null;
                      }
                    }),
                  ),
                  const SizedBox(height: 9),
                  DropdownButtonFormField<String>(
                    initialValue: _dealId ?? '',
                    decoration: const InputDecoration(
                      labelText: 'Eligible deal (optional)',
                      prefixIcon: Icon(Icons.local_offer_outlined),
                    ),
                    items: [
                      const DropdownMenuItem(value: '', child: Text('No deal')),
                      for (final deal in widget.repository.eligibleDeals(
                        selectedPackage,
                        _people,
                      ))
                        DropdownMenuItem(
                          value: deal.id,
                          child: Text(
                            '${deal.title} · ${deal.discountType == AgencyDealDiscount.percent ? '${deal.discountValue}% off' : 'Rs ${_agencyMoney(deal.discountValue)} off / traveler'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) => setState(() {
                      _dealId = value == null || value.isEmpty ? null : value;
                      _advanceReceived = false;
                    }),
                  ),
                ],
              ],
            ),
            _agencyFormPanel(
              context,
              'Payment',
              'Record the advance received for this walk-in booking.',
              Icons.payments_outlined,
              [
                DropdownButtonFormField<String>(
                  initialValue: _paymentMethod,
                  decoration: const InputDecoration(
                    labelText: 'Payment method',
                    prefixIcon: Icon(Icons.account_balance_wallet_outlined),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                    DropdownMenuItem(value: 'Online', child: Text('Online')),
                  ],
                  onChanged: (value) => setState(() {
                    _paymentMethod = value ?? 'Cash';
                    _advanceReceived = false;
                  }),
                ),
                if (_paymentMethod == 'Online') ...[
                  const SizedBox(height: 10),
                  if (widget.repository.profile.walkInBankQr case final qr?)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(SafarCorners.control),
                      child: SafarPhoto(
                        qr,
                        height: 154,
                        fit: BoxFit.contain,
                        semanticLabel: 'Agency bank payment QR code',
                      ),
                    ),
                  if (widget.repository.profile.walkInAccount.isNotEmpty)
                    Card.outlined(
                      color: colors.surfaceContainerLow,
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                        ),
                        leading: const Icon(Icons.account_balance_outlined),
                        title: const Text('Agency bank account / IBAN'),
                        subtitle: SelectableText(
                          widget.repository.profile.walkInAccount,
                        ),
                      ),
                    ),
                  if (!hasOnlineDetails)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Add the agency bank account or payment QR in Account settings before accepting online advances.',
                          style: type.bodySmall?.copyWith(color: colors.error),
                        ),
                        TextButton.icon(
                          onPressed: _openPaymentSettings,
                          icon: const Icon(Icons.settings_outlined),
                          label: const Text('Set up payment details'),
                        ),
                      ],
                    ),
                  TextFormField(
                    controller: _paymentReference,
                    decoration: const InputDecoration(
                      labelText: 'Transfer reference',
                      prefixIcon: Icon(Icons.receipt_long_outlined),
                    ),
                    validator: (value) =>
                        _paymentMethod == 'Online' &&
                            (value ?? '').trim().isEmpty
                        ? 'Enter the transfer reference'
                        : null,
                  ),
                ],
                const SizedBox(height: 10),
                Card.outlined(
                  color: colors.surfaceContainerLow,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        _agencyDetailRow(
                          context,
                          Icons.receipt_long_outlined,
                          'Subtotal',
                          selectedPackage == null
                              ? 'Rs 0'
                              : 'Rs ${_agencyMoney(selectedPackage.price * _people)}',
                        ),
                        if (savings > 0)
                          _agencyDetailRow(
                            context,
                            Icons.local_offer_outlined,
                            'Deal savings',
                            '− Rs ${_agencyMoney(savings)}',
                          ),
                        const Divider(height: 18),
                        _agencyDetailRow(
                          context,
                          Icons.payments_outlined,
                          'Booking total',
                          'Rs ${_agencyMoney(total)}',
                        ),
                      ],
                    ),
                  ),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _advanceReceived,
                  onChanged: (value) =>
                      setState(() => _advanceReceived = value ?? false),
                  title: const Text('Advance payment received / verified'),
                  subtitle: Text(
                    _paymentMethod == 'Cash'
                        ? 'Confirm that the cash advance was received.'
                        : 'Confirm the online transfer before registering.',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            FilledButton.icon(
              onPressed: _registering ? null : _register,
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Register walk-in booking'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openPaymentSettings() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) =>
            AgencyPaymentSettingsScreen(repository: widget.repository),
      ),
    );
    if (mounted) setState(() {});
  }

  final _walkInReference = 'TA-${DateTime.now().microsecondsSinceEpoch}';
  bool _registering = false;
  Future<void> _register() async {
    if (_registering) return;
    if (!_form.currentState!.validate()) return;
    if (!_advanceReceived) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Confirm that the advance payment has been received.'),
        ),
      );
      return;
    }
    if (_paymentMethod == 'Online' &&
        widget.repository.profile.walkInAccount.isEmpty &&
        widget.repository.profile.walkInBankQr == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Add agency bank details before accepting online payment.',
          ),
        ),
      );
      return;
    }
    AgencyBooking? booking;
    setState(() => _registering = true);
    final ok = await _agencyPersist(context, () async {
      booking = await widget.repository.registerWalkIn(
        bookingId: _walkInReference,
        packageId: _packageId!,
        customer: _name.text,
        phone: _phone.text,
        email: _email.text,
        travelers: _people,
        paymentMethod: _paymentMethod,
        paymentReference: _paymentReference.text,
        advanceReceived: _advanceReceived,
        dealId: _dealId,
      );
    });
    if (!mounted) return;
    setState(() => _registering = false);
    if (!ok) return;
    if (booking == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'The group may exceed remaining seats, or the selected deal is no longer eligible.',
          ),
        ),
      );
      return;
    }
    Navigator.of(context).pushReplacement<void, void>(
      MaterialPageRoute<void>(
        builder: (_) => AgencyWalkInReceipt(
          repository: widget.repository,
          bookingId: booking!.id,
        ),
      ),
    );
  }
}

class AgencyWalkInReceipt extends StatefulWidget {
  const AgencyWalkInReceipt({
    super.key,
    required this.repository,
    required this.bookingId,
  });

  final TravelAgencyRepository repository;
  final String bookingId;

  @override
  State<AgencyWalkInReceipt> createState() => _AgencyWalkInReceiptState();
}

class _AgencyWalkInReceiptState extends State<AgencyWalkInReceipt> {
  static const _downloadChannel = SafarMethodChannel('safar/rental_slip');
  bool _downloading = false;

  Future<void> _download(AgencyBooking booking, AgencyPackage package) async {
    if (_downloading) return;
    setState(() => _downloading = true);
    try {
      final qrData = await QrPainter(
        data: 'SAFAR-AGENCY:${booking.id}',
        version: QrVersions.auto,
        gapless: true,
        eyeStyle: const QrEyeStyle(color: Colors.black),
        dataModuleStyle: const QrDataModuleStyle(color: Colors.black),
      ).toImageData(240, format: ui.ImageByteFormat.png);
      final path = await _downloadChannel.invokeMethod<String>(
        'downloadAgencyPdf',
        {
          'agency': widget.repository.profile.name,
          'agencyPhone': widget.repository.profile.phone,
          'bookingId': booking.id,
          'customer': booking.customer,
          'phone': booking.phone,
          'email': booking.email,
          'package': package.title,
          'destination': package.destination,
          'departure': _agencyDate(package.start),
          'returnDate': _agencyDate(package.end),
          'duration': package.durationDays,
          'travelers': booking.travelers,
          'unitPrice': package.price,
          'subtotal': package.price * booking.travelers,
          'discount': booking.discountAmount,
          'total': booking.amount,
          'paymentMethod': booking.paymentMethod,
          'paymentReference': booking.paymentReference,
          'paymentStatus': booking.paymentStatus,
          if (qrData != null)
            'qrPng': qrData.buffer.asUint8List(
              qrData.offsetInBytes,
              qrData.lengthInBytes,
            ),
          'deal': booking.dealId == null
              ? ''
              : widget.repository.deal(booking.dealId!)?.title ?? '',
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Booking slip saved to Downloads${path == null || path.isEmpty ? '' : ': $path'}',
          ),
        ),
      );
    } on PlatformException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error.message ?? 'Could not create the booking slip.',
            ),
          ),
        );
      }
    } on MissingPluginException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('PDF download is unavailable on this platform.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.repository,
    builder: (context, _) {
      final booking = widget.repository.booking(widget.bookingId);
      final colors = Theme.of(context).colorScheme;
      final type = Theme.of(context).textTheme;
      if (booking == null) {
        return const Scaffold(
          appBar: null,
          body: Center(child: Text('Booking slip could not be found.')),
        );
      }
      final package =
          booking.packageSnapshot ??
          widget.repository.package(booking.packageId);
      if (package == null) {
        return const Scaffold(
          body: Center(child: Text('The booked package could not be found.')),
        );
      }
      final subtotal = package.price * booking.travelers;
      final dealName = booking.dealId == null
          ? null
          : widget.repository.deal(booking.dealId!)?.title;
      return Scaffold(
        appBar: AppBar(title: const Text('Booking receipt')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(SafarCorners.feature),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    colors.primary,
                    colors.primary.withValues(alpha: .78),
                  ],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.explore_rounded, color: Colors.white),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          widget.repository.profile.name,
                          style: type.titleMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const Icon(Icons.verified_rounded, color: Colors.white70),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'WALK-IN TRIP BOOKING',
                    style: type.labelMedium?.copyWith(
                      color: Colors.white70,
                      letterSpacing: 1.3,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    'Booking receipt',
                    style: type.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SelectableText(
                    'Booking ID  ${booking.id}',
                    style: type.bodyMedium?.copyWith(color: Colors.white),
                  ),
                ],
              ),
            ),
            _agencyReceiptSection(
              context,
              'Traveler',
              Icons.person_outline_rounded,
              [
                _agencyReceiptRow(context, 'Name', booking.customer),
                _agencyReceiptRow(context, 'Contact', booking.phone),
                if (booking.email.isNotEmpty)
                  _agencyReceiptRow(context, 'Email', booking.email),
                _agencyReceiptRow(context, 'Travelers', '${booking.travelers}'),
              ],
            ),
            _agencyReceiptSection(
              context,
              'Trip details',
              Icons.luggage_outlined,
              [
                _agencyReceiptRow(context, 'Package', package.title),
                _agencyReceiptRow(context, 'Destination', package.destination),
                _agencyReceiptRow(
                  context,
                  'Departure',
                  _agencyDate(package.start),
                ),
                _agencyReceiptRow(context, 'Return', _agencyDate(package.end)),
                _agencyReceiptRow(
                  context,
                  'Duration',
                  '${package.durationDays} days',
                ),
              ],
            ),
            _agencyReceiptSection(
              context,
              'Payment summary',
              Icons.receipt_long_outlined,
              [
                _agencyReceiptRow(
                  context,
                  'Price / traveler',
                  'Rs ${_agencyMoney(package.price)}',
                ),
                _agencyReceiptRow(
                  context,
                  'Subtotal',
                  'Rs ${_agencyMoney(subtotal)}',
                ),
                if (booking.discountAmount > 0) ...[
                  _agencyReceiptRow(
                    context,
                    'Deal applied',
                    dealName ?? 'Travel deal',
                  ),
                  _agencyReceiptRow(
                    context,
                    'Savings',
                    '− Rs ${_agencyMoney(booking.discountAmount)}',
                  ),
                ],
                const Divider(height: 18),
                _agencyReceiptRow(
                  context,
                  'Grand total',
                  'Rs ${_agencyMoney(booking.amount)}',
                  strong: true,
                ),
                _agencyReceiptRow(
                  context,
                  'Payment',
                  '${booking.paymentMethod} · ${booking.paymentStatus}',
                ),
                if (booking.paymentReference.isNotEmpty)
                  _agencyReceiptRow(
                    context,
                    'Transfer reference',
                    booking.paymentReference,
                  ),
              ],
            ),
            Card.outlined(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.qr_code_2_rounded, color: colors.primary),
                        const SizedBox(width: 8),
                        Text(
                          'Booking QR code',
                          style: type.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    QrImageView(
                      data: 'SAFAR-AGENCY:${booking.id}',
                      size: 184,
                      backgroundColor: Colors.white,
                      semanticsLabel: 'Travel agency booking QR code',
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Scan or provide this code to look up the booking.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Thank you for booking with ${widget.repository.profile.name}. Keep this receipt for your records.',
              textAlign: TextAlign.center,
              style: type.bodySmall?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(16, 8, 16, 14),
          child: FilledButton.icon(
            onPressed: _downloading ? null : () => _download(booking, package),
            icon: _downloading
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download_rounded),
            label: Text(
              _downloading ? 'Preparing PDF…' : 'Download booking slip',
            ),
          ),
        ),
      );
    },
  );
}

Widget _agencyReceiptSection(
  BuildContext context,
  String title,
  IconData icon,
  List<Widget> children,
) => Card(
  margin: const EdgeInsets.only(bottom: 12),
  child: Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary, size: 20),
            const SizedBox(width: 9),
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...children,
      ],
    ),
  ),
);

Widget _agencyReceiptRow(
  BuildContext context,
  String label,
  String value, {
  bool strong = false,
}) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 4),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        flex: 4,
        child: Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontWeight: strong ? FontWeight.w700 : null,
          ),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        flex: 5,
        child: Text(
          value,
          textAlign: TextAlign.end,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
            color: strong ? Theme.of(context).colorScheme.primary : null,
          ),
        ),
      ),
    ],
  ),
);

class _AgencyEmpty extends StatelessWidget {
  const _AgencyEmpty({
    required this.icon,
    required this.title,
    required this.subtitle,
  });
  final IconData icon;
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Card.outlined(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: Theme.of(context).colorScheme.primaryContainer,
            child: Icon(icon, color: Theme.of(context).colorScheme.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
