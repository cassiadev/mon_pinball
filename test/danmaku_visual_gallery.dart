// Host visual check: flutter test --no-pub test/danmaku_visual_gallery.dart
// Writes LUNATIC and NORMAL production-screen captures to docs/superpowers/previews/danmaku/.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mon_pinball/journey_screen.dart';
import 'package:mon_pinball/pinball_game.dart';
import 'package:mon_pinball/pinball_progress.dart';
import 'package:mon_pinball/pinball_style.dart';

import 'support/pinball_test_harness.dart';
import 'world_obstacles_test.dart' show placeBall;

void main() {
  configurePinballTestBinding();
  setUpAll(loadPinballTestFont);

  for (final world in PinballWorld.values) {
    for (final difficulty in [
      PinballDifficulty.normal,
      PinballDifficulty.lunatic,
    ]) {
      testWidgets('${world.name} ${difficulty.name} renders danmaku preview', (
        tester,
      ) async {
        await preparePinballTestSurface(tester);
        final boundaryKey = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              brightness: Brightness.dark,
              scaffoldBackgroundColor: PinballStyle.background,
              fontFamily: 'IBMPlexMono',
              fontFamilyFallback: const ['sans-serif'],
            ),
            home: RepaintBoundary(
              key: boundaryKey,
              child: JourneyPlayScreen(
                configuration: RunConfiguration(
                  mode: PinballMode.arcade,
                  world: world,
                  difficulty: difficulty,
                ),
                progress: PinballProgress.memory(),
              ),
            ),
          ),
        );
        await tester.pump();
        final game = tester
            .widget<GameWidget<MonPinballGame>>(
              find.byType(GameWidget<MonPinballGame>),
            )
            .game!;
        currentPinballGame = game;
        addTearDown(() => disposePinballScenario(tester));
        await tester.runAsync(() => game.loaded);
        for (var frame = 0; frame < 4; frame++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        game.pauseEngine();
        game.world.gravity = Vector2.zero();
        game.releaseLauncher();
        // Place the real ball visibly in the mid-lower field while advancing
        // danmaku, drones, and tidal bands to full showcase density.
        final ball = placeBall(game, Vector2(14, 38.5), Vector2(4, -6));
        ball.body.linearDamping = 0;
        final frames = world == PinballWorld.abyss &&
                difficulty == PinballDifficulty.normal
            ? 270
            : 210;
        for (var frame = 0; frame < frames; frame++) {
          // Keep ball cleanly centered in mid-lower view for fair comparison.
          ball.body.setTransform(Vector2(14, 38.5), 0);
          ball.body.linearVelocity = Vector2(5, -7);
          game.stepEngine();
        }
        expect(game.danmaku.bullets, isNotEmpty);
        await tester.pump();
        expect(tester.takeException(), isNull);
        final boundary =
            boundaryKey.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final output = File(
            'docs/superpowers/previews/danmaku/danmaku-${world.name}-${difficulty.name}.png',
          );
          await output.parent.create(recursive: true);
          await output.writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      });
    }
  }

  testWidgets('journey home renders four-tier difficulty selector with lunatic', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final boundaryKey = GlobalKey();
    final progress = PinballProgress.memory();
    for (var stage = 0; stage < 6; stage++) {
      await progress.recordStageClear(
        stageIndex: stage,
        difficulty: PinballDifficulty.normal,
        stars: 3,
        score: 200000,
      );
    }
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: PinballStyle.background,
          fontFamily: 'IBMPlexMono',
          fontFamilyFallback: const ['sans-serif'],
        ),
        home: RepaintBoundary(
          key: boundaryKey,
          child: JourneyHome(progress: progress),
        ),
      ),
    );
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('difficulty-lunatic')));
    await tester.tap(find.byKey(const ValueKey('difficulty-lunatic')));
    await tester.pump();
    expect(tester.takeException(), isNull);
    final boundary =
        boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final output = File(
        'docs/superpowers/previews/danmaku/danmaku-home-lunatic.png',
      );
      await output.parent.create(recursive: true);
      await output.writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  });
}
