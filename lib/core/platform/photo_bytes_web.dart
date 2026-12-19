import 'dart:typed_data';

import 'photo_error.dart';

Future<Uint8List> readPhotoBytes(String source, int maxBytes) async {
  if (!source.startsWith('data:image/') ||
      source.length > (maxBytes * 4 ~/ 3) + 256) {
    throw const PhotoReadException(
      'Choose the photo again within the size limit.',
    );
  }
  try {
    final bytes = UriData.parse(source).contentAsBytes();
    if (bytes.isEmpty || bytes.length > maxBytes) {
      throw const PhotoReadException(
        'The selected photo is too large or empty.',
      );
    }
    return bytes;
  } on FormatException {
    throw const PhotoReadException(
      'The selected photo could not be read. Choose it again.',
    );
  }
}
