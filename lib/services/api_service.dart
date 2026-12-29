import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../model/ride.dart';
import 'sample_data.dart';

/// What went wrong, in words for a rider. Technical detail goes to the log.
enum FareProblem implements Exception {
  offline(
    'No internet connection',
    'Check your mobile data or Wi-Fi, then try again.',
  ),
  server(
    'The fare service isn’t working',
    'Nothing is wrong with your trip. Try again in a minute.',
  ),
  slow(
    'This is taking too long',
    'The fare service didn’t answer in time. Try again.',
  ),
  noRoute(
    'No road between these places',
    'Check that the pickup and drop-off points are right.',
  );

  const FareProblem(this.title, this.advice);
  final String title;
  final String advice;
}

class ApiService {
  ApiService(this.config, {http.Client? client})
    : _client = client ?? http.Client();

  final AppConfig config;
  final http.Client _client;

  Future<FareResponse> fetchRides({
    required double pickLat,
    required double pickLng,
    required double dropLat,
    required double dropLng,
  }) async {
    if (config.sample) {
      await Future.delayed(const Duration(milliseconds: 700));
      return sampleFares(pickLat, pickLng, dropLat, dropLng);
    }

    try {
      final resp = await _client
          .post(
            Uri.parse(
              '${config.backendUrl.replaceFirst(RegExp(r'/+$'), '')}/api/v1/compare',
            ),
            headers: {'Content-Type': 'application/json'},
            body: json.encode({
              'fromLat': pickLat,
              'fromLon': pickLng,
              'toLat': dropLat,
              'toLon': dropLng,
            }),
          )
          .timeout(const Duration(seconds: 20));
      if (resp.statusCode != 200) {
        log('Compare failed: ${resp.statusCode} ${resp.body}');
        throw FareProblem.server;
      }
      return parseFares(utf8.decode(resp.bodyBytes));
    } on TimeoutException {
      throw FareProblem.slow;
    } on SocketException catch (e) {
      log('Compare failed', error: e);
      // 61 and 111 are "connection refused": the network works, the server doesn't.
      throw const [61, 111].contains(e.osError?.errorCode)
          ? FareProblem.server
          : FareProblem.offline;
    } on http.ClientException catch (e) {
      log('Compare failed', error: e);
      throw FareProblem.offline;
    } on IOException catch (e) {
      log('Compare failed', error: e); // such as a bad certificate
      throw FareProblem.server;
    }
  }
}

/// Reads the backend's CompareResponseDTO. One unreadable quote is dropped
/// rather than hiding the others.
FareResponse parseFares(String body) {
  try {
    final data = json.decode(body) as Map<String, dynamic>;
    final quotes = data['fareQuotes'] as List<dynamic>;
    final distanceKm = (data['distanceInKm'] as num).toDouble();
    final tripMinutes = (data['durationInMinutes'] as num).toDouble();
    // The backend answers 0 km when Google finds no route, with base-fee prices.
    if (distanceKm <= 0) throw FareProblem.noRoute;

    final rides = quotes
        .map((q) => _parseQuote(q, tripSeconds: (tripMinutes * 60).round()))
        .nonNulls
        .toList();
    if (rides.isEmpty && quotes.isNotEmpty) {
      throw const FormatException('no readable quote');
    }
    return FareResponse(
      rides: rides,
      distanceKm: distanceKm,
      tripMin: tripMinutes.round(),
      receivedAt: DateTime.now(),
    );
  } on FareProblem {
    rethrow;
  } catch (e) {
    log('Unreadable fares', error: e);
    throw FareProblem.server;
  }
}

Ride? _parseQuote(dynamic quote, {required int tripSeconds}) {
  if (quote case {
    'provider': final String provider,
    'rideType': final String rideType,
    'estimatedFare': final num fare,
  } when provider.isNotEmpty && rideType.isNotEmpty && fare > 0) {
    final eta = quote['etaSeconds'];
    // Older backends send the whole trip's time as Ola's pickup time.
    final known = eta is num && eta >= 0 && (eta - tripSeconds).abs() > 1;
    return Ride(
      provider: provider[0].toUpperCase() + provider.substring(1).toLowerCase(),
      rideType: rideType[0].toUpperCase() + rideType.substring(1),
      price: fare.toDouble(),
      pickupMin: known ? (eta / 60).ceil() : null,
    );
  }
  return null;
}
