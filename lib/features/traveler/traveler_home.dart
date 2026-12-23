import '../../core/widgets/safar_search_field.dart';
import '../../core/widgets/safar_adaptive_scaffold.dart';
import 'safar_guide.dart';
import 'provider_reviews.dart';
import 'provider_banner_carousel.dart';
import 'agency_directory_repository.dart';

import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/safar_theme.dart';
import '../../core/widgets/safar_logo.dart';
import '../../core/widgets/safar_photo.dart';
import '../bookings/reservation_flow.dart';
import '../bookings/rental_vehicle.dart';
import '../guest_house_owner/owner_demo_data.dart';
import '../guest_house_owner/property_deal.dart';
import 'traveler_tabs.dart';
import 'service_details.dart';
import 'rental_directory_repository.dart';
import 'traveler_offer_repository.dart';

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
  DemoProperty? property,
  RentalVehicle? rental,
  AgencyTourListing? tour,
});

const List<Listing> demoListings = [
  (
    name: 'Hunza Valley Guest House',
    location: 'Hunza',
    price: 'Rs. 6,500 / night',
    unitPrice: 6500,
    demoRating: 0.0,
    image: 'guest_house',
    type: ServiceType.stays,
    room: null,
    property: null,
    rental: null,
    tour: null,
  ),
  (
    name: 'Toyota Corolla (Self-Drive)',
    location: 'Gilgit',
    price: 'Rs. 9,000 / day',
    unitPrice: 9000,
    demoRating: 0.0,
    image: 'car',
    type: ServiceType.cars,
    room: null,
    property: null,
    rental: null,
    tour: null,
  ),
  (
    name: 'Hunza Explorer Package',
    location: 'Hunza',
    price: 'Rs. 48,000 / person',
    unitPrice: 48000,
    demoRating: 0.0,
    image: 'package',
    type: ServiceType.packages,
    room: null,
    property: null,
    rental: null,
    tour: null,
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
    this.onStayBookingCreated,
    this.onBookingStatusChanged,
    this.guestHouses = const [],
    required this.onSwitchToOwner,
    this.initialName = '',
    this.onPersistSave,
    this.liveCatalog = false,
    this.loadingStays = false,
    this.stayLoadFailed = false,
    this.onRetryStays,
  });

  final ThemeMode appearance;
  final ValueChanged<ThemeMode> onAppearanceChanged;
  final VoidCallback onSignOut;
  final DemoBookingRepository bookingRepository;
  final DemoProperty property;
  final Future<void> Function(DemoBooking booking)? onStayBookingCreated;
  final Future<void> Function(DemoBooking, DemoBookingStatus)?
  onBookingStatusChanged;
  final List<DemoProperty> guestHouses;
  final VoidCallback onSwitchToOwner;
  final String initialName;
  final Future<void> Function(String)? onPersistSave;
  final bool liveCatalog;
  final bool loadingStays, stayLoadFailed;
  final VoidCallback? onRetryStays;

  @override
  State<TravelerHome> createState() => _TravelerHomeState();
}

class _TravelerHomeState extends State<TravelerHome> {
  late Stream<List<TravelerOffer>> _stayOffers = TravelerOfferRepository()
      .watch(rental: false);
  late Stream<List<TravelerOffer>> _rentalOffers = TravelerOfferRepository()
      .watch(rental: true);
  List<TravelerOffer> _liveOffers = [];
  List<TravelerOffer> _agencyOffers = [];
  StreamSubscription<List<TravelerOffer>>? _agencyOfferSubscription;
  late final Timer _offerClock = Timer.periodic(const Duration(minutes: 1), (
    _,
  ) {
    if (mounted) setState(() {});
  });

  @override
  void initState() {
    super.initState();
    _offerClock;
    if (widget.liveCatalog) {
      _agencyOfferSubscription = TravelerOfferRepository()
          .watch(rental: false, agency: true)
          .listen(
            (items) {
              if (mounted) setState(() => _agencyOffers = items);
            },
            onError: (Object e) {
              if (mounted) setState(() => _tourError = e.toString());
            },
          );
      _tourSubscription = AgencyDirectoryRepository().watchListed().listen(
        (items) {
          if (mounted)
            setState(() {
              _tours = items;
              _tourError = null;
            });
        },
        onError: (Object error) {
          if (mounted) setState(() => _tourError = error.toString());
        },
      );
    }
  }

  @override
  void dispose() {
    _serviceSearch.dispose();
    _offerClock.cancel();
    _tourSubscription?.cancel();
    _agencyOfferSubscription?.cancel();
    super.dispose();
  }

  late Stream<List<RentalVehicle>> _rentalCatalog = RentalDirectoryRepository()
      .watchListed();
  List<RentalVehicle> _vehicles = [];
  List<AgencyTourListing> _tours = [];
  StreamSubscription<List<AgencyTourListing>>? _tourSubscription;
  String? _tourError;
  ServiceType _category = ServiceType.all;
  int _tab = 0;
  String _query = '';
  final _serviceSearch = TextEditingController();
  final Set<String> _favorites = {};
  final Map<String, ServiceFeedback> _feedback = {};
  DemoBookingRepository get _bookingRepository => widget.bookingRepository;
  List<DemoBooking> get _bookings => _bookingRepository.records;
  final List<String> _plans = [];
  late String _name = widget.initialName;
  String? _bookingFocus;

  @override
  void didUpdateWidget(covariant TravelerHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialName != widget.initialName) {
      _name = widget.initialName;
    }
  }

  void _selectTab(int tab) => setState(() => _tab = tab);

  Future<BookingExit?> _requestBooking(
    Listing listing, {
    RentalVehicle? rental,
    RoomType? room,
  }) async {
    final property = listing.property ?? widget.property;
    final selectedRoom = room ?? listing.room;
    final (kind, provider, promotion, policy) = switch (listing.type) {
      ServiceType.stays => (
        ReservationKind.stay,
        (listing.property ?? widget.property).profile.name,
        0,
        property.profile.policies,
      ),
      ServiceType.cars => (
        ReservationKind.car,
        rental?.companyName ?? listing.rental?.companyName ?? rentalCompany,
        widget.liveCatalog ? 0 : 15,
        widget.liveCatalog
            ? ''
            : 'Demo cancellation: free up to 24 hours before pickup.',
      ),
      _ => (
        ReservationKind.tour,
        listing.tour?.agencyName ?? 'Hunza Trails Travel',
        widget.liveCatalog ? 0 : 10,
        widget.liveCatalog
            ? ''
            : 'Demo cancellation: free up to 7 days before departure.',
      ),
    };
    final result = await Navigator.of(context).push<BookingExit>(
      MaterialPageRoute(
        builder: (context) => ReservationFlow(
          tour: listing.tour,
          tourOffers: _agencyOffers,
          service: (
            kind: kind,
            name: rental?.name ?? selectedRoom?.name ?? listing.name,
            provider: provider,
            location: listing.location,
            image: rental?.image ?? selectedRoom?.image ?? listing.image,
            rate: rental?.dailyRate ?? selectedRoom?.rate ?? listing.unitPrice,
            promotionPercent: promotion,
            policy: policy,
          ),
          repository: _bookingRepository,
          traveler: _name,
          rental: rental,
          property: kind == ReservationKind.stay ? property : null,
          roomId: selectedRoom?.id,
          onStayBookingCreated: widget.onStayBookingCreated,
          onViewBooking: (reference) {
            if (!mounted) return;
            setState(() => _bookingFocus = reference);
          },
        ),
      ),
    );
    if (mounted) {
      setState(() {
        if (result == BookingExit.bookings) _tab = 3;
        if (result == BookingExit.home) {
          _tab = 0;
          _category = ServiceType.all;
        }
      });
    }
    return result;
  }

  Listing _stayListing({required DemoProperty property, RoomType? room}) {
    final profile = property.profile;
    final rate =
        room?.rate ??
        property.activeRooms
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
      demoRating: property.reviewCount > 0 ? property.rating : 0,
      image: room?.image ?? profile.cover,
      type: ServiceType.stays,
      room: room,
      property: property,
      rental: null,
      tour: null,
    );
  }

  Iterable<Listing> get _catalog => [
    for (final tour in _tours)
      (
        name: tour.package.title,
        location: tour.package.destination,
        price: 'Rs. ${tour.package.price} / person',
        unitPrice: tour.package.price,
        demoRating: 0.0,
        image: tour.package.image,
        type: ServiceType.packages,
        room: null,
        property: null,
        rental: null,
        tour: tour,
      ),
    for (final property
        in !widget.liveCatalog && widget.guestHouses.isEmpty
            ? [widget.property]
            : widget.guestHouses)
      for (final room in property.activeRooms.toList().reversed)
        if (room.advertisementPhoto != null)
          _stayListing(property: property, room: room),
    for (final property
        in !widget.liveCatalog && widget.guestHouses.isEmpty
            ? [widget.property]
            : widget.guestHouses)
      if (property.activeRooms.isNotEmpty) _stayListing(property: property),
    if (!widget.liveCatalog)
      ...demoListings.where((listing) => listing.type != ServiceType.stays),
    for (final vehicle in _vehicles)
      (
        name: vehicle.name,
        location: vehicle.location,
        price: vehicle.priceLabel,
        unitPrice: vehicle.dailyRate,
        demoRating: 0.0,
        image: vehicle.image,
        type: ServiceType.cars,
        room: null,
        property: null,
        rental: vehicle,
        tour: null,
      ),
  ];

  Iterable<Listing> get _results => _catalog.where(
    (listing) =>
        (_category == ServiceType.all || listing.type == _category) &&
        ('${listing.name} ${listing.location} ${listing.rental?.companyName ?? ''} ${listing.tour?.agencyName ?? ''}'
            .toLowerCase()
            .contains(_query.trim().toLowerCase())),
  );

  void _openExplore({ServiceType? category}) {
    setState(() {
      _tab = 1;
      _query = '';
      _serviceSearch.clear();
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
                        _requestBooking(
                          _stayListing(property: widget.property, room: room),
                        );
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

  void _showLiveOffer(TravelerOffer offer) {
    final matching = _catalog.where((listing) {
      if (offer.agency)
        return listing.tour?.ownerUid == offer.ownerUid &&
            (offer.eligibleIds.isEmpty ||
                offer.eligibleIds.contains(listing.tour?.package.id));
      if (offer.rental) {
        final vehicle = listing.rental;
        return vehicle?.ownerUid == offer.ownerUid &&
            (offer.vehicleTypes.isEmpty ||
                offer.vehicleTypes.contains(vehicle?.category));
      }
      return listing.property?.propertyId == offer.ownerUid &&
          listing.room != null &&
          (offer.eligibleIds.isEmpty ||
              offer.eligibleIds.contains(listing.room!.id));
    }).toList();
    final dates = MaterialLocalizations.of(context);
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(title: Text(offer.title)),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: SafarPhoto(offer.image, height: 200, fit: BoxFit.cover),
              ),
              const SizedBox(height: 16),
              Text(
                offer.savings,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              Text(offer.description),
              if (!offer.activeAt(DateTime.now()))
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Upcoming offer. The discount becomes available on the start date.',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              const SizedBox(height: 12),
              Text(
                '${dates.formatMediumDate(offer.start)} – ${dates.formatMediumDate(offer.end)}',
              ),
              if (offer.agency)
                Text('Minimum ${offer.minimumTravelers} traveler(s)'),
              if (!offer.rental && !offer.agency)
                Text(
                  'Minimum ${offer.minNights} night(s), ${offer.minRooms} room(s)',
                ),
              if (offer.vehicleTypes.isNotEmpty)
                Text('Vehicle types: ${offer.vehicleTypes.join(', ')}'),
              if (offer.terms.isNotEmpty) Text(offer.terms),
              const SizedBox(height: 16),
              Text(
                offer.agency
                    ? 'Available Packages'
                    : offer.rental
                    ? 'Available Vehicles'
                    : 'Rooms',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (matching.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text('No matching services are currently available.'),
                ),
              for (final listing in matching)
                Card.outlined(
                  child: ListTile(
                    leading: SizedBox(
                      width: 60,
                      child: SafarPhoto(listing.image),
                    ),
                    title: Text(listing.name),
                    subtitle: Text(listing.price),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _openListing(listing),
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
    final property = listing.property ?? widget.property;
    final (subtitle, description, features) = switch (listing.type) {
      ServiceType.stays => (
        property.profile.name,
        room?.description ?? property.profile.description,
        [
          for (final label
              in (room?.amenities ?? property.profile.amenities)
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
        listing.rental?.companyName ?? rentalCompany,
        listing.rental?.description ?? '',
        [
          (
            Icons.airline_seat_recline_normal,
            '${listing.rental?.seats ?? 5} seats',
          ),
          (
            Icons.settings_outlined,
            listing.rental?.transmission ?? 'Automatic',
          ),
          (Icons.local_gas_station_outlined, listing.rental?.fuel ?? 'Petrol'),
        ],
      ),
      _ => (
        listing.tour?.agencyName ?? 'Hunza Trails Travel',
        listing.tour?.package.description ??
            'A guided tour with local support.',
        [
          if (listing.tour != null)
            for (final included in listing.tour!.package.inclusions)
              (Icons.check_circle_outline, included)
          else
            (Icons.calendar_today_outlined, 'Scheduled tour'),
        ],
      ),
    };
    final isRental = listing.type == ServiceType.cars;
    final feedbackKey = _feedbackKey(listing);
    final book = await Navigator.of(context).push<Object>(
      MaterialPageRoute(
        builder: (context) => ServiceDetails(
          providerUid:
              listing.property?.propertyId ??
              listing.rental?.ownerUid ??
              listing.tour?.ownerUid,
          providerKind: listing.type == ServiceType.stays
              ? ReservationKind.stay
              : listing.type == ServiceType.cars
              ? ReservationKind.car
              : ReservationKind.tour,
          title: listing.name,
          subtitle: subtitle,
          image: listing.image,
          propertyImage: listing.type == ServiceType.stays
              ? property.profile.cover
              : null,
          description: description,
          amenities: features,
          price: listing.price,
          location: listing.location,
          rental: isRental ? listing.rental ?? demoFleet.first : null,
          rentalFleet: widget.liveCatalog
              ? _vehicles
                    .where((v) => v.ownerUid == listing.rental?.ownerUid)
                    .toList()
              : null,
          guestHouse: listing.type == ServiceType.stays,
          roomPhotos: listing.tour != null
              ? [listing.tour!.package.image, ...listing.tour!.package.images]
              : room == null
              ? null
              : <String>{room.image, ...room.photos}.toList(),
          propertyRooms: listing.type == ServiceType.stays
              ? property.activeRooms.toList()
              : const [],
          selectedRoom: room,
          onBookNow: (selection) => _requestBooking(
            listing,
            rental: selection is RentalVehicle ? selection : null,
            room: selection is RoomType ? selection : null,
          ),
          propertyContact: listing.type == ServiceType.stays
              ? [
                  property.profile.contact,
                  property.profile.email,
                ].where((value) => value.isNotEmpty).join('\n')
              : listing.tour?.phone ?? '',
          propertyPolicies: listing.type == ServiceType.stays
              ? property.profile.policies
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
    if (book is BookingExit) return;
    if (book is RentalVehicle) {
      _requestBooking(listing, rental: book);
    } else if (book is RoomType) {
      _requestBooking(listing, room: book);
    } else if (book == true) {
      _requestBooking(listing);
    }
  }

  String _feedbackKey(Listing listing) => listing.type == ServiceType.cars
      ? '${listing.rental?.ownerUid ?? rentalCompany}/${listing.rental?.id ?? listing.name}'
      : listing.name;

  @override
  Widget build(BuildContext context) {
    if (!widget.liveCatalog) return _buildContent(context);
    return StreamBuilder<List<TravelerOffer>>(
      stream: _stayOffers,
      builder: (context, stays) => StreamBuilder<List<TravelerOffer>>(
        stream: _rentalOffers,
        builder: (context, rentals) {
          _liveOffers = [...?stays.data, ...?rentals.data, ..._agencyOffers]
              .where(
                (offer) =>
                    offer.activeAt(DateTime.now()) ||
                    (offer.agency &&
                        !DateTime(
                          offer.end.year,
                          offer.end.month,
                          offer.end.day + 1,
                        ).isBefore(DateTime.now())),
              )
              .toList();
          return Column(
            children: [
              if (stays.hasError || rentals.hasError)
                MaterialBanner(
                  content: Text(
                    'Deals could not be loaded. Please reopen this screen shortly.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => setState(() {
                        _stayOffers = TravelerOfferRepository().watch(
                          rental: false,
                        );
                        _rentalOffers = TravelerOfferRepository().watch(
                          rental: true,
                        );
                      }),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              Expanded(child: _buildLiveCatalog(context)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildLiveCatalog(BuildContext context) {
    return StreamBuilder<List<RentalVehicle>>(
      stream: _rentalCatalog,
      builder: (context, snapshot) {
        _vehicles = snapshot.data ?? [];
        return Column(
          children: [
            if (snapshot.hasError)
              MaterialBanner(
                content: Text(
                  'Rental vehicles could not be loaded. Please try again shortly.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => setState(() {
                      _rentalCatalog = RentalDirectoryRepository()
                          .watchListed();
                    }),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            Expanded(child: _buildContent(context)),
          ],
        );
      },
    );
  }

  Widget _buildContent(BuildContext context) {
    final bannerListings = <Listing>[];
    final bannerOwners = <String>{};
    for (final listing in _catalog) {
      final owner =
          listing.property?.propertyId ??
          listing.rental?.ownerUid ??
          listing.tour?.ownerUid;
      if (owner != null &&
          listing.image.startsWith('https://') &&
          bannerOwners.add(owner))
        bannerListings.add(listing);
    }
    final destination = _destinations[_category];
    return SafarAdaptiveScaffold(
      workspace: 'Traveler',
      appBar: AppBar(
        title: _tab == 0
            ? Row(children: [const SafarLogo(height: 38)])
            : Text(
                const ['', 'Explore', 'Guide', 'My Bookings', 'Profile'][_tab],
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
        2 => SafarGuideTab(
          onPackage: (ownerUid, packageId) {
            final selected = _catalog
                .where(
                  (l) =>
                      l.tour?.ownerUid == ownerUid &&
                      l.tour?.package.id == packageId,
                )
                .firstOrNull;
            if (selected != null) {
              _openListing(selected);
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'This package is no longer available. Refresh Explore to see the latest options.',
                  ),
                ),
              );
            }
          },
          onSave: (plan) => setState(() => _plans.insert(0, plan)),
        ),
        3 => BookingsTab(
          key: ValueKey(_bookingFocus),
          initialReference: _bookingFocus,
          bookings: _bookings,
          onStatusChanged:
              widget.onBookingStatusChanged ??
              (booking, status) async {
                _bookingRepository.updateStatus(booking, status);
              },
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
          onPersistSave: widget.onPersistSave,
        ),
        _ => ListView(
          key: ValueKey(_tab),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
          children: [
            if (widget.loadingStays)
              const LinearProgressIndicator(
                semanticsLabel: 'Loading guest houses',
              ),
            if (widget.stayLoadFailed)
              ListTile(
                leading: const Icon(Icons.wifi_off_outlined),
                title: const Text('Guest houses could not be loaded.'),
                trailing: TextButton(
                  onPressed: widget.onRetryStays,
                  child: const Text('Retry'),
                ),
              ),
            if (_tourError != null)
              const ListTile(
                leading: Icon(Icons.info_outline),
                title: Text(
                  'Travel packages could not be loaded. Check your connection and reopen Explore.',
                ),
              ),
            if (_tab == 0) ...[
              Text(
                'Hello, ${_name.trim().isEmpty ? 'Traveler' : _name.trim()}!',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const Text('Ready for your next adventure in Pakistan?'),
              const SizedBox(height: 16),
              ProviderBannerCarousel(
                items: [
                  for (final listing in bannerListings.take(8))
                    (
                      image:
                          listing.property?.profile.cover.startsWith(
                                'https://',
                              ) ==
                              true
                          ? listing.property!.profile.cover
                          : listing.image,
                      title: listing.name,
                      subtitle: '${listing.location} \u00b7 ${listing.price}',
                      onTap: () => _openListing(listing),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              SafarSearchField(
                key: const ValueKey('traveler-home-search'),
                controller: _serviceSearch,
                placeholder: 'Search stays, cars and packages',
                onChanged: (value) => setState(() {
                  _query = value;
                  _category = ServiceType.all;
                }),
                onSubmitted: (value) => setState(() {
                  _query = value;
                  _tab = 1;
                  _category = ServiceType.all;
                }),
              ),
            ] else
              SafarSearchField(
                controller: _serviceSearch,
                placeholder: 'Search destinations and services',
                onChanged: (value) => setState(() => _query = value),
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
            if (_tab == 0 || _category == ServiceType.offers) ...[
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
                        for (final offer
                            in widget.liveCatalog
                                ? <PropertyDeal>[]
                                : widget.property.activeDeals(
                                    DateTime.now(),
                                    _bookingRepository,
                                  ))
                          (
                            title:
                                '${offer.title} · ${offer.value}${offer.kind == DealDiscount.percent ? '% off' : ' PKR off'}',
                            image: offer.image,
                            subtitle: 'View offer',
                            action: () => _showOffer(offer),
                          ),
                        for (final offer in _liveOffers)
                          (
                            title: '${offer.title} · ${offer.savings}',
                            image: offer.image,
                            subtitle: offer.activeAt(DateTime.now())
                                ? 'View offer'
                                : 'Starts ${MaterialLocalizations.of(context).formatMediumDate(offer.start)}',
                            action: () => _showLiveOffer(offer),
                          ),
                        for (final offer
                            in widget.liveCatalog ? const [] : _deals)
                          (
                            title: offer.title,
                            image: offer.image,
                            subtitle: 'Preview offer',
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
                              subtitle: deal.subtitle,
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
              if (!widget.liveCatalog)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text('Demo listings'),
                ),
              if (_results.isEmpty)
                const Text('No services match your search.'),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = _tab == 0
                      ? 2
                      : constraints.maxWidth >= 1000
                      ? 3
                      : constraints.maxWidth >= 680
                      ? 2
                      : 1;
                  final width =
                      (constraints.maxWidth - 16 * (columns - 1)) / columns;
                  return Wrap(
                    spacing: 16,
                    runSpacing: 16,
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
            label: 'Guide',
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
    final uri = Uri.tryParse(image);
    final ImageProvider bannerImage =
        uri != null &&
            uri.hasAuthority &&
            (uri.scheme == 'https' || uri.scheme == 'http')
        ? NetworkImage(image)
        : AssetImage(
            image.startsWith('assets/') ? image : 'assets/images/$image.jpg',
          );
    return Container(
      constraints: BoxConstraints(minHeight: action == null ? 178 : 140),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: const Color(0xFF0B3F46),
        image: DecorationImage(
          image: bannerImage,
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
                  SizedBox(
                    height: 40,
                    child: Text(
                      listing.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  Text(
                    listing.location,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  ProviderRating(
                    ownerUid:
                        listing.property?.propertyId ??
                        listing.rental?.ownerUid ??
                        listing.tour?.ownerUid,
                    kind: listing.type == ServiceType.stays
                        ? ReservationKind.stay
                        : listing.type == ServiceType.cars
                        ? ReservationKind.car
                        : ReservationKind.tour,
                  ),
                  SizedBox(
                    height: 40,
                    child: Text(
                      listing.price,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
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
}
