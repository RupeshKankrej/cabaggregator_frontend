/// Settings passed in with `--dart-define-from-file=.env` (see `.env.example`).
class AppConfig {
  const AppConfig({
    this.sample = false,
    this.backendUrl = '',
    this.mapsKey = '',
    this.placesKey = '',
  });

  /// Sample places and fares: needs no keys, server or GPS.
  static const samples = AppConfig(sample: true);

  static const fromEnvironment = AppConfig(
    sample: String.fromEnvironment('USE_MOCK') == 'true',
    backendUrl: String.fromEnvironment('BACKEND_URL'),
    mapsKey: String.fromEnvironment('GOOGLE_MAPS_API_KEY'),
    placesKey: String.fromEnvironment('GOOGLE_PLACES_API_KEY'),
  );

  final bool sample;
  final String backendUrl;
  final String mapsKey;
  final String placesKey;

  /// The key for place search; the Maps key works for both when it is allowed to.
  String get searchKey => _isSet(placesKey) ? placesKey : mapsKey;

  /// Settings still needed before real fares can be shown.
  List<String> get missing => sample
      ? const []
      : [
          if (!_isWebUrl(backendUrl)) 'BACKEND_URL',
          if (!_isSet(mapsKey)) 'GOOGLE_MAPS_API_KEY',
        ];

  static bool _isSet(String value) =>
      value.isNotEmpty && !value.startsWith('YOUR_');

  static bool _isWebUrl(String value) {
    final uri = Uri.tryParse(value);
    return uri != null &&
        const ['http', 'https'].contains(uri.scheme) &&
        uri.host.isNotEmpty;
  }
}
