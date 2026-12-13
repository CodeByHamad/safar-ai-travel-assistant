import 'package:flutter/material.dart';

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
    this.property,
    this.roomId,
  });

  final BookingService service;
  final DemoBookingRepository repository;
  final String traveler;
  final RentalVehicle? rental;
  final DemoProperty? property;
  final String? roomId;

  @override
  State<ReservationFlow> createState() => _ReservationFlowState();
}

class _ReservationFlowState extends State<ReservationFlow> {
  final _form = GlobalKey<FormState>();
  final _guide = TextEditingController();
  final _requests = TextEditingController();
  final _quantity = TextEditingController(text: '1');
  final _adults = TextEditingController(text: '1');
  final _children = TextEditingController(text: '0');
  late final _departures = [
    for (final offset in [10, 24, 38])
      DateTime.now().add(Duration(days: offset)),
  ];
  DateTimeRange? _dates;
  late TimeOfDay _startTime = TimeOfDay(hour: _stay ? 14 : 9, minute: 0);
  late TimeOfDay _endTime = TimeOfDay(hour: _stay ? 11 : 9, minute: 0);
  final _pickupAddress = TextEditingController();
  String _pickupMapLink = '';
  String _returnLocation = 'Gilgit Airport';
  late int _option = _car && !_rental.selfDrive ? 1 : 0;
  bool _accepted = false;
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
  int get _roomCapacity => _selectedRoom.capacity;
  int get _roomInventory => _selectedRoom.units;

  @override
  void dispose() {
    for (final controller in [
      _guide,
      _requests,
      _quantity,
      _adults,
      _children,
      _pickupAddress,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  DateTimeRange _departure(int index) {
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
    final reserved = widget.repository.activeFor(widget.service, dates);
    return reserved
        .where((booking) => booking.details?.option == option)
        .fold(
          capacity,
          (remaining, booking) => remaining - booking.details!.inventoryUnits,
        );
  }

  Future<void> _chooseDates() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final dates = await showDateRangePicker(
      context: context,
      firstDate: today,
      lastDate: DateTime(today.year + 1, today.month, today.day),
      initialDateRange: _dates,
      helpText: _stay ? 'Choose your stay' : 'Choose rental dates',
      saveText: 'Apply dates',
      builder: (context, child) {
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        return Theme(
          data: theme.copyWith(
            datePickerTheme: DatePickerThemeData(
              backgroundColor: colors.surface,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              headerBackgroundColor: colors.primaryContainer,
              headerForegroundColor: colors.onPrimaryContainer,
              rangeSelectionBackgroundColor: colors.primaryContainer,
              rangePickerHeaderBackgroundColor: colors.primaryContainer,
              rangePickerHeaderForegroundColor: colors.onPrimaryContainer,
              rangePickerBackgroundColor: colors.surface,
              weekdayStyle: theme.textTheme.labelLarge,
            ),
          ),
          child: child!,
        );
      },
    );
    if (mounted && dates != null) setState(() => _dates = dates);
  }

  DateTime _at(DateTime date, TimeOfDay time) =>
      DateTime(date.year, date.month, date.day, time.hour, time.minute);

  void _review() {
    if (!_form.currentState!.validate()) return;
    final pickupAddress = _pickupAddress.text.trim();
    final chosen = _tour ? _departure(_option) : _dates;
    if (chosen == null) {
      _message('Select your reservation dates.');
      return;
    }
    if (_stay && DateUtils.isSameDay(chosen.start, chosen.end)) {
      _message('Choose a check-out date after the check-in date.');
      return;
    }
    final start = _tour ? chosen.start : _at(chosen.start, _startTime);
    final end = _tour ? chosen.end : _at(chosen.end, _endTime);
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
    final adults = _stay ? int.parse(_adults.text.trim()) : 0;
    final children = _stay ? int.parse(_children.text.trim()) : 0;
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
    if (_stay &&
        ((_selectedRoom.isPooled &&
                (adults > units * _selectedRoom.adults ||
                    children > units * _selectedRoom.children)) ||
            adults + children > units * _roomCapacity)) {
      _message('Select more rooms or a room type that fits all guests.');
      return;
    }
    if (units > _remaining(dates, option, capacity)) {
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
    final chauffeur = _car && _option == 1;
    setState(() {
      _accepted = false;
      _draft = ReservationDraft(
        service: widget.service,
        promotionId: deal?.id,
        promotionTitle: deal?.title,
        discountSnapshot: _stay
            ? (deal == null
                  ? 0
                  : dealSavings(deal, _selectedRoom.rate, units * nights))
            : null,
        dates: dates,
        option: option,
        propertyId: _stay ? widget.property!.propertyId : null,
        roomTypeId: _stay ? _selectedRoom.id : null,
        guestCount: _stay
            ? adults + children
            : _tour
            ? units
            : null,
        traveler: widget.traveler.trim().isEmpty
            ? 'Traveler'
            : widget.traveler.trim(),
        guideName: _guide.text.trim(),
        specifications: [
          if (_stay) ...[
            '$units room(s) · $adults adult(s) · $children child(ren)',
            '$nights night(s) · Up to $_roomCapacity guests per room',
            _selectedRoom.amenities,
            _selectedRoom.policies,
          ],
          if (_car) ...[
            '${_rental.specifications} · ${chauffeur ? 'Chauffeur-driven' : 'Self-drive'}',
            'Pickup: ${pickupAddress.isEmpty ? 'Google Maps pin' : pickupAddress}',
            if (_pickupMapLink.isNotEmpty) 'Pickup map: $_pickupMapLink',
            'Return: $_returnLocation',
            'Bring photo ID and a valid driving licence for self-drive.',
          ],
          if (_tour) ...[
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
      decoration: InputDecoration(labelText: label),
      validator: (value) {
        final count = int.tryParse(value?.trim() ?? '');
        return count == null || count < minimum || count > 50
            ? 'Enter a whole number from $minimum to 50'
            : null;
      },
    );
  }

  Widget _timeButton({required bool isStart}) {
    final value = isStart ? _startTime : _endTime;
    final label = _stay
        ? (isStart ? 'Check-in' : 'Check-out')
        : (isStart ? 'Pickup' : 'Return');
    return OutlinedButton(
      onPressed: () async {
        final time = await showTimePicker(context: context, initialTime: value);
        if (!mounted || time == null) return;
        setState(() {
          if (isStart) {
            _startTime = time;
          } else {
            _endTime = time;
          }
        });
      },
      child: Text('$label time: ${value.format(context)}'),
    );
  }

  Widget _dateButton(DateTimeRange? dates) {
    final format = MaterialLocalizations.of(context);
    return OutlinedButton.icon(
      onPressed: _chooseDates,
      icon: const Icon(Icons.calendar_today_outlined, size: 16),
      label: Text(
        dates == null
            ? (_stay
                  ? 'Choose check-in and checkout'
                  : 'Choose pickup and return dates')
            : '${format.formatShortDate(dates.start)} → ${format.formatShortDate(dates.end)}',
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
              title,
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

  Widget _returnPoint() => _rentalSection('Return location', [
    DropdownButtonFormField<String>(
      initialValue: _returnLocation,
      isExpanded: true,
      decoration: InputDecoration(
        border: _rentalFieldBorder(),
        prefixIcon: const Icon(Icons.flag_outlined),
      ),
      items: [
        for (final location in ['Gilgit Airport', 'Gilgit City Center'])
          DropdownMenuItem(value: location, child: Text(location)),
      ],
      onChanged: (location) {
        if (location != null) _returnLocation = location;
      },
    ),
  ]);

  Future<void> _choosePickupPoint() async {
    FocusScope.of(context).unfocus();
    final link = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (context) => PickupPointPicker(
          address: _pickupAddress.text.trim(),
          initialLink: _pickupMapLink,
        ),
      ),
    );
    if (mounted && link != null) {
      setState(() => _pickupMapLink = link);
      _form.currentState?.validate();
    }
  }

  Widget _pickupPointCard() {
    final colors = Theme.of(context).colorScheme;
    return _rentalSection('Enter Your pickup location', [
      TextFormField(
        controller: _pickupAddress,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(
          hintText: 'Address or nearby landmark',
          border: _rentalFieldBorder(),
          prefixIcon: const Icon(Icons.place_outlined),
        ),
        validator: (value) =>
            (value ?? '').trim().isEmpty && _pickupMapLink.isEmpty
            ? 'Enter a pickup location or choose a map pin'
            : null,
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          onPressed: _choosePickupPoint,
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
      if (_pickupMapLink.isNotEmpty)
        Align(
          alignment: Alignment.centerLeft,
          child: InputChip(
            avatar: Icon(
              Icons.check_circle_outline,
              size: 16,
              color: colors.primary,
            ),
            label: const Text('Google Maps pin added'),
            onDeleted: () => setState(() => _pickupMapLink = ''),
            deleteButtonTooltipMessage: 'Remove map pin',
          ),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final service = widget.service;
    final booking = _submitted;
    final draft = _draft;
    final dates = _dates;
    final roomDates =
        !_stay || dates == null || DateUtils.isSameDay(dates.start, dates.end)
        ? null
        : DateTimeRange(
            start: _at(dates.start, _startTime),
            end: _at(dates.end, _endTime),
          );
    return Scaffold(
      appBar: AppBar(
        title: Text(
          booking != null
              ? 'Request submitted'
              : draft != null
              ? 'Booking summary'
              : _car
              ? 'Reserve your car'
              : 'Reserve',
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
              onPressed: () => Navigator.pop(context, BookingExit.bookings),
              child: const Text('View Booking'),
            ),
            OutlinedButton(
              onPressed: () => Navigator.pop(context, BookingExit.home),
              child: const Text('Return to Home'),
            ),
          ] else ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SafarPhoto(service.image, height: 160, fit: BoxFit.cover),
            ),
            const SizedBox(height: 12),
            Text(service.name, style: Theme.of(context).textTheme.titleLarge),
            Text('${service.provider} · ${service.location}'),
            const Text('Demo verified provider'),
            const SizedBox(height: 12),
            if (draft != null) ...[
              Text(draft.option),
              Text(_dateLabel(draft.dates)),
              Text('Traveler: ${draft.traveler}'),
              if (draft.guideName.isNotEmpty)
                Text('Travel guide: ${draft.guideName}'),
              for (final specification in draft.specifications)
                Text(specification),
              if (draft.requests.isNotEmpty)
                Text('Special requests: ${draft.requests}'),
              const SizedBox(height: 12),
              Text('${draft.quantity} × PKR ${draft.rate} per ${draft.unit}'),
              Text(
                'Original price: PKR ${draft.base}',
                style: TextStyle(
                  decoration: draft.discount > 0
                      ? TextDecoration.lineThrough
                      : null,
                ),
              ),
              Text(
                '${draft.promotionTitle ?? 'Demo promotion'} · Save PKR ${draft.discount}',
              ),
              if (draft.additionalCharges > 0)
                Text('Chauffeur charges: PKR ${draft.additionalCharges}'),
              Text(
                'Total: PKR ${draft.total}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Text(service.policy),
              TextButton(
                onPressed: () => setState(() => _draft = null),
                child: const Text('Edit reservation'),
              ),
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
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: safarCoral,
                  foregroundColor: Colors.white,
                ),
                onPressed: _accepted
                    ? () {
                        if (_submitted != null) return;
                        if (_stay) {
                          final now = DateTime.now();
                          final property = widget.property!;
                          final room = property.activeRooms
                              .where((room) => room.id == draft.roomTypeId)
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
                              : dealSavings(offer, room.rate, draft.quantity);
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
                        setState(
                          () => _submitted = widget.repository.submit(draft),
                        );
                      }
                    : null,
                child: const Text('Submit Booking Request'),
              ),
            ] else
              Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<int>(
                      isExpanded: true,
                      initialValue: _option,
                      decoration: InputDecoration(
                        labelText: _stay
                            ? 'Room type'
                            : _car
                            ? 'Rental type'
                            : 'Scheduled departure',
                      ),
                      items: [
                        if (_stay)
                          for (final (index, room) in _rooms.indexed)
                            DropdownMenuItem(
                              value: index,
                              child: Text(room.name),
                            ),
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
                                MaterialLocalizations.of(context)
                                    .formatMediumDate(_departure(index).start),
                              ),
                            ),
                      ],
                      onChanged: (value) =>
                          setState(() => _option = value ?? 0),
                    ),
                    if (_stay)
                      Text(
                        'Up to $_roomCapacity guests · ${roomDates == null ? _roomInventory : _remaining(roomDates, _room, _roomInventory)} rooms available\n${_selectedRoom.amenities}\n${_selectedRoom.policies}',
                      ),
                    if (_car) ...[
                      const SizedBox(height: 12),
                      _rentalSection('Vehicle details', [
                        Text(_rental.specifications),
                        if (_rental.hasDriver)
                          Text(
                            'Chauffeur: PKR ${_rental.chauffeurCharge} per day',
                          ),
                        if (_rental.selfDrive)
                          const Text(
                            'Photo ID and a valid driving licence required for self-drive.',
                          ),
                      ]),
                      _pickupPointCard(),
                      _returnPoint(),
                      _rentalSection('Rental schedule', [
                        _dateButton(dates),
                        _timeButton(isStart: true),
                        _timeButton(isStart: false),
                      ]),
                    ],
                    if (_tour) ...[
                      Text(_dateLabel(_departure(_option))),
                      Text(
                        '${_remaining(_departure(_option), 'Scheduled departure', 8 + _option * 2)} seats · 4 days · Gilgit City Center',
                      ),
                      const Text(
                        'Karimabad → Attabad Lake → Passu Cones → Gilgit\nIncludes transport, lodging and breakfast. Entry fees and other meals are excluded.',
                      ),
                    ] else if (!_car) ...[
                      _dateButton(dates),
                      _timeButton(isStart: true),
                      _timeButton(isStart: false),
                    ],
                    if (!_car && (!_stay || _selectedRoom.isPooled))
                      _number(_stay ? 'Rooms' : 'Travelers', _quantity),
                    if (_stay) ...[
                      _number('Adults', _adults),
                      _number('Children', _children, minimum: 0),
                    ],
                    TextFormField(
                      controller: _guide,
                      decoration: const InputDecoration(
                        labelText: 'Travel Guide Name (optional)',
                      ),
                    ),
                    TextFormField(
                      controller: _requests,
                      decoration: const InputDecoration(
                        labelText: 'Special requests (optional)',
                      ),
                      maxLines: 2,
                    ),
                    const SizedBox(height: 12),
                    if (_car)
                      _rentalSection('Rate and cancellation', [
                        Text(
                          _rental.priceLabel,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        Text('${service.promotionPercent}% demo discount'),
                        const SizedBox(height: 6),
                        Text(service.policy),
                      ])
                    else ...[
                      Text(
                        _stay
                            ? 'PKR ${_selectedRoom.rate} per night'
                            : 'PKR ${service.rate} · ${service.promotionPercent}% demo discount',
                      ),
                      Text(service.policy),
                    ],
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
