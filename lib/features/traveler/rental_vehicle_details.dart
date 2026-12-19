import 'package:flutter/material.dart';

import '../../core/widgets/safar_photo.dart';

import '../bookings/rental_vehicle.dart';

class RentalVehicleDetails extends StatelessWidget {
  const RentalVehicleDetails({super.key, required this.vehicle});

  final RentalVehicle vehicle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final photos = <String>{vehicle.image, ...vehicle.photos}.toList();
    final colors = theme.colorScheme;
    final specs = [
      (
        Icons.airline_seat_recline_normal,
        'Seats',
        '${vehicle.seats} passengers',
      ),
      (Icons.settings_outlined, 'Transmission', vehicle.transmission),
      (Icons.local_gas_station_outlined, 'Fuel', vehicle.fuel),
      (Icons.directions_car_outlined, 'Fleet ID', vehicle.id),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card.outlined(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(vehicle.name, style: theme.textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(
                  'Vehicle specifications',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 10),
                for (var index = 0; index < specs.length; index += 2) ...[
                  if (index > 0) const SizedBox(height: 8),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (icon, title, value)
                            in specs.skip(index).take(2)) ...[
                          if (title == specs[index + 1].$2)
                            const SizedBox(width: 8),
                          Expanded(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: colors.surfaceContainerLow,
                                border: Border.all(
                                  color: colors.outlineVariant,
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(icon, size: 17, color: colors.primary),
                                    const SizedBox(height: 4),
                                    Text(
                                      title,
                                      style: theme.textTheme.labelMedium,
                                    ),
                                    Text(
                                      value,
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                const Divider(height: 24),
                Text('Rental options', style: theme.textTheme.titleSmall),
                Text(vehicle.rentalTypes),
                if (vehicle.chauffeurCharge case final charge?)
                  Text('Driver surcharge: PKR $charge / day'),
                const SizedBox(height: 10),
                Text('Rental terms', style: theme.textTheme.titleSmall),
                if (vehicle.selfDrive)
                  const Text(
                    'Bring photo ID and a valid driving licence for self-drive.',
                  ),
                const Text(
                  'Confirm cancellation terms with the rental company.',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Images',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (index, image) in photos.indexed) ...[
                if (index > 0) const SizedBox(width: 10),
                SizedBox(
                  width: 180,
                  child: Card.outlined(
                    margin: EdgeInsets.zero,
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (context) => Dialog(
                          clipBehavior: Clip.antiAlias,
                          child: InteractiveViewer(child: SafarPhoto(image)),
                        ),
                      ),
                      child: AspectRatio(
                        aspectRatio: 1.35,
                        child: ClipRect(
                          child: Transform.scale(
                            scale: 1,
                            alignment: Alignment.bottomCenter,
                            child: SafarPhoto(
                              image,
                              fit: BoxFit.cover,
                              semanticLabel: 'Vehicle photo',
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
