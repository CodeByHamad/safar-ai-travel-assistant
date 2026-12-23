import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class EmailOtpException implements Exception {
  const EmailOtpException(this.message, {this.retryAfter = 0});
  final String message;
  final int retryAfter;
}

class EmailOtpChallenge {
  const EmailOtpChallenge({
    required this.id,
    required this.retryAfter,
    this.verified = false,
  });
  final String id;
  final int retryAfter;
  final bool verified;
}

class EmailOtpService {
  EmailOtpService({FirebaseAuth? auth, http.Client? client, String? origin})
    : _authOverride = auth,
      _client = client ?? http.Client(),
      _ownsClient = client == null,
      _origin = origin ?? const String.fromEnvironment('SAFAR_OTP_WORKER_URL');
  final FirebaseAuth? _authOverride;
  final http.Client _client;
  final bool _ownsClient;
  final String _origin;
  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;
  String get email => _auth.currentUser?.email ?? '';

  Future<EmailOtpChallenge> request({bool resend = false}) async {
    final uid = _auth.currentUser?.uid;
    final data = await _post('request', {'resend': resend});
    if (data['verified'] == true) {
      await _refresh(uid);
      return const EmailOtpChallenge(id: '', retryAfter: 0, verified: true);
    }
    final id = data['challengeId'];
    if (id is! String || !RegExp(r'^[a-f0-9-]{36}$').hasMatch(id)) {
      throw const EmailOtpException(
        'The verification service returned an invalid response. Try again.',
      );
    }
    return EmailOtpChallenge(id: id, retryAfter: _seconds(data['retryAfter']));
  }

  Future<void> verify(String challengeId, String code) async {
    if (!RegExp(r'^\d{6}$').hasMatch(code))
      throw const EmailOtpException(
        'Enter the six-digit code from your email.',
      );
    final uid = _auth.currentUser?.uid;
    final data = await _post('verify', {
      'challengeId': challengeId,
      'code': code,
    });
    if (data['verified'] != true)
      throw const EmailOtpException(
        'Your email could not be verified. Try again.',
      );
    await _refresh(uid);
  }

  Future<void> _refresh(String? uid) async {
    final user = _auth.currentUser;
    if (uid == null || user?.uid != uid)
      throw const EmailOtpException('Your session changed. Sign in again.');
    await user!.reload();
    final refreshed = _auth.currentUser;
    if (refreshed?.uid != uid)
      throw const EmailOtpException('Your session changed. Sign in again.');
    if (!refreshed!.emailVerified)
      throw const EmailOtpException(
        'Verification is still being updated. Try again in a moment.',
      );
    final token = await refreshed.getIdToken(true);
    if (token == null || token.isEmpty)
      throw const EmailOtpException(
        'Your session could not be refreshed. Sign in again.',
      );
    if (_auth.currentUser?.uid != uid)
      throw const EmailOtpException('Your session changed. Sign in again.');
  }

  Future<Map<String, dynamic>> _post(
    String action,
    Map<String, dynamic> body,
  ) async {
    final origin = Uri.tryParse(_origin);
    if (origin == null ||
        origin.scheme != 'https' ||
        origin.host.isEmpty ||
        origin.hasQuery ||
        origin.hasFragment ||
        (origin.path.isNotEmpty && origin.path != '/')) {
      throw const EmailOtpException(
        'Email verification is not configured for this build.',
      );
    }
    final user = _auth.currentUser;
    if (user == null)
      throw const EmailOtpException('Sign in again to verify your email.');
    try {
      final token = await user.getIdToken();
      if (token == null || token.isEmpty)
        throw const EmailOtpException('Sign in again to verify your email.');
      final response = await _client
          .post(
            origin.replace(path: '/v1/email/otp/$action'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 30));
      if (_auth.currentUser?.uid != user.uid)
        throw const EmailOtpException('Your session changed. Sign in again.');
      final data = jsonDecode(response.body);
      if (data is! Map<String, dynamic>) throw const FormatException();
      if (response.statusCode != 200) {
        final message = switch (data['error']) {
          'otp_not_configured' =>
            'Email verification is not configured yet. Contact Safar support.',
          'otp_recent_login_required' ||
          'otp_session_expired' ||
          'invalid_firebase_token' =>
            'Your session expired. Sign in again to verify your email.',
          'otp_resend_wait' => 'Please wait before requesting another code.',
          'otp_rate_limited' =>
            'Too many verification requests. Please try again later.',
          'otp_invalid_or_expired' =>
            'The code is incorrect or expired. Check it or request a new code.',
          'otp_invalid_request' => 'Enter the six-digit code from your email.',
          'otp_verification_pending' =>
            'Verification is in progress. Please try again in a moment.',
          'otp_delivery_failed' =>
            'The email could not be sent. Please try again shortly.',
          _ =>
            'Email verification is temporarily unavailable. Please try again.',
        };
        throw EmailOtpException(
          message,
          retryAfter: _seconds(data['retryAfter']),
        );
      }
      return data;
    } on EmailOtpException {
      rethrow;
    } on TimeoutException {
      throw const EmailOtpException(
        'The request timed out. Check your connection and try again.',
      );
    } on Exception {
      throw const EmailOtpException(
        'Could not reach email verification. Check your connection and try again.',
      );
    }
  }

  static int _seconds(dynamic value) =>
      value is int ? value.clamp(0, 86400) : 0;
  void dispose() {
    if (_ownsClient) _client.close();
  }
}
