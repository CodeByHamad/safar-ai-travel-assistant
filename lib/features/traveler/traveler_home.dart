import 'package:flutter/material.dart';

import '../../core/theme/safar_theme.dart';
import '../../core/widgets/safar_photo.dart';
import '../bookings/reservation_flow.dart';
import '../bookings/rental_vehicle.dart';
import '../guest_house_owner/owner_demo_data.dart';
import '../guest_house_owner/property_deal.dart';
import 'traveler_tabs.dart';
import 'service_details.dart';

enum ServiceType {
  all('All', Icons.grid_view_rounded),
  stays('Guest Houses', Icons.bed_outlined),
  cars('Cars', Icons.directions_car_outlined),
  packages('Packages', Icons.luggage_outlined),
  offers('Offers', Icons.local_offer_outlined),
  mountains('Mountains', Icons.terrain_outlined),
  deserts('Deserts', Icons.wb_sunny_outlined),
  riverside('Riverside', Icons.water_outlined),
  culture('Cultural Places', Icons.palette_outlined),
  history('Historical Places', Icons.account_balance_outlined);

  const ServiceType(this.label, this.icon);

  final String label;
  final IconData icon;
}

const _destinations = {
  ServiceType.mountains: ('Passu Cones', 'Upper Hunza'),
  ServiceType.deserts: ('Katpana Desert', 'Skardu'),
  ServiceType.riverside: ('Kunhar River', 'Kaghan Valley'),
  ServiceType.culture: ('Lok Virsa Museum', 'Islamabad'),
  ServiceType.history: ('Baltit Fort', 'Karimabad, Hunza'),
};

const _deals = [
  (
    title: '15% Off Gilgit Car Rentals',
    image: 'car',
    category: ServiceType.cars,
  ),
  (
    title: '10% Off Hunza Tours',
    image: 'package',
    category: ServiceType.packages,
  ),
];

typedef Listing = ({
  String name,
  String location,
  String price,
  int unitPrice,
  double demoRating,
  String image,
  ServiceType type,
  RoomType? room,
});

const List<Listing> demoListings = [
  (
    name: 'Hunza Valley Guest House',
    location: 'Hunza',
    price: 'Rs. 6,500 / night',
    unitPrice: 6500,
    demoRating: 4.8,
    image: 'guest_house',
    type: ServiceType.stays,
    room: null,
  ),
  (
    name: 'Toyota Corolla (Self-Drive)',
    location: 'Gilgit',
    price: 'Rs. 9,000 / day',
    unitPrice: 9000,
    demoRating: 4.7,
    image: 'car',
    type: ServiceType.cars,
    room: null,
  ),
  (
    name: 'Hunza Explorer Package',
    location: 'Hunza',
    price: 'Rs. 48,000 / person',
    unitPrice: 48000,
    demoRating: 4.9,
    image: 'package',
    type: ServiceType.packages,
    room: null,
  ),
];

class TravelerHome extends StatefulWidget {
  const TravelerHome({
    super.key,
    required this.appearance,
    required this.onAppearanceChanged,
    required this.onSignOut,
    required this.bookingRepository,
    required this.property,
    required this.onSwitchToOwner,
  });

  final ThemeMode appearance;
  final ValueChanged<ThemeMode> onAppearanceChanged;
  final VoidCallback onSignOut;
  final DemoBookingRepository bookingRepository;
  final DemoProperty property;
  final VoidCallback onSwitchToOwner;

  @override
  State<TravelerHome> createState() => _TravelerHomeState();
}

class _TravelerHomeState extends State<TravelerHome> {
  ServiceType _category = ServiceType.all;
  int _tab = 0;
  String _query = '';
  final Set<String> _favorites = {};
  final Map<String, ServiceFeedback> _feedback = {};
  DemoBookingRepository get _bookingRepository => widget.bookingRepository;
  List<DemoBooking> get _bookings => _bookingRepository.records;
  final List<String> _plans = [];
  String _name = '';
  String? _bookingFocus;

  void _selectTab(int tab) => setState(() => _tab = tab);

  Future<void> _requestBooking(Listing listing, {RentalVehicle? rental}) async {
    final (kind, provider, promotion, policy) = switch (listing.type) {
      ServiceType.stays => (
        ReservationKind.stay,
        'Hunza Valley Hospitality',
        0,
        widget.property.profile.policies,
      ),
      ServiceType.cars => (
        ReservationKind.car,
        rentalCompany,
        15,
        'Demo cancellation: free up to 24 hours before pickup.',
      ),
      _ => (
        ReservationKind.tour,
        'Hunza Trails Travel',
        10,
        'Demo cancellation: free up to 7 days before departure.',
      ),
    };
    final result = await Navigator.of(context).push<BookingExit>(
      MaterialPageRoute(
        builder: (context) => ReservationFlow(
          service: (
            kind: kind,
            name: rental?.name ?? listing.name,
            provider: provider,
            location: listing.location,
            image: rental?.image ?? listing.image,
            rate: rental?.dailyRate ?? listing.unitPrice,
            promotionPercent: promotion,
            policy: policy,
          ),
          repository: _bookingRepository,
          traveler: _name,
          rental: rental,
          property: kind == ReservationKind.stay ? widget.property : null,
          roomId: listing.room?.id,
        ),
      ),
    );
    if (!mounted) return;
    setState(() {
      if (result == BookingExit.bookings) _tab = 3;
      if (result == BookingExit.home) {
        _tab = 0;
        _category = ServiceType.all;
      }
    });
  }

  Listing _stayListing({RoomType? room}) {
    final profile = widget.property.profile;
    final rate =
        room?.rate ??
        widget.property.activeRooms
            .map((room) => room.rate)
            .reduce((a, b) => a < b ? a : b);
    final price = rate.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );
    return (
      name: room?.name ?? profile.name,
      location: profile.address,
      price: 'Rs. $price / night',
      unitPrice: rate,
      demoRating: 4.8,
      image: room?.image ?? profile.cover,
      type: ServiceType.stays,
      room: room,
    );
  }

  Iterable<Listing> get _results =>
      [
        for (final room in widget.property.activeRooms.toList().reversed)
          if (room.advertisementPhoto != null) _stayListing(room: room),
        if (widget.property.activeRooms.isNotEmpty) _stayListing(),
        ...demoListings.where((listing) => listing.type != ServiceType.stays),
      ].where(
        (listing) =>
            (_category == ServiceType.all || listing.type == _category) &&
            (_tab == 0 ||
                '${listing.name} ${listing.location}'.toLowerCase().contains(
                  _query.trim().toLowerCase(),
                )),
      );

  void _openExplore({ServiceType? category}) {
    setState(() {
      _tab = 1;
      _query = '';
      if (category != null) {
        _category = category;
      } else if (_category.index > ServiceType.packages.index) {
        _category = ServiceType.all;
      }
    });
  }

  void _showOffer(PropertyDeal deal) {
    final date = MaterialLocalizations.of(context);
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(title: Text(deal.title)),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SafarPhoto(deal.image, height: 180),
              ListTile(
                title: Text(deal.description),
                subtitle: Text(
                  'Book by ${date.formatMediumDate(deal.end)}'
                  '\nMinimum ${deal.minNights} night(s) and ${deal.minRooms} room(s)'
                  '${deal.stayStart == null ? '' : '\nStay dates ${date.formatMediumDate(deal.stayStart!)} – ${date.formatMediumDate(deal.stayEnd!)}'}'
                  '${deal.terms.isEmpty ? '' : '\n${deal.terms}'}',
                ),
              ),
              for (final room in widget.property.activeRooms.where(
                (room) =>
                    deal.roomIds.isEmpty || deal.roomIds.contains(room.id),
              ))
                Card.outlined(
                  child: ListTile(
                    title: Text(room.name),
                    subtitle: Wrap(
                      spacing: 8,
                      children: [
                        Text(
                          'PKR ${room.rate}',
                          style: const TextStyle(
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                        Text(
                          'PKR ${room.rate - dealSavings(deal, room.rate, 1)} / night',
                        ),
                      ],
                    ),
                    trailing: FilledButton(
                      onPressed: () {
                        Navigator.of(context).pop();
                        _requestBooking(_stayListing(room: room));
                      },
                      child: const Text('Book'),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showNotifications() async {
    final reference = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Notifications')),
          body: ListenableBuilder(
            listenable: _bookingRepository,
            builder: (context, child) {
              final events = [
                for (final booking in _bookings.where(
                  (booking) => booking.needsOwnerApproval,
                )) ...[
                  if (booking.acceptedAt case final accepted?)
                    (booking, 'Guest house accepted your request', accepted),
                  if (booking.rejectedAt case final rejected?)
                    (booking, 'Guest house declined your request', rejected),
                  if (booking.paidAt case final paid?)
                    (booking, 'Demo payment confirmed', paid),
                  if (booking.checkedInAt case final at?)
                    (booking, 'Guest house recorded your check-in', at),
                  if (booking.checkedOutAt case final at?)
                    (booking, 'Stay completed · You can now review it', at),
                  if (booking.status == DemoBookingStatus.expired &&
                      booking.paymentDeadline != null)
                    (
                      booking,
                      'Payment window expired',
                      booking.paymentDeadline!,
                    ),
                ],
              ]..sort((a, b) => b.$3.compareTo(a.$3));
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (events.isEmpty)
                    const ListTile(
                      leading: Icon(Icons.notifications_none),
                      title: Text('No booking notifications yet'),
                    ),
                  for (final (booking, title, date) in events)
                    Card.outlined(
                      child: ListTile(
                        leading: const Icon(Icons.notifications_outlined),
                        title: Text(title),
                        subtitle: Text(
                          '${booking.service} · ${MaterialLocalizations.of(context).formatMediumDate(date)}',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.pop(context, booking.reference),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
    if (mounted && reference != null) {
      setState(() {
        _bookingFocus = reference;
        _tab = 3;
      });
    }
  }

  void _toggleFavorite(Listing listing) {
    setState(() {
      if (!_favorites.add(listing.name)) _favorites.remove(listing.name);
    });
  }

  Future<void> _openListing(Listing listing) async {
    final room = listing.room;
    final (subtitle, description, features) = switch (listing.type) {
      ServiceType.stays => (
        room == null ? 'Karimabad Branch' : widget.property.profile.name,
        room?.description ?? widget.property.profile.description,
        [
          for (final label
              in (room?.amenities ?? widget.property.profile.amenities)
                  .split(',')
                  .map((label) => label.trim())
                  .where((label) => label.isNotEmpty))
            (
              switch (label.toLowerCase()) {
                'ac' => Icons.ac_unit,
                'heater' => Icons.local_fire_department_outlined,
                'wi-fi' => Icons.wifi,
                'breakfast' => Icons.free_breakfast_outlined,
                'parking' => Icons.local_parking,
                'mountain view' => Icons.landscape_outlined,
                _ => Icons.check_circle_outline,
              },
              label,
            ),
        ],
      ),
      ServiceType.cars => (
        'Gilgit Drive Rentals',
        'An automatic Toyota Corolla for local journeys. Pick up at Gilgit Airport or the city center and choose self-drive or a chauffeur.',
        [
          (Icons.airline_seat_recline_normal, '5 seats'),
          (Icons.settings_outlined, 'Automatic'),
          (Icons.local_gas_station_outlined, 'Petrol'),
        ],
      ),
      _ => (
        'Hunza Trails Travel',
        'A four-day trip from Gilgit through Karimabad, Attabad Lake and Passu Cones, with lodging, breakfast and transport included.',
        [
          (Icons.calendar_today_outlined, '4 days'),
          (Icons.hotel_outlined, 'Lodging'),
          (Icons.directions_bus_outlined, 'Transport'),
        ],
      ),
    };
    final isRental = listing.type == ServiceType.cars;
    final feedbackKey = _feedbackKey(listing);
    final book = await Navigator.of(context).push<Object>(
      MaterialPageRoute(
        builder: (context) => ServiceDetails(
          title: listing.name,
          subtitle: subtitle,
          image: listing.image,
          description: description,
          amenities: features,
          price: listing.price,
          location: listing.location,
          rental: isRental ? demoFleet.first : null,
          guestHouse: listing.type == ServiceType.stays,
          roomPhotos: room?.photos,
          propertyContact: listing.type == ServiceType.stays
              ? [
                  widget.property.profile.contact,
                  widget.property.profile.email,
                ].where((value) => value.isNotEmpty).join('\n')
              : '',
          propertyPolicies: listing.type == ServiceType.stays
              ? widget.property.profile.policies
              : '',
          isFavorite: _favorites.contains(listing.name),
          onFavorite: () => _toggleFavorite(listing),
          feedback: _feedback[feedbackKey],
          onFeedback: (feedback) =>
              setState(() => _feedback[feedbackKey] = feedback),
        ),
      ),
    );
    if (!mounted) return;
    if (book is RentalVehicle) {
      _requestBooking(listing, rental: book);
    } else if (book == true) {
      _requestBooking(listing);
    }
  }

  String _feedbackKey(Listing listing) =>
      listing.type == ServiceType.cars ? rentalCompany : listing.name;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final destination = _destinations[_category];
    return Scaffold(
      appBar: AppBar(
        title: _tab == 0
            ? Row(
                children: [
                  Icon(Icons.terrain_rounded, size: 34, color: colors.primary),
                  const SizedBox(width: 8),
                  const Text(
                    'Safar AI',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              )
            : Text(
                const [
                  '',
                  'Explore',
                  'AI Planner',
                  'My Bookings',
                  'Profile',
                ][_tab],
              ),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: _showNotifications,
            icon: const Icon(Icons.notifications_none_rounded),
          ),
          IconButton(
            tooltip: 'Profile',
            onPressed: () => _selectTab(4),
            icon: const Icon(Icons.account_circle_outlined),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: switch (_tab) {
        2 => TripPlannerTab(
          plans: _plans,
          onSave: (plan) => setState(() => _plans.insert(0, plan)),
        ),
        3 => BookingsTab(
          key: ValueKey(_bookingFocus),
          initialReference: _bookingFocus,
          bookings: _bookings,
          onStatusChanged: _bookingRepository.updateStatus,
          onStayReview: _bookingRepository.submitStayReview,
          onExplore: () => _openExplore(),
        ),
        4 => ProfileTab(
          name: _name,
          favorites: _favorites.toList(),
          plans: _plans,
          bookings: _bookings,
          appearance: widget.appearance,
          onAppearanceChanged: widget.onAppearanceChanged,
          onBookings: () => _selectTab(3),
          onSignOut: widget.onSignOut,
          onSwitchToOwner: widget.onSwitchToOwner,
          onSave: (name) => setState(() => _name = name),
        ),
        _ => ListView(
          key: ValueKey(_tab),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
          children: [
            if (_tab == 0) ...[
              Text(
                'Hello, Traveler!',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const Text('Ready for your next adventure in Pakistan?'),
              const SizedBox(height: 16),
              const _ScenicBanner(
                image: 'hunza',
                title: 'Explore the\nBeauty of Pakistan',
                subtitle: 'From Hunza to Swat,\nplan, book and travel with AI.',
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => _selectTab(2),
                icon: const Icon(Icons.auto_awesome_outlined),
                label: const Text('Ask Safar AI where to go\u2026'),
              ),
            ] else
              TextField(
                onChanged: (value) => setState(() => _query = value),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Search destinations and services',
                  prefixIcon: const Icon(Icons.search),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              key: const ValueKey('traveler-feature-row'),
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final category in ServiceType.values.where(
                    (category) =>
                        _tab == 0 ||
                        category.index <= ServiceType.packages.index,
                  ))
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(category.label),
                        shape: const StadiumBorder(),
                        avatar: Icon(category.icon, size: 16),
                        selected: _category == category,
                        showCheckmark: false,
                        onSelected: (_) {
                          setState(() => _category = category);
                        },
                      ),
                    ),
                ],
              ),
            ),
            if (_tab == 0) ...[
              const SizedBox(height: 12),
              Text('Deals', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  key: const ValueKey('traveler-deals-row'),
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final deal in [
                        for (final offer in widget.property.activeDeals(
                          DateTime.now(),
                          _bookingRepository,
                        ))
                          (
                            title:
                                '${offer.title} · ${offer.value}${offer.kind == DealDiscount.percent ? '% off' : ' PKR off'}',
                            image: offer.image,
                            action: () => _showOffer(offer),
                          ),
                        for (final offer in _deals)
                          (
                            title: offer.title,
                            image: offer.image,
                            action: () =>
                                _openExplore(category: offer.category),
                          ),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: SizedBox(
                            width: (constraints.maxWidth - 36).clamp(
                              160.0,
                              420.0,
                            ),
                            child: _ScenicBanner(
                              image: deal.image,
                              title: deal.title,
                              subtitle: 'Demo offer',
                              action: deal.action,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
            if (destination != null)
              Card.outlined(
                child: ListTile(
                  leading: Icon(_category.icon),
                  title: Text(destination.$1),
                  subtitle: Text(destination.$2),
                ),
              ),
            if (destination == null && _category != ServiceType.offers) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _tab == 0 ? 'Recommended for You' : 'Search results',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  if (_tab == 0)
                    TextButton(
                      onPressed: () => _openExplore(),
                      child: const Text('See All'),
                    ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text('Demo listings'),
              ),
              if (_results.isEmpty)
                const Text('No services match your search.'),
              LayoutBuilder(
                builder: (context, constraints) {
                  final useTwoColumns =
                      _tab == 0 && constraints.maxWidth >= 320;
                  final width = useTwoColumns
                      ? (constraints.maxWidth - 10) / 2
                      : constraints.maxWidth;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final listing in _results)
                        SizedBox(
                          width: width,
                          child: _ListingCard(
                            listing: listing,
                            travelerRating:
                                _feedback[_feedbackKey(listing)]?.stars,
                            isFavorite: _favorites.contains(listing.name),
                            onTap: () => _openListing(listing),
                            onFavorite: () => _toggleFavorite(listing),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) {
          switch (index) {
            case 0:
              setState(() => _tab = 0);
            case 1:
              _openExplore();
            case 2:
              _selectTab(2);
            case 3:
              _selectTab(3);
            case 4:
              _selectTab(4);
          }
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.search), label: 'Explore'),
          NavigationDestination(
            icon: Icon(Icons.auto_awesome_outlined),
            label: 'AI Planner',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_note_outlined),
            label: 'Bookings',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class _ScenicBanner extends StatelessWidget {
  const _ScenicBanner({
    required this.image,
    required this.title,
    required this.subtitle,
    this.action,
  });

  final String image;
  final String title;
  final String subtitle;
  final VoidCallback? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minHeight: action == null ? 178 : 140),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: const Color(0xFF0B3F46),
        image: DecorationImage(
          image: AssetImage('assets/images/$image.jpg'),
          fit: BoxFit.cover,
          colorFilter: const ColorFilter.mode(
            Color(0x7A092F34),
            BlendMode.darken,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: Colors.white,
              fontSize: action == null ? 27 : 21,
              fontWeight: FontWeight.w800,
              height: 1.08,
            ),
          ),
          const SizedBox(height: 6),
          Text(subtitle, style: const TextStyle(color: Colors.white)),
          if (action != null)
            FilledButton(
              onPressed: action,
              style: FilledButton.styleFrom(
                backgroundColor: safarCoral,
                foregroundColor: Colors.white,
              ),
              child: const Text('View Offer \u2192'),
            ),
        ],
      ),
    );
  }
}

class _ListingCard extends StatelessWidget {
  const _ListingCard({
    required this.listing,
    required this.travelerRating,
    required this.isFavorite,
    required this.onTap,
    required this.onFavorite,
  });

  final Listing listing;
  final int? travelerRating;
  final bool isFavorite;
  final VoidCallback onTap;
  final VoidCallback onFavorite;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final rating = (travelerRating ?? listing.demoRating).toStringAsFixed(1);
    return Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      color: colors.surface,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                SafarPhoto(
                  listing.image,
                  height: 108,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
                Positioned(
                  right: 4,
                  top: 4,
                  child: IconButton(
                    color: Colors.white,
                    tooltip: isFavorite ? 'Remove favorite' : 'Add favorite',
                    onPressed: onFavorite,
                    icon: Icon(
                      isFavorite ? Icons.favorite : Icons.favorite_border,
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    listing.name,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  Text(listing.location),
                  const SizedBox(height: 4),
                  Semantics(
                    label:
                        '${travelerRating == null ? 'Demo rating' : 'Your rating'}, $rating out of 5 stars',
                    excludeSemantics: true,
                    child: Wrap(
                      spacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Icon(
                          Icons.star_rounded,
                          size: 17,
                          color: Colors.amber.shade700,
                        ),
                        Text(
                          rating,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        if (travelerRating != null)
                          Text(
                            'Your rating',
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                      ],
                    ),
                  ),
                  Text(
                    listing.price,
                    style: const TextStyle(fontWeight: FontWeight.w700),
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
