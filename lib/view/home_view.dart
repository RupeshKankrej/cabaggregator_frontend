import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../controller/ride_controller.dart';
import '../model/place_suggestion.dart';
import '../theme.dart';
import 'fare_list_view.dart';
import 'location_picker_view.dart';

/// Wide enough for the trip and its fares side by side.
const _twoPaneWidth = 840.0;

class HomeView extends StatelessWidget {
  const HomeView({super.key});

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= _twoPaneWidth;
    return Scaffold(
      appBar: AppBar(title: const Text('Cab Aggregator')),
      body: SafeArea(
        bottom: false, // both sides scroll behind the navigation bar
        child: wide
            ? const Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(width: 380, child: _TripForm(wide: true)),
                  VerticalDivider(),
                  Expanded(child: FarePanel(showRoute: false)),
                ],
              )
            : const _TripForm(wide: false),
      ),
    );
  }
}

class _TripForm extends StatelessWidget {
  const _TripForm({required this.wide});
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<RideController>();
    final text = Theme.of(context).textTheme;

    // One button that always does the next thing the trip needs.
    final (label, next) = switch (ctrl) {
      RideController(pickup: null) => (
        'Choose pickup',
        () => _pick(context, isPickup: true),
      ),
      RideController(drop: null) => (
        'Choose drop-off',
        () => _pick(context, isPickup: false),
      ),
      _ => ('Compare fares', () => _compare(context)),
    };

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            16,
            20,
            16,
            24 + MediaQuery.paddingOf(context).bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (context.read<AppConfig>().sample) ...[
                const SampleNotice(),
                const SizedBox(height: 20),
              ],
              Semantics(
                header: true,
                child: Text(
                  'Where to?',
                  style: text.headlineLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'One trip, compared across Ola, Uber and Rapido.',
                style: text.bodyLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              Card(
                child: Column(
                  children: [
                    _PlaceRow(
                      isPickup: true,
                      place: ctrl.pickup,
                      onTap: () => _pick(context, isPickup: true),
                    ),
                    const Divider(indent: 56),
                    _PlaceRow(
                      isPickup: false,
                      place: ctrl.drop,
                      onTap: () => _pick(context, isPickup: false),
                    ),
                  ],
                ),
              ),
              // Beside the fares, Refresh takes over from these.
              if (!wide || ctrl.result == null) ...[
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: ctrl.loading ? null : next,
                  child: Text(ctrl.loading ? 'Checking fares…' : label),
                ),
                if (!textIsLarge(context))
                  ExcludeSemantics(
                    child: Lottie.asset(
                      'assets/animations/ride_map.json',
                      height: 260,
                      animate: !MediaQuery.disableAnimationsOf(context),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pick(BuildContext context, {required bool isPickup}) async {
    final ctrl = context.read<RideController>();
    final place = await Navigator.push<PlaceSuggestion>(
      context,
      MaterialPageRoute(
        builder: (_) => LocationPickerView(
          isPickup: isPickup,
          initial: isPickup ? ctrl.pickup : ctrl.drop,
          near: isPickup ? ctrl.drop : ctrl.pickup,
        ),
      ),
    );
    if (place != null) isPickup ? ctrl.setPickup(place) : ctrl.setDrop(place);
  }

  void _compare(BuildContext context) {
    context.read<RideController>().fetchEstimates();
    if (!wide) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const FareListView()),
      );
    }
  }
}

class _PlaceRow extends StatelessWidget {
  const _PlaceRow({
    required this.isPickup,
    required this.place,
    required this.onTap,
  });

  final bool isPickup;
  final PlaceSuggestion? place;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final label = isPickup ? 'Pickup' : 'Drop-off';
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: ListTile(
          onTap: onTap,
          minTileHeight: 72,
          leading: Icon(
            isPickup ? Icons.trip_origin : Icons.location_on,
            color: scheme.onSurface,
          ),
          title: Text(
            label,
            style: TextStyle(fontSize: 14, color: scheme.onSurfaceVariant),
          ),
          subtitle: Text(
            place?.description ??
                (isPickup ? 'Where are you starting?' : 'Where are you going?'),
            style: TextStyle(
              fontSize: 17,
              fontWeight: place == null ? FontWeight.w400 : FontWeight.w600,
              color: place == null ? scheme.onSurfaceVariant : scheme.onSurface,
            ),
          ),
          trailing: const Icon(Icons.chevron_right),
        ),
      ),
    );
  }
}
