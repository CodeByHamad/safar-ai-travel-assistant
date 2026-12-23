import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:safar_ai/core/firebase_bootstrap.dart';
import 'package:safar_ai/features/auth/email_otp_service.dart';
import 'package:safar_ai/features/auth/email_otp_screen.dart';
import 'package:safar_ai/features/auth/safar_auth_service.dart';
import 'package:safar_ai/features/auth/safar_user_profile.dart';
import 'package:safar_ai/features/auth/safar_user_role.dart';
import 'package:safar_ai/features/auth/user_profile_repository.dart';

class _Info extends Fake implements UserInfo {
  @override
  String get providerId => 'password';
}

class _User extends Fake implements User {
  _User(this.id);
  final String id;
  bool verified = false;
  int reloads = 0, forcedTokens = 0;
  @override
  String get uid => id;
  @override
  String get email => 'user@example.com';
  @override
  bool get emailVerified => verified;
  @override
  List<UserInfo> get providerData => [_Info()];
  @override
  Future<void> reload() async {
    reloads++;
  }

  @override
  Future<String?> getIdToken([bool forceRefresh = false]) async {
    if (forceRefresh) forcedTokens++;
    return 'test-token';
  }
}

class _Credential extends Fake implements UserCredential {
  _Credential(this.value);
  final User value;
  @override
  User get user => value;
}

class _Auth extends Fake implements FirebaseAuth {
  _User? user;
  bool signedOut = false;
  @override
  User? get currentUser => user;
  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    user = _User('own-uid');
    return _Credential(user!);
  }

  @override
  Future<void> signOut() async {
    signedOut = true;
    user = null;
  }
}

class _Profiles extends Fake implements UserProfileRepository {
  _Profiles(this.auth);
  final _Auth auth;
  SafarUserProfile? profile;
  int pending = 0, complete = 0;
  @override
  Future<void> ensurePendingProfile({
    required String uid,
    required SafarUserRole role,
    required String email,
    required String displayName,
    String? phone,
    required List<String> authProviders,
  }) async {
    pending++;
    profile = SafarUserProfile(
      uid: uid,
      role: role,
      email: email,
      displayName: displayName,
      phone: phone,
      authProviders: authProviders,
      profileStatus: 'pending',
    );
  }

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
    expect(auth.user!.verified, isTrue);
    complete++;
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

class _UiOtp extends EmailOtpService {
  _UiOtp()
    : super(
        auth: _Auth(),
        client: MockClient((_) async => http.Response('{}', 200)),
        origin: 'https://otp.example.test',
      );
  int requests = 0, verifies = 0;
  @override
  String get email => 'user@example.com';
  @override
  Future<EmailOtpChallenge> request({bool resend = false}) async {
    requests++;
    return const EmailOtpChallenge(
      id: '12345678-1234-4234-8234-123456789012',
      retryAfter: 60,
    );
  }

  @override
  Future<void> verify(String challengeId, String code) async {
    verifies++;
    expect(code, '012345');
  }
}

void main() {
  test('OTP request sends no client UID or destination and respects resend cooldown metadata', () async {
    final auth = _Auth()..user = _User('own');
    final client = MockClient((request) async {
      expect(request.headers['authorization'], 'Bearer test-token');
      expect(jsonDecode(request.body), {'resend': false});
      return http.Response(
        jsonEncode({
          'challengeId': '12345678-1234-4234-8234-123456789012',
          'retryAfter': 60,
        }),
        200,
      );
    });
    final service = EmailOtpService(
      auth: auth,
      client: client,
      origin: 'https://otp.example.test',
    );
    expect((await service.request()).retryAfter, 60);
    client.close();
  });
  test('Successful OTP verification reloads the correct account and refreshes its ID token', () async {
    final user = _User('own'), auth = _Auth()..user = user;
    final client = MockClient((request) async {
      expect(jsonDecode(request.body)['code'], '012345');
      user.verified = true;
      return http.Response('{"verified":true}', 200);
    });
    await EmailOtpService(
      auth: auth,
      client: client,
      origin: 'https://otp.example.test',
    ).verify('12345678-1234-4234-8234-123456789012', '012345');
    expect(user.reloads, 1);
    expect(user.forcedTokens, 1);
    client.close();
  });
  test(
    'A changed session cannot refresh or verify another logged-in user',
    () async {
      final original = _User('own'),
          other = _User('other'),
          auth = _Auth()..user = original;
      final client = MockClient((_) async {
        auth.user = other;
        return http.Response('{"verified":true}', 200);
      });
      await expectLater(
        EmailOtpService(
          auth: auth,
          client: client,
          origin: 'https://otp.example.test',
        ).verify('12345678-1234-4234-8234-123456789012', '012345'),
        throwsA(isA<EmailOtpException>()),
      );
      expect(other.reloads, 0);
      expect(other.forcedTokens, 0);
      client.close();
    },
  );
  test(
    'Rate-limited response preserves server cooldown without accepting a code',
    () async {
      final auth = _Auth()..user = _User('own');
      final client = MockClient(
        (_) async =>
            http.Response('{"error":"otp_resend_wait","retryAfter":43}', 429),
      );
      await expectLater(
        EmailOtpService(
          auth: auth,
          client: client,
          origin: 'https://otp.example.test',
        ).request(),
        throwsA(
          isA<EmailOtpException>().having(
            (e) => e.retryAfter,
            'retryAfter',
            43,
          ),
        ),
      );
      client.close();
    },
  );
  test('Malformed OTP is rejected before any HTTP request', () async {
    var calls = 0;
    final auth = _Auth()..user = _User('own');
    final client = MockClient((_) async {
      calls++;
      return http.Response('{}', 200);
    });
    await expectLater(
      EmailOtpService(
        auth: auth,
        client: client,
        origin: 'https://otp.example.test',
      ).verify('id', '12345'),
      throwsA(isA<EmailOtpException>()),
    );
    expect(calls, 0);
    client.close();
  });
  for (final role in SafarUserRole.values) {
    test(
      '$role cannot complete registration before email verification',
      () async {
        final auth = _Auth(), profiles = _Profiles(auth);
        var verified = 0;
        final service = SafarAuthService(
          auth: auth,
          profiles: profiles,
          onEmailVerificationRequired: (user) async {
            expect(profiles.pending, 1);
            expect(profiles.complete, 0);
            verified++;
            auth.user!.verified = true;
          },
        );
        final profile = await service.register(
          email: 'user@example.com',
          password: 'password123',
          role: role,
          displayName: 'Ahsan Malik',
          phone: '03001234567',
          businessProfile: role.isBusiness
              ? {
                  'ownerName': 'Ahsan Malik',
                  'ownerEmail': 'owner@example.com',
                  'ownerPhone': '03001234567',
                  'businessName': 'Safar Test Business',
                  'email': 'user@example.com',
                  'phone': '03001234567',
                }
              : null,
        );
        expect(verified, 1);
        expect(profile.isComplete, isTrue);
        expect(profiles.complete, 1);
      },
    );
  }
  test(
    'Unverified registration without a verifier remains pending and signs out',
    () async {
      final auth = _Auth(), profiles = _Profiles(auth);
      await expectLater(
        SafarAuthService(auth: auth, profiles: profiles).register(
          email: 'user@example.com',
          password: 'password123',
          role: SafarUserRole.traveler,
          displayName: 'Ahsan Malik',
          phone: '03001234567',
        ),
        throwsA(isA<EmailVerificationRequiredException>()),
      );
      expect(profiles.complete, 0);
      expect(profiles.profile!.profileStatus, 'pending');
      expect(auth.signedOut, isTrue);
    },
  );
  testWidgets('OTP UI validates six digits and disables immediate resend', (
    tester,
  ) async {
    final service = _UiOtp();
    var verified = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: EmailOtpScreen(
          service: service,
          onVerified: () => verified++,
          onCancel: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(service.requests, 1);
    expect(
      tester
          .widget<TextButton>(
            find.widgetWithText(TextButton, 'Resend Code in 60s'),
          )
          .onPressed,
      isNull,
    );
    await tester.enterText(find.byType(TextFormField), '123');
    await tester.tap(find.widgetWithText(FilledButton, 'Verify Email'));
    await tester.pump();
    expect(service.verifies, 0);
    await tester.enterText(find.byType(TextFormField), '012345');
    await tester.tap(find.widgetWithText(FilledButton, 'Verify Email'));
    await tester.pumpAndSettle();
    expect(verified, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    service.dispose();
  });
  testWidgets(
    'First frame remains available while Firebase initialization is pending',
    (tester) async {
      final ready = Completer<void>();
      await tester.pumpWidget(
        FirebaseBootstrap(
          initialize: () => ready.future,
          appBuilder: (_) => const MaterialApp(home: Text('Ready')),
        ),
      );
      expect(find.text('Starting Safar…'), findsOneWidget);
      ready.complete();
      await tester.pumpAndSettle();
      expect(find.text('Ready'), findsOneWidget);
    },
  );
  testWidgets(
    'Startup timeout offers retry without creating a second initialization',
    (tester) async {
      var calls = 0;
      final ready = Completer<void>();
      await tester.pumpWidget(
        FirebaseBootstrap(
          timeout: const Duration(seconds: 1),
          initialize: () {
            calls++;
            return ready.future;
          },
          appBuilder: (_) => const MaterialApp(home: Text('Ready')),
        ),
      );
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(find.text('Retry'), findsOneWidget);
      ready.complete();
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Ready'), findsOneWidget);
      expect(calls, 1);
    },
  );
}
