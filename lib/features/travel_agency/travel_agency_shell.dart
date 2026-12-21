import '../../core/widgets/safar_adaptive_scaffold.dart';

import 'package:flutter/material.dart';

import '../../core/widgets/safar_logo.dart';
import 'travel_agency_dashboard.dart';
import 'travel_agency_deals.dart';
import 'travel_agency_analytics.dart';
import 'travel_agency_models.dart';
import 'travel_agency_repository.dart';
import 'travel_agency_screens.dart' hide AgencyDashboard;

enum _AgencyTab {
  dashboard('Dashboard', Icons.dashboard_outlined),
  packages('Packages', Icons.luggage_outlined),
  bookings('Bookings', Icons.event_note_outlined),
  deals('Deals', Icons.local_offer_outlined),
  more('More', Icons.more_horiz);

  const _AgencyTab(this.label, this.icon);
  final String label;
  final IconData icon;
}

class TravelAgencyShell extends StatefulWidget {
  const TravelAgencyShell({
    super.key,
    required this.repository,
    required this.onSignOut,
    required this.onSwitchToTraveler,
    required this.appearance,
    required this.onAppearanceChanged,
  });

  final TravelAgencyRepository repository;
  final VoidCallback onSignOut;
  final VoidCallback onSwitchToTraveler;
  final ThemeMode appearance;
  final ValueChanged<ThemeMode> onAppearanceChanged;

  @override
  State<TravelAgencyShell> createState() => _TravelAgencyShellState();
}

class _TravelAgencyShellState extends State<TravelAgencyShell> {
  _AgencyTab _tab = _AgencyTab.dashboard;
  AgencyPackageStatus? _packageFilter;
  bool _upcomingPackagesOnly = false;
  int _packageNavigationVersion = 0;
  AgencyBookingStatus? _bookingFilter;
  int _bookingNavigationVersion = 0;

  void _open(Widget page) =>
      Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _tab == _AgencyTab.dashboard,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop && _tab != _AgencyTab.dashboard) {
        setState(() => _tab = _AgencyTab.dashboard);
      }
    },
    child: SafarAdaptiveScaffold(
      workspace: "Travel Agency",
      appBar: AppBar(
        title: _tab == _AgencyTab.dashboard
            ? const SafarBrandCircle(size: 42, color: Color(0xFF0B3F46))
            : Text(_tab.label),
        actions: _tab == _AgencyTab.dashboard
            ? [
                ListenableBuilder(
                  listenable: widget.repository,
                  builder: (context, _) => IconButton(
                    tooltip: 'Notifications',
                    onPressed: () => _open(
                      AgencyNotificationsScreen(repository: widget.repository),
                    ),
                    icon: Badge.count(
                      count: widget.repository.unreadNotifications,
                      isLabelVisible: widget.repository.unreadNotifications > 0,
                      child: const Icon(Icons.notifications_none_rounded),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Agency profile',
                  onPressed: () => _open(_profile()),
                  icon: const Icon(Icons.account_circle_outlined),
                ),
              ]
            : null,
      ),
      body: IndexedStack(
        index: _tab.index,
        children: [
          AgencyDashboard(
            repository: widget.repository,
            onNavigate: (index) =>
                setState(() => _tab = _AgencyTab.values[index]),
            onBookings: () => setState(() {
              _tab = _AgencyTab.bookings;
              _bookingFilter = null;
              _bookingNavigationVersion++;
            }),
            onPackages: () => setState(() {
              _tab = _AgencyTab.packages;
              _packageFilter = null;
              _upcomingPackagesOnly = false;
              _packageNavigationVersion++;
            }),
            onPackageDetails: (package) => _open(
              AgencyPackageDetails(
                repository: widget.repository,
                packageId: package.id,
              ),
            ),
            onDeparture: (package) => _open(
              AgencyOperationsScreen(
                repository: widget.repository,
                packageId: package.id,
              ),
            ),
            onWalkIn: () =>
                _open(AgencyWalkInScreen(repository: widget.repository)),
            onActivity: () =>
                _open(AgencyNotificationsScreen(repository: widget.repository)),
            onPackageFilter: (filter) => setState(() {
              _tab = _AgencyTab.packages;
              _packageFilter = filter;
              _upcomingPackagesOnly = false;
              _packageNavigationVersion++;
            }),
            onUpcomingPackages: () => setState(() {
              _tab = _AgencyTab.packages;
              _packageFilter = AgencyPackageStatus.published;
              _upcomingPackagesOnly = true;
              _packageNavigationVersion++;
            }),
            onOperations: () =>
                _open(AgencyOperationsScreen(repository: widget.repository)),
            onBookingFilter: (filter) => setState(() {
              _tab = _AgencyTab.bookings;
              _bookingFilter = filter;
              _bookingNavigationVersion++;
            }),
            onAnalytics: () =>
                _open(AgencyAnalyticsScreen(repository: widget.repository)),
          ),
          AgencyPackagesScreen(
            key: ValueKey('packages-$_packageNavigationVersion'),
            repository: widget.repository,
            initialFilter: _packageFilter,
            upcomingOnly: _upcomingPackagesOnly,
          ),
          AgencyBookingsScreen(
            key: ValueKey('bookings-$_bookingNavigationVersion'),
            repository: widget.repository,
            initialFilter: _bookingFilter,
          ),
          AgencyDealsScreen(repository: widget.repository),
          _morePanel(context),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab.index,
        onDestinationSelected: (index) =>
            setState(() => _tab = _AgencyTab.values[index]),
        destinations: [
          for (final tab in _AgencyTab.values)
            NavigationDestination(icon: Icon(tab.icon), label: tab.label),
        ],
      ),
    ),
  );

  AgencyProfileScreen _profile() => AgencyProfileScreen(
    repository: widget.repository,
    appearance: widget.appearance,
    onAppearanceChanged: widget.onAppearanceChanged,
    onSignOut: widget.onSignOut,
  );

  Widget _morePanel(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Text('Business tools', style: Theme.of(context).textTheme.headlineSmall),
      Text(
        'Manage the details behind your travel business.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      const SizedBox(height: 12),
      _moreTile(
        context,
        Icons.local_offer_outlined,
        'Promotions & campaigns',
        'Manage traveler offers',
        () => setState(() => _tab = _AgencyTab.deals),
      ),
      _moreTile(
        context,
        Icons.insights_outlined,
        'Business analytics',
        'Revenue, bookings and trips',
        () => _open(AgencyAnalyticsScreen(repository: widget.repository)),
      ),
      _moreTile(
        context,
        Icons.notifications_none_outlined,
        'Notifications',
        '${widget.repository.unreadNotifications} unread updates',
        () => _open(AgencyNotificationsScreen(repository: widget.repository)),
      ),
      _moreTile(
        context,
        Icons.business_outlined,
        'Company profile',
        'Contact details and travel destinations',
        () => _open(_profile()),
      ),
      _moreTile(
        context,
        Icons.settings_outlined,
        'Account settings',
        'Account, payments and preferences',
        () => _open(
          AgencySettingsScreen(
            repository: widget.repository,
            appearance: widget.appearance,
            onAppearanceChanged: widget.onAppearanceChanged,
          ),
        ),
      ),
      _moreTile(
        context,
        Icons.person_add_alt_1_outlined,
        'Register walk-in trip',
        'Create an in-person trip booking',
        () => _open(AgencyWalkInScreen(repository: widget.repository)),
      ),
      const Divider(height: 28),
      Card.outlined(
        child: ListTile(
          leading: const Icon(Icons.swap_horiz),
          title: const Text('Switch to Traveler (demo)'),
          onTap: widget.onSwitchToTraveler,
        ),
      ),
      OutlinedButton.icon(
        onPressed: widget.onSignOut,
        icon: const Icon(Icons.logout),
        label: const Text('Sign out'),
      ),
    ],
  );

  Widget _moreTile(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap,
  ) => Card.outlined(
    margin: const EdgeInsets.only(bottom: 8),
    child: ListTile(
      leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    ),
  );
}
