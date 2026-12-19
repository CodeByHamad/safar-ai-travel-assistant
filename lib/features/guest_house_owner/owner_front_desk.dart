import '../../core/platform/safar_method_channel.dart';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/widgets/safar_photo.dart';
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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Verify Booking Pass')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            margin: EdgeInsets.zero,
            color: const Color(0xFF0B3F46),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 242,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final side = (constraints.maxWidth - 40).clamp(
                        0.0,
                        182.0,
                      );
                      final window = Rect.fromCenter(
                        center: Offset(
                          constraints.maxWidth / 2,
                          constraints.maxHeight / 2,
                        ),
                        width: side,
                        height: side,
                      );
                      return Stack(
                        clipBehavior: Clip.hardEdge,
                        children: [
                          if (_camera)
                            Positioned.fill(
                              child: MobileScanner(
                                controller: _scanner,
                                scanWindow: window,
                                errorBuilder: (context, error) =>
                                    const ColoredBox(
                                      color: Color(0xFF0B3F46),
                                      child: Center(
                                        child: Padding(
                                          padding: EdgeInsets.all(24),
                                          child: Text(
                                            'Camera unavailable. Allow camera access or enter the reference below.',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                onDetect: (capture) {
                                  final code =
                                      capture.barcodes.firstOrNull?.rawValue;
                                  if (code != null) _verify(code);
                                },
                              ),
                            ),
                          Positioned.fromRect(
                            rect: window,
                            child: IgnorePointer(
                              child: _BookingScanFrame(camera: _camera),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        _camera
                            ? 'Align the booking QR inside the frame'
                            : 'Scan a booking QR',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                      if (!_camera)
                        const Text(
                          'Use the QR on a paid Safar AI booking pass.',
                          style: TextStyle(color: Color(0xFFD5F1F3)),
                        ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: () => setState(() => _camera = !_camera),
                            icon: Icon(
                              _camera
                                  ? Icons.videocam_off_outlined
                                  : Icons.camera_alt_outlined,
                            ),
                            label: Text(
                              _camera ? 'Close camera' : 'Open camera',
                            ),
                          ),
                          if (_camera)
                            ValueListenableBuilder<MobileScannerState>(
                              valueListenable: _scanner,
                              builder: (context, state, child) =>
                                  IconButton.filledTonal(
                                    tooltip: state.torchState == TorchState.on
                                        ? 'Turn flashlight off'
                                        : 'Turn flashlight on',
                                    onPressed:
                                        state.torchState ==
                                            TorchState.unavailable
                                        ? null
                                        : _scanner.toggleTorch,
                                    icon: Icon(
                                      state.torchState == TorchState.on
                                          ? Icons.flashlight_off_outlined
                                          : Icons.flashlight_on_outlined,
                                    ),
                                  ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card.outlined(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Verify manually', style: theme.textTheme.titleLarge),
                  const SizedBox(height: 4),
                  Text(
                    'Enter the reference shown on the booking pass.',
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _reference,
                    textCapitalization: TextCapitalization.characters,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.confirmation_number_outlined),
                      labelText: 'Booking reference',
                    ),
                    onSubmitted: _verify,
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: () => _verify(_reference.text),
                    icon: const Icon(Icons.verified_outlined),
                    label: const Text('Verify Reference'),
                  ),
                  if (_result case final result?) ...[
                    const SizedBox(height: 10),
                    Semantics(
                      liveRegion: true,
                      child: Material(
                        color: colors.errorContainer,
                        borderRadius: BorderRadius.circular(12),
                        child: ListTile(
                          leading: Icon(
                            Icons.error_outline,
                            color: colors.onErrorContainer,
                          ),
                          title: Text(
                            result,
                            style: TextStyle(color: colors.onErrorContainer),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BookingScanFrame extends StatelessWidget {
  const _BookingScanFrame({required this.camera});
  final bool camera;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      for (final (alignment, top, left) in [
        (Alignment.topLeft, true, true),
        (Alignment.topRight, true, false),
        (Alignment.bottomLeft, false, true),
        (Alignment.bottomRight, false, false),
      ])
        Align(
          alignment: alignment,
          child: Container(
            width: 25,
            height: 25,
            decoration: BoxDecoration(
              border: Border(
                top: top
                    ? const BorderSide(color: Color(0xFF8BDBE2), width: 3)
                    : BorderSide.none,
                bottom: top
                    ? BorderSide.none
                    : const BorderSide(color: Color(0xFF8BDBE2), width: 3),
                left: left
                    ? const BorderSide(color: Color(0xFF8BDBE2), width: 3)
                    : BorderSide.none,
                right: left
                    ? BorderSide.none
                    : const BorderSide(color: Color(0xFF8BDBE2), width: 3),
              ),
            ),
          ),
        ),
      if (!camera)
        const Icon(
          Icons.qr_code_scanner_rounded,
          color: Color(0xFF8BDBE2),
          size: 58,
        ),
    ],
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
  final _roomNumbers = TextEditingController();
  final _adults = TextEditingController(text: '1');
  final _children = TextEditingController(text: '0');
  final _requests = TextEditingController();
  final _transferReference = TextEditingController();
  late RoomType? _room = widget.property.activeRooms.firstOrNull;
  DateTime _arrival = DateTime.now();
  DateTime _departure = DateTime.now().add(const Duration(days: 1));
  WalkInPayment _payment = WalkInPayment.cash;
  bool _checkIn = false;
  bool _paymentReceived = false;
  bool get _online => _payment == WalkInPayment.online;
  bool get _hasBankDetails =>
      widget.property.walkInBankQr != null ||
      widget.property.walkInAccount.isNotEmpty;

  @override
  void dispose() {
    for (final field in [
      _name,
      _phone,
      _units,
      _roomNumbers,
      _adults,
      _children,
      _requests,
      _transferReference,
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

  Future<void> _save() async {
    if (!_paymentReceived || (_online && !_hasBankDetails)) return;
    if (!_form.currentState!.validate()) return;
    final room = _room;
    if (room == null ||
        _nights < 1 ||
        _arrival.isBefore(DateUtils.dateOnly(DateTime.now()))) {
      _error('Choose a room and a checkout date after arrival.');
      return;
    }
    final units = room.isPooled ? int.parse(_units.text.trim()) : 1;
    final numbers = room.isPooled
        ? _roomNumbers.text
              .split(',')
              .map((number) => number.trim().toUpperCase())
              .toList()
        : [room.roomNumber!];
    if (numbers.length != units ||
        numbers.any((number) => number.isEmpty) ||
        numbers.toSet().length != units) {
      _error('Enter a different room number for each room.');
      return;
    }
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
    if (!widget.property.roomNumbersAvailable(
      room,
      numbers,
      widget.property.bookings(widget.repository),
      dates,
      DateTime.now(),
    )) {
      _error(
        'A room number is already reserved or belongs to another room listing.',
      );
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
        propertyId: widget.property.propertyId,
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
      paymentReceived: _paymentReceived,
      roomNumbers: numbers,
      ownerSample: widget.repository.persistWalkIn == null,
      paymentReference: _transferReference.text,
    );
    if (booking == null) {
      _error(
        'Confirm payment and enter the transfer reference before booking.',
      );
      return;
    }
    var checkedIn = false;
    if (_checkIn && _canCheckInImmediately) {
      final now = DateTime.now();
      checkedIn = widget.repository.checkIn(
        booking,
        belongsToProperty: widget.property.ownsBooking,
        hasCapacity: () =>
            widget.property.canCheckIn(booking, widget.repository, now),
        at: now,
      );
    }
    final persistWalkIn = widget.repository.persistWalkIn;
    if (persistWalkIn != null) {
      try {
        if (!await persistWalkIn(booking)) {
          widget.repository.remove(booking);
          if (!mounted) return;
          _error(
            'The room was not reserved. Check availability and try again.',
          );
          return;
        }
        booking.remote = true;
      } catch (_) {
        widget.repository.remove(booking);
        if (!mounted) return;
        _error(
          'Could not save the walk-in booking. Check your connection and retry.',
        );
        return;
      }
    }
    if (!mounted) return;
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
    final units = room?.isPooled == false
        ? 1
        : (int.tryParse(_units.text.trim()) ?? 0).clamp(0, 100);
    final quantity = units * (_nights < 0 ? 0 : _nights);
    final rate = room?.rate ?? 0;
    final deal = room == null ? null : _offer(room, units);
    final discount = deal == null ? 0 : dealSavings(deal, rate, quantity);
    final available = room == null || _nights < 1
        ? null
        : widget.property.availableForStay(
            room,
            widget.property.bookings(widget.repository),
            DateTimeRange(start: _arrival, end: _departure),
            DateTime.now(),
          );
    return Scaffold(
      appBar: AppBar(title: const Text('Register Walk-in Guest')),
      body: Form(
        key: _form,
        onChanged: () {
          if (_paymentReceived) setState(() => _paymentReceived = false);
        },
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
              if (room?.isPooled == true) ...[
                _field(_units, 'Rooms', minimum: 1),
                _field(_roomNumbers, 'Room number(s)'),
                const Text(
                  'For multiple rooms, separate the numbers with commas.',
                ),
                const SizedBox(height: 8),
              ] else if (room?.roomNumber case final number?)
                ListTile(
                  leading: const Icon(Icons.meeting_room_outlined),
                  title: Text('Room $number'),
                  subtitle: const Text('Assigned room'),
                ),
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
                      _paymentReceived = false;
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
                decoration: const InputDecoration(labelText: 'Payment method'),
                items: [
                  for (final arrangement in WalkInPayment.values)
                    DropdownMenuItem(
                      value: arrangement,
                      child: Text(arrangement.label),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      _payment = value;
                      _paymentReceived = false;
                    });
                  }
                },
              ),
              if (_online) ...[
                if (widget.property.walkInBankQr case final qr?)
                  Card(
                    color: Colors.white,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: SafarPhoto(
                        qr,
                        height: 220,
                        fit: BoxFit.contain,
                        semanticLabel: 'Scan this bank QR to pay',
                      ),
                    ),
                  ),
                if (widget.property.walkInAccount.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: SelectableText(
                      'Account or IBAN\n${widget.property.walkInAccount}',
                    ),
                  ),
                if (!_hasBankDetails)
                  const ListTile(
                    title: Text(
                      'Add the bank QR or account in Account settings to accept online payments.',
                    ),
                  ),
                if (_hasBankDetails)
                  _field(_transferReference, 'Bank transfer reference'),
              ],
              CheckboxListTile(
                controlAffinity: ListTileControlAffinity.leading,
                value: _paymentReceived,
                onChanged: _online && !_hasBankDetails
                    ? null
                    : (value) =>
                          setState(() => _paymentReceived = value ?? false),
                title: Text(
                  _online ? 'Bank transfer received' : 'Cash received',
                ),
                subtitle: const Text(
                  'Confirm the full booking amount before reserving the room.',
                ),
              ),
              if (_canCheckInImmediately)
                CheckboxListTile(
                  controlAffinity: ListTileControlAffinity.leading,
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
                    '${deal == null ? '' : ' · ${deal.title} saves PKR $discount'}'
                    '${available == null ? '' : '\n$available room(s) available for these dates'}',
                  ),
                ),
              ),
              FilledButton(
                onPressed:
                    room == null ||
                        !_paymentReceived ||
                        (_online && !_hasBankDetails)
                    ? null
                    : _save,
                child: const Text('Register Walk-in'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool get _canCheckInImmediately {
    final now = DateTime.now();
    return _paymentReceived &&
        DateUtils.isSameDay(_arrival, now) &&
        _departure.isAfter(now);
  }
}

class _WalkInSuccess extends StatefulWidget {
  const _WalkInSuccess({
    required this.booking,
    required this.property,
    required this.repository,
  });
  final DemoBooking booking;
  final DemoProperty property;
  final DemoBookingRepository repository;

  @override
  State<_WalkInSuccess> createState() => _WalkInSuccessState();
}

class _WalkInSuccessState extends State<_WalkInSuccess> {
  static const _downloadChannel = SafarMethodChannel('safar/rental_slip');
  bool _downloading = false;

  String _date(DateTime value) =>
      '${MaterialLocalizations.of(context).formatMediumDate(value)} · ${TimeOfDay.fromDateTime(value).format(context)}';

  Future<void> _download() async {
    if (_downloading) return;
    setState(() => _downloading = true);
    try {
      final booking = widget.booking;
      final details = booking.details!;
      final qr = await QrPainter(
        data: booking.ticketPayload,
        version: QrVersions.auto,
        gapless: true,
        eyeStyle: const QrEyeStyle(color: Colors.black),
        dataModuleStyle: const QrDataModuleStyle(color: Colors.black),
      ).toImageData(240, format: ui.ImageByteFormat.png);
      final path = await _downloadChannel.invokeMethod<String>(
        'downloadGuestHousePdf',
        {
          'property': widget.property.profile.name,
          'phone': widget.property.profile.contact,
          'bookingId': booking.reference,
          'guest': details.traveler,
          'guestPhone': booking.guestPhone ?? '',
          'room': details.option,
          'roomNumbers': booking.assignedRoomNumbers.join(', '),
          'checkIn': _date(booking.dates.start),
          'checkOut': _date(booking.dates.end),
          'guests': details.guestCount,
          'nights':
              booking.quantity ~/
              (details.inventoryUnits == 0 ? 1 : details.inventoryUnits),
          'rooms': details.inventoryUnits,
          'total': booking.total,
          'payment': booking.walkInPayment?.label ?? 'Paid',
          if (qr != null)
            'qrPng': qr.buffer.asUint8List(qr.offsetInBytes, qr.lengthInBytes),
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Receipt saved to Downloads${path == null ? '' : ': $path'}',
          ),
        ),
      );
    } on PlatformException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.message ?? 'Could not save the receipt.'),
          ),
        );
      }
    } on MissingPluginException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Receipt download is unavailable on this platform.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Booking receipt')),
    body: ListenableBuilder(
      listenable: widget.repository,
      builder: (context, _) {
        final booking = widget.booking;
        final details = booking.details!;
        final colors = Theme.of(context).colorScheme;
        final type = Theme.of(context).textTheme;
        final room = widget.property.roomFor(booking);
        final nights = booking.quantity ~/ details.inventoryUnits;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    colors.primary,
                    colors.primary.withValues(alpha: .78),
                  ],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.hotel_rounded, color: Colors.white),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          widget.property.profile.name,
                          style: type.titleMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const Icon(Icons.verified_rounded, color: Colors.white70),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'WALK-IN GUEST BOOKING',
                    style: type.labelMedium?.copyWith(
                      color: Colors.white70,
                      letterSpacing: 1.3,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    'Booking receipt',
                    style: type.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SelectableText(
                    'Booking ID  ${booking.reference}',
                    style: type.bodyMedium?.copyWith(color: Colors.white),
                  ),
                ],
              ),
            ),
            _guestReceiptSection(
              context,
              'Guest details',
              Icons.person_outline_rounded,
              [
                _guestReceiptRow(context, 'Guest name', details.traveler),
                _guestReceiptRow(
                  context,
                  'Contact number',
                  booking.guestPhone ?? '—',
                ),
                _guestReceiptRow(context, 'Guests', '${details.guestCount}'),
              ],
            ),
            _guestReceiptSection(context, 'Stay details', Icons.bed_outlined, [
              _guestReceiptRow(
                context,
                'Room type',
                room?.name ?? details.option,
              ),
              _guestReceiptRow(
                context,
                'Room number(s)',
                booking.assignedRoomNumbers.isEmpty
                    ? 'Assignment pending'
                    : booking.assignedRoomNumbers.join(', '),
              ),
              _guestReceiptRow(context, 'Check-in', _date(booking.dates.start)),
              _guestReceiptRow(context, 'Check-out', _date(booking.dates.end)),
              _guestReceiptRow(
                context,
                'Duration',
                '$nights night${nights == 1 ? '' : 's'}',
              ),
              _guestReceiptRow(context, 'Rooms', '${details.inventoryUnits}'),
            ]),
            _guestReceiptSection(
              context,
              'Payment summary',
              Icons.receipt_long_outlined,
              [
                _guestReceiptRow(
                  context,
                  'Rate per night',
                  'PKR ${details.rate}',
                ),
                _guestReceiptRow(
                  context,
                  'Payment method',
                  booking.walkInPayment?.label ?? 'Paid',
                ),
                if (booking.paymentReference?.isNotEmpty ?? false)
                  _guestReceiptRow(
                    context,
                    'Transfer reference',
                    booking.paymentReference!,
                  ),
                const Divider(height: 18),
                _guestReceiptRow(
                  context,
                  'Grand total',
                  'PKR ${booking.total}',
                  strong: true,
                ),
              ],
            ),
            Card.outlined(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.qr_code_2_rounded, color: colors.primary),
                        const SizedBox(width: 8),
                        Text(
                          'Booking QR code',
                          style: type.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    QrImageView(
                      data: booking.ticketPayload,
                      size: 184,
                      backgroundColor: Colors.white,
                      semanticsLabel: 'Guest house booking QR code',
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Scan this code to look up and verify the booking.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Thank you for choosing ${widget.property.profile.name}. Keep this receipt for your records.',
              textAlign: TextAlign.center,
              style: type.bodySmall?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        );
      },
    ),
    bottomNavigationBar: SafeArea(
      minimum: const EdgeInsets.fromLTRB(16, 8, 16, 14),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => openOwnerBookingDetails(
                context,
                widget.booking,
                widget.property,
                widget.repository,
              ),
              icon: const Icon(Icons.receipt_long_outlined),
              label: const Text('View booking details'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton.icon(
              onPressed: _downloading ? null : _download,
              icon: _downloading
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.download_rounded),
              label: Text(_downloading ? 'Preparing…' : 'Download receipt'),
            ),
          ),
        ],
      ),
    ),
  );
}

Widget _guestReceiptSection(
  BuildContext context,
  String title,
  IconData icon,
  List<Widget> children,
) => Card(
  margin: const EdgeInsets.only(bottom: 12),
  child: Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary, size: 20),
            const SizedBox(width: 9),
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...children,
      ],
    ),
  ),
);

Widget _guestReceiptRow(
  BuildContext context,
  String label,
  String value, {
  bool strong = false,
}) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 4),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        flex: 4,
        child: Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontWeight: strong ? FontWeight.w700 : null,
          ),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        flex: 5,
        child: Text(
          value,
          textAlign: TextAlign.end,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
            color: strong ? Theme.of(context).colorScheme.primary : null,
          ),
        ),
      ),
    ],
  ),
);
