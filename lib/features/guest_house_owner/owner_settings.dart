import 'package:flutter/material.dart';

import 'owner_demo_data.dart';
import 'owner_operations.dart';

class OwnerSettings extends StatefulWidget {
  const OwnerSettings({
    super.key,
    required this.property,
    required this.appearance,
    required this.onAppearanceChanged,
  });
  final DemoProperty property;
  final ThemeMode appearance;
  final ValueChanged<ThemeMode> onAppearanceChanged;

  @override
  State<OwnerSettings> createState() => _OwnerSettingsState();
}

class _OwnerSettingsState extends State<OwnerSettings> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.property.ownerName);
  late final _email = TextEditingController(text: widget.property.ownerEmail);
  late var _appearance = widget.appearance;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Account settings')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card.outlined(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Owner account',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text(widget.property.profile.name),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Display name',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) =>
                        (value ?? '').trim().isEmpty ? 'Enter your name' : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Contact email (optional)',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final email = (value ?? '').trim();
                      return email.isEmpty ||
                              RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                  .hasMatch(email)
                          ? null
                          : 'Enter a valid email';
                    },
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () {
                      if (!_form.currentState!.validate()) return;
                      widget.property.saveOwnerAccount(_name.text, _email.text);
                      FocusScope.of(context).unfocus();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Account settings saved')),
                      );
                    },
                    child: const Text('Save Account'),
                  ),
                ],
              ),
            ),
          ),
        ),
        Card.outlined(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: DropdownButtonFormField<ThemeMode>(
              initialValue: _appearance,
              decoration: const InputDecoration(
                labelText: 'Appearance',
                prefixIcon: Icon(Icons.palette_outlined),
              ),
              items: const [
                DropdownMenuItem(
                  value: ThemeMode.system,
                  child: Text('Use device setting'),
                ),
                DropdownMenuItem(value: ThemeMode.light, child: Text('Light')),
                DropdownMenuItem(value: ThemeMode.dark, child: Text('Dark')),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() => _appearance = value);
                widget.onAppearanceChanged(value);
              },
            ),
          ),
        ),
        Card.outlined(
          child: ListenableBuilder(
            listenable: widget.property,
            builder: (context, child) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListTile(
                  title: Text(
                    'Notification preferences',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                for (final topic in OwnerAlertTopic.values)
                  SwitchListTile(
                    title: Text(topic.label),
                    value: widget.property.alertsEnabled(topic),
                    onChanged: (value) =>
                        widget.property.setAlertsEnabled(topic, value),
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
