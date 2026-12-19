import 'package:flutter/material.dart';

import 'owner_activity.dart';
import 'owner_demo_data.dart';
import 'owner_front_desk.dart';
import 'owner_operations.dart';

class OwnerStaff extends StatelessWidget {
  const OwnerStaff({super.key, required this.property});
  final DemoProperty property;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Staff management')),
    body: ListenableBuilder(
      listenable: property,
      builder: (context, child) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FilledButton.icon(
            onPressed: () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (context) => _AddReceptionist(property: property),
              ),
            ),
            icon: const Icon(Icons.person_add_outlined),
            label: const Text('Add Receptionist'),
          ),
          if (property.propertyStaff.isEmpty)
            const ListTile(title: Text('No receptionists yet')),
          for (final person in property.propertyStaff)
            Card.outlined(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.badge_outlined)),
                title: Text(person.name),
                subtitle: Text(
                  '${person.email}\n${person.enabled ? 'Active' : 'Disabled'}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        _StaffProfile(property: property, staffId: person.id),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _AddReceptionist extends StatefulWidget {
  const _AddReceptionist({required this.property});
  final DemoProperty property;

  @override
  State<_AddReceptionist> createState() => _AddReceptionistState();
}

class _AddReceptionistState extends State<_AddReceptionist> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();

  @override
  void dispose() {
    for (final field in [_name, _email, _phone]) {
      field.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Add Receptionist')),
    body: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ListTile(
            leading: const Icon(Icons.house_outlined),
            title: Text(widget.property.profile.name),
            subtitle: const Text('Receptionist'),
          ),
          const Card.outlined(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'This saves a staff invitation. Staff sign-in remains unavailable until secure account provisioning is configured.',
              ),
            ),
          ),
          for (final (label, controller, input) in [
            ('Full name', _name, TextInputType.name),
            ('Email', _email, TextInputType.emailAddress),
            ('Contact number (optional)', _phone, TextInputType.phone),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextFormField(
                controller: controller,
                keyboardType: input,
                decoration: InputDecoration(
                  labelText: label,
                  border: const OutlineInputBorder(),
                ),
                validator: (value) =>
                    controller != _phone && (value ?? '').trim().isEmpty
                    ? 'Required'
                    : null,
              ),
            ),
          FilledButton(
            onPressed: () async {
              if (!_form.currentState!.validate()) return;
              try {
                if (await widget.property.addReceptionist(
                  _name.text,
                  _email.text,
                  _phone.text,
                )) {
                  if (context.mounted) Navigator.pop(context);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'This invitation could not be saved or the email is already listed.',
                      ),
                    ),
                  );
                }
              } catch (_) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Staff invitation could not be saved. Try again.',
                    ),
                  ),
                );
              }
            },
            child: const Text('Save Staff Invitation'),
          ),
        ],
      ),
    ),
  );
}

class _StaffProfile extends StatelessWidget {
  const _StaffProfile({required this.property, required this.staffId});
  final DemoProperty property;
  final String staffId;

  Future<void> _confirm(
    BuildContext context,
    Receptionist person, {
    required bool remove,
  }) async {
    final action = remove ? 'Remove' : 'Disable';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('$action receptionist?'),
        content: Text(
          remove
              ? '${person.name} will be removed from the staff list.'
              : '${person.name} will lose simulated access until re-enabled.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    if (remove) {
      try {
        await property.removeReceptionist(staffId);
      } catch (_) {
        if (context.mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Staff access could not be revoked. Try again.'),
            ),
          );
        return;
      }
      Navigator.pop(context);
    } else {
      await property.setReceptionistEnabled(staffId, false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Staff Profile')),
    body: ListenableBuilder(
      listenable: property,
      builder: (context, child) {
        final person = property.propertyStaff
            .where((item) => item.id == staffId)
            .firstOrNull;
        if (person == null) {
          return const Center(child: Text('Staff account removed'));
        }
        final events = property.events
            .where((event) => event.staffId == staffId)
            .toList()
            .reversed
            .toList();
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card.outlined(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                title: Text(person.name),
                subtitle: Text(
                  [
                    'Receptionist · ${person.enabled ? 'Active' : 'Disabled'}',
                    person.email,
                    if (person.phone.isNotEmpty) person.phone,
                    property.profile.name,
                    'Joined ${ownerDateTime(context, person.joined)}',
                    person.id,
                  ].join('\n'),
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.admin_panel_settings_outlined),
              title: const Text('Staff Permissions'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (context) => Scaffold(
                    appBar: AppBar(title: const Text('Staff Permissions')),
                    body: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        for (final permission in ReceptionPermission.values)
                          ListTile(
                            leading: Icon(
                              property.receptionistCan(staffId, permission)
                                  ? Icons.check_circle_outline
                                  : Icons.lock_outline,
                            ),
                            title: Text(permission.label),
                            subtitle: Text(
                              property.receptionistCan(staffId, permission)
                                  ? 'Allowed'
                                  : 'Restricted',
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.history),
              title: const Text('Staff Activity History'),
              subtitle: events.isEmpty ? null : Text(events.first.label),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (context) => Scaffold(
                    appBar: AppBar(title: const Text('Staff Activity History')),
                    body: OwnerEventList(events: events),
                  ),
                ),
              ),
            ),
            OutlinedButton(
              onPressed: person.enabled
                  ? () => _confirm(context, person, remove: false)
                  : () async {
                      try {
                        await property.setReceptionistEnabled(staffId, true);
                      } catch (_) {
                        if (context.mounted)
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Staff access could not be enabled. Try again.',
                              ),
                            ),
                          );
                      }
                    },
              child: Text(
                person.enabled ? 'Disable Account' : 'Enable Account',
              ),
            ),
            TextButton(
              onPressed: () => _confirm(context, person, remove: true),
              child: const Text('Remove Receptionist'),
            ),
          ],
        );
      },
    ),
  );
}
