import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar_ai/core/widgets/safar_adaptive_scaffold.dart';
import 'package:safar_ai/features/auth/account_profile_editor.dart';
import 'package:safar_ai/features/auth/account_profile_service.dart';
import 'package:safar_ai/features/auth/registration_cover_uploader.dart';
import 'package:safar_ai/features/auth/safar_user_profile.dart';
import 'package:safar_ai/features/auth/safar_user_role.dart';
import 'package:safar_ai/features/auth/user_profile_repository.dart';

SafarUserProfile profile({
  String email = 'old@example.com',
  String name = 'Traveler',
  String? photo,
}) => SafarUserProfile(
  uid: 'own-user',
  role: SafarUserRole.traveler,
  email: email,
  displayName: name,
  phone: '+923001234567',
  authProviders: const ['password'],
  profileStatus: 'complete',
  profileImageUrl: photo,
);

class _User extends Fake implements User {
  String address = 'old@example.com';
  String? verificationTarget;
  bool refreshed = false;
  @override
  String get uid => 'own-user';
  @override
  String get email => address;
  @override
  Future<void> reload() async {}
  @override
  Future<String?> getIdToken([bool forceRefresh = false]) async {
    refreshed = forceRefresh;
    return 'test-token';
  }

  @override
  Future<void> updateDisplayName(String? value) async {}
  @override
  Future<void> updatePhotoURL(String? value) async {}
  @override
  Future<void> verifyBeforeUpdateEmail(
    String email, [
    ActionCodeSettings? settings,
  ]) async {
    verificationTarget = email;
  }
}

class _Auth extends Fake implements FirebaseAuth {
  User? user = _User();
  @override
  User? get currentUser => user;
}

class _Profiles extends Fake implements UserProfileRepository {
  SafarUserProfile value = profile();
  Map<String, dynamic> updates = {};
  String? updatedUid;
  @override
  Future<SafarUserProfile?> load(String uid) async => value;
  @override
  Future<void> updateUserProfile(
    String uid, {
    String? displayName,
    String? phone,
    String? profileImageUrl,
  }) async {
    updatedUid = uid;
    updates = {
      'displayName': displayName,
      'phone': phone,
      'profileImageUrl': profileImageUrl,
    };
    value = profile(
      email: value.email,
      name: displayName ?? value.displayName,
      photo: profileImageUrl ?? value.profileImageUrl,
    );
  }

  @override
  Future<void> syncVerifiedEmail(String uid, String email) async {
    updatedUid = uid;
    value = profile(email: email);
  }
}

class _Uploader extends Fake implements RegistrationCoverUploader {
  String? uid;
  VoidCallback? duringUpload;
  @override
  Future<String> uploadAvatar(User user, String source) async {
    uid = user.uid;
    duringUpload?.call();
    return 'https://ik.imagekit.io/safarapp2026/safar/profiles/own/avatar.jpg';
  }
}

class _EmailService extends AccountProfileService {
  int requests = 0;
  bool reauthenticated = false;
  @override
  bool get authenticated => true;
  @override
  bool get passwordAccount => true;
  @override
  Future<void> requestEmailChange(String email) async {
    requests++;
    if (!reauthenticated)
      throw FirebaseAuthException(code: 'requires-recent-login');
  }

  @override
  Future<void> reauthenticate({String? password}) async {
    if (password == 'current-test-password') reauthenticated = true;
  }
}

class _HeaderService extends AccountProfileService {
  SafarUserProfile value = profile();
  @override
  bool get authenticated => true;
  @override
  Future<SafarUserProfile> load() async => value;
}

void main() {
  testWidgets(
    'Profile header refreshes verified account details after returning',
    (tester) async {
      final service = _HeaderService();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TravelerAccountCard(
              name: 'Traveler',
              onNameSaved: (_) {},
              service: service,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit Profile'));
      await tester.pumpAndSettle();
      service.value = profile(email: 'verified@example.com');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('verified@example.com'), findsOneWidget);
    },
  );
  test(
    'Profile save persists only own personal details and retains role/email',
    () async {
      final auth = _Auth();
      final repo = _Profiles();
      final uploader = _Uploader();
      final service = AccountProfileService(
        auth: auth,
        profiles: repo,
        uploader: uploader,
      );
      final saved = await service.save(
        name: ' New Name ',
        phone: '+923001234567',
        photo: '/selected/photo.jpg',
      );
      expect(uploader.uid, 'own-user');
      expect(repo.updatedUid, 'own-user');
      expect(saved.displayName, 'New Name');
      expect(saved.email, 'old@example.com');
      expect(saved.role, SafarUserRole.traveler);
      expect(repo.updates.containsKey('password'), isFalse);
      expect(repo.updates.containsKey('role'), isFalse);
      expect(repo.updates.containsKey('email'), isFalse);
    },
  );
  test(
    'New email is verified through Firebase and never directly written',
    () async {
      final auth = _Auth();
      final repo = _Profiles();
      await AccountProfileService(
        auth: auth,
        profiles: repo,
      ).requestEmailChange(' new@example.com ');
      expect((auth.user as _User).verificationTarget, 'new@example.com');
      expect(repo.updatedUid, isNull);
      expect(repo.value.email, 'old@example.com');
    },
  );
  test('Verified Auth email is synchronized using a refreshed token', () async {
    final auth = _Auth();
    (auth.user as _User).address = 'verified@example.com';
    final repo = _Profiles();
    final result = await AccountProfileService(
      auth: auth,
      profiles: repo,
    ).load();
    expect((auth.user as _User).refreshed, isTrue);
    expect(result.email, 'verified@example.com');
    expect(repo.updatedUid, 'own-user');
  });
  test(
    'A session change during upload cannot write another user profile',
    () async {
      final auth = _Auth();
      final repo = _Profiles();
      final uploader = _Uploader()..duringUpload = () => auth.user = null;
      await expectLater(
        AccountProfileService(
          auth: auth,
          profiles: repo,
          uploader: uploader,
        ).save(name: 'Traveler', phone: '+923001234567', photo: '/photo'),
        throwsException,
      );
      expect(repo.updates, isEmpty);
    },
  );
  test('Profile save rejects invalid phone before uploading', () async {
    final uploader = _Uploader();
    await expectLater(
      AccountProfileService(
        auth: _Auth(),
        profiles: _Profiles(),
        uploader: uploader,
      ).save(name: 'Traveler', phone: '1------', photo: '/photo'),
      throwsArgumentError,
    );
    expect(uploader.uid, isNull);
  });
  testWidgets('Email change recovers through recent-login verification', (
    tester,
  ) async {
    final service = _EmailService();
    await tester.pumpWidget(
      MaterialApp(
        home: AccountProfileEditor(profile: profile(), service: service),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Change Email'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Change Email'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).last, 'new@example.com');
    await tester.tap(find.text('Send Verification'));
    await tester.pumpAndSettle();
    expect(find.text('Verify Your Identity'), findsOneWidget);
    await tester.enterText(
      find.byType(TextFormField).last,
      'current-test-password',
    );
    await tester.tap(find.text('Verify and Continue'));
    await tester.pumpAndSettle();
    expect(service.reauthenticated, isTrue);
    expect(service.requests, 2);
    expect(find.text('Check Your New Email'), findsOneWidget);
  });

  Future<void> shell(
    WidgetTester tester, {
    required bool web,
    required double width,
    required ValueChanged<int> select,
  }) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: SafarAdaptiveScaffold(
          webOverride: web,
          appBar: AppBar(title: const Text('Workspace')),
          body: const Text('Current Page'),
          bottomNavigationBar: NavigationBar(
            onDestinationSelected: select,
            destinations: const [
              NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
              NavigationDestination(icon: Icon(Icons.search), label: 'Explore'),
              NavigationDestination(
                icon: Icon(Icons.compass_calibration),
                label: 'Guide',
              ),
              NavigationDestination(
                icon: Icon(Icons.calendar_month),
                label: 'Bookings',
              ),
              NavigationDestination(icon: Icon(Icons.person), label: 'Profile'),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Laptop web uses a persistent navigation drawer', (tester) async {
    var selected = -1;
    await shell(tester, web: true, width: 1440, select: (i) => selected = i);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(NavigationDrawer), findsOneWidget);
    await tester.tap(find.text('Bookings'));
    await tester.pumpAndSettle();
    expect(selected, 3);
    expect(find.text('Current Page'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Small web uses a menu drawer, with no bottom tabs', (
    tester,
  ) async {
    var selected = -1;
    await shell(tester, web: true, width: 700, select: (i) => selected = i);
    expect(find.byType(NavigationBar), findsNothing);
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(selected, 4);
    expect(find.text('Current Page'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Narrow native phone keeps all five tabs without overflow', (
    tester,
  ) async {
    var selected = -1;
    await shell(tester, web: false, width: 320, select: (i) => selected = i);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationDrawer), findsNothing);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(selected, 4);
    expect(tester.takeException(), isNull);
  });
}
