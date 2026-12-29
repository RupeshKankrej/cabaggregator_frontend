import 'package:geolocator/geolocator.dart';

import '../config.dart';
import '../model/place_suggestion.dart';
import 'sample_data.dart';

/// Why there is no current location, and the button that helps.
enum LocationProblem implements Exception {
  off('Location is off on this device.', 'Turn on'),
  denied('Cab Aggregator can’t see your location.', 'Allow'),
  blocked(
    'Location is blocked for Cab Aggregator in your device’s settings.',
    'Settings',
  ),
  unavailable('Couldn’t find your location.', 'Try again');

  const LocationProblem(this.message, this.action);
  final String message;
  final String action;
}

class LocationService {
  const LocationService(this.config);
  final AppConfig config;

  Future<PlaceSuggestion> current() async {
    if (config.sample) return samplePlaces.first;
    if (!await Geolocator.isLocationServiceEnabled()) throw LocationProblem.off;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) throw LocationProblem.denied;
    if (permission == LocationPermission.deniedForever) {
      throw LocationProblem.blocked;
    }
    try {
      final position = await Geolocator.getCurrentPosition(
        timeLimit: const Duration(seconds: 15),
      );
      return PlaceSuggestion(
        placeId: 'current',
        description: 'Current location',
        latitude: position.latitude,
        longitude: position.longitude,
      );
    } catch (_) {
      throw LocationProblem.unavailable;
    }
  }

  Future<void> openSettingsFor(LocationProblem problem) async {
    if (problem == LocationProblem.off) {
      await Geolocator.openLocationSettings();
    } else if (problem == LocationProblem.blocked) {
      await Geolocator.openAppSettings();
    }
  }
}
