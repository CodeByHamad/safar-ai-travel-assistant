import '../../core/platform/safar_method_channel.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class PickupPointPicker extends StatefulWidget {
  const PickupPointPicker({
    super.key,
    required this.address,
    required this.initialLink,
    this.locationLabel = 'pickup',
  });

  final String address;
  final String initialLink;
  final String locationLabel;

  @override
  State<PickupPointPicker> createState() => _PickupPointPickerState();
}

class _PickupPointPickerState extends State<PickupPointPicker> {
  static const _maps = SafarMethodChannel('safar/maps');
  final _form = GlobalKey<FormState>();
  late final _link = TextEditingController(text: widget.initialLink);

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  bool _isMapsLink(String input) {
    final uri = Uri.tryParse(input);
    if (uri == null || uri.scheme != 'https' || uri.userInfo.isNotEmpty) {
      return false;
    }
    return switch (uri.host.toLowerCase()) {
      'maps.app.goo.gl' => uri.pathSegments.any((part) => part.isNotEmpty),
      'maps.google.com' => uri.path.isNotEmpty || uri.hasQuery,
      'goo.gl' ||
      'google.com' ||
      'www.google.com' => uri.path == '/maps' || uri.path.startsWith('/maps/'),
      _ => false,
    };
  }

  Future<void> _openMap() async {
    try {
      await _maps.invokeMethod<void>('openPickupMap', widget.address);
    } on PlatformException {
      _message('Google Maps could not be opened.');
    } on MissingPluginException {
      _message('Open Google Maps separately and copy a place link.');
    }
  }

  Future<void> _pasteMapLink() async {
    final link = (await Clipboard.getData(Clipboard.kTextPlain))?.text?.trim();
    if (!mounted) return;
    if (link == null || !_isMapsLink(link)) {
      _message('Copy a place link using Share in Google Maps.');
      return;
    }
    _link.text = link;
    _form.currentState?.validate();
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop(context, _link.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final border = OutlineInputBorder(borderRadius: BorderRadius.circular(14));
    return Scaffold(
      appBar: AppBar(title: const Text('Choose from maps')),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: colors.primary,
                        foregroundColor: colors.onPrimary,
                        child: const Icon(Icons.location_on_outlined),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          'Add your ${widget.locationLabel} pin',
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: colors.onPrimaryContainer,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card.outlined(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _openMap,
                        icon: const Icon(Icons.open_in_new, size: 17),
                        label: const Text('Open Google Maps'),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Choose a place in Google Maps, tap Share, then paste the link here.',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _link,
                        keyboardType: TextInputType.url,
                        autocorrect: false,
                        decoration: InputDecoration(
                          labelText: 'Google Maps link',
                          border: border,
                          suffixIcon: IconButton(
                            onPressed: _pasteMapLink,
                            icon: const Icon(Icons.content_paste_outlined),
                            tooltip: 'Paste Google Maps link',
                          ),
                        ),
                        validator: (value) => _isMapsLink((value ?? '').trim())
                            ? null
                            : 'Enter a Google Maps share link',
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: FilledButton.icon(
          onPressed: _save,
          icon: const Icon(Icons.check),
          label: const Text(
            'Use this map pin',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}
