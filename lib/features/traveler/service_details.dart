import '../../core/platform/safar_method_channel.dart';
import '../bookings/booking_model.dart';
import 'provider_reviews.dart';
import 'public_provider_repository.dart';
import 'live_travel_pages.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/safar_theme.dart';
import '../../core/widgets/safar_photo.dart';
import '../bookings/rental_vehicle.dart';
import '../bookings/reservation_flow.dart';
import '../guest_house_owner/owner_demo_data.dart';
import 'rental_vehicle_details.dart';

typedef ServiceFeedback = ({int stars, String comment});

class ServiceDetails extends StatefulWidget {
  const ServiceDetails({
    super.key,
    required this.title,
    required this.subtitle,
    required this.image,
    required this.description,
    required this.amenities,
    required this.price,
    required this.location,
    required this.isFavorite,
    required this.onFavorite,
    required this.feedback,
    required this.onFeedback,
    this.rental,
    this.rentalDetails,
    this.guestHouse = false,
    this.propertyContact = '',
    this.propertyPolicies = '',
    this.roomPhotos,
    this.propertyImage,
    this.propertyRooms = const [],
    this.selectedRoom,
    this.roomDetail = false,
    this.onBookNow,
    this.rentalFleet,
    this.providerUid,
    this.providerKind = ReservationKind.stay,
  });

  final String? providerUid;
  final ReservationKind providerKind;
  final String title;
  final String subtitle;
  final String image;
  final String description;
  final List<(IconData, String)> amenities;
  final String price;
  final String location;
  final bool isFavorite;
  final VoidCallback onFavorite;
  final ServiceFeedback? feedback;
  final ValueChanged<ServiceFeedback> onFeedback;
  final RentalVehicle? rental;
  final List<RentalVehicle>? rentalFleet;
  final RentalVehicle? rentalDetails;
  final bool guestHouse;
  final String propertyContact;
  final String propertyPolicies;
  final List<String>? roomPhotos;
  final String? propertyImage;
  final List<RoomType> propertyRooms;
  final RoomType? selectedRoom;
  final bool roomDetail;
  final Future<BookingExit?> Function(Object?)? onBookNow;

  @override
  State<ServiceDetails> createState() => _ServiceDetailsState();
}

class _ServiceDetailsState extends State<ServiceDetails> {
  static const _propertyGallery = [
    ('guest_exterior', 'Guest house exterior'),
    ('guest_room', 'Guest room'),
    ('guest_terrace', 'Valley terrace'),
  ];

  List<(String, String)> get _gallery => widget.roomPhotos == null
      ? _propertyGallery
      : [
          for (final (index, photo) in widget.roomPhotos!.indexed)
            (photo, 'Room photo ${index + 1}'),
        ];

  final _photosKey = GlobalKey();
  final _reviewsKey = GlobalKey();
  final _fleetKey = GlobalKey();
  RentalVehicle? get _selectedCar => widget.rental;
  _FleetFilter _fleetFilter = _FleetFilter.all;
  _RoomFilter _roomFilter = _RoomFilter.all;
  static const _buttonText = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w700,
  );
  static const _contactChannel = SafarMethodChannel('safar/contact');

  void _jumpTo(GlobalKey key) {
    final target = key.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOut,
    );
  }

  Future<void> _contact() async {
    try {
      var raw = widget.propertyContact;
      if (widget.providerUid != null) {
        final profile = await PublicProviderRepository.load(
          widget.providerUid!,
        );
        if ((profile?['phone'] as String? ?? '').isNotEmpty)
          raw = profile!['phone'] as String;
      }
      final phone = normalizeProviderPhone(raw);
      if (!mounted) return;
      if (phone == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'This provider has not added a valid contact number yet.',
            ),
          ),
        );
        return;
      }
      final action = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text(
                  widget.subtitle,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(phone),
              ),
              ListTile(
                leading: const Icon(Icons.call_outlined),
                title: const Text('Call Provider'),
                subtitle: const Text('Open your phone dialer'),
                onTap: () => Navigator.pop(ctx, 'call'),
              ),
              ListTile(
                leading: const _WhatsAppIcon(),
                title: const Text('Chat on WhatsApp'),
                onTap: () => Navigator.pop(ctx, 'whatsapp'),
              ),
            ],
          ),
        ),
      );
      if (action == null) return;
      await _contactChannel.invokeMethod<void>('contactProvider', {
        'phone': phone,
        'action': action,
        'message':
            'Hello! I would like to ask about ${widget.rentalDetails?.name ?? _selectedCar?.name ?? widget.title}.',
      });
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Contact could not be opened. Check the provider number and try again.',
            ),
          ),
        );
    }
  }

  Widget _guestHouseActions() => Card.outlined(
    margin: EdgeInsets.zero,
    color: Theme.of(context).colorScheme.surfaceContainerLow,
    child: Padding(
      padding: const EdgeInsets.all(9),
      child: Row(
        children: [
          Expanded(
            child: FilledButton.tonalIcon(
              onPressed: widget.roomDetail
                  ? () => Navigator.pop(context)
                  : () => _jumpTo(_fleetKey),
              icon: const Icon(Icons.bed_outlined),
              label: const Text('Rooms'),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _contact,
              icon: const _WhatsAppIcon(),
              label: const Text('Contact'),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _rentalActions({required bool vehicleDetail}) => Card.outlined(
    margin: EdgeInsets.zero,
    color: Theme.of(context).colorScheme.surfaceContainerLow,
    child: Padding(
      padding: const EdgeInsets.all(9),
      child: Row(
        children: [
          Expanded(
            child: FilledButton.tonalIcon(
              onPressed: vehicleDetail
                  ? () => Navigator.pop(context, _CompanySection.fleet)
                  : () => _jumpTo(_fleetKey),
              icon: const Icon(Icons.directions_car_outlined),
              label: const Text('Services'),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _contact,
              icon: const _WhatsAppIcon(),
              label: const Text('Contact'),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _packageActions() => Card.outlined(
    margin: EdgeInsets.zero,
    color: Theme.of(context).colorScheme.surfaceContainerLow,
    child: Padding(
      padding: const EdgeInsets.all(9),
      child: Row(
        children: [
          Expanded(
            child: FilledButton.tonalIcon(
              onPressed: () => _jumpTo(_fleetKey),
              icon: const Icon(Icons.route_outlined),
              label: const Text('Package'),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _contact,
              icon: const _WhatsAppIcon(),
              label: const Text('Contact'),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _locationWeatherActions() => Card.outlined(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(9),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _showLocation,
              icon: const Icon(Icons.location_on_outlined),
              label: const Text('Location'),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _showWeather,
              icon: const Icon(Icons.wb_cloudy_outlined),
              label: const Text('Weather'),
            ),
          ),
        ],
      ),
    ),
  );

  Future<void> _showLocation() => Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (context) => ProviderLocationPage(
        location: widget.location,
        title: _guestHouse ? 'Guest house location' : 'Rental location',
      ),
    ),
  );

  Future<void> _showWeather() => Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (context) => ProviderWeatherPage(location: widget.location),
    ),
  );

  Widget _sectionCard(String title, List<Widget> children, {Key? key}) =>
      Card.outlined(
        key: key,
        margin: EdgeInsets.zero,
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              ...children,
            ],
          ),
        ),
      );

  bool get _guestHouse => widget.guestHouse;
  bool get _travelPackage => !_guestHouse && widget.rental == null;

  Future<void> _showPhotoGallery(int initialIndex) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) =>
            _PhotoGalleryPage(photos: _gallery, initialIndex: initialIndex),
      ),
    );
  }

  Future<void> _openRoomDetails(RoomType room) async {
    final result = await Navigator.of(context).push<Object>(
      MaterialPageRoute(
        builder: (context) => ServiceDetails(
          providerUid: widget.providerUid,
          providerKind: widget.providerKind,
          title: widget.subtitle,
          subtitle: widget.subtitle,
          image: widget.propertyImage ?? widget.image,
          propertyImage: widget.propertyImage,
          description: room.description,
          amenities: _amenitiesFor(room.amenities),
          price: 'Rs. ${_formatPrice(room.rate)} / night',
          location: widget.location,
          isFavorite: _favorite,
          onFavorite: _toggleFavorite,
          feedback: _feedback,
          onFeedback: widget.onFeedback,
          guestHouse: true,
          propertyContact: widget.propertyContact,
          propertyPolicies: room.policies,
          roomPhotos: <String>{room.image, ...room.photos}.toList(),
          propertyRooms: widget.propertyRooms,
          selectedRoom: room,
          roomDetail: true,
          onBookNow: widget.onBookNow,
        ),
      ),
    );
    if (!mounted || result == null) return;
    Navigator.pop(context, result);
  }

  Future<void> _bookNow(Object? selection) async {
    final handler = widget.onBookNow;
    if (handler == null) {
      Navigator.pop(context, selection);
      return;
    }
    final result = await handler(selection);
    if (mounted && result != null) Navigator.pop(context, result);
  }

  static String _formatPrice(int value) => value.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );

  static List<(IconData, String)> _amenitiesFor(String amenities) => [
    for (final label in amenities.split(',').map((value) => value.trim()))
      if (label.isNotEmpty)
        (
          switch (label.toLowerCase()) {
            'wi-fi' || 'wifi' => Icons.wifi,
            'air conditioning' || 'ac' => Icons.ac_unit,
            'heating' || 'heater' => Icons.local_fire_department_outlined,
            'parking' => Icons.local_parking,
            'breakfast' => Icons.free_breakfast_outlined,
            'mountain view' => Icons.landscape_outlined,
            _ => Icons.check_circle_outline,
          },
          label,
        ),
  ];

  Widget _roomCard(RoomType room, {String eyebrow = 'More room'}) =>
      _RoomSummaryCard(
        room: room,
        eyebrow: eyebrow,
        onTap: () => _openRoomDetails(room),
      );

  List<RoomType> _moreRooms(RoomType? selectedRoom) => widget.propertyRooms
      .where((room) => room.active && room.id != selectedRoom?.id)
      .where(
        (room) => switch (_roomFilter) {
          _RoomFilter.all => true,
          _RoomFilter.available => room.units > 0,
          _RoomFilter.standard => room.category == RoomCategory.standard,
          _RoomFilter.deluxe => room.category == RoomCategory.deluxe,
          _RoomFilter.basic => room.category == RoomCategory.basic,
        },
      )
      .toList();

  Future<void> _viewAllRooms(List<RoomType> rooms) async {
    final selected = await Navigator.of(context).push<RoomType>(
      MaterialPageRoute(builder: (context) => _AllGuestRoomsPage(rooms: rooms)),
    );
    if (mounted && selected != null) _openRoomDetails(selected);
  }

  Widget _guestHouseContent(TextStyle? heading, ColorScheme colors) {
    final rooms = widget.propertyRooms.where((room) => room.active).toList();
    final selectedRoom = widget.selectedRoom ?? rooms.firstOrNull;
    final moreRooms = _moreRooms(selectedRoom);
    final allMoreRooms = rooms
        .where((room) => room.id != selectedRoom?.id)
        .toList();
    if (widget.roomDetail && selectedRoom != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionCard('Room overview', [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: SizedBox.square(
                      dimension: 42,
                      child: Icon(
                        Icons.bed_outlined,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          selectedRoom.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${selectedRoom.category?.label ?? 'Guest room'} · ${selectedRoom.roomNumber == null ? selectedRoom.beds : 'Room ${selectedRoom.roomNumber}'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            const SizedBox(height: 5),
            Text(
              selectedRoom.description.isEmpty
                  ? widget.description
                  : selectedRoom.description,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(height: 1.45),
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, _) => GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                mainAxisExtent: 72,
                children: [
                  _roomFact(
                    Icons.meeting_room_outlined,
                    'Room',
                    selectedRoom.roomNumber ?? 'Guest room',
                  ),
                  _roomFact(
                    Icons.category_outlined,
                    'Room type',
                    selectedRoom.category?.label ?? 'Guest room',
                  ),
                  _roomFact(Icons.bed_outlined, 'Beds', selectedRoom.beds),
                  _roomFact(
                    Icons.people_outline,
                    'Capacity',
                    '${selectedRoom.capacity} guests',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${selectedRoom.adults} adults · ${selectedRoom.children} children',
            ),
          ]),
          const SizedBox(height: 12),
          _sectionCard('Amenities', [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                spacing: 8,
                children: [
                  for (final (icon, name) in _amenitiesFor(
                    selectedRoom.amenities,
                  ))
                    _roomAmenity(icon, name),
                ],
              ),
            ),
          ]),
          const SizedBox(height: 12),
          Row(
            key: _photosKey,
            children: [
              Expanded(child: Text('Room images', style: heading)),
              Text(
                '${_gallery.length} photos',
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(color: colors.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _guestPhotos(),
          if (selectedRoom.policies.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            _policyCard(selectedRoom.policies),
          ],
          const SizedBox(height: 16),
          _guestReviewsSection(heading),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _locationWeatherActions(),
        const SizedBox(height: 14),
        if (selectedRoom != null) ...[
          Text('Selected room', style: heading),
          const SizedBox(height: 8),
          _roomCard(selectedRoom, eyebrow: 'Recommended for your stay'),
        ] else
          _sectionCard('About', [Text(widget.description)]),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text('More Rooms', key: _fleetKey, style: heading),
            ),
            TextButton.icon(
              onPressed: allMoreRooms.isEmpty
                  ? null
                  : () => _viewAllRooms(allMoreRooms),
              icon: const Icon(Icons.arrow_forward_rounded, size: 18),
              label: const Text('View All'),
            ),
          ],
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final filter in _RoomFilter.values) ...[
                if (filter != _RoomFilter.values.first)
                  const SizedBox(width: 7),
                ChoiceChip(
                  label: Text(filter.label),
                  selected: _roomFilter == filter,
                  onSelected: (_) => setState(() => _roomFilter = filter),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (moreRooms.isEmpty)
          const Text('No other rooms match this filter.')
        else
          for (final (index, room) in moreRooms.take(5).indexed) ...[
            _roomCard(room),
            if (index < moreRooms.take(5).length - 1) const SizedBox(height: 9),
          ],
        const SizedBox(height: 16),
        _guestReviewsSection(heading),
      ],
    );
  }

  Widget _liveReviews() => ProviderReviewsSection(
    ownerUid: widget.providerUid,
    kind: widget.providerKind,
  );

  Widget _guestReviewsSection(TextStyle? heading) => Column(
    key: _reviewsKey,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Ratings & reviews', style: heading),
      const SizedBox(height: 8),
      _liveReviews(),
    ],
  );

  Widget _roomFact(IconData icon, String label, String value) => Container(
    constraints: const BoxConstraints(minWidth: 112),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 17, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 6),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.labelSmall),
            Text(
              value,
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _roomAmenity(IconData icon, String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 17, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 7),
        Text(label, style: Theme.of(context).textTheme.labelLarge),
      ],
    ),
  );

  Widget _guestPhotos() => SizedBox(
    height: 154,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: _gallery.length,
      separatorBuilder: (context, index) => const SizedBox(width: 10),
      itemBuilder: (context, index) => SizedBox(
        width: 224,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: _photo(index),
        ),
      ),
    ),
  );

  Widget _policyCard(String policies) => Card.outlined(
    margin: EdgeInsets.zero,
    color: Theme.of(context).colorScheme.surfaceContainerLow,
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(13),
            ),
            child: SizedBox.square(
              dimension: 42,
              child: Icon(
                Icons.verified_user_outlined,
                color: Theme.of(context).colorScheme.onSecondaryContainer,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Policies & notes',
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 5),
                Text(
                  policies,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    height: 1.4,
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

  Iterable<RentalVehicle> get _otherCars =>
      (widget.rentalFleet ?? demoFleet).where(
        (vehicle) =>
            vehicle.id != _selectedCar?.id &&
            switch (_fleetFilter) {
              _FleetFilter.all => true,
              _FleetFilter.selfDrive => vehicle.selfDrive,
              _FleetFilter.withDriver => vehicle.hasDriver,
            },
      );

  Future<void> _viewRental(RentalVehicle vehicle) async {
    final result = await Navigator.of(context).push<Object>(
      MaterialPageRoute(
        builder: (context) => ServiceDetails(
          providerUid: widget.providerUid,
          providerKind: widget.providerKind,
          title: widget.title,
          subtitle: widget.subtitle,
          image: widget.image,
          description: widget.description,
          amenities: widget.amenities,
          price: widget.price,
          location: widget.location,
          isFavorite: _favorite,
          onFavorite: _toggleFavorite,
          feedback: _feedback,
          onFeedback: widget.onFeedback,
          rental: widget.rental,
          rentalDetails: vehicle,
          rentalFleet: widget.rentalFleet,
          onBookNow: widget.onBookNow,
        ),
      ),
    );
    if (!mounted) return;
    if (result case BookingExit()) {
      Navigator.pop(context, result);
      return;
    }
    switch (result) {
      case RentalVehicle():
        Navigator.pop(context, result);
      case _CompanySection.fleet:
        _jumpTo(_fleetKey);
      case _CompanySection.reviews:
        _jumpTo(_reviewsKey);
    }
  }

  void _toggleFavorite() {
    widget.onFavorite();
    setState(() => _favorite = !_favorite);
  }

  Widget _rentalCard(RentalVehicle vehicle, {required bool selected}) {
    final theme = Theme.of(context);
    return Card.outlined(
      key: ValueKey(vehicle.id),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _viewRental(vehicle),
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: SizedBox(
                  width: 104,
                  height: selected ? 124 : 112,
                  child: SafarPhoto(
                    vehicle.image,
                    fit: BoxFit.cover,
                    semanticLabel: vehicle.name,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      selected ? 'SELECTED VEHICLE' : 'AVAILABLE VEHICLE',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w800,
                        letterSpacing: .5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      vehicle.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      vehicle.specifications,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      vehicle.rentalTypes,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (selected && vehicle.chauffeurCharge != null)
                      Text(
                        'Driver: PKR ${vehicle.chauffeurCharge} / day',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                    const SizedBox(height: 6),
                    Text(
                      vehicle.priceLabel,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: safarCoral,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fleetCards(List<RentalVehicle> vehicles) => Column(
    children: [
      for (final (index, vehicle) in vehicles.indexed) ...[
        if (index > 0) const SizedBox(height: 9),
        _rentalCard(vehicle, selected: false),
      ],
    ],
  );

  Widget _rentalContent(TextStyle? heading) {
    final vehicle = _selectedCar;
    final otherVehicles = _otherCars.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _locationWeatherActions(),
        const SizedBox(height: 14),
        if (vehicle != null) ...[
          Text('Selected Vehicle', style: heading),
          const SizedBox(height: 8),
          _rentalCard(vehicle, selected: true),
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text('More Vehicles', key: _fleetKey, style: heading),
            ),
            TextButton.icon(
              onPressed: otherVehicles.isEmpty
                  ? null
                  : () => _viewAllRentalVehicles(otherVehicles),
              icon: const Icon(Icons.arrow_forward_rounded, size: 18),
              label: const Text('View All'),
            ),
          ],
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final filter in _FleetFilter.values) ...[
                if (filter != _FleetFilter.values.first)
                  const SizedBox(width: 7),
                ChoiceChip(
                  label: Text(filter.label),
                  selected: _fleetFilter == filter,
                  onSelected: (_) => setState(() => _fleetFilter = filter),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (otherVehicles.isEmpty)
          const Text('No other vehicles match this filter.')
        else
          _fleetCards(otherVehicles.take(5).toList()),
        const SizedBox(height: 16),
        Text('Ratings & Reviews', key: _reviewsKey, style: heading),
        const SizedBox(height: 8),
        _liveReviews(),
      ],
    );
  }

  Future<void> _viewAllRentalVehicles(List<RentalVehicle> vehicles) async {
    final selected = await Navigator.of(context).push<RentalVehicle>(
      MaterialPageRoute(
        builder: (context) => _AllRentalVehiclesPage(vehicles: vehicles),
      ),
    );
    if (mounted && selected != null) _viewRental(selected);
  }

  Widget _packageContent(ColorScheme colors) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _sectionCard('Package Overview', [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Chip(
              avatar: const Icon(Icons.place_outlined, size: 17),
              label: Text(widget.location),
            ),
            const Chip(
              avatar: Icon(Icons.business_outlined, size: 17),
              label: Text('Travel Agency'),
            ),
          ],
        ),
      ], key: _fleetKey),
      const SizedBox(height: 12),
      _sectionCard('Trip Highlights', [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (icon, label) in widget.amenities) ...[
                SizedBox(
                  width: 72,
                  child: Column(
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.surface,
                          shape: BoxShape.circle,
                          border: Border.all(color: colors.outlineVariant),
                        ),
                        child: SizedBox.square(
                          dimension: 46,
                          child: Icon(icon, color: colors.primary),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.labelSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
      ]),
      const SizedBox(height: 12),
      _sectionCard('About This Trip', [Text(widget.description)]),
      const SizedBox(height: 12),
      _sectionCard('Departure Location', [
        Row(
          children: [
            Icon(Icons.location_on_outlined, color: colors.primary),
            const SizedBox(width: 8),
            Expanded(child: Text(widget.location)),
          ],
        ),
      ]),
      if (widget.propertyPolicies.trim().isNotEmpty) ...[
        const SizedBox(height: 12),
        _sectionCard('Booking Policies', [Text(widget.propertyPolicies)]),
      ],
      const SizedBox(height: 16),
    ],
  );
  Widget _photo(int index) {
    final (asset, label) = _gallery[index];
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Stack(
        fit: StackFit.expand,
        children: [
          SafarPhoto(asset, fit: BoxFit.cover, semanticLabel: label),
          Material(
            color: Colors.transparent,
            child: InkWell(onTap: () => _showPhotoGallery(index)),
          ),
        ],
      ),
    );
  }

  late bool _favorite = widget.isFavorite;
  late ServiceFeedback? _feedback = widget.feedback;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final vehicle = _selectedCar;
    final rental = vehicle != null;
    final details = widget.rentalDetails;
    final roomDetail =
        _guestHouse && widget.roomDetail && widget.selectedRoom != null;
    final heading = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w700,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(
          rental
              ? widget.subtitle
              : (_guestHouse ? widget.subtitle : widget.title),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: _favorite ? 'Remove favorite' : 'Add favorite',
            icon: Icon(_favorite ? Icons.favorite : Icons.favorite_border),
            color: theme.colorScheme.primary,
            onPressed: _toggleFavorite,
          ),
          IconButton(
            tooltip: 'Copy service details',
            icon: const Icon(Icons.share_outlined),
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(text: '${widget.title} · ${widget.location}'),
              );
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Service details copied')),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                alignment: Alignment.bottomLeft,
                children: [
                  SafarPhoto(
                    roomDetail
                        ? widget.selectedRoom!.image
                        : (_guestHouse
                              ? (widget.propertyImage ?? widget.image)
                              : widget.image),
                    width: double.infinity,
                    height: roomDetail ? 236 : 208,
                    fit: BoxFit.cover,
                  ),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(16, 36, 16, 16),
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
                          rental
                              ? widget.subtitle
                              : (_guestHouse ? widget.subtitle : widget.title),
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          rental
                              ? 'Car rentals in ${widget.location}'
                              : (_guestHouse && widget.selectedRoom != null
                                    ? '${widget.selectedRoom!.name} · ${widget.location}'
                                    : widget.subtitle),
                          style: const TextStyle(color: Colors.white),
                        ),
                        if (_guestHouse || rental || _travelPackage)
                          Align(
                            alignment: Alignment.centerRight,
                            child: ProviderRating(
                              ownerUid: widget.providerUid,
                              kind: widget.providerKind,
                              color: Colors.amber,
                              onTap: () => _jumpTo(_reviewsKey),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (_guestHouse) ...[
              const SizedBox(height: 10),
              _guestHouseActions(),
            ] else if (rental) ...[
              const SizedBox(height: 10),
              _rentalActions(vehicleDetail: details != null),
            ] else if (_travelPackage) ...[
              const SizedBox(height: 10),
              _packageActions(),
            ],
            const SizedBox(height: 12),
            if (details != null) ...[
              RentalVehicleDetails(vehicle: details),
              const SizedBox(height: 16),
              Text('Ratings & Reviews', key: _reviewsKey, style: heading),
              const SizedBox(height: 8),
              _liveReviews(),
            ] else if (rental)
              _rentalContent(heading)
            else if (_guestHouse) ...[
              _guestHouseContent(heading, colors),
            ] else if (_travelPackage) ...[
              _packageContent(colors),
            ] else ...[
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  if (!_guestHouse)
                    Chip(
                      avatar: const Icon(Icons.verified_outlined, size: 16),
                      label: const Text('Demo provider'),
                    ),
                  Chip(
                    avatar: const Icon(Icons.place_outlined, size: 16),
                    label: Text(widget.location),
                  ),
                  if (_guestHouse && widget.location == 'Karimabad, Hunza')
                    const Chip(
                      avatar: Icon(Icons.near_me_outlined, size: 16),
                      label: Text('2.4 km from Baltit Fort'),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              _sectionCard('Amenities & features', [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (icon, label) in widget.amenities)
                        SizedBox(
                          width: 67,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  color: colors.surface,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: colors.outlineVariant,
                                  ),
                                ),
                                child: SizedBox.square(
                                  dimension: 44,
                                  child: Icon(
                                    icon,
                                    size: 20,
                                    color: colors.primary,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                label,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              _sectionCard('About', [Text(widget.description)]),
              const SizedBox(height: 12),
              _sectionCard('Location', [
                Text(
                  _guestHouse && widget.location == 'Karimabad, Hunza'
                      ? 'Karimabad, Hunza · Approximately 2.4 km from Baltit Fort'
                      : widget.location,
                ),
                if (_guestHouse && widget.location == 'Karimabad, Hunza') ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.asset(
                      'assets/images/guest_location.jpg',
                      width: double.infinity,
                      height: 110,
                      fit: BoxFit.cover,
                      semanticLabel:
                          'Illustrated location of Hunza Valley Guest House',
                    ),
                  ),
                ],
              ]),
              if (widget.propertyContact.isNotEmpty) ...[
                const SizedBox(height: 12),
                _sectionCard('Property contact', [
                  Text(widget.propertyContact),
                ]),
              ],
              if (widget.propertyPolicies.isNotEmpty) ...[
                const SizedBox(height: 12),
                _sectionCard('Property policies', [
                  Text(widget.propertyPolicies),
                ]),
              ],
              const SizedBox(height: 12),
            ],
            if (details == null && !_guestHouse && !rental) ...[
              Text(
                _travelPackage ? 'Ratings & Reviews' : 'Traveler feedback',
                key: _travelPackage ? _reviewsKey : null,
                style: heading,
              ),
              const SizedBox(height: 6),
              _liveReviews(),
            ],
          ],
        ),
      ),
      bottomNavigationBar: (_guestHouse && widget.selectedRoom == null)
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                children: [
                  Text(
                    details?.priceLabel ??
                        vehicle?.priceLabel ??
                        (widget.selectedRoom == null
                            ? widget.price
                            : 'Rs. ${_formatPrice(widget.selectedRoom!.rate)} / night'),
                    style: theme.textTheme.titleMedium,
                  ),
                  FilledButton(
                    key: const ValueKey('service-details-book-now'),
                    style: FilledButton.styleFrom(
                      backgroundColor: safarCoral,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => _bookNow(
                      details ?? vehicle ?? widget.selectedRoom ?? true,
                    ),
                    child: const Text('Book Now', style: _buttonText),
                  ),
                ],
              ),
            ),
    );
  }
}

class _PhotoGalleryPage extends StatefulWidget {
  const _PhotoGalleryPage({required this.photos, required this.initialIndex});

  final List<(String, String)> photos;
  final int initialIndex;

  @override
  State<_PhotoGalleryPage> createState() => _PhotoGalleryPageState();
}

class _PhotoGalleryPageState extends State<_PhotoGalleryPage> {
  late final PageController _controller = PageController(
    initialPage: widget.initialIndex,
  );
  late int _index = widget.initialIndex;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      title: Text(widget.photos[_index].$2),
      centerTitle: true,
      actions: [
        Center(
          child: Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Text('${_index + 1} / ${widget.photos.length}'),
          ),
        ),
      ],
    ),
    body: PageView.builder(
      controller: _controller,
      itemCount: widget.photos.length,
      onPageChanged: (index) => setState(() => _index = index),
      itemBuilder: (context, index) => Center(
        child: InteractiveViewer(
          minScale: 0.8,
          maxScale: 4,
          child: SafarPhoto(
            widget.photos[index].$1,
            fit: BoxFit.contain,
            width: double.infinity,
            height: double.infinity,
            semanticLabel: widget.photos[index].$2,
          ),
        ),
      ),
    ),
  );
}

enum _CompanySection { fleet, reviews }

enum _FleetFilter {
  all('All'),
  selfDrive('Self-drive'),
  withDriver('With driver');

  const _FleetFilter(this.label);
  final String label;
}

enum _RoomFilter {
  all('All'),
  available('Available'),
  standard('Standard'),
  deluxe('Deluxe'),
  basic('Basic');

  const _RoomFilter(this.label);
  final String label;
}

class _RoomSummaryCard extends StatelessWidget {
  const _RoomSummaryCard({
    required this.room,
    required this.eyebrow,
    required this.onTap,
  });

  final RoomType room;
  final String eyebrow;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card.outlined(
      key: ValueKey('traveler-room-${room.id}'),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: SizedBox(
                  width: 104,
                  height: 116,
                  child: SafarPhoto(room.image, fit: BoxFit.cover),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      eyebrow.toUpperCase(),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w800,
                        letterSpacing: .5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      room.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${room.category?.label ?? 'Guest room'} · ${room.beds}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${room.capacity} guests · ${room.units} unit${room.units == 1 ? '' : 's'}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    if (room.description.trim().isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        room.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 7),
                    Text(
                      'Rs. ${_ServiceDetailsState._formatPrice(room.rate)} / night',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: safarCoral,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, color: colors.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

class _AllRentalVehiclesPage extends StatelessWidget {
  const _AllRentalVehiclesPage({required this.vehicles});

  final List<RentalVehicle> vehicles;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('All Rental Vehicles')),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: vehicles.length,
        separatorBuilder: (context, index) => const SizedBox(height: 9),
        itemBuilder: (context, index) {
          final vehicle = vehicles[index];
          return Card.outlined(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => Navigator.pop(context, vehicle),
              child: Padding(
                padding: const EdgeInsets.all(9),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(13),
                      child: SizedBox(
                        width: 104,
                        height: 116,
                        child: SafarPhoto(
                          vehicle.image,
                          fit: BoxFit.cover,
                          semanticLabel: vehicle.name,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            vehicle.name,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(vehicle.specifications),
                          Text(vehicle.rentalTypes),
                          const SizedBox(height: 6),
                          Text(
                            vehicle.priceLabel,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: safarCoral,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _AllGuestRoomsPage extends StatefulWidget {
  const _AllGuestRoomsPage({required this.rooms});

  final List<RoomType> rooms;

  @override
  State<_AllGuestRoomsPage> createState() => _AllGuestRoomsPageState();
}

class _AllGuestRoomsPageState extends State<_AllGuestRoomsPage> {
  _RoomFilter _filter = _RoomFilter.all;

  List<RoomType> get _filtered => widget.rooms.where((room) {
    return switch (_filter) {
      _RoomFilter.all => true,
      _RoomFilter.available => room.units > 0,
      _RoomFilter.standard => room.category == RoomCategory.standard,
      _RoomFilter.deluxe => room.category == RoomCategory.deluxe,
      _RoomFilter.basic => room.category == RoomCategory.basic,
    };
  }).toList();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('All rooms')),
    body: Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            children: [
              for (final filter in _RoomFilter.values) ...[
                if (filter != _RoomFilter.values.first)
                  const SizedBox(width: 7),
                ChoiceChip(
                  label: Text(filter.label),
                  selected: _filter == filter,
                  onSelected: (_) => setState(() => _filter = filter),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: _filtered.isEmpty
              ? const Center(child: Text('No rooms match this filter.'))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                  itemCount: _filtered.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 10),
                  itemBuilder: (context, index) => _RoomSummaryCard(
                    room: _filtered[index],
                    eyebrow: 'Guest room',
                    onTap: () => Navigator.pop(context, _filtered[index]),
                  ),
                ),
        ),
      ],
    ),
  );
}

class _WhatsAppIcon extends StatelessWidget {
  const _WhatsAppIcon();

  @override
  Widget build(BuildContext context) => const SizedBox.square(
    dimension: 17,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Icon(Icons.chat_bubble_outline_rounded, size: 17),
        Padding(
          padding: EdgeInsets.only(bottom: 2),
          child: Icon(Icons.call_rounded, size: 9),
        ),
      ],
    ),
  );
}
