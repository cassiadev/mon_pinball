import 'dart:ui' show Color;

import 'package:flame_forge2d/flame_forge2d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mon_pinball/boss_encounter.dart';
import 'package:mon_pinball/pinball_game.dart';
import 'package:mon_pinball/pinball_progress.dart';
import 'package:mon_pinball/world_danmaku.dart';
import 'package:mon_pinball/world_devices.dart';
import 'package:mon_pinball/world_obstacles.dart';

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

    for (final (difficulty, expectLegacyPetals) in const [
      (PinballDifficulty.easy, true),
      (PinballDifficulty.normal, false),
    ]) {
      testWidgets(
        'garden ${difficulty.name} ${expectLegacyPetals ? 'keeps' : 'skips'} legacy BossEncounter petal generation',
        (tester) async {
          final game = await loadWorld(
            tester,
            PinballWorld.garden,
            configuration: RunConfiguration(
              mode: PinballMode.arcade,
              world: PinballWorld.garden,
              difficulty: difficulty,
            ),
          );
          game.releaseLauncher();
          placeBall(game, Vector2(14, 46), Vector2.zero());
          for (var frame = 0; frame < 720; frame++) {
            game.stepEngine();
          }
          expect(game.boss.petals.isNotEmpty, expectLegacyPetals);
          expect(game.danmaku.bullets.isNotEmpty, !expectLegacyPetals);
        },
      );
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
    testWidgets(
      'lotus scoop hold keeps garden danmaku and magic circle active without flickering',
      (tester) async {
        final game = await loadWorld(
          tester,
          PinballWorld.garden,
          configuration: const RunConfiguration(
            mode: PinballMode.stage,
            stageIndex: 1,
            difficulty: PinballDifficulty.hard,
          ),
        );
        final lotus = game.world.children.whereType<GardenLotusScoop>().single;
        game.releaseLauncher();
        placeBall(game, Vector2(14, 46), Vector2.zero());
        for (var frame = 0; frame < 90; frame++) {
          game.stepEngine();
        }
        expect(game.danmaku.magicCircleAlpha, greaterThan(0.85));

        placeBall(game, Vector2(14, 28.1), Vector2(0, 10));
        game.stepEngine();
        expect(lotus.isHolding, isTrue);
        final elapsedAtCatch = game.danmaku.elapsed;
        for (var frame = 0; frame < 14; frame++) {
          game.stepEngine();
          expect(lotus.isHolding, isTrue);
          expect(game.danmaku.magicCircleAlpha, greaterThan(0.85));
        }
        expect(game.danmaku.elapsed, greaterThan(elapsedAtCatch + 0.15));
      },
    );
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
              // Drones stay clear of the rotating electrode and moon bumper.
              expect(
                Vector2(drone.x, drone.y).distanceTo(NeonElectrode.electrodeCenter),
                greaterThan(NeonElectrode.halfLength + NeonSentinelDrone.radius * 0.9),
              );
              expect(
                Vector2(drone.x, drone.y).distanceTo(Vector2(14.0, 36.8)),
                greaterThan(2.5 + NeonSentinelDrone.radius * 0.9),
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

    testWidgets(
      'high-speed head-on shot reflects off a drone instead of tunneling through',
      (tester) async {
        final game = await loadWorld(
          tester,
          PinballWorld.neon,
          configuration: const RunConfiguration(
            mode: PinballMode.arcade,
            world: PinballWorld.neon,
            difficulty: PinballDifficulty.normal,
          ),
        );
        game.releaseLauncher();
        final drone = game.danmaku.drones.first;
        // Start just left of hitReach and fire at 90 u/s (1.5 u/frame) so the
        // swept segment passes directly across the drone's center in one step.
        final ball = placeBall(
          game,
          Vector2(drone.x - 1.9, drone.y),
          Vector2(90, 0),
        );
        game.stepEngine();
        expect(drone.state, NeonDroneState.stunned);
        expect(ball.body.linearVelocity.x, lessThan(0));
      },
    );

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

      // Direct strike deflects the ball laterally/downward, stuns drone,
      // awards +1,500 bonus without inflating combo, and reboots after 1.8s.
      final scoreBefore = game.hud.value.score;
      final comboBefore = game.hud.value.combo;
      final ball = placeBall(
        game,
        Vector2(drone.x - 1.4, drone.y - 0.6),
        Vector2(18, 12),
      );
      for (var frame = 0; frame < 6 && drone.state != NeonDroneState.stunned; frame++) {
        game.stepEngine();
      }
      expect(drone.state, NeonDroneState.stunned);
      expect(drone.stunRemaining, greaterThan(1.4));
      expect(game.danmaku.dronesHitCount, 1);
      expect(game.hud.value.score - scoreBefore, greaterThanOrEqualTo(1500));
      expect(game.hud.value.combo, comboBefore);
      expect(ball.body.linearVelocity.y, greaterThanOrEqualTo(3.5));
      expect(ball.body.linearVelocity.length, inInclusiveRange(13.5, 29.0));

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

    testWidgets(
      'normal abyss swell stays phase-locked with base current after plunger delay and hard/3-1 scale cleanly',
      (tester) async {
        final game = await loadWorld(
          tester,
          PinballWorld.abyss,
          configuration: const RunConfiguration(
            mode: PinballMode.arcade,
            world: PinballWorld.abyss,
            difficulty: PinballDifficulty.normal,
          ),
        );
        final baseCurrent = game.world.children.whereType<AbyssCurrent>().single;
        // Wait 1.5s on the plunger before launching so baseCurrent._elapsed leads danmaku.elapsed.
        for (var frame = 0; frame < 90; frame++) {
          game.stepEngine();
        }
        game.releaseLauncher();
        placeBall(game, Vector2(14, 46), Vector2.zero());
        for (var frame = 0; frame < 230; frame++) {
          game.stepEngine();
        }
        expect(game.danmaku.hasExpandedAbyssCurrent, isTrue);
        final expectedDir = (baseCurrent.elapsed / 3).floor().isEven ? 1.0 : -1.0;
        expect(game.danmaku.tidalBands.single.direction, expectedDir);

        // Drain while swell is active: warning clears immediately and intensity fades smoothly.
        final intensityBeforeDrain = game.danmaku.expandedAbyssCurrentIntensity;
        placeBall(game, Vector2(14, 62), Vector2.zero());
        game.stepEngine(stepTime: 0);
        expect(game.danmaku.tidalBands.single.warning, isFalse);
        expect(game.danmaku.expandedAbyssCurrentIntensity, intensityBeforeDrain);
        for (var frame = 0; frame < 30; frame++) {
          game.stepEngine();
        }
        expect(game.danmaku.expandedAbyssCurrentIntensity, lessThan(0.05));

        // Verify Hard/Lunatic hints and intro stage 3-1 mitigation.
        final hardIntro = WorldDanmakuController()
          ..configure(
            world: PinballWorld.abyss,
            difficulty: PinballDifficulty.hard,
            bossStage: false,
            stageStep: 0,
          );
        expect(hardIntro.tidalBands, hasLength(1));
        expect(hardIntro.tidalBands.single.intensity, 0);

        final hardStage2 = WorldDanmakuController()
          ..configure(
            world: PinballWorld.abyss,
            difficulty: PinballDifficulty.hard,
            bossStage: false,
            stageStep: 1,
          );
        expect(hardStage2.tidalBands, hasLength(2));
        expect(hardStage2.hasExpandedAbyssCurrent, isTrue);

        // Hard 3-2 upper counter-current pulses on around 2.2..5.6s and recedes after.
        final dummyBoss = BossEncounter()..visible = false;
        final upper = hardStage2.tidalBands.firstWhere((b) => b.isUpper);
        final lower = hardStage2.tidalBands.firstWhere((b) => !b.isUpper);
        expect(upper.intensity, 0);
        for (var frame = 0; frame < 240; frame++) {
          hardStage2.updateDanmaku(
            dt: 1 / 60,
            ballActive: true,
            ballFrom: null,
            ball: null,
            boss: dummyBoss,
          );
        }
        expect(upper.intensity, greaterThan(0.8));
        expect(upper.direction, -lower.direction);
        for (var frame = 0; frame < 150; frame++) {
          hardStage2.updateDanmaku(
            dt: 1 / 60,
            ballActive: true,
            ballFrom: null,
            ball: null,
            boss: dummyBoss,
          );
        }
        expect(upper.intensity, lessThan(0.25));
      },
    );

    testWidgets(
      'abyss tidal band entry cooldown prevents repeated entry impulses on border bounces',
      (tester) async {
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
        final lower = game.danmaku.tidalBands.firstWhere((b) => !b.isUpper);
        // First entry applies entryImpulse (~9.5) + acceleration.
        final ball = placeBall(game, Vector2(14, 34.0), Vector2(0, 10));
        game.stepEngine();
        final firstPush = ball.body.linearVelocity.x.abs();
        expect(firstPush, greaterThan(8));
        expect(lower.entryCooldown, greaterThan(0.2));

        // Immediately leave and re-enter within 0.25s: only acceleration applies, no second entry spike.
        placeBall(game, Vector2(14, 46.0), Vector2.zero());
        game.stepEngine();
        placeBall(game, Vector2(14, 34.0), Vector2(0, 10));
        game.stepEngine();
        final secondPush = ball.body.linearVelocity.x.abs();
        expect(secondPush, lessThan(firstPush * 0.5));
      },
    );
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

    testWidgets('drain lets live bullets fall off naturally without new spawns while restart resets immediately', (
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

      // Returning to plunger stops new spawns without evaporating live bullets.
      placeBall(game, Vector2(14, 62), Vector2.zero());
      game.stepEngine(stepTime: 0);
      final countAtDrain = game.danmaku.bullets.length;
      expect(countAtDrain, greaterThan(0));
      expect(game.danmaku.bullets.every((b) => b.fallingOut), isTrue);
      final avgYBefore =
          game.danmaku.bullets.fold<double>(0, (sum, b) => sum + b.y) /
          countAtDrain;

      // After 1 second on the plunger, bullets are still falling downward
      // rather than evaporating mid-air, and no extra bullets have spawned.
      for (var frame = 0; frame < 60; frame++) {
        game.stepEngine();
      }
      expect(game.danmaku.bullets, isNotEmpty);
      expect(game.danmaku.bullets.length, lessThanOrEqualTo(countAtDrain));
      final avgYAfter =
          game.danmaku.bullets.fold<double>(0, (sum, b) => sum + b.y) /
          game.danmaku.bullets.length;
      expect(avgYAfter, greaterThan(avgYBefore + 3.0));

      // Within a few seconds every remaining bullet naturally exits below the board.
      for (var frame = 0; frame < 300; frame++) {
        game.stepEngine();
      }
      expect(game.danmaku.bullets, isEmpty);

      game.releaseLauncher();
      placeBall(game, Vector2(14, 46), Vector2.zero());
      for (var frame = 0; frame < 120; frame++) {
        game.stepEngine();
      }
      expect(game.danmaku.bullets, isNotEmpty);

      // Explicit restart performs a clean immediate reset.
      game.restartGame();
      expect(game.danmaku.bullets, isEmpty);
      expect(game.danmaku.elapsed, 0);
    });

    test('releaseForBallReset lets neon and abyss bullets fall off naturally without new spawns', () {
      for (final world in const [PinballWorld.neon, PinballWorld.abyss]) {
        final controller = WorldDanmakuController()
          ..configure(
            world: world,
            difficulty: PinballDifficulty.lunatic,
            bossStage: true,
            stageStep: 2,
          );
        final boss = BossEncounter()
          ..configure(
            shieldHits: 4,
            exposureSeconds: 3,
            attackInterval: 5.5,
            pattern: world == PinballWorld.neon
                ? BossPattern.neon
                : BossPattern.abyss,
          )
          ..start();
        for (var i = 0; i < 240; i++) {
          boss.update(1 / 60);
          controller.updateDanmaku(
            dt: 1 / 60,
            ballActive: true,
            ballFrom: null,
            ball: null,
            boss: boss,
          );
        }
        final beforeCount = controller.bullets.length;
        expect(beforeCount, greaterThan(0), reason: 'world=$world');

        controller.releaseForBallReset();
        expect(controller.bullets.length, beforeCount, reason: 'world=$world');
        expect(
          controller.bullets.every((b) => b.fallingOut),
          isTrue,
          reason: 'world=$world',
        );

        for (var i = 0; i < 360; i++) {
          controller.updateDanmaku(
            dt: 1 / 60,
            ballActive: false,
            ballFrom: null,
            ball: null,
            boss: boss,
          );
          expect(
            controller.bullets.length,
            lessThanOrEqualTo(beforeCount),
            reason: 'no new spawns while falling out in $world',
          );
        }
        expect(
          controller.bullets,
          isEmpty,
          reason: 'all bullets in $world should clear off bottom within 6s',
        );
      }
    });

    test('releaseForBallReset preserves remaining fade-out for already-fading bullets', () {
      final controller = WorldDanmakuController()
        ..configure(
          world: PinballWorld.garden,
          difficulty: PinballDifficulty.normal,
          bossStage: true,
          stageStep: 2,
        );
      final boss = BossEncounter()
        ..configure(shieldHits: 3, exposureSeconds: 5, attackInterval: 9)
        ..start();
      for (var i = 0; i < 60; i++) {
        boss.update(1 / 60);
        controller.updateDanmaku(
          dt: 1 / 60,
          ballActive: true,
          ballFrom: null,
          ball: null,
          boss: boss,
        );
      }
      expect(controller.bullets, hasLength(greaterThan(2)));
      final fading = controller.bullets.first;
      final fresh = controller.bullets.last;
      fading.age = fading.maxAge - 0.25;
      final fadingMaxAge = fading.maxAge;

      controller.releaseForBallReset();
      expect(fading.fallingOut, isTrue);
      expect(fading.maxAge, fadingMaxAge);
      expect(fresh.fallingOut, isTrue);
      expect(fresh.maxAge, greaterThanOrEqualTo(fresh.age + 12.0));
    });

    test('neon and abyss bosses fire dedicated boss-only danmaku without decoy/egg cap eviction', () {
      for (final (world, bossKind, stageKind) in const [
        (
          PinballWorld.neon,
          DanmakuBulletKind.neonLaser,
          DanmakuBulletKind.neonDecoy,
        ),
        (
          PinballWorld.abyss,
          DanmakuBulletKind.abyssPearl,
          DanmakuBulletKind.abyssEgg,
        ),
      ]) {
        final bossController = WorldDanmakuController()
          ..configure(
            world: world,
            difficulty: PinballDifficulty.normal,
            bossStage: true,
            stageStep: 2,
          );
        final stageController = WorldDanmakuController()
          ..configure(
            world: world,
            difficulty: PinballDifficulty.hard,
            bossStage: false,
            stageStep: 0,
          );
        final boss = BossEncounter()
          ..configure(
            shieldHits: 4,
            exposureSeconds: 3,
            attackInterval: 5.5,
            pattern: world == PinballWorld.neon
                ? BossPattern.neon
                : BossPattern.abyss,
          )
          ..start();
        for (var i = 0; i < 360; i++) {
          boss.update(1 / 60);
          bossController.updateDanmaku(
            dt: 1 / 60,
            ballActive: true,
            ballFrom: null,
            ball: null,
            boss: boss,
          );
          stageController.updateDanmaku(
            dt: 1 / 60,
            ballActive: true,
            ballFrom: null,
            ball: null,
            boss: boss..visible = false,
          );
          boss.visible = true;
        }
        expect(
          bossController.bullets.any((b) => b.kind == bossKind),
          isTrue,
          reason: '${world.name} boss should retain live ${bossKind.name}.',
        );
        expect(
          bossController.bullets.any((b) => b.kind == stageKind),
          isTrue,
          reason: '${world.name} boss should also emit ${stageKind.name}.',
        );
        expect(
          stageController.bullets.any((b) => b.kind == bossKind),
          isFalse,
          reason: 'Non-boss ${world.name} stage should not fire ${bossKind.name}.',
        );

        // Shield break triggers Spell Break cancellation on Neon and Abyss too.
        for (var hit = 0; hit < boss.requiredShieldHits; hit++) {
          boss.chargeShield();
        }
        bossController.updateDanmaku(
          dt: 1 / 60,
          ballActive: true,
          ballFrom: null,
          ball: null,
          boss: boss,
        );
        expect(bossController.bullets, isEmpty);
        expect(bossController.sparks, isNotEmpty);
        expect(bossController.spellBreakFlash, closeTo(1.0, 1e-6));
        expect(
          bossController.sparks.any((s) => s.isStar),
          isTrue,
          reason: '${world.name} Spell Break should burst star shards.',
        );
        expect(
          bossController.sparks.any((s) => s.isRing),
          isTrue,
          reason: '${world.name} Spell Break should pop local shatter rings.',
        );
        // Shockwave flash also decays cleanly even while waiting on the plunger.
        for (var i = 0; i < 45; i++) {
          bossController.updateDanmaku(
            dt: 1 / 60,
            ballActive: false,
            ballFrom: null,
            ball: null,
            boss: boss,
          );
        }
        expect(bossController.spellBreakFlash, 0);
      }
    });

    test('shield break still plays boss Spell Break starburst when zero bullets are live', () {
      final controller = WorldDanmakuController()
        ..configure(
          world: PinballWorld.neon,
          difficulty: PinballDifficulty.normal,
          bossStage: true,
          stageStep: 2,
        );
      final boss = BossEncounter()
        ..configure(
          shieldHits: 3,
          exposureSeconds: 5,
          attackInterval: 9,
          pattern: BossPattern.neon,
        )
        ..start();
      expect(controller.bullets, isEmpty);

      for (var hit = 0; hit < boss.requiredShieldHits; hit++) {
        boss.chargeShield();
      }
      controller.updateDanmaku(
        dt: 1 / 60,
        ballActive: true,
        ballFrom: null,
        ball: null,
        boss: boss,
      );
      expect(controller.spellBreakFlash, closeTo(1.0, 1e-6));
      expect(controller.spellBreakDefeated, isFalse);
      expect(controller.sparks.where((s) => s.isStar), hasLength(12));
    });

    testWidgets(
      'arcade boss defeat triggers defeated Spell Break once without double-firing on the next frame',
      (tester) async {
        final game = await loadWorld(
          tester,
          PinballWorld.garden,
          configuration: const RunConfiguration(
            mode: PinballMode.arcade,
            world: PinballWorld.garden,
            difficulty: PinballDifficulty.normal,
          ),
        );
        game.releaseLauncher();
        for (var hit = 0; hit < game.boss.requiredShieldHits; hit++) {
          game.boss.chargeShield();
        }
        // Wear boss down until one weak-point strike remains.
        while (game.boss.health > game.boss.hitDamage) {
          game.boss.takeHit(
            game.boss.position,
            game.boss.position + Vector2(5, 0),
          );
          game.boss.takeHit(
            game.boss.position + Vector2(5, 0),
            game.boss.position + Vector2(6, 0),
          );
        }
        // Let any exposure-break flash decay before delivering the finishing blow.
        for (var frame = 0; frame < 40; frame++) {
          game.stepEngine();
        }
        expect(game.danmaku.spellBreakFlash, 0);

        placeBall(game, game.boss.position + Vector2(4, 0), Vector2(-120, 0));
        for (var frame = 0; frame < 6 && !game.boss.defeated; frame++) {
          game.stepEngine();
        }
        expect(game.boss.defeated, isTrue);
        expect(game.danmaku.spellBreakDefeated, isTrue);
        expect(game.danmaku.spellBreakFlash, closeTo(1.0, 1e-6));

        // Next frame must decay the flash instead of double-triggering Spell Break.
        final flashAtDefeat = game.danmaku.spellBreakFlash;
        game.stepEngine();
        expect(game.danmaku.spellBreakFlash, lessThan(flashAtDefeat));
      },
    );

    test('entering boss attack phase fires a signature barrage across all three worlds', () {
      for (final (world, pattern) in const [
        (PinballWorld.garden, BossPattern.garden),
        (PinballWorld.neon, BossPattern.neon),
        (PinballWorld.abyss, BossPattern.abyss),
      ]) {
        final controller = WorldDanmakuController()
          ..configure(
            world: world,
            difficulty: PinballDifficulty.hard,
            bossStage: true,
            stageStep: 2,
          );
        final boss = BossEncounter()
          ..configure(
            shieldHits: 4,
            exposureSeconds: 3,
            attackInterval: 5.5,
            pattern: pattern,
          )
          ..start();
        var sawAttackTransition = false;
        var bulletJump = 0;
        for (var i = 0; i < 360; i++) {
          final wasAttacking = boss.shieldState == BossShieldState.attacking;
          final beforeBullets = controller.bullets.length;
          final beforeSparks = controller.sparks.length;
          boss.update(1 / 60);
          controller.updateDanmaku(
            dt: 1 / 60,
            ballActive: true,
            ballFrom: null,
            ball: null,
            boss: boss,
          );
          if (!wasAttacking && boss.shieldState == BossShieldState.attacking) {
            sawAttackTransition = true;
            bulletJump = controller.bullets.length - beforeBullets;
            expect(controller.sparks.length, greaterThan(beforeSparks));
            break;
          }
        }
        expect(sawAttackTransition, isTrue);
        expect(
          bulletJump,
          greaterThanOrEqualTo(10),
          reason: '${world.name} attack signature should burst projectiles.',
        );
      }
    });

    testWidgets(
      'advancing across all 9 stages activates every required obstacle without omissions',
      (tester) async {
        final game = await loadWorld(
          tester,
          PinballWorld.garden,
          configuration: const RunConfiguration(
            mode: PinballMode.stage,
            stageIndex: 0,
            difficulty: PinballDifficulty.normal,
          ),
        );
        for (var stage = 0; stage < pinballStages.length; stage++) {
          final def = pinballStages[stage];
          expect(game.configuration!.stageIndex, stage);
          expect(game.currentWorld, def.world);
          expect(game.danmaku.world, def.world);

          // Shared obstacles: 3 slingshots, 4 targets, 3 jewels, 1 moon, 2 posts (except abyss).
          expect(game.world.children.whereType<Slingshot>(), hasLength(3));
          expect(game.world.children.whereType<DropTarget>(), hasLength(4));
          final bumpers = game.world.children.whereType<Bumper>().toList();
          expect(
            bumpers.where((b) => b.style == BumperStyle.jewel && b.body.isActive),
            hasLength(3),
          );
          expect(
            bumpers.where((b) => b.style == BumperStyle.moon && b.body.isActive),
            hasLength(1),
          );
          expect(
            bumpers.where((b) => b.style == BumperStyle.post && b.body.isActive),
            hasLength(def.world == PinballWorld.abyss ? 0 : 2),
          );

          // World-specific primary & secondary devices.
          final flaps = game.world.children.whereType<GardenPetalFlap>();
          final lotus = game.world.children.whereType<GardenLotusScoop>().single;
          final electrode = game.world.children.whereType<NeonElectrode>().single;
          final rail = game.world.children.whereType<NeonBoostRail>().single;
          final sluices = game.world.children.whereType<AbyssSluice>();
          final current = game.world.children.whereType<AbyssCurrent>().single;

          expect(flaps.every((f) => f.body.isActive), def.world == PinballWorld.garden);
          expect(lotus.isActive, def.world == PinballWorld.garden && stage % 3 != 0);
          expect(electrode.body.isActive, def.world == PinballWorld.neon);
          expect(rail.isActive, def.world == PinballWorld.neon && stage % 3 != 0);
          expect(sluices.every((s) => s.body.isActive), def.world == PinballWorld.abyss);
          expect(current.isActive, def.world == PinballWorld.abyss && stage % 3 != 0);
          expect(game.boss.visible, def.goal == StageGoal.boss);
          expect(
            game.world.children.whereType<EncounterLaneGate>().length,
            greaterThanOrEqualTo(def.world == PinballWorld.garden ? 1 : 2),
          );

          if (stage < pinballStages.length - 1) {
            // Clear current stage cleanly and advance to the next.
            game.releaseLauncher();
            switch (def.goal) {
              case StageGoal.score:
                game.addScore(15000, Vector2(14, 22), const Color(0xFFFFFFFF), 'test');
              case StageGoal.combo:
                for (var i = 0; i < def.target; i++) {
                  game.addScore(100, Vector2(14, 22), const Color(0xFFFFFFFF), 'test');
                }
              case StageGoal.bloom:
                for (final id in ['jewel-left', 'jewel-right', 'jewel-center']) {
                  game.addScore(100, Vector2(14, 22), const Color(0xFFFFFFFF), 'test', hitId: id);
                }
                placeBall(game, Vector2(14, 4), Vector2.zero());
              case StageGoal.targets:
                for (final id in ['target-0', 'target-1', 'target-2', 'target-3']) {
                  game.addScore(100, Vector2(14, 22), const Color(0xFFFFFFFF), 'test', hitId: id);
                }
                placeBall(game, Vector2(14, 4), Vector2.zero());
              case StageGoal.boss:
                for (var i = 0; i < game.boss.requiredShieldHits; i++) {
                  game.boss.chargeShield();
                }
                while (!game.boss.defeated) {
                  placeBall(game, game.boss.position + Vector2(5, 0), Vector2.zero());
                  game.stepEngine(stepTime: 0);
                  placeBall(game, game.boss.position, Vector2.zero());
                  game.stepEngine(stepTime: 0);
                }
            }
            game.stepEngine(stepTime: 0);
            expect(game.stageCleared, isTrue, reason: 'Stage ${def.number} should clear.');
            game.advanceStage();
            await tester.pump();
            game.stepEngine(stepTime: 0);
          }
        }
      },
    );
  });
}
