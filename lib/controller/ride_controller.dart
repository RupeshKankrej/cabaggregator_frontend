import 'package:flutter/foundation.dart';

import '../model/place_suggestion.dart';
import '../model/ride.dart';
import '../services/api_service.dart';

class RideController with ChangeNotifier {
  RideController(this._api);

  final ApiService _api;

  PlaceSuggestion? pickup;
  PlaceSuggestion? drop;

  bool loading = false;

  /// Why the last check failed. [result] keeps the earlier fares, if any.
  FareProblem? problem;
  FareResponse? result;

  RideSort sort = RideSort.fare;
  Vehicle? vehicle;

  int _request = 0;

  bool get ready => pickup != null && drop != null;

  /// Rides of the chosen vehicle, best first.
  List<Ride> get rides => sortRides(_filtered, sort);
  Ride? get cheapest => cheapestOf(_filtered);
  Ride? get fastest => fastestOf(_filtered);

  Iterable<Ride> get _filtered => (result?.rides ?? const <Ride>[]).where(
    (r) => vehicle == null || r.vehicle == vehicle,
  );

  void setPickup(PlaceSuggestion place) => _setTrip(() => pickup = place);
  void setDrop(PlaceSuggestion place) => _setTrip(() => drop = place);

  /// Fares belong to one route, so a new route clears them.
  void _setTrip(VoidCallback change) {
    change();
    _request++;
    loading = false;
    result = null;
    problem = null;
    vehicle = null;
    notifyListeners();
  }

  void sortBy(RideSort value) {
    sort = value;
    notifyListeners();
  }

  void showOnly(Vehicle? value) {
    vehicle = value;
    notifyListeners();
  }

  Future<void> fetchEstimates() async {
    final from = pickup, to = drop;
    if (from == null || to == null) return;

    final request = ++_request;
    loading = true;
    problem = null;
    notifyListeners();

    FareResponse? fresh;
    FareProblem? failure;
    try {
      fresh = await _api.fetchRides(
        pickLat: from.latitude!,
        pickLng: from.longitude!,
        dropLat: to.latitude!,
        dropLng: to.longitude!,
      );
    } on FareProblem catch (e) {
      failure = e;
    }
    if (request != _request) return; // the trip changed while waiting

    loading = false;
    problem = failure;
    result = fresh ?? result;
    if (!(result?.rides.any((r) => r.vehicle == vehicle) ?? false)) {
      vehicle = null;
    }
    notifyListeners();
  }
}
