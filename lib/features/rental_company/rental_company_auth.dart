import '../auth/safar_validation.dart';

import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/widgets/safar_logo.dart';
import '../../core/widgets/safar_photo.dart';

const _mint = Color(0xFFC7FFF0);

class RentalCompanyRegistration {
  const RentalCompanyRegistration({
    required this.ownerName,
    required this.ownerEmail,
    required this.ownerPhone,
    required this.name,
    required this.phone,
    required this.email,
    required this.address,
    required this.description,
    required this.operatingLocations,
    required this.fleetSize,
    required this.coverImage,
    required this.password,
  });

  final String ownerName,
      ownerEmail,
      ownerPhone,
      name,
      phone,
      email,
      address,
      description;
  final List<String> operatingLocations;
  final int fleetSize;
  final String coverImage;
  final String password;
}

Future<RentalCompanyRegistration?> openRentalCompanyRegistration(
  BuildContext context,
) => Navigator.push<RentalCompanyRegistration>(
  context,
  MaterialPageRoute(builder: (_) => const RentalCompanyRegistrationScreen()),
);

class RentalCompanyRegistrationScreen extends StatefulWidget {
  const RentalCompanyRegistrationScreen({super.key});

  @override
  State<RentalCompanyRegistrationScreen> createState() =>
      _RentalCompanyRegistrationScreenState();
}

class _RentalCompanyRegistrationScreenState
    extends State<RentalCompanyRegistrationScreen> {
  final _form = GlobalKey<FormState>();
  final _owner = TextEditingController();
  final _ownerEmail = TextEditingController();
  final _ownerPhone = TextEditingController();
  final _company = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _address = TextEditingController();
  final _description = TextEditingController();
  final _locations = TextEditingController();
  final _fleet = TextEditingController();
  String _cover = 'intro_cars';
  bool _showPassword = false;

  @override
  void dispose() {
    _owner.dispose();
    _ownerEmail.dispose();
    _ownerPhone.dispose();
    _company.dispose();
    _phone.dispose();
    _email.dispose();
    _password.dispose();
    _address.dispose();
    _description.dispose();
    _locations.dispose();
    _fleet.dispose();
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
        prefixIconColor: _mint,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Color(0x66C7FFF0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: _mint, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Color(0xFFFFAAA0)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Color(0xFFFFAAA0), width: 1.5),
        ),
      );

  Widget _section(String title, IconData icon, String subtitle) => Padding(
    padding: const EdgeInsets.only(top: 5, bottom: 1),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: _mint),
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
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: const TextStyle(color: Color(0xFFD6ECE8), fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  void _submit() {
    if (!_form.currentState!.validate()) return;
    final areas = _locations.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    Navigator.pop(
      context,
      RentalCompanyRegistration(
        ownerName: _owner.text.trim(),
        ownerEmail: _ownerEmail.text.trim(),
        ownerPhone: _ownerPhone.text.trim(),
        name: _company.text.trim(),
        phone: _phone.text.trim(),
        email: _email.text.trim(),
        address: _address.text.trim(),
        description: _description.text.trim(),
        operatingLocations: areas,
        fleetSize: int.parse(_fleet.text.trim()),
        coverImage: _cover,
        password: _password.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBodyBehindAppBar: true,
    appBar: AppBar(
      title: const Text('Register Car Rental Company'),
      backgroundColor: Colors.transparent,
      foregroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
    ),
    body: Stack(
      fit: StackFit.expand,
      children: [
        const SafarPhoto('intro_cars'),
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
                      const SafarBrandCircle(size: 108, color: Colors.white),
                      const SizedBox(height: 8),
                      const Text(
                        'Put your fleet on the map',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Create a company profile to manage vehicles and rental bookings with Safar.',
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
                              spacing: 12,
                              children: [
                                _section(
                                  'Owner details',
                                  Icons.person_outline_rounded,
                                  'Primary contact for this rental business',
                                ),
                                TextFormField(
                                  autovalidateMode:
                                      AutovalidateMode.onUserInteraction,
                                  controller: _owner,
                                  textCapitalization: TextCapitalization.words,
                                  style: const TextStyle(color: Colors.white),
                                  decoration: _input(
                                    'Owner full name',
                                    Icons.badge_outlined,
                                  ),
                                  validator: SafarValidation.name,
                                ),
                                TextFormField(
                                  autovalidateMode:
                                      AutovalidateMode.onUserInteraction,
                                  controller: _ownerEmail,
                                  keyboardType: TextInputType.emailAddress,
                                  style: const TextStyle(color: Colors.white),
                                  decoration: _input(
                                    'Owner email address',
                                    Icons.mail_outline_rounded,
                                  ),
                                  validator: SafarValidation.email,
                                ),
                                TextFormField(
                                  autovalidateMode:
                                      AutovalidateMode.onUserInteraction,
                                  controller: _ownerPhone,
                                  keyboardType: TextInputType.phone,
                                  style: const TextStyle(color: Colors.white),
                                  decoration: _input(
                                    'Owner contact number',
                                    Icons.phone_outlined,
                                  ),
                                  validator: SafarValidation.phone,
                                ),
                                const SizedBox(height: 2),
                                _section(
                                  'Rental company details',
                                  Icons.directions_car_outlined,
                                  'The information travelers will see on your profile',
                                ),
                                TextFormField(
                                  autovalidateMode:
                                      AutovalidateMode.onUserInteraction,
                                  controller: _company,
                                  textCapitalization: TextCapitalization.words,
                                  style: const TextStyle(color: Colors.white),
                                  decoration: _input(
                                    'Company name',
                                    Icons.business_outlined,
                                  ),
                                  validator: SafarValidation.businessName,
                                ),
                                TextFormField(
                                  autovalidateMode:
                                      AutovalidateMode.onUserInteraction,
                                  controller: _address,
                                  textCapitalization: TextCapitalization.words,
                                  style: const TextStyle(color: Colors.white),
                                  decoration: _input(
                                    'Business address',
                                    Icons.location_on_outlined,
                                  ),
                                  validator: _required,
                                ),
                                TextFormField(
                                  autovalidateMode:
                                      AutovalidateMode.onUserInteraction,
                                  controller: _description,
                                  minLines: 2,
                                  maxLines: 4,
                                  style: const TextStyle(color: Colors.white),
                                  decoration: _input(
                                    'Company description',
                                    Icons.notes_rounded,
                                    hint: 'Describe your fleet and rental service',
                                  ),
                                  validator: _required,
                                ),
                                TextFormField(
                                  autovalidateMode:
                                      AutovalidateMode.onUserInteraction,
                                  controller: _phone,
                                  keyboardType: TextInputType.phone,
                                  style: const TextStyle(color: Colors.white),
                                  decoration: _input(
                                    'Company phone / WhatsApp',
                                    Icons.chat_outlined,
                                  ),
                                  validator: SafarValidation.businessPhone,
                                ),
                                TextFormField(
                                  autovalidateMode:
                                      AutovalidateMode.onUserInteraction,
                                  controller: _locations,
                                  textCapitalization: TextCapitalization.words,
                                  style: const TextStyle(color: Colors.white),
                                  decoration: _input(
                                    'Service areas',
                                    Icons.map_outlined,
                                    hint: 'Gilgit, Hunza, Skardu',
                                  ),
                                  validator: _required,
                                ),
                                TextFormField(
                                  autovalidateMode:
                                      AutovalidateMode.onUserInteraction,
                                  controller: _fleet,
                                  keyboardType: TextInputType.number,
                                  style: const TextStyle(color: Colors.white),
                                  decoration: _input(
                                    'Vehicles in your fleet',
                                    Icons.directions_car_filled_outlined,
                                  ),
                                  validator: (v) =>
                                      (int.tryParse((v ?? '').trim()) ?? 0) < 1
                                      ? 'Enter at least one vehicle'
                                      : null,
                                ),
                                const SizedBox(height: 2),
                                _section(
                                  'Login details',
                                  Icons.lock_outline_rounded,
                                  'Use these credentials to log in to your company account',
                                ),
                                TextFormField(
                                  autovalidateMode:
                                      AutovalidateMode.onUserInteraction,
                                  controller: _email,
                                  keyboardType: TextInputType.emailAddress,
                                  style: const TextStyle(color: Colors.white),
                                  decoration: _input(
                                    'Company email address',
                                    Icons.mail_outline_rounded,
                                  ),
                                  validator: SafarValidation.email,
                                ),
                                TextFormField(
                                  autovalidateMode:
                                      AutovalidateMode.onUserInteraction,
                                  controller: _password,
                                  obscureText: !_showPassword,
                                  style: const TextStyle(color: Colors.white),
                                  decoration:
                                      _input(
                                        'Password',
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
                                            color: _mint,
                                          ),
                                        ),
                                      ),
                                  validator: (v) => (v?.length ?? 0) < 8
                                      ? 'Use at least 8 characters'
                                      : null,
                                ),
                                _section(
                                  'Company image',
                                  Icons.photo_library_outlined,
                                  'Choose a cover image for your rental profile',
                                ),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(16),
                                  child: SafarPhoto(_cover, height: 155),
                                ),
                                SizedBox(
                                  height: 82,
                                  child: ListView(
                                    scrollDirection: Axis.horizontal,
                                    children: [
                                      for (final (asset, label) in const [
                                        ('intro_cars', 'Fleet'),
                                        ('rental_cross', 'SUV'),
                                        ('car', 'Road trip'),
                                      ])
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            right: 9,
                                          ),
                                          child: InkWell(
                                            onTap: () =>
                                                setState(() => _cover = asset),
                                            borderRadius: BorderRadius.circular(
                                              13,
                                            ),
                                            child: Container(
                                              width: 112,
                                              clipBehavior: Clip.antiAlias,
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(13),
                                                border: Border.all(
                                                  color: _cover == asset
                                                      ? _mint
                                                      : const Color(0x66FFFFFF),
                                                  width: _cover == asset
                                                      ? 2
                                                      : 1,
                                                ),
                                              ),
                                              child: Stack(
                                                fit: StackFit.expand,
                                                children: [
                                                  SafarPhoto(asset),
                                                  Align(
                                                    alignment:
                                                        Alignment.bottomCenter,
                                                    child: Container(
                                                      color: const Color(
                                                        0xAA092D2E,
                                                      ),
                                                      height: 25,
                                                      alignment:
                                                          Alignment.center,
                                                      child: Text(
                                                        label,
                                                        style: const TextStyle(
                                                          color: Colors.white,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          fontSize: 12,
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
                                FilledButton.icon(
                                  onPressed: _submit,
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
