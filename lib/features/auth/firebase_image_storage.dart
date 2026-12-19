import '../../core/platform/photo_bytes.dart';

import 'package:firebase_storage/firebase_storage.dart';

/// Uploads images selected by the app's existing photo picker.
/// Asset names and already uploaded URLs are returned unchanged.
class FirebaseImageStorage {
  static const maxImageBytes = 9 * 1024 * 1024;
  FirebaseImageStorage({FirebaseStorage? storage}) : _storageOverride = storage;

  final FirebaseStorage? _storageOverride;
  FirebaseStorage? _storageInstance;
  FirebaseStorage get _storage =>
      _storageOverride ?? (_storageInstance ??= FirebaseStorage.instance);

  Future<String> uploadProfileImage(String uid, String path) =>
      uploadLocalImage('users/$uid/profile/avatar', path);

  Future<String> uploadBusinessImage(
    String uid,
    String category,
    String path, {
    String? fileName,
  }) => uploadLocalImage(
    'businesses/$uid/$category/${fileName ?? _fileName(path)}',
    path,
  );

  Future<String> uploadLocalImage(String storagePath, String source) async {
    if (_isRemote(source) || source.startsWith('assets/')) return source;
    final path = source.startsWith('file://')
        ? Uri.parse(source).toFilePath()
        : source;
    final bytes = await readPhotoBytes(source, maxImageBytes);
    final extension = path.contains('.')
        ? path.split('.').last.toLowerCase()
        : 'jpg';
    final contentType = source.startsWith('data:image/')
        ? UriData.parse(source).mimeType
        : switch (extension) {
            'png' => 'image/png',
            'webp' => 'image/webp',
            'heic' || 'heif' => 'image/heic',
            _ => 'image/jpeg',
          };
    final reference = _storage.ref().child(storagePath);
    await reference.putData(bytes, SettableMetadata(contentType: contentType));
    return reference.getDownloadURL();
  }

  Future<void> deleteRemoteImage(String? url) async {
    if (url == null || !url.startsWith('https://')) return;
    try {
      await _storage.refFromURL(url).delete();
    } on FirebaseException catch (error) {
      if (error.code != 'object-not-found') rethrow;
    }
  }

  Future<List<String>> uploadBusinessImages(
    String uid,
    String category,
    List<String> images,
  ) async {
    final uploaded = <String>[];
    for (var index = 0; index < images.length; index++) {
      uploaded.add(
        await uploadBusinessImage(
          uid,
          category,
          images[index],
          fileName: '${index + 1}_${_fileName(images[index])}',
        ),
      );
    }
    return uploaded;
  }

  bool _isRemote(String value) =>
      value.startsWith('https://') || value.startsWith('gs://');

  String _fileName(String path) {
    if (path.startsWith('data:image/')) return 'selected-image.jpg';
    final clean = path.split('?').first.replaceAll('\\', '/');
    final name = clean.split('/').last;
    return name.isEmpty
        ? 'image.jpg'
        : name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
  }
}
