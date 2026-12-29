import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../model/place_suggestion.dart';
import '../model/ride.dart';

class RideLauncher {
  const RideLauncher();

  /// Opens the provider's app with the trip filled in, or its store page when
  /// the app isn't installed. False when neither would open.
  Future<bool> open(
    Ride ride, {
    required PlaceSuggestion pickup,
    required PlaceSuggestion drop,
  }) async {
    for (final link in linksFor(ride, pickup: pickup, drop: drop)) {
      try {
        if (await launchUrl(link, mode: LaunchMode.externalApplication)) {
          return true;
        }
      } catch (_) {
        // Not installed. Try the next link.
      }
    }
    return false;
  }
}

/// App link first, then the store page.
List<Uri> linksFor(
  Ride ride, {
  required PlaceSuggestion pickup,
  required PlaceSuggestion drop,
}) {
  final (lat, lng) = (pickup.latitude, pickup.longitude);
  final (dLat, dLng) = (drop.latitude, drop.longitude);
  Uri store(String androidId, String iosId) => Uri.parse(
    defaultTargetPlatform == TargetPlatform.iOS
        ? 'https://apps.apple.com/in/app/id$iosId'
        : 'https://play.google.com/store/apps/details?id=$androidId',
  );

  return switch (ride.provider) {
    'Uber' => [
      Uri.parse(
        'uber://?action=setPickup&pickup[latitude]=$lat&pickup[longitude]=$lng&dropoff[latitude]=$dLat&dropoff[longitude]=$dLng',
      ),
      store('com.ubercab', '368677368'),
    ],
    'Ola' => [
      Uri.parse(
        'olacabs://app/launch?lat=$lat&lng=$lng&dlat=$dLat&dlng=$dLng&category=${ride.rideType.toLowerCase()}&utm_source=widget_android&drop_mode=1',
      ),
      store('com.olacabs.customer', '539179365'),
    ],
    'Rapido' => [
      Uri.parse(
        'rapido://open?pickup_lat=$lat&pickup_lng=$lng&drop_lat=$dLat&drop_lng=$dLng',
      ),
      store('com.rapido.passenger', '1198464606'),
    ],
    _ => [
      Uri.parse(
        'https://www.google.com/maps/dir/?api=1&origin=$lat,$lng&destination=$dLat,$dLng',
      ),
    ],
  };
}
