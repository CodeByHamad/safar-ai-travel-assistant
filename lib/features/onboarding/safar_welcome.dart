import '../../core/platform/safar_method_channel.dart';

import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../core/theme/safar_tokens.dart';
import '../../core/widgets/safar_logo.dart';
import '../../core/widgets/safar_photo.dart';
import '../auth/safar_auth_service.dart';
import '../auth/user_profile_repository.dart';
import '../auth/password_reset_dialog.dart';

const _safarNight = Color(0xFF092D2E);
const _safarMint = Color(0xFFC7FFF0);

enum SafarRole {
  traveler(
    'Traveler',
    'Explore, plan, and book your trips.',
    Icons.explore_outlined,
    'hunza',
  ),
  guestHouse(
    'Guest House',
    'Manage rooms, stays, and guest bookings.',
    Icons.bed_outlined,
    'guest_exterior',
  ),
  carRent(
    'Car Rent',
    'List vehicles and manage rental bookings.',
    Icons.directions_car_outlined,
    'car',
  ),
  travelAgency(
    'Travel Agency',
    'Offer tours and travel packages.',
    Icons.luggage_outlined,
    'package',
  );

  const SafarRole(this.label, this.description, this.icon, this.photo);

  final String label;
  final String description;
  final IconData icon;
  final String photo;

  String get introPhoto => switch (this) {
    traveler => 'intro_traveler',
    guestHouse => 'intro_business',
    carRent => 'intro_cars',
    travelAgency => 'intro_agency',
  };

  bool get hasDemo => true;
}

class SafarWelcome extends StatefulWidget {
  const SafarWelcome({
    super.key,
    required this.onEnter,
    required this.onRegisterGuestHouse,
    required this.onRegisterRentalCompany,
    required this.onRegisterTravelAgency,
    required this.onLogin,
    required this.onTravelerRegister,
    required this.onGoogleTraveler,
    this.onAppleTraveler,
    required this.onPasswordReset,
    this.incompleteProfile = false,
  });

  final void Function(SafarRole role, String? name) onEnter;
  final Future<bool> Function(BuildContext context) onRegisterGuestHouse;
  final Future<bool> Function(BuildContext context) onRegisterRentalCompany;
  final Future<bool> Function(BuildContext context) onRegisterTravelAgency;
  final Future<String?> Function({
    required SafarRole role,
    required String email,
    required String password,
  })
  onLogin;
  final Future<String?> Function({
    required String email,
    required String password,
    required String displayName,
    required String phone,
  })
  onTravelerRegister;
  final Future<String?> Function() onGoogleTraveler;
  final Future<String?> Function()? onAppleTraveler;
  final Future<String?> Function(String email) onPasswordReset;
  final bool incompleteProfile;

  @override
  State<SafarWelcome> createState() => _SafarWelcomeState();
}

class _SafarWelcomeState extends State<SafarWelcome> {
  static const _storage = SafarMethodChannel('safar/onboarding');
  static const _slides = [
    (
      'Discover Pakistan with Safar',
      'Plan your trip and find stays, rental cars, and tours along the way.',
      'intro_traveler',
    ),
    (
      'Welcome guests to your guest house',
      'Showcase your rooms, manage availability, and keep track of reservations.',
      'intro_business',
    ),
    (
      'Get your rental cars on the road',
      'Show travelers your fleet, rental rates, and driving options.',
      'intro_cars',
    ),
    (
      'Grow your travel agency',
      'Showcase your tours and packages to travelers planning their next trip.',
      'intro_agency',
    ),
  ];

  final _pages = PageController(keepPage: false);
  bool? _introComplete;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _loadIntro();
  }

  Future<void> _loadIntro() async {
    var completed = false;
    try {
      completed = await _storage.invokeMethod<bool>('isComplete') ?? false;
    } on MissingPluginException {
      // The introduction still works without platform storage.
    } on PlatformException {
      // Show the introduction if the preference cannot be read.
    }
    if (mounted) setState(() => _introComplete = completed);
  }

  Future<void> _finishIntro() async {
    setState(() => _introComplete = true);
    try {
      await _storage.invokeMethod<void>('complete');
    } on MissingPluginException {
      // The current session still remembers the choice.
    } on PlatformException {
      // The role picker remains available.
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _chooseRole(SafarRole role) async {
    final result = await Navigator.push<_Entry>(
      context,
      _accessRoute(
        context,
        _RoleAccess(
          role: role,
          onRegisterGuestHouse: widget.onRegisterGuestHouse,
          onRegisterRentalCompany: widget.onRegisterRentalCompany,
          onRegisterTravelAgency: widget.onRegisterTravelAgency,
          onLogin: widget.onLogin,
          onTravelerRegister: widget.onTravelerRegister,
          onGoogleTraveler: widget.onGoogleTraveler,
          onAppleTraveler: widget.onAppleTraveler,
          onPasswordReset: widget.onPasswordReset,
          onDemo: role.hasDemo
              ? () => Navigator.pop(context, const _Entry(demo: true))
              : null,
        ),
      ),
    );
    if (mounted && result?.demo == true) widget.onEnter(role, result!.name);
  }

  void _next() {
    if (_page == _slides.length - 1) {
      _finishIntro();
    } else if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(_page + 1);
    } else {
      _pages.nextPage(
        duration: SafarMotion.transition,
        curve: SafarMotion.enterCurve,
      );
    }
  }

  Widget _intro(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final theme = Theme.of(context);
    const ink = _safarNight;
    const accent = _safarMint;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: ink,
      ),
      child: Scaffold(
        backgroundColor: ink,
        body: Stack(
          fit: StackFit.expand,
          children: [
            PageView.builder(
              controller: _pages,
              itemCount: _slides.length,
              onPageChanged: (page) => setState(() => _page = page),
              itemBuilder: (context, index) {
                final (title, description, photo) = _slides[index];
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    AnimatedBuilder(
                      animation: _pages,
                      child: SafarPhoto(photo),
                      builder: (context, child) {
                        final position =
                            _pages.hasClients &&
                                _pages.position.hasContentDimensions
                            ? _pages.page ?? _page.toDouble()
                            : _page.toDouble();
                        final drift = reducedMotion
                            ? 0.0
                            : (index - position).clamp(-1.0, 1.0).toDouble() *
                                  24;
                        return ClipRect(
                          child: Transform.translate(
                            offset: Offset(drift, 0),
                            child: Transform.scale(
                              scale: reducedMotion ? 1 : 1.07,
                              child: child,
                            ),
                          ),
                        );
                      },
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0x80301810),
                            Colors.transparent,
                            Color(0xAD092D2E),
                            ink,
                          ],
                          stops: [0, .26, .63, .98],
                        ),
                      ),
                    ),
                    SafeArea(
                      minimum: const EdgeInsets.fromLTRB(24, 84, 24, 116),
                      child: LayoutBuilder(
                        builder: (context, constraints) =>
                            SingleChildScrollView(
                              reverse: true,
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: constraints.maxHeight,
                                ),
                                child: Align(
                                  alignment: AlignmentDirectional.bottomStart,
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 460,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      spacing: 12,
                                      children: [
                                        Text(
                                          title,
                                          style: theme.textTheme.headlineLarge
                                              ?.copyWith(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w800,
                                                height: 1.08,
                                              ),
                                        ),
                                        Text(
                                          description,
                                          style: theme.textTheme.bodyLarge
                                              ?.copyWith(
                                                color: accent,
                                                height: 1.4,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                      ),
                    ),
                  ],
                );
              },
            ),
            Positioned.fill(
              child: SafeArea(
                child: Align(
                  alignment: const Alignment(0, -.18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SafarBrandCircle(size: 228, color: Colors.white),
                      const SizedBox(height: 14),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 34),
                        child: Text(
                          'Every journey, made meaningful.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: accent,
                            fontWeight: FontWeight.w600,
                            shadows: const [
                              Shadow(color: Color(0xAA000000), blurRadius: 12),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              top: 0,
              end: 0,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 8, 22, 0),
                  child: TextButton(
                    onPressed: _finishIntro,
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      backgroundColor: const Color(0xA3092D2E),
                    ),
                    child: const Text('Skip'),
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              bottom: 0,
              start: 0,
              end: 0,
              child: SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 12,
                      children: [
                        Semantics(
                          label:
                              'Introduction page ${_page + 1} of ${_slides.length}',
                          child: Row(
                            spacing: 6,
                            children: [
                              for (
                                var index = 0;
                                index < _slides.length;
                                index++
                              )
                                Expanded(
                                  child: AnimatedContainer(
                                    duration: reducedMotion
                                        ? Duration.zero
                                        : SafarMotion.micro,
                                    height: 3,
                                    decoration: BoxDecoration(
                                      color: index == _page
                                          ? accent
                                          : const Color(0x5FE5F4F2),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        FilledButton.icon(
                          onPressed: _next,
                          iconAlignment: IconAlignment.end,
                          style: FilledButton.styleFrom(
                            foregroundColor: ink,
                            backgroundColor: accent,
                            minimumSize: const Size(0, 52),
                          ),
                          icon: const Icon(Icons.arrow_forward_rounded),
                          label: Text(
                            _page == _slides.length - 1
                                ? 'Get started'
                                : 'Next',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_introComplete == false) return _intro(context);
    if (_introComplete == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final theme = Theme.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: _safarNight,
      ),
      child: Scaffold(
        backgroundColor: _safarNight,
        body: Stack(
          fit: StackFit.expand,
          children: [
            const SafarPhoto('intro_discover'),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x58302521), Color(0x9D092D2E), _safarNight],
                  stops: [0, .36, .88],
                ),
              ),
            ),
            _AccessLayout(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    IconButton(
                      tooltip: 'Replay intro',
                      style: IconButton.styleFrom(
                        foregroundColor: _safarMint,
                        backgroundColor: const Color(0xBB092D2E),
                      ),
                      onPressed: () => setState(() {
                        _page = 0;
                        _introComplete = false;
                      }),
                      icon: const Icon(Icons.replay_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Column(
                  children: [
                    const SafarBrandCircle(size: 94, color: _safarMint),
                  ],
                ),
                const SizedBox(height: 14),
                _Entrance(
                  child: Column(
                    spacing: 10,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'How will you use Safar AI?',
                        style: theme.textTheme.headlineLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          height: 1.08,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      if (widget.incompleteProfile)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 8),
                          child: Text(
                            'Your account was created, but profile setup did not finish. Select the same role and submit registration again with the same email to resume.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Color(0xFFFFE1A6)),
                          ),
                        ),
                      const SizedBox(height: 6),
                      for (final role in SafarRole.values)
                        _RoleCard(role: role, onTap: () => _chooseRole(role)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _IntroWordmark extends StatelessWidget {
  const _IntroWordmark();

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xE9C7FFF0),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: _SafarWordmark(),
      ),
    ),
  );
}

class _Entry {
  const _Entry({this.name, this.demo = false});
  final String? name;
  final bool demo;
}

class _RoleAccess extends StatelessWidget {
  const _RoleAccess({
    required this.role,
    required this.onRegisterGuestHouse,
    required this.onRegisterRentalCompany,
    required this.onRegisterTravelAgency,
    required this.onLogin,
    required this.onTravelerRegister,
    required this.onGoogleTraveler,
    this.onAppleTraveler,
    required this.onPasswordReset,
    this.onDemo,
  });

  final SafarRole role;
  final Future<bool> Function(BuildContext context) onRegisterGuestHouse;
  final Future<bool> Function(BuildContext context) onRegisterRentalCompany;
  final Future<bool> Function(BuildContext context) onRegisterTravelAgency;
  final Future<String?> Function({
    required SafarRole role,
    required String email,
    required String password,
  })
  onLogin;
  final Future<String?> Function({
    required String email,
    required String password,
    required String displayName,
    required String phone,
  })
  onTravelerRegister;
  final Future<String?> Function() onGoogleTraveler;
  final Future<String?> Function()? onAppleTraveler;
  final Future<String?> Function(String email) onPasswordReset;
  final VoidCallback? onDemo;

  Future<void> _social(
    BuildContext context,
    Future<String?> Function() signIn,
  ) async {
    final error = await signIn();
    if (!context.mounted) return;
    if (error != null) {
      _showAuthError(context, error);
    } else {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  Future<void> _openForm(BuildContext context, {required bool register}) async {
    if (register && role == SafarRole.guestHouse) {
      final completed = await onRegisterGuestHouse(context);
      if (context.mounted && completed) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Guest house registered. Log in with your guest house email and password.',
            ),
          ),
        );
      }
      return;
    }
    if (register && role == SafarRole.carRent) {
      final completed = await onRegisterRentalCompany(context);
      if (context.mounted && completed) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Rental company registered. Log in with your company email and password.',
            ),
          ),
        );
      }
      return;
    }
    if (register && role == SafarRole.travelAgency) {
      final completed = await onRegisterTravelAgency(context);
      if (context.mounted && completed) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Travel agency registered. Log in with your agency email and password.',
            ),
          ),
        );
      }
      return;
    }
    final result = await Navigator.push<_Entry>(
      context,
      _accessRoute(
        context,
        _AccessForm(
          role: role,
          register: register,
          onSubmit: (email, password, name, phone) => register
              ? onTravelerRegister(
                  email: email,
                  password: password,
                  displayName: name,
                  phone: phone,
                )
              : onLogin(role: role, email: email, password: password),
          onGoogle: role == SafarRole.traveler
              ? () => _social(context, onGoogleTraveler)
              : null,
          onApple: role == SafarRole.traveler && onAppleTraveler != null
              ? () => _social(context, onAppleTraveler!)
              : null,
          onPasswordReset: onPasswordReset,
        ),
      ),
    );
    if (context.mounted && result != null) Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    return _AccessForm(
      role: role,
      register: false,
      onSubmit: (email, password, _, _) =>
          onLogin(role: role, email: email, password: password),
      onRegister: () => _openForm(context, register: true),
      onGoogle: role == SafarRole.traveler
          ? () => _social(context, onGoogleTraveler)
          : null,
      onApple: role == SafarRole.traveler && onAppleTraveler != null
          ? () => _social(context, onAppleTraveler!)
          : null,
      onPasswordReset: onPasswordReset,
      onDemo: onDemo,
    );
  }
}

class _AccessForm extends StatefulWidget {
  const _AccessForm({
    required this.role,
    required this.register,
    this.onRegister,
    this.onGoogle,
    this.onApple,
    this.onDemo,
    required this.onSubmit,
    this.onPasswordReset,
  });

  final SafarRole role;
  final bool register;
  final VoidCallback? onRegister;
  final Future<void> Function()? onGoogle;
  final Future<void> Function()? onApple;
  final VoidCallback? onDemo;
  final Future<String?> Function(
    String email,
    String password,
    String name,
    String phone,
  )
  onSubmit;
  final Future<String?> Function(String email)? onPasswordReset;

  @override
  State<_AccessForm> createState() => _AccessFormState();
}

class _AccessFormState extends State<_AccessForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _business = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _showPassword = false;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _business.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate() || _submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final error = await widget.onSubmit(
        _email.text.trim(),
        _password.text,
        _name.text.trim(),
        _phone.text.trim(),
      );
      if (!mounted) return;
      if (error == null) {
        Navigator.pop(
          context,
          _Entry(name: widget.register ? _name.text.trim() : null),
        );
      } else {
        setState(() => _error = error);
      }
    } catch (error) {
      if (mounted) setState(() => _error = _authErrorMessage(error));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _socialSignIn(Future<void> Function() action) async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => _error = _authErrorMessage(error));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _resetPassword() async {
    if (_submitting || widget.onPasswordReset == null) return;
    await showDialog<void>(
      context: context,
      builder: (_) => PasswordResetDialog(
        initialEmail: _email.text.trim(),
        onSend: widget.onPasswordReset!,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final role = widget.role;
    final businessRole = role != SafarRole.traveler;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(role.label),
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        titleTextStyle: Theme.of(context).appBarTheme.titleTextStyle
            ?.copyWith(color: Colors.white),
        surfaceTintColor: Colors.transparent,
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          SafarPhoto(role.introPhoto),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x40101F20),
                  Color(0xA5092D2E),
                  Color(0xEF092D2E),
                ],
                stops: [0, .32, .78],
              ),
            ),
          ),
          SafeArea(
            child: Form(
              key: _form,
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 72, 20, 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 14,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 2, 4, 4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            spacing: 7,
                            children: [
                              const SafarBrandCircle(
                                size: 118,
                                color: Colors.white,
                              ),
                              Text(
                                widget.register
                                    ? 'Join ${role.label}'
                                    : 'Welcome back',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium
                                    ?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      height: 1.08,
                                      shadows: const [
                                        Shadow(
                                          color: Color(0x88000000),
                                          blurRadius: 14,
                                        ),
                                      ],
                                    ),
                                textAlign: TextAlign.center,
                              ),
                              Text(
                                role.description,
                                style: Theme.of(context).textTheme.bodyLarge
                                    ?.copyWith(
                                      color: Colors.white,
                                      shadows: const [
                                        Shadow(
                                          color: Color(0xAA000000),
                                          blurRadius: 12,
                                        ),
                                      ],
                                    ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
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
                                spacing: 13,
                                children: [
                                  Text(
                                    widget.register
                                        ? 'Set up your ${role.label.toLowerCase()} account.'
                                        : 'Enter your account details below.',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          color: const Color(0xFFD6ECE8),
                                        ),
                                    textAlign: TextAlign.center,
                                  ),
                                  if (widget.register) ...[
                                    TextFormField(
                                      controller: _name,
                                      textCapitalization:
                                          TextCapitalization.words,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      cursorColor: _safarMint,
                                      decoration: _glassInputDecoration(
                                        labelText: businessRole
                                            ? 'Your full name'
                                            : 'Full name',
                                        prefixIcon: const Icon(
                                          Icons.person_outline_rounded,
                                        ),
                                      ),
                                      validator: (value) =>
                                          (value ?? '').trim().isEmpty
                                          ? 'Enter your name'
                                          : null,
                                    ),
                                    if (businessRole)
                                      TextFormField(
                                        controller: _business,
                                        textCapitalization:
                                            TextCapitalization.words,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w600,
                                        ),
                                        cursorColor: _safarMint,
                                        decoration: _glassInputDecoration(
                                          labelText: switch (role) {
                                            SafarRole.guestHouse =>
                                              'Guest house name',
                                            SafarRole.carRent =>
                                              'Car rental company name',
                                            SafarRole.travelAgency =>
                                              'Travel agency name',
                                            SafarRole.traveler =>
                                              'Business name',
                                          },
                                          prefixIcon: Icon(role.icon),
                                        ),
                                        validator: (value) =>
                                            (value ?? '').trim().isEmpty
                                            ? 'Enter your business name'
                                            : null,
                                      ),
                                    TextFormField(
                                      controller: _phone,
                                      keyboardType: TextInputType.phone,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      cursorColor: _safarMint,
                                      decoration: _glassInputDecoration(
                                        labelText: 'Phone number',
                                        prefixIcon: Icon(Icons.phone_outlined),
                                      ),
                                      validator: (value) =>
                                          (value ?? '').trim().length < 7
                                          ? 'Enter a valid phone number'
                                          : null,
                                    ),
                                  ],
                                  TextFormField(
                                    controller: _email,
                                    keyboardType: TextInputType.emailAddress,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    cursorColor: _safarMint,
                                    decoration: _glassInputDecoration(
                                      labelText: 'Email address',
                                      prefixIcon: Icon(
                                        Icons.mail_outline_rounded,
                                      ),
                                    ),
                                    validator: (value) =>
                                        RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                            .hasMatch(value?.trim() ?? '')
                                        ? null
                                        : 'Enter a valid email address',
                                  ),
                                  TextFormField(
                                    controller: _password,
                                    obscureText: !_showPassword,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    cursorColor: _safarMint,
                                    decoration: _glassInputDecoration(
                                      labelText: 'Password',
                                      prefixIcon: const Icon(
                                        Icons.lock_outline_rounded,
                                      ),
                                      suffixIcon: IconButton(
                                        tooltip: _showPassword
                                            ? 'Hide password'
                                            : 'Show password',
                                        icon: Icon(
                                          _showPassword
                                              ? Icons.visibility_off_outlined
                                              : Icons.visibility_outlined,
                                        ),
                                        onPressed: () => setState(
                                          () => _showPassword = !_showPassword,
                                        ),
                                      ),
                                    ),
                                    validator: (value) =>
                                        (value?.length ?? 0) < 8
                                        ? 'Use at least 8 characters'
                                        : null,
                                  ),
                                  if (!widget.register)
                                    Align(
                                      alignment: AlignmentDirectional.centerEnd,
                                      child: TextButton(
                                        onPressed: _submitting
                                            ? null
                                            : _resetPassword,
                                        style: TextButton.styleFrom(
                                          foregroundColor: _safarMint,
                                        ),
                                        child: const Text('Forgot password?'),
                                      ),
                                    ),
                                  if (_error != null)
                                    Text(
                                      _error!,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Color(0xFFFFC2B8),
                                      ),
                                    ),
                                  FilledButton.icon(
                                    onPressed: _submitting ? null : _submit,
                                    icon: Icon(
                                      widget.register
                                          ? Icons.person_add_alt_1_rounded
                                          : Icons.login_rounded,
                                    ),
                                    label: Text(
                                      widget.register
                                          ? 'Create account'
                                          : 'Log in',
                                    ),
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size(0, 52),
                                    ),
                                  ),
                                  if (!widget.register) ...[
                                    Row(
                                      children: [
                                        const Expanded(child: Divider()),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                          ),
                                          child: Text(
                                            'Continue with',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                  color: const Color(
                                                    0xFFE4F3F1,
                                                  ),
                                                ),
                                            textAlign: TextAlign.center,
                                          ),
                                        ),
                                        const Expanded(child: Divider()),
                                      ],
                                    ),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            onPressed:
                                                _submitting ||
                                                    widget.onGoogle == null
                                                ? null
                                                : () => _socialSignIn(
                                                    widget.onGoogle!,
                                                  ),
                                            icon: const Text(
                                              'G',
                                              style: TextStyle(
                                                fontSize: 19,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            label: const Text(
                                              'Google',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: Colors.white,
                                              minimumSize: const Size(0, 48),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                  ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            onPressed:
                                                _submitting ||
                                                    widget.onApple == null
                                                ? null
                                                : () => _socialSignIn(
                                                    widget.onApple!,
                                                  ),
                                            icon: const Icon(
                                              Icons.apple_rounded,
                                              size: 21,
                                            ),
                                            label: const Text(
                                              'Apple',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: Colors.white,
                                              minimumSize: const Size(0, 48),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                  ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    Wrap(
                                      alignment: WrapAlignment.center,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          "Don't have an account?",
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                color: const Color(0xFFD6ECE8),
                                              ),
                                        ),
                                        TextButton(
                                          onPressed: widget.onRegister,
                                          style: TextButton.styleFrom(
                                            foregroundColor: _safarMint,
                                          ),
                                          child: const Text('Register now'),
                                        ),
                                      ],
                                    ),
                                    if (widget.onDemo case final onDemo?)
                                      Center(
                                        child: TextButton(
                                          onPressed: onDemo,
                                          style: TextButton.styleFrom(
                                            foregroundColor: _safarMint,
                                          ),
                                          child: const Text('Explore demo'),
                                        ),
                                      ),
                                  ],
                                  if (!role.hasDemo)
                                    Text(
                                      'Create an account to continue as ${role.label.toLowerCase()}.',
                                      textAlign: TextAlign.center,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: const Color(0xFFD6ECE8),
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
}

InputDecoration _glassInputDecoration({
  required String labelText,
  required Widget prefixIcon,
  Widget? suffixIcon,
}) => InputDecoration(
  labelText: labelText,
  labelStyle: const TextStyle(
    color: Color(0xFFE4F3F1),
    fontWeight: FontWeight.w500,
  ),
  floatingLabelStyle: const TextStyle(
    color: _safarMint,
    fontWeight: FontWeight.w700,
  ),
  prefixIcon: IconTheme(
    data: const IconThemeData(color: Color(0xFFC7DED9)),
    child: prefixIcon,
  ),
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
    borderSide: const BorderSide(color: _safarMint, width: 1.6),
  ),
  errorBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: Color(0xFFFFB4AB)),
  ),
  focusedErrorBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: Color(0xFFFFB4AB), width: 1.6),
  ),
);

class _AccessLayout extends StatelessWidget {
  const _AccessLayout({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            spacing: 14,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    ),
  );
}

Route<_Entry> _accessRoute(BuildContext context, Widget page) {
  final duration = MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : SafarMotion.transition;
  return PageRouteBuilder<_Entry>(
    transitionDuration: duration,
    reverseTransitionDuration: duration,
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final progress = animation.drive(
        CurveTween(curve: SafarMotion.enterCurve),
      );
      return FadeTransition(
        opacity: progress,
        child: SlideTransition(
          position: progress.drive(
            Tween(begin: const Offset(.04, 0), end: Offset.zero),
          ),
          child: child,
        ),
      );
    },
  );
}

String _authErrorMessage(Object error) {
  if (error is SelectedRoleMismatchException) {
    return 'This account belongs to a different Safar role. Choose the role used when you registered.';
  }
  if (error is IncompleteSafarProfileException) {
    return 'Your account profile is incomplete. Please retry registration with the same email or contact support.';
  }
  if (error is GoogleTokenUnavailableException) {
    return 'Google sign-in could not get an authentication token. Try again.';
  }
  if (error is ProfileRoleMismatchException) {
    return 'This account already has a different role and cannot be changed.';
  }
  if (error is FirebaseAuthException) {
    return switch (error.code) {
      'email-already-in-use' =>
        'An account with this email already exists. Log in instead.',
      'invalid-email' => 'Enter a valid email address.',
      'weak-password' =>
        'Choose a stronger password with at least 8 characters.',
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' => 'Email or password is incorrect.',
      'network-request-failed' =>
        'Network error. Check your connection and try again.',
      'too-many-requests' => 'Too many attempts. Wait a little and try again.',
      _ => 'Authentication could not be completed. Please try again.',
    };
  }
  if (error is FirebaseException) {
    if (error.code == 'permission-denied') {
      return 'Your profile could not be saved because Firestore access was denied. Check the Firebase security rules.';
    }
    if (error.code == 'unavailable' || error.code == 'deadline-exceeded') {
      return 'Network error while saving your profile. Try again; your authentication account can be recovered.';
    }
  }
  if (error is GoogleSignInException) {
    return googleSignInFailureMessage(error);
  }
  return 'Something went wrong. Please try again.';
}

void _showAuthError(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

class _SafarWordmark extends StatelessWidget {
  const _SafarWordmark();

  @override
  Widget build(BuildContext context) => const SafarLogo(height: 42);
}

class _WelcomeHero extends StatelessWidget {
  const _WelcomeHero({
    required this.photo,
    required this.title,
    required this.minimumHeight,
    this.description,
    this.showBrand = false,
  });

  final String photo;
  final String title;
  final double minimumHeight;
  final String? description;
  final bool showBrand;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(SafarCorners.feature),
      child: Stack(
        children: [
          Positioned.fill(child: SafarPhoto(photo)),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x14304445),
                    Color(0x440B292C),
                    Color(0xF008272A),
                  ],
                  stops: [0, .35, 1],
                ),
              ),
            ),
          ),
          Container(
            width: double.infinity,
            constraints: BoxConstraints(minHeight: minimumHeight),
            padding: const EdgeInsets.all(20),
            alignment: AlignmentDirectional.bottomStart,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                if (showBrand)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: BorderRadius.circular(SafarCorners.control),
                    ),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      child: _SafarWordmark(),
                    ),
                  ),
                Text(
                  title,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    height: 1.08,
                  ),
                ),
                if (description case final description?)
                  Text(
                    description,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      height: 1.35,
                      color: const Color(0xFFE5F4F2),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({required this.role, required this.onTap});

  final SafarRole role;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final photo = switch (role) {
      SafarRole.traveler => 'intro_traveler',
      SafarRole.guestHouse => 'intro_business',
      SafarRole.carRent => 'intro_cars',
      SafarRole.travelAgency => 'intro_agency',
    };
    return Card.outlined(
      margin: EdgeInsets.zero,
      color: const Color(0xF0133B3C),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0x4EC7FFF0)),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        splashColor: const Color(0x35C7FFF0),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(SafarCorners.control),
          child: SizedBox.square(
            dimension: 46,
            child: Stack(
              fit: StackFit.expand,
              children: [
                SafarPhoto(photo),
                const ColoredBox(color: Color(0x66082326)),
                Icon(role.icon, color: Colors.white, size: 23),
              ],
            ),
          ),
        ),
        title: Text(
          role.label,
          style: theme.textTheme.titleMedium?.copyWith(color: Colors.white),
        ),
        subtitle: Text(
          role.description,
          style: theme.textTheme.bodySmall?.copyWith(
            color: const Color(0xFFCCE8E3),
          ),
        ),
        trailing: const Icon(
          Icons.arrow_forward_rounded,
          color: _safarMint,
          size: 19,
        ),
        onTap: onTap,
      ),
    );
  }
}

class _Entrance extends StatelessWidget {
  const _Entrance({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: SafarMotion.entrance,
      curve: SafarMotion.enterCurve,
      child: child,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 14 * (1 - value)),
          child: child,
        ),
      ),
    );
  }
}
