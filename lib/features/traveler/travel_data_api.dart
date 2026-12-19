import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class TravelDataException implements Exception {
  const TravelDataException(this.message);
  final String message;
  @override
  String toString() => message;
}

class TravelDataApi {
  static const origin = String.fromEnvironment('SAFAR_IMAGE_WORKER_URL');
  Future<Map<String, dynamic>> post(
    String path,
    Map<String, dynamic> data,
  ) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null)
      throw const TravelDataException('Sign in to use this feature.');
    final base = Uri.tryParse(origin);
    if (base == null || base.scheme != 'https' || !base.hasAuthority) {
      throw const TravelDataException(
        'Travel services are not configured in this build.',
      );
    }
    final client = http.Client();
    try {
      final token = await user.getIdToken();
      final r = await client
          .post(
            base.replace(path: path),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(data),
          )
          .timeout(const Duration(seconds: 80));
      final body = jsonDecode(r.body) as Map<String, dynamic>;
      if (r.statusCode != 200) {
        throw TravelDataException(switch (body['error']) {
          'travel_rate_limit' => 'Please wait a moment before trying again. The service usage limit has been reached.',
          'guide_not_configured' =>
            'Guide AI is not enabled on the server yet.',
          'guide_catalog_unavailable' =>
            'Safar packages could not be searched. Please try again shortly.',
          'guide_temporarily_unavailable' => 'Guide is temporarily unavailable or its daily AI allowance has been reached. Please try again later.',
          'route_not_found' => 'No driving route was found between these points. Try a nearby road.',
          'invalid_firebase_token' || 'traveler_required' =>
            'Sign in with your Traveler account and try again.',
          _ => 'Live travel data could not be loaded. Check your connection and try again.',
        });
      }
      return body;
    } on TravelDataException {
      rethrow;
    } catch (_) {
      throw const TravelDataException(
        'Could not reach Safar. Check your internet connection and try again.',
      );
    } finally {
      client.close();
    }
  }

  Future<List<TravelPlace>> places(String query) async {
    final d = await post('/v1/travel/places', {'query': query});
    return (d['places'] as List)
        .map(
          (p) => TravelPlace(
            name: p['name'] as String,
            latitude: (p['latitude'] as num).toDouble(),
            longitude: (p['longitude'] as num).toDouble(),
            type: p['type'] as String? ?? '',
          ),
        )
        .toList();
  }
}

class TravelPlace {
  const TravelPlace({
    required this.name,
    required this.latitude,
    required this.longitude,
    this.type = '',
  });
  final String name, type;
  final double latitude, longitude;
  List<double> get point => [latitude, longitude];
}

String weatherLabel(int code) => switch (code) {
  0 => 'Clear sky',
  1 || 2 => 'Partly cloudy',
  3 => 'Overcast',
  45 || 48 => 'Fog',
  >= 51 && <= 57 => 'Drizzle',
  >= 61 && <= 67 => 'Rain',
  >= 71 && <= 77 => 'Snow',
  >= 80 && <= 82 => 'Rain showers',
  85 || 86 => 'Snow showers',
  >= 95 => 'Thunderstorms',
  _ => 'Weather update',
};
