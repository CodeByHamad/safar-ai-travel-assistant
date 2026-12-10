import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../bookings/booking_model.dart';
import 'owner_bookings.dart';
import 'owner_demo_data.dart';
import 'property_deal.dart';

Future<DateTime?> pickOwnerDateTime(
  BuildContext context,
  DateTime initial,
) async {
  final now = DateTime.now();
  final date = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(now.year - 1),
    lastDate: DateTime(now.year + 2, 12, 31),
  );
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(initial),
  );
  return time == null
      ? null
      : DateTime(date.year, date.month, date.day, time.hour, time.minute);
}

String ownerDateTime(BuildContext context, DateTime value) =>
    '${MaterialLocalizations.of(context).formatMediumDate(value)} · ${TimeOfDay.fromDateTime(value).format(context)}';

class OwnerTicketScanner extends StatefulWidget {
  const OwnerTicketScanner({
    super.key,
    required this.property,
    required this.repository,
  });
  final DemoProperty property;
  final DemoBookingRepository repository;

  @override
  State<OwnerTicketScanner> createState() => _OwnerTicketScannerState();
}

class _OwnerTicketScannerState extends State<OwnerTicketScanner> {
  final _reference = TextEditingController();
  final _scanner = MobileScannerController(formats: [BarcodeFormat.qrCode]);
  bool _camera = false;
  bool _busy = false;
  String? _result;

  @override
  void dispose() {
    _reference.dispose();
    _scanner.dispose();
    super.dispose();
  }

  Future<void> _verify(String input) async {
    if (_busy || input.trim().isEmpty) return;
    _busy = true;
    if (_camera) {
      setState(() => _camera = false);
      await _scanner.stop();
    }
    if (!mounted) return;
    final booking = widget.repository.findTicket(input);
    final check = widget.repository.verifyTicket(
      booking,
      belongsToProperty: widget.property.ownsBooking,
    );
    if (check == DemoTicketStatus.valid) {
      _result = null;
      await openOwnerBookingDetails(
        context,
        booking!,
        widget.property,
        widget.repository,
      );
    } else {
      setState(
        () => _result = switch (check) {
          DemoTicketStatus.unknown => 'Booking reference not found.',
          DemoTicketStatus.wrongProperty =>
            'This booking belongs to another service or property.',
          DemoTicketStatus.used =>
            'This booking pass has already been used for check-in.',
          DemoTicketStatus.unpaid =>
            'The reservation must be confirmed and paid.',
          DemoTicketStatus.inactive =>
            'This booking is cancelled, declined, or expired.',
          DemoTicketStatus.outsideStay =>
            'The guest can check in on the scheduled arrival date.',
          DemoTicketStatus.valid => null,
        },
      );
    }
    _busy = false;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Verify Booking Pass')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card.outlined(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_camera)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: SizedBox(
                      height: 210,
                      child: MobileScanner(
                        controller: _scanner,
                        errorBuilder: (context, error) => const Center(
                          child: Text(
                            'Camera unavailable. Allow camera access or enter the reference below.',
                          ),
                        ),
                        onDetect: (capture) {
                          final code = capture.barcodes.firstOrNull?.rawValue;
                          if (code != null) _verify(code);
                        },
                      ),
                    ),
                  )
                else
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Icon(Icons.qr_code_scanner, size: 64),
                  ),
                const Text(
                  'Scan a paid Safar AI demo booking pass or enter the reference below.',
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => setState(() => _camera = !_camera),
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: Text(_camera ? 'Close camera' : 'Open camera'),
                    ),
                    if (_camera)
                      IconButton(
                        tooltip: 'Toggle flashlight',
                        onPressed: _scanner.toggleTorch,
                        icon: const Icon(Icons.flashlight_on_outlined),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _reference,
          decoration: const InputDecoration(
            labelText: 'Booking reference',
            border: OutlineInputBorder(),
          ),
          onSubmitted: _verify,
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: () => _verify(_reference.text),
          child: const Text('Verify Reference'),
        ),
        if (_result case final result?)
          Card.outlined(
            child: ListTile(
              leading: const Icon(Icons.error_outline),
              title: Text(result),
            ),
          ),
      ],
    ),
  );
}

class OwnerWalkIn extends StatefulWidget {
  const OwnerWalkIn({
    super.key,
    required this.property,
    required this.repository,
  });
  final DemoProperty property;
  final DemoBookingRepository repository;

  @override
  State<OwnerWalkIn> createState() => _OwnerWalkInState();
}

class _OwnerWalkInState extends State<OwnerWalkIn> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _units = TextEditingController(text: '1');
  final _adults = TextEditingController(text: '1');
  final _children = TextEditingController(text: '0');
  final _requests = TextEditingController();
  late RoomType? _room = widget.property.activeRooms.firstOrNull;
  DateTime _arrival = DateTime.now();
  DateTime _departure = DateTime.now().add(const Duration(days: 1));
  WalkInPayment _payment = WalkInPayment.cash;
  bool _checkIn = false;

  @override
  void dispose() {
    for (final field in [
      _name,
      _phone,
      _units,
      _adults,
      _children,
      _requests,
    ]) {
      field.dispose();
    }
    super.dispose();
  }

  int get _nights =>
      DateTime.utc(_departure.year, _departure.month, _departure.day)
          .difference(DateTime.utc(_arrival.year, _arrival.month, _arrival.day))
          .inDays;
  PropertyDeal? _offer(RoomType room, int units) {
    if (_nights < 1 || units < 1) return null;
    return widget.property.bestDeal(
      room,
      DateTimeRange(start: _arrival, end: _departure),
      _nights,
      units,
      widget.repository,
      DateTime.now(),
    );
  }

  void _error(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  void _save() {
    if (!_form.currentState!.validate()) return;
    final room = _room;
    if (room == null ||
        _nights < 1 ||
        _arrival.isBefore(DateUtils.dateOnly(DateTime.now()))) {
      _error('Choose a room and a checkout date after arrival.');
      return;
    }
    final units = int.parse(_units.text.trim());
    final adults = int.parse(_adults.text.trim());
    final children = int.parse(_children.text.trim());
    final dates = DateTimeRange(start: _arrival, end: _departure);
    final available = widget.property.availableForStay(
      room,
      widget.property.bookings(widget.repository),
      dates,
      DateTime.now(),
    );
    if (adults + children > units * room.capacity ||
        (room.isPooled &&
            (adults > units * room.adults ||
                children > units * room.children))) {
      _error('This room selection cannot accommodate all guests.');
      return;
    }
    if (units > available) {
      _error('Only $available room(s) are available for this stay.');
      return;
    }
    final profile = widget.property.profile;
    final deal = _offer(room, units);
    final booking = widget.repository.registerWalkIn(
      ReservationDraft(
        service: (
          kind: ReservationKind.stay,
          name: profile.name,
          provider: profile.name,
          location: profile.address,
          image: room.image,
          rate: room.rate,
          promotionPercent: 0,
          policy: profile.policies,
        ),
        dates: dates,
        promotionId: deal?.id,
        promotionTitle: deal?.title,
        discountSnapshot: deal == null
            ? 0
            : dealSavings(deal, room.rate, units * _nights),
        option: room.name,
        traveler: _name.text.trim(),
        propertyId: DemoProperty.id,
        roomTypeId: room.id,
        guestCount: adults + children,
        specifications: ['$adults adult(s) · $children child(ren)'],
        requests: _requests.text.trim(),
        inventoryUnits: units,
        rate: room.rate,
        quantity: units * _nights,
        unit: 'room-night',
      ),
      phone: _phone.text.trim(),
      payment: _payment,
    );
    var checkedIn = false;
    if (_checkIn) {
      final now = DateTime.now();
      checkedIn = widget.repository.checkIn(
        booking,
        belongsToProperty: widget.property.ownsBooking,
        hasCapacity: () =>
            widget.property.canCheckIn(booking, widget.repository, now),
        at: now,
      );
    }
    _error(
      checkedIn ? 'Walk-in registered and checked in.' : 'Walk-in registered.',
    );
    Navigator.pushReplacement<void, void>(
      context,
      MaterialPageRoute(
        builder: (context) => _WalkInSuccess(
          booking: booking,
          property: widget.property,
          repository: widget.repository,
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    int? minimum,
    bool optional = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextFormField(
      controller: controller,
      keyboardType: minimum != null ? TextInputType.number : null,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      onChanged: (_) => setState(() {}),
      validator: (value) {
        final text = (value ?? '').trim();
        if (optional) return null;
        if (minimum != null) {
          final number = int.tryParse(text);
          return number == null || number < minimum || number > 100
              ? 'Enter a valid count'
              : null;
        }
        return text.isEmpty ? 'Required field' : null;
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final room = _room;
    final units = (int.tryParse(_units.text.trim()) ?? 0).clamp(0, 100);
    final quantity = units * (_nights < 0 ? 0 : _nights);
    final rate = room?.rate ?? 0;
    final deal = room == null ? null : _offer(room, units);
    final discount = deal == null ? 0 : dealSavings(deal, rate, quantity);
    final canCheckIn =
        _payment != WalkInPayment.atProperty &&
        DateUtils.isSameDay(_arrival, DateTime.now());
    return Scaffold(
      appBar: AppBar(title: const Text('Register Walk-in Guest')),
      body: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _field(_name, 'Guest name'),
              _field(_phone, 'Contact number'),
              if (room == null)
                const Text('Add an active room before registering a walk-in.'),
              DropdownButtonFormField<RoomType>(
                initialValue: room,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Room type'),
                items: [
                  for (final item in widget.property.activeRooms)
                    DropdownMenuItem(value: item, child: Text(item.name)),
                ],
                onChanged: (value) => setState(() => _room = value),
              ),
              const SizedBox(height: 10),
              _field(_units, 'Rooms', minimum: 1),
              _field(_adults, 'Adults', minimum: 1),
              _field(_children, 'Children', minimum: 0),
              for (final (label, value, start) in [
                ('Arrival', _arrival, true),
                ('Checkout', _departure, false),
              ])
                OutlinedButton.icon(
                  icon: const Icon(Icons.event_outlined),
                  label: Text('$label: ${ownerDateTime(context, value)}'),
                  onPressed: () async {
                    final date = await pickOwnerDateTime(context, value);
                    if (date == null || !mounted) return;
                    setState(() {
                      if (start) {
                        _arrival = date;
                      } else {
                        _departure = date;
                      }
                    });
                  },
                ),
              _field(_requests, 'Special requests (optional)', optional: true),
              DropdownButtonFormField<WalkInPayment>(
                initialValue: _payment,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Payment arrangement',
                ),
                items: [
                  for (final arrangement in WalkInPayment.values)
                    DropdownMenuItem(
                      value: arrangement,
                      child: Text(arrangement.label),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _payment = value);
                },
              ),
              if (canCheckIn)
                CheckboxListTile(
                  value: _checkIn,
                  title: const Text('Check in immediately'),
                  onChanged: (value) =>
                      setState(() => _checkIn = value ?? false),
                ),
              Card.outlined(
                child: ListTile(
                  title: Text('Total: PKR ${rate * quantity - discount}'),
                  subtitle: Text(
                    '$rate PKR per night · $_nights night(s)'
                    '${deal == null ? '' : ' · ${deal.title} saves PKR $discount'}',
                  ),
                ),
              ),
              FilledButton(
                onPressed: room == null ? null : _save,
                child: const Text('Register Walk-in'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WalkInSuccess extends StatelessWidget {
  const _WalkInSuccess({
    required this.booking,
    required this.property,
    required this.repository,
  });
  final DemoBooking booking;
  final DemoProperty property;
  final DemoBookingRepository repository;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Walk-in registered')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ListTile(
          leading: const Icon(Icons.check_circle_outline),
          title: Text(booking.details!.traveler),
          subtitle: Text(booking.reference),
        ),
        FilledButton(
          onPressed: () =>
              openOwnerBookingDetails(context, booking, property, repository),
          child: const Text('View Booking'),
        ),
      ],
    ),
  );
}
