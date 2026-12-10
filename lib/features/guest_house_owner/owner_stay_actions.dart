import 'package:flutter/material.dart';

import '../bookings/booking_model.dart';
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
    final changed = checkout
        ? repository.checkOut(
            booking,
            belongsToProperty: property.ownsBooking,
            charges: int.tryParse(charge) ?? 0,
            at: now,
          )
        : repository.checkIn(
            booking,
            belongsToProperty: property.ownsBooking,
            hasCapacity: () => property.canCheckIn(booking, repository, now),
            at: now,
          );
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
      return FilledButton.icon(
        onPressed: () => _confirm(context, checkout: true),
        icon: const Icon(Icons.logout),
        label: const Text('Check Out'),
      );
    }
    if (booking.status != DemoBookingStatus.confirmed) {
      return const SizedBox.shrink();
    }
    if (booking.paidAt != null) {
      return FilledButton.icon(
        onPressed: () => _confirm(context, checkout: false),
        icon: const Icon(Icons.login),
        label: const Text('Check In'),
      );
    }
    if (booking.source != DemoBookingSource.walkIn) {
      return const SizedBox.shrink();
    }
    return OutlinedButton(
      onPressed: () async {
        final received = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Record cash received?'),
            content: Text(
              'Confirm cash received at the property for PKR ${booking.total}.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Record Cash'),
              ),
            ],
          ),
        );
        if (context.mounted && received == true) {
          repository.recordWalkInCash(booking);
        }
      },
      child: const Text('Record cash payment'),
    );
  }
}
