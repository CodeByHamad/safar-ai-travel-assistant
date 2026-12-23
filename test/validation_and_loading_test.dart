import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:safar_ai/core/async/map_concurrent.dart';
import 'package:safar_ai/core/widgets/lazy_indexed_stack.dart';
import 'package:safar_ai/core/widgets/safar_photo.dart';
import 'package:safar_ai/features/auth/safar_validation.dart';
import 'package:safar_ai/features/auth/safar_auth_service.dart';
import 'package:safar_ai/features/auth/safar_user_role.dart';
import 'package:safar_ai/features/auth/user_profile_repository.dart';

class _Auth extends Fake implements FirebaseAuth {
  int creates = 0;
  @override
  User? get currentUser => null;
  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    creates++;
    throw FirebaseAuthException(code: 'test-stop');
  }
}

class _Profiles extends Fake implements UserProfileRepository {}

void main() {
  for (final name in [
    'Ahsan Malik',
    "Anne-Marie O’Neill",
    'M. Ali',
    'محمد احمد',
    'José Álvarez',
  ]) {
    test(
      'Accepts real name format: $name',
      () => expect(SafarValidation.name(name), isNull),
    );
  }
  for (final name in [
    '',
    '   ',
    'A',
    '123456',
    'Ali123',
    'Ali 😀',
    '<script>',
  ]) {
    test(
      'Rejects invalid name: $name',
      () => expect(SafarValidation.name(name), isNotNull),
    );
  }
  for (final email in [
    'name@example.com',
    'name+trip@guest-house.com.pk',
    ' first.last@example.travel ',
  ]) {
    test(
      'Accepts email syntax: $email',
      () => expect(SafarValidation.email(email), isNull),
    );
  }
  for (final email in [
    'name',
    'name@gmail',
    'name@gmail.c',
    'a@b..com',
    'a..b@example.com',
    '.a@example.com',
    'a b@example.com',
    'a@-bad.com',
    'a@@example.com',
    'a@example.123',
  ]) {
    test(
      'Rejects invalid email: $email',
      () => expect(SafarValidation.email(email), isNotNull),
    );
  }
  for (final phone in [
    '03001234567',
    '+923001234567',
    '00923001234567',
    '0300 1234567',
    '+44 7700 900123',
  ]) {
    test(
      'Accepts phone syntax: $phone',
      () => expect(SafarValidation.phone(phone), isNull),
    );
  }
  for (final phone in [
    '',
    'abcdefghijk',
    '0300abc4567',
    '12345678901',
    '0300123',
    '+9203001234567',
    '+92300123456789',
    '0300123456789',
    '++923001234567',
    '00000000000',
  ]) {
    test(
      'Rejects invalid phone: $phone',
      () => expect(SafarValidation.phone(phone), isNotNull),
    );
  }
  test('Phone normalization retains country code without changing ownership claims', () {
    expect(SafarValidation.normalizedPhone('0300 1234567'), '+923001234567');
  });
  test('Business contacts accept landlines while personal mobile fields remain strict', () {
    for (final number in ['0511234567', '+925811555014']) {
      expect(SafarValidation.businessPhone(number), isNull);
      expect(SafarValidation.phone(number), isNotNull);
    }
    expect(SafarValidation.businessPhone('abcdefghijk'), isNotNull);
    expect(SafarValidation.businessPhone('0300123'), isNotNull);
  });
  for (final role in SafarUserRole.values) {
    test(
      '$role rejects bad registration input before creating an account',
      () async {
        final auth = _Auth();
        final service = SafarAuthService(auth: auth, profiles: _Profiles());
        await expectLater(
          service.register(
            email: 'bad.email',
            password: 'secret123',
            role: role,
            displayName: 'Ahsan Malik',
            phone: '03001234567',
          ),
          throwsArgumentError,
        );
        await expectLater(
          service.register(
            email: 'name@example.com',
            password: 'secret123',
            role: role,
            displayName: '123456',
            phone: '03001234567',
          ),
          throwsArgumentError,
        );
        await expectLater(
          service.register(
            email: 'name@example.com',
            password: 'secret123',
            role: role,
            displayName: 'Ahsan Malik',
            phone: 'abcdefghijk',
          ),
          throwsArgumentError,
        );
        expect(auth.creates, 0);
      },
    );
  }
  test(
    'Catalog IO is bounded and retains ordering despite completion order',
    () async {
      final completers = List.generate(4, (_) => Completer<int>());
      final started = <int>[];
      final result = mapConcurrent([0, 1, 2, 3], (i) {
        started.add(i);
        return completers[i].future;
      }, concurrency: 2);
      await Future<void>.delayed(Duration.zero);
      expect(started, [0, 1]);
      completers[1].complete(20);
      await Future<void>.delayed(Duration.zero);
      expect(started, [0, 1, 2]);
      completers[0].complete(10);
      await Future<void>.delayed(Duration.zero);
      completers[2].complete(30);
      completers[3].complete(40);
      expect(await result, [10, 20, 30, 40]);
    },
  );
  testWidgets(
    'Unvisited dashboards are not built and visited dashboards retain state',
    (tester) async {
      final built = <int>[];
      Widget app(int index) => MaterialApp(
        home: LazyIndexedStack(
          index: index,
          builders: [
            for (var i = 0; i < 4; i++)
              (_) {
                built.add(i);
                return Text('Role $i');
              },
          ],
        ),
      );
      await tester.pumpWidget(app(0));
      expect(built, [0]);
      expect(find.text('Role 1', skipOffstage: false), findsNothing);
      built.clear();
      await tester.pumpWidget(app(1));
      expect(built, [0, 1]);
      expect(find.text('Role 2', skipOffstage: false), findsNothing);
    },
  );
  test('Thumbnail URLs resize only owned unsigned ImageKit deliveries', () {
    const source =
        'https://ik.imagekit.io/safarapp2026/rooms/photo.jpg?updatedAt=123';
    final resized = Uri.parse(displayPhotoSource(source, 480));
    expect(resized.queryParameters['tr'], 'w-480,q-80');
    expect(resized.queryParameters['updatedAt'], '123');
    for (final url in [
      'https://example.com/photo.jpg',
      '$source&ik-s=signature',
      '$source&tr=w-100',
      'https://ik.imagekit.io/another-account/photo.jpg',
    ]) {
      expect(displayPhotoSource(url, 480), url);
    }
  });
}
