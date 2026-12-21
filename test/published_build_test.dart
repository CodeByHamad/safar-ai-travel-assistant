import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar_ai/core/config/safar_build.dart';
import 'package:safar_ai/features/onboarding/safar_welcome.dart';
import 'package:safar_ai/features/rental_company/rental_company_firestore_repository.dart';
import 'package:safar_ai/features/rental_company/rental_company_repository.dart';

class _Firestore extends Fake implements FirebaseFirestore {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('safar/onboarding');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUp(() => messenger.setMockMethodCallHandler(channel, (_) async => true));
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test(
    'Attaching a real rental account clears sample records before loading',
    () {
      final repository = RentalCompanyRepository();
      expect(repository.vehicles, isNotEmpty);
      repository.attachManagementRepository(
        RentalCompanyFirestoreRepository(
          ownerUid: 'real-owner',
          firestore: _Firestore(),
        ),
      );
      expect(repository.ownerUid, 'real-owner');
      expect(repository.vehicles, isEmpty);
      expect(repository.bookings, isEmpty);
      expect(repository.campaigns, isEmpty);
      expect(repository.notifications, isEmpty);
      expect(repository.maintenance, isEmpty);
      expect(repository.company.fleetSize, 0);
      repository.dispose();
    },
  );

  for (final role in SafarRole.values) {
    testWidgets(
      'Published ${role.label} entry requires a real account',
      (tester) async {
        var enteredDemo = false;
        expect(safarDemoEnabled, isFalse);
        expect(role.hasDemo, isFalse);
        await tester.pumpWidget(
          MaterialApp(
            home: SafarWelcome(
              onEnter: (_, _) => enteredDemo = true,
              onRegisterGuestHouse: (_) async => false,
              onRegisterRentalCompany: (_) async => false,
              onRegisterTravelAgency: (_) async => false,
              onLogin: ({
                required role,
                required email,
                required password,
              }) async => null,
              onTravelerRegister: ({
                required email,
                required password,
                required displayName,
                required phone,
              }) async => null,
              onGoogleTraveler: () async => null,
              onPasswordReset: (_) async => null,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(role.label).first);
        await tester.pumpAndSettle();
        expect(find.text('Welcome back'), findsOneWidget);
        expect(find.text('Explore demo'), findsNothing);
        expect(enteredDemo, isFalse);
        expect(tester.takeException(), isNull);
      },
      skip: safarDemoEnabled,
    );
  }
}
