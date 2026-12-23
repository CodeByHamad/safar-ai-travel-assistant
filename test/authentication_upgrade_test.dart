import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar_ai/features/auth/password_reset_dialog.dart';
import 'package:safar_ai/features/auth/safar_auth_service.dart';
import 'package:safar_ai/features/auth/safar_user_profile.dart';
import 'package:safar_ai/features/auth/safar_user_role.dart';
import 'package:safar_ai/features/auth/user_profile_repository.dart';

class _Info extends Fake implements UserInfo {
  @override
  String get providerId => 'apple.com';
}

class _User extends Fake implements User {
  @override
  String get uid => 'apple-user';
  @override
  String? get email => 'private@privaterelay.appleid.com';
  @override
  String? get displayName => null;
  @override
  String? get phoneNumber => null;
  @override
  List<UserInfo> get providerData => [_Info()];
}

class _Credential extends Fake implements UserCredential {
  @override
  User get user => _User();
}

class _Auth extends Fake implements FirebaseAuth {
  bool signedOut = false;
  AuthProvider? provider;
  String? resetEmail;
  @override
  Future<UserCredential> signInWithProvider(AuthProvider provider) async {
    this.provider = provider;
    return _Credential();
  }

  @override
  Future<void> signOut() async => signedOut = true;
  @override
  Future<void> sendPasswordResetEmail({
    required String email,
    ActionCodeSettings? actionCodeSettings,
  }) async {
    resetEmail = email;
  }
}

class _Profiles extends Fake implements UserProfileRepository {
  SafarUserProfile? profile;
  int writes = 0;
  @override
  Future<SafarUserProfile?> load(String uid) async => profile;
  @override
  Future<void> createProfile({
    required String uid,
    required SafarUserRole role,
    required String email,
    required String displayName,
    String? phone,
    required List<String> authProviders,
    Map<String, dynamic>? businessProfile,
  }) async {
    writes++;
    profile = SafarUserProfile(
      uid: uid,
      role: role,
      email: email,
      displayName: displayName,
      phone: phone,
      authProviders: authProviders,
      profileStatus: 'complete',
    );
  }
}

SafarUserProfile _profile(SafarUserRole role, {String status = 'complete'}) =>
    SafarUserProfile(
      uid: 'apple-user',
      role: role,
      email: 'account@example.com',
      displayName: 'Existing Name',
      phone: null,
      authProviders: ['password'],
      profileStatus: status,
    );

void main() {
  test(
    'Apple creates a Traveler with the Firebase UID and relay email',
    () async {
      final auth = _Auth();
      final profiles = _Profiles();
      final (_, profile) = await SafarAuthService(
        auth: auth,
        profiles: profiles,
      ).signInAppleTraveler();
      expect(auth.provider?.providerId, 'apple.com');
      expect(profile.uid, 'apple-user');
      expect(profile.role, SafarUserRole.traveler);
      expect(profile.email, 'private@privaterelay.appleid.com');
      expect(profile.authProviders, ['apple.com']);
      expect(profile.displayName, 'Traveler');
    },
  );

  for (final role in SafarUserRole.values.where((role) => role.isBusiness)) {
    test('Apple cannot overwrite ${role.value} role', () async {
      final auth = _Auth();
      final profiles = _Profiles()..profile = _profile(role);
      await expectLater(
        SafarAuthService(auth: auth, profiles: profiles).signInAppleTraveler(),
        throwsA(isA<SelectedRoleMismatchException>()),
      );
      expect(auth.signedOut, isTrue);
      expect(profiles.writes, 0);
      expect(profiles.profile!.role, role);
    });
  }

  test('Apple retries incomplete Traveler profile creation', () async {
    final profiles = _Profiles()
      ..profile = _profile(SafarUserRole.traveler, status: 'pending');
    final (_, profile) = await SafarAuthService(
      auth: _Auth(),
      profiles: profiles,
    ).signInAppleTraveler();
    expect(profile.isComplete, isTrue);
    expect(profiles.writes, 1);
  });

  test('Apple preserves an existing completed profile', () async {
    final profiles = _Profiles()..profile = _profile(SafarUserRole.traveler);
    final (_, profile) = await SafarAuthService(
      auth: _Auth(),
      profiles: profiles,
    ).signInAppleTraveler();
    expect(profile.displayName, 'Existing Name');
    expect(profiles.writes, 0);
  });

  test('Password reset sends the trimmed email to Firebase', () async {
    final auth = _Auth();
    await SafarAuthService(
      auth: auth,
      profiles: _Profiles(),
    ).sendPasswordReset(' person@example.com ');
    expect(auth.resetEmail, 'person@example.com');
  });

  Future<void> open(
    WidgetTester tester,
    Future<String?> Function(String) onSend, {
    String email = '',
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PasswordResetDialog(initialEmail: email, onSend: onSend),
        ),
      ),
    );
  }

  testWidgets('Reset rejects invalid email without sending', (tester) async {
    var calls = 0;
    await open(tester, (_) async {
      calls++;
      return null;
    });
    await tester.tap(find.text('Send Reset Link'));
    await tester.pump();
    expect(find.text('Enter your email address.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'a..b@example.com');
    await tester.tap(find.text('Send Reset Link'));
    await tester.pump();
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(calls, 0);
  });

  testWidgets('Reset blocks duplicate requests and shows neutral success', (
    tester,
  ) async {
    final pending = Completer<String?>();
    var calls = 0;
    await open(tester, (_) {
      calls++;
      return pending.future;
    }, email: 'person@example.com');
    await tester.tap(find.text('Send Reset Link'));
    await tester.pump();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(calls, 1);
    pending.complete(null);
    await tester.pumpAndSettle();
    expect(find.text('Check Your Email'), findsOneWidget);
    expect(find.text('Back to Login'), findsOneWidget);
  });

  testWidgets('Reset reports delivery errors and permits retry', (
    tester,
  ) async {
    await open(
      tester,
      (_) async => 'Network error. Try again.',
      email: 'person@example.com',
    );
    await tester.tap(find.text('Send Reset Link'));
    await tester.pumpAndSettle();
    expect(find.text('Network error. Try again.'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );
  });
}
