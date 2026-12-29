import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../model/place_suggestion.dart';
import 'sample_data.dart';

/// Place search. Throws when search is unavailable, so "nothing found" and
/// "search is broken" never look the same.
class PlacesService {
  PlacesService(this.config, {http.Client? client})
    : _client = client ?? http.Client();

  final AppConfig config;
  final http.Client _client;

  Future<List<PlaceSuggestion>> fetchSuggestions(String input) async {
    if (config.sample) {
      return samplePlaces
          .where(
            (p) => p.description.toLowerCase().contains(input.toLowerCase()),
          )
          .toList();
    }
    final data = await _get('autocomplete', {
      'input': input,
      'components': 'country:in',
    });
    return [
      for (final p in data['predictions'] as List<dynamic>)
        PlaceSuggestion(
          placeId: p['place_id'] as String,
          description: p['description'] as String,
        ),
    ];
  }

  /// Fills in the coordinates that search results come without.
  Future<PlaceSuggestion> locate(PlaceSuggestion place) async {
    if (place.latitude != null) return place;
    final data = await _get('details', {
      'place_id': place.placeId,
      'fields': 'geometry',
    });
    final location = data['result']['geometry']['location'];
    return PlaceSuggestion(
      placeId: place.placeId,
      description: place.description,
      latitude: (location['lat'] as num).toDouble(),
      longitude: (location['lng'] as num).toDouble(),
    );
  }

  Future<Map<String, dynamic>> _get(
    String endpoint,
    Map<String, String> query,
  ) async {
    final resp = await _client
        .get(
          Uri.https('maps.googleapis.com', '/maps/api/place/$endpoint/json', {
            ...query,
            'key': config.searchKey,
          }),
        )
        .timeout(const Duration(seconds: 10));
    final data = json.decode(utf8.decode(resp.bodyBytes));
    // Google reports a rejected key as HTTP 200 with a status inside.
    final status = data['status'];
    if (status != 'OK' && status != 'ZERO_RESULTS') {
      throw http.ClientException('Places: $status ${data['error_message']}');
    }
    return data as Map<String, dynamic>;
  }
}
