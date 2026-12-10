import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/safar_theme.dart';
import '../../core/widgets/safar_photo.dart';
import '../bookings/rental_vehicle.dart';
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
  });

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
  final RentalVehicle? rentalDetails;
  final bool guestHouse;
  final String propertyContact;
  final String propertyPolicies;
  final List<String>? roomPhotos;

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
  static const _buttonText = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w700,
  );
  static const _contactChannel = MethodChannel('safar/contact');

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
    final message =
        'Hello! I would like to ask about ${widget.rentalDetails?.name ?? _selectedCar?.name ?? widget.title}.';
    try {
      await _contactChannel.invokeMethod<void>('openWhatsApp', message);
    } on PlatformException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('WhatsApp could not be opened.')),
      );
    }
  }

  Widget _shortcut(Widget icon, String label, VoidCallback onPressed) =>
      OutlinedButton.icon(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
        icon: icon,
        label: Text(label, style: _buttonText),
      );

  Widget _sectionCard(String title, List<Widget> children) => Card.outlined(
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

  Iterable<RentalVehicle> get _otherCars => demoFleet.where(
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
        ),
      ),
    );
    if (!mounted) return;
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
    final description = Padding(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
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
          Text(vehicle.specifications, style: theme.textTheme.bodySmall),
          Text(vehicle.rentalTypes, style: theme.textTheme.bodySmall),
          if (selected && vehicle.chauffeurCharge != null)
            Text('Driver surcharge: PKR ${vehicle.chauffeurCharge} / day'),
          const SizedBox(height: 6),
          Text(vehicle.priceLabel, style: _buttonText),
        ],
      ),
    );
    return Card.outlined(
      key: ValueKey(vehicle.id),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Image.asset(
            'assets/images/${vehicle.image}.jpg',
            height: selected ? 156 : 112,
            fit: BoxFit.cover,
            semanticLabel: vehicle.name,
          ),
          if (selected) description else Expanded(child: description),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: safarCoral,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                    ),
                    onPressed: () => Navigator.pop(context, vehicle),
                    child: const FittedBox(
                      child: Text('Book Now', style: _buttonText),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                    ),
                    onPressed: () => _viewRental(vehicle),
                    child: const FittedBox(
                      child: Text('View Details', style: _buttonText),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _fleetCards(List<RentalVehicle> vehicles) => Column(
    children: [
      for (var index = 0; index < vehicles.length; index += 2) ...[
        if (index > 0) const SizedBox(height: 8),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _rentalCard(vehicles[index], selected: false)),
              const SizedBox(width: 8),
              Expanded(
                child: index + 1 < vehicles.length
                    ? _rentalCard(vehicles[index + 1], selected: false)
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ],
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
            child: InkWell(
              onTap: () => showDialog<void>(
                context: context,
                builder: (context) => Dialog(
                  clipBehavior: Clip.antiAlias,
                  child: InteractiveViewer(
                    child: SafarPhoto(
                      asset,
                      fit: BoxFit.contain,
                      semanticLabel: label,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  late bool _favorite = widget.isFavorite;
  late ServiceFeedback? _feedback = widget.feedback;

  Future<void> _editFeedback() async {
    final result = await showDialog<ServiceFeedback>(
      context: context,
      builder: (context) => _FeedbackDialog(initial: _feedback),
    );
    if (!mounted || result == null) return;
    widget.onFeedback(result);
    setState(() => _feedback = result);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final feedback = _feedback;
    final vehicle = _selectedCar;
    final rental = vehicle != null;
    final details = widget.rentalDetails;
    final heading = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w700,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(
          rental ? rentalCompany : widget.title,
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
                    widget.image,
                    width: double.infinity,
                    height: 208,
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
                          rental ? rentalCompany : widget.title,
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          rental
                              ? 'Car rentals in ${widget.location}'
                              : widget.subtitle,
                          style: const TextStyle(color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (_guestHouse || rental) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  _shortcut(
                    Icon(
                      rental
                          ? Icons.directions_car_outlined
                          : Icons.photo_library_outlined,
                      size: 16,
                    ),
                    rental ? 'Services' : 'Picture',
                    details != null
                        ? () => Navigator.pop(context, _CompanySection.fleet)
                        : () => _jumpTo(rental ? _fleetKey : _photosKey),
                  ),
                  _shortcut(const _WhatsAppIcon(), 'Contact', _contact),
                  _shortcut(
                    const Icon(Icons.star_outline, size: 16),
                    rental ? 'Reviews · 4.7' : 'Reviews · 4.8',
                    details != null
                        ? () => Navigator.pop(context, _CompanySection.reviews)
                        : () => _jumpTo(_reviewsKey),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            if (details != null)
              RentalVehicleDetails(vehicle: details)
            else if (vehicle != null) ...[
              Text('Selected car', style: heading),
              const SizedBox(height: 8),
              _rentalCard(vehicle, selected: true),
              const SizedBox(height: 16),
              Text('Other options', key: _fleetKey, style: heading),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: [
                  for (final filter in _FleetFilter.values)
                    ChoiceChip(
                      label: Text(filter.label, style: _buttonText),
                      selected: _fleetFilter == filter,
                      onSelected: (_) => setState(() => _fleetFilter = filter),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (_otherCars.isEmpty)
                const Text('No other cars match this filter.'),
              _sectionCard('Fleet', [_fleetCards(_otherCars.toList())]),
              const SizedBox(height: 12),
              Text('Ratings & reviews', key: _reviewsKey, style: heading),
              const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.star_rounded, color: Colors.amber),
                title: Text('4.7 out of 5'),
                subtitle: Text('Demo company rating'),
              ),
              const ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Sara · 5/5'),
                subtitle: Text(
                  'The car was clean and pickup at Gilgit Airport was straightforward.',
                ),
              ),
              const ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Bilal · 4/5'),
                subtitle: Text(
                  'Our driver knew the route to Hunza and arrived on time.',
                ),
              ),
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
              if (_guestHouse) ...[
                _sectionCard('Weather in Hunza', [
                  const ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.wb_cloudy_outlined,
                      color: Colors.orange,
                    ),
                    title: Text('22°C · Partly cloudy'),
                    subtitle: Text('Demo weather · High 25°C · Low 14°C'),
                  ),
                ]),
                const SizedBox(height: 12),
              ],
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
              if (_guestHouse) ...[
                const SizedBox(height: 16),
                Text(
                  widget.roomPhotos == null
                      ? 'Guest house photos'
                      : 'Room photos',
                  key: _photosKey,
                  style: heading,
                ),
                const SizedBox(height: 8),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final width = (constraints.maxWidth - 10) / 2;
                    return Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (var index = 0; index < _gallery.length; index++)
                          SizedBox(
                            width: width,
                            child: Card.outlined(
                              clipBehavior: Clip.antiAlias,
                              margin: EdgeInsets.zero,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  AspectRatio(
                                    aspectRatio: 1.45,
                                    child: _photo(index),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.all(8),
                                    child: Text(
                                      _gallery[index].$2,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),
                Text('Ratings & reviews', key: _reviewsKey, style: heading),
                const _GuestReviews(),
                const SizedBox(height: 12),
              ],
            ],
            if (details == null) ...[
              Text('Traveler feedback', style: heading),
              const SizedBox(height: 6),
              if (feedback == null)
                const Text('No demo feedback yet.')
              else ...[
                Semantics(
                  label: '${feedback.stars} out of 5 stars',
                  child: ExcludeSemantics(
                    child: Row(
                      children: [
                        for (var index = 0; index < 5; index++)
                          Icon(
                            index < feedback.stars
                                ? Icons.star
                                : Icons.star_border,
                            color: theme.colorScheme.primary,
                          ),
                      ],
                    ),
                  ),
                ),
                if (feedback.comment.isNotEmpty) Text(feedback.comment),
              ],
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: _editFeedback,
                  icon: const Icon(Icons.rate_review_outlined),
                  label: Text(
                    feedback == null
                        ? 'Rate & leave feedback'
                        : 'Edit feedback',
                    style: _buttonText,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: rental && details == null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                children: [
                  Text(
                    details?.priceLabel ?? widget.price,
                    style: theme.textTheme.titleMedium,
                  ),
                  FilledButton(
                    key: const ValueKey('service-details-book-now'),
                    style: FilledButton.styleFrom(
                      backgroundColor: safarCoral,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => Navigator.pop(context, details ?? true),
                    child: const Text('Book Now', style: _buttonText),
                  ),
                ],
              ),
            ),
    );
  }
}

enum _CompanySection { fleet, reviews }

enum _FleetFilter {
  all('All'),
  selfDrive('Self-drive'),
  withDriver('With driver');

  const _FleetFilter(this.label);
  final String label;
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

class _GuestReviews extends StatelessWidget {
  const _GuestReviews();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.star_rounded, color: Colors.amber),
        title: Text('4.8 out of 5'),
        subtitle: Text('324 demo reviews'),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text('Ayesha · 5/5'),
        subtitle: Text(
          'Loved the terrace and mountain view. Breakfast was fresh and the room was comfortable.',
        ),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text('Hamza · 4/5'),
        subtitle: Text(
          'A quiet stay close to Karimabad. The staff helped us plan a visit to Baltit Fort.',
        ),
      ),
    ],
  );
}

class _FeedbackDialog extends StatefulWidget {
  const _FeedbackDialog({required this.initial});

  final ServiceFeedback? initial;

  @override
  State<_FeedbackDialog> createState() => _FeedbackDialogState();
}

class _FeedbackDialogState extends State<_FeedbackDialog> {
  late int _stars = widget.initial?.stars ?? 0;
  late final _comment = TextEditingController(text: widget.initial?.comment);

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Rate this service'),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          children: [
            for (var star = 1; star <= 5; star++)
              IconButton(
                tooltip: 'Rate $star out of 5',
                isSelected: _stars == star,
                icon: Icon(star <= _stars ? Icons.star : Icons.star_border),
                color: Theme.of(context).colorScheme.primary,
                onPressed: () => setState(() => _stars = star),
              ),
          ],
        ),
        TextField(
          controller: _comment,
          decoration: const InputDecoration(labelText: 'Feedback (optional)'),
          maxLines: 3,
          maxLength: 500,
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _stars == 0
            ? null
            : () => Navigator.pop(context, (
                stars: _stars,
                comment: _comment.text.trim(),
              )),
        child: const Text('Save Feedback'),
      ),
    ],
  );
}
