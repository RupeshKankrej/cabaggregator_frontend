import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'config.dart';
import 'controller/ride_controller.dart';
import 'services/api_service.dart';
import 'services/location_service.dart';
import 'services/places_service.dart';
import 'services/ride_launcher.dart';
import 'theme.dart';
import 'view/home_view.dart';
import 'view/setup_view.dart';

void main() => runApp(const CabApp());

class CabApp extends StatefulWidget {
  const CabApp({
    super.key,
    this.config = AppConfig.fromEnvironment,
    this.api,
    this.places,
    this.location,
    this.launcher = const RideLauncher(),
  });

  final AppConfig config;

  /// Stand-ins for tests; the real services by default.
  final ApiService? api;
  final PlacesService? places;
  final LocationService? location;
  final RideLauncher launcher;

  @override
  State<CabApp> createState() => _CabAppState();
}

class _CabAppState extends State<CabApp> {
  late AppConfig _config = widget.config;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      key: ValueKey(_config.sample),
      providers: [
        Provider.value(value: _config),
        Provider.value(value: widget.launcher),
        Provider(create: (_) => widget.places ?? PlacesService(_config)),
        Provider(create: (_) => widget.location ?? LocationService(_config)),
        ChangeNotifierProvider(
          create: (_) => RideController(widget.api ?? ApiService(_config)),
        ),
      ],
      child: MaterialApp(
        title: 'Cab Aggregator',
        debugShowCheckedModeBanner: false,
        theme: cabTheme(Brightness.light),
        darkTheme: cabTheme(Brightness.dark),
        home: _config.missing.isEmpty
            ? const HomeView()
            : SetupView(
                missing: _config.missing,
                onUseSamples: () => setState(() => _config = AppConfig.samples),
              ),
      ),
    );
  }
}
