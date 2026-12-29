enum Vehicle {
  bike('Bike'),
  auto('Auto'),
  car('Car');

  const Vehicle(this.label);
  final String label;
}

enum RideSort { fare, pickup }

class Ride {
  const Ride({
    required this.provider,
    required this.rideType,
    required this.price,
    this.pickupMin,
  });

  final String provider;
  final String rideType; // e.g. "Mini", "XL"
  final double price;

  /// Minutes until the driver arrives. Null when the provider gave none.
  final int? pickupMin;

  String get name => '$provider $rideType';

  Vehicle get vehicle => switch (rideType.toLowerCase()) {
    'bike' => Vehicle.bike,
    'auto' => Vehicle.auto,
    _ => Vehicle.car,
  };
}

/// Every fare for one route.
class FareResponse {
  const FareResponse({
    required this.rides,
    required this.distanceKm,
    required this.tripMin,
    required this.receivedAt,
  });

  final List<Ride> rides;
  final double distanceKm;
  final int tripMin;

  /// By this phone's clock, so "2 min ago" is right even if the server's is off.
  final DateTime receivedAt;

  /// Providers the server asks but that gave no fare this time.
  List<String> get silentProviders => [
    for (final p in const ['Ola', 'Uber', 'Rapido'])
      if (!rides.any((r) => r.provider == p)) p,
  ];
}

int _byFare(Ride a, Ride b) => a.price.compareTo(b.price);

int _byPickup(Ride a, Ride b) {
  if (a.pickupMin == null || b.pickupMin == null) {
    return (a.pickupMin == null ? 1 : 0) - (b.pickupMin == null ? 1 : 0);
  }
  return a.pickupMin!.compareTo(b.pickupMin!);
}

/// Best first. Ties go to the other measure; unknown pickup times go last.
List<Ride> sortRides(Iterable<Ride> rides, RideSort sort) {
  return rides.toList()..sort((a, b) {
    final fare = _byFare(a, b);
    final pickup = _byPickup(a, b);
    return sort == RideSort.fare
        ? (fare != 0 ? fare : pickup)
        : (pickup != 0 ? pickup : fare);
  });
}

Ride? cheapestOf(Iterable<Ride> rides) =>
    sortRides(rides, RideSort.fare).firstOrNull;

Ride? fastestOf(Iterable<Ride> rides) => sortRides(
  rides.where((r) => r.pickupMin != null),
  RideSort.pickup,
).firstOrNull;
