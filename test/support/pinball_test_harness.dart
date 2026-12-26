import 'dart:async';
import 'dart:io';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mon_pinball/main.dart';
import 'package:mon_pinball/pinball_game.dart';

const pinballTestSurfaceSize = Size(390, 844);

MonPinballGame? currentPinballGame;
TestGesture? currentPinballGesture;
String? currentGestureTarget;

TestWidgetsFlutterBinding configurePinballTestBinding() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  if (binding is LiveTestWidgetsFlutterBinding) {
    // Keep the physics clock under test control when running on a device.
    binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.onlyPumps;
  }
  return binding;
}

Future<void> preparePinballTestEnvironment() async {
  final binding = configurePinballTestBinding();
  if (binding is LiveTestWidgetsFlutterBinding) {
    // Wait before testWidgets paints its own initial placeholder frame.
    final startupTimer = Stopwatch()..start();
    while (binding.platformDispatcher.implicitView!.physicalSize.isEmpty) {
      if (startupTimer.elapsed > const Duration(seconds: 10)) {
        throw TimeoutException('The device viewport did not become ready.');
      }
      await Future<void>.delayed(const Duration(milliseconds: 16));
    }
  }
}

Future<void> preparePinballTestSurface(
  WidgetTester tester, {
  Size size = pinballTestSurfaceSize,
}) async {
  await preparePinballTestEnvironment();
  await tester.binding.setSurfaceSize(size);
}

Future<void> loadPinballTestFont() async {
  await preparePinballTestEnvironment();
  if (configurePinballTestBinding() is LiveTestWidgetsFlutterBinding) {
    // This font is a host-only golden fixture, not a packaged app asset.
    return;
  }
  final fontBytes = await File(
    'test/fonts/RobotoMono-Regular.ttf',
  ).readAsBytes();
  final fontLoader = FontLoader('monospace')
    ..addFont(Future.value(ByteData.sublistView(fontBytes)));
  await fontLoader.load();
  for (final font in const [
    ('Rajdhani', 'assets/fonts/Rajdhani-SemiBold.ttf'),
    ('IBMPlexMono', 'assets/fonts/IBMPlexMono-Medium.ttf'),
    ('sans-serif', 'test/fonts/NanumGothic-Regular.ttf'),
  ]) {
    final bytes = await File(font.$2).readAsBytes();
    await (FontLoader(
      font.$1,
    )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  }
}

Future<MonPinballGame> pumpPinballApp(
  WidgetTester tester, {
  bool pauseGame = false,
}) async {
  await preparePinballTestSurface(tester);
  final game = MonPinballGame();
  currentPinballGame = game;
  await loadPinballGameArt(tester, game);

  await tester.pumpWidget(MonPinballApp(gameFactory: () => game));
  await tester.pump();
  // Image decoding uses real asynchronous work outside the fake physics clock.
  await tester.runAsync(() => game.loaded);
  await tester.pump();

  // Mount queued physics bodies before a test freezes the engine.
  await tester.pump(const Duration(milliseconds: 16));
  if (pauseGame) {
    game.pauseEngine();
  }
  await tester.pump();
  return game;
}

/// Decode production textures before entering the widget's fake frame clock.
Future<void> loadPinballGameArt(
  WidgetTester tester,
  MonPinballGame game,
) async {
  await tester.runAsync(() async {
    await Future.wait([
      game.images.load('moonlit/garden.png'),
      game.images.load('journey/neon-sentinel.png'),
      game.images.load('journey/abyss-guardian.png'),
      game.images.load('journey/neon-backplate.png'),
      game.images.load('journey/abyss-backplate.png'),
      Flame.images.load('moonlit/tsukibina-atlas.png'),
    ]);
  });
}

MonPinballGame requirePinballGame() {
  final game = currentPinballGame;
  if (game == null) {
    throw StateError('The pinball app has not been started for this scenario.');
  }
  return game;
}

Rect findPinballInputRect(WidgetTester tester) {
  return tester.getRect(find.byKey(const ValueKey('pinball-input-surface')));
}

/// The mockup's instruments take about an eighth of a phone screen. They must
/// stay under 14% of the height, and the table fills the space left below in
/// width or height. Device runs include real system-bar insets, so this checks
/// proportions rather than a fixed host pixel width.
void expectCompactInstrumentsLeaveTheTable(WidgetTester tester) {
  final table = findPinballInputRect(tester);
  final screen = tester.getRect(find.byType(Scaffold));
  final insets = MediaQuery.paddingOf(tester.element(find.byType(Scaffold)));
  expect(table.top - screen.top - insets.top, lessThan(screen.height * 0.14));
  final room = tester.getRect(
    find
        .ancestor(
          of: find.byKey(const ValueKey('pinball-input-surface')),
          matching: find.byType(Center),
        )
        .first,
  );
  expect(
    table.width >= room.width - 0.5 || table.height >= room.height - 0.5,
    isTrue,
  );
  expect(table.width, greaterThan(screen.width * 0.85));
}

Offset findPlayfieldPosition(WidgetTester tester, String side) {
  final rect = findPinballInputRect(tester);
  final dx = switch (side) {
    'left' => rect.width * 0.25,
    'right' => rect.width * 0.70,
    _ => throw ArgumentError.value(side, 'side', 'Must be left or right.'),
  };
  return rect.topLeft + Offset(dx, rect.height * 0.78);
}

Offset findPlungerPosition(WidgetTester tester) {
  final rect = findPinballInputRect(tester);
  return rect.topLeft + Offset(rect.width * 0.88, rect.height * 0.72);
}

void addTestScore(int points) {
  requirePinballGame().addScore(
    points,
    Vector2(14, 22),
    const Color(0xFFFFD54F),
    'test target',
  );
}

Future<void> disposePinballScenario(WidgetTester tester) async {
  final gesture = currentPinballGesture;
  if (gesture != null) {
    await gesture.cancel();
  }
  currentPinballGesture = null;
  currentGestureTarget = null;
  currentPinballGame = null;
  await tester.binding.setSurfaceSize(null);
}
