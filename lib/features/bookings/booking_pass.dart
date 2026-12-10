import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'booking_model.dart';

Future<void> showBookingPass(BuildContext context, DemoBooking booking) async {
  if (!booking.hasDemoTicket) return;
  await Navigator.of(context).push<void>(
    MaterialPageRoute(builder: (context) => _BookingPass(booking: booking)),
  );
}

class _BookingPass extends StatelessWidget {
  const _BookingPass({required this.booking});
  final DemoBooking booking;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final details = booking.details!;
    return Scaffold(
      appBar: AppBar(title: const Text('Booking Pass')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card.outlined(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Safar AI', style: theme.textTheme.titleLarge),
                  Text(
                    'Demo guest house pass',
                    style: theme.textTheme.labelMedium,
                  ),
                  const Divider(height: 24),
                  Text(booking.service, style: theme.textTheme.titleMedium),
                  Text(details.traveler),
                  Text('${details.option} · ${details.inventoryUnits} room(s)'),
                  Text(booking.summary(MaterialLocalizations.of(context))),
                  Text('Demo amount paid: PKR ${booking.total}'),
                  const SizedBox(height: 16),
                  if (booking.status != DemoBookingStatus.confirmed)
                    const Chip(label: Text('Used for check-in')),
                  Center(
                    child: QrImageView(
                      data: booking.ticketPayload,
                      size: 184,
                      backgroundColor: Colors.white,
                      semanticsLabel: 'Demo booking QR code',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Center(
                    child: SelectableText(
                      booking.reference,
                      textAlign: TextAlign.center,
                    ),
                  ),
                  Center(
                    child: TextButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: booking.reference),
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Booking reference copied'),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.copy_outlined),
                      label: const Text('Copy reference'),
                    ),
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
