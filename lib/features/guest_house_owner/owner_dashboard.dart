import 'package:flutter/material.dart';

import '../../core/theme/safar_theme.dart';
import 'owner_demo_data.dart';
import 'property_deal.dart';

enum OwnerDashboardAction {
  bookings,
  rooms,
  deals,
  addRoom,
  walkIn,
  scan,
  calendar,
  analytics,
  notifications,
}

class OwnerDashboard extends StatelessWidget {
  const OwnerDashboard({super.key, required this.data, required this.onAction});

  final OwnerDashboardData data;
  final ValueChanged<OwnerDashboardAction> onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final format = MaterialLocalizations.of(context);
    final metrics = [
      (
        'Check-ins today',
        '${data.arrivals.length}',
        Icons.login,
        colors.primary,
        OwnerDashboardAction.bookings,
      ),
      (
        'Check-outs today',
        '${data.departures.length}',
        Icons.logout,
        safarCoral,
        OwnerDashboardAction.bookings,
      ),
      (
        'Rooms available',
        '${data.availableUnits}',
        Icons.bed_outlined,
        colors.primary,
        OwnerDashboardAction.rooms,
      ),
      (
        'Overdue stays',
        '${data.overdue.length}',
        Icons.schedule,
        colors.error,
        OwnerDashboardAction.bookings,
      ),
    ];
    final inventory = [
      ('Available', data.availableUnits, colors.primary),
      ('Occupied', data.occupiedUnits, colors.tertiary),
      ('Reserved', data.reservedUnits, colors.secondary),
      ('Maintenance', data.maintenanceUnits, safarCoral),
      if (data.inactiveUnits > 0)
        ('Inactive', data.inactiveUnits, colors.outline),
    ];
    final alerts = [
      if (data.pending.isNotEmpty)
        (
          Icons.pending_actions,
          '${data.pending.length} pending requests',
          'Review incoming booking requests',
          OwnerDashboardAction.bookings,
        ),
      if (data.overdue.isNotEmpty)
        (
          Icons.schedule,
          '${data.overdue.length} overdue stays',
          'These rooms are still occupied',
          OwnerDashboardAction.bookings,
        ),
      if (data.arrivals.isNotEmpty)
        (
          Icons.login,
          '${data.arrivals.length} arrivals today',
          'View scheduled arrivals',
          OwnerDashboardAction.bookings,
        ),
      if (data.departures.isNotEmpty)
        (
          Icons.logout,
          '${data.departures.length} departures today',
          'View scheduled check-outs',
          OwnerDashboardAction.bookings,
        ),
      if (data.maintenanceUnits > 0)
        (
          Icons.build_outlined,
          '${data.maintenanceUnits} rooms under maintenance',
          'Check room inventory',
          OwnerDashboardAction.rooms,
        ),
      if (data.expiringCampaigns > 0)
        (
          Icons.local_offer_outlined,
          '${data.expiringCampaigns} campaigns ending soon',
          'Review active deals',
          OwnerDashboardAction.deals,
        ),
      if (data.roomTypeConflicts > 0)
        (
          Icons.warning_amber,
          '${data.roomTypeConflicts} room types over capacity',
          'Review overlapping reservations',
          OwnerDashboardAction.rooms,
        ),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Text(
          'Guest House Dashboard',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(format.formatFullDate(data.now), style: theme.textTheme.bodySmall),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(
            alignment: Alignment.bottomLeft,
            children: [
              Image.asset(
                'assets/images/${data.property.profile.cover}.jpg',
                width: double.infinity,
                height: 164,
                fit: BoxFit.cover,
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(12, 24, 12, 12),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black87],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data.property.profile.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        _bannerBadge(
                          Icons.verified_outlined,
                          'Verified demo property',
                        ),
                        _bannerBadge(
                          Icons.star_rounded,
                          '${data.rating.toStringAsFixed(1)} (${DemoProperty.guestRatings.length} ratings)',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) => Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (label, value, icon, tint, action) in metrics)
                SizedBox(
                  width: (constraints.maxWidth - 8) / 2,
                  child: _MetricCard(
                    label: label,
                    value: value,
                    icon: icon,
                    tint: tint,
                    onTap: () => onAction(action),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _section(context, 'Room inventory', [
          Text(
            '${data.totalUnits} total rooms',
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 9,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (_, count, color) in inventory)
                    if (count > 0)
                      Expanded(
                        flex: count,
                        child: ColoredBox(color: color),
                      ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 5,
            children: [
              for (final (label, count, color) in inventory)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.circle, size: 9, color: color),
                    const SizedBox(width: 4),
                    Text('$label $count', style: theme.textTheme.labelMedium),
                  ],
                ),
            ],
          ),
        ]),
        const SizedBox(height: 16),
        _section(context, 'Quick Stats', [
          Text(
            'Revenue and bookings this month',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              _quickStat(
                context,
                '${data.occupancyPercent}%',
                'Occupancy today',
              ),
              _quickStat(
                context,
                'Rs. ${_amount(data.monthlyRevenue)}',
                'Demo revenue',
              ),
              _quickStat(context, '${data.monthlyBookings}', 'Bookings'),
            ],
          ),
          TextButton(
            onPressed: () => onAction(OwnerDashboardAction.analytics),
            child: const Text('View analytics'),
          ),
        ]),
        const SizedBox(height: 16),
        _section(context, 'Alerts & Actions', [
          if (alerts.isEmpty) const Text('No operational alerts.'),
          for (final (icon, title, subtitle, action) in alerts)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(icon, color: colors.primary),
              title: Text(title),
              subtitle: Text(subtitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => onAction(action),
            ),
          const Divider(),
          Wrap(
            spacing: 6,
            children: [
              for (final (icon, text, action) in const [
                (Icons.add, 'Add Room', OwnerDashboardAction.addRoom),
                (
                  Icons.person_add_alt,
                  'Register Walk-in',
                  OwnerDashboardAction.walkIn,
                ),
                (
                  Icons.qr_code_scanner,
                  'Scan Booking QR',
                  OwnerDashboardAction.scan,
                ),
                (
                  Icons.sell_outlined,
                  'Create Deal',
                  OwnerDashboardAction.deals,
                ),
                (
                  Icons.calendar_month_outlined,
                  'Reservation Calendar',
                  OwnerDashboardAction.calendar,
                ),
              ])
                OutlinedButton.icon(
                  icon: Icon(icon, size: 16),
                  label: Text(text),
                  onPressed: () => onAction(action),
                ),
            ],
          ),
        ]),
        const SizedBox(height: 16),
        _section(context, 'Active campaigns', [
          if (data.activeCampaigns.isEmpty) const Text('No active campaigns.'),
          for (final deal in data.activeCampaigns)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.local_offer_outlined),
              title: Text(
                '${deal.title} · ${deal.value}${deal.kind == DealDiscount.percent ? '% off' : ' PKR off'}',
              ),
              subtitle: Text('Ends ${format.formatMediumDate(deal.end)}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => onAction(OwnerDashboardAction.deals),
            ),
        ]),
        const SizedBox(height: 16),
        _section(context, 'Recent activity', [
          if (data.activity.isEmpty) const Text('No recent booking activity.'),
          for (final event in data.activity)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(event.label),
              subtitle: Text(format.formatShortDate(event.date)),
            ),
        ]),
      ],
    );
  }

  Widget _bannerBadge(IconData icon, String label) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.black54,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 13),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(color: Colors.white, fontSize: 11),
          ),
        ],
      ),
    ),
  );

  Widget _quickStat(BuildContext context, String value, String label) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        value,
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(fontWeight: FontWeight.w800),
      ),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ],
  );

  Widget _section(BuildContext context, String title, List<Widget> children) =>
      Card.outlined(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              ...children,
            ],
          ),
        ),
      );

  String _amount(int value) => value.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.tint,
    required this.onTap,
  });
  final String label;
  final String value;
  final IconData icon;
  final Color tint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card.outlined(
    margin: EdgeInsets.zero,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            CircleAvatar(
              radius: 15,
              backgroundColor: tint.withValues(alpha: .13),
              child: Icon(icon, size: 16, color: tint),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  Text(label, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
