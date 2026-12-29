import 'dart:convert';
import 'dart:io';

import 'package:cab_aggregator/config.dart';
import 'package:cab_aggregator/model/ride.dart';
import 'package:cab_aggregator/services/api_service.dart';
import 'package:cab_aggregator/view/fare_list_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, dynamic> quote(
  String provider,
  String type,
  Object? fare,
  Object? eta,
) => {
  'provider': provider,
  'rideType': type,
  'estimatedFare': fare,
  'distanceInKm': 14.57,
  'etaSeconds': eta,
};

String body(List<Object?> quotes, {num km = 14.565, num min = 30.31}) =>
    json.encode({
      'fareQuotes': quotes,
      'distanceInKm': km,
      'durationInMinutes': min,
      'timeStamp': 1761482358474,
    });

Ride ride(String type, double price, int? pickup) =>
    Ride(provider: 'Uber', rideType: type, price: price, pickupMin: pickup);

Matcher fails(FareProblem problem) => throwsA(problem);

void main() {
  group('parseFares', () {
    test('reads the backend response', () {
      final r = parseFares(
        body([
          quote('RAPIDO', 'Bike', 82.83, 161),
          quote('OLA', 'Mini', 205, 60),
        ]),
      );
      expect(r.rides.map((r) => r.name), ['Rapido Bike', 'Ola Mini']);
      expect(r.rides.first.price, 82.83);
      expect(r.rides.map((r) => r.pickupMin), [3, 1]); // rounded up
      expect(r.distanceKm, 14.565);
      expect(r.tripMin, 30);
      expect(r.silentProviders, ['Uber']);
    });

    test('does not pass off the trip time as a pickup time', () {
      // An older backend sends 30.31 min, cut to whole seconds, for Ola.
      final r = parseFares(body([quote('OLA', 'Micro', 166, 1818)]));
      expect(r.rides.single.pickupMin, isNull);
    });

    test('drops unreadable quotes and keeps the rest', () {
      final r = parseFares(
        body([
          quote('UBER', 'Mini', null, 100),
          quote('UBER', '', 100, 100),
          'nonsense',
          quote('UBER', 'XL', 380, null),
        ]),
      );
      expect(r.rides.single.name, 'Uber XL');
      expect(r.rides.single.pickupMin, isNull);
    });

    test('no quotes is an empty result, not a failure', () {
      expect(parseFares(body([])).rides, isEmpty);
    });

    test('0 km means there is no road', () {
      expect(
        () => parseFares(body([quote('OLA', 'Mini', 30, 0)], km: 0, min: 0)),
        fails(FareProblem.noRoute),
      );
    });

    test('anything else unreadable is a server problem', () {
      for (final bad in [
        '',
        '<html>',
        '[]',
        '{}',
        body(['x']),
      ]) {
        expect(() => parseFares(bad), fails(FareProblem.server), reason: bad);
      }
    });
  });

  group('sorting', () {
    final rides = [
      ride('XL', 380, 7),
      ride('Mini', 239, null),
      ride('Bike', 102, 5),
      ride('Auto', 102, 2),
      ride('Sedan', 300, 2),
    ];
    List<String> types(RideSort s) =>
        sortRides(rides, s).map((r) => r.rideType).toList();

    test('by fare, ties to the quicker pickup', () {
      expect(types(RideSort.fare), ['Auto', 'Bike', 'Mini', 'Sedan', 'XL']);
    });

    test('by pickup, ties to the lower fare, unknown last', () {
      expect(types(RideSort.pickup), ['Auto', 'Sedan', 'Bike', 'XL', 'Mini']);
    });

    test('cheapest and fastest', () {
      expect(cheapestOf(rides)!.rideType, 'Auto');
      expect(
        fastestOf([ride('Mini', 1, null), ride('XL', 9, 4)])!.rideType,
        'XL',
      );
      expect(fastestOf([ride('Mini', 1, null)]), isNull);
      expect(cheapestOf([]), isNull);
    });
  });

  group('ApiService', () {
    Future<FareResponse> fetch(MockClientHandler handler, {String? url}) =>
        ApiService(
          AppConfig(backendUrl: url ?? 'http://server:8080/'),
          client: MockClient(handler),
        ).fetchRides(pickLat: 1, pickLng: 2, dropLat: 3, dropLng: 4);

    test('posts the route the backend expects', () async {
      late http.Request sent;
      await fetch((req) async {
        sent = req;
        return http.Response(body([]), 200);
      }, url: 'http://server:8080/base/');
      expect('${sent.url}', 'http://server:8080/base/api/v1/compare');
      expect(json.decode(sent.body), {
        'fromLat': 1,
        'fromLon': 2,
        'toLat': 3,
        'toLon': 4,
      });
    });

    test('turns failures into something a rider can read', () {
      expect(
        fetch((_) async => http.Response('{"code":"internal_error"}', 500)),
        fails(FareProblem.server),
      );
      expect(
        fetch(
          (_) =>
              throw const SocketException('x', osError: OSError('refused', 61)),
        ),
        fails(FareProblem.server),
      );
      expect(
        fetch((_) => throw const SocketException('Failed host lookup')),
        fails(FareProblem.offline),
      );
    });
  });

  test('settings: placeholders count as missing', () {
    expect(const AppConfig().missing, ['BACKEND_URL', 'GOOGLE_MAPS_API_KEY']);
    expect(
      const AppConfig(
        backendUrl: '[http://10.0.2.2:8080](x)',
        mapsKey: 'YOUR_GOOGLE_MAPS_API_KEY',
      ).missing,
      hasLength(2),
    );
    expect(AppConfig.samples.missing, isEmpty);
    const ready = AppConfig(
      backendUrl: 'http://10.0.2.2:8080',
      mapsKey: 'maps',
      placesKey: 'YOUR_GOOGLE_PLACES_API_KEY',
    );
    expect(ready.missing, isEmpty);
    expect(ready.searchKey, 'maps');
  });

  test('ago', () {
    final now = DateTime(2026, 1, 1, 12);
    String at(Duration d) => ago(now.subtract(d), now);
    expect(at(const Duration(seconds: 50)), 'just now');
    expect(at(const Duration(minutes: 4, seconds: 50)), '4 min ago');
    expect(at(const Duration(minutes: 130)), '2 hr ago');
  });
}
