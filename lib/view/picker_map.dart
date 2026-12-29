import 'dart:math';

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../model/place_suggestion.dart';
import '../services/sample_data.dart';

/// A map to tap: Google's, or a drawn one in sample mode, which has no key.
class PickerMap extends StatelessWidget {
  const PickerMap({
    super.key,
    required this.selected,
    required this.near,
    required this.onPicked,
  });

  final PlaceSuggestion? selected;
  final PlaceSuggestion? near;
  final ValueChanged<PlaceSuggestion> onPicked;

  @override
  Widget build(BuildContext context) => context.read<AppConfig>().sample
      ? _SampleMap(selected: selected, onPicked: onPicked)
      : _GooglePickerMap(selected: selected, near: near, onPicked: onPicked);
}

PlaceSuggestion _pinAt(double lat, double lng) => PlaceSuggestion(
  placeId: 'pin_${lat}_$lng',
  description: 'Pin at ${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}',
  latitude: lat,
  longitude: lng,
);

class _GooglePickerMap extends StatefulWidget {
  const _GooglePickerMap({
    required this.selected,
    required this.near,
    required this.onPicked,
  });

  final PlaceSuggestion? selected;
  final PlaceSuggestion? near;
  final ValueChanged<PlaceSuggestion> onPicked;

  @override
  State<_GooglePickerMap> createState() => _GooglePickerMapState();
}

class _GooglePickerMapState extends State<_GooglePickerMap> {
  GoogleMapController? _map;

  static LatLng? _at(PlaceSuggestion? p) =>
      p == null ? null : LatLng(p.latitude!, p.longitude!);

  @override
  void didUpdateWidget(_GooglePickerMap old) {
    super.didUpdateWidget(old);
    final target = _at(widget.selected);
    if (target != null && target != _at(old.selected)) {
      // A tapped pin is already in view; keep the zoom the person chose.
      _map?.animateCamera(
        widget.selected!.placeId.startsWith('pin_')
            ? CameraUpdate.newLatLng(target)
            : CameraUpdate.newLatLngZoom(target, 15),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pin = _at(widget.selected);
    final start = pin ?? _at(widget.near);
    void pick(LatLng p) => widget.onPicked(_pinAt(p.latitude, p.longitude));
    return GoogleMap(
      initialCameraPosition: start == null
          ? const CameraPosition(target: LatLng(21, 78.5), zoom: 4.4) // India
          : CameraPosition(target: start, zoom: 13),
      onMapCreated: (map) {
        _map = map;
        // The location may have arrived before the map was ready.
        if (_at(widget.selected) case final target?) {
          map.moveCamera(CameraUpdate.newLatLngZoom(target, 15));
        }
      },
      style: Theme.of(context).brightness == Brightness.dark
          ? _darkStyle
          : null,
      // Lifts Google's zoom buttons above the location button.
      padding: const EdgeInsets.only(bottom: 80),
      myLocationButtonEnabled: false,
      mapToolbarEnabled: false,
      onTap: pick,
      markers: {
        if (pin != null)
          Marker(
            markerId: const MarkerId('selected'),
            position: pin,
            draggable: true,
            onDragEnd: pick,
          ),
      },
    );
  }
}

const _darkStyle = '''[
{"elementType":"geometry","stylers":[{"color":"#1f232b"}]},
{"elementType":"labels.text.fill","stylers":[{"color":"#bdc1cb"}]},
{"elementType":"labels.text.stroke","stylers":[{"color":"#1f232b"}]},
{"featureType":"road","elementType":"geometry","stylers":[{"color":"#3a3f49"}]},
{"featureType":"water","elementType":"geometry","stylers":[{"color":"#0e1a2b"}]},
{"featureType":"poi.park","elementType":"geometry","stylers":[{"color":"#1c3226"}]}
]''';

/// A sketch of Bengaluru, good enough to pick a sample place on.
class _SampleMap extends StatelessWidget {
  const _SampleMap({required this.selected, required this.onPicked});

  final PlaceSuggestion? selected;
  final ValueChanged<PlaceSuggestion> onPicked;

  static const _center = Offset(77.602, 12.988); // longitude, latitude

  static Offset _toScreen(double lat, double lng, Size size) {
    final scale = _scale(size);
    return size.center(Offset.zero) +
        Offset((lng - _center.dx) * scale, (_center.dy - lat) * scale);
  }

  /// Pixels per degree, fitting all sample places with room for labels.
  static double _scale(Size size) => min(size.width / .115, size.height / .165);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      label: 'Sample map of Bengaluru. Search is easier with a screen reader.',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          return GestureDetector(
            excludeFromSemantics: true,
            onTapUp: (d) => _pick(d.localPosition, size),
            child: CustomPaint(
              size: size,
              painter: _SampleMapPainter(
                selected: selected,
                land: dark ? const Color(0xFF1F232B) : const Color(0xFFECEFF3),
                road: dark ? const Color(0xFF3A3F49) : Colors.white,
                water: dark ? const Color(0xFF12304F) : const Color(0xFFB9D9F2),
                park: dark ? const Color(0xFF1C3A29) : const Color(0xFFCBE8D0),
                text: Theme.of(context).textTheme.labelMedium!.copyWith(
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
                pin: scheme.error,
              ),
            ),
          );
        },
      ),
    );
  }

  void _pick(Offset tap, Size size) {
    for (final p in samplePlaces) {
      final dot = _toScreen(p.latitude!, p.longitude!, size);
      if ((dot - tap).distance < 24) return onPicked(p);
    }
    final d = (tap - size.center(Offset.zero)) / _scale(size);
    onPicked(_pinAt(_center.dy - d.dy, _center.dx + d.dx));
  }
}

class _SampleMapPainter extends CustomPainter {
  const _SampleMapPainter({
    required this.selected,
    required this.land,
    required this.road,
    required this.water,
    required this.park,
    required this.text,
    required this.pin,
  });

  final PlaceSuggestion? selected;
  final Color land, road, water, park, pin;
  final TextStyle text;

  /// Latitude and longitude pairs; indices are samplePlaces.
  static const _roads = [
    [6, 0, 2],
    [5, 6, 4, 8],
    [0, 4],
    [0, 3, 8],
    [2, 3],
    [0, 7, 1],
    [5, 7],
    [2, 1],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.drawColor(land, BlendMode.src);
    Offset at(double lat, double lng) => _SampleMap._toScreen(lat, lng, size);
    final unit = _SampleMap._scale(size) / 1000; // one thousandth of a degree

    void blob(double lat, double lng, double w, double h, Color color) =>
        canvas.drawOval(
          Rect.fromCenter(
            center: at(lat, lng),
            width: w * unit,
            height: h * unit,
          ),
          Paint()..color = color,
        );
    blob(13.0466, 77.5855, 11, 8, water);
    blob(12.983, 77.619, 7, 10, water);
    blob(12.9763, 77.5929, 13, 10, park);
    blob(12.9507, 77.5848, 9, 11, park);

    // Side streets, then the main roads between the sample places.
    final minor = Paint()
      ..color = road
      ..strokeWidth = 1.5;
    final gap = 9 * unit;
    for (var d = -size.height; d < size.width + size.height; d += gap) {
      canvas.drawLine(
        Offset(d, 0),
        Offset(d + size.height * .2, size.height),
        minor,
      );
      canvas.drawLine(
        Offset(0, d),
        Offset(size.width, d - size.width * .2),
        minor,
      );
    }
    final major = Paint()
      ..color = road
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 7;
    for (final way in _roads) {
      final points = [
        for (final i in way)
          at(samplePlaces[i].latitude!, samplePlaces[i].longitude!),
      ];
      canvas.drawPath(Path()..addPolygon(points, false), major);
    }

    for (final p in samplePlaces) {
      final dot = at(p.latitude!, p.longitude!);
      canvas.drawCircle(dot, 4, Paint()..color = text.color!);
      final label = TextPainter(
        text: TextSpan(
          text: p.description.split(',').first,
          style: text.copyWith(shadows: [Shadow(color: land, blurRadius: 3)]),
        ),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
      )..layout(maxWidth: 96);
      label.paint(canvas, dot + Offset(-label.width / 2, 7));
      label.dispose();
    }

    if (selected case final place?) {
      final icon = TextPainter(
        text: TextSpan(
          text: String.fromCharCode(Icons.location_on.codePoint),
          style: TextStyle(
            fontSize: 44,
            fontFamily: Icons.location_on.fontFamily,
            color: pin,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      icon.paint(
        canvas,
        at(place.latitude!, place.longitude!) - Offset(icon.width / 2, 40),
      );
      icon.dispose();
    }
  }

  @override
  bool shouldRepaint(_SampleMapPainter old) =>
      old.selected != selected || old.land != land;
}
