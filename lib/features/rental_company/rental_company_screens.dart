import '../../core/platform/safar_method_channel.dart';
import '../traveler/provider_reviews.dart';
import '../bookings/booking_model.dart' show ReservationKind;
import '../traveler/public_provider_repository.dart';

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/theme/safar_tokens.dart';
import '../../core/widgets/safar_photo.dart';
import 'rental_company_models.dart';
import 'rental_company_repository.dart';
import '../auth/registration_cover_uploader.dart';

class RentalBookingQrScanner extends StatefulWidget {
  const RentalBookingQrScanner({super.key, required this.repository});
  final RentalCompanyRepository repository;

  @override
  State<RentalBookingQrScanner> createState() => _RentalBookingQrScannerState();
}

class _RentalBookingQrScannerState extends State<RentalBookingQrScanner> {
  final _scanner = MobileScannerController(formats: [BarcodeFormat.qrCode]);
  final _reference = TextEditingController();
  bool _cameraOn = false;
  bool _openingBooking = false;
  String? _message;

  @override
  void dispose() {
    _scanner.dispose();
    _reference.dispose();
    super.dispose();
  }

  RentalBooking? _findBooking(String rawValue) {
    var value = rawValue.trim();
    value = value.replaceFirst(
      RegExp(r'^(SAFAR-RENTAL:|SAFAR:)', caseSensitive: false),
      '',
    );
    for (final booking in widget.repository.bookings) {
      if (booking.id.toLowerCase() == value.toLowerCase()) return booking;
    }
    return null;
  }

  Future<void> _lookup(String value) async {
    if (_openingBooking || value.trim().isEmpty) return;
    final booking = _findBooking(value);
    if (booking == null) {
      setState(
        () => _message = 'No rental booking matches that QR or reference.',
      );
      return;
    }
    _openingBooking = true;
    if (_cameraOn) {
      setState(() => _cameraOn = false);
      await _scanner.stop();
    }
    if (!mounted) return;
    setState(() => _message = null);
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => RentalBookingDetails(
          repository: widget.repository,
          bookingId: booking.id,
        ),
      ),
    );
    _openingBooking = false;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final type = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Scan Booking QR')),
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
                          if (_cameraOn)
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
                                            'Camera unavailable. Allow camera access or enter the booking reference below.',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                onDetect: (capture) {
                                  final value =
                                      capture.barcodes.firstOrNull?.rawValue;
                                  if (value != null) _lookup(value);
                                },
                              ),
                            ),
                          Positioned.fromRect(
                            rect: window,
                            child: IgnorePointer(
                              child: _RentalScanFrame(cameraOn: _cameraOn),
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
                        _cameraOn
                            ? 'Align the rental booking QR inside the frame'
                            : 'Scan a customer booking pass',
                        style: type.titleMedium?.copyWith(color: Colors.white),
                      ),
                      if (!_cameraOn)
                        const Text(
                          'Scan the Safar rental booking QR to open its details.',
                          style: TextStyle(color: Color(0xFFD5F1F3)),
                        ),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: FilledButton.tonalIcon(
                          onPressed: () async {
                            setState(() => _cameraOn = !_cameraOn);
                            if (_cameraOn) {
                              await _scanner.start();
                            } else {
                              await _scanner.stop();
                            }
                          },
                          icon: Icon(
                            _cameraOn
                                ? Icons.videocam_off_outlined
                                : Icons.camera_alt_outlined,
                          ),
                          label: Text(
                            _cameraOn ? 'Close camera' : 'Open camera',
                          ),
                        ),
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
                  Text('Enter booking reference', style: type.titleLarge),
                  const SizedBox(height: 4),
                  Text(
                    'Use this if the customer cannot show their QR.',
                    style: type.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _reference,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Booking reference',
                      hintText: 'SF-24081',
                      prefixIcon: Icon(Icons.confirmation_number_outlined),
                    ),
                    onSubmitted: _lookup,
                  ),
                  if (_message != null) ...[
                    const SizedBox(height: 8),
                    Text(_message!, style: TextStyle(color: colors.error)),
                  ],
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _openingBooking
                        ? null
                        : () => _lookup(_reference.text),
                    icon: const Icon(Icons.search_rounded),
                    label: const Text('Find booking'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RentalScanFrame extends StatelessWidget {
  const _RentalScanFrame({required this.cameraOn});
  final bool cameraOn;
  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _RentalScanFramePainter(
      cameraOn ? Colors.white : const Color(0xFFC7FFF0),
    ),
    child: const SizedBox.expand(),
  );
}

class _RentalScanFramePainter extends CustomPainter {
  const _RentalScanFramePainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    const length = 28.0;
    const radius = 12.0;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..moveTo(0, length)
      ..lineTo(0, radius)
      ..quadraticBezierTo(0, 0, radius, 0)
      ..moveTo(size.width - length, 0)
      ..lineTo(size.width - radius, 0)
      ..quadraticBezierTo(size.width, 0, size.width, radius)
      ..moveTo(size.width, size.height - length)
      ..lineTo(size.width, size.height - radius)
      ..quadraticBezierTo(
        size.width,
        size.height,
        size.width - radius,
        size.height,
      )
      ..moveTo(length, size.height)
      ..lineTo(radius, size.height)
      ..quadraticBezierTo(0, size.height, 0, size.height - radius)
      ..moveTo(0, size.height - length)
      ..lineTo(0, length);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _RentalScanFramePainter oldDelegate) =>
      oldDelegate.color != color;
}

void _push(BuildContext context, Widget page) =>
    Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => page));
String _cash(int n) =>
    n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
String _shortDate(DateTime d) =>
    '${d.day} ${const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][d.month - 1]}';
String _shortDateTime(DateTime d) =>
    '${_shortDate(d)} Â· ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

class RentalFleetScreen extends StatefulWidget {
  const RentalFleetScreen({
    super.key,
    required this.repository,
    this.initialFilter = 'All',
  });
  final RentalCompanyRepository repository;
  final String initialFilter;

  @override
  State<RentalFleetScreen> createState() => _RentalFleetScreenState();
}

class _RentalFleetScreenState extends State<RentalFleetScreen> {
  late String _filter = widget.initialFilter;
  String _category = 'All types';
  String _query = '';
  final _search = TextEditingController();
  final _filters = const [
    'All',
    'Available',
    'Reserved',
    'Rented',
    'Maintenance',
    'Service due',
  ];

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _resetFilters() {
    _search.clear();
    setState(() {
      _filter = 'All';
      _category = 'All types';
      _query = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final type = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: widget.repository,
      builder: (context, _) {
        final allVehicles = widget.repository.vehicles;
        final ready = widget.repository.count(RentalVehicleStatus.available);
        final cars = allVehicles.where((vehicle) {
          final matchesStatus = switch (_filter) {
            'All' => true,
            'Service due' =>
              vehicle.status != RentalVehicleStatus.maintenance &&
                  vehicle.odometer - vehicle.lastServiceOdometer >= 7000,
            _ => vehicle.status.label == _filter,
          };
          final matchesCategory =
              _category == 'All types' || vehicle.category == _category;
          final query = _query.trim().toLowerCase();
          final matchesQuery =
              query.isEmpty ||
              '${vehicle.name} ${vehicle.make} ${vehicle.model} ${vehicle.registration} ${vehicle.category}'
                  .toLowerCase()
                  .contains(query);
          return matchesStatus && matchesCategory && matchesQuery;
        }).toList();
        final categories = <String>{
          'All types',
          ...allVehicles.map((vehicle) => vehicle.category),
        }.toList();
        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              sliver: SliverToBoxAdapter(
                child: Card(
                  color: colors.primaryContainer,
                  clipBehavior: Clip.antiAlias,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: colors.onPrimaryContainer.withValues(
                                  alpha: .1,
                                ),
                                borderRadius: BorderRadius.circular(15),
                              ),
                              child: Icon(
                                Icons.directions_car_filled_rounded,
                                color: colors.onPrimaryContainer,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Fleet control',
                                    style: type.titleLarge?.copyWith(
                                      color: colors.onPrimaryContainer,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    '${allVehicles.length} vehicles Â· $ready ready to rent',
                                    style: type.bodySmall?.copyWith(
                                      color: colors.onPrimaryContainer,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: allVehicles.isEmpty
                                ? 0
                                : ready / allVehicles.length,
                            minHeight: 7,
                            backgroundColor: colors.onPrimaryContainer
                                .withValues(alpha: .12),
                            color: colors.primary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: () => _push(
                            context,
                            RentalVehicleEditor(repository: widget.repository),
                          ),
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Add vehicle to fleet'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              sliver: SliverToBoxAdapter(
                child: TextField(
                  controller: _search,
                  onChanged: (value) => setState(() => _query = value),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search_rounded),
                    hintText: 'Search vehicle or registration',
                    filled: true,
                    fillColor: colors.surfaceContainerLow,
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            onPressed: () {
                              _search.clear();
                              setState(() => _query = '');
                            },
                            icon: const Icon(Icons.close_rounded),
                          ),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 46,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: _filters.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 7),
                  itemBuilder: (context, index) {
                    final filter = _filters[index];
                    return ChoiceChip(
                      avatar: filter == 'All'
                          ? const Icon(Icons.directions_car_outlined, size: 17)
                          : null,
                      label: Text(filter == 'All' ? 'All' : filter),
                      selected: _filter == filter,
                      onSelected: (_) => setState(() => _filter = filter),
                    );
                  },
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _category,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Vehicle category',
                          prefixIcon: Icon(Icons.category_outlined),
                          isDense: true,
                        ),
                        items: categories
                            .map(
                              (category) => DropdownMenuItem(
                                value: category,
                                child: Text(category),
                              ),
                            )
                            .toList(),
                        onChanged: (value) =>
                            setState(() => _category = value ?? 'All types'),
                      ),
                    ),
                    if (_filter != 'All' ||
                        _category != 'All types' ||
                        _query.isNotEmpty)
                      IconButton(
                        tooltip: 'Reset filters',
                        onPressed: _resetFilters,
                        icon: const Icon(Icons.filter_alt_off_outlined),
                      ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              sliver: SliverToBoxAdapter(
                child: Text(
                  '${cars.length} ${cars.length == 1 ? 'vehicle' : 'vehicles'} shown',
                  style: type.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            if (cars.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.search_off_rounded,
                          size: 44,
                          color: colors.outline,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'No vehicles match your filters',
                          style: type.titleMedium,
                        ),
                        TextButton.icon(
                          onPressed: _resetFilters,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Reset filters'),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                sliver: SliverLayoutBuilder(
                  builder: (context, constraints) {
                    final columns = constraints.crossAxisExtent >= 900
                        ? 3
                        : constraints.crossAxisExtent >= 520
                        ? 2
                        : 1;
                    final cellWidth =
                        (constraints.crossAxisExtent - 12 * (columns - 1)) /
                        columns;
                    return SliverGrid.builder(
                      itemCount: cars.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: cellWidth < 300
                            ? .76
                            : columns == 1
                            ? 1.15
                            : 1.02,
                      ),
                      itemBuilder: (context, index) =>
                          TweenAnimationBuilder<double>(
                            key: ValueKey(cars[index].id),
                            tween: Tween(begin: .96, end: 1),
                            duration: SafarMotion.transition,
                            curve: SafarMotion.enterCurve,
                            builder: (context, scale, child) =>
                                Transform.scale(scale: scale, child: child),
                            child: _VehicleTile(
                              vehicle: cars[index],
                              onTap: () => _push(
                                context,
                                RentalVehicleDetails(
                                  repository: widget.repository,
                                  vehicleId: cars[index].id,
                                ),
                              ),
                            ),
                          ),
                    );
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}

class _VehicleTile extends StatelessWidget {
  const _VehicleTile({required this.vehicle, required this.onTap});
  final RentalVehicle vehicle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final type = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      elevation: 2,
      shadowColor: colors.shadow.withValues(alpha: .12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: LayoutBuilder(
          builder: (context, box) {
            final compact = box.maxWidth < 300;
            final photoHeight = box.maxHeight * (compact ? .37 : .43);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: photoHeight,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Hero(
                        tag: 'rental-vehicle-${vehicle.id}',
                        child: SafarPhoto(vehicle.image),
                      ),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Color(0xA6002026)],
                          ),
                        ),
                      ),
                      PositionedDirectional(
                        top: 10,
                        start: 10,
                        child: _vehicleStatusBadge(context, vehicle),
                      ),
                      PositionedDirectional(
                        bottom: 10,
                        start: 12,
                        end: 12,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Text(
                                vehicle.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: type.titleLarge?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  height: 1.05,
                                  shadows: const [
                                    Shadow(
                                      color: Colors.black54,
                                      blurRadius: 8,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: colors.surface.withValues(alpha: .96),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                'Rs ${_cash(vehicle.dailyRate)} / day',
                                style: type.labelMedium?.copyWith(
                                  color: colors.primary,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.all(compact ? 9 : 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '${vehicle.year} ${vehicle.make} ${vehicle.model}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: type.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${vehicle.category} · ${vehicle.registration}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: type.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 9),
                        Row(
                          children: [
                            Expanded(
                              child: _vehicleMetric(
                                context,
                                Icons.event_seat_outlined,
                                '${vehicle.seats} seats',
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: _vehicleMetric(
                                context,
                                Icons.settings_outlined,
                                vehicle.transmission,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: _vehicleMetric(
                                context,
                                Icons.local_gas_station_outlined,
                                vehicle.fuel,
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        Row(
                          children: [
                            Icon(
                              vehicle.driverAvailable
                                  ? Icons.person_pin_circle_outlined
                                  : Icons.no_accounts_outlined,
                              size: 17,
                              color: colors.primary,
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                vehicle.driverAvailable
                                    ? 'Driver or self drive'
                                    : 'Self drive only',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: type.labelMedium?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ),
                            Text(
                              'View details',
                              style: type.labelLarge?.copyWith(
                                color: colors.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 3),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 18,
                              color: colors.primary,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _vehicleMetric(BuildContext context, IconData icon, String label) {
    final theme = Theme.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 34),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(SafarCorners.control),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 14, color: theme.colorScheme.primary),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Widget _vehicleStatusBadge(BuildContext context, RentalVehicle vehicle) {
  final colors = Theme.of(context).colorScheme;
  final color = vehicle.status.color(colors);
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: colors.surface.withValues(alpha: .96),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color.withValues(alpha: .35)),
    ),
    child: Text(
      vehicle.status.label,
      style: Theme.of(context).textTheme.labelSmall
          ?.copyWith(color: color, fontWeight: FontWeight.w800),
    ),
  );
}

class RentalVehicleEditor extends StatefulWidget {
  const RentalVehicleEditor({
    super.key,
    required this.repository,
    this.vehicleId,
  });
  final RentalCompanyRepository repository;
  final String? vehicleId;
  @override
  State<RentalVehicleEditor> createState() => _RentalVehicleEditorState();
}

class _RentalVehicleEditorState extends State<RentalVehicleEditor> {
  static const _photoPicker = SafarMethodChannel('safar/room_photos');
  final _form = GlobalKey<FormState>();
  late final RentalVehicle? _original = widget.vehicleId == null
      ? null
      : widget.repository.vehicle(widget.vehicleId!);
  late final _name = TextEditingController(text: _original?.name);
  late final _make = TextEditingController(text: _original?.make);
  late final _model = TextEditingController(text: _original?.model);
  late final _year = TextEditingController(text: _original?.year.toString());
  late final _registration = TextEditingController(
    text: _original?.registration,
  );
  late final _price = TextEditingController(
    text: _original?.dailyRate.toString(),
  );
  late final _deposit = TextEditingController(
    text: _original?.deposit.toString() ?? '25000',
  );
  late final _mileage = TextEditingController(
    text: _original?.mileage ?? '12 km/L',
  );
  late final _vehicleDescription = TextEditingController(
    text: _original?.description,
  );
  late String _category = _original?.category ?? 'SUV';
  late String _transmission = _original?.transmission ?? 'Automatic';
  late String _fuel = _original?.fuel ?? 'Petrol';
  late String? _image = _original?.image;
  late final List<String> _detailPhotos = [
    ...?_original?.photos.where((photo) => photo != _original.image).take(4),
  ];
  bool _pickingPhoto = false;
  bool _savingVehicle = false;
  late final String _vehicleId =
      _original?.id ?? widget.repository.newVehicleId();
  late RentalVehicleStatus _status =
      _original?.status ?? RentalVehicleStatus.available;
  late final Set<String> _features = {...?_original?.features};
  late int _seats = _original?.seats ?? 5;
  late bool _ac = _original?.ac ?? true;
  late bool _driver = _original?.driverAvailable ?? true;
  @override
  void dispose() {
    for (final x in [
      _name,
      _make,
      _model,
      _year,
      _registration,
      _price,
      _deposit,
      _mileage,
      _vehicleDescription,
    ]) {
      x.dispose();
    }
    super.dispose();
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Required' : null;

  Future<void> _pickVehiclePhoto({required bool cover}) async {
    if (_pickingPhoto ||
        _savingVehicle ||
        (!cover && _detailPhotos.length >= 4))
      return;
    setState(() => _pickingPhoto = true);
    try {
      final path = await _photoPicker.invokeMethod<String>('pickRoomPhoto');
      if (!mounted || path == null) return;
      setState(() {
        if (cover) {
          _image = path;
        } else if (_detailPhotos.length < 4) {
          _detailPhotos.add(path);
        }
      });
    } on PlatformException catch (error) {
      if (mounted)
        _snack(context, error.message ?? 'Unable to choose a photo.');
    } on MissingPluginException {
      if (mounted) _snack(context, 'Photo selection is available on Android.');
    } finally {
      if (mounted) setState(() => _pickingPhoto = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(_original == null ? 'Add vehicle' : 'Edit vehicle'),
    ),
    body: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Vehicle identity',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _name,
            validator: _required,
            decoration: const InputDecoration(
              labelText: 'Vehicle name',
              hintText: 'Toyota Land Cruiser',
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _make,
                  validator: _required,
                  decoration: const InputDecoration(labelText: 'Make'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  controller: _model,
                  validator: _required,
                  decoration: const InputDecoration(labelText: 'Model'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _year,
                  validator: _required,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Year'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  controller: _registration,
                  validator: _required,
                  decoration: const InputDecoration(labelText: 'Registration'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _select('Category', _category, [
            'Economy',
            'Family',
            'SUV',
            'Premium SUV',
            'Van',
          ], (v) => setState(() => _category = v)),
          const SizedBox(height: 22),
          Text('Specifications', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _select('Transmission', _transmission, [
                  'Automatic',
                  'Manual',
                ], (v) => setState(() => _transmission = v)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _select('Fuel type', _fuel, [
                  'Petrol',
                  'Diesel',
                  'Hybrid',
                  'Electric',
                ], (v) => setState(() => _fuel = v)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<int>(
            initialValue: _seats,
            decoration: const InputDecoration(labelText: 'Seating capacity'),
            items: [2, 4, 5, 7, 9, 12]
                .map((n) => DropdownMenuItem(value: n, child: Text('$n seats')))
                .toList(),
            isExpanded: true,
            onChanged: (v) => setState(() => _seats = v ?? 5),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<RentalVehicleStatus>(
            initialValue: _status,
            decoration: const InputDecoration(labelText: 'Availability status'),
            items: RentalVehicleStatus.values
                .map(
                  (status) => DropdownMenuItem(
                    value: status,
                    child: Text(status.label),
                  ),
                )
                .toList(),
            onChanged: (value) => setState(() => _status = value ?? _status),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Air conditioning'),
            value: _ac,
            onChanged: (v) => setState(() => _ac = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Driver available'),
            value: _driver,
            onChanged: (v) => setState(() => _driver = v),
          ),
          TextFormField(
            controller: _mileage,
            validator: _required,
            decoration: const InputDecoration(labelText: 'Mileage information'),
          ),
          const SizedBox(height: 12),
          Text(
            'Additional features',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          for (final feature in [
            'Bluetooth audio',
            'GPS navigation',
            'USB charging',
            'Child seat',
          ])
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(feature),
              value: _features.contains(feature),
              onChanged: (selected) => setState(() {
                if (selected == true) {
                  _features.add(feature);
                } else {
                  _features.remove(feature);
                }
              }),
            ),
          const SizedBox(height: 22),
          Text('Rental pricing', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _price,
                  validator: _required,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Daily rate (Rs)',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  controller: _deposit,
                  validator: _required,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Security deposit (Rs)',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          TextFormField(
            controller: _vehicleDescription,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'About Vehicle',
              hintText: 'Describe this vehicle and its condition',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 16),
          Text('Vehicle photos', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            'Add one advertisement cover and up to four detail photos.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          Card.outlined(
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_image case final cover?)
                  SizedBox(height: 170, child: SafarPhoto(cover))
                else
                  Container(
                    height: 138,
                    color: Theme.of(context).colorScheme.surfaceContainerLow,
                    child: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.directions_car_outlined, size: 38),
                        SizedBox(height: 6),
                        Text('Advertisement cover photo'),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: OutlinedButton.icon(
                    onPressed: _pickingPhoto
                        ? null
                        : () => _pickVehiclePhoto(cover: true),
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    label: Text(
                      _pickingPhoto
                          ? 'Opening photosâ€¦'
                          : _image == null
                          ? 'Upload advertisement photo'
                          : 'Change advertisement photo',
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Detail photos (${_detailPhotos.length}/4)',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (_detailPhotos.length < 4)
                TextButton.icon(
                  onPressed: _pickingPhoto
                      ? null
                      : () => _pickVehiclePhoto(cover: false),
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: const Text('Add photo'),
                ),
            ],
          ),
          if (_detailPhotos.isEmpty)
            Card.outlined(
              child: InkWell(
                onTap: _pickingPhoto
                    ? null
                    : () => _pickVehiclePhoto(cover: false),
                child: const Padding(
                  padding: EdgeInsets.all(20),
                  child: Row(
                    children: [
                      Icon(Icons.add_a_photo_outlined),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Add photos customers can view while booking',
                        ),
                      ),
                      Icon(Icons.chevron_right),
                    ],
                  ),
                ),
              ),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _detailPhotos.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 9,
                mainAxisSpacing: 9,
                childAspectRatio: 1.35,
              ),
              itemBuilder: (context, index) => ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    SafarPhoto(_detailPhotos[index]),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: IconButton.filledTonal(
                        tooltip: 'Remove photo',
                        onPressed: () =>
                            setState(() => _detailPhotos.removeAt(index)),
                        icon: const Icon(Icons.close_rounded, size: 18),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _pickingPhoto || _savingVehicle ? null : _save,
            icon: const Icon(Icons.check),
            label: Text(
              _savingVehicle
                  ? 'Saving vehicle…'
                  : _original == null
                  ? 'Save vehicle'
                  : 'Save changes',
            ),
          ),
        ],
      ),
    ),
  );
  Widget _select(
    String label,
    String value,
    List<String> values,
    ValueChanged<String> onChanged,
  ) => DropdownButtonFormField<String>(
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: values
        .map((x) => DropdownMenuItem(value: x, child: Text(x)))
        .toList(),
    onChanged: (v) => v == null ? null : onChanged(v),
  );
  Future<void> _save() async {
    if (_pickingPhoto || _savingVehicle || !_form.currentState!.validate()) {
      return;
    }
    if (_image == null || _detailPhotos.isEmpty) {
      _snack(
        context,
        'Add one advertisement photo and at least one detail photo.',
      );
      return;
    }
    final n = int.tryParse(_price.text) ?? 0;
    final original = _original;
    final v = RentalVehicle(
      id: _vehicleId,
      name: _name.text.trim(),
      description: _vehicleDescription.text.trim(),
      make: _make.text.trim(),
      model: _model.text.trim(),
      year: int.tryParse(_year.text) ?? DateTime.now().year,
      registration: _registration.text.trim().toUpperCase(),
      category: _category,
      image: _image!,
      dailyRate: n,
      deposit: int.tryParse(_deposit.text) ?? 0,
      seats: _seats,
      transmission: _transmission,
      fuel: _fuel,
      status: _status,
      ac: _ac,
      driverAvailable: _driver,
      mileage: _mileage.text.trim(),
      features: _features.toList(),
      photos: List.unmodifiable(_detailPhotos),
      odometer: original?.odometer ?? 0,
      lastServiceOdometer: original?.lastServiceOdometer ?? 0,
    );
    setState(() => _savingVehicle = true);
    try {
      await widget.repository.saveVehicle(v);
    } catch (error) {
      if (mounted) {
        _snack(context, widget.repository.vehicleSaveErrorMessage(error));
      }
      return;
    } finally {
      if (mounted) setState(() => _savingVehicle = false);
    }
    if (!mounted) return;
    Navigator.pop(context);
  }
}

class _RentalPhoto extends StatelessWidget {
  const _RentalPhoto({
    required this.photos,
    required this.index,
    required this.vehicleName,
    this.banner = false,
    this.badge,
  });

  final List<String> photos;
  final int index;
  final String vehicleName;
  final bool banner;
  final Widget? badge;

  void _preview(BuildContext context) => Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (context) => _VehiclePhotoGallery(
        photos: photos,
        initialIndex: index,
        vehicleName: vehicleName,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Material(
    borderRadius: BorderRadius.circular(
      banner ? SafarCorners.feature : SafarCorners.control,
    ),
    clipBehavior: Clip.antiAlias,
    child: Stack(
      children: [
        AspectRatio(
          aspectRatio: banner ? 1.65 : 1.35,
          child: SafarPhoto(photos[index], fit: BoxFit.cover),
        ),
        if (badge case final badge?)
          PositionedDirectional(top: 12, start: 12, child: badge),
        Positioned.fill(
          child: Material(
            type: MaterialType.transparency,
            child: Semantics(
              label: 'Open photo ${index + 1} of ${photos.length}',
              button: true,
              child: InkWell(onTap: () => _preview(context)),
            ),
          ),
        ),
      ],
    ),
  );
}

class _VehiclePhotoGallery extends StatefulWidget {
  const _VehiclePhotoGallery({
    required this.photos,
    required this.initialIndex,
    required this.vehicleName,
  });

  final List<String> photos;
  final int initialIndex;
  final String vehicleName;

  @override
  State<_VehiclePhotoGallery> createState() => _VehiclePhotoGalleryState();
}

class _VehiclePhotoGalleryState extends State<_VehiclePhotoGallery> {
  late int _selected = widget.initialIndex;
  late final PageController _pages = PageController(initialPage: _selected);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(index);
    } else {
      _pages.animateToPage(
        index,
        duration: SafarMotion.transition,
        curve: SafarMotion.enterCurve,
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      title: Text(
        widget.vehicleName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      actions: [
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 16),
          child: Text(
            '${_selected + 1} / ${widget.photos.length}',
            style: const TextStyle(color: Colors.white),
          ),
        ),
      ],
    ),
    body: SafeArea(
      top: false,
      child: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _pages,
              itemCount: widget.photos.length,
              onPageChanged: (index) => setState(() => _selected = index),
              itemBuilder: (context, index) => SizedBox.expand(
                child: SafarPhoto(
                  widget.photos[index],
                  fit: BoxFit.contain,
                  semanticLabel:
                      'Vehicle photo ${index + 1} of ${widget.photos.length}',
                ),
              ),
            ),
          ),
          if (widget.photos.length > 1)
            SizedBox(
              height: 74,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                itemCount: widget.photos.length,
                separatorBuilder: (context, index) => const SizedBox(width: 8),
                itemBuilder: (context, index) => Semantics(
                  selected: index == _selected,
                  button: true,
                  label: 'Show photo ${index + 1}',
                  child: InkWell(
                    onTap: () => _goTo(index),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: 70,
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: index == _selected
                              ? Colors.white
                              : Colors.white24,
                          width: 2,
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: SafarPhoto(widget.photos[index]),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _RentalDetailSection extends StatelessWidget {
  const _RentalDetailSection({
    required this.title,
    required this.icon,
    required this.children,
    this.subtitle,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card.outlined(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: colors.primaryContainer,
                  foregroundColor: colors.onPrimaryContainer,
                  child: Icon(icon, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(title, style: theme.textTheme.titleLarge)),
              ],
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(
                subtitle!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
            ...children,
          ],
        ),
      ),
    );
  }
}

class _RentalFact extends StatelessWidget {
  const _RentalFact(this.icon, this.label, this.value);

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 96),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(SafarCorners.control),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.primary),
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          Text(
            value,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _VehicleBookingEmptyState extends StatelessWidget {
  const _VehicleBookingEmptyState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(SafarCorners.control),
      ),
      child: Row(
        children: [
          Icon(Icons.event_busy_outlined, color: colors.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(child: Text(message)),
        ],
      ),
    );
  }
}

class _VehicleBookingCard extends StatelessWidget {
  const _VehicleBookingCard({required this.repository, required this.booking});

  final RentalCompanyRepository repository;
  final RentalBooking booking;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final localizations = MaterialLocalizations.of(context);
    String dateAndTime(DateTime date) =>
        '${localizations.formatMediumDate(date)} · ${TimeOfDay.fromDateTime(date).format(context)}';

    return Card.outlined(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _push(
          context,
          RentalBookingDetails(repository: repository, bookingId: booking.id),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 19,
                    backgroundColor: colors.primaryContainer,
                    foregroundColor: colors.onPrimaryContainer,
                    child: const Icon(Icons.person_outline, size: 20),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          booking.customer,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${booking.id} · ${booking.withDriver ? 'With driver' : 'Self drive'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  _pill(
                    context,
                    booking.status == RentalBookingStatus.active
                        ? 'Active'
                        : booking.status.label,
                    booking.status == RentalBookingStatus.active
                        ? const Color(0xFF4C5E85)
                        : colors.primary,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _bookingDateColumn(
                      context,
                      icon: Icons.login_rounded,
                      label: 'Pickup',
                      date: dateAndTime(booking.start),
                      location: booking.pickup,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _bookingDateColumn(
                      context,
                      icon: Icons.logout_rounded,
                      label: 'Return',
                      date: dateAndTime(booking.end),
                      location: booking.dropoff,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bookingDateColumn(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String date,
    required String location,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(SafarCorners.control),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: colors.primary),
              const SizedBox(width: 3),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            date,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            location,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class RentalVehicleDetails extends StatelessWidget {
  const RentalVehicleDetails({
    super.key,
    required this.repository,
    required this.vehicleId,
  });
  final RentalCompanyRepository repository;
  final String vehicleId;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: repository,
    builder: (context, _) {
      final v = repository.vehicle(vehicleId);
      final t = Theme.of(context).textTheme;
      final c = Theme.of(context).colorScheme;
      final today = DateUtils.dateOnly(DateTime.now());
      final currentBookings =
          repository.bookings
              .where(
                (booking) =>
                    booking.vehicleId == v.id &&
                    booking.status == RentalBookingStatus.active,
              )
              .toList()
            ..sort((a, b) => a.start.compareTo(b.start));
      final upcomingBookings =
          repository.bookings
              .where(
                (booking) =>
                    booking.vehicleId == v.id &&
                    booking.status == RentalBookingStatus.confirmed &&
                    !DateUtils.dateOnly(booking.start).isBefore(today),
              )
              .toList()
            ..sort((a, b) => a.start.compareTo(b.start));
      final detailPhotos = <String>{
        for (final photo in v.photos)
          if (photo != v.image) photo,
      }.take(4).toList();
      final gallery = [v.image, ...detailPhotos];
      final children = <Widget>[
        _RentalPhoto(
          photos: gallery,
          index: 0,
          banner: true,
          vehicleName: v.name,
          badge: _vehicleStatusBadge(context, v),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 4, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              Text(
                v.name,
                style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
              Text.rich(
                TextSpan(
                  text: 'Rs. ' + _cash(v.dailyRate),
                  children: [
                    TextSpan(
                      text: '  / day',
                      style: t.bodyMedium?.copyWith(color: c.onSurfaceVariant),
                    ),
                  ],
                ),
                style: t.titleLarge?.copyWith(
                  color: c.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        _RentalDetailSection(
          title: 'Vehicle details',
          icon: Icons.directions_car_outlined,
          children: [
            Text(
              'Rs ${_cash(v.deposit)} refundable deposit',
              style: t.bodySmall?.copyWith(color: c.onSurfaceVariant),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: _RentalFact(
                    Icons.badge_outlined,
                    'Registration',
                    v.registration,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _RentalFact(
                    Icons.category_outlined,
                    'Vehicle type',
                    v.category,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _RentalFact(Icons.event_outlined, 'Year', '${v.year}'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _RentalFact(
                    Icons.event_seat_outlined,
                    'Seats',
                    '${v.seats} passengers',
                  ),
                ),
              ],
            ),
          ],
        ),
        _RentalDetailSection(
          title: 'About Vehicle',
          icon: Icons.info_outline_rounded,
          children: [
            Text(
              v.description.trim().isEmpty
                  ? 'No vehicle description has been added yet.'
                  : v.description,
              style: t.bodyMedium?.copyWith(height: 1.6),
            ),
          ],
        ),
        _RentalDetailSection(
          title: 'Amenities & Specifications',
          icon: Icons.tune_rounded,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final (icon, label) in <(IconData, String)>[
                  (Icons.settings_outlined, v.transmission),
                  (Icons.local_gas_station_outlined, v.fuel),
                  (Icons.ac_unit_outlined, v.ac ? 'Air conditioning' : 'No AC'),
                  (Icons.speed_outlined, v.mileage),
                  (
                    Icons.person_pin_circle_outlined,
                    v.driverAvailable ? 'Driver available' : 'Self drive only',
                  ),
                ])
                  Chip(
                    avatar: Icon(icon, size: 17, color: c.primary),
                    label: Text(label, style: t.bodyMedium),
                  ),
              ],
            ),
            if (v.features.isNotEmpty) ...[
              Text(
                'Included Features',
                style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final feature in v.features)
                    Chip(label: Text(feature, style: t.bodyMedium)),
                ],
              ),
            ],
          ],
        ),
        _RentalDetailSection(
          title: 'Images',
          icon: Icons.photo_library_outlined,
          children: [
            if (detailPhotos.isEmpty)
              Text(
                'No additional vehicle pictures have been added yet.',
                style: t.bodyMedium?.copyWith(color: c.onSurfaceVariant),
              )
            else
              for (var index = 0; index < detailPhotos.length; index += 2)
                Padding(
                  padding: EdgeInsets.only(top: index == 0 ? 0 : 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: _RentalPhoto(
                          photos: gallery,
                          index: index + 1,
                          vehicleName: v.name,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: index + 1 < detailPhotos.length
                            ? _RentalPhoto(
                                photos: gallery,
                                index: index + 2,
                                vehicleName: v.name,
                              )
                            : const SizedBox(height: 112),
                      ),
                    ],
                  ),
                ),
          ],
        ),
        _RentalDetailSection(
          title: 'Maintenance history',
          icon: Icons.build_outlined,
          children: [
            if (repository.maintenance
                .where((m) => m.vehicleId == v.id)
                .isEmpty)
              const Text('No maintenance records for this vehicle.'),
            for (final m in repository.maintenance.where(
              (m) => m.vehicleId == v.id,
            ))
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.build_outlined),
                title: Text(m.title),
                subtitle: Text(
                  '${m.status} · ${_shortDate(m.date)} · Rs ${_cash(m.estimatedCost)}',
                ),
              ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                onPressed: () => _push(
                  context,
                  RentalMaintenanceForm(
                    repository: repository,
                    vehicleId: v.id,
                  ),
                ),
                icon: const Icon(Icons.add_road_outlined),
                label: const Text('Schedule maintenance'),
              ),
            ),
          ],
        ),
        _RentalDetailSection(
          title: 'Current Booking',
          icon: Icons.directions_car_filled_outlined,
          children: [
            if (currentBookings.isEmpty)
              const _VehicleBookingEmptyState(
                message: 'No customer is currently using this vehicle.',
              )
            else
              for (final booking in currentBookings)
                _VehicleBookingCard(repository: repository, booking: booking),
          ],
        ),
        _RentalDetailSection(
          title: 'Upcoming Bookings',
          icon: Icons.event_available_outlined,
          children: [
            if (upcomingBookings.isEmpty)
              const _VehicleBookingEmptyState(
                message: 'There are no upcoming confirmed bookings.',
              )
            else
              for (final booking in upcomingBookings)
                _VehicleBookingCard(repository: repository, booking: booking),
          ],
        ),
        const SizedBox(height: 8),
      ];
      return Scaffold(
        appBar: AppBar(
          title: Text(v.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 26),
          children: children,
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Material(
            color: c.surfaceContainerLow,
            elevation: 4,
            borderRadius: BorderRadius.circular(SafarCorners.feature),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: OverflowBar(
                alignment: MainAxisAlignment.spaceEvenly,
                overflowAlignment: OverflowBarAlignment.center,
                spacing: 8,
                overflowSpacing: 4,
                children: [
                  FilledButton.icon(
                    onPressed: () => _push(
                      context,
                      RentalVehicleEditor(
                        repository: repository,
                        vehicleId: v.id,
                      ),
                    ),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Edit Vehicle'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _changeStatus(context, v),
                    icon: const Icon(Icons.sync_rounded, size: 18),
                    label: const Text('Change Status'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
  Future<void> _changeStatus(BuildContext context, RentalVehicle v) async {
    final s = await showModalBottomSheet<RentalVehicleStatus>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final x in RentalVehicleStatus.values)
              ListTile(
                title: Text(x.label),
                onTap: () => Navigator.pop(context, x),
              ),
          ],
        ),
      ),
    );
    if (s != null) {
      repository.setVehicleStatus(v.id, s);
      if (!await repository.flushPersistence() && context.mounted) {
        _snack(
          context,
          'Vehicle status could not be saved. Check your connection and try again.',
        );
      }
    }
  }
}

class RentalBookingsScreen extends StatefulWidget {
  const RentalBookingsScreen({
    super.key,
    required this.repository,
    this.initialFilter,
    this.overdueOnly = false,
  });
  final RentalCompanyRepository repository;
  final RentalBookingStatus? initialFilter;
  final bool overdueOnly;
  @override
  State<RentalBookingsScreen> createState() => _RentalBookingsScreenState();
}

class _RentalBookingsScreenState extends State<RentalBookingsScreen> {
  late RentalBookingStatus? _filter = widget.initialFilter;
  late bool _showOverdue = widget.overdueOnly;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.repository,
    builder: (context, _) {
      final all =
          widget.repository.bookings
              .where(
                (b) => _showOverdue
                    ? (b.status == RentalBookingStatus.active &&
                          b.end.isBefore(DateTime.now()))
                    : (_filter == null || b.status == _filter),
              )
              .toList()
            ..sort((a, b) => b.start.compareTo(a.start));
      return CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Bookings',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${widget.repository.pending.length} requests need your attention',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.tonalIcon(
                    onPressed: () => _push(
                      context,
                      RentalWalkInRegistration(repository: widget.repository),
                    ),
                    icon: const Icon(Icons.person_add_alt_1_outlined),
                    label: const Text('Register walk-in rental'),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  FilterChip(
                    label: const Text('All'),
                    selected: _filter == null && !_showOverdue,
                    onSelected: (_) => setState(() {
                      _filter = null;
                      _showOverdue = false;
                    }),
                  ),
                  const SizedBox(width: 7),
                  FilterChip(
                    label: const Text('Overdue'),
                    selected: _showOverdue,
                    onSelected: (_) => setState(() {
                      _filter = null;
                      _showOverdue = true;
                    }),
                  ),
                  const SizedBox(width: 7),
                  for (final status in RentalBookingStatus.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 7),
                      child: FilterChip(
                        label: Text(status.label),
                        selected: _filter == status,
                        onSelected: (_) => setState(() {
                          _filter = status;
                          _showOverdue = false;
                        }),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (all.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: Text('No bookings in this category.')),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverList.separated(
                itemCount: all.length,
                separatorBuilder: (_, __) => const SizedBox(height: 9),
                itemBuilder: (context, i) => _BookingTile(
                  repository: widget.repository,
                  booking: all[i],
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _BookingTile extends StatelessWidget {
  const _BookingTile({required this.repository, required this.booking});
  final RentalCompanyRepository repository;
  final RentalBooking booking;
  @override
  Widget build(BuildContext context) {
    final v = repository.vehicle(booking.vehicleId);
    final c = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final color = switch (booking.status) {
      RentalBookingStatus.pending => const Color(0xFFB86A12),
      RentalBookingStatus.confirmed => c.primary,
      RentalBookingStatus.active => const Color(0xFF4C5E85),
      RentalBookingStatus.completed => const Color(0xFF1E7A52),
      _ => c.onSurfaceVariant,
    };
    return Card.outlined(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: () => _push(
          context,
          RentalBookingDetails(repository: repository, bookingId: booking.id),
        ),
        borderRadius: BorderRadius.circular(SafarCorners.card),
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      booking.id,
                      style: t.labelLarge?.copyWith(color: c.primary),
                    ),
                  ),
                  Flexible(child: _pill(context, booking.status.label, color)),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  CircleAvatar(
                    radius: 23,
                    child: ClipOval(
                      child: SafarPhoto(v.image, width: 46, height: 46),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(booking.customer, style: t.titleMedium),
                        Text(
                          '${v.name} Â· ${booking.withDriver ? 'With driver' : 'Self drive'} Â· ${booking.source == RentalBookingSource.walkIn ? 'Walk-in' : 'Online'}',
                          style: t.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 70,
                    child: Text(
                      'Rs ${_cash(v.dailyRate * booking.days + booking.extraCharges)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: t.titleSmall,
                    ),
                  ),
                ],
              ),
              const Divider(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _bookingRouteLine(
                      context,
                      Icons.login,
                      'Pickup',
                      booking.start,
                      booking.pickup,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _bookingRouteLine(
                      context,
                      Icons.logout,
                      'Return',
                      booking.end,
                      booking.dropoff,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    Icons.payments_outlined,
                    size: 16,
                    color: c.onSurfaceVariant,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      '${booking.paymentStatus} Â· ${booking.days} days',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.bodySmall?.copyWith(color: c.onSurfaceVariant),
                    ),
                  ),
                  const Spacer(),
                  const Icon(Icons.chevron_right, size: 18),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _bookingRouteLine(
  BuildContext context,
  IconData icon,
  String title,
  DateTime date,
  String location,
) {
  final theme = Theme.of(context);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Icon(icon, size: 15, color: theme.colorScheme.primary),
          const SizedBox(width: 4),
          Text(title, style: theme.textTheme.labelSmall),
        ],
      ),
      const SizedBox(height: 2),
      Text(
        _shortDateTime(date),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodySmall,
      ),
      Text(
        location,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    ],
  );
}

class RentalBookingDetails extends StatelessWidget {
  const RentalBookingDetails({
    super.key,
    required this.repository,
    required this.bookingId,
  });
  final RentalCompanyRepository repository;
  final String bookingId;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: repository,
    builder: (context, _) {
      final b = repository.booking(bookingId);
      if (b == null)
        return const Scaffold(body: Center(child: Text('Booking unavailable')));
      final v = repository.vehicle(b.vehicleId);
      final t = Theme.of(context).textTheme;
      final c = Theme.of(context).colorScheme;
      final total = v.dailyRate * b.days + b.extraCharges;
      return Scaffold(
        appBar: AppBar(title: Text(b.id)),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card.outlined(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  SizedBox(
                    height: 190,
                    width: double.infinity,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        SafarPhoto(v.image),
                        Align(
                          alignment: Alignment.bottomLeft,
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Colors.transparent, Color(0xC00B3F46)],
                              ),
                            ),
                            child: Text(
                              v.name,
                              style: t.titleLarge?.copyWith(
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Expanded(child: Text(b.customer, style: t.titleLarge)),
                        _pill(context, b.status.label, c.primary),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            _sectionTitle(context, 'Rental schedule'),
            Card.outlined(
              child: Column(
                children: [
                  _detailRow(
                    context,
                    Icons.login,
                    'Pickup',
                    '${_shortDateTime(b.start)} Â· ${b.pickup}',
                  ),
                  _detailRow(
                    context,
                    Icons.logout,
                    'Return',
                    '${_shortDateTime(b.end)} Â· ${b.dropoff}',
                  ),
                  _detailRow(
                    context,
                    Icons.schedule,
                    'Duration',
                    '${b.days} days',
                  ),
                  _detailRow(
                    context,
                    Icons.directions_car_outlined,
                    'Driving option',
                    b.withDriver ? 'With driver' : 'Self drive',
                  ),
                  _detailRow(
                    context,
                    Icons.storefront_outlined,
                    'Booking channel',
                    b.source == RentalBookingSource.walkIn
                        ? 'Walk-in registration'
                        : 'Online booking',
                  ),
                ],
              ),
            ),
            _sectionTitle(context, 'Customer contact'),
            Card.outlined(
              child: Column(
                children: [
                  _detailRow(context, Icons.phone_outlined, 'Phone', b.phone),
                  _detailRow(context, Icons.email_outlined, 'Email', b.email),
                ],
              ),
            ),
            _sectionTitle(context, 'Payment summary'),
            Card.outlined(
              child: Column(
                children: [
                  _detailRow(
                    context,
                    Icons.payments_outlined,
                    'Rate Â· ${b.days} days',
                    'Rs ${_cash(v.dailyRate * b.days)}',
                  ),
                  _detailRow(
                    context,
                    Icons.account_balance_wallet_outlined,
                    'Payment',
                    '${b.paymentStatus} Â· ${b.paymentMethod}',
                  ),
                  if (b.paymentReference.isNotEmpty)
                    _detailRow(
                      context,
                      Icons.tag_outlined,
                      'Transfer reference',
                      b.paymentReference,
                    ),
                  if (b.extraCharges > 0)
                    _detailRow(
                      context,
                      Icons.add_card,
                      'Extra charges',
                      'Rs ${_cash(b.extraCharges)}',
                    ),
                  const Divider(height: 2),
                  _detailRow(
                    context,
                    Icons.receipt_long_outlined,
                    'Total',
                    'Rs ${_cash(total)}',
                    strong: true,
                  ),
                ],
              ),
            ),
            _sectionTitle(context, 'Rental timeline'),
            _timeline(context, b),
            if (repository.handovers[b.id] != null)
              _inspectionSummary(context, b),
            const SizedBox(height: 18),
            _actions(context, b),
          ],
        ),
      );
    },
  );
  Widget _actions(BuildContext context, RentalBooking b) {
    switch (b.status) {
      case RentalBookingStatus.pending:
        return Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => _confirm(
                  context,
                  'Reject request?',
                  'The customer request will be marked rejected.',
                  () async {
                    repository.reject(b.id);
                    if (!await repository.flushPersistence() &&
                        context.mounted) {
                      _snack(
                        context,
                        'Booking update could not be saved. Check your connection and try again.',
                      );
                    }
                  },
                ),
                child: const Text('Reject'),
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: FilledButton(
                onPressed: () async {
                  try {
                    final ok = await repository.acceptPersisted(b.id);
                    if (!ok && context.mounted) {
                      _snack(context, 'This vehicle is no longer available.');
                    }
                  } catch (_) {
                    if (context.mounted) {
                      _snack(
                        context,
                        'Approval could not be saved. Please retry.',
                      );
                    }
                  }
                },
                child: const Text('Accept booking'),
              ),
            ),
          ],
        );
      case RentalBookingStatus.awaitingPayment:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Request approved. Awaiting payment confirmation.'),
            FilledButton.icon(
              onPressed: () => _confirm(context, 'Confirm payment received?', 'Confirm only after checking that the customer payment reached the company account.', () async {
                try {
                  final saved = await repository.verifyPayment(b.id);
                  if (!saved && context.mounted) {
                    _snack(context, 'Payment confirmation could not be saved.');
                  }
                } catch (_) {
                  if (context.mounted)
                    _snack(
                      context,
                      'Payment confirmation failed. Please retry.',
                    );
                }
              }),
              icon: const Icon(Icons.verified_outlined),
              label: const Text('Confirm Payment Received'),
            ),
            TextButton(
              onPressed: () => _confirm(
                context,
                'Cancel this booking?',
                'This releases the reserved vehicle.',
                () async {
                  repository.cancel(b.id);
                  await repository.flushPersistence();
                },
              ),
              child: const Text('Cancel Booking'),
            ),
          ],
        );
      case RentalBookingStatus.confirmed:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton.icon(
              onPressed: () => _push(
                context,
                RentalInspectionWizard(
                  repository: repository,
                  bookingId: b.id,
                  isReturn: false,
                ),
              ),
              icon: const Icon(Icons.key_outlined),
              label: const Text('Confirm pickup & inspect'),
            ),
            TextButton.icon(
              onPressed: () => _confirm(context, 'Cancel this booking?', 'This will release the vehicle dates and mark the reservation cancelled.', () async {
                repository.cancel(b.id);
                if (!await repository.flushPersistence() && context.mounted) {
                  _snack(
                    context,
                    'Booking update could not be saved. Check your connection and try again.',
                  );
                }
              }),
              icon: const Icon(Icons.event_busy_outlined),
              label: const Text('Cancel booking'),
            ),
          ],
        );
      case RentalBookingStatus.active:
        return FilledButton.icon(
          onPressed: () => _push(
            context,
            RentalInspectionWizard(
              repository: repository,
              bookingId: b.id,
              isReturn: true,
            ),
          ),
          icon: const Icon(Icons.assignment_turned_in_outlined),
          label: const Text('Inspect return'),
        );
      default:
        return OutlinedButton.icon(
          onPressed: null,
          icon: const Icon(Icons.receipt_long_outlined),
          label: const Text('Rental completed'),
        );
    }
  }

  Widget _inspectionSummary(BuildContext context, RentalBooking booking) {
    final handover = repository.handovers[booking.id]!;
    final returned = repository.returns[booking.id];
    final hasDifference =
        returned != null &&
        (returned.damage != handover.damage ||
            returned.exterior != handover.exterior ||
            returned.interior != handover.interior ||
            returned.fuelPercent < handover.fuelPercent ||
            handover.accessories.any(
              (item) => !returned.accessories.contains(item),
            ));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(context, 'Vehicle inspection comparison'),
        Card.outlined(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Handover',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  '${handover.odometer} km Â· fuel ${handover.fuelPercent}% Â· ${handover.exterior} exterior Â· ${handover.interior} interior',
                ),
                Text('Damage: ${handover.damage}'),
                Text('Accessories: ${handover.accessories.join(', ')}'),
                if (returned != null) ...[
                  const Divider(height: 22),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Return',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      _pill(
                        context,
                        hasDifference ? 'Changes found' : 'No changes',
                        hasDifference
                            ? Theme.of(context).colorScheme.error
                            : const Color(0xFF1E7A52),
                      ),
                    ],
                  ),
                  Text(
                    '${returned.odometer} km Â· fuel ${returned.fuelPercent}% Â· ${returned.exterior} exterior Â· ${returned.interior} interior',
                  ),
                  Text('Damage: ${returned.damage}'),
                  Text('Accessories: ${returned.accessories.join(', ')}'),
                  if (booking.extraCharges > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Additional charges: Rs ${_cash(booking.extraCharges)}',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: Theme.of(context).colorScheme.error,
                            ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _timeline(BuildContext context, RentalBooking b) {
    final steps = [
      ('Request received', true),
      (
        'Booking confirmed',
        b.status != RentalBookingStatus.pending &&
            b.status != RentalBookingStatus.rejected,
      ),
      (
        'Vehicle handover',
        b.status == RentalBookingStatus.active ||
            b.status == RentalBookingStatus.completed,
      ),
      ('Vehicle returned', b.status == RentalBookingStatus.completed),
    ];
    return Card.outlined(
      child: Column(
        children: [
          for (var i = 0; i < steps.length; i++)
            ListTile(
              dense: true,
              leading: Icon(
                steps[i].$2 ? Icons.check_circle : Icons.radio_button_unchecked,
                color: steps[i].$2
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.outline,
              ),
              title: Text(steps[i].$1),
              subtitle: i == 0 ? Text(_shortDate(b.start)) : null,
            ),
        ],
      ),
    );
  }
}

class RentalInspectionWizard extends StatefulWidget {
  const RentalInspectionWizard({
    super.key,
    required this.repository,
    required this.bookingId,
    required this.isReturn,
  });
  final RentalCompanyRepository repository;
  final String bookingId;
  final bool isReturn;
  @override
  State<RentalInspectionWizard> createState() => _RentalInspectionWizardState();
}

class _RentalInspectionWizardState extends State<RentalInspectionWizard> {
  int _step = 0;
  final _odo = TextEditingController();
  final _notes = TextEditingController();
  final _damage = TextEditingController();
  int _fuel = 75;
  String _exterior = 'Good';
  String _interior = 'Good';
  late final Set<String> _checks = {
    ...?widget.repository.handovers[widget.bookingId]?.accessories,
    if (!widget.isReturn) 'Spare tyre',
    if (!widget.isReturn) 'Toolkit',
    if (!widget.isReturn) 'Jack',
  };
  @override
  void dispose() {
    _odo.dispose();
    _notes.dispose();
    _damage.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.repository.booking(widget.bookingId)!;
    final v = widget.repository.vehicle(b.vehicleId);
    final title = widget.isReturn ? 'Return inspection' : 'Vehicle handover';
    final pages = [
      _stepPanel(
        context,
        'Odometer & fuel',
        'Record the vehicle readings at ${widget.isReturn ? 'return' : 'handover'}.',
        [
          TextFormField(
            controller: _odo,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Odometer reading',
              suffixText: 'km',
              hintText: '${v.odometer}',
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Fuel level Â· $_fuel%',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Slider(
            value: (_fuel / 100).clamp(0.0, 1.0),
            divisions: 10,
            label: '$_fuel%',
            onChanged: (x) => setState(() => _fuel = (x * 100).round()),
          ),
        ],
      ),
      _stepPanel(
        context,
        'Vehicle condition',
        'Compare the vehicle against its ${widget.isReturn ? 'handover' : 'current'} condition.',
        [
          DropdownButtonFormField<String>(
            initialValue: _exterior,
            decoration: const InputDecoration(labelText: 'Exterior condition'),
            items: [
              'Excellent',
              'Good',
              'Fair',
              'Needs attention',
            ].map((x) => DropdownMenuItem(value: x, child: Text(x))).toList(),
            onChanged: (x) => setState(() => _exterior = x ?? 'Good'),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _interior,
            decoration: const InputDecoration(labelText: 'Interior condition'),
            items: [
              'Excellent',
              'Good',
              'Fair',
              'Needs attention',
            ].map((x) => DropdownMenuItem(value: x, child: Text(x))).toList(),
            onChanged: (x) => setState(() => _interior = x ?? 'Good'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _damage,
            decoration: const InputDecoration(
              labelText: 'Scratches / damage',
              hintText: 'None',
            ),
          ),
        ],
      ),
      _stepPanel(
        context,
        'Accessories & notes',
        'Record what is provided and anything to follow up.',
        [
          for (final item in [
            'Spare tyre',
            'Toolkit',
            'Jack',
            'First aid kit',
            'Documents',
          ])
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(item),
              value: _checks.contains(item),
              onChanged: (x) => setState(
                () => x == true ? _checks.add(item) : _checks.remove(item),
              ),
            ),
          TextField(
            controller: _notes,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Inspection notes'),
          ),
        ],
      ),
    ];
    final handover = widget.repository.handovers[b.id];
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card.outlined(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  CircleAvatar(
                    child: ClipOval(
                      child: SafarPhoto(v.image, width: 46, height: 46),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          b.id,
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        Text(
                          '${b.customer} Â· ${v.name}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (widget.isReturn && handover != null)
            Card.outlined(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Handover condition',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${handover.odometer} km Â· fuel ${handover.fuelPercent}% Â· ${handover.exterior} exterior Â· ${handover.interior} interior',
                    ),
                    Text('Recorded damage: ${handover.damage}'),
                    Text('Accessories: ${handover.accessories.join(', ')}'),
                  ],
                ),
              ),
            ),
          if (widget.isReturn && handover != null) const SizedBox(height: 10),
          LinearProgressIndicator(
            value: (_step + 1) / pages.length,
            minHeight: 6,
            borderRadius: BorderRadius.circular(5),
          ),
          const SizedBox(height: 8),
          Text(
            'Step ${_step + 1} of ${pages.length}',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 8),
          pages[_step],
          const SizedBox(height: 18),
          Row(
            children: [
              if (_step > 0)
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() => _step--),
                    child: const Text('Back'),
                  ),
                ),
              if (_step > 0) const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: _step < pages.length - 1
                      ? () => setState(() => _step++)
                      : _complete,
                  child: Text(
                    _step < pages.length - 1
                        ? 'Continue'
                        : widget.isReturn
                        ? 'Complete return'
                        : 'Confirm handover',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _stepPanel(
    BuildContext context,
    String title,
    String help,
    List<Widget> children,
  ) => Card.outlined(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          Text(help, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    ),
  );
  Future<void> _complete() async {
    final b = widget.repository.booking(widget.bookingId)!;
    final inspection = VehicleInspection(
      bookingId: b.id,
      odometer:
          int.tryParse(_odo.text) ??
          widget.repository.vehicle(b.vehicleId).odometer,
      fuelPercent: _fuel,
      exterior: _exterior,
      interior: _interior,
      damage: _damage.text.trim().isEmpty ? 'None' : _damage.text.trim(),
      accessories: _checks.toList(),
      notes: _notes.text.trim(),
      createdAt: DateTime.now(),
    );
    final ok = widget.isReturn
        ? widget.repository.completeReturn(b.id, inspection)
        : widget.repository.confirmHandover(b.id, inspection);
    if (ok) {
      final saved = await widget.repository.flushPersistence();
      if (!mounted) return;
      if (saved) {
        Navigator.pop(context);
      } else {
        _snack(
          context,
          'Inspection could not be saved. Check your connection and try again.',
        );
      }
    }
  }
}

class RentalOperationsScreen extends StatelessWidget {
  const RentalOperationsScreen({super.key, required this.repository});
  final RentalCompanyRepository repository;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: repository,
    builder: (context, _) {
      final today = repository.todayOperations.toList()
        ..sort((a, b) => a.start.compareTo(b.start));
      final pickups = today
          .where((b) => b.status == RentalBookingStatus.confirmed)
          .length;
      final returns = today
          .where((b) => b.status == RentalBookingStatus.active)
          .length;
      final upcoming =
          repository.confirmed
              .where(
                (b) =>
                    b.start.isAfter(DateTime.now()) &&
                    !DateUtils.isSameDay(b.start, DateTime.now()),
              )
              .toList()
            ..sort((a, b) => a.start.compareTo(b.start));
      final overdue = repository.overdue.toList()
        ..sort((a, b) => a.end.compareTo(b.end));
      final maintenance =
          repository.maintenance.where((m) => m.status != 'Completed').toList()
            ..sort((a, b) => a.date.compareTo(b.date));
      final serviceDue = repository.vehicles
          .where(
            (v) =>
                v.status != RentalVehicleStatus.maintenance &&
                v.odometer - v.lastServiceOdometer >= 7000,
          )
          .toList();
      final colors = Theme.of(context).colorScheme;

      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(SafarCorners.feature),
              gradient: LinearGradient(
                colors: [colors.primary, colors.primary.withValues(alpha: .78)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Fleet operations',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '${MaterialLocalizations.of(context).formatMediumDate(DateTime.now())} · Pickups, returns & vehicle care',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: .86),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                const CircleAvatar(
                  radius: 24,
                  backgroundColor: Color(0x33FFFFFF),
                  child: Icon(Icons.route_rounded, color: Colors.white),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = (constraints.maxWidth - 10) / 2;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  SizedBox(
                    width: width,
                    child: _opsMetric(
                      context,
                      'Pickups today',
                      '$pickups',
                      Icons.key_rounded,
                      const Color(0xFF087F78),
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: _opsMetric(
                      context,
                      'Returns today',
                      '$returns',
                      Icons.assignment_return_outlined,
                      const Color(0xFF4C5E85),
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: _opsMetric(
                      context,
                      'On the road',
                      '${repository.active.length}',
                      Icons.directions_car_filled_outlined,
                      const Color(0xFF385B8A),
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: _opsMetric(
                      context,
                      'In maintenance',
                      '${repository.count(RentalVehicleStatus.maintenance)}',
                      Icons.build_circle_outlined,
                      const Color(0xFFB86A12),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 22),
          _opsHeading(context, 'Today’s schedule'),
          const SizedBox(height: 8),
          if (today.isEmpty)
            _opsEmpty(
              context,
              Icons.event_available_rounded,
              'You’re clear for today',
              upcoming.isEmpty
                  ? 'New pickups and returns will appear here.'
                  : 'Your next pickup is ${_shortDate(upcoming.first.start)}.',
            )
          else
            for (final booking in today) _opsBookingCard(context, booking),
          if (overdue.isNotEmpty) ...[
            const SizedBox(height: 15),
            _opsHeading(
              context,
              'Returns needing attention',
              warning: true,
              badge: '${overdue.length} overdue',
            ),
            const SizedBox(height: 8),
            for (final booking in overdue)
              _opsBookingCard(context, booking, overdue: true),
          ],
          const SizedBox(height: 18),
          _opsHeading(
            context,
            'Upcoming pickups',
            action: upcoming.isEmpty ? null : 'All bookings',
            onAction: upcoming.isEmpty
                ? null
                : () => _push(
                    context,
                    RentalBookingsScreen(repository: repository),
                  ),
          ),
          const SizedBox(height: 8),
          if (upcoming.isEmpty)
            _opsEmpty(
              context,
              Icons.calendar_month_outlined,
              'No upcoming pickups',
              'Confirmed handovers will appear here.',
            )
          else
            for (final booking in upcoming.take(3))
              _opsBookingCard(context, booking, upcoming: true),
          const SizedBox(height: 18),
          _opsHeading(
            context,
            'Vehicle care',
            action: 'Schedule service',
            onAction: () =>
                _push(context, RentalMaintenanceForm(repository: repository)),
          ),
          const SizedBox(height: 8),
          if (maintenance.isEmpty && serviceDue.isEmpty)
            _opsEmpty(
              context,
              Icons.verified_outlined,
              'Fleet is up to date',
              'Scheduled work and service reminders will appear here.',
            ),
          for (final record in maintenance)
            _MaintenanceTile(repository: repository, record: record),
          for (final vehicle in serviceDue)
            _ServiceDueCard(repository: repository, vehicle: vehicle),
        ],
      );
    },
  );

  Widget _opsMetric(
    BuildContext context,
    String label,
    String value,
    IconData icon,
    Color tint,
  ) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Card.outlined(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: tint.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: tint, size: 20),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: text.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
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

  Widget _opsHeading(
    BuildContext context,
    String title, {
    String? action,
    VoidCallback? onAction,
    String? badge,
    bool warning = false,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: warning ? colors.error : null,
            ),
          ),
        ),
        if (badge != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: colors.errorContainer,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              badge,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: colors.onErrorContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        if (action != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 36),
            ),
            child: Text(action),
          ),
      ],
    );
  }

  Widget _opsEmpty(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
  ) {
    final colors = Theme.of(context).colorScheme;
    return Card.outlined(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: colors.primaryContainer,
              foregroundColor: colors.primary,
              child: Icon(icon),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: colors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _opsBookingCard(
    BuildContext context,
    RentalBooking booking, {
    bool overdue = false,
    bool upcoming = false,
  }) {
    final vehicle = repository.vehicle(booking.vehicleId);
    final isPickup = booking.status == RentalBookingStatus.confirmed;
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final accent = overdue
        ? colors.error
        : isPickup
        ? const Color(0xFF087F78)
        : const Color(0xFF4C5E85);
    final moment = isPickup ? booking.start : booking.end;
    final location = isPickup ? booking.pickup : booking.dropoff;
    return Card.outlined(
      margin: const EdgeInsets.only(bottom: 9),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    overdue
                        ? Icons.warning_amber_rounded
                        : isPickup
                        ? Icons.key_rounded
                        : Icons.assignment_return_outlined,
                    color: accent,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        overdue
                            ? 'Overdue return'
                            : isPickup
                            ? (upcoming ? 'Upcoming pickup' : 'Vehicle pickup')
                            : 'Vehicle return',
                        style: text.labelMedium?.copyWith(
                          color: accent,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        booking.customer,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      MaterialLocalizations.of(context).formatShortDate(moment),
                      style: text.labelMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      TimeOfDay.fromDateTime(moment).format(context),
                      style: text.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Divider(height: 1, color: colors.outlineVariant),
            const SizedBox(height: 11),
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SafarPhoto(vehicle.image, width: 58, height: 46),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        vehicle.name,
                        style: text.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${booking.id} · ${isPickup ? 'Handover' : 'Return'} location: $location',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  if (upcoming) {
                    _push(
                      context,
                      RentalBookingDetails(
                        repository: repository,
                        bookingId: booking.id,
                      ),
                    );
                  } else {
                    _push(
                      context,
                      RentalInspectionWizard(
                        repository: repository,
                        bookingId: booking.id,
                        isReturn: !isPickup,
                      ),
                    );
                  }
                },
                icon: Icon(
                  upcoming
                      ? Icons.visibility_outlined
                      : isPickup
                      ? Icons.fact_check_outlined
                      : Icons.assignment_turned_in_outlined,
                  size: 18,
                ),
                label: Text(
                  upcoming
                      ? 'View booking'
                      : isPickup
                      ? 'Start handover inspection'
                      : overdue
                      ? 'Record vehicle return'
                      : 'Inspect vehicle return',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ServiceDueCard extends StatelessWidget {
  const _ServiceDueCard({required this.repository, required this.vehicle});
  final RentalCompanyRepository repository;
  final RentalVehicle vehicle;

  @override
  Widget build(BuildContext context) {
    final km = vehicle.odometer - vehicle.lastServiceOdometer;
    return Card.outlined(
      margin: const EdgeInsets.only(bottom: 9),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFB86A12).withValues(alpha: .12),
          foregroundColor: const Color(0xFFB86A12),
          child: const Icon(Icons.car_repair_outlined),
        ),
        title: Text(
          vehicle.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text('$km km since last service · service is due'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _push(
          context,
          RentalMaintenanceForm(repository: repository, vehicleId: vehicle.id),
        ),
      ),
    );
  }
}

class _MaintenanceTile extends StatelessWidget {
  const _MaintenanceTile({required this.repository, required this.record});
  final RentalCompanyRepository repository;
  final MaintenanceRecord record;

  @override
  Widget build(BuildContext context) {
    final vehicle = repository.vehicle(record.vehicleId);
    final colors = Theme.of(context).colorScheme;
    final active = record.status == 'In progress';
    final tint = active ? const Color(0xFFB86A12) : colors.primary;
    return Card.outlined(
      margin: const EdgeInsets.only(bottom: 9),
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: tint.withValues(alpha: .12),
              foregroundColor: tint,
              child: const Icon(Icons.build_outlined),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    record.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${vehicle.name} · ${_shortDate(record.date)} · ${record.odometer} km',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: colors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Estimate  Rs ${_cash(record.estimatedCost)}',
                    style: Theme.of(context).textTheme.labelMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (record.status == 'Completed')
              const Icon(Icons.check_circle, color: Color(0xFF1E7A52))
            else
              IconButton.filledTonal(
                onPressed: () async {
                  repository.completeMaintenance(record.id);
                  if (!await repository.flushPersistence() && context.mounted) {
                    _snack(
                      context,
                      'Maintenance update could not be saved. Check your connection and try again.',
                    );
                  }
                },
                icon: const Icon(Icons.check_rounded),
                tooltip: 'Mark service complete',
              ),
          ],
        ),
      ),
    );
  }
}

class RentalMaintenanceForm extends StatefulWidget {
  const RentalMaintenanceForm({
    super.key,
    required this.repository,
    this.vehicleId,
  });
  final RentalCompanyRepository repository;
  final String? vehicleId;
  @override
  State<RentalMaintenanceForm> createState() => _RentalMaintenanceFormState();
}

class _RentalMaintenanceFormState extends State<RentalMaintenanceForm> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _cost = TextEditingController();
  final _odo = TextEditingController();
  late String _vehicle =
      widget.vehicleId ?? widget.repository.vehicles.first.id;
  DateTime _date = DateTime.now();
  @override
  void dispose() {
    _title.dispose();
    _cost.dispose();
    _odo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Schedule maintenance')),
    body: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<String>(
            initialValue: _vehicle,
            decoration: const InputDecoration(labelText: 'Vehicle'),
            items: widget.repository.vehicles
                .map(
                  (v) => DropdownMenuItem(
                    value: v.id,
                    child: SizedBox(
                      width: 260,
                      child: Text(
                        '${v.name} · ${v.registration}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                )
                .toList(),
            isExpanded: true,
            onChanged: (v) => setState(() => _vehicle = v ?? _vehicle),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _title,
            validator: (v) => v == null || v.isEmpty ? 'Required' : null,
            decoration: const InputDecoration(
              labelText: 'Maintenance type',
              hintText: 'Oil change, tires, inspection',
            ),
          ),
          const SizedBox(height: 12),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.calendar_month_outlined),
            title: const Text('Service date'),
            subtitle: Text(_shortDate(_date)),
            onTap: () async {
              final x = await showDatePicker(
                context: context,
                initialDate: _date,
                firstDate: DateTime.now().subtract(const Duration(days: 365)),
                lastDate: DateTime.now().add(const Duration(days: 365)),
              );
              if (x != null) setState(() => _date = x);
            },
          ),
          TextFormField(
            controller: _odo,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Odometer reading (km)',
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _cost,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Estimated cost (Rs)'),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () => _save(context),
            child: const Text('Schedule service'),
          ),
        ],
      ),
    ),
  );
  Future<void> _save(BuildContext context) async {
    if (!_form.currentState!.validate()) return;
    final added = widget.repository.addMaintenance(
      MaintenanceRecord(
        id: widget.repository.nextId('m'),
        vehicleId: _vehicle,
        title: _title.text.trim(),
        date: _date,
        odometer:
            int.tryParse(_odo.text) ??
            widget.repository.vehicle(_vehicle).odometer,
        estimatedCost: int.tryParse(_cost.text) ?? 0,
        status: 'Scheduled',
      ),
    );
    if (!added) {
      _snack(
        context,
        'This vehicle has a confirmed rental during that service date.',
      );
      return;
    }
    if (!await widget.repository.flushPersistence() && mounted) {
      _snack(
        context,
        'Maintenance record could not be saved. Check your connection and try again.',
      );
      return;
    }
    Navigator.pop(context);
  }
}

class RentalCampaignsScreen extends StatelessWidget {
  const RentalCampaignsScreen({super.key, required this.repository});
  final RentalCompanyRepository repository;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: repository,
    builder: (context, _) => Scaffold(
      appBar: AppBar(
        title: const Text('Campaigns'),
        actions: [
          IconButton.filledTonal(
            tooltip: 'Create campaign',
            onPressed: () => _openEditor(context),
            icon: const Icon(Icons.add_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          _hero(context),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Your campaigns',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              Text(
                '${repository.campaigns.length} total',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (repository.campaigns.isEmpty) _empty(context),
          for (final campaign in repository.campaigns)
            _campaignCard(context, campaign),
        ],
      ),
    ),
  );

  Widget _hero(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(SafarCorners.feature),
        gradient: LinearGradient(
          colors: [colors.primary, colors.primary.withValues(alpha: .78)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.local_offer_rounded, color: Colors.white, size: 28),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Promotions & campaigns',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Create targeted offers for the vehicles in your fleet.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: Colors.white.withValues(alpha: .88)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _empty(BuildContext context) => Card.outlined(
    child: Padding(
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          Icon(
            Icons.campaign_outlined,
            size: 38,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: 10),
          Text(
            'No campaigns yet',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          const Text(
            'Create your first offer for travelers.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => _openEditor(context),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Create campaign'),
          ),
        ],
      ),
    ),
  );

  void _openEditor(BuildContext context, [RentalCampaign? campaign]) => _push(
    context,
    RentalCampaignEditor(repository: repository, campaign: campaign),
  );

  Widget _campaignCard(BuildContext context, RentalCampaign campaign) {
    final now = DateTime.now();
    final status = !campaign.active
        ? 'Draft'
        : now.isBefore(campaign.start)
        ? 'Scheduled'
        : now.isAfter(campaign.end)
        ? 'Ended'
        : 'Live';
    final statusColor = status == 'Live'
        ? const Color(0xFF1E7A52)
        : status == 'Ended'
        ? Theme.of(context).colorScheme.error
        : Theme.of(context).colorScheme.primary;
    final eligible = campaign.vehicleTypes.isEmpty
        ? 'All vehicle types'
        : campaign.vehicleTypes.join(' · ');

    return Card.outlined(
      margin: const EdgeInsets.only(bottom: 13),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => _openEditor(context, campaign),
            child: SizedBox(
              height: 158,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  SafarPhoto(campaign.image),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x55000000), Color(0x82000000)],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 12,
                    left: 12,
                    child: _pill(context, status, statusColor),
                  ),
                  Positioned(
                    left: 15,
                    right: 58,
                    bottom: 14,
                    child: Text(
                      campaign.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Positioned(
                    right: 12,
                    bottom: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Text(
                        '${campaign.discount}% OFF',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    right: 0,
                    child: PopupMenuButton<String>(
                      iconColor: Colors.white,
                      onSelected: (value) async {
                        if (value == 'delete') {
                          _confirm(
                            context,
                            'Delete campaign?',
                            'This campaign will be removed.',
                            () async {
                              repository.removeCampaign(campaign.id);
                              if (!await repository.flushPersistence() &&
                                  context.mounted) {
                                _snack(
                                  context,
                                  'Campaign could not be deleted. Check your connection and try again.',
                                );
                              }
                            },
                          );
                        } else {
                          repository.toggleCampaign(campaign.id);
                          if (!await repository.flushPersistence() &&
                              context.mounted) {
                            _snack(
                              context,
                              'Campaign update could not be saved. Check your connection and try again.',
                            );
                          }
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'toggle',
                          child: Text(
                            campaign.active ? 'Deactivate' : 'Activate',
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('Delete campaign'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 13, 15, 15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(campaign.description),
                const SizedBox(height: 11),
                _campaignInfoRow(
                  context,
                  Icons.calendar_month_outlined,
                  '${_shortDate(campaign.start)} – ${_shortDate(campaign.end)}',
                ),
                const SizedBox(height: 6),
                _campaignInfoRow(
                  context,
                  Icons.directions_car_outlined,
                  'Applies to: $eligible',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Widget _campaignInfoRow(BuildContext context, IconData icon, String label) =>
    Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );

class RentalCampaignDetails extends StatelessWidget {
  const RentalCampaignDetails({
    super.key,
    required this.repository,
    required this.campaignId,
  });

  final RentalCompanyRepository repository;
  final String campaignId;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: repository,
    builder: (context, _) {
      final matches = repository.campaigns.where(
        (item) => item.id == campaignId,
      );
      if (matches.isEmpty) {
        return Scaffold(
          appBar: AppBar(title: const Text('Campaign details')),
          body: const Center(
            child: Text('This campaign is no longer available.'),
          ),
        );
      }
      final campaign = matches.first;
      final now = DateTime.now();
      final status = !campaign.active
          ? 'Inactive'
          : now.isBefore(campaign.start)
          ? 'Scheduled'
          : now.isAfter(campaign.end)
          ? 'Ended'
          : 'Live';
      final colors = Theme.of(context).colorScheme;
      final eligible = campaign.vehicleTypes.isEmpty
          ? 'All vehicle types'
          : campaign.vehicleTypes.join(' · ');
      return Scaffold(
        appBar: AppBar(title: const Text('Campaign details')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(SafarCorners.feature),
              child: SizedBox(
                height: 220,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    SafarPhoto(campaign.image),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Color(0xCC092D2E)],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 16,
                      child: Text(
                        campaign.title,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Card.outlined(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Campaign overview',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        _pill(
                          context,
                          status,
                          campaign.active
                              ? colors.primary
                              : colors.onSurfaceVariant,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(campaign.description),
                    const Divider(height: 24),
                    _campaignInfoRow(
                      context,
                      Icons.local_offer_outlined,
                      '${campaign.discount}% discount',
                    ),
                    const SizedBox(height: 9),
                    _campaignInfoRow(
                      context,
                      Icons.calendar_month_outlined,
                      '${_shortDate(campaign.start)} – ${_shortDate(campaign.end)}',
                    ),
                    const SizedBox(height: 9),
                    _campaignInfoRow(
                      context,
                      Icons.directions_car_outlined,
                      'Applies to: $eligible',
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(16, 8, 16, 14),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _push(
                    context,
                    RentalCampaignEditor(
                      repository: repository,
                      campaign: campaign,
                    ),
                  ),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit campaign'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () async {
                    repository.toggleCampaign(campaign.id);
                    if (!await repository.flushPersistence() &&
                        context.mounted) {
                      _snack(
                        context,
                        'Campaign update could not be saved. Check your connection and try again.',
                      );
                    }
                  },
                  icon: Icon(
                    campaign.active
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                  ),
                  label: Text(campaign.active ? 'Deactivate' : 'Activate'),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class RentalCampaignEditor extends StatefulWidget {
  const RentalCampaignEditor({
    super.key,
    required this.repository,
    this.campaign,
  });
  final RentalCompanyRepository repository;
  final RentalCampaign? campaign;

  @override
  State<RentalCampaignEditor> createState() => _RentalCampaignEditorState();
}

class _RentalCampaignEditorState extends State<RentalCampaignEditor> {
  static const _photoPicker = SafarMethodChannel('safar/room_photos');
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.campaign?.title);
  late final _description = TextEditingController(
    text: widget.campaign?.description,
  );
  late final _discount = TextEditingController(
    text: widget.campaign?.discount.toString() ?? '10',
  );
  late DateTime _start = DateUtils.dateOnly(
    widget.campaign?.start ?? DateTime.now(),
  );
  late DateTime _end = DateUtils.dateOnly(
    widget.campaign?.end ?? DateTime.now().add(const Duration(days: 30)),
  );
  late bool _active = widget.campaign?.active ?? true;
  late bool _allTypes =
      widget.campaign == null || widget.campaign!.vehicleTypes.isEmpty;
  late final Set<String> _types = {...?widget.campaign?.vehicleTypes};
  late String _image =
      widget.campaign?.image ??
      (widget.repository.vehicles.isEmpty
          ? 'rental_cross'
          : widget.repository.vehicles.first.image);
  bool _savingCampaign = false;
  late final String _campaignId =
      widget.campaign?.id ?? widget.repository.newCampaignId();
  bool _pickingArtwork = false;

  List<String> get _categories =>
      widget.repository.vehicles
          .map((vehicle) => vehicle.category)
          .toSet()
          .toList()
        ..sort();

  List<String> get _artworks => widget.repository.vehicles
      .map((vehicle) => vehicle.image)
      .toSet()
      .toList();

  Future<void> _uploadArtwork() async {
    if (_pickingArtwork || _savingCampaign) return;
    setState(() => _pickingArtwork = true);
    try {
      final path = await _photoPicker.invokeMethod<String>('pickRoomPhoto');
      if (path != null && mounted) setState(() => _image = path);
    } on PlatformException catch (error) {
      if (mounted) {
        _snack(context, error.message ?? 'Unable to upload a banner image.');
      }
    } on MissingPluginException {
      if (mounted) _snack(context, 'Banner upload is available on Android.');
    } finally {
      if (mounted) setState(() => _pickingArtwork = false);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _discount.dispose();
    super.dispose();
  }

  Future<void> _pickDate(bool start) async {
    final current = start ? _start : _end;
    final date = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateUtils.dateOnly(
        DateTime.now().subtract(const Duration(days: 365)),
      ),
      lastDate: DateUtils.dateOnly(
        DateTime.now().add(const Duration(days: 365)),
      ),
    );
    if (date == null || !mounted) return;
    setState(() {
      if (start) {
        _start = DateUtils.dateOnly(date);
      } else {
        _end = DateUtils.dateOnly(date);
      }
    });
  }

  Widget _panel(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required List<Widget> children,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Card.outlined(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: colors.primary, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: colors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _dateCard(
    BuildContext context,
    String label,
    DateTime date,
    bool start,
  ) {
    final colors = Theme.of(context).colorScheme;
    final value = MaterialLocalizations.of(context).formatMediumDate(date);
    return Expanded(
      child: Material(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(SafarCorners.control),
        child: InkWell(
          onTap: () => _pickDate(start),
          borderRadius: BorderRadius.circular(SafarCorners.control),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  start ? Icons.play_arrow_rounded : Icons.flag_outlined,
                  color: colors.primary,
                  size: 20,
                ),
                const SizedBox(height: 7),
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelMedium
                      ?.copyWith(color: colors.onSurfaceVariant),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 2,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final categories = _categories;
    final artworks = _artworks;
    final invalidDates = !_end.isAfter(_start);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.campaign == null ? 'Create campaign' : 'Edit campaign',
        ),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
          children: [
            Container(
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(SafarCorners.feature),
                gradient: LinearGradient(
                  colors: [
                    colors.primary,
                    colors.primary.withValues(alpha: .78),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.local_offer_rounded,
                    color: Colors.white,
                    size: 26,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.campaign == null
                              ? 'Build a traveler offer'
                              : 'Refine your traveler offer',
                          style: text.titleMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Set the deal, eligible vehicles and campaign dates.',
                          style: text.bodySmall?.copyWith(
                            color: Colors.white.withValues(alpha: .9),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _panel(
              context,
              title: 'Campaign details',
              subtitle: 'Give the offer a clear name and message.',
              icon: Icons.edit_note_rounded,
              children: [
                TextFormField(
                  controller: _title,
                  textCapitalization: TextCapitalization.sentences,
                  maxLength: 48,
                  onChanged: (_) => setState(() {}),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter a campaign title'
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Campaign title',
                    hintText: 'e.g. Hunza Road Trip Savings',
                    prefixIcon: Icon(Icons.campaign_outlined),
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _description,
                  textCapitalization: TextCapitalization.sentences,
                  maxLines: 4,
                  maxLength: 240,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Add a short description for travelers'
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    hintText: 'Tell travelers what this offer includes.',
                    alignLabelWithHint: true,
                  ),
                ),
              ],
            ),
            _panel(
              context,
              title: 'Discount and vehicle types',
              subtitle: 'Choose what the offer applies to.',
              icon: Icons.discount_outlined,
              children: [
                TextFormField(
                  controller: _discount,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (value) {
                    final number = int.tryParse(value ?? '');
                    return number == null || number < 1 || number > 100
                        ? 'Enter a discount from 1% to 100%'
                        : null;
                  },
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Discount',
                    hintText: '10',
                    suffixText: '% off',
                    prefixIcon: Icon(Icons.sell_outlined),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Eligible vehicle types',
                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(
                  'Select all categories or choose specific fleet types.',
                  style: text.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 2,
                  children: [
                    FilterChip(
                      avatar: const Icon(
                        Icons.directions_car_outlined,
                        size: 17,
                      ),
                      label: const Text('All vehicle types'),
                      selected: _allTypes,
                      onSelected: (selected) => setState(() {
                        _allTypes = selected;
                        if (selected) _types.clear();
                      }),
                    ),
                    for (final category in categories)
                      FilterChip(
                        label: Text(category),
                        selected: !_allTypes && _types.contains(category),
                        onSelected: (selected) => setState(() {
                          _allTypes = false;
                          if (selected) {
                            _types.add(category);
                          } else {
                            _types.remove(category);
                          }
                        }),
                      ),
                  ],
                ),
                if (categories.isEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Add vehicles to your fleet to choose categories.',
                    style: text.bodySmall?.copyWith(color: colors.error),
                  ),
                ],
                if (!_allTypes && _types.isEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Choose a type or select all vehicle types.',
                    style: text.bodySmall?.copyWith(color: colors.error),
                  ),
                ],
              ],
            ),
            _panel(
              context,
              title: 'Schedule and visibility',
              subtitle: 'Set the offer period and publishing status.',
              icon: Icons.calendar_month_outlined,
              children: [
                Row(
                  children: [
                    _dateCard(context, 'Starts', _start, true),
                    const SizedBox(width: 10),
                    _dateCard(context, 'Ends', _end, false),
                  ],
                ),
                if (invalidDates) ...[
                  const SizedBox(height: 8),
                  Text(
                    'The end date must be after the start date.',
                    style: text.bodySmall?.copyWith(color: colors.error),
                  ),
                ],
                const SizedBox(height: 10),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: _active,
                  onChanged: (value) => setState(() => _active = value),
                  title: const Text('Publish campaign'),
                  subtitle: Text(
                    _active
                        ? 'Travelers can see this campaign while it is active.'
                        : 'Save as a draft and publish later.',
                  ),
                ),
              ],
            ),
            _panel(
              context,
              title: 'Campaign artwork',
              subtitle: 'Upload your own banner or choose a fleet photo.',
              icon: Icons.image_outlined,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    onPressed: _pickingArtwork ? null : _uploadArtwork,
                    icon: _pickingArtwork
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.upload_rounded),
                    label: Text(
                      _pickingArtwork
                          ? 'Opening photo library…'
                          : _image.startsWith('/')
                          ? 'Replace uploaded banner'
                          : 'Upload banner image',
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(SafarCorners.card),
                  child: SizedBox(
                    height: 145,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        SafarPhoto(_image),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                              colors: [Color(0xD90B3F46), Color(0x120B3F46)],
                            ),
                          ),
                        ),
                        Positioned(
                          left: 15,
                          right: 15,
                          bottom: 13,
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${_discount.text.isEmpty ? 0 : _discount.text}% OFF',
                                      style: text.labelLarge?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      _title.text.isEmpty
                                          ? 'Your campaign title'
                                          : _title.text,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: text.titleLarge?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.local_offer_rounded,
                                color: Colors.white,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (artworks.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 76,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: artworks.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 9),
                      itemBuilder: (context, index) {
                        final image = artworks[index];
                        final selected = image == _image;
                        return InkWell(
                          onTap: () => setState(() => _image = image),
                          borderRadius: BorderRadius.circular(13),
                          child: Container(
                            width: 106,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(
                                color: selected
                                    ? colors.primary
                                    : colors.outlineVariant,
                                width: selected ? 2 : 1,
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  SafarPhoto(image),
                                  if (selected)
                                    Container(
                                      color: colors.primary.withValues(
                                        alpha: .18,
                                      ),
                                    ),
                                  if (selected)
                                    const Align(
                                      alignment: Alignment.topRight,
                                      child: Padding(
                                        padding: EdgeInsets.all(6),
                                        child: Icon(
                                          Icons.check_circle,
                                          color: Colors.white,
                                          size: 19,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 14),
        child: FilledButton.icon(
          onPressed: _savingCampaign || _pickingArtwork ? null : _save,
          icon: Icon(
            widget.campaign == null
                ? Icons.campaign_outlined
                : Icons.save_outlined,
          ),
          label: Text(
            _savingCampaign
                ? 'Saving campaign…'
                : widget.campaign == null
                ? 'Publish campaign'
                : 'Save changes',
          ),
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (_savingCampaign || _pickingArtwork || !_form.currentState!.validate())
      return;
    if (!_end.isAfter(_start)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Choose an end date after the start date.'),
        ),
      );
      return;
    }
    if (!_allTypes && _types.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select at least one eligible vehicle type.'),
        ),
      );
      return;
    }

    setState(() => _savingCampaign = true);
    try {
      await widget.repository.saveCampaign(
        RentalCampaign(
          id: _campaignId,
          title: _title.text.trim(),
          description: _description.text.trim(),
          discount: int.parse(_discount.text),
          image: _image,
          vehicleTypes: _allTypes ? <String>[] : (_types.toList()..sort()),
          start: _start,
          end: _end,
          active: _active,
        ),
      );
    } catch (error) {
      if (mounted) {
        final message = error is RegistrationCoverException
            ? error.message
            : error is FirebaseException
            ? 'Campaign could not be saved (${error.code}). Please retry.'
            : 'Campaign could not be saved. Please retry.';
        _snack(context, message);
      }
      return;
    } finally {
      if (mounted) setState(() => _savingCampaign = false);
    }
    if (!mounted) return;
    Navigator.pop(context);
  }
}

enum _RentalAnalyticsRange { week, month, year }

enum _RentalAnalyticsMode { revenue, bookings, utilization }

extension on _RentalAnalyticsRange {
  String get label => switch (this) {
    _RentalAnalyticsRange.week => 'Last 7 days',
    _RentalAnalyticsRange.month => 'Last 30 days',
    _RentalAnalyticsRange.year => 'This year',
  };

  DateTime start(DateTime today) => switch (this) {
    _RentalAnalyticsRange.week => DateUtils.addDaysToDate(today, -6),
    _RentalAnalyticsRange.month => DateUtils.addDaysToDate(today, -29),
    _RentalAnalyticsRange.year => DateTime(today.year),
  };
}

class RentalAnalyticsScreen extends StatefulWidget {
  const RentalAnalyticsScreen({super.key, required this.repository});
  final RentalCompanyRepository repository;

  @override
  State<RentalAnalyticsScreen> createState() => _RentalAnalyticsScreenState();
}

class _RentalAnalyticsScreenState extends State<RentalAnalyticsScreen> {
  _RentalAnalyticsRange _range = _RentalAnalyticsRange.month;
  _RentalAnalyticsMode _mode = _RentalAnalyticsMode.revenue;
  int? _selectedPoint;

  bool _inRange(DateTime? value, DateTime start, DateTime end) =>
      value != null &&
      !DateUtils.dateOnly(value).isBefore(start) &&
      !DateUtils.dateOnly(value).isAfter(end);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.repository,
    builder: (context, _) {
      final repository = widget.repository;
      final theme = Theme.of(context);
      final colors = theme.colorScheme;
      final now = DateTime.now();
      final today = DateUtils.dateOnly(now);
      final start = _range.start(today);
      final duration = today.difference(start).inDays + 1;
      final bookings = repository.bookings
          .where((b) => _inRange(b.start, start, today))
          .toList();
      final currentRevenue = repository.bookings
          .where(
            (b) =>
                (b.status == RentalBookingStatus.completed &&
                    _inRange(b.end, start, today)) ||
                (b.status == RentalBookingStatus.active &&
                    _inRange(b.start, start, today)),
          )
          .fold(
            0,
            (sum, b) =>
                sum +
                repository.vehicle(b.vehicleId).dailyRate * b.days +
                b.extraCharges,
          );
      final confirmedValue = bookings
          .where(
            (b) =>
                b.status == RentalBookingStatus.confirmed ||
                b.status == RentalBookingStatus.active,
          )
          .fold(
            0,
            (sum, b) =>
                sum + repository.vehicle(b.vehicleId).dailyRate * b.days,
          );
      final pendingValue = bookings
          .where((b) => b.status == RentalBookingStatus.pending)
          .fold(
            0,
            (sum, b) =>
                sum + repository.vehicle(b.vehicleId).dailyRate * b.days,
          );
      final canceled = bookings
          .where((b) => b.status == RentalBookingStatus.cancelled)
          .length;
      final averageValue = bookings.isEmpty
          ? 0
          : bookings.fold<int>(
                  0,
                  (sum, b) =>
                      sum + repository.vehicle(b.vehicleId).dailyRate * b.days,
                ) /
                bookings.length;
      final trend = <double>[];
      final trendDates = <DateTime>[];
      for (var i = 0; i < duration; i++) {
        final day = DateUtils.addDaysToDate(start, i);
        trendDates.add(day);
        final dayBookings = repository.bookings.where(
          (b) => DateUtils.isSameDay(b.start, day),
        );
        final dayRevenue = repository.bookings
            .where(
              (b) =>
                  (b.status == RentalBookingStatus.completed &&
                      DateUtils.isSameDay(b.end, day)) ||
                  (b.status == RentalBookingStatus.active &&
                      DateUtils.isSameDay(b.start, day)),
            )
            .fold(
              0,
              (sum, b) =>
                  sum +
                  repository.vehicle(b.vehicleId).dailyRate * b.days +
                  b.extraCharges,
            );
        final activeVehicles = repository.bookings
            .where(
              (b) =>
                  (b.status == RentalBookingStatus.confirmed ||
                      b.status == RentalBookingStatus.active) &&
                  !DateUtils.dateOnly(b.start).isAfter(day) &&
                  DateUtils.dateOnly(b.end).isAfter(day),
            )
            .map((b) => b.vehicleId)
            .toSet()
            .length;
        trend.add(switch (_mode) {
          _RentalAnalyticsMode.revenue => dayRevenue.toDouble(),
          _RentalAnalyticsMode.bookings => dayBookings.length.toDouble(),
          _RentalAnalyticsMode.utilization =>
            repository.totalVehicles == 0
                ? 0
                : (activeVehicles / repository.totalVehicles).clamp(0.0, 1.0),
        });
      }
      final selected = (_selectedPoint ?? trend.length - 1).clamp(
        0,
        trend.length - 1,
      );
      final fleetStats = repository.vehicles.map((vehicle) {
        final vehicleBookings = bookings
            .where((b) => b.vehicleId == vehicle.id)
            .toList();
        final revenue = vehicleBookings
            .where(
              (b) =>
                  b.status == RentalBookingStatus.completed ||
                  b.status == RentalBookingStatus.active,
            )
            .fold(
              0,
              (sum, b) => sum + vehicle.dailyRate * b.days + b.extraCharges,
            );
        return (
          vehicle: vehicle,
          bookings: vehicleBookings.length,
          revenue: revenue,
        );
      }).toList()..sort((a, b) => b.revenue.compareTo(a.revenue));
      final percent = repository.totalVehicles == 0
          ? 0
          : (repository.count(RentalVehicleStatus.rented) +
                    repository.count(RentalVehicleStatus.reserved)) /
                repository.totalVehicles;
      final statusCounts = [
        (
          'Active rentals',
          bookings.where((b) => b.status == RentalBookingStatus.active).length,
          const Color(0xFF4C5E85),
        ),
        (
          'Confirmed',
          bookings
              .where((b) => b.status == RentalBookingStatus.confirmed)
              .length,
          colors.primary,
        ),
        (
          'Pending',
          bookings.where((b) => b.status == RentalBookingStatus.pending).length,
          const Color(0xFFB86A12),
        ),
        ('Cancelled', canceled, colors.error),
      ];
      return Scaffold(
        appBar: AppBar(title: const Text('Business analytics')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(repository.companyName, style: theme.textTheme.titleMedium),
            Text(
              '${_shortDate(start)} â€“ ${_shortDate(today)}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final range in _RentalAnalyticsRange.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(range.label),
                        selected: _range == range,
                        onSelected: (_) => setState(() {
                          _range = range;
                          _selectedPoint = null;
                        }),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Card(
              color: colors.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Revenue received',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: colors.onPrimaryContainer,
                      ),
                    ),
                    Text(
                      'Rs ${_cash(currentRevenue)}',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: colors.onPrimaryContainer,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Completed and active rentals in the selected period',
                      style: TextStyle(color: colors.onPrimaryContainer),
                    ),
                  ],
                ),
              ),
            ),
            LayoutBuilder(
              builder: (context, area) => Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (label, value, icon) in [
                    (
                      'Confirmed value',
                      'Rs ${_cash(confirmedValue)}',
                      Icons.event_available_outlined,
                    ),
                    (
                      'Pending value',
                      'Rs ${_cash(pendingValue)}',
                      Icons.timelapse_rounded,
                    ),
                    (
                      'Reservations',
                      '${bookings.length}',
                      Icons.calendar_month_outlined,
                    ),
                    (
                      'Fleet utilization',
                      '${(percent * 100).round()}%',
                      Icons.donut_large_outlined,
                    ),
                    (
                      'Average booking',
                      'Rs ${_cash(averageValue.round())}',
                      Icons.receipt_long_outlined,
                    ),
                    (
                      'Cancelled bookings',
                      '$canceled',
                      Icons.event_busy_outlined,
                    ),
                  ])
                    SizedBox(
                      width: area.maxWidth < 290
                          ? area.maxWidth
                          : (area.maxWidth - 8) / 2,
                      child: Card.outlined(
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(icon, size: 19, color: colors.primary),
                              const SizedBox(height: 6),
                              Text(
                                value,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(label, style: theme.textTheme.bodySmall),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            _RentalAnalyticsPanel(
              title: 'Business trends',
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    for (final mode in _RentalAnalyticsMode.values)
                      ChoiceChip(
                        label: Text(switch (mode) {
                          _RentalAnalyticsMode.revenue => 'Revenue',
                          _RentalAnalyticsMode.bookings => 'Bookings',
                          _RentalAnalyticsMode.utilization => 'Utilization',
                        }),
                        selected: _mode == mode,
                        onSelected: (_) => setState(() {
                          _mode = mode;
                          _selectedPoint = null;
                        }),
                      ),
                  ],
                ),
                Text(
                  '${_shortDate(trendDates[selected])} Â· ${switch (_mode) {
                    _RentalAnalyticsMode.revenue => 'Rs ${_cash(trend[selected].round())}',
                    _RentalAnalyticsMode.bookings => '${trend[selected].round()} bookings',
                    _RentalAnalyticsMode.utilization => '${(trend[selected] * 100).round()}% fleet use',
                  }}',
                  style: theme.textTheme.titleMedium,
                ),
                SizedBox(
                  height: 150,
                  child: LayoutBuilder(
                    builder: (context, area) {
                      void select(double x) => setState(() {
                        _selectedPoint =
                            ((x / area.maxWidth) * (trend.length - 1))
                                .round()
                                .clamp(0, trend.length - 1);
                      });
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (event) => select(event.localPosition.dx),
                        onHorizontalDragUpdate: (event) =>
                            select(event.localPosition.dx),
                        child: CustomPaint(
                          size: Size(area.maxWidth, 150),
                          painter: _RentalTrendPainter(
                            trend,
                            selected,
                            colors.primary,
                            colors.outlineVariant,
                            maximum: _mode == _RentalAnalyticsMode.utilization
                                ? 1
                                : null,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _shortDate(trendDates.first),
                      style: theme.textTheme.bodySmall,
                    ),
                    Text(
                      _shortDate(trendDates.last),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ],
            ),
            _RentalAnalyticsPanel(
              title: 'Fleet performance',
              children: [
                for (final item in fleetStats)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SafarPhoto(
                            item.vehicle.image,
                            width: 56,
                            height: 48,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.vehicle.name,
                                style: theme.textTheme.titleSmall,
                              ),
                              Text(
                                '${item.bookings} bookings Â· ${item.vehicle.status.label}',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Text(
                          'Rs ${_cash(item.revenue)}',
                          style: theme.textTheme.labelLarge,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            _RentalAnalyticsPanel(
              title: 'Booking overview',
              children: [
                for (final (label, count, color) in statusCounts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      children: [
                        Expanded(child: Text(label)),
                        Text('$count', style: theme.textTheme.titleSmall),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 96,
                          child: LinearProgressIndicator(
                            value: repository.bookings.isEmpty
                                ? 0
                                : count / repository.bookings.length,
                            color: color,
                            minHeight: 7,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      );
    },
  );
}

class _RentalAnalyticsPanel extends StatelessWidget {
  const _RentalAnalyticsPanel({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card.outlined(
    margin: const EdgeInsets.only(top: 14),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    ),
  );
}

class _RentalTrendPainter extends CustomPainter {
  const _RentalTrendPainter(
    this.values,
    this.selected,
    this.color,
    this.gridColor, {
    this.maximum,
  });

  final List<double> values;
  final int selected;
  final Color color;
  final Color gridColor;
  final double? maximum;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 12.0;
    final bounds = Rect.fromLTRB(
      inset,
      8,
      size.width - inset,
      size.height - 12,
    );
    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var i = 0; i < 4; i++) {
      final y = bounds.top + bounds.height * i / 3;
      canvas.drawLine(Offset(bounds.left, y), Offset(bounds.right, y), grid);
    }
    if (values.isEmpty) return;
    final maxValue =
        maximum ??
        values.fold<double>(1, (max, value) => value > max ? value : max);
    final points = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = values.length == 1
          ? bounds.center.dx
          : bounds.left + bounds.width * i / (values.length - 1);
      final y =
          bounds.bottom -
          (values[i] / maxValue).clamp(0.0, 1.0) * bounds.height;
      points.add(Offset(x, y));
    }
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    final selectedPoint = points[selected];
    canvas.drawCircle(selectedPoint, 7, Paint()..color = color);
    canvas.drawCircle(selectedPoint, 3, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _RentalTrendPainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.selected != selected ||
      oldDelegate.color != color ||
      oldDelegate.gridColor != gridColor ||
      oldDelegate.maximum != maximum;
}

class RentalNotificationsScreen extends StatelessWidget {
  const RentalNotificationsScreen({super.key, required this.repository});
  final RentalCompanyRepository repository;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: repository,
    builder: (context, _) => Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          TextButton(
            onPressed: () async {
              repository.markAllRead();
              if (!await repository.flushPersistence()) {
                _snack(
                  context,
                  'Notification updates could not be saved. Check your connection and try again.',
                );
              }
            },
            child: const Text('Mark all read'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          for (final notification in repository.notifications)
            Card.outlined(
              color: notification.read
                  ? null
                  : Theme.of(context).colorScheme.primaryContainer
                        .withValues(alpha: .38),
              child: ListTile(
                leading: CircleAvatar(child: Icon(notification.icon)),
                title: Text(notification.title),
                subtitle: Text(
                  '${notification.body}\n${_shortDate(notification.time)} Â· ${notification.time.hour.toString().padLeft(2, '0')}:${notification.time.minute.toString().padLeft(2, '0')}',
                ),
                isThreeLine: true,
                trailing: notification.read
                    ? null
                    : const Icon(
                        Icons.circle,
                        size: 10,
                        color: Color(0xFF0E7C86),
                      ),
                onTap: () async {
                  repository.markRead(notification.id);
                  if (!await repository.flushPersistence()) {
                    _snack(
                      context,
                      'Notification update could not be saved. Check your connection and try again.',
                    );
                  }
                  if (notification.bookingId != null &&
                      repository.booking(notification.bookingId!) != null) {
                    _push(
                      context,
                      RentalBookingDetails(
                        repository: repository,
                        bookingId: notification.bookingId!,
                      ),
                    );
                  } else if (notification.vehicleId != null &&
                      repository.maybeVehicle(notification.vehicleId!) !=
                          null) {
                    _push(
                      context,
                      RentalVehicleDetails(
                        repository: repository,
                        vehicleId: notification.vehicleId!,
                      ),
                    );
                  } else if (notification.campaignId != null) {
                    _push(
                      context,
                      RentalCampaignsScreen(repository: repository),
                    );
                  } else {
                    _push(
                      context,
                      RentalOperationsScreen(repository: repository),
                    );
                  }
                },
              ),
            ),
        ],
      ),
    ),
  );
}

class RentalCompanyProfileScreen extends StatelessWidget {
  const RentalCompanyProfileScreen({
    super.key,
    required this.repository,
    this.appearance = ThemeMode.system,
    this.onAppearanceChanged,
  });
  final RentalCompanyRepository repository;
  final ThemeMode appearance;
  final ValueChanged<ThemeMode>? onAppearanceChanged;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: repository,
    builder: (context, _) => Scaffold(
      appBar: AppBar(title: const Text('Company profile')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const ProviderContactPublicationCard(),
          Card.outlined(
            child: ListTile(
              leading: const CircleAvatar(
                child: Icon(Icons.directions_car_filled_outlined),
              ),
              title: Text(repository.companyName),
              subtitle: Text(
                '${repository.company.location}\n${repository.company.verified ? 'Verified Safar partner' : 'Verification pending'}',
              ),
              isThreeLine: true,
              trailing: IconButton(
                onPressed: () =>
                    _push(context, RentalCompanyEditor(repository: repository)),
                icon: const Icon(Icons.edit_outlined),
              ),
            ),
          ),
          ProviderRating(
            ownerUid: repository.ownerUid,
            kind: ReservationKind.car,
          ),
          _sectionTitle(context, 'Contact & operations'),
          Card.outlined(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.phone_outlined),
                  title: Text(repository.company.phone),
                ),
                ListTile(
                  leading: Icon(Icons.email_outlined),
                  title: Text(repository.company.email),
                ),
                ListTile(
                  leading: Icon(Icons.location_on_outlined),
                  title: Text(repository.company.address),
                ),
                ListTile(
                  leading: Icon(Icons.schedule_outlined),
                  title: Text(repository.company.workingHours),
                ),
              ],
            ),
          ),
          _sectionTitle(context, 'Rental policies'),
          const Card.outlined(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Valid driving license and CNIC are required. Security deposit is returned after vehicle inspection. Vehicle must be returned with the agreed fuel level. Late returns may incur additional charges.',
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.manage_accounts_outlined),
            title: const Text('Account settings'),
            subtitle: const Text(
              'Owner details, appearance and walk-in payments',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _push(
              context,
              RentalSettingsScreen(
                repository: repository,
                appearance: appearance,
                onAppearanceChanged: onAppearanceChanged,
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.tune_outlined),
            title: const Text('Booking preferences'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _push(
              context,
              RentalSettingsScreen(
                repository: repository,
                appearance: appearance,
                onAppearanceChanged: onAppearanceChanged,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class RentalCompanyEditor extends StatefulWidget {
  const RentalCompanyEditor({super.key, required this.repository});
  final RentalCompanyRepository repository;
  @override
  State<RentalCompanyEditor> createState() => _RentalCompanyEditorState();
}

class _RentalCompanyEditorState extends State<RentalCompanyEditor> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(
    text: widget.repository.company.name,
  );
  late final _phone = TextEditingController(
    text: widget.repository.company.phone,
  );
  late final _email = TextEditingController(
    text: widget.repository.company.email,
  );
  late final _address = TextEditingController(
    text: widget.repository.company.address,
  );
  late final _description = TextEditingController(
    text: widget.repository.company.description,
  );
  late final _hours = TextEditingController(
    text: widget.repository.company.workingHours,
  );
  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _address.dispose();
    _description.dispose();
    _hours.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Edit company profile')),
    body: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextFormField(
            controller: _name,
            validator: _required,
            decoration: const InputDecoration(labelText: 'Company name'),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _phone,
            validator: _required,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Contact number'),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _email,
            validator: (value) => value == null || !value.contains('@')
                ? 'Enter a valid email'
                : null,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email'),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _address,
            validator: _required,
            decoration: const InputDecoration(labelText: 'Business address'),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _description,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Company description'),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _hours,
            validator: _required,
            decoration: const InputDecoration(labelText: 'Working hours'),
          ),
          const SizedBox(height: 18),
          FilledButton(onPressed: _save, child: const Text('Save profile')),
        ],
      ),
    ),
  );
  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Required' : null;
  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    widget.repository.updateCompany(
      name: _name.text.trim(),
      phone: _phone.text.trim(),
      email: _email.text.trim(),
      address: _address.text.trim(),
      description: _description.text.trim(),
      hours: _hours.text.trim(),
    );
    if (!await widget.repository.flushPersistence()) {
      _snack(
        context,
        'Company profile could not be saved. Check your connection and try again.',
      );
      return;
    }
    Navigator.pop(context);
  }
}

class RentalWalkInRegistration extends StatefulWidget {
  const RentalWalkInRegistration({super.key, required this.repository});

  final RentalCompanyRepository repository;

  @override
  State<RentalWalkInRegistration> createState() =>
      _RentalWalkInRegistrationState();
}

class _RentalWalkInRegistrationState extends State<RentalWalkInRegistration> {
  final _form = GlobalKey<FormState>();
  final _customer = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _pickup = TextEditingController();
  final _dropoff = TextEditingController();
  final _paymentReference = TextEditingController();
  late DateTime _pickupTime;
  late DateTime _returnTime;
  String? _vehicleId;
  String _paymentMethod = 'Cash';
  bool _withDriver = false;
  bool _advanceReceived = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _pickupTime = now.add(const Duration(minutes: 30));
    _returnTime = now.add(const Duration(days: 1));
    _vehicleId = _firstAvailableVehicle()?.id;
  }

  RentalVehicle? _firstAvailableVehicle() {
    for (final vehicle in widget.repository.vehicles) {
      if (widget.repository.canScheduleRental(
        vehicle.id,
        _pickupTime,
        _returnTime,
      )) {
        return vehicle;
      }
    }
    return null;
  }

  List<RentalVehicle> _availableVehicles() => widget.repository.vehicles
      .where(
        (vehicle) => widget.repository.canScheduleRental(
          vehicle.id,
          _pickupTime,
          _returnTime,
        ),
      )
      .toList();

  @override
  void dispose() {
    _customer.dispose();
    _phone.dispose();
    _email.dispose();
    _pickup.dispose();
    _dropoff.dispose();
    _paymentReference.dispose();
    super.dispose();
  }

  Future<void> _chooseDateTime({required bool pickup}) async {
    final current = pickup ? _pickupTime : _returnTime;
    final date = await showDatePicker(
      context: context,
      initialDate: current.isBefore(DateUtils.dateOnly(DateTime.now()))
          ? DateUtils.dateOnly(DateTime.now())
          : current,
      firstDate: DateUtils.dateOnly(DateTime.now()),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (time == null || !mounted) return;
    final selected = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    setState(() {
      if (pickup) {
        _pickupTime = selected;
      } else {
        _returnTime = selected;
      }
      _advanceReceived = false;
      if (_vehicleId != null &&
          !widget.repository.canScheduleRental(
            _vehicleId!,
            _pickupTime,
            _returnTime,
          )) {
        _vehicleId = _firstAvailableVehicle()?.id;
      }
    });
  }

  String _dateTime(DateTime date) {
    final localizations = MaterialLocalizations.of(context);
    return '${localizations.formatMediumDate(date)} · ${TimeOfDay.fromDateTime(date).format(context)}';
  }

  int _days(DateTime start, DateTime end) =>
      end.difference(start).inDays.clamp(1, 365);

  Future<void> _register() async {
    if (!_form.currentState!.validate()) return;
    if (!_advanceReceived) {
      _snack(context, 'Confirm that the advance payment has been received.');
      return;
    }
    if (_paymentMethod == 'Online' &&
        widget.repository.company.walkInAccount.isEmpty &&
        widget.repository.company.walkInBankQr == null) {
      _snack(
        context,
        'Add the company bank account or QR in Account settings.',
      );
      return;
    }
    final vehicleId = _vehicleId;
    if (vehicleId == null) {
      _snack(context, 'No vehicle is available for these rental dates.');
      return;
    }
    if (_returnTime.isBefore(_pickupTime) ||
        _returnTime.isAtSameMomentAs(_pickupTime) ||
        _pickupTime.isBefore(DateTime.now())) {
      _snack(context, 'Choose a future pickup and a later return time.');
      return;
    }
    final booking = widget.repository.registerWalkIn(
      customer: _customer.text,
      phone: _phone.text,
      email: _email.text,
      vehicleId: vehicleId,
      pickup: _pickup.text.trim().isEmpty
          ? widget.repository.company.address
          : _pickup.text,
      dropoff: _dropoff.text.trim().isEmpty
          ? widget.repository.company.address
          : _dropoff.text,
      start: _pickupTime,
      end: _returnTime,
      withDriver: _withDriver,
      paymentMethod: _paymentMethod,
      advanceReceived: _advanceReceived,
      paymentReference: _paymentReference.text,
    );
    if (booking == null) {
      _snack(context, 'This vehicle is no longer available for those dates.');
      return;
    }
    if (!await widget.repository.flushPersistence()) {
      _snack(
        context,
        'Booking could not be saved. Check your connection and try again.',
      );
      return;
    }
    Navigator.of(context).pushReplacement<void, void>(
      MaterialPageRoute(
        builder: (_) =>
            RentalWalkInSlip(repository: widget.repository, booking: booking),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final type = Theme.of(context).textTheme;
    final vehicles = _availableVehicles();
    final selected = _vehicleId == null
        ? null
        : widget.repository.maybeVehicle(_vehicleId!);
    final days = _days(_pickupTime, _returnTime);
    final estimate = selected == null
        ? 0
        : selected.dailyRate * days + selected.deposit;
    final hasOnlineDetails =
        widget.repository.company.walkInAccount.isNotEmpty ||
        widget.repository.company.walkInBankQr != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Register walk-in rental')),
      body: Form(
        key: _form,
        onChanged: () {
          if (_advanceReceived) setState(() => _advanceReceived = false);
        },
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Card(
              color: colors.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: colors.onPrimaryContainer.withValues(
                        alpha: .1,
                      ),
                      foregroundColor: colors.onPrimaryContainer,
                      child: const Icon(Icons.person_add_alt_1_outlined),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'In-person customer',
                            style: type.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colors.onPrimaryContainer,
                            ),
                          ),
                          Text(
                            'Record the customer, vehicle, rental period and advance payment.',
                            style: type.bodySmall?.copyWith(
                              color: colors.onPrimaryContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            _RentalDetailSection(
              title: 'Customer details',
              subtitle: 'Enter the customer’s contact information.',
              icon: Icons.person_outline,
              children: [
                TextFormField(
                  controller: _customer,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Customer name',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  validator: _required,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Contact number',
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                  validator: _required,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email (optional)',
                    prefixIcon: Icon(Icons.mail_outline),
                  ),
                  validator: (value) {
                    final email = (value ?? '').trim();
                    return email.isEmpty ||
                            RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                .hasMatch(email)
                        ? null
                        : 'Enter a valid email';
                  },
                ),
              ],
            ),
            _RentalDetailSection(
              title: 'Vehicle & rental period',
              subtitle:
                  'Choose an available vehicle and confirm the rental dates.',
              icon: Icons.directions_car_outlined,
              children: [
                if (vehicles.isEmpty)
                  const _VehicleBookingEmptyState(
                    message: 'No vehicle is free for these dates. Change the rental period or check the fleet.',
                  ),
                DropdownButtonFormField<String>(
                  initialValue:
                      vehicles.any((vehicle) => vehicle.id == _vehicleId)
                      ? _vehicleId
                      : null,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Select available vehicle',
                    prefixIcon: Icon(Icons.directions_car_outlined),
                  ),
                  items: [
                    for (final vehicle in vehicles)
                      DropdownMenuItem(
                        value: vehicle.id,
                        child: Text(
                          '${vehicle.name} · ${vehicle.registration} · Rs ${_cash(vehicle.dailyRate)}/day',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: vehicles.isEmpty
                      ? null
                      : (value) => setState(() {
                          _vehicleId = value;
                          _advanceReceived = false;
                        }),
                  validator: (value) =>
                      value == null ? 'Select an available vehicle' : null,
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => _chooseDateTime(pickup: true),
                  icon: const Icon(Icons.login_rounded),
                  label: Text('Check-in · ${_dateTime(_pickupTime)}'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _chooseDateTime(pickup: false),
                  icon: const Icon(Icons.logout_rounded),
                  label: Text('Check-out · ${_dateTime(_returnTime)}'),
                ),
                TextFormField(
                  controller: _pickup,
                  decoration: InputDecoration(
                    labelText: 'Pickup location',
                    hintText: widget.repository.company.address,
                    prefixIcon: const Icon(Icons.location_on_outlined),
                  ),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _dropoff,
                  decoration: InputDecoration(
                    labelText: 'Return location',
                    hintText: widget.repository.company.address,
                    prefixIcon: const Icon(Icons.flag_outlined),
                  ),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Include a driver'),
                  value: _withDriver,
                  onChanged: (value) => setState(() {
                    _withDriver = value;
                    _advanceReceived = false;
                  }),
                ),
              ],
            ),
            _RentalDetailSection(
              title: 'Payment',
              subtitle:
                  'Record and verify the advance received for this rental.',
              icon: Icons.payments_outlined,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: _paymentMethod,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Payment method',
                    prefixIcon: Icon(Icons.account_balance_wallet_outlined),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                    DropdownMenuItem(value: 'Online', child: Text('Online')),
                  ],
                  onChanged: (value) => setState(() {
                    _paymentMethod = value ?? 'Cash';
                    _advanceReceived = false;
                  }),
                ),
                if (_paymentMethod == 'Online') ...[
                  const SizedBox(height: 10),
                  if (widget.repository.company.walkInBankQr case final qr?)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(SafarCorners.control),
                      child: SafarPhoto(
                        qr,
                        height: 150,
                        fit: BoxFit.contain,
                        semanticLabel: 'Company bank payment QR',
                      ),
                    ),
                  if (widget.repository.company.walkInAccount.isNotEmpty)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.account_balance_outlined),
                      title: const Text('Company bank account / IBAN'),
                      subtitle: SelectableText(
                        widget.repository.company.walkInAccount,
                      ),
                    ),
                  if (!hasOnlineDetails)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Add the company bank QR or account in Account settings before accepting online advances.',
                          style: type.bodySmall?.copyWith(color: colors.error),
                        ),
                        TextButton.icon(
                          onPressed: () => _push(
                            context,
                            RentalSettingsScreen(repository: widget.repository),
                          ),
                          icon: const Icon(Icons.settings_outlined),
                          label: const Text('Open Account settings'),
                        ),
                      ],
                    ),
                  TextFormField(
                    controller: _paymentReference,
                    decoration: const InputDecoration(
                      labelText: 'Transfer reference',
                    ),
                    validator: (value) =>
                        _paymentMethod == 'Online' &&
                            (value ?? '').trim().isEmpty
                        ? 'Enter the transfer reference'
                        : null,
                  ),
                ],
                const SizedBox(height: 10),
                Card.outlined(
                  color: colors.surfaceContainerLow,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        _paymentSummaryRow(
                          context,
                          'Rental · $days day${days == 1 ? '' : 's'}',
                          selected == null ? 0 : selected.dailyRate * days,
                        ),
                        if (selected != null)
                          _paymentSummaryRow(
                            context,
                            'Security deposit',
                            selected.deposit,
                          ),
                        const Divider(height: 20),
                        _paymentSummaryRow(
                          context,
                          'Advance due',
                          estimate,
                          strong: true,
                        ),
                      ],
                    ),
                  ),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _advanceReceived,
                  onChanged: (value) =>
                      setState(() => _advanceReceived = value ?? false),
                  title: const Text('Advance payment received / verified'),
                  subtitle: Text(
                    _paymentMethod == 'Cash'
                        ? 'Confirm the cash advance was received.'
                        : 'Confirm the transfer against the displayed bank details.',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _register,
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Register walk-in booking'),
            ),
          ],
        ),
      ),
    );
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Required field' : null;
}

class RentalWalkInSlip extends StatefulWidget {
  const RentalWalkInSlip({
    super.key,
    required this.repository,
    required this.booking,
  });

  final RentalCompanyRepository repository;
  final RentalBooking booking;

  @override
  State<RentalWalkInSlip> createState() => _RentalWalkInSlipState();
}

class _RentalWalkInSlipState extends State<RentalWalkInSlip> {
  static const _downloadChannel = SafarMethodChannel('safar/rental_slip');
  bool _downloading = false;

  String _dateTime(DateTime value) =>
      '${_shortDate(value)} ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';

  Future<void> _download(RentalVehicle vehicle) async {
    if (_downloading) return;
    setState(() => _downloading = true);
    try {
      final qrData = await QrPainter(
        data: 'SAFAR-RENTAL:${widget.booking.id}',
        version: QrVersions.auto,
        gapless: true,
        eyeStyle: const QrEyeStyle(color: Colors.black),
        dataModuleStyle: const QrDataModuleStyle(color: Colors.black),
      ).toImageData(240, format: ui.ImageByteFormat.png);
      final path = await _downloadChannel.invokeMethod<String>('downloadPdf', {
        'company': widget.repository.company.name,
        'companyPhone': widget.repository.company.phone,
        'bookingId': widget.booking.id,
        'customer': widget.booking.customer,
        'phone': widget.booking.phone,
        'vehicle': vehicle.name,
        'make': vehicle.make,
        'model': vehicle.model,
        'registration': vehicle.registration,
        'pickupDate': _dateTime(widget.booking.start),
        'returnDate': _dateTime(widget.booking.end),
        'pickup': widget.booking.pickup,
        'dropoff': widget.booking.dropoff,
        'days': widget.booking.days,
        'dailyRate': vehicle.dailyRate,
        'rentalTotal': vehicle.dailyRate * widget.booking.days,
        'deposit': vehicle.deposit,
        'grandTotal':
            vehicle.dailyRate * widget.booking.days +
            vehicle.deposit +
            widget.booking.extraCharges,
        'paymentMethod': widget.booking.paymentMethod,
        'withDriver': widget.booking.withDriver,
        if (qrData != null)
          'qrPng': qrData.buffer.asUint8List(
            qrData.offsetInBytes,
            qrData.lengthInBytes,
          ),
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Booking slip saved to Downloads${path == null || path.isEmpty ? '' : ': $path'}',
          ),
        ),
      );
    } on PlatformException catch (error) {
      if (mounted)
        _showDownloadError(
          error.message ?? 'Could not create the booking slip.',
        );
    } on MissingPluginException {
      if (mounted)
        _showDownloadError('PDF download is unavailable on this platform.');
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  void _showDownloadError(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) {
    final booking = widget.booking;
    final vehicle = widget.repository.maybeVehicle(booking.vehicleId);
    final colors = Theme.of(context).colorScheme;
    final type = Theme.of(context).textTheme;
    if (vehicle == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Booking slip')),
        body: const Center(
          child: Text('The booked vehicle could not be found.'),
        ),
      );
    }
    final rentalTotal = vehicle.dailyRate * booking.days;
    final total = rentalTotal + vehicle.deposit + booking.extraCharges;
    return Scaffold(
      appBar: AppBar(title: const Text('Booking slip')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 112),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                colors: [colors.primary, colors.primary.withValues(alpha: .78)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.directions_car_filled_outlined,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        widget.repository.company.name,
                        style: type.titleMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.verified_rounded,
                      color: Colors.white70,
                      size: 19,
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Text(
                  'WALK-IN RENTAL',
                  style: type.labelMedium?.copyWith(
                    color: Colors.white70,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Booking slip',
                  style: type.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Booking ID  ${booking.id}',
                  style: type.bodyMedium?.copyWith(color: Colors.white),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _walkInSlipSection(context, 'Customer', Icons.person_outline, [
            _walkInSlipRow(context, 'Name', booking.customer),
            _walkInSlipRow(context, 'Contact', booking.phone),
          ]),
          _walkInSlipSection(
            context,
            'Vehicle',
            Icons.directions_car_outlined,
            [
              _walkInSlipRow(context, 'Vehicle name', vehicle.name),
              _walkInSlipRow(
                context,
                'Make / model',
                '${vehicle.make} ${vehicle.model} (${vehicle.year})',
              ),
              _walkInSlipRow(context, 'Registration', vehicle.registration),
              _walkInSlipRow(
                context,
                'Driver',
                booking.withDriver ? 'Included' : 'Self drive',
              ),
            ],
          ),
          _walkInSlipSection(
            context,
            'Handover & return',
            Icons.schedule_rounded,
            [
              _walkInSlipRow(context, 'Handover', _dateTime(booking.start)),
              _walkInSlipRow(context, 'Pickup point', booking.pickup),
              _walkInSlipRow(context, 'Return', _dateTime(booking.end)),
              _walkInSlipRow(context, 'Return point', booking.dropoff),
              _walkInSlipRow(
                context,
                'Rental duration',
                '${booking.days} day${booking.days == 1 ? '' : 's'}',
              ),
            ],
          ),
          _walkInSlipSection(
            context,
            'Payment summary',
            Icons.receipt_long_outlined,
            [
              _walkInSlipRow(
                context,
                'Rent per day',
                'Rs ${_cash(vehicle.dailyRate)}',
              ),
              _walkInSlipRow(
                context,
                'Rental (${booking.days} days)',
                'Rs ${_cash(rentalTotal)}',
              ),
              _walkInSlipRow(
                context,
                'Security deposit',
                'Rs ${_cash(vehicle.deposit)}',
              ),
              if (booking.extraCharges > 0)
                _walkInSlipRow(
                  context,
                  'Additional charges',
                  'Rs ${_cash(booking.extraCharges)}',
                ),
              const Divider(height: 18),
              _walkInSlipRow(
                context,
                'Grand total',
                'Rs ${_cash(total)}',
                strong: true,
              ),
              _walkInSlipRow(
                context,
                'Payment',
                '${booking.paymentMethod} · Advance received',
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
                    data: 'SAFAR-RENTAL:${booking.id}',
                    size: 184,
                    backgroundColor: Colors.white,
                    semanticsLabel: 'Rental booking QR code ${booking.id}',
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Scan this code to look up and verify the rental booking.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Thank you for choosing ${widget.repository.company.name}. Please keep this slip for your records.',
            style: type.bodySmall?.copyWith(color: colors.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: FilledButton.icon(
          onPressed: _downloading ? null : () => _download(vehicle),
          icon: _downloading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.download_rounded),
          label: Text(
            _downloading ? 'Preparing PDF…' : 'Download booking slip',
          ),
        ),
      ),
    );
  }
}

Widget _walkInSlipSection(
  BuildContext context,
  String title,
  IconData icon,
  List<Widget> children,
) {
  final colors = Theme.of(context).colorScheme;
  return Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: colors.primary, size: 20),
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
}

Widget _walkInSlipRow(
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

Widget _paymentSummaryRow(
  BuildContext context,
  String label,
  int amount, {
  bool strong = false,
}) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 3),
  child: Row(
    children: [
      Expanded(
        child: Text(
          label,
          style: strong ? Theme.of(context).textTheme.titleMedium : null,
        ),
      ),
      Text(
        'Rs ${_cash(amount)}',
        style: strong
            ? Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w800,
              )
            : null,
      ),
    ],
  ),
);

class RentalSettingsScreen extends StatefulWidget {
  const RentalSettingsScreen({
    super.key,
    required this.repository,
    this.appearance = ThemeMode.system,
    this.onAppearanceChanged,
  });
  final RentalCompanyRepository repository;
  final ThemeMode appearance;
  final ValueChanged<ThemeMode>? onAppearanceChanged;

  @override
  State<RentalSettingsScreen> createState() => _RentalSettingsScreenState();
}

class _RentalSettingsScreenState extends State<RentalSettingsScreen> {
  final _ownerForm = GlobalKey<FormState>();
  late final _ownerName = TextEditingController(
    text: widget.repository.company.ownerName,
  );
  late final _ownerEmail = TextEditingController(
    text: widget.repository.company.ownerEmail,
  );
  late final _ownerPhone = TextEditingController(
    text: widget.repository.company.ownerPhone,
  );
  late final _paymentAccount = TextEditingController(
    text: widget.repository.company.walkInAccount,
  );
  late ThemeMode _appearance = widget.appearance;
  late String? _bankQr = widget.repository.company.walkInBankQr;
  bool _pickingQr = false;
  bool _requests = true, _reminders = true, _campaigns = false, _driver = true;

  @override
  void dispose() {
    _ownerName.dispose();
    _ownerEmail.dispose();
    _ownerPhone.dispose();
    _paymentAccount.dispose();
    super.dispose();
  }

  Future<void> _pickBankQr() async {
    setState(() => _pickingQr = true);
    try {
      final path = await const SafarMethodChannel('safar/room_photos')
          .invokeMethod<String>('pickRoomPhoto');
      if (mounted && path != null) setState(() => _bankQr = path);
    } on PlatformException {
      if (mounted) _snack(context, 'Could not open the photo picker.');
    } on MissingPluginException {
      if (mounted) _snack(context, 'Photo selection is available on Android.');
    } finally {
      if (mounted) setState(() => _pickingQr = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Account settings')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card.outlined(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _ownerForm,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Owner account',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text(widget.repository.company.name),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _ownerName,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Display name',
                    ),
                    validator: _required,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _ownerPhone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Contact number',
                    ),
                    validator: _required,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _ownerEmail,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Contact email',
                    ),
                    validator: (value) {
                      final email = (value ?? '').trim();
                      return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                              .hasMatch(email)
                          ? null
                          : 'Enter a valid email';
                    },
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () async {
                      if (!_ownerForm.currentState!.validate()) return;
                      widget.repository.updateOwnerAccount(
                        name: _ownerName.text,
                        email: _ownerEmail.text,
                        phone: _ownerPhone.text,
                      );
                      if (!await widget.repository.flushPersistence()) {
                        _snack(
                          context,
                          'Account settings could not be saved. Check your connection and try again.',
                        );
                        return;
                      }
                      FocusScope.of(context).unfocus();
                      _snack(context, 'Account settings saved');
                    },
                    child: const Text('Save Account'),
                  ),
                ],
              ),
            ),
          ),
        ),
        Card.outlined(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: DropdownButtonFormField<ThemeMode>(
              initialValue: _appearance,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Appearance',
                prefixIcon: Icon(Icons.palette_outlined),
              ),
              items: const [
                DropdownMenuItem(
                  value: ThemeMode.system,
                  child: Text('Use device setting'),
                ),
                DropdownMenuItem(value: ThemeMode.light, child: Text('Light')),
                DropdownMenuItem(value: ThemeMode.dark, child: Text('Dark')),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() => _appearance = value);
                widget.onAppearanceChanged?.call(value);
              },
            ),
          ),
        ),
        Card.outlined(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Walk-in online payments',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 6),
                const Text(
                  'Add the company bank details used to verify advance payments for in-person rentals.',
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _paymentAccount,
                  decoration: const InputDecoration(
                    labelText: 'Bank account or IBAN (optional)',
                  ),
                ),
                if (_bankQr case final qr?)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: SafarPhoto(
                      qr,
                      height: 140,
                      fit: BoxFit.contain,
                      semanticLabel: 'Bank payment QR',
                    ),
                  ),
                OutlinedButton.icon(
                  onPressed: _pickingQr ? null : _pickBankQr,
                  icon: const Icon(Icons.qr_code_2),
                  label: const Text('Upload bank-issued QR'),
                ),
                if (_bankQr != null)
                  TextButton(
                    onPressed: _pickingQr
                        ? null
                        : () => setState(() => _bankQr = null),
                    child: const Text('Remove QR'),
                  ),
                FilledButton(
                  onPressed: _pickingQr
                      ? null
                      : () async {
                          widget.repository.saveWalkInPaymentDetails(
                            _paymentAccount.text,
                            _bankQr,
                          );
                          if (!await widget.repository.flushPersistence()) {
                            _snack(
                              context,
                              'Payment details could not be saved. Check your connection and try again.',
                            );
                            return;
                          }
                          if (mounted) {
                            setState(
                              () => _bankQr =
                                  widget.repository.company.walkInBankQr,
                            );
                          }
                          FocusScope.of(context).unfocus();
                          _snack(context, 'Walk-in payment details saved');
                        },
                  child: const Text('Save payment details'),
                ),
              ],
            ),
          ),
        ),
        Card.outlined(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                title: Text(
                  'Notification preferences',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              SwitchListTile(
                title: const Text('Booking requests'),
                value: _requests,
                onChanged: (value) => setState(() => _requests = value),
              ),
              SwitchListTile(
                title: const Text('Pickup & return reminders'),
                value: _reminders,
                onChanged: (value) => setState(() => _reminders = value),
              ),
              SwitchListTile(
                title: const Text('Campaign updates'),
                value: _campaigns,
                onChanged: (value) => setState(() => _campaigns = value),
              ),
            ],
          ),
        ),
        Card.outlined(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                title: Text(
                  'Booking preferences',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              SwitchListTile(
                title: const Text('Offer driver service by default'),
                value: _driver,
                onChanged: (value) => setState(() => _driver = value),
              ),
              ListTile(
                leading: const Icon(Icons.location_on_outlined),
                title: const Text('Default pickup location'),
                subtitle: Text(widget.repository.company.address),
              ),
              ListTile(
                leading: const Icon(Icons.policy_outlined),
                title: const Text('Rental terms'),
                subtitle: const Text('Review customer-facing policies'),
                onTap: () => _snack(
                  context,
                  'Sample rental policies are shown on the company profile.',
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Required' : null;
}

Widget _sectionTitle(BuildContext context, String title) => Padding(
  padding: const EdgeInsets.fromLTRB(0, 18, 0, 8),
  child: Text(title, style: Theme.of(context).textTheme.titleLarge),
);
Widget _detailRow(
  BuildContext context,
  IconData icon,
  String label,
  String value, {
  bool strong = false,
}) => ListTile(
  dense: true,
  leading: Icon(icon, size: 19),
  title: Text(label, style: Theme.of(context).textTheme.bodySmall),
  trailing: SizedBox(
    width: MediaQuery.sizeOf(context).width * .54,
    child: Text(
      value,
      textAlign: TextAlign.end,
      overflow: TextOverflow.ellipsis,
      maxLines: 2,
      style: strong
          ? Theme.of(context).textTheme.titleMedium
          : Theme.of(context).textTheme.bodyMedium,
    ),
  ),
);
Widget _pill(BuildContext context, String label, Color color) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
  decoration: BoxDecoration(
    color: color.withValues(alpha: .12),
    borderRadius: BorderRadius.circular(20),
  ),
  child: Text(
    label,
    style: Theme.of(context).textTheme.labelSmall
        ?.copyWith(color: color, fontWeight: FontWeight.w700),
  ),
);
void _snack(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
Future<void> _confirm(
  BuildContext context,
  String title,
  String message,
  Future<void> Function() action,
) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Keep'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Confirm'),
        ),
      ],
    ),
  );
  if (ok == true && context.mounted) await action();
}
