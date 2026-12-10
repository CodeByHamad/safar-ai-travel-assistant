import 'package:flutter/material.dart';

import '../guest_house_owner/owner_demo_data.dart';
import '../guest_house_owner/owner_operations.dart';

Future<String?> chooseReceptionist(
  BuildContext context,
  DemoProperty property,
) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) => SafeArea(
    child: FractionallySizedBox(
      heightFactor: .65,
      child: ListenableBuilder(
        listenable: property,
        builder: (context, child) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          children: [
            Text(
              'Receptionist demo',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 6),
            const Text('Choose an employee account to open the front desk.'),
            const SizedBox(height: 12),
            if (property.staff.isEmpty)
              const ListTile(title: Text('No receptionist accounts available')),
            for (final person in property.staff)
              Card.outlined(
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.badge_outlined),
                  ),
                  title: Text(person.name),
                  subtitle: Text(switch (property.receptionAccess(person.id)) {
                    ReceptionAccess.active =>
                      'Active · ${property.profile.name}',
                    ReceptionAccess.disabled => 'Account disabled',
                    ReceptionAccess.wrongProperty =>
                      'Assigned to another guest house',
                    ReceptionAccess.removed => 'Account removed',
                  }),
                  enabled:
                      property.receptionAccess(person.id) ==
                      ReceptionAccess.active,
                  trailing: Icon(
                    property.receptionAccess(person.id) ==
                            ReceptionAccess.active
                        ? Icons.chevron_right
                        : Icons.lock_outline,
                  ),
                  onTap: () => Navigator.pop(context, person.id),
                ),
              ),
          ],
        ),
      ),
    ),
  ),
);
