import '../auth/safar_validation.dart';

import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/widgets/safar_logo.dart';
import '../../core/widgets/safar_photo.dart';

class TravelAgencyRegistration {
  const TravelAgencyRegistration({
    required this.ownerName,
    required this.ownerEmail,
    required this.ownerPhone,
    required this.name,
    required this.phone,
    required this.email,
    required this.address,
    required this.description,
    required this.operatingAreas,
    required this.coverImage,
    required this.password,
  });

  final String ownerName, ownerEmail, ownerPhone;
  final String name, phone, email, address, description, coverImage;
  final List<String> operatingAreas;
  final String password;
}

Future<TravelAgencyRegistration?> openTravelAgencyRegistration(
  BuildContext context,
) => Navigator.push<TravelAgencyRegistration>(
  context,
  MaterialPageRoute(builder: (_) => const TravelAgencyRegistrationScreen()),
);

class TravelAgencyRegistrationScreen extends StatefulWidget {
  const TravelAgencyRegistrationScreen({super.key});

  @override
  State<TravelAgencyRegistrationScreen> createState() =>
      _TravelAgencyRegistrationScreenState();
}

class _TravelAgencyRegistrationScreenState
    extends State<TravelAgencyRegistrationScreen> {
  final _form = GlobalKey<FormState>();
  final _owner = TextEditingController();
  final _ownerEmail = TextEditingController();
  final _ownerPhone = TextEditingController();
  final _agency = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _address = TextEditingController();
  final _description = TextEditingController();
  final _areas = TextEditingController();
  String _cover = 'intro_agency';
  bool _showPassword = false;

  @override
  void dispose() {
    _owner.dispose();
    _ownerEmail.dispose();
    _ownerPhone.dispose();
    _agency.dispose();
    _phone.dispose();
    _email.dispose();
    _password.dispose();
    _address.dispose();
    _description.dispose();
    _areas.dispose();
    super.dispose();
  }

  String? _required(String? value) =>
      (value ?? '').trim().isEmpty ? 'This field is required' : null;

  InputDecoration _input(String label, IconData icon, {String? hint}) =>
      InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon),
        filled: true,
        fillColor: const Color(0x3320383A),
        labelStyle: const TextStyle(color: Colors.white),
        hintStyle: const TextStyle(color: Color(0xBFFFFFFF)),
        prefixIconColor: const Color(0xFFC7FFF0),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Color(0x66C7FFF0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Color(0xFFC7FFF0), width: 1.6),
        ),
      );

  Widget _section(String title, String subtitle, IconData icon) => Row(
    children: [
      Icon(icon, color: const Color(0xFFC7FFF0)),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              subtitle,
              style: const TextStyle(color: Color(0xFFD6ECE8), fontSize: 12),
            ),
          ],
        ),
      ),
    ],
  );

  void _submit() {
    if (!_form.currentState!.validate()) return;
    final areas = _areas.text
        .split(',')
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList();
    Navigator.pop(
      context,
      TravelAgencyRegistration(
        ownerName: _owner.text.trim(),
        ownerEmail: _ownerEmail.text.trim(),
        ownerPhone: _ownerPhone.text.trim(),
        name: _agency.text.trim(),
        phone: _phone.text.trim(),
        email: _email.text.trim(),
        address: _address.text.trim(),
        description: _description.text.trim(),
        operatingAreas: areas,
        coverImage: _cover,
        password: _password.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBodyBehindAppBar: true,
    appBar: AppBar(
      title: const Text('Register Travel Agency'),
      backgroundColor: Colors.transparent,
      foregroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
    ),
    body: Stack(
      fit: StackFit.expand,
      children: [
        const SafarPhoto('intro_agency'),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x60101F20), Color(0xE8092D2E)],
              stops: [0, .48],
            ),
          ),
        ),
        SafeArea(
          child: Form(
            key: _form,
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(18, 68, 18, 28),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 500),
                  child: Column(
                    children: [
                      const SafarBrandCircle(size: 104, color: Colors.white),
                      const SizedBox(height: 8),
                      const Text(
                        'Bring your journeys to Safar',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'Set up your agency profile to organize tours and manage traveler bookings.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Color(0xFFE4F3F1)),
                      ),
                      const SizedBox(height: 18),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                          child: Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: const Color(0xC2183436),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: const Color(0x99C7FFF0),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _section(
                                  'Owner details',
                                  'Primary contact for this travel business',
                                  Icons.person_outline_rounded,
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  autovalidateMode:
                                      AutovalidateMode.onUserInteraction,
                                  controller: _owner,
                                  style: const TextStyle(color: Colors.white),
                                  textCapitalization: TextCapitalization.words,
                                  decoration: _input(
                                    'Owner full name',
                                    Icons.badge_outlined,
                                  ),
                                  validator: SafarValidation.name,
                                ),
                                const SizedBox(height: 10),
                                TextFormField(
                                  autovalidateMode:
                                      AutovalidateMode.onUserInteraction,
                                  controller: _ownerEmail,
                                  style: const TextStyle(color: Colors.white),
                                  keyboardType: TextInputType.emailAddress,
                                  decoration: _input(
                                    'Owner email address',
                                    Icons.mail_outline,
                                  ),
                                  validator: SafarValidation.email,
                                ),
                                const SizedBox(height: 10),
                                TextFormField(
                                  autovalidateMode:
                                      AutovalidateMode.onUserInteraction,
                                  controller: _ownerPhone,
                                  style: const TextStyle(color: Colors.white),
                                  keyboardType: TextInputType.phone,
                                  decoration: _input(
                                    'Owner contact number',
                                    Icons.phone_outlined,
                                  ),
                                  validator: SafarValidation.phone,
                                ),
                                const SizedBox(height: 16),
                                _section(
                                  'Agency details',
                                  'The details travelers will see on your profile',
                                  Icons.travel_explore_outlined,
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  autovalidateMode:
                                      AutovalidateMode.onUserInteraction,
                                  controller: _agency,
                                  style: const TextStyle(color: Colors.white),
                                  textCapitalization: TextCapitalization.words,
                                  decoration: _input(
                                    'Agency name',
                                    Icons.luggage_outlined,
                                  ),
                                  validator: SafarValidation.businessName,
                                ),
                                const SizedBox(height: 10),
                                TextFormField(
                                  autovalidateMode:
                                      AutovalidateMode.onUserInteraction,
                                  controller: _address,
                                  style: const TextStyle(color: Colors.white),
                                  decoration: _input(
                                    'Business address',
                                    Icons.location_on_outlined,
                                  ),
                                  validator: _required,
                                ),
                                const SizedBox(height: 10),
                                TextFormField(
                                  autovalidateMode:
                                      AutovalidateMode.onUserInteraction,
                                  controller: _description,
                                  style: const TextStyle(color: Colors.white),
                                  minLines: 2,
                                  maxLines: 4,
                                  decoration: _input(
                                    'Agency description',
                                    Icons.notes_rounded,
                                  ),
                                  validator: _required,
                                ),
                                const SizedBox(height: 10),
                                TextFormField(
                                  autovalidateMode:
                                      AutovalidateMode.onUserInteraction,
                                  controller: _phone,
                                  style: const TextStyle(color: Colors.white),
                                  keyboardType: TextInputType.phone,
                                  decoration: _input(
                                    'Phone / WhatsApp',
                                    Icons.call_outlined,
                                  ),
                                  validator: SafarValidation.businessPhone,
                                ),
                                const SizedBox(height: 10),
                                TextFormField(
                                  autovalidateMode:
                                      AutovalidateMode.onUserInteraction,
                                  controller: _email,
                                  style: const TextStyle(color: Colors.white),
                                  keyboardType: TextInputType.emailAddress,
                                  decoration: _input(
                                    'Agency email',
                                    Icons.alternate_email,
                                  ),
                                  validator: SafarValidation.email,
                                ),
                                const SizedBox(height: 10),
                                TextFormField(
                                  autovalidateMode:
                                      AutovalidateMode.onUserInteraction,
                                  controller: _password,
                                  style: const TextStyle(color: Colors.white),
                                  obscureText: !_showPassword,
                                  decoration:
                                      _input(
                                        'Create password',
                                        Icons.lock_outline_rounded,
                                      ).copyWith(
                                        suffixIcon: IconButton(
                                          onPressed: () => setState(
                                            () =>
                                                _showPassword = !_showPassword,
                                          ),
                                          icon: Icon(
                                            _showPassword
                                                ? Icons.visibility_off_outlined
                                                : Icons.visibility_outlined,
                                            color: const Color(0xFFC7FFF0),
                                          ),
                                        ),
                                      ),
                                  validator: (value) => (value?.length ?? 0) < 8
                                      ? 'Use at least 8 characters'
                                      : null,
                                ),
                                const SizedBox(height: 10),
                                TextFormField(
                                  autovalidateMode:
                                      AutovalidateMode.onUserInteraction,
                                  controller: _areas,
                                  style: const TextStyle(color: Colors.white),
                                  decoration: _input(
                                    'Operating areas',
                                    Icons.map_outlined,
                                    hint: 'Hunza, Skardu, Gilgit',
                                  ),
                                  validator: _required,
                                ),
                                const SizedBox(height: 16),
                                _section(
                                  'Agency banner',
                                  'Choose a cover image for your profile',
                                  Icons.photo_outlined,
                                ),
                                const SizedBox(height: 10),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(16),
                                  child: SizedBox(
                                    height: 125,
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        SafarPhoto(_cover),
                                        const DecoratedBox(
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              begin: Alignment.bottomCenter,
                                              end: Alignment.topCenter,
                                              colors: [
                                                Color(0xB0092D2E),
                                                Colors.transparent,
                                              ],
                                            ),
                                          ),
                                        ),
                                        Positioned(
                                          left: 12,
                                          bottom: 10,
                                          child: Text(
                                            _agency.text.isEmpty
                                                ? 'Agency cover preview'
                                                : _agency.text,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w800,
                                              fontSize: 16,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 9),
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    for (final image in [
                                      'intro_agency',
                                      'intro_traveler',
                                      'intro_plan',
                                      'intro_discover',
                                    ])
                                      InkWell(
                                        onTap: () =>
                                            setState(() => _cover = image),
                                        borderRadius: BorderRadius.circular(12),
                                        child: Container(
                                          width: 62,
                                          height: 48,
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            border: Border.all(
                                              color: _cover == image
                                                  ? const Color(0xFFC7FFF0)
                                                  : Colors.white54,
                                              width: _cover == image ? 2 : 1,
                                            ),
                                          ),
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              11,
                                            ),
                                            child: SafarPhoto(image),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 18),
                                FilledButton.icon(
                                  onPressed: _submit,
                                  icon: const Icon(
                                    Icons.business_center_outlined,
                                  ),
                                  label: const Text('Register agency'),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'After registration, log in using your agency email.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Color(0xFFD6ECE8),
                                    fontSize: 12,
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
