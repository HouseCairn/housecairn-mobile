// SPDX-License-Identifier: AGPL-3.0-only

// The screenshots of the App Store page, drawn by the app itself: the real
// screens, fonts, theme and words, on the demo home of demo_home.dart, at the
// sizes App Store Connect asks for. Not part of `flutter test` (it only reads
// test/); run it by hand after a change of the words or of the look:
//
//   flutter test tool/store_screenshots
//
// It writes build/store_screenshots/<locale>/<device>/NN-<screen>.png, or
// under the directory of STORE_SCREENSHOTS_DIR. See docs/store-screenshots.md.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart' hide testWidgets;
import 'package:housecairn_mobile/ui/project_screens.dart';
import 'package:housecairn_mobile/ui/rooms.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

import '../../test/support/app.dart';
import '../../test/support/goldens.dart';
import '../../test/support/platform_override.dart';
import 'demo_home.dart';

/// A screen size App Store Connect takes, in logical pixels, with the
/// density and the safe areas of a device of that size (the status bar and
/// the camera above, the home indicator below), in logical pixels too.
class Device {
  const Device(
    this.name,
    this.width,
    this.height,
    this.ratio, {
    required this.top,
    required this.bottom,
  });

  final String name;
  final double width, height, ratio, top, bottom;

  int get pixelWidth => (width * ratio).round();
  int get pixelHeight => (height * ratio).round();
}

/// The two sizes App Store Connect requires ("Screenshot specifications",
/// App Store Connect Help): iPhone with Dynamic Island, medium display,
/// 1206 x 2622 (iPhone 17 Pro: 402 x 874 points at 3x), and iPad 13-inch
/// display, 2064 x 2752 (iPad Pro 13-inch: 1032 x 1376 points at 2x), both
/// in portrait.
const devices = [
  Device('iphone-6.3', 402, 874, 3, top: 62, bottom: 34),
  Device('ipad-13', 1032, 1376, 2, top: 24, bottom: 20),
];

/// Where the images go.
final Directory out = Directory(
  Platform.environment['STORE_SCREENSHOTS_DIR'] ?? 'build/store_screenshots',
);

/// The labels of the bar, to open its sections.
const _bar = {
  'en': (home: 'Home', stock: 'Stock'),
  'fr': (home: 'Maison', stock: 'Stock'),
};

Finder _barEntry(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

/// The PNG of what is on screen, in RGB: App Store Connect refuses an image
/// with an alpha channel.
Future<void> _write(WidgetTester tester, Device device, File file) async {
  final element = find.byType(MaterialApp).evaluate().single;
  final bytes = await tester.runAsync(() async {
    final ui.Image image = await captureImage(element);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  });
  final decoded = img.decodePng(bytes!)!;
  expect(
    (decoded.width, decoded.height),
    (device.pixelWidth, device.pixelHeight),
  );
  final rgb = decoded.convert(numChannels: 3);
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(img.encodePng(rgb));
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
  });

  for (final locale in ['en', 'fr']) {
    final bar = _bar[locale]!;
    for (final device in devices) {
      /// One screenshot: the app on the demo home, [open] done, then the
      /// image written as [number]-[name].png.
      void shot(
        int number,
        String name,
        Future<void> Function(WidgetTester tester, DemoHome demo) open,
      ) {
        final file = File(
          '${out.path}/$locale/${device.name}/'
          '${number.toString().padLeft(2, '0')}-$name.png',
        );
        testWidgets('$locale ${device.name} $number $name', (tester) async {
          // The App Store page shows the app of the iPhone and the iPad.
          debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
          tester.view
            ..physicalSize = Size(
              device.width * device.ratio,
              device.height * device.ratio,
            )
            ..devicePixelRatio = device.ratio
            ..padding = FakeViewPadding(
              top: device.top * device.ratio,
              bottom: device.bottom * device.ratio,
            )
            ..viewPadding = FakeViewPadding(
              top: device.top * device.ratio,
              bottom: device.bottom * device.ratio,
            );
          addTearDown(tester.view.reset);
          late DemoHome demo;
          final state = await pumpApp(
            tester,
            locale: locale,
            seed: (r) async => demo = await DemoHome.create(r, locale),
          );
          await state.choose(demo.home);
          await tester.pumpAndSettle();
          await open(tester, demo);
          await precacheImages(tester);
          expect(tester.takeException(), isNull);
          await _write(tester, device, file);
        });
      }

      shot(1, 'today', (tester, demo) async {});
      shot(2, 'home', (tester, demo) async {
        await tester.tap(_barEntry(bar.home));
        await tester.pumpAndSettle();
      });
      shot(3, 'room', (tester, demo) async {
        await tester.tap(_barEntry(bar.home));
        await tester.pumpAndSettle();
        Navigator.of(tester.element(find.byType(RoomsScreen))).push(
          MaterialPageRoute<void>(
            builder: (_) => RoomScreen(homeId: demo.home, roomId: demo.kitchen),
          ),
        );
        await tester.pumpAndSettle();
      });
      shot(4, 'stock', (tester, demo) async {
        await tester.tap(_barEntry(bar.stock));
        await tester.pumpAndSettle();
      });
      shot(5, 'project', (tester, demo) async {
        await tester.tap(_barEntry(bar.home));
        await tester.pumpAndSettle();
        Navigator.of(tester.element(find.byType(RoomsScreen))).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                ProjectScreen(homeId: demo.home, projectId: demo.project),
          ),
        );
        await tester.pumpAndSettle();
      });
    }
  }
}
