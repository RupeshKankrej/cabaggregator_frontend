import 'dart:math';

import '../model/place_suggestion.dart';
import '../model/ride.dart';

final samplePlaces = [
  _place('Cubbon Park, Bengaluru', 12.9763, 77.5929),
  _place('Manyata Tech Park, Bengaluru', 13.0475, 77.6210),
  _place('Indiranagar Metro Station, Bengaluru', 12.9784, 77.6387),
  _place('Koramangala 5th Block, Bengaluru', 12.9345, 77.6190),
  _place('Lalbagh Botanical Garden, Bengaluru', 12.9507, 77.5848),
  _place('Malleshwaram, Bengaluru', 13.0031, 77.5643),
  _place('KSR Bengaluru Railway Station', 12.9781, 77.5697),
  _place('Hebbal Lake, Bengaluru', 13.0466, 77.5855),
  _place('Jayanagar 4th Block, Bengaluru', 12.9293, 77.5824),
];

PlaceSuggestion _place(String name, double lat, double lng) => PlaceSuggestion(
  placeId: 'sample_$name',
  description: name,
  latitude: lat,
  longitude: lng,
);

/// Same price formulas as the backend's stand-in providers.
FareResponse sampleFares(double lat1, double lng1, double lat2, double lng2) {
  double rad(double d) => d * pi / 180;
  final a =
      pow(sin(rad(lat2 - lat1) / 2), 2) +
      cos(rad(lat1)) * cos(rad(lat2)) * pow(sin(rad(lng2 - lng1) / 2), 2);
  final km = 6371 * 2 * asin(sqrt(a)) * 1.4; // roads are longer than a line
  Ride ride(String provider, String type, num perKm, num base, int pickup) =>
      Ride(
        provider: provider,
        rideType: type,
        price: km * perKm + base,
        pickupMin: pickup,
      );
  return FareResponse(
    distanceKm: km,
    tripMin: (km * 2.1).ceil(),
    receivedAt: DateTime.now(),
    rides: [
      ride('Rapido', 'Bike', 5, 10, 4),
      ride('Uber', 'Bike', 6, 15, 2),
      ride('Ola', 'Micro', 10, 20, 6),
      ride('Rapido', 'Auto', 11, 25, 3),
      ride('Ola', 'Mini', 12, 30, 5),
      ride('Uber', 'Mini', 14, 35, 5),
      ride('Ola', 'Sedan', 16, 40, 8),
      ride('Uber', 'XL', 22, 60, 7),
    ],
  );
}
