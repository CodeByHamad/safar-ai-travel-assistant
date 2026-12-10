import 'package:flutter/material.dart';

import 'owner_demo_data.dart';

Future<void> openOwnerProperty(BuildContext context, DemoProperty property) =>
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (context) => _PropertyScreen(property: property),
      ),
    );

class _PropertyScreen extends StatelessWidget {
  const _PropertyScreen({required this.property});
  final DemoProperty property;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: property,
    builder: (context, child) {
      final profile = property.profile;
      return Scaffold(
        appBar: AppBar(title: const Text('Property Profile')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.asset(
                'assets/images/${profile.cover}.jpg',
                height: 155,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 10),
            Text(profile.name, style: Theme.of(context).textTheme.titleLarge),
            const Text('Verified demo property'),
            Text(profile.description),
            const SizedBox(height: 14),
            Card.outlined(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.place_outlined),
                    title: const Text('Location'),
                    subtitle: Text(profile.address),
                  ),
                  ListTile(
                    leading: const Icon(Icons.contact_phone_outlined),
                    title: const Text('Contact information'),
                    subtitle: Text(
                      [profile.contact, profile.email]
                              .where((value) => value.isNotEmpty)
                              .join('\n')
                              .isEmpty
                          ? 'No public contact details'
                          : [
                              profile.contact,
                              profile.email,
                            ].where((value) => value.isNotEmpty).join('\n'),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.wifi),
                    title: const Text('Amenities'),
                    subtitle: Text(profile.amenities),
                  ),
                  ListTile(
                    leading: const Icon(Icons.policy_outlined),
                    title: const Text('Business policies'),
                    subtitle: Text(profile.policies),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (context) => _EditProperty(property: property),
                ),
              ),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit Business Profile'),
            ),
          ],
        ),
      );
    },
  );
}

class _EditProperty extends StatefulWidget {
  const _EditProperty({required this.property});
  final DemoProperty property;
  @override
  State<_EditProperty> createState() => _EditPropertyState();
}

class _EditPropertyState extends State<_EditProperty> {
  final _form = GlobalKey<FormState>();
  late final _fields = [
    for (final value in [
      widget.property.profile.name,
      widget.property.profile.description,
      widget.property.profile.address,
      widget.property.profile.contact,
      widget.property.profile.email,
      widget.property.profile.amenities,
      widget.property.profile.policies,
    ])
      TextEditingController(text: value),
  ];
  late String _cover = widget.property.profile.cover;

  @override
  void dispose() {
    for (final controller in _fields) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const labels = [
      'Property name',
      'Description',
      'Street address, city and region',
      'Phone / WhatsApp',
      'Email',
      'Amenities',
      'Check-in, checkout and house policies',
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Edit Business Profile')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (var i = 0; i < labels.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TextFormField(
                  controller: _fields[i],
                  decoration: InputDecoration(
                    labelText: labels[i],
                    border: const OutlineInputBorder(),
                  ),
                  validator: (value) => i < 3 && (value ?? '').trim().isEmpty
                      ? 'Required field'
                      : null,
                  maxLines: i == 1 || i == 6 ? 2 : 1,
                ),
              ),
            Text(
              'Cover photograph',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            for (final (asset, label) in const [
              ('guest_exterior', 'Property exterior'),
              ('guest_terrace', 'Valley terrace'),
              ('guest_room', 'Guest room'),
            ])
              ListTile(
                selected: _cover == asset,
                onTap: () => setState(() => _cover = asset),
                leading: Image.asset(
                  'assets/images/$asset.jpg',
                  width: 56,
                  fit: BoxFit.cover,
                ),
                title: Text(label),
                trailing: _cover == asset ? const Icon(Icons.check) : null,
              ),
            FilledButton(
              onPressed: () {
                if (!_form.currentState!.validate()) return;
                final values = _fields
                    .map((field) => field.text.trim())
                    .toList();
                widget.property.saveProfile((
                  name: values[0],
                  description: values[1],
                  address: values[2],
                  contact: values[3],
                  email: values[4],
                  amenities: values[5],
                  policies: values[6],
                  cover: _cover,
                ));
                Navigator.pop(context);
              },
              child: const Text('Save Property'),
            ),
          ],
        ),
      ),
    );
  }
}
