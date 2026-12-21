import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar_ai/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const onboarding = MethodChannel('safar/onboarding');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUpAll(() async {
    final font = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/InterVariable.ttf'));
    await font.load();
  });
  setUp(
    () => messenger.setMockMethodCallHandler(onboarding, (_) async => true),
  );
  tearDown(() => messenger.setMockMethodCallHandler(onboarding, null));
  for (final role in ['Traveler', 'Guest House', 'Car Rent', 'Travel Agency']) {
    testWidgets(
      '$role native dashboard fits a narrow phone with Inter typography',
      (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(const SafarApp());
        await tester.pumpAndSettle();
        await tester.tap(find.text(role).first);
        await tester.pumpAndSettle();
        final demo = find.text('Explore demo');
        await tester.ensureVisible(demo);
        await tester.pumpAndSettle();
        await tester.tap(demo);
        await tester.pumpAndSettle();
        expect(find.byType(NavigationBar), findsOneWidget);
        expect(tester.takeException(), isNull);
        if (role == 'Traveler') {
          await tester.tap(
            find.widgetWithText(NavigationDestination, 'Profile'),
          );
          await tester.pumpAndSettle();
          expect(find.text('Guest House Owner (demo)'), findsNothing);
          expect(find.text('Edit Profile'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );
  }
}
