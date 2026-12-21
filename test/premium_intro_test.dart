import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar_ai/features/onboarding/safar_welcome.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('safar/onboarding');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUp(
    () => messenger.setMockMethodCallHandler(
      channel,
      (call) async => call.method == 'isComplete' ? false : null,
    ),
  );
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));
  for (final size in [const Size(390, 844), const Size(1440, 900)]) {
    testWidgets('Intro text is centered and Replay is absent at $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: SafarWelcome(
            onEnter: (_, _) {},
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
      final title = find.text('Discover Pakistan with Safar');
      expect(tester.widget<Text>(title).textAlign, TextAlign.center);
      expect(tester.getCenter(title).dx, closeTo(size.width / 2, 1));
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Replay intro'), findsNothing);
      expect(find.text('How will you use Safar AI?'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
