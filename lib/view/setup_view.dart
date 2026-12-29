import 'package:flutter/material.dart';

/// Shown instead of the app when it was started without its settings.
class SetupView extends StatelessWidget {
  const SetupView({
    super.key,
    required this.missing,
    required this.onUseSamples,
  });

  final List<String> missing;
  final VoidCallback onUseSamples;

  static const _meaning = {
    'BACKEND_URL':
        'Where the fare server runs, starting with http:// or https://.',
    'GOOGLE_MAPS_API_KEY': 'Draws the map for picking places.',
  };

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  'Cab Aggregator isn’t set up yet',
                  style: text.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  missing.length == 1
                      ? 'It started without a setting it needs for real fares:'
                      : 'It started without the settings it needs for real fares:',
                  style: text.bodyLarge,
                ),
                const SizedBox(height: 16),
                Card(
                  child: Column(
                    children: [
                      for (final name in missing)
                        ListTile(
                          title: Text(name),
                          subtitle: Text(_meaning[name]!),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Copy .env.example to .env, fill it in, then start the app with:',
                  style: text.bodyLarge,
                ),
                const SizedBox(height: 8),
                SelectableText(
                  'flutter run --dart-define-from-file=.env',
                  style: text.bodyMedium?.copyWith(fontFamily: 'monospace'),
                ),
                const SizedBox(height: 28),
                FilledButton(
                  onPressed: onUseSamples,
                  child: const Text('Try it with sample fares'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
