import 'dart:async';
import 'dart:convert';

import '../../core/platform/photo_bytes.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class RegistrationCoverException implements Exception {
  const RegistrationCoverException(this.message);
  final String message;
}

class RegistrationCoverUploader {
  static const _workerOrigin = String.fromEnvironment('SAFAR_IMAGE_WORKER_URL');
  static const _deliveryPrefix = 'https://ik.imagekit.io/safarapp2026/';
  static const _route = '/v1/media/registration-cover/uploads';
  static const _timeout = Duration(seconds: 25);
  static const _uploadTimeout = Duration(seconds: 90);
  static const _maxBytes = 5 * 1024 * 1024;

  Future<String> upload(User user, String source) => _upload(user, source);

  Future<String> uploadAvatar(User user, String source) =>
      _upload(user, source, path: '/v1/media/profile/avatar');

  Future<String> uploadRoomPhoto(
    User user,
    String source, {
    required String roomId,
    required String slot,
  }) => _upload(user, source, path: '/v1/media/rooms/$roomId/photos/$slot');

  Future<String> uploadDealBanner(
    User user,
    String source, {
    required String dealId,
  }) => _upload(user, source, path: '/v1/media/deals/$dealId/banner');

  Future<String> uploadRentalVehiclePhoto(
    User user,
    String source, {
    required String vehicleId,
    required String slot,
  }) =>
      _upload(user, source, path: '/v1/media/vehicles/$vehicleId/photos/$slot');

  Future<String> uploadRentalCampaignBanner(
    User user,
    String source, {
    required String campaignId,
  }) => _upload(user, source, path: '/v1/media/campaigns/$campaignId/banner');

  Future<String> uploadAgencyPhoto(
    User user,
    String source, {
    required String resource,
    required String id,
    required String slot,
  }) => _upload(
    user,
    source,
    path: '/v1/media/agency-$resource/$id/photos/$slot',
  );

  Future<String> _upload(User user, String source, {String? path}) async {
    if (source.startsWith('https://') ||
        source.startsWith('gs://') ||
        source.startsWith('assets/') ||
        (!source.contains('/') &&
            !source.contains('\\') &&
            !source.contains('.'))) {
      return source;
    }
    final uri = Uri.tryParse(_workerOrigin);
    if (uri == null ||
        uri.scheme != 'https' ||
        !uri.hasAuthority ||
        uri.userInfo.isNotEmpty ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw const RegistrationCoverException(
        'Photo uploads are not configured for this build. Contact Safar support.',
      );
    }
    final bytes = await readPhotoBytes(source, _maxBytes);
    final length = bytes.length;
    final contentType = _imageFormat(bytes);
    final token = await user.getIdToken();
    if (token == null || token.isEmpty) {
      throw const RegistrationCoverException(
        'Sign in again to upload a photo.',
      );
    }
    final client = http.Client();
    var step = 'opening the upload';
    try {
      var uploadPath = path;
      if (uploadPath == null) {
        final start = await _post(client, uri.replace(path: _route), token, {
          'contentType': contentType,
          'sizeBytes': length,
        });
        if (start.containsKey('url')) return _coverUrl(start['url']);
        final session = start['sessionId'];
        if (session is! String ||
            !RegExp(r'^[a-f0-9-]{36}$').hasMatch(session)) {
          throw const RegistrationCoverException(
            'Invalid photo upload response.',
          );
        }
        uploadPath = '$_route/$session/photo';
      }
      step = 'sending and verifying the photo';
      if (bytes.length > _maxBytes) {
        throw const RegistrationCoverException('Choose a photo up to 5 MB.');
      }
      final request = http.Request('POST', uri.replace(path: uploadPath))
        ..followRedirects = false
        ..headers.addAll({
          'Authorization': 'Bearer $token',
          'Content-Type': contentType,
        })
        ..bodyBytes = bytes;
      final response = await http.Response.fromStream(
        await client.send(request).timeout(_uploadTimeout),
      ).timeout(_uploadTimeout);
      if (path?.startsWith('/v1/media/vehicles/') == true &&
          response.statusCode == 404) {
        throw const RegistrationCoverException(
          'The server does not have vehicle photo uploads enabled yet.',
        );
      }
      return _coverUrl(_checkResponse(response)['url']);
    } on RegistrationCoverException {
      rethrow;
    } on TimeoutException {
      debugPrint('Safar cover: timed out while $step');
      throw RegistrationCoverException(
        'Safar timed out while $step. Retry with the same email.',
      );
    } on Exception catch (error) {
      debugPrint('Safar cover: ${error.runtimeType} while $step');
      throw RegistrationCoverException(
        'Safar could not finish $step. Retry with the same email.',
      );
    } finally {
      client.close();
    }
  }

  String _imageFormat(List<int> header) {
    bool matches(int offset, List<int> signature) {
      if (header.length < offset + signature.length) return false;
      for (var i = 0; i < signature.length; i++) {
        if (header[offset + i] != signature[i]) return false;
      }
      return true;
    }

    if (matches(0, const [0xff, 0xd8, 0xff])) return 'image/jpeg';
    if (matches(0, const [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a])) {
      return 'image/png';
    }
    if (matches(0, const [0x52, 0x49, 0x46, 0x46]) &&
        matches(8, const [0x57, 0x45, 0x42, 0x50])) {
      return 'image/webp';
    }
    throw const RegistrationCoverException(
      'Choose a JPEG, PNG, or WebP photo. HEIC photos and other formats are not supported.',
    );
  }

  Future<Map<String, dynamic>> _post(
    http.Client client,
    Uri url,
    String token,
    Map<String, Object?> body,
  ) async {
    final request = http.Request('POST', url)
      ..followRedirects = false
      ..headers.addAll({
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      })
      ..body = jsonEncode(body);
    final response = await http.Response.fromStream(
      await client.send(request).timeout(_timeout),
    ).timeout(_timeout);
    return _checkResponse(response);
  }

  Map<String, dynamic> _checkResponse(http.Response response) {
    final data = jsonDecode(response.body);
    if (data is! Map<String, dynamic>) {
      throw const RegistrationCoverException('Invalid photo upload response.');
    }
    if (response.statusCode >= 200 && response.statusCode < 300) return data;
    throw RegistrationCoverException(switch (data['error']) {
      'cover_upload_in_progress' =>
        'A photo upload is already open. Wait up to 3 minutes, then retry.',
      'cover_not_allowed' => 'This account cannot upload a registration cover. Use the same email and business role you registered with.',
      'invalid_firebase_token' => 'Sign in again to upload a photo.',
      'room_photo_not_allowed' || 'guest_house_media_not_allowed' =>
        'Only the signed-in guest house owner can upload this photo.',
      'rental_media_not_allowed' =>
        'Only the signed-in rental company owner can upload vehicle photos.',
      'invalid_uploaded_image' => 'The photo could not be verified. Choose a JPEG, PNG, or WebP up to 5 MB and 6000 pixels per side.',
      'upload_session_not_found' || 'upload_session_changed' =>
        'The photo upload session expired. Retry with the same email.',
      'imagekit_rejected_image' => 'ImageKit rejected the photo. Try a different JPEG, PNG, or WebP photo.',
      _ =>
        'The photo upload service returned HTTP ${response.statusCode}. Try again with the same email.',
    });
  }

  String _coverUrl(Object? value) {
    if (value is String && value.startsWith(_deliveryPrefix)) return value;
    throw const RegistrationCoverException('Invalid uploaded photo address.');
  }
}
