import '../../core/platform/safar_method_channel.dart';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'booking_model.dart';

Future<void> showBookingPass(BuildContext context, DemoBooking booking) async {
  if (!booking.hasDemoTicket) return;
  await Navigator.of(context).push<void>(
    MaterialPageRoute(builder: (_) => _BookingPass(booking: booking)),
  );
}

class _BookingPass extends StatefulWidget {
  const _BookingPass({required this.booking});
  final DemoBooking booking;
  @override
  State<_BookingPass> createState() => _BookingPassState();
}

class _BookingPassState extends State<_BookingPass> {
  bool _downloading = false;

  List<(String, String)> _rows(BuildContext context) {
    final booking = widget.booking;
    final d = booking.details!;
    final format = MaterialLocalizations.of(context);
    String date(DateTime value) =>
        '${format.formatMediumDate(value)} ${TimeOfDay.fromDateTime(value).format(context)}';
    final car = d.service.kind == ReservationKind.car;
    return [
      ('Booking Reference', booking.reference),
      ('Provider', d.service.provider),
      ('Service', booking.service),
      ('Guest Name', d.traveler),
      ('Phone', booking.guestPhone ?? d.travelerPhone),
      ('Location', d.service.location),
      ('Booking Option', d.option),
      (car ? 'Pickup' : 'Check-in', date(booking.dates.start)),
      (car ? 'Return' : 'Check-out', date(booking.dates.end)),
      ('Quantity', '${booking.quantity} ${booking.unit}'),
      ('Unit Price', 'PKR ${format.formatDecimal(booking.unitPrice)}'),
      if (booking.discount > 0)
        ('Discount', 'PKR ${format.formatDecimal(booking.discount)}'),
      if (booking.additionalCharges > 0)
        (
          'Additional Charges',
          'PKR ${format.formatDecimal(booking.additionalCharges)}',
        ),
      ('Total Paid', 'PKR ${format.formatDecimal(booking.total)}'),
      if (booking.paidAt != null) ('Payment Confirmed', date(booking.paidAt!)),
      if (booking.paymentReference?.isNotEmpty == true)
        ('Payment Reference', booking.paymentReference!),
      if (d.guideName.isNotEmpty) ('Tour Guide', d.guideName),
      if (d.requests.isNotEmpty) ('Special Requests', d.requests),
      for (final (index, specification) in d.specifications.indexed)
        if (specification.trim().isNotEmpty)
          ('Detail ${index + 1}', specification),
    ];
  }

  Future<void> _download() async {
    if (_downloading || !widget.booking.hasDemoTicket) return;
    final rows = _rows(context);
    setState(() => _downloading = true);
    try {
      final png = await QrPainter(
        data: widget.booking.ticketPayload,
        version: QrVersions.auto,
        gapless: true,
        eyeStyle: const QrEyeStyle(color: Colors.black),
        dataModuleStyle: const QrDataModuleStyle(color: Colors.black),
      ).toImageData(300, format: ui.ImageByteFormat.png);
      if (png == null) throw StateError('Booking QR generation failed.');
      final saved = await const SafarMethodChannel('safar/rental_slip')
          .invokeMethod<String>('downloadTravelerPdf', {
            'bookingId': widget.booking.reference,
            'provider': widget.booking.details!.service.provider,
            'rows': [
              for (final row in rows) {'label': row.$1, 'value': row.$2},
            ],
            'qrPng': png.buffer.asUint8List(
              png.offsetInBytes,
              png.lengthInBytes,
            ),
          });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Booking slip saved to Downloads/Safar (${saved ?? 'PDF'}).',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'The booking slip could not be downloaded. Please retry.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final booking = widget.booking;
    final theme = Theme.of(context);
    if (!booking.hasDemoTicket) {
      return Scaffold(
        appBar: AppBar(title: const Text('Booking Slip')),
        body: const Center(
          child: Text('This booking is not eligible for a booking slip.'),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Booking Slip')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card.outlined(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Safar',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    booking.status.label,
                    style: theme.textTheme.titleMedium,
                  ),
                  const Divider(height: 28),
                  Center(
                    child: QrImageView(
                      data: booking.ticketPayload,
                      size: 200,
                      backgroundColor: Colors.white,
                      semanticsLabel:
                          'QR code for booking ${booking.reference}',
                    ),
                  ),
                  SelectableText(
                    booking.reference,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  for (final row in _rows(context))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            row.$1,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          SelectableText(
                            row.$2,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: FilledButton.icon(
          onPressed: _downloading ? null : _download,
          icon: const Icon(Icons.download_outlined),
          label: Text(
            _downloading ? 'Preparing PDF…' : 'Download Booking Slip',
          ),
        ),
      ),
    );
  }
}
