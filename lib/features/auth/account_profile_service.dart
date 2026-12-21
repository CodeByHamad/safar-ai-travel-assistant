import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import 'registration_cover_uploader.dart';
import 'safar_auth_service.dart';
import 'safar_user_profile.dart';
import 'user_profile_repository.dart';

class AccountProfileService {
  AccountProfileService({
    FirebaseAuth? auth,
    UserProfileRepository? profiles,
    RegistrationCoverUploader? uploader,
  }) : _authOverride = auth,
       _profilesOverride = profiles,
       _uploader = uploader ?? RegistrationCoverUploader();
  final FirebaseAuth? _authOverride;
  final UserProfileRepository? _profilesOverride;
  final RegistrationCoverUploader _uploader;
  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;
  UserProfileRepository get _profiles =>
      _profilesOverride ?? UserProfileRepository();
  bool get authenticated =>
      (_authOverride != null || Firebase.apps.isNotEmpty) &&
      _auth.currentUser != null;
  bool get passwordAccount =>
      authenticated &&
      _auth.currentUser!.providerData.any((p) => p.providerId == 'password');

  Future<SafarUserProfile> load() async {
    final user = _auth.currentUser;
    if (user == null) throw const IncompleteSafarProfileException();
    await user.reload();
    final current = _auth.currentUser!;
    final profile = await _profiles.load(current.uid);
    if (profile == null || !profile.isComplete)
      throw const IncompleteSafarProfileException();
    if (current.email != null && profile.email != current.email) {
      await current.getIdToken(true);
      await _profiles.syncVerifiedEmail(current.uid, current.email!);
      return (await _profiles.load(current.uid))!;
    }
    return profile;
  }

  Future<SafarUserProfile> save({
    required String name,
    required String phone,
    String? photo,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw const IncompleteSafarProfileException();
    if (name.trim().isEmpty || name.trim().length > 100)
      throw ArgumentError('Enter a name up to 100 characters.');
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (!RegExp(r'^\+?[0-9 ()-]{7,24}$').hasMatch(phone.trim()) ||
        digits.length < 7 ||
        digits.length > 15) {
      throw ArgumentError('Enter a valid phone number.');
    }
    final url = photo == null
        ? null
        : await _uploader.uploadAvatar(user, photo);
    if (_auth.currentUser?.uid != user.uid)
      throw const IncompleteSafarProfileException();
    await _profiles.updateUserProfile(
      user.uid,
      displayName: name.trim(),
      phone: phone.trim(),
      profileImageUrl: url,
    );
    // Firestore is the profile's source of truth. Auth metadata is synchronized
    // when possible, but a metadata outage must not report a saved profile lost.
    try {
      await user.updateDisplayName(name.trim());
      if (url != null) await user.updatePhotoURL(url);
    } on FirebaseAuthException {
      /* Profile remains safely persisted. */
    }
    return (await _profiles.load(user.uid))!;
  }

  Future<void> requestEmailChange(String email) async {
    final user = _auth.currentUser;
    if (user == null) throw const IncompleteSafarProfileException();
    final next = email.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(next))
      throw ArgumentError('Enter a valid email address.');
    if (next.toLowerCase() == user.email?.toLowerCase())
      throw ArgumentError('Enter a different email address.');
    // Never write an unverified client-supplied email to the Firestore profile.
    await user.verifyBeforeUpdateEmail(next);
  }

  Future<void> reauthenticate({String? password}) => SafarAuthService(
    auth: _auth,
    profiles: _profiles,
  ).reauthenticateForProfile(password: password);
}

String accountProfileError(Object error) {
  if (error is RegistrationCoverException) return error.message;
  if (error is ArgumentError) return '${error.message}';
  if (error is FirebaseAuthException)
    return switch (error.code) {
      'requires-recent-login' =>
        'Please verify your identity before changing your email.',
      'email-already-in-use' =>
        'That email is already used by another account.',
      'invalid-email' => 'Enter a valid email address.',
      'wrong-password' ||
      'invalid-credential' => 'Your current password could not be verified.',
      'user-mismatch' => 'Choose the account you are currently signed in with.',
      'network-request-failed' => 'Check your connection and try again.',
      'too-many-requests' => 'Too many requests. Wait a little and try again.',
      _ => 'Your account could not be updated (${error.code}). Try again.',
    };
  return 'Your profile could not be updated. Check your connection and try again.';
}
