import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mon_pinball/journey_table.dart';
import 'package:mon_pinball/pinball_progress.dart';
import 'package:mon_pinball/pinball_style.dart';

import 'support/pinball_test_harness.dart';
import 'world_obstacles_test.dart' show loadWorld;

void main() {
  configurePinballTestBinding();

  for (final world in [PinballWorld.neon, PinballWorld.abyss]) {
    testWidgets(
      '${world.name} art reuses its image until camera scale changes',
      (tester) async {
        final game = await loadWorld(tester, world);
        final table = game.world.children.whereType<JourneyTable>().single;
        final first = table.bakedArt;
        expect(first, isNotNull);

        for (var frame = 0; frame < 3; frame++) {
          game.stepEngine();
          await tester.pump();
          expect(identical(table.bakedArt, first), isTrue);
        }

        await tester.binding.setSurfaceSize(const Size(844, 390));
        game.stepEngine(stepTime: 0);
        await tester.pump();
        await tester.pump();
        expect(table.bakedArt, isNotNull);
        expect(identical(table.bakedArt, first), isFalse);

        table.removeFromParent();
        game.stepEngine(stepTime: 0);
        expect(table.bakedArt, isNull);
      },
    );
  }

  testWidgets(
    'neon floor inlays keep symmetric cyan traces and re-bake when art loads',
    (tester) async {
      final game = await loadWorld(tester, PinballWorld.neon);
      final table = game.world.children.whereType<JourneyTable>().single;
      final asset = WorldVisualTheme.neon.backplateAsset;

      // Drop the cached plate to bake the fallback gradient and isolate inlays.
      game.images.clear(asset);
      game.stepEngine(stepTime: 0);
      await tester.pump();
      final fallback = table.bakedArt!;
      expect(fallback, isNotNull);

      final bytes = await tester.runAsync(
        () => fallback.toByteData(format: ui.ImageByteFormat.rawRgba),
      );
      final data = bytes!.buffer.asUint8List();

      int maxGreenMinusRed(double boardX, double boardY) {
        final centerX = ((boardX + 0.3) / 28.6 * fallback.width).round();
        final y = ((boardY + 0.3) / 56.6 * fallback.height).round();
        var best = -255;
        for (var dx = -2; dx <= 2; dx++) {
          final offset = (y * fallback.width + centerX + dx) * 4;
          final diff = data[offset + 1] - data[offset];
          if (diff > best) best = diff;
        }
        return best;
      }

      // Both mirrored outer circuit traces (x = 14 +- 5.4, y = 21) must stay
      // cyan (G > R), rather than leaking magenta onto the right side.
      expect(maxGreenMinusRed(14 - 5.4, 21.0), greaterThan(8));
      expect(maxGreenMinusRed(14 + 5.4, 21.0), greaterThan(8));

      // Once the backplate finishes loading, the fallback bake is replaced.
      await tester.runAsync(() => game.images.load(asset));
      game.stepEngine(stepTime: 0);
      await tester.pump();
      expect(table.bakedArt, isNotNull);
      expect(identical(table.bakedArt, fallback), isFalse);
    },
  );
}
