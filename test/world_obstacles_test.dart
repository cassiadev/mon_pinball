import 'dart:ui';

import 'package:flame_forge2d/flame_forge2d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mon_pinball/main.dart';
import 'package:mon_pinball/pinball_game.dart';
import 'package:mon_pinball/pinball_progress.dart';
import 'package:mon_pinball/pinball_style.dart';
import 'package:mon_pinball/world_obstacles.dart';

import 'support/pinball_test_harness.dart';

void main() {
  configurePinballTestBinding();

  testWidgets('neon electrode redirects a ball in the open midfield', (
    tester,
  ) async {
    final game = await loadWorld(tester, PinballWorld.neon);
    final ball = placeBall(game, Vector2(12, 26.8), Vector2(0, 20));
    for (var frame = 0; frame < 12; frame++) {
      game.stepEngine();
    }
    expect(ball.body.linearVelocity.y, lessThan(0));
    expect(ball.position.y, lessThan(28.8));
  });

  testWidgets('abyss stone sluice redirects a descending side-lane ball', (
    tester,
  ) async {
    final game = await loadWorld(tester, PinballWorld.abyss);
    final ball = placeBall(game, Vector2(6.5, 25.5), Vector2(0, 14));
    for (var frame = 0; frame < 8; frame++) {
      game.stepEngine();
    }
    expect(ball.body.linearVelocity.y, lessThan(0));
    expect(ball.position.y, lessThan(26.6));
  });

  for (final (world, health, hits, exposure) in [
    (PinballWorld.garden, 6400, 3, 5.0),
    (PinballWorld.neon, 8000, 4, 4.25),
    (PinballWorld.abyss, 9600, 4, 3.6),
  ]) {
    testWidgets('$world applies its boss health and shield challenge', (
      tester,
    ) async {
      final game = await loadWorld(tester, world);
      game.releaseLauncher();
      expect(game.boss.maxHealth, health);
      for (var hit = 0; hit < hits - 1; hit++) {
        game.boss.chargeShield();
      }
      expect(game.boss.exposureRemaining, 0);
      game.boss.chargeShield();
      expect(game.boss.exposureRemaining, closeTo(exposure, 0.0001));
    });
  }

  testWidgets(
    'abyss warns before both physical gates close and leaves center open',
    (tester) async {
      final game = await loadWorld(tester, PinballWorld.abyss);
      game.releaseLauncher();
      final gates = game.world.children.whereType<EncounterLaneGate>().toList();
      expect(gates, hasLength(2));
      for (var hit = 0; hit < game.boss.requiredShieldHits; hit++) {
        game.boss.chargeShield();
      }
      while (game.boss.phase == 1) {
        game.boss.takeHit(
          game.boss.position,
          game.boss.position + Vector2(5, 0),
        );
      }
      game.boss.update(3.6 + 6.3 - 1.8 + 0.05);
      game.stepEngine(stepTime: 0);
      expect(game.boss.attackWarningProgress, greaterThan(0));
      expect(gates.every((gate) => gate.body.fixtures.single.isSensor), isTrue);
      game.boss.update(0.9);
      game.stepEngine(stepTime: 0);
      expect(
        gates.every((gate) => !gate.body.fixtures.single.isSensor),
        isTrue,
      );
      for (final gate in gates) {
        final ball = placeBall(
          game,
          gate.position - Vector2(0, 1.1),
          Vector2(0, 14),
        );
        for (var frame = 0; frame < 3; frame++) {
          game.stepEngine();
        }
        expect(ball.body.linearVelocity.y, lessThan(0));
      }
      final ball = placeBall(game, Vector2(14, 32.3), Vector2(0, 10));
      for (var frame = 0; frame < 7; frame++) {
        game.stepEngine();
      }
      expect(ball.position.y, greaterThan(33.4));
      expect(ball.body.linearVelocity.y, greaterThan(0));
    },
  );

  for (final world in PinballWorld.values) {
    testWidgets('$world enables only its own moving devices', (tester) async {
      // The garden introduction has an open center. Later garden stages add
      // the intentional lotus catch, exercised in world_device_variation_test.
      final game = await loadWorld(
        tester,
        world,
        configuration: world == PinballWorld.garden
            ? const RunConfiguration(stageIndex: 0)
            : null,
      );
      final electrode = game.world.children.whereType<NeonElectrode>().single;
      final sluices = game.world.children.whereType<AbyssSluice>();
      expect(electrode.body.isActive, world == PinballWorld.neon);
      expect(
        sluices.every((gate) => gate.body.isActive),
        world == PinballWorld.abyss,
      );
      if (world != PinballWorld.neon) {
        final ball = placeBall(game, Vector2(14, 26.8), Vector2(0, 10));
        for (var frame = 0; frame < 20; frame++) {
          game.stepEngine();
        }
        expect(ball.position.y, greaterThan(30));
        expect(ball.body.linearVelocity.y, greaterThan(0));
      }
      if (world == PinballWorld.abyss) {
        expect(
          game.world.children.whereType<Spinner>().every(
            (bar) => !bar.body.isActive,
          ),
          isTrue,
        );
        expect(
          game.world.children
              .whereType<Bumper>()
              .where((bumper) => bumper.style == BumperStyle.post)
              .every((post) => !post.body.isActive),
          isTrue,
        );
      }
    });
  }

  testWidgets(
    'abyss sluices keep central and wall channels clear throughout travel',
    (tester) async {
      final game = await loadWorld(tester, PinballWorld.abyss);
      final sluices = game.world.children.whereType<AbyssSluice>().toList();
      for (var frame = 0; frame < 5 * 60; frame++) {
        game.stepEngine();
        for (final sluice in sluices) {
          final x = sluice.position.x;
          expect(
            x,
            inInclusiveRange(
              sluice.right ? 20.19 : 5.69,
              sluice.right ? 21.81 : 7.31,
            ),
          );
          expect(
            (x - 14).abs() - AbyssSluice.halfWidth,
            greaterThan(PinballBall.radius * 2),
          );
          final outerGap = sluice.right
              ? 24.4 - x - AbyssSluice.halfWidth
              : x - AbyssSluice.halfWidth - 3;
          expect(outerGap, greaterThan(PinballBall.radius * 2));
          expect(sluice.body.linearVelocity.length, lessThan(1.1));
        }
      }
    },
  );

  for (final world in [PinballWorld.neon, PinballWorld.abyss]) {
    testWidgets(
      '$world relocated jewels still award their physical mission hits',
      (tester) async {
        final game = await loadWorld(tester, world);
        final jewels = game.world.children
            .whereType<Bumper>()
            .where((bumper) => bumper.missionId != null)
            .toList();
        for (final jewel in jewels) {
          final previousScore = game.hud.value.score;
          final ball = placeBall(
            game,
            jewel.bumperCenter - Vector2(0, 3.2),
            Vector2(0, 14),
          );
          for (
            var frame = 0;
            frame < 8 && game.hud.value.score == previousScore;
            frame++
          ) {
            game.stepEngine();
          }
          expect(game.hud.value.score, previousScore + jewel.points * 20);
          expect(ball.body.linearVelocity.y, lessThan(0));
          expect(
            jewel.position.distanceTo(
              game.findMissionHitPosition(jewel.missionId!),
            ),
            lessThan(0.001),
          );
        }
      },
    );
  }

  testWidgets(
    'clearing garden and neon bosses selects devices on the same table',
    (tester) async {
      final game = await loadWorld(
        tester,
        PinballWorld.garden,
        configuration: const RunConfiguration(stageIndex: 2),
      );
      final ball = game.world.children.whereType<PinballBall>().single;
      final leftFlipper = game.world.children.whereType<Flipper>().first;
      for (final destination in [PinballWorld.neon, PinballWorld.abyss]) {
        if (game.configuration!.stage.goal == StageGoal.score) {
          game.addScore(
            1000000,
            Vector2(14, 33),
            const Color(0xFFFFFFFF),
            'test',
          );
          game.stepEngine(stepTime: 0);
          game.advanceStage();
        }
        if (game.configuration!.stage.goal == StageGoal.combo) {
          for (var hit = 0; hit < game.configuration!.stage.target; hit++) {
            game.addScore(1, Vector2(14, 33), const Color(0xFFFFFFFF), 'test');
          }
          game.stepEngine(stepTime: 0);
          game.advanceStage();
        }
        game.releaseLauncher();
        for (var hit = 0; hit < game.boss.requiredShieldHits; hit++) {
          game.boss.chargeShield();
        }
        while (game.boss.health > game.boss.hitDamage) {
          game.boss.takeHit(
            game.boss.position,
            game.boss.position + Vector2(5, 0),
          );
        }
        placeBall(game, game.boss.position, Vector2.zero());
        game.stepEngine(stepTime: 0);
        expect(game.stageCleared, isTrue);
        game.advanceStage();
        await tester.pump(const Duration(milliseconds: 16));
        game.pauseEngine();
        expect(game.currentWorld, destination);
        final moon = game.world.children.whereType<Bumper>().singleWhere(
          (bumper) => bumper.style == BumperStyle.moon,
        );
        expect(
          (moon.body.fixtures.single.shape as CircleShape).radius,
          moon.radius,
        );
        expect(moon.radius, destination == PinballWorld.abyss ? 2 : 2.5);
        expect(moon.position.x, destination == PinballWorld.abyss ? 10.5 : 14);
        expect(game.world.children.whereType<PinballBall>().single, same(ball));
        expect(
          game.world.children.whereType<Flipper>().first,
          same(leftFlipper),
        );
        expect(ball.body.bodyType, BodyType.static);
        expect(
          game.world.children.whereType<NeonElectrode>().single.body.isActive,
          destination == PinballWorld.neon,
        );
        expect(
          game.world.children.whereType<AbyssSluice>().every(
            (gate) => gate.body.isActive,
          ),
          destination == PinballWorld.abyss,
        );
      }
    },
  );

  for (final world in [PinballWorld.neon, PinballWorld.abyss]) {
    for (final framesPerSecond in [60, 30, 15]) {
      testWidgets(
        '$world full launch reaches playfield at $framesPerSecond frames per second',
        (tester) async {
          final game = await loadWorld(tester, world);
          game.world.gravity = Vector2(0, 36);
          final ball = game.world.children.whereType<PinballBall>().single;
          ball.body.linearDamping = 0.08;
          game.setLauncherDragCharge(1);
          game.releaseLauncher();
          var enteredPlayfield = false;
          for (var frame = 0; frame < framesPerSecond * 5; frame++) {
            game.stepEngine(stepTime: 1 / framesPerSecond);
            if (ball.position.x < 18 && ball.position.y < 12) {
              enteredPlayfield = true;
              break;
            }
          }
          expect(enteredPlayfield, isTrue);
        },
      );
    }
  }

  testWidgets(
    'bumper, target, and slingshot scale punch peaks near 1.12 over 0.12s without altering fixtures',
    (tester) async {
      final game = await loadWorld(tester, PinballWorld.neon);
      final bumper = game.world.children
          .whereType<Bumper>()
          .firstWhere((b) => b.missionId == 'jewel-left');
      final target = game.world.children
          .whereType<DropTarget>()
          .firstWhere((t) => t.missionId == 'target-0');
      final slingshot = game.world.children.whereType<Slingshot>().first;

      final originalBumperRadius =
          (bumper.body.fixtures.single.shape as CircleShape).radius;
      expect(bumper.hitPunchScale, 1.0);
      expect(target.hitPunchScale, 1.0);
      expect(slingshot.hitPunchScale, 1.0);

      // Strike the upper-left bumper.
      placeBall(
        game,
        bumper.bumperCenter -
            Vector2(0, bumper.radius + PinballBall.radius + 0.3),
        Vector2(0, 20),
      );
      for (var frame = 0; frame < 6 && bumper.hitPunchScale == 1.0; frame++) {
        game.stepEngine();
      }
      var peak = bumper.hitPunchScale;
      for (var frame = 0; frame < 6; frame++) {
        game.stepEngine();
        if (bumper.hitPunchScale > peak) peak = bumper.hitPunchScale;
      }
      expect(peak, inInclusiveRange(1.09, 1.1201));
      expect(
        (bumper.body.fixtures.single.shape as CircleShape).radius,
        originalBumperRadius,
      );
      for (var frame = 0; frame < 10; frame++) {
        game.stepEngine();
      }
      expect(bumper.hitPunchScale, 1.0);

      // Strike a lower target.
      placeBall(game, target.position - Vector2(0, 1.3), Vector2(0, 20));
      for (var frame = 0; frame < 6 && target.hitPunchScale == 1.0; frame++) {
        game.stepEngine();
      }
      expect(target.hitPunchScale, greaterThan(1.02));
      for (var frame = 0; frame < 12; frame++) {
        game.stepEngine();
      }
      expect(target.hitPunchScale, 1.0);

      // Strike the upper-left slingshot.
      placeBall(game, Vector2(5.5, 19.2), Vector2(-6, 18));
      for (
        var frame = 0;
        frame < 8 && slingshot.hitPunchScale == 1.0;
        frame++
      ) {
        game.stepEngine();
      }
      expect(slingshot.hitPunchScale, greaterThan(1.02));
      for (var frame = 0; frame < 12; frame++) {
        game.stepEngine();
      }
      expect(slingshot.hitPunchScale, 1.0);

      // Restart clears an active slingshot punch immediately.
      placeBall(game, Vector2(5.5, 19.2), Vector2(-6, 18));
      for (
        var frame = 0;
        frame < 8 && slingshot.hitPunchScale == 1.0;
        frame++
      ) {
        game.stepEngine();
      }
      expect(slingshot.hitPunchScale, greaterThan(1.02));
      game.restartGame();
      expect(slingshot.hitPunchScale, 1.0);
      expect(target.hitPunchScale, 1.0);
    },
  );

  testWidgets(
    'world hits emit theme-matched pulse rings and right lane gate stays inside the lane wall',
    (tester) async {
      // Garden keeps legacy hit colors unchanged.
      expect(
        selectBumperHitColor(
          PinballWorld.garden,
          BumperStyle.jewel,
          PinballStyle.cyan,
        ),
        PinballStyle.cyan,
      );
      expect(
        selectSlingshotHitColor(PinballWorld.garden, PinballStyle.cyan),
        PinballStyle.cyan,
      );
      expect(selectTargetHitColor(PinballWorld.garden), PinballStyle.red);

      final neonGame = await loadWorld(tester, PinballWorld.neon);
      final rightGate = neonGame.world.children
          .whereType<EncounterLaneGate>()
          .singleWhere((gate) => gate.right);
      // Right anchor metal cap (radius 0.44) and dark halo (radius 0.58) stay
      // inside the plunger lane wall (x = 24.4) while the fixture stays 6 wide.
      expect(
        rightGate.position.x + rightGate.visualRightEnd + 0.58,
        lessThanOrEqualTo(MonPinballGame.launchLane.left),
      );
      final fixtureBounds =
          (rightGate.body.fixtures.single.shape as PolygonShape).vertices
              .map((vertex) => vertex.x)
              .toList();
      expect(
        fixtureBounds.reduce((a, b) => a > b ? a : b) -
            fixtureBounds.reduce((a, b) => a < b ? a : b),
        closeTo(6.0, 0.001),
      );

      // Hitting Neon's center jewel (cyan role in Garden) emits magenta, not cyan.
      final centerJewel = neonGame.world.children
          .whereType<Bumper>()
          .singleWhere((b) => b.missionId == 'jewel-center');
      placeBall(
        neonGame,
        centerJewel.bumperCenter -
            Vector2(0, centerJewel.radius + PinballBall.radius + 0.3),
        Vector2(0, 20),
      );
      for (var frame = 0; frame < 6; frame++) {
        neonGame.stepEngine();
        if (neonGame.world.children.whereType<PulseRing>().isNotEmpty) break;
      }
      final jewelPulse = neonGame.world.children.whereType<PulseRing>().last;
      expect(
        jewelPulse.color,
        selectBumperHitColor(
          PinballWorld.neon,
          BumperStyle.jewel,
          PinballStyle.cyan,
        ),
      );
      expect(jewelPulse.color.r, greaterThan(jewelPulse.color.g));

      // Hitting Neon's lower target emits neon amber instead of Garden pink.
      final target = neonGame.world.children
          .whereType<DropTarget>()
          .firstWhere((t) => t.missionId == 'target-0');
      placeBall(neonGame, target.position - Vector2(0, 1.3), Vector2(0, 20));
      final beforeTargetPulses = neonGame.world.children
          .whereType<PulseRing>()
          .length;
      for (var frame = 0; frame < 6; frame++) {
        neonGame.stepEngine();
        if (neonGame.world.children.whereType<PulseRing>().length >
            beforeTargetPulses) {
          break;
        }
      }
      final targetPulse = neonGame.world.children.whereType<PulseRing>().last;
      expect(targetPulse.color, selectTargetHitColor(PinballWorld.neon));
      expect(targetPulse.color, isNot(PinballStyle.red));
    },
  );
}

Future<MonPinballGame> loadWorld(
  WidgetTester tester,
  PinballWorld world, {
  RunConfiguration? configuration,
}) async {
  await preparePinballTestSurface(tester);
  final game = MonPinballGame(
    configuration:
        configuration ??
        RunConfiguration(mode: PinballMode.arcade, world: world),
  );
  currentPinballGame = game;
  await loadPinballGameArt(tester, game);
  await tester.pumpWidget(MonPinballApp(gameFactory: () => game));
  await tester.pump();
  await tester.runAsync(() => game.loaded);
  await tester.pump(const Duration(milliseconds: 16));
  game.pauseEngine();
  game.world.gravity = Vector2.zero();
  final ball = game.world.children.whereType<PinballBall>().single;
  ball.body.linearDamping = 0;
  addTearDown(() => disposePinballScenario(tester));
  return game;
}

PinballBall placeBall(MonPinballGame game, Vector2 at, Vector2 velocity) {
  final ball = game.world.children.whereType<PinballBall>().single;
  ball.body.setType(BodyType.dynamic);
  ball.body.setTransform(at, 0);
  ball.body.linearVelocity = velocity;
  ball.body.angularVelocity = 0;
  return ball;
}
