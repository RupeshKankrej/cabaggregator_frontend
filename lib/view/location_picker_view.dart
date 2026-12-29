import 'dart:async';
import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../model/place_suggestion.dart';
import '../services/location_service.dart';
import '../services/places_service.dart';
import '../theme.dart';
import 'picker_map.dart';

/// Pick a place by searching, tapping the map or using the current location.
/// Any one of them is enough: the map works without location access.
class LocationPickerView extends StatefulWidget {
  const LocationPickerView({
    super.key,
    required this.isPickup,
    this.initial,
    this.near,
  });

  final bool isPickup;
  final PlaceSuggestion? initial;

  /// The other end of the trip, so the map opens in the right city.
  final PlaceSuggestion? near;

  @override
  State<LocationPickerView> createState() => _LocationPickerViewState();
}

class _LocationPickerViewState extends State<LocationPickerView> {
  final _searchText = TextEditingController();
  final _searchFocus = FocusNode();
  late final AppLifecycleListener _lifecycle;
  Timer? _debounce;

  late PlaceSuggestion? _selected = widget.initial;

  /// Null when not searching; empty when nothing matched.
  List<PlaceSuggestion>? _suggestions;
  bool _searchFailed = false;
  bool _searching = false;

  /// A search result whose position is still being looked up.
  PlaceSuggestion? _pending;
  int _searchId = 0;

  bool _locating = false;
  bool _wentToSettings = false;
  LocationProblem? _locationProblem;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (_wentToSettings) _useCurrentLocation();
      },
    );
    // Only a pickup is likely to be where you are now.
    if (widget.isPickup && _selected == null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _useCurrentLocation(),
      );
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _debounce?.cancel();
    _searchText.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<void> _useCurrentLocation() async {
    if (_locating) return;
    _wentToSettings = false;
    final before = _selected;
    setState(() {
      _locating = true;
      _locationProblem = null;
    });
    PlaceSuggestion? here;
    LocationProblem? problem;
    try {
      here = await context.read<LocationService>().current();
    } on LocationProblem catch (e) {
      problem = e;
    } catch (e) {
      log('Location failed', error: e);
      problem = LocationProblem.unavailable;
    }
    if (!mounted) return;
    setState(() {
      _locating = false;
      _locationProblem = problem;
      // Don't replace a place chosen while waiting for the GPS.
      if (here != null && _pending == null && _selected == before) {
        _selected = here;
      }
    });
  }

  Future<void> _fixLocation() async {
    final problem = _locationProblem!;
    if (problem == LocationProblem.off || problem == LocationProblem.blocked) {
      _wentToSettings = true;
      await context.read<LocationService>().openSettingsFor(problem);
    } else {
      await _useCurrentLocation();
    }
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _searchId++;
    _pending = null;
    final input = value.trim();
    if (input.length < 3) {
      setState(() {
        _suggestions = null;
        _searchFailed = false;
        _searching = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), () => _search(input));
  }

  Future<void> _search(String input) async {
    final id = ++_searchId;
    setState(() => _searching = true);
    List<PlaceSuggestion>? found;
    try {
      found = await context.read<PlacesService>().fetchSuggestions(input);
    } catch (e) {
      log('Place search failed', error: e);
    }
    if (!mounted || id != _searchId) return; // a newer search is running
    setState(() {
      _searching = false;
      _suggestions = found;
      _searchFailed = found == null;
    });
  }

  Future<void> _choose(PlaceSuggestion suggestion) async {
    final id = ++_searchId;
    _searchFocus.unfocus();
    _searchText.text = suggestion.description;
    // Clears the earlier place, so it can't be set under the new one's name.
    setState(() {
      _suggestions = null;
      _searchFailed = false;
      _searching = false;
      _selected = null;
      _pending = suggestion;
    });
    PlaceSuggestion? place;
    try {
      place = await context.read<PlacesService>().locate(suggestion);
    } catch (e) {
      log('Place details failed', error: e);
    }
    if (!mounted || id != _searchId) return;
    setState(() {
      _pending = null;
      _selected = place;
      _searchFailed = place == null;
    });
  }

  void _onMapPicked(PlaceSuggestion place) {
    _debounce?.cancel();
    _searchId++;
    _searchFocus.unfocus();
    _searchText.clear();
    setState(() {
      _selected = place;
      _pending = null;
      _searching = false;
      _suggestions = null;
      _searchFailed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(widget.isPickup ? 'Pickup' : 'Drop-off')),
      body: SafeArea(
        bottom: false, // the bottom panel fills that space itself
        child: Column(
          children: [
            Material(
              color: scheme.surfaceContainerLowest,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: TextField(
                  controller: _searchText,
                  focusNode: _searchFocus,
                  textInputAction: TextInputAction.search,
                  onChanged: _onSearchChanged,
                  decoration: InputDecoration(
                    hintText: 'Search for a place',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: ListenableBuilder(
                      listenable: _searchText,
                      builder: (_, _) => _searchText.text.isEmpty
                          ? const SizedBox.shrink()
                          : IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close),
                              onPressed: () {
                                _searchText.clear();
                                _onSearchChanged('');
                              },
                            ),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 3,
              child: _searching || _pending != null
                  ? const LinearProgressIndicator(semanticsLabel: 'Searching')
                  : null,
            ),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: PickerMap(
                      selected: _selected,
                      near: widget.near,
                      onPicked: _onMapPicked,
                    ),
                  ),
                  Positioned(
                    right: 16,
                    bottom: 16,
                    child: FloatingActionButton(
                      tooltip: 'Use my current location',
                      backgroundColor: scheme.surfaceContainerLowest,
                      foregroundColor: scheme.primary,
                      onPressed: _locating ? null : _useCurrentLocation,
                      child: _locating
                          ? const SizedBox.square(
                              dimension: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                semanticsLabel: 'Finding your location',
                              ),
                            )
                          : const Icon(Icons.my_location),
                    ),
                  ),
                  if (_suggestions != null || _searchFailed)
                    Align(
                      alignment: Alignment.topCenter,
                      child: _results(context),
                    ),
                ],
              ),
            ),
            // Results get the room, which large text needs.
            if (_suggestions == null) _bottomPanel(context),
          ],
        ),
      ),
    );
  }

  Widget _results(BuildContext context) {
    final suggestions = _suggestions ?? const [];
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerLowest,
      elevation: 3,
      child: suggestions.isEmpty
          ? Semantics(
              liveRegion: true,
              child: ListTile(
                leading: Icon(
                  _searchFailed ? Icons.cloud_off : Icons.search_off,
                ),
                title: Text(
                  _searchFailed
                      ? 'Search isn’t working right now'
                      : 'No places match that',
                ),
                subtitle: Text(
                  _searchFailed
                      ? 'Check your internet, or tap the place on the map.'
                      : 'Try another spelling, or tap the place on the map.',
                ),
              ),
            )
          : ListView(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              children: [
                for (final s in suggestions)
                  ListTile(
                    leading: const Icon(Icons.location_on_outlined),
                    title: Text(s.description),
                    onTap: () => _choose(s),
                  ),
              ],
            ),
    );
  }

  Widget _fixButton(LocationProblem problem) =>
      TextButton(onPressed: _fixLocation, child: Text(problem.action));

  Widget _bottomPanel(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final selected = _selected;
    return Material(
      color: scheme.surfaceContainerLowest,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .45,
        ),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 672),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                16,
                12,
                16,
                16 + MediaQuery.paddingOf(context).bottom,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_locationProblem case final problem?)
                    Row(
                      children: [
                        Icon(
                          Icons.location_disabled,
                          size: 20,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Semantics(
                            liveRegion: true,
                            child: Text(problem.message),
                          ),
                        ),
                        if (!textIsLarge(context)) _fixButton(problem),
                      ],
                    ),
                  if (_locationProblem case final problem?
                      when textIsLarge(context))
                    Align(
                      alignment: Alignment.centerLeft,
                      child: _fixButton(problem),
                    ),
                  Text(
                    selected?.description ??
                        _pending?.description ??
                        (_locating
                            ? 'Finding your location…'
                            : 'Search, or tap the map to drop a pin'),
                    style: selected == null
                        ? text.bodyLarge?.copyWith(
                            color: scheme.onSurfaceVariant,
                          )
                        : text.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: selected == null
                        ? null
                        : () => Navigator.pop(context, selected),
                    child: Text(
                      widget.isPickup ? 'Set pickup' : 'Set drop-off',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
