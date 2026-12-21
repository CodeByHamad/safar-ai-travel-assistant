import '../../core/widgets/safar_adaptive_scaffold.dart';

import 'package:flutter/material.dart';

import '../../core/widgets/safar_logo.dart';
import 'rental_company_dashboard.dart';
import 'rental_company_models.dart';
import 'rental_company_repository.dart';
import 'rental_company_screens.dart';

enum _RentalTab {
  dashboard('Dashboard', Icons.dashboard_outlined),
  fleet('Fleet', Icons.directions_car_outlined),
  bookings('Bookings', Icons.event_note_outlined),
  operations('Operations', Icons.route_outlined),
  more('More', Icons.more_horiz);

  const _RentalTab(this.label, this.icon);
  final String label;
  final IconData icon;
}

class RentalCompanyShell extends StatefulWidget {
  const RentalCompanyShell({
    super.key,
    required this.repository,
    required this.onSignOut,
    required this.onSwitchToTraveler,
    this.appearance = ThemeMode.system,
    this.onAppearanceChanged,
  });
  final RentalCompanyRepository repository;
  final VoidCallback onSignOut;
  final VoidCallback onSwitchToTraveler;
  final ThemeMode appearance;
  final ValueChanged<ThemeMode>? onAppearanceChanged;
  @override
  State<RentalCompanyShell> createState() => _RentalCompanyShellState();
}

class _RentalCompanyShellState extends State<RentalCompanyShell> {
  _RentalTab _tab = _RentalTab.dashboard;
  String _fleetFilter = 'All';
  int _fleetSelectionRevision = 0;
  RentalBookingStatus? _bookingFilter;
  bool _overdueOnly = false;
  int _bookingSelectionRevision = 0;
  void _open(Widget page) =>
      Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => page));

  void _dashboardNavigate(int index) => setState(() {
    _tab = _RentalTab.values[index];
    if (index == _RentalTab.fleet.index) {
      _fleetFilter = 'All';
      _fleetSelectionRevision++;
    } else if (index == _RentalTab.bookings.index) {
      _bookingFilter = null;
      _overdueOnly = false;
      _bookingSelectionRevision++;
    }
  });

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _tab == _RentalTab.dashboard,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop && _tab != _RentalTab.dashboard)
        setState(() => _tab = _RentalTab.dashboard);
    },
    child: SafarAdaptiveScaffold(
      workspace: "Rental Company",
      appBar: AppBar(
        title: _tab == _RentalTab.dashboard
            ? const SafarBrandCircle(size: 42, color: Color(0xFF0B3F46))
            : Text(_tab.label),
        actions: _tab == _RentalTab.dashboard
            ? [
                ListenableBuilder(
                  listenable: widget.repository,
                  builder: (context, _) => IconButton(
                    tooltip: 'Notifications',
                    onPressed: () => _open(
                      RentalNotificationsScreen(repository: widget.repository),
                    ),
                    icon: Badge.count(
                      count: widget.repository.unreadNotifications,
                      isLabelVisible: widget.repository.unreadNotifications > 0,
                      child: const Icon(Icons.notifications_none),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Company profile',
                  onPressed: () => _open(
                    RentalCompanyProfileScreen(
                      repository: widget.repository,
                      appearance: widget.appearance,
                      onAppearanceChanged: widget.onAppearanceChanged,
                    ),
                  ),
                  icon: const Icon(Icons.account_circle_outlined),
                ),
              ]
            : null,
      ),
      body: IndexedStack(
        index: _tab.index,
        children: [
          ListenableBuilder(
            listenable: widget.repository,
            builder: (context, _) => RentalCompanyDashboard(
              repository: widget.repository,
              onNavigate: _dashboardNavigate,
              onVehicle: (v) => _open(
                RentalVehicleDetails(
                  repository: widget.repository,
                  vehicleId: v.id,
                ),
              ),
              onBooking: (b) => _open(
                RentalBookingDetails(
                  repository: widget.repository,
                  bookingId: b.id,
                ),
              ),
              onCampaigns: () =>
                  _open(RentalCampaignsScreen(repository: widget.repository)),
              onCampaign: (campaign) => _open(
                RentalCampaignDetails(
                  repository: widget.repository,
                  campaignId: campaign.id,
                ),
              ),
              onFleetFilter: (filter) => setState(() {
                _fleetFilter = filter;
                _fleetSelectionRevision++;
                _tab = _RentalTab.fleet;
              }),
              onBookingFilter: (filter) => setState(() {
                _bookingFilter = filter;
                _overdueOnly = false;
                _bookingSelectionRevision++;
                _tab = _RentalTab.bookings;
              }),
              onOverdueBookings: () => setState(() {
                _bookingFilter = null;
                _overdueOnly = true;
                _bookingSelectionRevision++;
                _tab = _RentalTab.bookings;
              }),
              onWalkIn: () => _open(
                RentalWalkInRegistration(repository: widget.repository),
              ),
              onScanQr: () =>
                  _open(RentalBookingQrScanner(repository: widget.repository)),
              onActivity: () => _open(
                RentalNotificationsScreen(repository: widget.repository),
              ),
              onAnalytics: () =>
                  _open(RentalAnalyticsScreen(repository: widget.repository)),
            ),
          ),
          RentalFleetScreen(
            key: ValueKey('$_fleetFilter-$_fleetSelectionRevision'),
            repository: widget.repository,
            initialFilter: _fleetFilter,
          ),
          RentalBookingsScreen(
            key: ValueKey(
              '$_bookingFilter-$_overdueOnly-$_bookingSelectionRevision',
            ),
            repository: widget.repository,
            initialFilter: _bookingFilter,
            overdueOnly: _overdueOnly,
          ),
          RentalOperationsScreen(repository: widget.repository),
          _morePanel(context),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab.index,
        onDestinationSelected: (i) =>
            setState(() => _tab = _RentalTab.values[i]),
        destinations: [
          for (final tab in _RentalTab.values)
            NavigationDestination(icon: Icon(tab.icon), label: tab.label),
        ],
      ),
    ),
  );

  Widget _morePanel(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Text('Business tools', style: Theme.of(context).textTheme.headlineSmall),
      Text(
        'Manage the details behind your fleet.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      const SizedBox(height: 12),
      _moreTile(
        context,
        Icons.local_offer_outlined,
        'Promotions & campaigns',
        'Manage traveler offers',
        () => _open(RentalCampaignsScreen(repository: widget.repository)),
      ),
      _moreTile(
        context,
        Icons.insights_outlined,
        'Business analytics',
        'Revenue, utilization and rentals',
        () => _open(RentalAnalyticsScreen(repository: widget.repository)),
      ),
      _moreTile(
        context,
        Icons.notifications_none_outlined,
        'Notifications',
        '${widget.repository.unreadNotifications} unread updates',
        () => _open(RentalNotificationsScreen(repository: widget.repository)),
      ),
      _moreTile(
        context,
        Icons.business_outlined,
        'Company profile',
        'Contact details and rental policies',
        () => _open(
          RentalCompanyProfileScreen(
            repository: widget.repository,
            appearance: widget.appearance,
            onAppearanceChanged: widget.onAppearanceChanged,
          ),
        ),
      ),
      _moreTile(
        context,
        Icons.settings_outlined,
        'Account settings',
        'Account, payments and preferences',
        () => _open(
          RentalSettingsScreen(
            repository: widget.repository,
            appearance: widget.appearance,
            onAppearanceChanged: widget.onAppearanceChanged,
          ),
        ),
      ),
      _moreTile(
        context,
        Icons.person_add_alt_1_outlined,
        'Register walk-in rental',
        'Create an in-person vehicle booking',
        () => _open(RentalWalkInRegistration(repository: widget.repository)),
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
