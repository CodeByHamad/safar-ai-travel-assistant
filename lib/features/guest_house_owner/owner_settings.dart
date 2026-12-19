import '../../core/platform/safar_method_channel.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/widgets/safar_photo.dart';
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
  late final _bankAccount = TextEditingController(
    text: widget.property.walkInAccount,
  );
  late String? _bankQr = widget.property.walkInBankQr;
  bool _pickingQr = false;
  bool _saving = false;

  Future<void> _saveAccount() async {
    if (!_form.currentState!.validate()) return;
    try {
      await widget.property.saveOwnerAccount(_name.text, _email.text);
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Account settings saved')));
    } catch (_) {
      _showSaveError();
    }
  }

  Future<void> _savePayment() async {
    setState(() => _saving = true);
    try {
      await widget.property.saveWalkInPaymentDetails(
        _bankAccount.text,
        _bankQr,
      );
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Walk-in payment details saved')),
      );
    } catch (_) {
      _showSaveError();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showSaveError() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Settings could not be saved. Check your connection and try again.',
        ),
      ),
    );
  }

  Future<void> _pickBankQr() async {
    setState(() => _pickingQr = true);
    try {
      final path = await const SafarMethodChannel('safar/room_photos')
          .invokeMethod<String>('pickRoomPhoto');
      if (mounted && path != null) setState(() => _bankQr = path);
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open the photo picker.')),
        );
      }
    } on MissingPluginException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Photo selection is available on Android.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _pickingQr = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _bankAccount.dispose();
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
                    onPressed: _saveAccount,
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
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Walk-in online payments',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _bankAccount,
                  decoration: const InputDecoration(
                    labelText: 'Bank account or IBAN (optional)',
                  ),
                ),
                if (_bankQr case final qr?)
                  SafarPhoto(
                    qr,
                    height: 140,
                    fit: BoxFit.contain,
                    semanticLabel: 'Bank payment QR',
                  ),
                OutlinedButton.icon(
                  onPressed: _pickingQr ? null : _pickBankQr,
                  icon: const Icon(Icons.qr_code_2),
                  label: const Text('Upload bank-issued QR'),
                ),
                if (_bankQr != null)
                  TextButton(
                    onPressed: _pickingQr
                        ? null
                        : () => setState(() => _bankQr = null),
                    child: const Text('Remove QR'),
                  ),
                FilledButton(
                  onPressed: _pickingQr || _saving ? null : _savePayment,
                  child: const Text('Save payment details'),
                ),
              ],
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
                    onChanged: (value) async {
                      try {
                        await widget.property.setAlertsEnabled(topic, value);
                      } catch (_) {
                        _showSaveError();
                      }
                    },
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
