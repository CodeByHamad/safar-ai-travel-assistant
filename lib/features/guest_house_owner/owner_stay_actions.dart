import 'package:flutter/material.dart';

import '../bookings/booking_model.dart';
import '../bookings/stay_booking_actions.dart';
import 'owner_demo_data.dart';

class OwnerStayActions extends StatelessWidget {
  const OwnerStayActions({
    super.key,
    required this.booking,
    required this.property,
    required this.repository,
  });
  final DemoBooking booking;
  final DemoProperty property;
  final DemoBookingRepository repository;

  Future<void> _extend(BuildContext context) async {
    final checkout = booking.dates.end;
    final form = GlobalKey<FormState>();
    var nights = 1;
    final extra = await showDialog<int>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          final rooms = booking.details!.inventoryUnits;
          final valid = nights >= 1 && nights <= 365;
          final newCheckout = valid ? booking.extensionDates(nights).end : null;
          return AlertDialog(
            scrollable: true,
            title: const Text('Extend stay'),
            content: Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFormField(
                    initialValue: '1',
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Extra nights',
                    ),
                    onChanged: (value) => setState(
                      () => nights = int.tryParse(value.trim()) ?? 0,
                    ),
                    validator: (_) => valid ? null : 'Enter 1 to 365 nights',
                  ),
                  if (newCheckout != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      'New checkout: ${MaterialLocalizations.of(context).formatMediumDate(newCheckout)} at ${TimeOfDay.fromDateTime(newCheckout).format(context)}',
                    ),
                    Text('PKR ${booking.unitPrice} per room per extra night'),
                    Text(
                      'Extra stay fee: PKR ${nights * rooms * booking.unitPrice}',
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Keep checkout'),
              ),
              FilledButton(
                onPressed: () {
                  if (form.currentState!.validate()) {
                    Navigator.pop(context, nights);
                  }
                },
                child: const Text('Confirm extension'),
              ),
            ],
          );
        },
      ),
    );
    if (!context.mounted || extra == null) return;
    final room = property.roomFor(booking);
    final otherBookings = property
        .bookings(repository)
        .where((item) => !identical(item, booking));
    StayExtension? slip;
    try {
      slip = await repository.extendStayPersisted(
        booking,
        nights: extra,
        expectedCheckout: checkout,
        hasAvailability: (period) =>
            property.ownsBooking(booking) &&
            room != null &&
            property.roomNumbersAvailable(
              room,
              property.roomNumbersFor(booking),
              otherBookings,
              period,
              DateTime.now(),
            ) &&
            property.availableForStay(
                  room,
                  otherBookings,
                  period,
                  DateTime.now(),
                ) >=
                booking.details!.inventoryUnits,
      );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save the extension. Try again.'),
          ),
        );
      }
      return;
    }
    if (!context.mounted) return;
    if (slip != null) {
      showStayExtensionSlip(context, booking, slip);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not extend this stay. Check the booking status, checkout date, and room availability.',
          ),
        ),
      );
    }
  }

  Future<void> _confirm(BuildContext context, {required bool checkout}) async {
    final form = GlobalKey<FormState>();
    var charge = '';
    final format = MaterialLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(checkout ? 'Check out guest?' : 'Check in guest?'),
        content: Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${booking.details!.traveler} · ${booking.details!.option}'),
              Text(booking.reference),
              Text(
                '${booking.details!.inventoryUnits} room(s) · Demo paid PKR ${booking.total}',
              ),
              if (checkout) ...[
                Text(
                  'Checked in: ${format.formatMediumDate(booking.checkedInAt!)}',
                ),
                Text(
                  'Scheduled checkout: ${format.formatMediumDate(booking.dates.end)}',
                ),
                Text(
                  'Stay so far: ${DateTime.now().difference(booking.checkedInAt!).inHours} hours',
                ),
                TextFormField(
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Approved extra charges (PKR)',
                  ),
                  onChanged: (value) => charge = value.trim(),
                  validator: (_) {
                    final value = int.tryParse(charge);
                    return charge.isEmpty ||
                            (value != null && value >= 0 && value <= 1000000)
                        ? null
                        : 'Enter a valid amount';
                  },
                ),
              ] else
                Text(
                  'Scheduled arrival: ${format.formatMediumDate(booking.dates.start)}',
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(context, true);
            },
            child: Text(checkout ? 'Confirm Checkout' : 'Confirm Check-in'),
          ),
        ],
      ),
    );
    if (!context.mounted || confirmed != true) return;
    final now = DateTime.now();
    var changed = false;
    try {
      changed = checkout
          ? await repository.checkOutPersisted(
              booking,
              belongsToProperty: property.ownsBooking,
              charges: int.tryParse(charge) ?? 0,
              at: now,
            )
          : await repository.checkInPersisted(
              booking,
              belongsToProperty: property.ownsBooking,
              hasCapacity: () => property.canCheckIn(booking, repository, now),
              at: now,
            );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save the stay update. Try again.'),
          ),
        );
      }
      return;
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          !changed
              ? 'Could not update the booking. Check its status, dates, and room capacity.'
              : checkout
              ? 'Guest checked out. The room was released.'
              : 'Guest checked in.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (booking.status == DemoBookingStatus.ongoing &&
        booking.checkedInAt != null) {
      return Wrap(
        spacing: 8,
        children: [
          FilledButton.icon(
            onPressed: () => _confirm(context, checkout: true),
            icon: const Icon(Icons.logout),
            label: const Text('Check Out'),
          ),
          OutlinedButton.icon(
            onPressed: () => _extend(context),
            icon: const Icon(Icons.more_time),
            label: const Text('Extend stay'),
          ),
        ],
      );
    }
    if (booking.status != DemoBookingStatus.confirmed) {
      return const SizedBox.shrink();
    }
    if (booking.paidAt != null) {
      return Wrap(
        spacing: 8,
        children: [
          FilledButton.icon(
            onPressed: () => _confirm(context, checkout: false),
            icon: const Icon(Icons.login),
            label: const Text('Check In'),
          ),
          if (booking.canCancelAt(DateTime.now()))
            TextButton(
              onPressed: () async {
                final confirmed = await confirmBookingCancellation(
                  context,
                  booking,
                );
                if (context.mounted &&
                    confirmed == true &&
                    property.ownsBooking(booking)) {
                  repository.updateStatus(booking, DemoBookingStatus.cancelled);
                }
              },
              child: const Text('Cancel booking'),
            ),
        ],
      );
    }
    return const SizedBox.shrink();
  }
}
