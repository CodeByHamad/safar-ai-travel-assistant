import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'booking_model.dart';

Future<bool?> confirmBookingCancellation(
  BuildContext context,
  DemoBooking booking,
) => showDialog<bool>(
  context: context,
  builder: (context) => AlertDialog(
    title: const Text('Cancel booking?'),
    content: Text(
      '${booking.reference}\n${booking.details?.service.policy ?? ''}'
      '${booking.paidAt == null ? '' : '\n\nThis demo records the cancellation without issuing a refund.'}',
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Keep booking'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, true),
        child: const Text('Cancel booking'),
      ),
    ],
  ),
);

class StayExtensionSlips extends StatelessWidget {
  const StayExtensionSlips({super.key, required this.booking});
  final DemoBooking booking;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final slip in booking.extensions)
        TextButton.icon(
          onPressed: () => showStayExtensionSlip(context, booking, slip),
          icon: const Icon(Icons.receipt_long_outlined),
          label: Text(
            'Extension fee slip ${booking.extensions.indexOf(slip) + 1}',
          ),
        ),
    ],
  );
}

void showStayExtensionSlip(
  BuildContext context,
  DemoBooking booking,
  StayExtension slip,
) {
  final dates = MaterialLocalizations.of(context);
  final endTime = TimeOfDay.fromDateTime(slip.dates.end).format(context);
  final amount = slip.nights * slip.rooms * slip.nightlyRate;
  final details =
      '${slip.reference}\n${booking.service}\n'
      '${booking.details!.traveler} · ${booking.details!.option}\n'
      '${dates.formatMediumDate(slip.dates.start)} – ${dates.formatMediumDate(slip.dates.end)}\n'
      'New checkout: ${dates.formatMediumDate(slip.dates.end)} at $endTime\n\n'
      '${slip.rooms} room(s) × ${slip.nights} extra night(s) × PKR ${slip.nightlyRate}\n'
      'Extra stay fee: PKR $amount\nPayment due at the property';
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: const Text('Extension fee slip'),
      content: SelectableText(details),
      actions: [
        TextButton(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: details));
            Navigator.pop(context);
          },
          child: const Text('Copy slip'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Done'),
        ),
      ],
    ),
  );
}
