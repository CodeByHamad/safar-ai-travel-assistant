import '../../core/widgets/safar_adaptive_scaffold.dart';

import 'package:flutter/material.dart';

import '../bookings/booking_model.dart';
import '../../core/widgets/safar_logo.dart';

import 'owner_bookings.dart';
import 'owner_activity.dart';
import 'owner_analytics.dart';
import 'owner_dashboard.dart';
import 'owner_deals.dart';
import 'owner_demo_data.dart';
import 'owner_front_desk.dart';
import 'owner_notifications.dart';
import 'owner_property.dart';
import 'owner_rooms.dart';
import 'owner_reviews.dart';
import 'owner_settings.dart';
import 'owner_staff.dart';

enum _OwnerTab {
  dashboard('Dashboard', Icons.dashboard_outlined),
  rooms('Rooms', Icons.bed_outlined),
  bookings('Bookings', Icons.event_note_outlined),
  deals('Deals', Icons.local_offer_outlined),
  more('More', Icons.more_horiz);

  const _OwnerTab(this.label, this.icon);

  final String label;
  final IconData icon;
}

class GuestHouseOwnerShell extends StatefulWidget {
  const GuestHouseOwnerShell({
    super.key,
    required this.repository,
    required this.property,
    required this.active,
    required this.appearance,
    required this.onAppearanceChanged,
    required this.onSwitchToTraveler,
    required this.onSignOut,
  });

  final DemoBookingRepository repository;
  final DemoProperty property;
  final bool active;
  final ThemeMode appearance;
  final ValueChanged<ThemeMode> onAppearanceChanged;
  final VoidCallback onSwitchToTraveler;
  final VoidCallback onSignOut;

  @override
  State<GuestHouseOwnerShell> createState() => _GuestHouseOwnerShellState();
}

class _GuestHouseOwnerShellState extends State<GuestHouseOwnerShell> {
  _OwnerTab _tab = _OwnerTab.dashboard;
  int _bookingView = 0;
  bool _showOverdueBookings = false;
  int _roomsView = 0;
  String? _roomAvailability;

  void _open(Widget screen) => Navigator.push<void>(
    context,
    MaterialPageRoute(builder: (context) => screen),
  );

  OwnerAnalytics get _analytics =>
      OwnerAnalytics(property: widget.property, repository: widget.repository);
  OwnerNotifications get _notifications => OwnerNotifications(
    property: widget.property,
    repository: widget.repository,
  );

  Future<void> _chooseAppearance() async {
    final mode = await showDialog<ThemeMode>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Appearance settings'),
        children: [
          for (final (mode, label) in const [
            (ThemeMode.system, 'Use device setting'),
            (ThemeMode.light, 'Light'),
            (ThemeMode.dark, 'Dark'),
          ])
            ListTile(
              title: Text(label),
              selected: mode == widget.appearance,
              trailing: mode == widget.appearance
                  ? const Icon(Icons.check)
                  : null,
              onTap: () => Navigator.pop(context, mode),
            ),
        ],
      ),
    );
    if (mounted && mode != null) widget.onAppearanceChanged(mode);
  }

  Future<void> _signOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('End demo session?'),
        content: const Text(
          'Signing out clears this session’s demo bookings and traveler activity.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
    if (mounted && confirmed == true) widget.onSignOut();
  }

  void _dashboardAction(OwnerDashboardAction action) {
    switch (action) {
      case OwnerDashboardAction.bookings:
      case OwnerDashboardAction.overdue:
        setState(() {
          _bookingView++;
          _showOverdueBookings = action == OwnerDashboardAction.overdue;
          _tab = _OwnerTab.bookings;
        });
      case OwnerDashboardAction.checkIns:
        _open(
          OwnerTodaySchedule(
            property: widget.property,
            repository: widget.repository,
            arrivals: true,
          ),
        );
      case OwnerDashboardAction.checkOuts:
        _open(
          OwnerTodaySchedule(
            property: widget.property,
            repository: widget.repository,
            arrivals: false,
          ),
        );
      case OwnerDashboardAction.rooms:
      case OwnerDashboardAction.availableRooms:
        setState(() {
          _roomAvailability = action == OwnerDashboardAction.availableRooms
              ? 'Available'
              : null;
          _roomsView++;
          _tab = _OwnerTab.rooms;
        });
      case OwnerDashboardAction.maintenance:
        setState(() {
          _roomAvailability = 'Maintenance';
          _roomsView++;
          _tab = _OwnerTab.rooms;
        });
      case OwnerDashboardAction.deals:
        setState(() => _tab = _OwnerTab.deals);
      case OwnerDashboardAction.activeCampaigns:
        _open(
          Scaffold(
            appBar: AppBar(title: const Text('Active campaigns')),
            body: OwnerDeals(
              property: widget.property,
              repository: widget.repository,
              activeOnly: true,
            ),
          ),
        );
      case OwnerDashboardAction.addRoom:
        openRoomEditor(context, widget.property);
      case OwnerDashboardAction.walkIn:
        Navigator.push<void>(
          context,
          MaterialPageRoute(
            builder: (context) => OwnerWalkIn(
              property: widget.property,
              repository: widget.repository,
            ),
          ),
        );
      case OwnerDashboardAction.scan:
        Navigator.push<void>(
          context,
          MaterialPageRoute(
            builder: (context) => OwnerTicketScanner(
              property: widget.property,
              repository: widget.repository,
            ),
          ),
        );
      case OwnerDashboardAction.calendar:
        openOwnerCalendar(context, widget.property, widget.repository);
      case OwnerDashboardAction.analytics:
        _open(_analytics);
      case OwnerDashboardAction.notifications:
        _open(_notifications);
      case OwnerDashboardAction.activity:
        _open(
          OwnerActivity(
            property: widget.property,
            repository: widget.repository,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !widget.active || _tab == _OwnerTab.dashboard,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && widget.active && _tab != _OwnerTab.dashboard) {
          setState(() => _tab = _OwnerTab.dashboard);
        }
      },
      child: SafarAdaptiveScaffold(
        workspace: 'Guest House',
        appBar: AppBar(
          title: _tab == _OwnerTab.dashboard
              ? const SafarBrandCircle(size: 42, color: Color(0xFF0B3F46))
              : Text(_tab.label),
          actions: _tab == _OwnerTab.dashboard
              ? [
                  ListenableBuilder(
                    listenable: Listenable.merge([
                      widget.property,
                      widget.repository,
                    ]),
                    builder: (context, child) {
                      final unread =
                          ownerAlerts(
                                widget.property,
                                widget.repository,
                                DateTime.now(),
                              )
                              .where(
                                (alert) =>
                                    !widget.property.isAlertRead(alert.id),
                              )
                              .length;
                      return IconButton(
                        tooltip: 'Notifications',
                        onPressed: () => _open(_notifications),
                        icon: Badge.count(
                          count: unread,
                          isLabelVisible: unread > 0,
                          child: const Icon(Icons.notifications_none),
                        ),
                      );
                    },
                  ),
                  IconButton(
                    tooltip: 'Owner profile',
                    onPressed: () => setState(() => _tab = _OwnerTab.more),
                    icon: const Icon(Icons.account_circle_outlined),
                  ),
                ]
              : null,
        ),
        body: IndexedStack(
          index: _tab.index,
          children: [
            ListenableBuilder(
              listenable: Listenable.merge([
                widget.repository,
                widget.property,
              ]),
              builder: (context, child) => OwnerDashboard(
                data: OwnerDashboardData(
                  widget.property,
                  widget.property.bookings(widget.repository),
                  DateTime.now(),
                ),
                onAction: _dashboardAction,
                onDeal: (deal) => openOwnerDealDetails(
                  context,
                  widget.property,
                  widget.repository,
                  deal,
                ),
                onBooking: (booking) => openOwnerBookingDetails(
                  context,
                  booking,
                  widget.property,
                  widget.repository,
                ),
              ),
            ),
            ListenableBuilder(
              listenable: Listenable.merge([
                widget.property,
                widget.repository,
              ]),
              builder: (context, child) => OwnerRooms(
                key: ValueKey(_roomsView),
                property: widget.property,
                repository: widget.repository,
                initialAvailability: _roomAvailability,
              ),
            ),
            OwnerBookings(
              onWalkIn: () => _dashboardAction(OwnerDashboardAction.walkIn),
              key: ValueKey(_bookingView),
              initialOverdue: _showOverdueBookings,
              property: widget.property,
              repository: widget.repository,
            ),
            OwnerDeals(
              property: widget.property,
              repository: widget.repository,
            ),
            _panel([
              Card.outlined(
                child: ListTile(
                  leading: const Icon(Icons.swap_horiz),
                  title: const Text('Switch to Traveler (demo)'),
                  onTap: widget.onSwitchToTraveler,
                ),
              ),
              for (final (icon, title, screen) in [
                (
                  Icons.people_outline,
                  'Staff management',
                  OwnerStaff(property: widget.property),
                ),
                (Icons.analytics_outlined, 'Business analytics', _analytics),
                (Icons.house_outlined, 'Property profile', null),
                (Icons.policy_outlined, 'Business policies', null),
                (
                  Icons.rate_review_outlined,
                  'Customer reviews',
                  OwnerReviews(
                    property: widget.property,
                    repository: widget.repository,
                  ),
                ),
                (
                  Icons.history,
                  'Activity history',
                  OwnerActivity(
                    property: widget.property,
                    repository: widget.repository,
                  ),
                ),
                (
                  Icons.notifications_none_outlined,
                  'Notifications',
                  _notifications,
                ),
                (
                  Icons.manage_accounts_outlined,
                  'Account settings',
                  OwnerSettings(
                    property: widget.property,
                    appearance: widget.appearance,
                    onAppearanceChanged: widget.onAppearanceChanged,
                  ),
                ),
              ])
                Card.outlined(
                  child: ListTile(
                    leading: Icon(icon),
                    title: Text(title),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      if (screen != null) {
                        _open(screen);
                      } else {
                        openOwnerProperty(context, widget.property);
                      }
                    },
                  ),
                ),
              Card.outlined(
                child: ListTile(
                  leading: const Icon(Icons.palette_outlined),
                  title: const Text('Appearance settings'),
                  onTap: _chooseAppearance,
                ),
              ),
              OutlinedButton.icon(
                onPressed: _signOut,
                icon: const Icon(Icons.logout),
                label: const Text('Sign Out'),
              ),
            ]),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab.index,
          onDestinationSelected: (index) =>
              setState(() => _tab = _OwnerTab.values[index]),
          destinations: [
            for (final tab in _OwnerTab.values)
              NavigationDestination(icon: Icon(tab.icon), label: tab.label),
          ],
        ),
      ),
    );
  }

  Widget _panel(List<Widget> children) =>
      ListView(padding: const EdgeInsets.all(16), children: children);
}
