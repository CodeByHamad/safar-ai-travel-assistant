import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/platform/safar_method_channel.dart';
import '../../core/widgets/safar_photo.dart';
import 'account_profile_service.dart';
import 'safar_user_profile.dart';
import 'safar_user_role.dart';

class TravelerAccountCard extends StatefulWidget {
  const TravelerAccountCard({
    super.key,
    required this.name,
    required this.onNameSaved,
    this.fallbackSave,
    this.service,
  });
  final String name;
  final ValueChanged<String> onNameSaved;
  final Future<void> Function(String)? fallbackSave;
  final AccountProfileService? service;
  @override
  State<TravelerAccountCard> createState() => _TravelerAccountCardState();
}

class _TravelerAccountCardState extends State<TravelerAccountCard> {
  late final _service = widget.service ?? AccountProfileService();
  late Future<SafarUserProfile> _profile = _load();
  SafarUserProfile? _demo;

  Future<SafarUserProfile> _load() async => _service.authenticated
      ? _service.load()
      : _demo ??
            SafarUserProfile(
              uid: 'demo',
              role: SafarUserRole.traveler,
              email: '',
              displayName: widget.name.isEmpty ? 'Traveler' : widget.name,
              phone: '',
              authProviders: const [],
              profileStatus: 'complete',
            );

  Future<void> _edit(SafarUserProfile profile) async {
    final saved = await Navigator.of(context).push<SafarUserProfile>(
      MaterialPageRoute(
        builder: (_) => AccountProfileEditor(
          profile: profile,
          service: _service,
          fallbackSave: widget.fallbackSave,
        ),
      ),
    );
    if (!mounted) return;
    if (saved == null) {
      if (_service.authenticated)
        setState(() {
          _profile = _load();
        });
      return;
    }
    setState(() {
      _demo = saved;
      _profile = Future.value(saved);
    });
    widget.onNameSaved(saved.displayName);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<SafarUserProfile>(
    future: _profile,
    builder: (context, snapshot) {
      final profile = snapshot.data;
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              if (snapshot.hasError) ...[
                const Icon(CupertinoIcons.exclamationmark_circle, size: 36),
                const SizedBox(height: 12),
                const Text('Your profile could not be loaded.'),
                TextButton(
                  onPressed: () => setState(() {
                    _profile = _load();
                  }),
                  child: const Text('Retry'),
                ),
              ] else if (profile == null)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                )
              else ...[
                _Avatar(
                  source: profile.profileImageUrl,
                  name: profile.displayName,
                  size: 88,
                ),
                const SizedBox(height: 14),
                Text(
                  profile.displayName,
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                if (profile.email.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(profile.email, textAlign: TextAlign.center),
                  ),
                if (profile.phone?.isNotEmpty == true)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(profile.phone!),
                  ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => _edit(profile),
                    icon: const Icon(CupertinoIcons.pencil),
                    label: const Text('Edit Profile'),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

class AccountProfileEditor extends StatefulWidget {
  const AccountProfileEditor({
    super.key,
    required this.profile,
    required this.service,
    this.fallbackSave,
  });
  final SafarUserProfile profile;
  final AccountProfileService service;
  final Future<void> Function(String)? fallbackSave;
  @override
  State<AccountProfileEditor> createState() => _AccountProfileEditorState();
}

class _AccountProfileEditorState extends State<AccountProfileEditor> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.profile.displayName);
  late final _phone = TextEditingController(text: widget.profile.phone);
  late var _profile = widget.profile;
  late String? _photo = widget.profile.profileImageUrl;
  bool _saving = false;
  bool _picking = false;
  bool _refreshing = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    if (_picking || _saving) return;
    setState(() => _picking = true);
    try {
      final selected = await const SafarMethodChannel('safar/room_photos')
          .invokeMethod<String>('pickRoomPhoto');
      if (mounted && selected != null) setState(() => _photo = selected);
    } catch (error) {
      if (mounted)
        setState(
          () => _error = error is PlatformException
              ? error.message
              : 'The photo picker could not be opened.',
        );
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final SafarUserProfile saved;
      if (widget.service.authenticated) {
        saved = await widget.service.save(
          name: _name.text,
          phone: _phone.text,
          photo: _photo,
        );
      } else {
        await widget.fallbackSave?.call(_name.text.trim());
        saved = SafarUserProfile(
          uid: _profile.uid,
          role: _profile.role,
          email: _profile.email,
          displayName: _name.text.trim(),
          phone: _phone.text.trim(),
          authProviders: _profile.authProviders,
          profileStatus: _profile.profileStatus,
          profileImageUrl: _photo,
        );
      }
      if (!mounted) return;
      Navigator.pop(context, saved);
    } catch (error) {
      if (mounted) setState(() => _error = accountProfileError(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _refresh() async {
    setState(() {
      _refreshing = true;
      _error = null;
    });
    try {
      final profile = await widget.service.load();
      if (mounted) setState(() => _profile = profile);
    } catch (error) {
      if (mounted) setState(() => _error = accountProfileError(error));
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Edit Profile')),
    body: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Center(
                child: Column(
                  children: [
                    _Avatar(source: _photo, name: _name.text, size: 108),
                    TextButton.icon(
                      onPressed: _picking || _saving ? null : _pick,
                      icon: const Icon(CupertinoIcons.camera),
                      label: Text(
                        _picking ? 'Opening Photos...' : 'Change Photo',
                      ),
                    ),
                    const Text('JPEG, PNG or WebP · Up to 5 MB'),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Personal Details',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 20),
                      TextFormField(
                        controller: _name,
                        enabled: !_saving,
                        textCapitalization: TextCapitalization.words,
                        maxLength: 100,
                        decoration: const InputDecoration(
                          labelText: 'Full Name',
                          prefixIcon: Icon(CupertinoIcons.person),
                        ),
                        validator: (s) => (s ?? '').trim().isEmpty
                            ? 'Enter your name.'
                            : null,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _phone,
                        enabled: !_saving,
                        keyboardType: TextInputType.phone,
                        maxLength: 24,
                        decoration: const InputDecoration(
                          labelText: 'Phone Number',
                          prefixIcon: Icon(CupertinoIcons.phone),
                        ),
                        validator: (s) {
                          final digits = (s ?? '').replaceAll(
                            RegExp(r'\D'),
                            '',
                          );
                          return digits.length < 7 ||
                                  digits.length > 15 ||
                                  !RegExp(r'^\+?[0-9 ()-]+$')
                                      .hasMatch((s ?? '').trim())
                              ? 'Enter a valid phone number.'
                              : null;
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Account Email',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 10),
                      SelectableText(
                        _profile.email.isEmpty
                            ? 'Sign in to manage your email address.'
                            : _profile.email,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'For your security, a new email becomes active only after you verify it. Your account role stays the same.',
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: !_saving && widget.service.authenticated
                                ? () => showDialog<void>(
                                    context: context,
                                    builder: (_) => _ChangeEmailDialog(
                                      service: widget.service,
                                    ),
                                  )
                                : null,
                            icon: const Icon(CupertinoIcons.mail),
                            label: const Text('Change Email'),
                          ),
                          TextButton.icon(
                            onPressed:
                                !_saving &&
                                    !_refreshing &&
                                    widget.service.authenticated
                                ? _refresh
                                : null,
                            icon: const Icon(CupertinoIcons.refresh),
                            label: Text(
                              _refreshing ? 'Refreshing...' : 'Refresh Profile',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (!widget.service.authenticated)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text(
                    'Demo changes are stored only in this session. Sign in to save your account details.',
                  ),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _saving || _picking ? null : _save,
                icon: _saving
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(CupertinoIcons.check_mark),
                label: Text(_saving ? 'Saving Changes...' : 'Save Changes'),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.source, required this.name, required this.size});
  final String? source;
  final String name;
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: ClipOval(
      child: source?.isNotEmpty == true
          ? SafarPhoto(source!, fit: BoxFit.cover)
          : CircleAvatar(
              backgroundColor: Theme.of(context).colorScheme.primaryContainer,
              child: Text(
                name.trim().isEmpty
                    ? 'S'
                    : name.trim().substring(0, 1).toUpperCase(),
                style: TextStyle(
                  fontSize: size * .36,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
    ),
  );
}

class _ChangeEmailDialog extends StatefulWidget {
  const _ChangeEmailDialog({required this.service});
  final AccountProfileService service;
  @override
  State<_ChangeEmailDialog> createState() => _ChangeEmailDialogState();
}

class _ChangeEmailDialogState extends State<_ChangeEmailDialog> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false, _reauth = false, _sent = false;
  String? _error;
  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_reauth)
        await widget.service.reauthenticate(password: _password.text);
      await widget.service.requestEmailChange(_email.text);
      if (mounted) setState(() => _sent = true);
    } catch (error) {
      if (mounted)
        setState(() {
          if (error is FirebaseAuthException &&
              error.code == 'requires-recent-login')
            _reauth = true;
          _error = accountProfileError(error);
        });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AlertDialog(
      title: Text(
        _sent
            ? 'Check Your New Email'
            : _reauth
            ? 'Verify Your Identity'
            : 'Change Email Address',
      ),
      content: SizedBox(
        width: 400,
        child: _sent
            ? Text(
                'A verification link was sent to ${_email.text.trim()}. Open it, then return and select Refresh Profile. Your email remains unchanged until you verify the new address.',
              )
            : Form(
                key: _form,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: _email,
                      enabled: !_busy && !_reauth,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'New Email Address',
                      ),
                      validator: (s) =>
                          RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                              .hasMatch((s ?? '').trim())
                          ? null
                          : 'Enter a valid email address.',
                    ),
                    if (_reauth && widget.service.passwordAccount) ...[
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _password,
                        enabled: !_busy,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Current Password',
                        ),
                        validator: (s) => (s ?? '').isEmpty
                            ? 'Enter your current password.'
                            : null,
                      ),
                    ],
                    if (_reauth && !widget.service.passwordAccount)
                      const Padding(
                        padding: EdgeInsets.only(top: 14),
                        child: Text(
                          'Continue with your current sign-in provider to confirm your identity.',
                        ),
                      ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          _error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
      ),
      actions: [
        if (!_sent)
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        FilledButton(
          onPressed: _busy
              ? null
              : _sent
              ? () => Navigator.pop(context)
              : _send,
          child: Text(
            _busy
                ? 'Please Wait...'
                : _sent
                ? 'Done'
                : _reauth
                ? 'Verify and Continue'
                : 'Send Verification',
          ),
        ),
      ],
    ),
  );
}
