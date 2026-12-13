import 'package:flutter/material.dart';

import 'core/theme/safar_theme.dart';
import 'features/bookings/booking_model.dart';
import 'features/guest_house_owner/owner_demo_data.dart';
import 'features/guest_house_owner/owner_property.dart';
import 'features/guest_house_owner/owner_shell.dart';
import 'features/onboarding/safar_welcome.dart';
import 'features/rental_company/rental_company_repository.dart';
import 'features/rental_company/rental_company_shell.dart';
import 'features/rental_company/rental_company_auth.dart';
import 'features/traveler/traveler_home.dart';

void main() => runApp(const SafarApp());

enum _DemoRole { traveler, owner, rentalCompany }

class SafarApp extends StatefulWidget {
  const SafarApp({super.key});

  @override
  State<SafarApp> createState() => _SafarAppState();
}

class _SafarAppState extends State<SafarApp> {
  ThemeMode _appearance = ThemeMode.system;
  bool _demoSession = false;
  _DemoRole _role = _DemoRole.traveler;
  String _travelerName = '';
  final _demoProperty = DemoProperty(
    today: DateUtils.dateOnly(DateTime.now()),
    seedReceptionists: true,
  );
  DemoProperty? _registeredProperty;
  DemoProperty get _property => _registeredProperty ?? _demoProperty;
  late DemoBookingRepository _bookings = DemoBookingRepository(
    ownerSamples: _property.seedBookings(),
  );
  final _rentalCompany = RentalCompanyRepository();

  void _switchRole(_DemoRole role) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _role = role);
  }

  void _changeAppearance(ThemeMode mode) => setState(() => _appearance = mode);

  void _enter(SafarRole role, String? name) => setState(() {
    _demoSession = true;
    _role = switch (role) {
      SafarRole.guestHouse => _DemoRole.owner,
      SafarRole.carRent => _DemoRole.rentalCompany,
      _ => _DemoRole.traveler,
    };
    if (role == SafarRole.traveler && name != null) _travelerName = name;
  });

  Future<bool> _register(BuildContext context) async {
    if (_registeredProperty != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'A guest house is already registered in this demo. Log in with its guest house email and password.',
          ),
        ),
      );
      return false;
    }
    final property = await openGuestHouseRegistration(context);
    if (property == null) return false;
    if (!mounted) {
      property.dispose();
      return false;
    }
    setState(() => _registeredProperty = property);
    return true;
  }

  Future<bool> _registerRentalCompany(BuildContext context) async {
    final registration = await openRentalCompanyRegistration(context);
    if (registration == null) return false;
    _rentalCompany.registerCompany(
      ownerName: registration.ownerName,
      ownerEmail: registration.ownerEmail,
      ownerPhone: registration.ownerPhone,
      name: registration.name,
      phone: registration.phone,
      email: registration.email,
      address: registration.address,
      description: registration.description,
      operatingLocations: registration.operatingLocations,
      fleetSize: registration.fleetSize,
      coverImage: registration.coverImage,
    );
    return true;
  }

  void _signOut() {
    setState(() {
      _demoSession = false;
      _role = _DemoRole.traveler;
      _travelerName = '';
      _bookings.dispose();
      _bookings = DemoBookingRepository(ownerSamples: _property.seedBookings());
    });
  }

  @override
  void dispose() {
    _bookings.dispose();
    _rentalCompany.dispose();
    _demoProperty.dispose();
    _registeredProperty?.dispose();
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
                        initialName: _travelerName,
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
                      key: ValueKey(_property.propertyId),
                      repository: _bookings,
                      property: _property,
                      active: _role == _DemoRole.owner,
                      appearance: _appearance,
                      onAppearanceChanged: _changeAppearance,
                      onSwitchToTraveler: () => _switchRole(_DemoRole.traveler),
                      onSignOut: _signOut,
                    ),
                  ),
                ),
                TickerMode(
                  enabled: _role == _DemoRole.rentalCompany,
                  child: RentalCompanyShell(
                    repository: _rentalCompany,
                    onSignOut: _signOut,
                    onSwitchToTraveler: () => _switchRole(_DemoRole.traveler),
                    appearance: _appearance,
                    onAppearanceChanged: _changeAppearance,
                  ),
                ),
              ],
            )
          : SafarWelcome(
              onEnter: _enter,
              onRegisterGuestHouse: _register,
              onRegisterRentalCompany: _registerRentalCompany,
            ),
    );
  }
}
