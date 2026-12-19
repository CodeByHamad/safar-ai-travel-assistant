import '../../core/platform/safar_method_channel.dart';
import '../traveler/public_provider_repository.dart';

import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/widgets/safar_logo.dart';
import '../../core/widgets/safar_photo.dart';
import 'owner_demo_data.dart';
import 'owner_rooms.dart';

Future<GuestHouseRegistration?> openGuestHouseRegistration(
  BuildContext context,
) async {
  final now = DateTime.now();
  final draft = DemoProperty(
    today: DateUtils.dateOnly(now),
    propertyId: 'guest-house-${now.microsecondsSinceEpoch}',
  );
  final registered = await Navigator.push<GuestHouseRegistration>(
    context,
    MaterialPageRoute(
      builder: (context) => _EditProperty(property: draft, registering: true),
    ),
  );
  if (registered != null) return registered;
  draft.dispose();
  return null;
}

class GuestHouseRegistration {
  const GuestHouseRegistration({
    required this.property,
    required this.ownerName,
    required this.ownerEmail,
    required this.password,
  });

  final DemoProperty property;
  final String ownerName;
  final String ownerEmail;
  final String password;
}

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
            const ProviderContactPublicationCard(),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SafarPhoto(profile.cover, height: 155, fit: BoxFit.cover),
            ),
            const SizedBox(height: 10),
            Text(profile.name, style: Theme.of(context).textTheme.titleLarge),
            Text(
              property.isDemoProperty
                  ? 'Verified demo property'
                  : 'Verification pending',
            ),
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
            const SizedBox(height: 12),
            Card.outlined(
              child: ListTile(
                leading: const Icon(Icons.meeting_room_outlined),
                title: const Text('Room setup'),
                subtitle: Text(
                  property.registeredRoomTotal == null
                      ? 'Set your total room count in the business profile.'
                      : '${property.numberedRooms.length} of ${property.registeredRoomTotal} rooms entered',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (context) => _RoomSetup(property: property),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _RoomSetup extends StatelessWidget {
  const _RoomSetup({required this.property, this.registering = false});
  final DemoProperty property;
  final bool registering;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Room setup')),
    body: ListenableBuilder(
      listenable: property,
      builder: (context, child) {
        final total = property.registeredRoomTotal;
        final rooms = property.numberedRooms.toList();
        final complete = total != null && rooms.length == total;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (registering) ...[
              Text(
                property.profile.name,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
            ],
            Text(
              total == null
                  ? '${rooms.length} rooms entered'
                  : '${rooms.length} of $total rooms entered',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            if (total != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: LinearProgressIndicator(
                  value: (rooms.length / total).clamp(0.0, 1.0),
                ),
              ),
            FilledButton.icon(
              onPressed: total != null && rooms.length >= total
                  ? null
                  : () => openRoomEditor(context, property),
              icon: const Icon(Icons.add),
              label: const Text('Add room details'),
            ),
            if (rooms.isEmpty)
              const ListTile(
                title: Text(
                  'Add each room with its own number, photos, amenities, and nightly rate.',
                ),
              ),
            for (final room in rooms)
              Card.outlined(
                child: ListTile(
                  leading: const Icon(Icons.meeting_room_outlined),
                  title: Text('Room ${room.roomNumber}'),
                  subtitle: Text(
                    '${room.category?.label ?? room.name} · PKR ${room.rate} per night',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => openRoomEditor(context, property, room: room),
                ),
              ),
            if (registering) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: complete ? () => Navigator.pop(context, true) : null,
                icon: const Icon(Icons.check_rounded),
                label: const Text('Finish registration'),
              ),
            ],
          ],
        );
      },
    ),
  );
}

class _EditProperty extends StatefulWidget {
  const _EditProperty({required this.property, this.registering = false});
  final DemoProperty property;
  final bool registering;
  @override
  State<_EditProperty> createState() => _EditPropertyState();
}

class _EditPropertyState extends State<_EditProperty> {
  final _form = GlobalKey<FormState>();
  final _ownerName = TextEditingController();
  final _ownerEmail = TextEditingController();
  final _password = TextEditingController();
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
      TextEditingController(text: widget.registering ? '' : value),
  ];
  late String? _cover = widget.registering
      ? null
      : widget.property.profile.cover;
  bool _pickingCover = false;
  bool _showPassword = false;
  late final _roomTotal = TextEditingController(
    text: widget.property.registeredRoomTotal?.toString(),
  );

  Future<void> _pickCover() async {
    setState(() => _pickingCover = true);
    try {
      final cover = await const SafarMethodChannel('safar/room_photos')
          .invokeMethod<String>('pickRoomPhoto');
      if (mounted && cover != null) setState(() => _cover = cover);
    } on PlatformException catch (error) {
      if (mounted) {
        _message(error.message ?? 'Unable to choose a property photo.');
      }
    } on MissingPluginException {
      if (mounted) _message('Photo selection is available on Android.');
    } finally {
      if (mounted) setState(() => _pickingCover = false);
    }
  }

  void _message(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  String? _emailError(String? value, {bool required = false}) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return required ? 'Enter an email address' : null;
    return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)
        ? null
        : 'Enter a valid email address';
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final cover = _cover;
    if (cover == null) {
      _message('Upload a cover photo to continue.');
      return;
    }
    final firstSetup = widget.property.registeredRoomTotal == null;
    final values = _fields.map((field) => field.text.trim()).toList();
    if (widget.registering) {
      widget.property.saveProfile((
        name: values[0],
        description: values[1],
        address: values[2],
        contact: values[3],
        email: values[4],
        amenities: '',
        policies: '',
        cover: cover,
      ));
      widget.property.saveOwnerAccount(
        _ownerName.text.trim(),
        _ownerEmail.text.trim(),
      );
      if (mounted) {
        Navigator.pop(
          context,
          GuestHouseRegistration(
            property: widget.property,
            ownerName: _ownerName.text.trim(),
            ownerEmail: _ownerEmail.text.trim(),
            password: _password.text,
          ),
        );
      }
      return;
    }
    final totalRooms = int.parse(_roomTotal.text.trim());
    final profile = (
      name: values[0],
      description: values[1],
      address: values[2],
      contact: values[3],
      email: values[4],
      amenities: values[5],
      policies: values[6],
      cover: cover,
    );
    try {
      final persist = widget.property.persistProfile;
      if (persist != null) {
        final saved = await persist(
          profile,
          widget.property.ownerName,
          widget.property.ownerEmail,
          totalRooms,
        );
        widget.property.saveProfile(saved, totalRooms: totalRooms);
      } else {
        widget.property.saveProfile(profile, totalRooms: totalRooms);
      }
    } catch (_) {
      if (mounted) {
        _message(
          'Property profile could not be saved. Check your connection and retry.',
        );
      }
      return;
    }
    if (firstSetup) {
      Navigator.pushReplacement<void, void>(
        context,
        MaterialPageRoute(
          builder: (context) => _RoomSetup(property: widget.property),
        ),
      );
    } else {
      Navigator.pop(context);
    }
  }

  @override
  void dispose() {
    _ownerName.dispose();
    _ownerEmail.dispose();
    _password.dispose();
    for (final controller in _fields) {
      controller.dispose();
    }
    _roomTotal.dispose();
    super.dispose();
  }

  Widget _registrationField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required FormFieldValidator<String> validator,
    TextInputType keyboardType = TextInputType.text,
    TextCapitalization capitalization = TextCapitalization.none,
    int maxLines = 1,
    bool obscureText = false,
    Widget? suffixIcon,
  }) => TextFormField(
    controller: controller,
    keyboardType: keyboardType,
    textCapitalization: capitalization,
    maxLines: maxLines,
    obscureText: obscureText,
    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
    cursorColor: const Color(0xFFC7FFF0),
    decoration: InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Color(0xFFE4F3F1)),
      floatingLabelStyle: const TextStyle(
        color: Color(0xFFC7FFF0),
        fontWeight: FontWeight.w700,
      ),
      prefixIcon: Icon(icon, color: const Color(0xFFD6ECE8)),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: const Color(0x267FFFFFF),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0x66D9F5EF)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0x66D9F5EF)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFC7FFF0), width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFFFB4AB)),
      ),
    ),
    validator: validator,
  );

  Widget _registrationScreen(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Guest House Registration'),
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        titleTextStyle: theme.appBarTheme.titleTextStyle?.copyWith(
          color: Colors.white,
        ),
        surfaceTintColor: Colors.transparent,
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const SafarPhoto('intro_business'),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x50101F20),
                  Color(0xBB092D2E),
                  Color(0xF2092D2E),
                ],
                stops: [0, .38, 1],
              ),
            ),
          ),
          SafeArea(
            child: Form(
              key: _form,
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(18, 72, 18, 26),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 16,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            const SafarBrandCircle(
                              size: 112,
                              color: Colors.white,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Register your guest house',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                shadows: const [
                                  Shadow(
                                    color: Color(0x88000000),
                                    blurRadius: 14,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Create your Safar account and welcome more travelers.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: const Color(0xFFE4F3F1),
                              ),
                            ),
                          ],
                        ),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                            child: Container(
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                color: const Color(0xB9183436),
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: const Color(0x99C7FFF0),
                                  width: 1.2,
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x55000000),
                                    blurRadius: 28,
                                    offset: Offset(0, 12),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                spacing: 12,
                                children: [
                                  _registrationSection(
                                    'Owner Details',
                                    Icons.person_outline_rounded,
                                  ),
                                  _registrationField(
                                    controller: _ownerName,
                                    label: 'Owner full name',
                                    icon: Icons.badge_outlined,
                                    capitalization: TextCapitalization.words,
                                    validator: (value) =>
                                        (value ?? '').trim().isEmpty
                                        ? 'Enter the owner’s name'
                                        : null,
                                  ),
                                  _registrationField(
                                    controller: _ownerEmail,
                                    label: 'Owner email',
                                    icon: Icons.mail_outline_rounded,
                                    keyboardType: TextInputType.emailAddress,
                                    validator: (value) =>
                                        _emailError(value, required: true),
                                  ),
                                  const SizedBox(height: 2),
                                  _registrationSection(
                                    'Guest House Details',
                                    Icons.bed_outlined,
                                  ),
                                  _registrationField(
                                    controller: _fields[0],
                                    label: 'Guest house name',
                                    icon: Icons.hotel_outlined,
                                    capitalization: TextCapitalization.words,
                                    validator: (value) =>
                                        (value ?? '').trim().isEmpty
                                        ? 'Enter the guest house name'
                                        : null,
                                  ),
                                  _registrationField(
                                    controller: _fields[2],
                                    label: 'Address',
                                    icon: Icons.location_on_outlined,
                                    capitalization: TextCapitalization.words,
                                    validator: (value) =>
                                        (value ?? '').trim().isEmpty
                                        ? 'Enter the guest house address'
                                        : null,
                                  ),
                                  _registrationField(
                                    controller: _fields[1],
                                    label: 'Description',
                                    icon: Icons.notes_rounded,
                                    capitalization:
                                        TextCapitalization.sentences,
                                    maxLines: 3,
                                    validator: (value) =>
                                        (value ?? '').trim().isEmpty
                                        ? 'Add a short description'
                                        : null,
                                  ),
                                  _registrationField(
                                    controller: _fields[3],
                                    label: 'Phone / WhatsApp number',
                                    icon: Icons.phone_outlined,
                                    keyboardType: TextInputType.phone,
                                    validator: (value) =>
                                        (value ?? '').trim().length < 7
                                        ? 'Enter a valid phone number'
                                        : null,
                                  ),
                                  _registrationField(
                                    controller: _fields[4],
                                    label: 'Guest house email',
                                    icon: Icons.alternate_email_rounded,
                                    keyboardType: TextInputType.emailAddress,
                                    validator: (value) =>
                                        _emailError(value, required: true),
                                  ),
                                  _registrationField(
                                    controller: _password,
                                    label: 'Password',
                                    icon: Icons.lock_outline_rounded,
                                    obscureText: !_showPassword,
                                    suffixIcon: IconButton(
                                      tooltip: _showPassword
                                          ? 'Hide password'
                                          : 'Show password',
                                      color: const Color(0xFFD6ECE8),
                                      onPressed: () => setState(
                                        () => _showPassword = !_showPassword,
                                      ),
                                      icon: Icon(
                                        _showPassword
                                            ? Icons.visibility_off_outlined
                                            : Icons.visibility_outlined,
                                      ),
                                    ),
                                    validator: (value) =>
                                        (value?.length ?? 0) < 8
                                        ? 'Use at least 8 characters'
                                        : null,
                                  ),
                                  _registrationSection(
                                    'Guest House Image',
                                    Icons.photo_library_outlined,
                                  ),
                                  if (_cover case final cover?)
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(16),
                                      child: SafarPhoto(cover, height: 164),
                                    ),
                                  OutlinedButton.icon(
                                    onPressed: _pickingCover
                                        ? null
                                        : _pickCover,
                                    icon: const Icon(
                                      Icons.add_photo_alternate_outlined,
                                    ),
                                    label: Text(
                                      _pickingCover
                                          ? 'Opening photos…'
                                          : 'Upload guest house image',
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: Colors.white,
                                      minimumSize: const Size(0, 50),
                                      side: const BorderSide(
                                        color: Color(0x99C7FFF0),
                                      ),
                                    ),
                                  ),
                                  if (widget.property.isDemoProperty)
                                    SizedBox(
                                      height: 92,
                                      child: ListView(
                                        scrollDirection: Axis.horizontal,
                                        children: [
                                          for (final (asset, label) in const [
                                            ('guest_exterior', 'Exterior'),
                                            ('guest_terrace', 'Terrace'),
                                            ('guest_room', 'Guest room'),
                                          ])
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                right: 9,
                                              ),
                                              child: InkWell(
                                                onTap: () => setState(
                                                  () => _cover = asset,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                                child: Container(
                                                  width: 112,
                                                  decoration: BoxDecoration(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          12,
                                                        ),
                                                    border: Border.all(
                                                      color: _cover == asset
                                                          ? const Color(
                                                              0xFFC7FFF0,
                                                            )
                                                          : const Color(
                                                              0x66FFFFFF,
                                                            ),
                                                      width: _cover == asset
                                                          ? 2
                                                          : 1,
                                                    ),
                                                  ),
                                                  clipBehavior: Clip.antiAlias,
                                                  child: Stack(
                                                    fit: StackFit.expand,
                                                    children: [
                                                      SafarPhoto(asset),
                                                      const Align(
                                                        alignment: Alignment
                                                            .bottomCenter,
                                                        child: ColoredBox(
                                                          color: Color(
                                                            0x88092D2E,
                                                          ),
                                                          child: SizedBox(
                                                            width:
                                                                double.infinity,
                                                            height: 28,
                                                          ),
                                                        ),
                                                      ),
                                                      Align(
                                                        alignment: Alignment
                                                            .bottomCenter,
                                                        child: Padding(
                                                          padding:
                                                              const EdgeInsets.only(
                                                                bottom: 5,
                                                              ),
                                                          child: Text(
                                                            label,
                                                            style:
                                                                const TextStyle(
                                                                  color: Colors
                                                                      .white,
                                                                  fontSize: 12,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                ),
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  const SizedBox(height: 2),
                                  FilledButton.icon(
                                    onPressed: _pickingCover ? null : _save,
                                    icon: const Icon(
                                      Icons.person_add_alt_1_rounded,
                                    ),
                                    label: const Text('Register now'),
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size(0, 52),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _registrationSection(String title, IconData icon) => Row(
    children: [
      Icon(icon, color: const Color(0xFFC7FFF0), size: 21),
      const SizedBox(width: 9),
      Text(
        title,
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    if (widget.registering) return _registrationScreen(context);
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
      appBar: AppBar(
        title: Text(
          widget.registering ? 'Register Guest House' : 'Edit Business Profile',
        ),
      ),
      body: Form(
        key: _form,
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.registering) ...[
                Text(
                  'Owner details',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _ownerName,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Owner full name',
                  ),
                  validator: (value) => (value ?? '').trim().isEmpty
                      ? 'Enter the owner’s name'
                      : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _ownerEmail,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Owner email'),
                  validator: (value) => _emailError(value, required: true),
                ),
                const SizedBox(height: 20),
                Text(
                  'Business details',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
              ],
              for (var i = 0; i < labels.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextFormField(
                    controller: _fields[i],
                    keyboardType: switch (i) {
                      3 => TextInputType.phone,
                      4 => TextInputType.emailAddress,
                      _ => TextInputType.text,
                    },
                    decoration: InputDecoration(
                      labelText: labels[i],
                      border: const OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final input = value?.trim() ?? '';
                      if ((i < 3 || (widget.registering && i == 3)) &&
                          input.isEmpty) {
                        return 'Required field';
                      }
                      if (i == 3 &&
                          input.isNotEmpty &&
                          !RegExp(r'^\+?[\d ()-]{7,20}$').hasMatch(input)) {
                        return 'Enter a valid contact number';
                      }
                      return i == 4 ? _emailError(input) : null;
                    },
                    maxLines: i == 1 || i == 6 ? 2 : 1,
                  ),
                ),
              TextFormField(
                controller: _roomTotal,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Total guest rooms',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final total = int.tryParse((value ?? '').trim());
                  if (total == null || total < 1) {
                    return 'Enter a positive room count';
                  }
                  if (total < widget.property.numberedRooms.length) {
                    return 'Total cannot be lower than the number of rooms entered';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              Text(
                'Cover photograph',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (_cover case final cover?)
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SafarPhoto(cover, height: 152),
                ),
              OutlinedButton.icon(
                onPressed: _pickingCover ? null : _pickCover,
                icon: const Icon(Icons.photo_library_outlined),
                label: Text(
                  _pickingCover ? 'Opening photos…' : 'Upload cover photo',
                ),
              ),
              for (final (asset, label) in const [
                ('guest_exterior', 'Property exterior'),
                ('guest_terrace', 'Valley terrace'),
                ('guest_room', 'Guest room'),
              ])
                if (widget.property.isDemoProperty)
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
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: FilledButton.icon(
          onPressed: _pickingCover ? null : _save,
          icon: Icon(widget.registering ? Icons.arrow_forward : Icons.check),
          label: Text(
            widget.registering ? 'Continue to room setup' : 'Save Property',
          ),
        ),
      ),
    );
  }
}
