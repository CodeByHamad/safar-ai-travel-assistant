import 'safar_validation.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'registration_cover_uploader.dart';
import 'safar_user_profile.dart';
import 'safar_user_role.dart';
import 'user_profile_repository.dart';

class SafarAuthService {
  SafarAuthService({
    FirebaseAuth? auth,
    UserProfileRepository? profiles,
    RegistrationCoverUploader? coverUploader,
    this.onEmailVerificationRequired,
    this.requireVerifiedEmail = true,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _profiles = profiles ?? UserProfileRepository(),
       _coverUploader = coverUploader ?? RegistrationCoverUploader();

  final Future<void> Function(User user)? onEmailVerificationRequired;
  final bool requireVerifiedEmail;
  final FirebaseAuth _auth;
  final UserProfileRepository _profiles;
  final RegistrationCoverUploader _coverUploader;
  static final GoogleSignIn _google = GoogleSignIn.instance;
  static Future<void>? _googleInitialization;

  late final Stream<User?> _sessionChanges = _auth.authStateChanges();
  Stream<User?> get authStateChanges => _sessionChanges;
  User? get currentUser => _auth.currentUser;

  Future<SafarUserProfile> register({
    required String email,
    required String password,
    required SafarUserRole role,
    required String displayName,
    String? phone,
    Map<String, dynamic>? businessProfile,
  }) async {
    SafarValidation.requireValid(SafarValidation.email(email));
    SafarValidation.requireValid(SafarValidation.name(displayName));
    SafarValidation.requireValid(
      role.isBusiness
          ? SafarValidation.businessPhone(phone)
          : SafarValidation.phone(phone),
    );
    SafarValidation.requireValid(SafarValidation.password(password));
    if (role.isBusiness) {
      if (businessProfile == null)
        throw ArgumentError('Business details are required.');
      SafarValidation.requireValid(
        SafarValidation.businessName(
          businessProfile['businessName'] as String?,
        ),
      );
      for (final field in ['email', 'ownerEmail']) {
        SafarValidation.requireValid(
          SafarValidation.email(businessProfile[field] as String?),
        );
      }
      SafarValidation.requireValid(
        SafarValidation.name(businessProfile['ownerName'] as String?),
      );
      for (final field in ['phone', 'ownerPhone']) {
        SafarValidation.requireValid(
          SafarValidation.businessPhone(businessProfile[field] as String?),
        );
      }
    }
    final address = email.trim();
    final current = _auth.currentUser;
    final user = current?.email?.toLowerCase() == address.toLowerCase()
        ? current!
        : await _registrationUser(address, password);
    final providers = user.providerData
        .map((item) => item.providerId)
        .toSet()
        .toList();
    await _profiles.ensurePendingProfile(
      uid: user.uid,
      role: role,
      email: user.email ?? address,
      displayName: displayName,
      phone: phone,
      authProviders: providers,
    );
    await _verifyEmail(user);
    final resolvedBusinessProfile = businessProfile == null
        ? null
        : Map<String, dynamic>.from(businessProfile);
    final cover = resolvedBusinessProfile?['coverImageRef'];
    if (role.isBusiness && cover is String && cover.isNotEmpty) {
      final profile = await _profiles.load(user.uid);
      final existingBusiness = profile?.isComplete == true
          ? await _profiles.loadBusiness(user.uid)
          : null;
      if (existingBusiness == null) {
        resolvedBusinessProfile!['coverImageRef'] = await _coverUploader.upload(
          user,
          cover,
        );
      }
    }
    await _profiles.createProfile(
      uid: user.uid,
      role: role,
      email: _auth.currentUser?.email ?? user.email ?? address,
      displayName: displayName,
      phone: phone,
      authProviders: providers,
      businessProfile: resolvedBusinessProfile,
    );
    return (await _profiles.load(user.uid))!;
  }

  Future<void> _verifyEmail(User user) async {
    if (!requireVerifiedEmail || user.emailVerified) return;
    try {
      final verify = onEmailVerificationRequired;
      if (verify == null) throw const EmailVerificationRequiredException();
      await verify(user);
      final current = _auth.currentUser;
      if (current?.uid != user.uid || !current!.emailVerified)
        throw const EmailVerificationRequiredException();
      final token = await current.getIdToken(true);
      if (token == null || token.isEmpty)
        throw const EmailVerificationRequiredException();
    } catch (_) {
      if (_auth.currentUser?.uid == user.uid) await _auth.signOut();
      rethrow;
    }
  }

  Future<User> _registrationUser(String email, String password) async {
    try {
      return (await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      )).user!;
    } on FirebaseAuthException catch (error) {
      if (error.code != 'email-already-in-use') rethrow;
      // Signing in lets users resume a registration that failed after Firebase
      // created the account, without changing the account's existing password.
      try {
        return (await _auth.signInWithEmailAndPassword(
          email: email,
          password: password,
        )).user!;
      } on FirebaseAuthException catch (signInError) {
        switch (signInError.code) {
          case 'wrong-password':
          case 'invalid-credential':
          case 'invalid-login-credentials':
          case 'user-not-found':
            throw const ExistingRegistrationEmailException();
          default:
            rethrow;
        }
      }
    }
  }

  Future<(User, SafarUserProfile)> signIn({
    required String email,
    required String password,
    required SafarUserRole selectedRole,
  }) async {
    SafarValidation.requireValid(SafarValidation.email(email));
    if (password.isEmpty) throw ArgumentError('Enter your password.');
    final result = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = result.user!;
    final profile = await _profiles.load(user.uid);
    if (profile == null) {
      await _auth.signOut();
      throw const IncompleteSafarProfileException();
    }
    if (profile.role != selectedRole) {
      await _auth.signOut();
      throw const SelectedRoleMismatchException();
    }
    if (!profile.isComplete) {
      await _auth.signOut();
      throw const IncompleteSafarProfileException();
    }
    await _verifyEmail(user);
    return (_auth.currentUser ?? user, profile);
  }

  Future<(User, SafarUserProfile)> signInGoogleTraveler() async {
    if (kIsWeb) {
      final provider = GoogleAuthProvider()
        ..setCustomParameters({'prompt': 'select_account'});
      final user = (await _auth.signInWithPopup(provider)).user;
      if (user == null) throw const IncompleteSafarProfileException();
      return _completeTravelerSignIn(user);
    }
    // This is the public Web OAuth client for the same Firebase project.
    // Android requests an ID token addressed to this server client ID.
    _googleInitialization ??= _google.initialize(
      serverClientId: '505023405885-au7uu3e58ql94pcemcku54c3erer204q.apps.googleusercontent.com',
    );
    try {
      await _googleInitialization;
    } catch (_) {
      _googleInitialization = null;
      rethrow;
    }
    final account = await _google.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw const GoogleTokenUnavailableException();
    }
    final user = (await _auth.signInWithCredential(
      GoogleAuthProvider.credential(idToken: idToken),
    )).user!;
    return _completeTravelerSignIn(user);
  }

  Future<(User, SafarUserProfile)> signInAppleTraveler() async {
    final provider = AppleAuthProvider()
      ..addScope('email')
      ..addScope('name');
    final result = kIsWeb
        ? await _auth.signInWithPopup(provider)
        : await _auth.signInWithProvider(provider);
    final user = result.user;
    if (user == null) throw const IncompleteSafarProfileException();
    return _completeTravelerSignIn(user);
  }

  Future<(User, SafarUserProfile)> _completeTravelerSignIn(User user) async {
    final existing = await _profiles.load(user.uid);
    if (existing != null && existing.role != SafarUserRole.traveler) {
      await _auth.signOut();
      throw const SelectedRoleMismatchException();
    }
    if (existing == null || !existing.isComplete) {
      await _profiles.createProfile(
        uid: user.uid,
        role: SafarUserRole.traveler,
        email: user.email ?? '',
        displayName: user.displayName ?? 'Traveler',
        phone: user.phoneNumber,
        authProviders: user.providerData
            .map((item) => item.providerId)
            .toSet()
            .toList(),
      );
    }
    final profile = await _profiles.load(user.uid);
    if (profile == null || !profile.isComplete) {
      throw const IncompleteSafarProfileException();
    }
    return (user, profile);
  }

  Future<void> signOut() async {
    await _auth.signOut();
    if (kIsWeb || _googleInitialization == null) return;
    try {
      await _google.signOut();
    } on Exception {
      // Firebase sign-out is complete even if Google has no cached session.
    }
  }

  Future<void> sendPasswordReset(String email) {
    SafarValidation.requireValid(SafarValidation.email(email));
    return _auth.sendPasswordResetEmail(email: email.trim());
  }

  Future<void> reauthenticateForProfile({String? password}) async {
    final user = currentUser;
    if (user == null) throw const IncompleteSafarProfileException();
    final providers = user.providerData.map((p) => p.providerId).toSet();
    if (providers.contains('password')) {
      if (password == null || password.isEmpty || user.email == null) {
        throw ArgumentError('Enter your current password.');
      }
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: user.email!, password: password),
      );
    } else if (providers.contains('google.com')) {
      if (kIsWeb) {
        await user.reauthenticateWithPopup(GoogleAuthProvider());
      } else {
        _googleInitialization ??= _google.initialize(
          serverClientId: '505023405885-au7uu3e58ql94pcemcku54c3erer204q.apps.googleusercontent.com',
        );
        try {
          await _googleInitialization;
        } catch (_) {
          _googleInitialization = null;
          rethrow;
        }
        final account = await _google.authenticate();
        final token = account.authentication.idToken;
        if (token == null || token.isEmpty)
          throw const GoogleTokenUnavailableException();
        await user.reauthenticateWithCredential(
          GoogleAuthProvider.credential(idToken: token),
        );
      }
    } else if (providers.contains('apple.com')) {
      if (kIsWeb) {
        await user.reauthenticateWithPopup(AppleAuthProvider());
      } else {
        await user.reauthenticateWithProvider(AppleAuthProvider());
      }
    } else {
      throw StateError('Sign in again before changing your email.');
    }
  }
}

class SelectedRoleMismatchException implements Exception {
  const SelectedRoleMismatchException();
}

class IncompleteSafarProfileException implements Exception {
  const IncompleteSafarProfileException();
}

class ExistingRegistrationEmailException implements Exception {
  const ExistingRegistrationEmailException();
}

class GoogleTokenUnavailableException implements Exception {
  const GoogleTokenUnavailableException();
}

String googleSignInFailureMessage(
  GoogleSignInException error,
) => switch (error.code) {
  GoogleSignInExceptionCode.canceled => 'Google sign-in was canceled or could not finish. If this happens after selecting an account, retry and check your Google Play services connection.',
  GoogleSignInExceptionCode.clientConfigurationError => 'Google sign-in configuration does not match this app build. Contact Safar support (Google client configuration).',
  GoogleSignInExceptionCode.providerConfigurationError =>
    'Google sign-in is unavailable. Update Google Play services and try again.',
  GoogleSignInExceptionCode.interrupted ||
  GoogleSignInExceptionCode.uiUnavailable =>
    'Google sign-in was interrupted. Keep Safar open and try again.',
  _ =>
    'Google sign-in failed (${error.code.name}). Check your connection and try again.',
};

class EmailVerificationRequiredException implements Exception {
  const EmailVerificationRequiredException();
}

class EmailVerificationCancelledException implements Exception {
  const EmailVerificationCancelledException();
}
