import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar_ai/main.dart';
import 'package:safar_ai/features/bookings/booking_model.dart';
import 'package:safar_ai/features/traveler/traveler_home.dart';
import 'package:safar_ai/features/guest_house_owner/owner_demo_data.dart';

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
  for (final width in [320.0, 390.0, 1440.0]) {
    testWidgets(
      'Recommendations have two equal cards per row at $width and use the traveler name',
      (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final property = DemoProperty(
          today: DateUtils.dateOnly(DateTime.now()),
        );
        final bookings = DemoBookingRepository();
        Widget home(String name) => MaterialApp(
          home: TravelerHome(
            appearance: ThemeMode.light,
            onAppearanceChanged: (_) {},
            onSignOut: () {},
            bookingRepository: bookings,
            property: property,
            onSwitchToOwner: () {},
            initialName: name,
          ),
        );
        await tester.pumpWidget(home('Ahsan Malik'));
        await tester.pumpAndSettle();
        expect(find.text('Hello, Ahsan Malik!'), findsOneWidget);
        await tester.pumpWidget(home('Updated Name'));
        await tester.pumpAndSettle();
        expect(find.text('Hello, Updated Name!'), findsOneWidget);
        final first = find.widgetWithText(Card, 'Hunza Valley Guest House');
        final second = find.widgetWithText(Card, 'Toyota Corolla (Self-Drive)');
        await tester.scrollUntilVisible(
          first,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(first).dy, tester.getTopLeft(second).dy);
        expect(tester.getSize(first).width, tester.getSize(second).width);
        expect(tester.getSize(first).height, tester.getSize(second).height);
        expect(
          tester.getTopLeft(first).dx,
          lessThan(tester.getTopLeft(second).dx),
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        bookings.dispose();
        property.dispose();
      },
    );
  }
}
