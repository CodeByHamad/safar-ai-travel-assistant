import '../traveler/traveler_offer_repository.dart';
import '../traveler/agency_directory_repository.dart';

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../core/widgets/safar_photo.dart';

import '../../core/theme/safar_theme.dart';
import 'booking_model.dart';
import 'pickup_point_picker.dart';
import 'rental_vehicle.dart';
import '../guest_house_owner/owner_demo_data.dart';
import '../guest_house_owner/property_deal.dart';

enum BookingExit { home, bookings }

class ReservationFlow extends StatefulWidget {
  const ReservationFlow({
    super.key,
    required this.service,
    required this.repository,
    required this.traveler,
    this.rental,
    this.tour,
    this.tourOffers = const [],
    this.property,
    this.roomId,
    this.onStayBookingCreated,
    required this.onViewBooking,
  });

  final BookingService service;
  final DemoBookingRepository repository;
  final String traveler;
  final RentalVehicle? rental;
  final AgencyTourListing? tour;
  final List<TravelerOffer> tourOffers;
  final DemoProperty? property;
  final String? roomId;
  final Future<void> Function(DemoBooking booking)? onStayBookingCreated;
  final ValueChanged<String> onViewBooking;

  @override
  State<ReservationFlow> createState() => _ReservationFlowState();
}

class _ReservationFlowState extends State<ReservationFlow> {
  final _form = GlobalKey<FormState>();
  final _travelerName = TextEditingController();
  final _travelerPhone = TextEditingController();
  final _guide = TextEditingController();
  final _requests = TextEditingController();
  final _quantity = TextEditingController(text: '1');
  late final _departures = [
    if (widget.tour != null)
      widget.tour!.package.start
    else
      for (final offset in [10, 24, 38])
        DateTime.now().add(Duration(days: offset)),
  ];
  late DateTimeRange _dates = () {
    final today = DateTime.now();
    return DateTimeRange(
      start: DateTime(today.year, today.month, today.day + 1, _stay ? 14 : 9),
      end: DateTime(today.year, today.month, today.day + 2, _stay ? 11 : 9),
    );
  }();
  final _pickupAddress = TextEditingController();
  final _returnAddress = TextEditingController();
  String _pickupMapLink = '';
  String _returnMapLink = '';
  late int _option = _car && !_rental.selfDrive ? 1 : 0;
  bool _accepted = false;
  bool _submitting = false;
  ReservationDraft? _draft;
  DemoBooking? _submitted;

  bool get _stay => widget.service.kind == ReservationKind.stay;
  bool get _car => widget.service.kind == ReservationKind.car;
  RentalVehicle get _rental => widget.rental ?? demoFleet.first;
  bool get _tour => widget.service.kind == ReservationKind.tour;
  List<RoomType> get _rooms =>
      widget.property?.activeRooms
          .where((room) => widget.roomId == null || room.id == widget.roomId)
          .toList() ??
      const [];
  RoomType get _selectedRoom => _rooms[_option];
  String get _room => _selectedRoom.name;
  int get _roomInventory => _selectedRoom.units;

  @override
  void dispose() {
    for (final controller in [
      _travelerName,
      _travelerPhone,
      _guide,
      _requests,
      _quantity,
      _pickupAddress,
      _returnAddress,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  DateTimeRange _departure(int index) {
    if (widget.tour != null)
      return DateTimeRange(
        start: widget.tour!.package.start,
        end: widget.tour!.package.end,
      );
    final day = _departures[index];
    final start = DateTime(day.year, day.month, day.day, 8);
    return DateTimeRange(
      start: start,
      end: DateTime(day.year, day.month, day.day + 3, 17),
    );
  }

  int _remaining(DateTimeRange dates, String option, int capacity) {
    final property = widget.property;
    if (_stay && property != null) {
      return property.availableForStay(
        _selectedRoom,
        property.bookings(widget.repository),
        dates,
        DateTime.now(),
      );
    }
    if (_tour && widget.tour != null)
      return widget.tour!.package.capacity - widget.tour!.package.reservedSeats;
    final reserved = widget.repository.activeFor(widget.service, dates);
    return reserved
        .where((booking) => booking.details?.option == option)
        .fold(
          capacity,
          (remaining, booking) => remaining - booking.details!.inventoryUnits,
        );
  }

  Future<void> _chooseDateTime({required bool isStart}) async {
    final current = isStart ? _dates.start : _dates.end;
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: current.isBefore(DateUtils.dateOnly(now))
          ? DateUtils.dateOnly(now)
          : current,
      firstDate: DateUtils.dateOnly(now),
      lastDate: DateTime(now.year + 2, 12, 31),
    );
    if (!mounted || date == null) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (!mounted || time == null) return;
    final selected = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    setState(() {
      if (isStart) {
        _dates = DateTimeRange(start: selected, end: _dates.end);
      } else {
        _dates = DateTimeRange(start: _dates.start, end: selected);
      }
    });
  }

  void _review() {
    if (!_form.currentState!.validate()) return;
    final pickupAddress = _pickupAddress.text.trim();
    final chosen = _tour ? _departure(_option) : _dates;
    if (_stay && DateUtils.isSameDay(chosen.start, chosen.end)) {
      _message('Choose a check-out date after the check-in date.');
      return;
    }
    final start = chosen.start;
    final end = chosen.end;
    if (!end.isAfter(start) || start.isBefore(DateTime.now())) {
      _message(
        'Select an available start time and a later return or checkout.',
      );
      return;
    }
    final dates = DateTimeRange(start: start, end: end);
    final units = _car || (_stay && !_selectedRoom.isPooled)
        ? 1
        : int.parse(_quantity.text.trim());
    final option = _stay
        ? _room
        : _car
        ? '${_rental.name} · ${_rental.id}'
        : 'Scheduled departure';
    final capacity = _stay
        ? _roomInventory
        : _car
        ? 1
        : 8 + _option * 2;
    // Rental inventory is not yet backed by the provider's live fleet data.
    // Let the rental company review availability when approving the request;
    // stale local demo bookings must not block the traveler from submitting.
    if (!_car && units > _remaining(dates, option, capacity)) {
      _message('This selection exceeds the remaining availability.');
      return;
    }
    final nights = DateTime.utc(
      end.year,
      end.month,
      end.day,
    ).difference(DateTime.utc(start.year, start.month, start.day)).inDays;
    final rentalDays = (end.difference(start).inMinutes / 1440).ceil();
    final deal = _stay
        ? widget.property!.bestDeal(
            _selectedRoom,
            dates,
            nights,
            units,
            widget.repository,
            DateTime.now(),
          )
        : null;
    TravelerOffer? tourDeal;
    var tourSavings = 0;
    if (widget.tour != null) {
      for (final offer in widget.tourOffers) {
        if (offer.ownerUid != widget.tour!.ownerUid ||
            !offer.activeAt(DateTime.now()) ||
            units < offer.minimumTravelers ||
            (offer.eligibleIds.isNotEmpty &&
                !offer.eligibleIds.contains(widget.tour!.package.id)))
          continue;
        final value =
            (offer.percent
                    ? widget.service.rate * units * offer.value ~/ 100
                    : offer.value * units)
                .clamp(0, widget.service.rate * units);
        if (value > tourSavings) {
          tourSavings = value;
          tourDeal = offer;
        }
      }
    }
    final chauffeur = _car && _option == 1;
    setState(() {
      _accepted = false;
      _draft = ReservationDraft(
        service: widget.service,
        promotionId: deal?.id ?? tourDeal?.id,
        promotionTitle: deal?.title ?? tourDeal?.title,
        discountSnapshot: _stay
            ? (deal == null
                  ? 0
                  : dealSavings(deal, _selectedRoom.rate, units * nights))
            : _tour && widget.tour != null
            ? tourSavings
            : null,
        dates: dates,
        option: option,
        propertyId: _stay
            ? widget.property!.propertyId
            : _car
            ? _rental.ownerUid
            : widget.tour?.ownerUid,
        roomTypeId: _stay
            ? _selectedRoom.id
            : _car
            ? _rental.id
            : widget.tour?.package.id,
        guestCount: _tour ? units : null,
        traveler: _travelerName.text.trim(),
        travelerPhone: _travelerPhone.text.trim(),
        guideName: _guide.text.trim(),
        specifications: [
          if (_stay) ...[
            '$units room(s) · $nights night(s)',
            _selectedRoom.amenities,
            _selectedRoom.policies,
          ],
          if (_car) ...[
            '${_rental.specifications} · ${chauffeur ? 'Chauffeur-driven' : 'Self-drive'}',
            'Pickup: ${pickupAddress.isEmpty ? 'Google Maps pin' : pickupAddress}',
            if (_pickupMapLink.isNotEmpty) 'Pickup map: $_pickupMapLink',
            'Return: ${_returnAddress.text.trim().isEmpty ? 'Google Maps pin' : _returnAddress.text.trim()}',
            if (_returnMapLink.isNotEmpty) 'Return map: $_returnMapLink',
            'Bring photo ID and a valid driving licence for self-drive.',
          ],
          if (_tour && widget.tour != null) ...widget.tour!.package.inclusions,
          if (_tour && widget.tour == null) ...[
            '$units reserved seat(s) · Depart from Gilgit City Center',
            'Day 1: Karimabad · Day 2: Attabad Lake',
            'Day 3: Passu Cones · Day 4: Return to Gilgit',
            'Includes transport, lodging and breakfast. Entry fees and other meals are excluded.',
          ],
        ],
        requests: _requests.text.trim(),
        rate: _stay ? _selectedRoom.rate : widget.service.rate,
        quantity: _stay
            ? units * nights
            : _car
            ? rentalDays
            : units,
        unit: _stay
            ? 'room-night'
            : _car
            ? 'day'
            : 'traveler',
        additionalCharges: chauffeur
            ? rentalDays * (_rental.chauffeurCharge ?? 0)
            : 0,
        inventoryUnits: units,
      );
    });
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _submitRequest(ReservationDraft draft) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    final booking = widget.repository.submit(draft);
    try {
      await widget.onStayBookingCreated?.call(booking);
      if (mounted) setState(() => _submitted = booking);
    } catch (error, stackTrace) {
      debugPrint('Stay booking save failed: $error\n$stackTrace');
      widget.repository.remove(booking);
      if (mounted) {
        final detail = error is FirebaseException
            ? '${error.code}: ${error.message ?? 'No additional details'}'
            : error.toString();
        _message('Booking request could not be saved: $detail');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String _dateLabel(DateTimeRange dates) {
    final formatting = MaterialLocalizations.of(context);
    String label(DateTime date) {
      final day = formatting.formatShortDate(date);
      return '$day · ${TimeOfDay.fromDateTime(date).format(context)}';
    }

    return '${label(dates.start)} → ${label(dates.end)}';
  }

  Widget _number(
    String label,
    TextEditingController controller, {
    int minimum = 1,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        labelText: label,
        border: _rentalFieldBorder(),
        prefixIcon: const Icon(Icons.people_outline),
      ),
      validator: (value) {
        final count = int.tryParse(value?.trim() ?? '');
        return count == null || count < minimum || count > 50
            ? 'Enter a whole number from $minimum to 50'
            : null;
      },
    );
  }

  Widget _travelerDetailsSection() => _rentalSection('Guest details', [
    TextFormField(
      controller: _travelerName,
      textCapitalization: TextCapitalization.words,
      autofillHints: const [AutofillHints.name],
      decoration: InputDecoration(
        labelText: 'Guest name',
        hintText: 'Enter the guest’s full name',
        prefixIcon: const Icon(Icons.person_outline),
        border: _rentalFieldBorder(),
      ),
      validator: (value) =>
          (value ?? '').trim().isEmpty ? 'Enter the guest’s name' : null,
    ),
    const SizedBox(height: 10),
    TextFormField(
      controller: _travelerPhone,
      keyboardType: TextInputType.phone,
      autofillHints: const [AutofillHints.telephoneNumber],
      decoration: InputDecoration(
        labelText: 'Phone number',
        hintText: 'e.g. +92 300 1234567',
        prefixIcon: const Icon(Icons.phone_outlined),
        border: _rentalFieldBorder(),
      ),
      validator: (value) {
        final phone = (value ?? '').trim();
        final digits = phone.replaceAll(RegExp(r'\D'), '');
        if (phone.isEmpty) return 'Enter a phone number';
        if (digits.length < 7 || digits.length > 15) {
          return 'Enter a valid phone number';
        }
        return null;
      },
    ),
  ]);

  Widget _optionalDetailsSection() => _rentalSection('Additional details', [
    TextFormField(
      controller: _guide,
      textCapitalization: TextCapitalization.words,
      decoration: InputDecoration(
        labelText: 'Travel Guide name (optional)',
        prefixIcon: const Icon(Icons.badge_outlined),
        border: _rentalFieldBorder(),
      ),
    ),
    const SizedBox(height: 10),
    TextFormField(
      controller: _requests,
      decoration: InputDecoration(
        labelText: 'Special request (optional)',
        alignLabelWithHint: true,
        prefixIcon: const Icon(Icons.chat_bubble_outline),
        border: _rentalFieldBorder(),
      ),
      maxLines: 3,
    ),
  ]);

  Widget _dateTimeButton({required bool isStart}) {
    final value = isStart ? _dates.start : _dates.end;
    final label = _stay
        ? (isStart ? 'Check-in' : 'Check-out')
        : (isStart ? 'Pickup' : 'Return');
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () => _chooseDateTime(isStart: isStart),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          constraints: const BoxConstraints(minHeight: 112),
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: SizedBox.square(
                      dimension: 32,
                      child: Icon(
                        isStart ? Icons.login_rounded : Icons.logout_rounded,
                        size: 17,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.edit_calendar_outlined,
                    size: 16,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                MaterialLocalizations.of(context).formatMediumDate(value),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                TimeOfDay.fromDateTime(value).format(context),
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _rentalVehicleDetails() {
    final theme = Theme.of(context);
    final facts = <(IconData, String, String)>[
      (
        Icons.airline_seat_recline_normal_outlined,
        'Seats',
        '${_rental.seats} passengers',
      ),
      (Icons.settings_outlined, 'Transmission', _rental.transmission),
      (Icons.local_gas_station_outlined, 'Fuel', _rental.fuel),
      (Icons.payments_outlined, 'Rent / day', _rental.priceLabel),
    ];
    final rentalOptions = <(int, String, IconData)>[
      if (_rental.selfDrive) (0, 'Self-drive', Icons.key_outlined),
      if (_rental.hasDriver)
        (1, 'With Driver', Icons.person_pin_circle_outlined),
    ];
    return _rentalSection('Vehicle Details', [
      Text(
        _rental.name,
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w900,
        ),
      ),
      const SizedBox(height: 10),
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        mainAxisExtent: 72,
        children: [
          for (final (icon, label, value) in facts)
            _readOnlyRoomField(label: label, value: value, icon: icon),
        ],
      ),
      const SizedBox(height: 12),
      Text(
        'Rental Option',
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w800,
        ),
      ),
      const SizedBox(height: 7),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (value, label, icon) in rentalOptions)
            ChoiceChip(
              avatar: Icon(icon, size: 18),
              label: Text(label),
              selected: _option == value,
              onSelected: (_) => setState(() => _option = value),
            ),
        ],
      ),
      if (_rental.hasDriver && _option == 1) ...[
        const SizedBox(height: 8),
        Text(
          'Driver service: PKR ${_rental.chauffeurCharge} per day',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
      if (_option == 0) ...[
        const SizedBox(height: 8),
        Text(
          'A valid driving licence and photo ID are required for self-drive.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    ]);
  }

  Widget _rentalPriceSection(String policy) {
    final minutes = _dates.end.difference(_dates.start).inMinutes;
    final days = minutes > 0 ? (minutes / 1440).ceil() : 0;
    final rentalAmount = days * _rental.dailyRate;
    final discount = rentalAmount * widget.service.promotionPercent ~/ 100;
    final driverAmount = _option == 1
        ? days * (_rental.chauffeurCharge ?? 0)
        : 0;
    return _rentalSection('Price And Cancellation', [
      _priceLine(
        '$days day${days == 1 ? '' : 's'} × PKR ${_rental.dailyRate} / day',
        rentalAmount,
      ),
      if (discount > 0) _priceLine('Promotion savings', -discount),
      if (driverAmount > 0) _priceLine('Driver service', driverAmount),
      const Divider(height: 20),
      _priceLine(
        'Estimated Total',
        rentalAmount - discount + driverAmount,
        emphasized: true,
      ),
      const SizedBox(height: 4),
      Text(policy, style: Theme.of(context).textTheme.bodySmall),
    ]);
  }

  Widget _rentalReservationBanner() {
    final theme = Theme.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: SizedBox(
        height: 205,
        child: Stack(
          fit: StackFit.expand,
          children: [
            SafarPhoto(widget.service.image, fit: BoxFit.cover),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xE6000000)],
                  stops: [0.3, 1],
                ),
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .18),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: .35),
                      ),
                    ),
                    child: const Text(
                      'RENTAL RESERVATION',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _rental.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    '${widget.service.provider} · ${widget.service.location}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.white70,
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

  Widget _tourReservationBanner() {
    final theme = Theme.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: SizedBox(
        height: 205,
        child: Stack(
          fit: StackFit.expand,
          children: [
            SafarPhoto(widget.service.image, fit: BoxFit.cover),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xE6000000)],
                  stops: [0.3, 1],
                ),
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .18),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: .35),
                      ),
                    ),
                    child: const Text(
                      'TRAVEL PACKAGE',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.service.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    '${widget.service.provider} · ${widget.service.location}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.white70,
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

  Widget _tourPackageDetails() => _rentalSection('Package Details', [
    Text(
      widget.service.name,
      style: Theme.of(context).textTheme.titleMedium
          ?.copyWith(fontWeight: FontWeight.w900),
    ),
    const SizedBox(height: 10),
    _detailValue(
      'Starting location',
      widget.tour?.package.destination ?? 'Gilgit City Center',
      icon: Icons.location_on_outlined,
    ),
    _detailValue(
      'Route',
      'Karimabad · Attabad Lake · Passu Cones · Gilgit',
      icon: Icons.route_outlined,
    ),
    _detailValue(
      'Included',
      widget.tour?.package.inclusions.join(', ') ??
          'Transport, lodging and breakfast',
      icon: Icons.check_circle_outline,
    ),
  ]);

  Widget _tourDepartureCard() {
    final selected = _departure(_option);
    final remaining = _remaining(
      selected,
      'Scheduled departure',
      8 + _option * 2,
    );
    return _rentalSection('Choose Departure', [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var index = 0; index < _departures.length; index++) ...[
              if (index > 0) const SizedBox(width: 8),
              ChoiceChip(
                avatar: const Icon(Icons.calendar_month_outlined, size: 17),
                label: Text(
                  MaterialLocalizations.of(context)
                      .formatMediumDate(_departure(index).start),
                ),
                selected: _option == index,
                onSelected: (_) => setState(() => _option = index),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 10),
      _detailValue(
        'Departure',
        _dateTimeLabel(selected.start),
        icon: Icons.departure_board_outlined,
      ),
      _detailValue(
        'Return',
        _dateTimeLabel(selected.end),
        icon: Icons.assignment_return_outlined,
      ),
      _detailValue(
        'Availability',
        '$remaining traveler${remaining == 1 ? '' : 's'} remaining',
        icon: Icons.groups_outlined,
      ),
    ]);
  }

  Widget _tourPriceSection() => _rentalSection('Price And Cancellation', [
    Text(
      'PKR ${widget.service.rate} per traveler',
      style: Theme.of(context).textTheme.titleLarge?.copyWith(
        color: Theme.of(context).colorScheme.primary,
        fontWeight: FontWeight.w900,
      ),
    ),
    if (widget.service.promotionPercent > 0)
      Text('${widget.service.promotionPercent}% package discount'),
    const SizedBox(height: 6),
    Text(widget.service.policy),
  ]);

  Widget _scheduleCard() =>
      _rentalSection(_stay ? 'Check-in & check-out' : 'Rental schedule', [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _dateTimeButton(isStart: true)),
            const SizedBox(width: 9),
            Expanded(child: _dateTimeButton(isStart: false)),
          ],
        ),
      ]);

  Widget _readOnlyRoomField({
    required String label,
    required String value,
    required IconData icon,
  }) {
    final theme = Theme.of(context);
    return Container(
      height: 72,
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _titleCase(label),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  IconData _amenityIcon(String amenity) {
    final value = amenity.toLowerCase();
    if (value.contains('wi-fi') || value.contains('wifi')) {
      return Icons.wifi_rounded;
    }
    if (value.contains('air') || value.contains('ac')) {
      return Icons.ac_unit_rounded;
    }
    if (value.contains('heat')) return Icons.local_fire_department_outlined;
    if (value.contains('bath')) return Icons.bathtub_outlined;
    if (value.contains('breakfast') || value.contains('meal')) {
      return Icons.restaurant_outlined;
    }
    if (value.contains('park')) return Icons.local_parking_rounded;
    if (value.contains('mountain') || value.contains('view')) {
      return Icons.landscape_outlined;
    }
    return Icons.check_circle_outline_rounded;
  }

  Widget _amenityChip(String amenity) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 88,
      height: 96,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 8),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: theme.colorScheme.outlineVariant),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(_amenityIcon(amenity), color: theme.colorScheme.primary),
            const SizedBox(height: 5),
            Text(
              amenity,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stayRoomDetails() {
    final roomNumber = _selectedRoom.roomNumber?.trim();
    final numberLabel = roomNumber == null || roomNumber.isEmpty
        ? 'Assigned by property'
        : roomNumber;
    final amenities = _selectedRoom.amenities
        .split(',')
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList();
    return _rentalSection('Selected room', [
      if (widget.roomId == null && _rooms.length > 1) ...[
        DropdownButtonFormField<int>(
          isExpanded: true,
          initialValue: _option,
          decoration: InputDecoration(
            labelText: 'Choose a room',
            prefixIcon: const Icon(Icons.meeting_room_outlined),
            border: _rentalFieldBorder(),
          ),
          items: [
            for (final (index, room) in _rooms.indexed)
              DropdownMenuItem(
                value: index,
                child: Text(
                  '${room.category?.label ?? room.name} · Room ${room.roomNumber ?? 'assigned later'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (value) => setState(() => _option = value ?? 0),
        ),
        const SizedBox(height: 10),
      ],
      Row(
        children: [
          Expanded(
            child: _readOnlyRoomField(
              label: 'Room Type',
              value: _selectedRoom.category?.label ?? _selectedRoom.name,
              icon: Icons.category_outlined,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _readOnlyRoomField(
              label: 'Room Number',
              value: numberLabel,
              icon: Icons.door_front_door_outlined,
            ),
          ),
        ],
      ),
      if (_selectedRoom.isPooled) ...[
        const SizedBox(height: 10),
        _number('Number of rooms', _quantity),
      ],
      if (amenities.isNotEmpty) ...[
        const SizedBox(height: 12),
        Text(
          'Amenities',
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final amenity in amenities) ...[
                _amenityChip(amenity),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
      ],
      if (_selectedRoom.policies.trim().isNotEmpty) ...[
        const SizedBox(height: 10),
        Text(
          _selectedRoom.policies,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    ]);
  }

  String _dateTimeLabel(DateTime value) =>
      '${MaterialLocalizations.of(context).formatMediumDate(value)} · ${TimeOfDay.fromDateTime(value).format(context)}';

  String _titleCase(String value) => value
      .split(' ')
      .map(
        (word) => word
            .split('-')
            .map(
              (part) => part.isEmpty
                  ? part
                  : '${part[0].toUpperCase()}${part.substring(1)}',
            )
            .join('-'),
      )
      .join(' ');

  Widget _detailPanel({
    required IconData icon,
    required String title,
    required List<Widget> children,
  }) {
    final theme = Theme.of(context);
    return Card.outlined(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, color: theme.colorScheme.primary, size: 20),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _detailValue(String label, String value, {IconData? icon}) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: theme.colorScheme.primary),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.labelMedium),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _priceLine(String label, int amount, {bool emphasized = false}) {
    final style = emphasized
        ? Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w900)
        : Theme.of(context).textTheme.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(amount < 0 ? '− PKR ${-amount}' : 'PKR $amount', style: style),
        ],
      ),
    );
  }

  Widget _rentalSection(String title, List<Widget> children) {
    final theme = Theme.of(context);
    return Card.outlined(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _titleCase(title),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            ...children,
          ],
        ),
      ),
    );
  }

  OutlineInputBorder _rentalFieldBorder() =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(12));

  Widget _returnPoint() => _locationPointCard(isPickup: false);

  Future<void> _chooseMapLocation({required bool isPickup}) async {
    FocusScope.of(context).unfocus();
    final address = isPickup ? _pickupAddress : _returnAddress;
    final mapLink = isPickup ? _pickupMapLink : _returnMapLink;
    final link = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (context) => PickupPointPicker(
          address: address.text.trim(),
          initialLink: mapLink,
          locationLabel: isPickup ? 'pickup' : 'return',
        ),
      ),
    );
    if (mounted && link != null) {
      setState(() {
        if (isPickup) {
          _pickupMapLink = link;
        } else {
          _returnMapLink = link;
        }
      });
      _form.currentState?.validate();
    }
  }

  Widget _locationPointCard({required bool isPickup}) {
    final colors = Theme.of(context).colorScheme;
    final address = isPickup ? _pickupAddress : _returnAddress;
    final mapLink = isPickup ? _pickupMapLink : _returnMapLink;
    final locationName = isPickup ? 'pickup' : 'return';
    return _rentalSection('Enter Your $locationName location', [
      TextFormField(
        controller: address,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(
          hintText: 'Address or nearby landmark',
          border: _rentalFieldBorder(),
          prefixIcon: Icon(
            isPickup ? Icons.my_location_outlined : Icons.flag_outlined,
          ),
        ),
        validator: (value) => (value ?? '').trim().isEmpty && mapLink.isEmpty
            ? 'Enter a $locationName location or choose a map pin'
            : null,
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          onPressed: () => _chooseMapLocation(isPickup: isPickup),
          icon: const Icon(Icons.my_location_outlined, size: 16),
          label: const Text('Choose from maps'),
          style: OutlinedButton.styleFrom(
            textStyle: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12),
          ),
        ),
      ),
      if (mapLink.isNotEmpty)
        Align(
          alignment: Alignment.centerLeft,
          child: InputChip(
            avatar: Icon(
              Icons.check_circle_outline,
              size: 16,
              color: colors.primary,
            ),
            label: Text('${_titleCase(locationName)} map pin added'),
            onDeleted: () => setState(() {
              if (isPickup) {
                _pickupMapLink = '';
              } else {
                _returnMapLink = '';
              }
            }),
            deleteButtonTooltipMessage: 'Remove map pin',
          ),
        ),
    ]);
  }

  Widget _pickupPointCard() => _locationPointCard(isPickup: true);

  @override
  Widget build(BuildContext context) {
    final service = widget.service;
    final booking = _submitted;
    final draft = _draft;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          booking != null
              ? 'Request submitted'
              : draft != null
              ? 'Booking Details'
              : _car
              ? 'Reserve Your Car'
              : _tour
              ? 'Reserve Your Trip'
              : _stay
              ? 'Reserve your stay'
              : 'Reserve your trip',
        ),
      ),
      body: ListView(
        key: ValueKey((booking != null, draft != null)),
        padding: const EdgeInsets.all(16),
        children: [
          if (booking != null) ...[
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 350),
              builder: (context, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: Icon(
                Icons.check_circle_outline,
                size: 72,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            Text(
              'Pending Approval',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            Text(booking.reference),
            Text(booking.service),
            Text(_dateLabel(booking.dates)),
            Text(
              '${booking.quantity} × ${booking.unit} · PKR ${booking.total}',
            ),
            const SizedBox(height: 12),
            const Text(
              'Your request was received. The provider must approve it before you can pay.',
            ),
            FilledButton(
              onPressed: () {
                widget.onViewBooking(booking.reference);
                Navigator.pop(context, BookingExit.bookings);
              },
              child: const Text('View Booking'),
            ),
            OutlinedButton(
              onPressed: () => Navigator.pop(context, BookingExit.home),
              child: const Text('Return to Home'),
            ),
          ] else ...[
            if (draft == null) ...[
              if (_car)
                _rentalReservationBanner()
              else if (_tour)
                _tourReservationBanner()
              else ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SafarPhoto(
                    service.image,
                    height: 160,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  service.name,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text('${service.provider} · ${service.location}'),
                const Text('Demo verified provider'),
              ],
              const SizedBox(height: 12),
            ] else ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: SizedBox(
                  height: 205,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      SafarPhoto(service.image, fit: BoxFit.cover),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Color(0xE6000000)],
                            stops: [0.35, 1],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 18,
                        right: 18,
                        bottom: 16,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: .18),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: .35),
                                ),
                              ),
                              child: const Text(
                                'BOOKING REVIEW',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              service.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w900,
                                  ),
                            ),
                            Text(
                              '${service.provider} · ${service.location}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: Colors.white70),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Review your trip',
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w900),
                    ),
                  ),
                  const Chip(
                    avatar: Icon(Icons.fact_check_outlined, size: 17),
                    label: Text('Ready to submit'),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              Text(
                'Check the details and total before sending your request.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 14),
            ],
            if (draft != null) ...[
              _detailPanel(
                icon: Icons.calendar_month_outlined,
                title: _stay
                    ? 'Stay dates'
                    : _car
                    ? 'Rental schedule'
                    : 'Tour dates',
                children: [
                  _detailValue(
                    _stay
                        ? 'Check-in'
                        : _car
                        ? 'Pickup'
                        : 'Departure',
                    _dateTimeLabel(draft.dates.start),
                    icon: Icons.login_outlined,
                  ),
                  _detailValue(
                    _stay
                        ? 'Check-out'
                        : _car
                        ? 'Return'
                        : 'Return',
                    _dateTimeLabel(draft.dates.end),
                    icon: Icons.logout_outlined,
                  ),
                  if (_stay)
                    _detailValue(
                      'Duration',
                      '${draft.quantity ~/ draft.inventoryUnits} night(s)',
                      icon: Icons.nights_stay_outlined,
                    ),
                ],
              ),
              _detailPanel(
                icon: Icons.person_outline,
                title: 'Traveler and selection',
                children: [
                  _detailValue('Traveler', draft.traveler, icon: Icons.person),
                  if (draft.travelerPhone.isNotEmpty)
                    _detailValue(
                      'Phone number',
                      draft.travelerPhone,
                      icon: Icons.phone_outlined,
                    ),
                  _detailValue(
                    _stay
                        ? 'Room type'
                        : _car
                        ? 'Vehicle'
                        : 'Package',
                    draft.option,
                    icon: _stay
                        ? Icons.bed_outlined
                        : _car
                        ? Icons.directions_car_outlined
                        : Icons.explore_outlined,
                  ),
                  if (draft.guideName.isNotEmpty)
                    _detailValue(
                      'Travel guide',
                      draft.guideName,
                      icon: Icons.badge_outlined,
                    ),
                  for (final specification in draft.specifications)
                    _detailValue(
                      'Included details',
                      specification,
                      icon: Icons.check_circle_outline,
                    ),
                  if (draft.requests.isNotEmpty)
                    _detailValue(
                      'Special requests',
                      draft.requests,
                      icon: Icons.chat_bubble_outline,
                    ),
                ],
              ),
              _detailPanel(
                icon: Icons.receipt_long_outlined,
                title: 'Price summary',
                children: [
                  _priceLine(
                    '${draft.quantity} × PKR ${draft.rate} / ${draft.unit}',
                    draft.base,
                  ),
                  if (draft.discount > 0)
                    _priceLine(
                      draft.promotionTitle ?? 'Promotion discount',
                      -draft.discount,
                    ),
                  if (draft.additionalCharges > 0)
                    _priceLine('Additional charges', draft.additionalCharges),
                  const Divider(height: 20),
                  _priceLine('Total due', draft.total, emphasized: true),
                  Text(
                    'Final payment timing will be confirmed by the provider.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
              _detailPanel(
                icon: Icons.policy_outlined,
                title: 'Terms and cancellation',
                children: [
                  Text(service.policy),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'I accept the reservation terms and cancellation policy.',
                    ),
                    value: _accepted,
                    onChanged: (accepted) =>
                        setState(() => _accepted = accepted ?? false),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => setState(() => _draft = null),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: safarCoral,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      onPressed: _accepted && !_submitting
                          ? () async {
                              if (_submitted != null) return;
                              if (_stay) {
                                final now = DateTime.now();
                                final property = widget.property!;
                                final room = property.activeRooms
                                    .where(
                                      (room) => room.id == draft.roomTypeId,
                                    )
                                    .firstOrNull;
                                if (room == null ||
                                    draft.inventoryUnits >
                                        property.availableForStay(
                                          room,
                                          property.bookings(widget.repository),
                                          draft.dates,
                                          now,
                                        )) {
                                  _message(
                                    'The selected room is no longer available.',
                                  );
                                  return;
                                }
                                final offer = property.bestDeal(
                                  room,
                                  draft.dates,
                                  draft.quantity ~/ draft.inventoryUnits,
                                  draft.inventoryUnits,
                                  widget.repository,
                                  now,
                                );
                                final savings = offer == null
                                    ? 0
                                    : dealSavings(
                                        offer,
                                        room.rate,
                                        draft.quantity,
                                      );
                                if (offer?.id != draft.promotionId ||
                                    offer?.title != draft.promotionTitle ||
                                    savings != draft.discount ||
                                    room.rate != draft.rate) {
                                  setState(() => _draft = null);
                                  _message(
                                    'The room price or promotion changed. Review the updated quote.',
                                  );
                                  return;
                                }
                              }
                              await _submitRequest(draft);
                            }
                          : null,
                      icon: const Icon(Icons.send_outlined),
                      label: const Text('Submit request'),
                    ),
                  ),
                ],
              ),
            ] else
              Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_stay) ...[
                      _stayRoomDetails(),
                      _travelerDetailsSection(),
                      _optionalDetailsSection(),
                      _scheduleCard(),
                    ] else if (_car) ...[
                      _rentalVehicleDetails(),
                      _travelerDetailsSection(),
                      _optionalDetailsSection(),
                      _pickupPointCard(),
                      _returnPoint(),
                      _scheduleCard(),
                    ] else if (_tour) ...[
                      _tourPackageDetails(),
                      _travelerDetailsSection(),
                      _optionalDetailsSection(),
                      _tourDepartureCard(),
                      _rentalSection('Travelers', [
                        _number('Number of travelers', _quantity),
                      ]),
                    ] else
                      DropdownButtonFormField<int>(
                        isExpanded: true,
                        initialValue: _option,
                        decoration: InputDecoration(
                          labelText: _car
                              ? 'Rental type'
                              : 'Scheduled departure',
                        ),
                        items: [
                          if (_car) ...[
                            if (_rental.selfDrive)
                              const DropdownMenuItem(
                                value: 0,
                                child: Text('Self-drive'),
                              ),
                            if (_rental.hasDriver)
                              const DropdownMenuItem(
                                value: 1,
                                child: Text('Chauffeur-driven'),
                              ),
                          ],
                          if (_tour)
                            for (
                              var index = 0;
                              index < _departures.length;
                              index++
                            )
                              DropdownMenuItem(
                                value: index,
                                child: Text(
                                  MaterialLocalizations.of(
                                    context,
                                  ).formatMediumDate(_departure(index).start),
                                ),
                              ),
                        ],
                        onChanged: (value) =>
                            setState(() => _option = value ?? 0),
                      ),
                    const SizedBox(height: 12),
                    if (_car)
                      _rentalPriceSection(service.policy)
                    else if (_tour)
                      _tourPriceSection()
                    else
                      _rentalSection('Price And Cancellation', [
                        Text(
                          _stay
                              ? 'PKR ${_selectedRoom.rate} per night'
                              : 'PKR ${service.rate} · ${service.promotionPercent}% demo discount',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                color: Theme.of(context).colorScheme.primary,
                                fontWeight: FontWeight.w900,
                              ),
                        ),
                        Text(service.policy),
                      ]),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _review,
                      style: _car
                          ? FilledButton.styleFrom(
                              backgroundColor: safarCoral,
                              foregroundColor: Colors.white,
                            )
                          : null,
                      child: const Text('Review Booking'),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
