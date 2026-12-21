import 'dart:async';
import 'dart:typed_data';
import 'dart:js_interop';

import 'package:flutter/services.dart';
import 'package:web/web.dart' as web;

import 'receipt_pdf.dart';

Future<dynamic> invokePlatform(
  String channel,
  String method,
  dynamic arguments,
) async {
  if (channel == 'safar/onboarding') {
    if (method == 'isComplete') {
      try {
        return web.window.localStorage.getItem('safar.introComplete') == 'true';
      } catch (_) {
        return false;
      }
    }
    if (method == 'complete') {
      try {
        web.window.localStorage.setItem('safar.introComplete', 'true');
      } catch (_) {}
      return null;
    }
  }
  if (channel == 'safar/room_photos' && method == 'pickRoomPhoto') {
    return _pickPhoto();
  }
  if (channel == 'safar/rental_slip' &&
      const [
        'downloadPdf',
        'downloadAgencyPdf',
        'downloadGuestHousePdf',
        'downloadTravelerPdf',
      ].contains(method)) {
    if (arguments is! Map) {
      throw PlatformException(
        code: 'invalid_data',
        message: 'Booking details are missing.',
      );
    }
    final prepared = arguments['pdfBytes'];
    final bytes = prepared is Uint8List
        ? prepared
        : await buildReceiptPdf(arguments);
    final safeId = '${arguments['bookingId'] ?? 'booking'}'.replaceAll(
      RegExp(r'[^A-Za-z0-9_-]'),
      '_',
    );
    final name = 'Safar_$safeId.pdf';
    final url = web.URL.createObjectURL(
      web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: 'application/pdf')),
    );
    final link = web.HTMLAnchorElement()
      ..href = url
      ..download = name;
    web.document.body?.append(link);
    link.click();
    link.remove();
    Timer(const Duration(minutes: 1), () => web.URL.revokeObjectURL(url));
    return name;
  }
  if (channel == 'safar/contact') {
    if (method == 'contactProvider' && arguments is Map) {
      final phone = '${arguments['phone'] ?? ''}';
      final action = arguments['action'];
      if (!RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(phone) ||
          !['call', 'whatsapp'].contains(action)) {
        throw PlatformException(
          code: 'invalid_phone',
          message: 'A valid provider phone number is required.',
        );
      }
      final url = action == 'call'
          ? 'tel:$phone'
          : Uri.https('wa.me', '/${phone.substring(1)}', {
              'text': '${arguments['message'] ?? 'Hello!'}',
            }).toString();
      _openLink(url);
      return null;
    }
    if (method == 'openWhatsApp' && arguments is String) {
      _openLink(Uri.https('wa.me', '/', {'text': arguments}).toString());
      return null;
    }
  }
  if (channel == 'safar/maps' &&
      method == 'openPickupMap' &&
      arguments is String) {
    _openLink(
      Uri.https('www.google.com', '/maps/search/', {
        'api': '1',
        'query': arguments,
      }).toString(),
    );
    return null;
  }
  throw MissingPluginException('Unsupported browser action: $channel/$method');
}

void _openLink(String url) {
  final link = web.HTMLAnchorElement()
    ..href = url
    ..target = '_blank'
    ..rel = 'noopener noreferrer';
  web.document.body?.append(link);
  link.click();
  link.remove();
}

Future<String?> _pickPhoto() async {
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = 'image/jpeg,image/png,image/webp';
  final selected = Completer<String?>();
  late final StreamSubscription<web.Event> change;
  change = input.onChange.listen((_) async {
    try {
      final file = input.files?.item(0);
      if (file == null) {
        if (!selected.isCompleted) selected.complete(null);
        return;
      }
      if (file.size < 1 ||
          file.size > 5 * 1024 * 1024 ||
          !['image/jpeg', 'image/png', 'image/webp'].contains(file.type)) {
        throw PlatformException(
          code: 'invalid_photo',
          message: 'Choose a JPEG, PNG or WebP photo up to 5 MB.',
        );
      }
      final reader = web.FileReader();
      final loaded = reader.onLoadEnd.first;
      reader.readAsDataURL(file);
      await loaded;
      if (reader.error != null || reader.result == null) {
        throw PlatformException(
          code: 'read_failed',
          message: 'The photo could not be read.',
        );
      }
      if (!selected.isCompleted) {
        selected.complete((reader.result as JSString).toDart);
      }
    } catch (error, stack) {
      if (!selected.isCompleted) selected.completeError(error, stack);
    }
  });
  final cancel = ((web.Event _) {
    if (!selected.isCompleted) selected.complete(null);
  }).toJS;
  input.addEventListener('cancel', cancel);
  web.document.body?.append(input);
  input.click();
  try {
    return await selected.future.timeout(
      const Duration(minutes: 3),
      onTimeout: () => null,
    );
  } finally {
    await change.cancel();
    input.removeEventListener('cancel', cancel);
    input.remove();
  }
}
