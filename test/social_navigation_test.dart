import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar_ai/features/onboarding/safar_welcome.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('safar/onboarding');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUp(() => messenger.setMockMethodCallHandler(channel, (_) async => true));
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  Future<void> open(
    WidgetTester tester,
    Future<String?> Function() signIn,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SafarWelcome(
          onEnter: (_, _) {},
          onRegisterGuestHouse: (_) async => false,
          onRegisterRentalCompany: (_) async => false,
          onRegisterTravelAgency: (_) async => false,
          onLogin: ({required role, required email, required password}) async =>
              null,
          onTravelerRegister: ({
            required email,
            required password,
            required displayName,
            required phone,
          }) async => null,
          onGoogleTraveler: signIn,
          onAppleTraveler: signIn,
          onPasswordReset: (_) async => null,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Traveler').first);
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
  }

  for (final provider in ['Google', 'Apple']) {
    testWidgets('$provider success closes the login route', (tester) async {
      var calls = 0;
      await open(tester, () async {
        calls++;
        return null;
      });
      final button = find.widgetWithText(OutlinedButton, provider);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(find.text('Welcome back'), findsNothing);
    });
  }

  testWidgets('Google failure remains on login and explains the error', (
    tester,
  ) async {
    await open(tester, () async => 'Network error. Try again.');
    final button = find.widgetWithText(OutlinedButton, 'Google');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Network error. Try again.'), findsOneWidget);
  });
}
