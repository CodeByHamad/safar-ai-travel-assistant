import 'package:flutter/material.dart';

import 'core/theme/safar_theme.dart';
import 'features/bookings/booking_model.dart';
import 'features/guest_house_owner/owner_demo_data.dart';
import 'features/guest_house_owner/owner_shell.dart';
import 'features/guest_house_owner/owner_operations.dart';
import 'features/receptionist/reception_desk.dart';
import 'features/receptionist/reception_shell.dart';
import 'features/traveler/traveler_home.dart';

void main() => runApp(const SafarApp());

enum _DemoRole { traveler, owner, receptionist }

class SafarApp extends StatefulWidget {
  const SafarApp({super.key});

  @override
  State<SafarApp> createState() => _SafarAppState();
}

class _SafarAppState extends State<SafarApp> {
  ThemeMode _appearance = ThemeMode.system;
  bool _demoSession = true;
  _DemoRole _role = _DemoRole.traveler;
  ReceptionDesk? _desk;
  final _property = DemoProperty(
    today: DateUtils.dateOnly(DateTime.now()),
    seedReceptionists: true,
  );
  late DemoBookingRepository _bookings = DemoBookingRepository(
    ownerSamples: _property.seedBookings(),
  );

  void _switchRole(_DemoRole role) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _role = role);
  }

  void _switchToReceptionist(String staffId) {
    if (_property.receptionAccess(staffId) != ReceptionAccess.active) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      if (_desk?.staffId != staffId) {
        _desk = ReceptionDesk(_property, _bookings, staffId);
      }
      _role = _DemoRole.receptionist;
    });
  }

  void _changeAppearance(ThemeMode mode) => setState(() => _appearance = mode);

  void _signOut() {
    setState(() {
      _demoSession = false;
      _role = _DemoRole.traveler;
      _desk = null;
      _bookings.dispose();
      _bookings = DemoBookingRepository(ownerSamples: _property.seedBookings());
    });
  }

  @override
  void dispose() {
    _bookings.dispose();
    _property.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Safar AI',
      debugShowCheckedModeBanner: false,
      theme: safarTheme(Brightness.light),
      darkTheme: safarTheme(Brightness.dark),
      themeMode: _appearance,
      home: _demoSession
          ? IndexedStack(
              index: _role.index,
              children: [
                TickerMode(
                  enabled: _role == _DemoRole.traveler,
                  child: ScaffoldMessenger(
                    child: ListenableBuilder(
                      listenable: Listenable.merge([_bookings, _property]),
                      builder: (context, child) => TravelerHome(
                        bookingRepository: _bookings,
                        property: _property,
                        appearance: _appearance,
                        onAppearanceChanged: _changeAppearance,
                        onSignOut: _signOut,
                        onSwitchToOwner: () => _switchRole(_DemoRole.owner),
                      ),
                    ),
                  ),
                ),
                TickerMode(
                  enabled: _role == _DemoRole.owner,
                  child: ScaffoldMessenger(
                    child: GuestHouseOwnerShell(
                      repository: _bookings,
                      property: _property,
                      active: _role == _DemoRole.owner,
                      appearance: _appearance,
                      onAppearanceChanged: _changeAppearance,
                      onSwitchToTraveler: () => _switchRole(_DemoRole.traveler),
                      onSwitchToReceptionist: _switchToReceptionist,
                      onSignOut: _signOut,
                    ),
                  ),
                ),
                if (_desk case final desk?)
                  TickerMode(
                    enabled: _role == _DemoRole.receptionist,
                    child: ScaffoldMessenger(
                      child: ReceptionShell(
                        key: ValueKey(desk.staffId),
                        desk: desk,
                        active: _role == _DemoRole.receptionist,
                        onExit: () => _switchRole(_DemoRole.owner),
                      ),
                    ),
                  )
                else
                  const SizedBox.shrink(),
              ],
            )
          : Scaffold(
              appBar: AppBar(title: const Text('Safar AI')),
              body: Center(
                child: FilledButton(
                  onPressed: () => setState(() => _demoSession = true),
                  child: const Text('Continue as Traveler'),
                ),
              ),
            ),
    );
  }
}
