import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../controller/ride_controller.dart';
import '../model/ride.dart';
import '../services/api_service.dart';
import '../services/ride_launcher.dart';
import '../theme.dart';

/// The fares on their own page, for phones.
class FareListView extends StatelessWidget {
  const FareListView({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Fares')),
    body: const SafeArea(
      bottom: false, // the list scrolls behind the navigation bar
      child: FarePanel(showRoute: true),
    ),
  );
}

String rupees(double fare) => '₹${fare.round()}';

/// "just now", "4 min ago", "2 hr ago".
String ago(DateTime then, DateTime now) {
  final minutes = now.difference(then).inMinutes;
  if (minutes < 1) return 'just now';
  if (minutes < 60) return '$minutes min ago';
  return '${minutes ~/ 60} hr ago';
}

/// Fares older than this are likely to have moved.
const _staleAfter = Duration(minutes: 5);

class FarePanel extends StatefulWidget {
  const FarePanel({super.key, required this.showRoute});

  /// Off where the trip is already on screen next to the fares.
  final bool showRoute;

  @override
  State<FarePanel> createState() => _FarePanelState();
}

class _FarePanelState extends State<FarePanel> {
  // Keeps "4 min ago" true while the screen stays open.
  late final Timer _clock = Timer.periodic(
    const Duration(seconds: 30),
    (_) => setState(() {}),
  );

  @override
  void initState() {
    super.initState();
    _clock;
  }

  @override
  void dispose() {
    _clock.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<RideController>();
    final result = ctrl.result;

    final List<Widget> content;
    if (result == null) {
      if (ctrl.loading) {
        content = const [_LoadingRows()];
      } else if (ctrl.problem case final problem?) {
        content = [
          _Message(
            icon: problem == FareProblem.offline
                ? Icons.wifi_off
                : problem == FareProblem.noRoute
                ? Icons.wrong_location_outlined
                : Icons.cloud_off,
            title: problem.title,
            body: problem.advice,
            action: 'Try again',
            onAction: ctrl.fetchEstimates,
          ),
        ];
      } else {
        content = const [
          _Message(
            icon: Icons.compare_arrows,
            title: 'Fares show up here',
            body: 'Choose a pickup and a drop-off, then compare.',
          ),
        ];
      }
    } else if (result.rides.isEmpty) {
      content = [
        _Message(
          icon: Icons.no_transfer,
          title: 'No rides for this trip right now',
          body:
              'Ola, Uber and Rapido didn’t return a fare. Try again in a few minutes.',
          action: 'Try again',
          onAction: ctrl.loading ? null : ctrl.fetchEstimates,
        ),
      ];
    } else {
      content = _results(context, ctrl, result);
    }

    return Column(
      children: [
        // Fixed height, so the list doesn't jump when a refresh starts.
        SizedBox(
          height: 3,
          child: ctrl.loading
              ? const LinearProgressIndicator(semanticsLabel: 'Checking fares')
              : null,
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: ctrl.fetchEstimates,
            notificationPredicate: (_) => ctrl.ready,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    16,
                    13,
                    16,
                    24 + MediaQuery.paddingOf(context).bottom,
                  ),
                  children: [
                    if (widget.showRoute && ctrl.ready) ...[
                      _RouteCard(ctrl),
                      const SizedBox(height: 12),
                    ],
                    ...content,
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _results(
    BuildContext context,
    RideController ctrl,
    FareResponse result,
  ) {
    final sample = context.read<AppConfig>().sample;
    final kinds = {for (final r in result.rides) r.vehicle};
    final silent = result.silentProviders;
    return [
      // On a tablet the trip form beside this already labels samples.
      if (!sample || widget.showRoute) ...[
        sample ? const SampleNotice() : const FareNotice.estimates(),
        const SizedBox(height: 12),
      ],
      _Answers(ctrl),
      _CheckedLine(ctrl, result, showRoute: !widget.showRoute),
      if (kinds.length > 1) ...[
        Wrap(
          spacing: 8,
          children: [
            for (final kind in [null, ...Vehicle.values])
              if (kind == null || kinds.contains(kind))
                ChoiceChip(
                  label: Text(kind?.label ?? 'All'),
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: ctrl.vehicle == kind
                        ? Theme.of(context).colorScheme.onPrimary
                        : Theme.of(context).colorScheme.onSurface,
                  ),
                  selected: ctrl.vehicle == kind,
                  onSelected: (_) => ctrl.showOnly(kind),
                ),
          ],
        ),
        const SizedBox(height: 8),
      ],
      Card(
        child: Column(
          children: [
            for (final (i, ride) in ctrl.rides.indexed) ...[
              if (i > 0) const Divider(indent: 72),
              _RideRow(ride, ctrl),
            ],
          ],
        ),
      ),
      const SizedBox(height: 16),
      _Quiet(
        '${silent.isEmpty ? '' : 'No fare from ${silent.join(' or ')} this time. '}'
        'The provider’s app shows the final fare.',
      ),
    ];
  }
}

class _Quiet extends StatelessWidget {
  const _Quiet(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
  );
}

class SampleNotice extends StatelessWidget {
  const SampleNotice({super.key});

  @override
  Widget build(BuildContext context) =>
      const FareNotice(Icons.science_outlined, 'Sample fares, not real prices');
}

/// Says what kind of prices these are, right by the prices.
class FareNotice extends StatelessWidget {
  const FareNotice(this.icon, this.text, {super.key});
  const FareNotice.estimates({super.key})
    : icon = Icons.info_outline,
      text = 'Estimates, not final fares';

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Icon(icon, size: 20, color: scheme.onSurface),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RouteCard extends StatelessWidget {
  const _RouteCard(this.ctrl);
  final RideController ctrl;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget line(IconData icon, String label, String place) => Semantics(
      label: '$label: $place',
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Icon(icon, size: 18, color: scheme.onSurface),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              place,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
    final result = ctrl.result;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            line(Icons.trip_origin, 'From', ctrl.pickup!.description),
            const SizedBox(height: 8),
            line(Icons.location_on, 'To', ctrl.drop!.description),
            if (result != null)
              Padding(
                padding: const EdgeInsets.only(left: 30, top: 8),
                child: _Quiet(_routeFacts(result)),
              ),
          ],
        ),
      ),
    );
  }
}

String _routeFacts(FareResponse r) =>
    '${r.distanceKm.toStringAsFixed(1)} km, about ${r.tripMin} min by road';

/// The two answers people came for. Each one also sorts the list its way.
class _Answers extends StatelessWidget {
  const _Answers(this.ctrl);
  final RideController ctrl;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cheapest = ctrl.cheapest, fastest = ctrl.fastest;
    final tiles = [
      if (cheapest != null)
        _AnswerTile(
          label: 'Cheapest',
          value: rupees(cheapest.price),
          ride: cheapest.name,
          color: scheme.tertiary,
          selected: ctrl.sort == RideSort.fare,
          onTap: () => ctrl.sortBy(RideSort.fare),
          hint: 'Sort by lowest fare',
        ),
      if (fastest != null)
        _AnswerTile(
          label: 'Fastest pickup',
          value: '${fastest.pickupMin} min',
          ride: fastest.name,
          color: scheme.primary,
          selected: ctrl.sort == RideSort.pickup,
          onTap: () => ctrl.sortBy(RideSort.pickup),
          hint: 'Sort by fastest pickup',
        ),
    ];
    if (textIsLarge(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: tiles,
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [for (final t in tiles) Expanded(child: t)],
      ),
    );
  }
}

class _AnswerTile extends StatelessWidget {
  const _AnswerTile({
    required this.label,
    required this.value,
    required this.ride,
    required this.color,
    required this.selected,
    required this.onTap,
    required this.hint,
  });

  final String label, value, ride, hint;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: '$label: $value, $ride',
      hint: hint,
      excludeSemantics: true,
      onTap: onTap,
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected ? scheme.onSurface : scheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 34,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -.5,
                    fontFeatures: figures,
                  ),
                ),
                Text(
                  ride,
                  style: TextStyle(
                    fontSize: 14,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      selected ? Icons.check : Icons.sort,
                      size: 16,
                      color: selected ? scheme.onSurface : scheme.primary,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        selected ? 'Sorted by this' : 'Sort by this',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: selected ? scheme.onSurface : scheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// When the fares were checked, and what happened to the last refresh.
class _CheckedLine extends StatelessWidget {
  const _CheckedLine(this.ctrl, this.result, {required this.showRoute});
  final RideController ctrl;
  final FareResponse result;
  final bool showRoute;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final when = ago(result.receivedAt, now);
    final failed = !ctrl.loading && ctrl.problem != null;
    // Announced when a check starts, ends or fails, but not as the minutes pass.
    final (news, isLive) = ctrl.loading
        ? ('Checking again…', true)
        : failed
        ? ('${ctrl.problem!.title}.', true)
        : ('Checked $when', when == 'just now');
    final detail = failed
        ? 'Showing fares from ${when == 'just now' ? 'a moment ago' : when}.'
        : !ctrl.loading && now.difference(result.receivedAt) > _staleAfter
        ? 'Fares may have changed.'
        : null;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showRoute) _Quiet(_routeFacts(result)),
                Semantics(
                  liveRegion: isLive,
                  child: Text(
                    news,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: failed ? scheme.error : scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                if (detail != null) _Quiet(detail),
              ],
            ),
          ),
          TextButton.icon(
            onPressed: ctrl.loading ? null : ctrl.fetchEstimates,
            icon: const Icon(Icons.refresh, size: 20),
            label: const Text('Refresh'),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          ),
        ],
      ),
    );
  }
}

class _RideRow extends StatelessWidget {
  const _RideRow(this.ride, this.ctrl);
  final Ride ride;
  final RideController ctrl;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cheapest = ride == ctrl.cheapest, fastest = ride == ctrl.fastest;
    final pickup = ride.pickupMin == null
        ? 'Pickup time not given'
        : '${ride.pickupMin} min away';
    final stacked = textIsLarge(context);

    final fare = Text(
      rupees(ride.price),
      style: const TextStyle(
        fontSize: 21,
        fontWeight: FontWeight.w700,
        fontFeatures: figures,
      ),
    );

    return Semantics(
      button: true,
      label: [
        ride.name,
        '${ride.price.round()} rupees',
        pickup,
        if (cheapest) 'Cheapest',
        if (fastest) 'Fastest pickup',
      ].join(', '),
      hint: 'Open in ${ride.provider}',
      excludeSemantics: true,
      onTap: () => _open(context),
      child: InkWell(
        onTap: () => _open(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(switch (ride.vehicle) {
                  Vehicle.bike => Icons.two_wheeler,
                  Vehicle.auto => Icons.electric_rickshaw,
                  Vehicle.car =>
                    ride.rideType == 'XL'
                        ? Icons.airport_shuttle
                        : Icons.directions_car,
                }, color: scheme.onSurface),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          ride.name,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (cheapest)
                          _Badge(
                            'Cheapest',
                            scheme.tertiaryContainer,
                            scheme.onTertiaryContainer,
                          ),
                        if (fastest)
                          _Badge(
                            'Fastest',
                            scheme.primaryContainer,
                            scheme.onPrimaryContainer,
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    _Quiet(pickup),
                    if (stacked) fare,
                  ],
                ),
              ),
              if (!stacked) ...[const SizedBox(width: 8), fare],
              const SizedBox(width: 10),
              Icon(Icons.open_in_new, size: 18, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final opened = await context.read<RideLauncher>().open(
      ride,
      pickup: ctrl.pickup!,
      drop: ctrl.drop!,
    );
    if (!opened) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Couldn’t open ${ride.provider}. Check that the app is installed.',
          ),
        ),
      );
    }
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text, this.background, this.foreground);
  final String text;
  final Color background, foreground;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: foreground,
        ),
      ),
    ),
  );
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.body,
    this.action,
    this.onAction,
  });

  final IconData icon;
  final String title, body;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 56, 16, 24),
      child: Column(
        children: [
          Icon(icon, size: 44, color: scheme.onSurfaceVariant),
          const SizedBox(height: 16),
          Semantics(
            liveRegion: true,
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            textAlign: TextAlign.center,
            style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
          ),
          if (action != null) ...[
            const SizedBox(height: 24),
            FilledButton(onPressed: onAction, child: Text(action!)),
          ],
        ],
      ),
    );
  }
}

/// The shape of the list while the first check runs.
class _LoadingRows extends StatelessWidget {
  const _LoadingRows();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest;
    Widget block(double width, double height) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Semantics(
            liveRegion: true,
            child: const _Quiet('Checking Ola, Uber and Rapido…'),
          ),
        ),
        Card(
          child: Column(
            children: [
              for (var i = 0; i < 6; i++)
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      block(44, 44),
                      const SizedBox(width: 14),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 8,
                        children: [block(120, 16), block(80, 12)],
                      ),
                      const Spacer(),
                      block(56, 20),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
