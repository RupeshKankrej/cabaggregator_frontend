/// Pictures of every screen and state, without a phone, keys or a server:
///
///   flutter test tool/screenshots.dart --update-goldens
///
/// They land in tool/screenshots/, which git ignores.
library;

import 'dart:io';

import 'package:cab_aggregator/config.dart';
import 'package:cab_aggregator/main.dart';
import 'package:cab_aggregator/services/api_service.dart';
import 'package:cab_aggregator/services/location_service.dart';
import 'package:cab_aggregator/services/sample_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/app_test.dart';

Future<void> _loadFonts() async {
  final root = Platform.environment['FLUTTER_ROOT']!;
  final dir = '$root/bin/cache/artifacts/material_fonts';
  Future<ByteData> read(String f) async =>
      ByteData.sublistView(await File('$dir/$f').readAsBytes());
  final roboto = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'Bold']) {
    roboto.addFont(read('Roboto-$w.ttf'));
  }
  await roboto.load();
  await (FontLoader('monospace')..addFont(read('Roboto-Regular.ttf'))).load();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(read('MaterialIcons-Regular.otf'))).load();
}

final _someFares = sampleFares(12.9763, 77.5929, 13.0475, 77.6210);

void _repaint(Element e) {
  e.renderObject?.markNeedsPaint();
  e.visitChildElements(_repaint);
}

void main() {
  setUpAll(_loadFonts);

  for (final (device, size) in [
    ('phone', const Size(412, 915)),
    ('tablet', const Size(1280, 800)),
  ]) {
    for (final dark in [false, true]) {
      final tag = '$device-${dark ? 'dark' : 'light'}';

      Future<void> shot(WidgetTester tester, String name) async {
        // Tests draw shadows as black boxes unless told not to.
        debugDisableShadows = false;
        _repaint(tester.binding.rootElement!);
        await tester.runAsync(
          () => Future.delayed(const Duration(milliseconds: 80)),
        );
        await tester.pump();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('screenshots/$name-$tag.png'),
        );
        debugDisableShadows = true;
      }

      Future<void> open(
        WidgetTester tester,
        CabApp app, {
        double text = 1,
      }) async {
        tester.platformDispatcher.platformBrightnessTestValue = dark
            ? Brightness.dark
            : Brightness.light;
        await start(tester, app, size: size, text: text);
        tester.view.devicePixelRatio = 2;
        tester.view.physicalSize = size * 2;
        await tester.pumpAndSettle();
      }

      testWidgets('main path $tag', (tester) async {
        await open(tester, const CabApp(config: AppConfig.samples));
        await shot(tester, 'home');
        await tester.tap(find.text('Choose pickup'));
        await tester.pumpAndSettle();
        await shot(tester, 'picker');
        await tester.enterText(find.byType(TextField), 'beng');
        await tester.pumpAndSettle(const Duration(milliseconds: 400));
        await shot(tester, 'search');
        await tester.tap(find.byTooltip('Clear search'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
        await chooseTrip(tester);
        await shot(tester, 'ready');
        await tester.tap(find.text('Compare fares'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await shot(tester, 'loading');
        await tester.pumpAndSettle(const Duration(seconds: 1));
        await shot(tester, 'fares');
      });

      testWidgets('states $tag', (tester) async {
        await open(tester, CabApp(config: const AppConfig()));
        await shot(tester, 'setup');
        await open(
          tester,
          CabApp(
            key: UniqueKey(),
            config: AppConfig.samples,
            location: FakeLocation(LocationProblem.off),
          ),
        );
        await tester.tap(find.text('Choose pickup'));
        await tester.pumpAndSettle();
        await shot(tester, 'location-off');
        await open(
          tester,
          CabApp(
            key: UniqueKey(),
            config: AppConfig.samples,
            api: FakeApi([
              FareProblem.offline,
              _someFares,
              FareProblem.server,
              fares([]),
            ]),
          ),
        );
        await chooseTrip(tester);
        await compare(tester);
        await shot(tester, 'offline');
        await tester.tap(find.text('Try again'));
        await tester.pumpAndSettle(const Duration(milliseconds: 200));
        await tester.tap(find.text('Refresh'));
        await tester.pumpAndSettle(const Duration(milliseconds: 200));
        await shot(tester, 'refresh-failed');
        await tester.tap(find.text('Refresh'));
        await tester.pumpAndSettle(const Duration(milliseconds: 200));
        await shot(tester, 'empty');
      });

      testWidgets('large text $tag', (tester) async {
        await open(tester, const CabApp(config: AppConfig.samples), text: 1.8);
        await tester.ensureVisible(find.text('Choose pickup'));
        await chooseTrip(tester);
        await compare(tester);
        await shot(tester, 'large-text');
      });
    }
  }
}
