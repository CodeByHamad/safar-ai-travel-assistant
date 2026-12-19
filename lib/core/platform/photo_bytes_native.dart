import 'dart:io';
import 'dart:typed_data';

import 'photo_error.dart';

Future<Uint8List> readPhotoBytes(String source, int maxBytes) async {
  final file = File(
    source.startsWith('file://') ? Uri.parse(source).toFilePath() : source,
  );
  if (!await file.exists()) {
    throw const PhotoReadException(
      'The photo is no longer on this device. Choose it again.',
    );
  }
  final length = await file.length();
  if (length < 1 || length > maxBytes) {
    throw PhotoReadException(
      'Choose a photo up to ${maxBytes ~/ (1024 * 1024)} MB.',
    );
  }
  final bytes = await file.readAsBytes();
  if (bytes.isEmpty || bytes.length > maxBytes) {
    throw const PhotoReadException(
      'The selected photo changed. Choose it again.',
    );
  }
  return bytes;
}
