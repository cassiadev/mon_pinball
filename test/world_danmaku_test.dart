import 'package:flame_forge2d/flame_forge2d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mon_pinball/boss_encounter.dart';
import 'package:mon_pinball/pinball_progress.dart';
import 'package:mon_pinball/world_danmaku.dart';
import 'package:mon_pinball/world_devices.dart';

import 'support/pinball_test_harness.dart';
import 'world_obstacles_test.dart' show loadWorld, placeBall;

void main() {
  configurePinballTestBinding();

  group('difficulty gating and legacy isolation', () {
    for (final world in PinballWorld.values) {
      testWidgets('easy ${world.name} disables danmaku, drones, and giant tides', (
        tester,
      ) async {
        final game = await loadWorld(
          tester,
          world,
          configuration: RunConfiguration(
            mode: PinballMode.arcade,
            world: world,
            difficulty: PinballDifficulty.easy,
          ),
        );
        game.releaseLauncher();
        placeBall(game, Vector2(14, 30), Vector2(0, 8));
        for (var frame = 0; frame < 240; frame++) {
          game.stepEngine();
        }
        expect(game.danmaku.isEnabled, isFalse);
        expect(game.danmaku.bullets, isEmpty);
        expect(game.danmaku.drones, isEmpty);
        expect(game.danmaku.tidalBands, isEmpty);
        expect(game.danmaku.hasExpandedAbyssCurrent, isFalse);
      });
    }

    testWidgets('legacy mode without configuration mounts no danmaku layers', (
      tester,
    ) async {
      final game = await pumpPinballApp(tester, pauseGame: true);
      addTearDown(() => disposePinballScenario(tester));
      expect(game.world.children.whereType<WorldDanmakuLayer>(), isEmpty);
      expect(game.world.children.whereType<NeonDroneLayer>(), isEmpty);
      expect(game.world.children.whereType<AbyssTidalOverlay>(), isEmpty);
      expect(game.world.children.whereType<DanmakuSparkLayer>(), isEmpty);
    });
  });

  group('Moonlit Garden concentric petal danmaku', () {
    test('scales concentric petal density from normal to hard to lunatic', () {
      int runDensity(PinballDifficulty difficulty) {
        final controller = WorldDanmakuController()
          ..configure(
            world: PinballWorld.garden,
            difficulty: difficulty,
            bossStage: true,
            stageStep: 2,
          );
        final boss = BossEncounter()
          ..configure(
            shieldHits: difficulty.shieldHits,
            exposureSeconds: difficulty.exposureSeconds,
            attackInterval: difficulty.attackInterval,
          )
          ..start();
        for (var frame = 0; frame < 300; frame++) {
          boss.update(1 / 60);
          controller.updateDanmaku(
            dt: 1 / 60,
            ballActive: true,
            ballFrom: null,
            ball: null,
            boss: boss,
          );
        }
        expect(controller.bullets, isNotEmpty);
        final origin = controller.emitterOrigin;
        expect(controller.bullets.any((b) => b.x < origin.x - 2), isTrue);
        expect(controller.bullets.any((b) => b.x > origin.x + 2), isTrue);
        expect(
          controller.bullets.any((b) => b.y > 34),
          isTrue,
          reason:
              '${difficulty.name} garden danmaku should flow into the lower playfield.',
        );
        expect(
          controller.bullets.length,
          lessThanOrEqualTo(WorldDanmakuController.maxGardenBullets),
        );
        return controller.bullets.length;
      }

      final normal = runDensity(PinballDifficulty.normal);
      final hard = runDensity(PinballDifficulty.hard);
      final lunatic = runDensity(PinballDifficulty.lunatic);
      expect(hard, greaterThan(normal));
      expect(lunatic, greaterThan(hard));
    });

    testWidgets('fires concentric rings on non-boss garden stage 1-1', (
      tester,
    ) async {
      final game = await loadWorld(
        tester,
        PinballWorld.garden,
        configuration: const RunConfiguration(
          mode: PinballMode.stage,
          stageIndex: 0,
          difficulty: PinballDifficulty.hard,
        ),
      );
      expect(game.boss.visible, isFalse);
      game.releaseLauncher();
      placeBall(game, Vector2(14, 45), Vector2.zero());
      for (var frame = 0; frame < 120; frame++) {
        game.stepEngine();
      }
      expect(game.danmaku.bullets, isNotEmpty);
      expect(game.danmaku.magicCircleAlpha, greaterThan(0.5));
    });

    testWidgets('graze creates sparks without changing ball velocity and shield break cancels bullets', (
      tester,
    ) async {
      final game = await loadWorld(
        tester,
        PinballWorld.garden,
        configuration: const RunConfiguration(
          mode: PinballMode.arcade,
          world: PinballWorld.garden,
          difficulty: PinballDifficulty.lunatic,
        ),
      );
      game.releaseLauncher();
      placeBall(game, Vector2(14, 46), Vector2.zero());
      for (var frame = 0; frame < 150; frame++) {
        game.stepEngine();
      }
      expect(game.danmaku.bullets, isNotEmpty);

      // Graze directly on top of a live petal: velocity remains untouched.
      final targetBullet = game.danmaku.bullets.first;
      final ball = placeBall(
        game,
        Vector2(targetBullet.x, targetBullet.y),
        Vector2(3, 4),
      );
      game.stepEngine();
      expect(game.danmaku.grazeCount, greaterThan(0));
      expect(ball.body.linearVelocity.x, closeTo(3, 0.05));
      expect(ball.body.linearVelocity.y, closeTo(4, 0.05));

      // Breaking the boss shield triggers Spell Break cancellation.
      for (var hit = 0; hit < game.boss.requiredShieldHits; hit++) {
        game.boss.chargeShield();
      }
      expect(game.boss.shieldState, BossShieldState.exposed);
      game.stepEngine();
      expect(game.danmaku.bullets, isEmpty);
      expect(game.danmaku.sparks, isNotEmpty);
    });
  });

  group('Neon City translucent decoys and sentient drones', () {
    for (final (difficulty, expectedCount) in const [
      (PinballDifficulty.normal, 1),
      (PinballDifficulty.hard, 2),
      (PinballDifficulty.lunatic, 3),
    ]) {
      testWidgets(
        '${difficulty.name} spawns $expectedCount drone(s) inside the safe midfield corridor',
        (tester) async {
          final game = await loadWorld(
            tester,
            PinballWorld.neon,
            configuration: RunConfiguration(
              mode: PinballMode.arcade,
              world: PinballWorld.neon,
              difficulty: difficulty,
            ),
          );
          expect(game.danmaku.drones, hasLength(expectedCount));
          game.releaseLauncher();
          placeBall(game, Vector2(14, 24), Vector2(12, 8));
          for (var frame = 0; frame < 180; frame++) {
            game.stepEngine();
            for (final drone in game.danmaku.drones) {
              expect(
                drone.x,
                inInclusiveRange(NeonSentinelDrone.minX, NeonSentinelDrone.maxX),
              );
              expect(
                drone.y,
                inInclusiveRange(NeonSentinelDrone.minY, NeonSentinelDrone.maxY),
              );
            }
          }
          expect(
            game.danmaku.bullets
                .where((b) => b.kind == DanmakuBulletKind.neonDecoy)
                .isNotEmpty,
            isTrue,
          );
        },
      );
    }

    testWidgets('moving ball triggers drone lock-on, physical deflection, stun, score, and reboot', (
      tester,
    ) async {
      final game = await loadWorld(
        tester,
        PinballWorld.neon,
        configuration: const RunConfiguration(
          mode: PinballMode.arcade,
          world: PinballWorld.neon,
          difficulty: PinballDifficulty.hard,
        ),
      );
      game.releaseLauncher();
      final drone = game.danmaku.drones.first;

      // Nearby moving ball triggers active lock-on state.
      placeBall(game, Vector2(drone.x - 4.0, drone.y), Vector2(10, 0));
      game.stepEngine();
      expect(
        drone.state == NeonDroneState.intercept ||
            drone.state == NeonDroneState.harass,
        isTrue,
      );

      // Direct strike deflects the ball cleanly, stuns drone, and scores +5,000.
      final scoreBefore = game.hud.value.score;
      final ball = placeBall(
        game,
        Vector2(drone.x - 1.5, drone.y),
        Vector2(28, 0),
      );
      for (var frame = 0; frame < 6 && drone.state != NeonDroneState.stunned; frame++) {
        game.stepEngine();
      }
      expect(drone.state, NeonDroneState.stunned);
      expect(drone.stunRemaining, greaterThan(1.4));
      expect(game.danmaku.dronesHitCount, 1);
      expect(game.hud.value.score - scoreBefore, greaterThanOrEqualTo(5000));
      expect(ball.body.linearVelocity.length, inInclusiveRange(23.5, 48.5));

      // After 1.8s of game time the drone reboots back to patrol.
      placeBall(game, Vector2(14, 46), Vector2.zero());
      for (var frame = 0; frame < 120; frame++) {
        game.stepEngine();
      }
      expect(drone.state, NeonDroneState.patrol);
      expect(drone.stunRemaining, 0);
    });

    testWidgets('translucent holo-decoys match pinball scale and leave ball physics untouched', (
      tester,
    ) async {
      final game = await loadWorld(
        tester,
        PinballWorld.neon,
        configuration: const RunConfiguration(
          mode: PinballMode.arcade,
          world: PinballWorld.neon,
          difficulty: PinballDifficulty.lunatic,
        ),
      );
      game.releaseLauncher();
      placeBall(game, Vector2(14, 46), Vector2.zero());
      for (var frame = 0; frame < 120; frame++) {
        game.stepEngine();
      }
      final decoy = game.danmaku.bullets.firstWhere(
        (b) =>
            b.kind == DanmakuBulletKind.neonDecoy &&
            b.x > 4 &&
            b.x < 21 &&
            b.y > 42 &&
            b.y < 49,
        orElse: () => game.danmaku.bullets.firstWhere(
          (b) => b.kind == DanmakuBulletKind.neonDecoy,
        ),
      );
      expect(decoy.radius, inInclusiveRange(0.6, 0.72));
      // Place decoy and ball in open lower-center corridor (clear of walls/bumpers/drones).
      decoy.x = 14.0;
      decoy.y = 44.5;
      final ball = placeBall(game, Vector2(14.0, 44.5), Vector2(-5, 6));
      game.stepEngine();
      expect(game.danmaku.grazeCount, greaterThan(0));
      expect(ball.body.linearVelocity.x, closeTo(-5, 0.05));
      expect(ball.body.linearVelocity.y, closeTo(6, 0.05));
    });
  });

  group('Abyss Ruins giant currents and fish-egg clutches', () {
    testWidgets('lunatic twin counter-currents span full width, reverse cleanly, and preserve upward lift', (
      tester,
    ) async {
      final game = await loadWorld(
        tester,
        PinballWorld.abyss,
        configuration: const RunConfiguration(
          mode: PinballMode.arcade,
          world: PinballWorld.abyss,
          difficulty: PinballDifficulty.lunatic,
        ),
      );
      game.releaseLauncher();
      expect(game.danmaku.tidalBands, hasLength(2));
      expect(game.danmaku.hasExpandedAbyssCurrent, isTrue);

      final upper = game.danmaku.tidalBands.firstWhere((b) => b.isUpper);
      final lower = game.danmaku.tidalBands.firstWhere((b) => !b.isUpper);
      expect(upper.direction, -lower.direction);
      expect(lower.region.left, lessThan(3.0));
      expect(lower.region.right, greaterThan(23.0));

      // Ball near left edge (outside original narrow x=10..18 box) is strongly carried!
      final ball = placeBall(game, Vector2(4.2, 34.0), Vector2(0, 10));
      game.stepEngine();
      expect(ball.body.linearVelocity.x * lower.direction, greaterThan(8));

      // Strong upward shot preserves vertical lift while staying controllable.
      placeBall(game, Vector2(14, 34.0), Vector2(0, -40));
      game.stepEngine();
      expect(ball.body.linearVelocity.y, closeTo(-40, 0.05));

      // Upper band pushes in the opposite direction.
      placeBall(game, Vector2(20.0, 20.0), Vector2(0, 10));
      game.stepEngine();
      expect(ball.body.linearVelocity.x * upper.direction, greaterThan(8));

      // After 2.0s both bands invert directions simultaneously.
      final initialLowerDir = lower.direction;
      placeBall(game, Vector2(14, 46), Vector2.zero());
      for (var frame = 0; frame < 126; frame++) {
        game.stepEngine();
      }
      expect(lower.direction, -initialLowerDir);
      expect(upper.direction, -lower.direction);
    });

    testWidgets('normal abyss triggers periodic full-width swell and spawns poppable fish eggs', (
      tester,
    ) async {
      final game = await loadWorld(
        tester,
        PinballWorld.abyss,
        configuration: const RunConfiguration(
          mode: PinballMode.arcade,
          world: PinballWorld.abyss,
          difficulty: PinballDifficulty.normal,
        ),
      );
      game.releaseLauncher();
      final baseCurrent = game.world.children.whereType<AbyssCurrent>().single;
      expect(baseCurrent.isActive, isTrue);
      expect(game.danmaku.hasExpandedAbyssCurrent, isFalse);

      // Advance past warm-up (3.2s) so the giant swell and egg clutch activate.
      placeBall(game, Vector2(14, 46), Vector2.zero());
      for (var frame = 0; frame < 240; frame++) {
        game.stepEngine();
      }
      expect(game.danmaku.hasExpandedAbyssCurrent, isTrue);
      final eggs = game.danmaku.bullets
          .where((b) => b.kind == DanmakuBulletKind.abyssEgg)
          .toList();
      expect(eggs, isNotEmpty);
      expect(eggs.first.radius, inInclusiveRange(0.58, 0.72));

      // Touching an egg pops it cleanly without perturbing ball velocity.
      final egg = eggs.first;
      final beforeCount = game.danmaku.bullets.length;
      final ball = placeBall(game, Vector2(egg.x, egg.y), Vector2(2, 7));
      game.stepEngine();
      expect(game.danmaku.bullets.length, lessThan(beforeCount));
      expect(game.danmaku.grazeCount, greaterThan(0));
      expect(ball.body.linearVelocity.x, closeTo(2, 0.05));
      expect(ball.body.linearVelocity.y, closeTo(7, 0.05));
    });
  });

  group('determinism and lifecycle safety', () {
    test('controller is deterministic and resilient to non-finite steps', () {
      WorldDanmakuController runSample() {
        final c = WorldDanmakuController()
          ..configure(
            world: PinballWorld.garden,
            difficulty: PinballDifficulty.lunatic,
            bossStage: true,
            stageStep: 2,
          );
        final boss = BossEncounter()
          ..configure(
            shieldHits: 5,
            exposureSeconds: 2.5,
            attackInterval: 5.5,
          )
          ..start();
        for (var i = 0; i < 180; i++) {
          boss.update(1 / 60);
          c.updateDanmaku(
            dt: 1 / 60,
            ballActive: true,
            ballFrom: null,
            ball: null,
            boss: boss,
          );
        }
        return c;
      }

      final a = runSample();
      final b = runSample();
      expect(a.bullets.length, b.bullets.length);
      expect(a.bullets.length, greaterThan(40));
      for (var i = 0; i < a.bullets.length; i++) {
        expect(a.bullets[i].x, closeTo(b.bullets[i].x, 1e-9));
        expect(a.bullets[i].y, closeTo(b.bullets[i].y, 1e-9));
      }

      final elapsed = a.elapsed;
      final boss = BossEncounter();
      for (final dt in [0.0, -1.0, double.nan, double.infinity]) {
        a.updateDanmaku(
          dt: dt,
          ballActive: true,
          ballFrom: null,
          ball: null,
          boss: boss,
        );
      }
      expect(a.elapsed, elapsed);
    });

    testWidgets('drain and restart clear bullets and reset danmaku cleanly', (
      tester,
    ) async {
      final game = await loadWorld(
        tester,
        PinballWorld.garden,
        configuration: const RunConfiguration(
          mode: PinballMode.arcade,
          world: PinballWorld.garden,
          difficulty: PinballDifficulty.lunatic,
        ),
      );
      game.releaseLauncher();
      placeBall(game, Vector2(14, 46), Vector2.zero());
      for (var frame = 0; frame < 150; frame++) {
        game.stepEngine();
      }
      expect(game.danmaku.bullets, isNotEmpty);

      placeBall(game, Vector2(14, 62), Vector2.zero());
      game.stepEngine(stepTime: 0);
      expect(game.danmaku.bullets, isEmpty);

      game.releaseLauncher();
      placeBall(game, Vector2(14, 46), Vector2.zero());
      for (var frame = 0; frame < 120; frame++) {
        game.stepEngine();
      }
      expect(game.danmaku.bullets, isNotEmpty);

      game.restartGame();
      expect(game.danmaku.bullets, isEmpty);
      expect(game.danmaku.elapsed, 0);
    });
  });
}
