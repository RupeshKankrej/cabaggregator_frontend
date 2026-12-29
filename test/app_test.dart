import 'dart:async';

import 'package:cab_aggregator/config.dart';
import 'package:cab_aggregator/main.dart';
import 'package:cab_aggregator/model/place_suggestion.dart';
import 'package:cab_aggregator/model/ride.dart';
import 'package:cab_aggregator/services/api_service.dart';
import 'package:cab_aggregator/services/location_service.dart';
import 'package:cab_aggregator/services/places_service.dart';
import 'package:cab_aggregator/services/ride_launcher.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers each request with the next entry: fares or a problem.
class FakeApi extends ApiService {
  FakeApi(this.answers) : super(AppConfig.samples);
  final List<Object> answers;

  @override
  Future<FareResponse> fetchRides({
    required double pickLat,
    required double pickLng,
    required double dropLat,
    required double dropLng,
  }) async {
    await Future.delayed(const Duration(milliseconds: 100));
    final next = answers.removeAt(0);
    if (next is FareProblem) throw next;
    return next as FareResponse;
  }
}

class FakeLocation extends LocationService {
  FakeLocation(this.problem) : super(AppConfig.samples);
  LocationProblem? problem;
  bool openedSettings = false;

  @override
  Future<PlaceSuggestion> current() async =>
      problem == null ? super.current() : throw problem!;

  @override
  Future<void> openSettingsFor(LocationProblem problem) async =>
      openedSettings = true;
}

class BrokenPlaces extends PlacesService {
  BrokenPlaces() : super(AppConfig.samples);
  @override
  Future<List<PlaceSuggestion>> fetchSuggestions(String input) =>
      throw Exception('REQUEST_DENIED');
}

class SlowPlaces extends PlacesService {
  SlowPlaces() : super(AppConfig.samples);
  final answer = Completer<PlaceSuggestion>();
  @override
  Future<PlaceSuggestion> locate(PlaceSuggestion place) => answer.future;
}

class FakeLauncher extends RideLauncher {
  FakeLauncher(this.works);
  final bool works;
  Ride? opened;

  @override
  Future<bool> open(
    Ride ride, {
    required PlaceSuggestion pickup,
    required PlaceSuggestion drop,
  }) async {
    opened = ride;
    return works;
  }
}

FareResponse fares(List<Ride> rides) => FareResponse(
  rides: rides,
  distanceKm: 14.6,
  tripMin: 30,
  receivedAt: DateTime.now(),
);

const cheap = Ride(
  provider: 'Rapido',
  rideType: 'Bike',
  price: 83,
  pickupMin: 4,
);
const quick = Ride(
  provider: 'Uber',
  rideType: 'Mini',
  price: 239,
  pickupMin: 2,
);

Future<void> start(
  WidgetTester tester,
  CabApp app, {
  Size? size,
  double text = 1,
}) async {
  tester.view.physicalSize = size ?? const Size(400, 860);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  tester.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  await tester.pumpWidget(app);
  await tester.pumpAndSettle();
}

Future<void> chooseTrip(WidgetTester tester) async {
  await tester.tap(find.text('Choose pickup'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Set pickup'));
  await tester.tap(find.text('Set pickup')); // the current location
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Choose drop-off'));
  await tester.tap(find.text('Choose drop-off'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField), 'manyata');
  await tester.pumpAndSettle(const Duration(milliseconds: 400));
  await tester.tap(
    find.widgetWithText(ListTile, 'Manyata Tech Park, Bengaluru'),
  );
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Set drop-off'));
  await tester.tap(find.text('Set drop-off'));
  await tester.pumpAndSettle();
}

Future<void> compare(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Compare fares'));
  await tester.tap(find.text('Compare fares'));
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('without settings it explains, and sample fares still work', (
    tester,
  ) async {
    await start(tester, const CabApp(config: AppConfig()));
    expect(find.text('BACKEND_URL'), findsOneWidget);
    expect(find.text('GOOGLE_MAPS_API_KEY'), findsOneWidget);

    await tester.tap(find.text('Try it with sample fares'));
    await tester.pumpAndSettle();
    expect(find.text('Sample fares, not real prices'), findsOneWidget);
    await chooseTrip(tester);
    await compare(tester);
    expect(find.text('Sample fares, not real prices'), findsOneWidget);
    expect(find.text('Cheapest'), findsNWidgets(2)); // the tile and the row
    expect(tester.takeException(), isNull);
  });

  testWidgets('sorts, filters and opens the provider', (tester) async {
    final launcher = FakeLauncher(false);
    await start(
      tester,
      CabApp(
        config: AppConfig.samples,
        api: FakeApi([
          fares([quick, cheap]),
        ]),
        launcher: launcher,
      ),
    );
    await chooseTrip(tester);
    await compare(tester);

    double y(String fare) => tester.getTopLeft(find.text(fare).last).dy;
    expect(y('₹83'), lessThan(y('₹239')));
    await tester.tap(find.text('Fastest pickup'));
    await tester.pumpAndSettle();
    expect(y('₹239'), lessThan(y('₹83')));

    await tester.tap(find.text('Car'));
    await tester.pumpAndSettle();
    expect(find.text('₹83'), findsNothing);
    expect(find.textContaining('No fare from Ola this time.'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.open_in_new));
    await tester.pump();
    expect(launcher.opened, quick);
    expect(find.textContaining('Couldn’t open Uber'), findsOneWidget);
  });

  testWidgets('the earlier place cannot be set while a new one loads', (
    tester,
  ) async {
    final places = SlowPlaces();
    await start(tester, CabApp(config: AppConfig.samples, places: places));
    await tester.tap(find.text('Choose pickup'));
    await tester.pumpAndSettle(); // the current location is selected
    await tester.enterText(find.byType(TextField), 'manyata');
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    await tester.tap(find.byType(ListTile));
    await tester.pump();

    final button = find.widgetWithText(FilledButton, 'Set pickup');
    expect(tester.widget<FilledButton>(button).enabled, isFalse);
    places.answer.completeError(Exception('timeout'));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(button).enabled, isFalse);
    expect(find.text('Search isn’t working right now'), findsOneWidget);
  });

  testWidgets('location help and huge text fit a small phone', (tester) async {
    await start(
      tester,
      CabApp(
        config: AppConfig.samples,
        location: FakeLocation(LocationProblem.blocked),
      ),
      size: const Size(340, 640),
      text: 2.5,
    );
    await tester.ensureVisible(find.text('Choose pickup'));
    await tester.tap(find.text('Choose pickup'));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'first failure can be retried; a failed refresh keeps the fares',
    (tester) async {
      await start(
        tester,
        CabApp(
          config: AppConfig.samples,
          api: FakeApi([
            FareProblem.offline,
            fares([cheap, quick]),
            FareProblem.server,
            fares([]),
          ]),
        ),
      );
      await chooseTrip(tester);
      await compare(tester);
      expect(find.text('No internet connection'), findsOneWidget);

      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle(const Duration(milliseconds: 200));
      expect(find.text('Checked just now'), findsOneWidget);

      // Nothing refreshes behind the rider's back.
      await tester.pump(const Duration(seconds: 20));
      expect(find.text('Checked just now'), findsOneWidget);

      await tester.tap(find.text('Refresh'));
      await tester.pump();
      expect(find.text('Checking again…'), findsOneWidget);
      await tester.pumpAndSettle(const Duration(milliseconds: 200));
      expect(find.text('Showing fares from a moment ago.'), findsOneWidget);
      expect(find.text('₹83'), findsWidgets);

      await tester.tap(find.text('Refresh'));
      await tester.pumpAndSettle(const Duration(milliseconds: 200));
      expect(find.text('No rides for this trip right now'), findsOneWidget);
    },
  );

  testWidgets('a pickup can be set without location or search', (tester) async {
    final location = FakeLocation(LocationProblem.blocked);
    await start(
      tester,
      CabApp(
        config: AppConfig.samples,
        location: location,
        places: BrokenPlaces(),
      ),
    );
    await tester.tap(find.text('Choose pickup'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Location is blocked'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'cubbon');
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(find.text('Search isn’t working right now'), findsOneWidget);

    await tester.tapAt(const Offset(60, 500));
    await tester.pumpAndSettle();
    expect(find.textContaining('Pin at'), findsOneWidget);

    // Coming back from settings tries the location again, keeping the pin.
    await tester.tap(find.text('Settings'));
    expect(location.openedSettings, isTrue);
    location.problem = null;
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pumpAndSettle();
    expect(find.textContaining('Location is blocked'), findsNothing);
    await tester.tap(find.text('Set pickup'));
    await tester.pumpAndSettle();
    expect(find.text('Choose drop-off'), findsOneWidget);
  });

  for (final (name, size, text) in [
    ('small phone, huge text', const Size(340, 640), 2.5),
    ('tablet', const Size(1280, 800), 1.0),
    ('tablet, huge text', const Size(840, 1100), 2.0),
  ]) {
    testWidgets('fits and stays accessible: $name', (tester) async {
      final handle = tester.ensureSemantics();
      await start(
        tester,
        const CabApp(config: AppConfig.samples),
        size: size,
        text: text,
      );
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await tester.ensureVisible(find.text('Choose pickup'));
      await chooseTrip(tester);
      await compare(tester);
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await tester.scrollUntilVisible(
        find.text('Fastest pickup'),
        100,
        scrollable: find.descendant(
          of: find.byType(RefreshIndicator),
          matching: find.byType(Scrollable),
        ),
      );
      expect(
        find.bySemanticsLabel(RegExp(r'^Cheapest: ₹\d+, Rapido Bike$')),
        findsOneWidget,
      );
      handle.dispose();
    });
  }

  test('provider links carry the trip and fall back to the right store', () {
    const place = PlaceSuggestion(
      placeId: 'a',
      description: 'A',
      latitude: 12.5,
      longitude: 77.5,
    );
    List<Uri> links() => linksFor(cheap, pickup: place, drop: place);
    expect(links().first.scheme, 'rapido');
    expect(links().first.queryParameters['pickup_lat'], '12.5');
    expect(links().last.host, 'play.google.com');
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(links().last.host, 'apps.apple.com');
    debugDefaultTargetPlatformOverride = null;
  });
}
