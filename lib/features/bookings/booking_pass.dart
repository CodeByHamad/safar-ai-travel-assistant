import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/platform/safar_method_channel.dart';
import 'booking_model.dart';
import '../../core/platform/receipt_pdf.dart';

typedef _ReceiptGroup = ({
  String title,
  IconData icon,
  List<(String, String)> rows,
});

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
  List<_ReceiptGroup> _sections(BuildContext context) {
    final b = widget.booking;
    final d = b.details!;
    final format = MaterialLocalizations.of(context);
    String date(DateTime value) =>
        '${format.formatMediumDate(value)} ${TimeOfDay.fromDateTime(value).format(context)}';
    String money(int value) => 'PKR ${format.formatDecimal(value)}';
    final car = d.service.kind == ReservationKind.car;
    final tour = d.service.kind == ReservationKind.tour;
    return [
      (
        title: 'Customer',
        icon: Icons.person_outline,
        rows: [
          ('Guest Name', d.traveler),
          ('Phone', b.guestPhone ?? d.travelerPhone),
        ],
      ),
      (
        title: car
            ? 'Vehicle'
            : tour
            ? 'Trip Details'
            : 'Stay Details',
        icon: car
            ? Icons.directions_car_outlined
            : tour
            ? Icons.luggage_outlined
            : Icons.bed_outlined,
        rows: [
          ('Service', b.service),
          ('Provider', d.service.provider),
          ('Location', d.service.location),
          ('Booking Option', d.option),
          if (b.assignedRoomNumbers.isNotEmpty)
            ('Room Number', b.assignedRoomNumbers.join(', ')),
          for (final (index, specification) in d.specifications.indexed)
            if (specification.trim().isNotEmpty)
              ('Detail ${index + 1}', specification),
        ],
      ),
      (
        title: car
            ? 'Handover & Return'
            : tour
            ? 'Departure & Return'
            : 'Check-in & Check-out',
        icon: Icons.schedule_rounded,
        rows: [
          (
            car
                ? 'Pickup'
                : tour
                ? 'Departure'
                : 'Check-in',
            date(b.dates.start),
          ),
          (car || tour ? 'Return' : 'Check-out', date(b.dates.end)),
          ('Quantity', '${b.quantity} ${b.unit}'),
        ],
      ),
      (
        title: 'Payment Summary',
        icon: Icons.receipt_long_outlined,
        rows: [
          ('Unit Price', money(b.unitPrice)),
          ('Subtotal', money(b.unitPrice * b.quantity)),
          if (b.discount > 0) ('Discount', money(b.discount)),
          if (b.additionalCharges > 0)
            ('Additional Charges', money(b.additionalCharges)),
          ('Total Paid', money(b.total)),
          ('Status', b.status.label),
          if (b.paidAt != null) ('Payment Confirmed', date(b.paidAt!)),
          if (b.paymentReference?.isNotEmpty == true)
            ('Payment Reference', b.paymentReference!),
        ],
      ),
      if (d.guideName.isNotEmpty || d.requests.isNotEmpty)
        (
          title: 'Additional Information',
          icon: Icons.notes_rounded,
          rows: [
            if (d.guideName.isNotEmpty) ('Tour Guide', d.guideName),
            if (d.requests.isNotEmpty) ('Special Requests', d.requests),
          ],
        ),
    ];
  }

  Future<void> _download() async {
    if (_downloading || !widget.booking.hasDemoTicket) return;
    final groups = _sections(context);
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
      final payload = <String, dynamic>{
        'bookingId': widget.booking.reference,
        'provider': widget.booking.details!.service.provider,
        'subtitle': 'ONLINE BOOKING',
        'sections': [
          for (final group in groups)
            {
              'title': group.title,
              'rows': [
                for (final row in group.rows)
                  {'label': row.$1, 'value': row.$2},
              ],
            },
        ],
        'rows': [
          {'label': 'Booking Reference', 'value': widget.booking.reference},
          for (final group in groups)
            for (final row in group.rows) {'label': row.$1, 'value': row.$2},
        ],
        'qrPng': png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
      };
      payload['pdfBytes'] = await buildReceiptPdf(payload);
      final saved = await const SafarMethodChannel('safar/rental_slip')
          .invokeMethod<String>('downloadTravelerPdf', payload);
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Booking slip saved to Downloads/Safar (${saved ?? 'PDF'}).',
            ),
          ),
        );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'The booking slip could not be downloaded. Please retry.',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final booking = widget.booking;
    final theme = Theme.of(context);
    if (!booking.hasDemoTicket)
      return Scaffold(
        appBar: AppBar(title: const Text('Booking Slip')),
        body: const Center(
          child: Text('This booking is not eligible for a booking slip.'),
        ),
      );
    final icon = switch (booking.details!.service.kind) {
      ReservationKind.car => Icons.directions_car_outlined,
      ReservationKind.tour => Icons.explore_outlined,
      ReservationKind.stay => Icons.bed_outlined,
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Booking Slip')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: LinearGradient(
                    colors: [
                      theme.colorScheme.primary,
                      theme.colorScheme.primary.withValues(alpha: .78),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(icon, color: Colors.white),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            booking.details!.service.provider,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'ONLINE BOOKING',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: Colors.white70,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Booking receipt',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SelectableText(
                      'Booking ID  ${booking.reference}',
                      style: const TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              for (final group in _sections(context))
                _receiptSection(context, group),
              Card.outlined(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.qr_code_2_rounded,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Booking QR Code',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      QrImageView(
                        data: booking.ticketPayload,
                        size: 184,
                        backgroundColor: Colors.white,
                        semanticsLabel:
                            'QR code for booking ${booking.reference}',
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
              const SizedBox(height: 14),
              Text(
                'Thank you for choosing ${booking.details!.service.provider}. Keep this receipt for your records.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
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

Widget _receiptSection(BuildContext context, _ReceiptGroup group) {
  final theme = Theme.of(context);
  return Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(group.icon, color: theme.colorScheme.primary, size: 20),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  group.title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final row in group.rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 4,
                    child: Text(
                      row.$1,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 5,
                    child: SelectableText(
                      row.$2,
                      textAlign: TextAlign.end,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: row.$1 == 'Total Paid'
                            ? FontWeight.w800
                            : FontWeight.w600,
                        color: row.$1 == 'Total Paid'
                            ? theme.colorScheme.primary
                            : null,
                      ),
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
