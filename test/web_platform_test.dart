import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:safar_ai/core/platform/photo_bytes_web.dart';
import 'package:safar_ai/core/platform/photo_error.dart';
import 'package:safar_ai/core/platform/receipt_pdf.dart';

void main() {
  test(
    'Browser photo bytes are preserved without using native files',
    () async {
      final bytes = [0xff, 0xd8, 0xff, 0x01];
      expect(
        await readPhotoBytes(
          'data:image/jpeg;base64,${base64Encode(bytes)}',
          1024,
        ),
        bytes,
      );
    },
  );
  test('Browser photo reader rejects paths and oversized selections', () async {
    await expectLater(
      readPhotoBytes('/private/photo.jpg', 1024),
      throwsA(isA<PhotoReadException>()),
    );
    await expectLater(
      readPhotoBytes(
        'data:image/jpeg;base64,${base64Encode(List.filled(1025, 0))}',
        1024,
      ),
      throwsA(isA<PhotoReadException>()),
    );
  });
  test('Browser receipt is a real PDF with booking details', () async {
    final bytes = await buildReceiptPdf({
      'bookingId': 'TEST-123',
      'provider': 'Test Guest House',
      'rows': [
        {'label': 'Guest Name', 'value': 'Test Traveler'},
        {'label': 'Total', 'value': 'PKR 5000'},
      ],
    });
    expect(ascii.decode(bytes.take(5).toList()), '%PDF-');
    expect(bytes.length, greaterThan(1000));
  });
}
