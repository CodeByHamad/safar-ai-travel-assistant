import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar_ai/features/traveler/provider_banner_carousel.dart';
import 'package:safar_ai/features/traveler/public_provider_repository.dart';
import 'package:safar_ai/features/traveler/safar_guide.dart';
import 'package:safar_ai/features/traveler/travel_data_api.dart';

void main() {
  test(
    'provider phone normalization uses a real international destination',
    () {
      expect(normalizeProviderPhone('0300 1234567'), '+923001234567');
      expect(normalizeProviderPhone('3001234567'), '+923001234567');
      expect(normalizeProviderPhone('+44 7700 900123'), '+447700900123');
      expect(normalizeProviderPhone('0092 300 1234567'), '+923001234567');
      expect(normalizeProviderPhone('info123456789@example.com'), isNull);
      expect(normalizeProviderPhone('No number provided'), isNull);
      expect(normalizeProviderPhone('123'), isNull);
    },
  );
  test('public provider publication excludes private account details', () {
    final data = PublicProviderRepository.publicData('owner1', {
      'profileStatus': 'complete',
      'businessType': 'carRental',
      'businessName': 'Rental',
      'phone': '03001234567',
      'address': 'Gilgit',
      'coverImageRef': 'https://example.test/banner.jpg',
      'ownerEmail': 'private@example.com',
      'ownerPhone': 'private',
      'email': 'account@example.com',
    })!;
    expect(data.keys.toSet(), {
      'ownerUid',
      'businessType',
      'name',
      'phone',
      'address',
      'coverImage',
      'updatedAt',
    });
    expect(data['phone'], '03001234567');
    expect(
      PublicProviderRepository.publicData('pending', {
        'profileStatus': 'pending',
      }),
      isNull,
    );
  });
  test('weather codes distinguish real rain and snow conditions', () {
    expect(weatherLabel(0), 'Clear sky');
    expect(weatherLabel(61), 'Rain');
    expect(weatherLabel(80), 'Rain showers');
    expect(weatherLabel(73), 'Snow');
    expect(weatherLabel(95), 'Thunderstorms');
  });
  testWidgets('provider banner rotates and opens the visible service', (
    tester,
  ) async {
    var selected = '';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProviderBannerCarousel(
            items: [
              (
                image: 'guest_house',
                title: 'A real provider',
                subtitle: 'Hunza',
                onTap: () => selected = 'stay',
              ),
              (
                image: 'car',
                title: 'A registered rental',
                subtitle: 'Gilgit',
                onTap: () => selected = 'car',
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('A real provider'), findsOneWidget);
    await tester.pump(const Duration(seconds: 7));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.tap(find.text('A registered rental'));
    expect(selected, 'car');
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'Guide sends the actual query, shows grounded packages and saves guidance',
    (tester) async {
      String? query, saved, selected;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SafarGuideTab(
              onSave: (v) => saved = v,
              onPackage: (owner, id) => selected = '$owner/$id',
              ask: (message, history) async {
                query = message;
                expect(history, isEmpty);
                return {
                  'reply':
                      'Consider the Hunza trip [P1] for PKR 35000 per person.',
                  'packages': [
                    {
                      'key': 'P1',
                      'name': 'Hunza trip',
                      'destination': 'Hunza',
                      'provider': 'Real Agency',
                      'price': 35000,
                      'image': 'package',
                      'ownerUid': 'owner1',
                      'packageId': 'p1',
                    },
                  ],
                };
              },
            ),
          ),
        ),
      );
      await tester.enterText(
        find.byType(TextField),
        'Mountains with a budget of PKR 50000',
      );
      await tester.tap(find.byTooltip('Ask Guide'));
      await tester.pumpAndSettle();
      expect(query, 'Mountains with a budget of PKR 50000');
      expect(find.textContaining('Consider the Hunza trip'), findsOneWidget);
      await tester.ensureVisible(find.text('Save Plan'));
      await tester.tap(find.text('Save Plan'));
      await tester.pumpAndSettle();
      expect(saved, contains('PKR 35000'));
      await tester.ensureVisible(find.text('[P1] Hunza trip'));
      await tester.tap(find.text('[P1] Hunza trip'));
      expect(selected, 'owner1/p1');
    },
  );
}
