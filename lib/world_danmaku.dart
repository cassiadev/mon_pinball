import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame_forge2d/flame_forge2d.dart';
import 'package:flutter/painting.dart';

import 'boss_encounter.dart';
import 'moonlit_table.dart';
import 'pinball_game.dart';
import 'pinball_progress.dart';
import 'pinball_style.dart';

enum DanmakuBulletKind {
  gardenPetal,
  gardenOrb,
  neonDecoy,
  neonLaser,
  abyssEgg,
  abyssPearl,
}

enum NeonDroneState { patrol, intercept, harass, stunned }

class DanmakuBullet {
  DanmakuBullet({
    required this.kind,
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.angle,
    required this.radius,
    required this.maxAge,
    this.angularCurve = 0,
    this.radialPulse = 0,
    this.wobblePhase = 0,
    this.palette = 0,
  });

  final DanmakuBulletKind kind;
  double x;
  double y;
  double vx;
  double vy;
  double angle;
  final double radius;
  double maxAge;
  final double angularCurve;
  final double radialPulse;
  final double wobblePhase;
  final int palette;
  double age = 0;
  bool grazed = false;
  double grazeFlash = 0;
  bool dissipating = false;
}

class NeonSentinelDrone {
  NeonSentinelDrone({
    required this.id,
    required this.x,
    required this.y,
    required this.anchorX,
    required this.anchorY,
    required this.orbitPhase,
  });

  static const double radius = 1.02;
  static const double minX = 3.8;
  static const double maxX = 21.2;
  static const double minY = 15.5;
  static const double maxY = 39.2;

  final int id;
  double x;
  double y;
  double vx = 0;
  double vy = 0;
  double anchorX;
  double anchorY;
  double orbitPhase;
  double lookAngle = math.pi / 2;
  NeonDroneState state = NeonDroneState.patrol;
  double fireCooldown = 1.6;
  double stunRemaining = 0;
  double hitCooldown = 0;
  double flash = 0;
}

class AbyssTidalBand {
  AbyssTidalBand({
    required this.region,
    required this.direction,
    required this.period,
    required this.maxAscendingSpeed,
    required this.maxDescendingSpeed,
    required this.accelerationScale,
    required this.intensity,
    required this.isUpper,
  });

  final Rect region;
  double direction;
  final double period;
  final double maxAscendingSpeed;
  final double maxDescendingSpeed;
  final double accelerationScale;
  double intensity;
  final bool isUpper;
  bool warning = false;
  double cycleRemaining = 1;
  double surgeFlash = 0;
  double entryCooldown = 0;
  bool ballInside = false;
  Offset? splashPosition;
  double splashDirection = 1;

  bool get isActive => intensity > 0.05;
  Rect get hitRegion => region.inflate(PinballBall.radius * 0.5);
}

class DanmakuSpark {
  DanmakuSpark({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.color,
    required this.radius,
    required this.maxAge,
    this.isRing = false,
  });

  double x;
  double y;
  double vx;
  double vy;
  final Color color;
  final double radius;
  final double maxAge;
  final bool isRing;
  double age = 0;
}

class _PendingEggSpawn {
  _PendingEggSpawn({
    required this.delay,
    required this.originX,
    required this.originY,
    required this.driftX,
    required this.palette,
  });

  double delay;
  final double originX;
  final double originY;
  final double driftX;
  final int palette;
}

/// Deterministic three-world danmaku, autonomous drone, and abyssal tide engine.
///
/// Easy difficulty (`danmakuTier == 0`) stays completely inactive so baseline
/// gameplay and balance remain untouched. On Normal, Hard, and Lunatic:
/// - Moonlit Garden blooms Touhou-style concentric petal and moon-orb rings.
/// - Neon City rains translucent pinball-lookalike holo-decoys and dispatches
///   autonomous patrolling/intercepting sentinel drones.
/// - Abyss Ruins expands massive full-width currents (up to twin counter-flows)
///   and spawns clutches of translucent fish eggs that drift with the tide.
class WorldDanmakuController {
  static const int maxGardenBullets = 360;
  static const int maxNeonBullets = 160;
  static const int maxAbyssBullets = 180;
  static const int maxSparks = 110;
  static const double _whiteGrazeRadius = 1.65;
  static const double _eggPopPadding = 0.38;
  static const double _plungeDragThreshold = 18.0;
  static const double _plungeDragRate = 4.0;
  static const double _entryPlungeDamping = 0.3;

  static const _neonVirtualBumpers = [
    (8.6, 13.6, 2.2),
    (19.2, 15.6, 2.2),
    (14.0, 20.5, 2.2),
    (9.0, 24.4, 1.25),
    (19.0, 24.4, 1.25),
    (14.0, 36.8, 2.5),
  ];

  // Obstacles Neon sentinel drones steer clear of so they never overlap
  // bumpers, the rotating electrode, upper slingshot, or lower targets.
  static const _neonDroneAvoidCircles = [
    (8.6, 13.6, 2.2),
    (19.2, 15.6, 2.2),
    (14.0, 20.5, 2.2),
    (9.0, 24.4, 1.25),
    (19.0, 24.4, 1.25),
    (14.0, 36.8, 2.5),
    (14.0, 28.8, 3.6), // NeonElectrode rotating arms
    (4.7, 21.4, 1.95), // Upper-left slingshot
    (5.25, 39.3, 1.45), // target-0
    (9.9, 40.85, 1.45), // target-1
    (18.1, 40.85, 1.45), // target-2
    (22.75, 39.3, 1.45), // target-3
  ];

  static const _neonRailStart = (21.5, 36.2);
  static const _neonRailEnd = (19.1, 32.6);
  static const double _neonRailAvoidRadius = 0.95;

  static const _abyssVirtualBumpers = [
    (8.2, 15.0, 2.2),
    (19.8, 15.0, 2.2),
    (14.0, 22.2, 2.2),
    (10.5, 36.8, 2.0),
  ];

  PinballWorld _world = PinballWorld.garden;
  PinballDifficulty _difficulty = PinballDifficulty.easy;
  bool _bossStage = false;
  int _stageStep = 0;

  double _elapsed = 0;
  double _swellElapsed = 0;
  double _waveCooldown = 0.65;
  double _bossWaveCooldown = 1.6;
  int _waveIndex = 0;
  int _bossWaveIndex = 0;
  int _rngState = 0x5A17C3E9;
  int _grazeCount = 0;
  int _dronesHitCount = 0;
  bool _wasBossExposed = false;
  bool _wasBossDefeated = false;
  bool _wasBossAttacking = false;
  double _magicCircleAlpha = 0;
  double _bossAuraAlpha = 0;
  Vector2 _lastEmitterOrigin = Vector2(14, 10.5);

  final List<DanmakuBullet> _bullets = [];
  final List<NeonSentinelDrone> _drones = [];
  final List<AbyssTidalBand> _tidalBands = [];
  final List<DanmakuSpark> _sparks = [];
  final List<_PendingEggSpawn> _pendingEggs = [];

  PinballWorld get world => _world;
  PinballDifficulty get difficulty => _difficulty;
  bool get isEnabled => _difficulty.hasDanmaku;
  double get elapsed => _elapsed;
  double get magicCircleAlpha => _magicCircleAlpha;
  double get bossAuraAlpha => _bossAuraAlpha;
  bool get isBossStage => _bossStage;
  Vector2 get emitterOrigin => _lastEmitterOrigin.clone();
  int get grazeCount => _grazeCount;
  int get dronesHitCount => _dronesHitCount;
  List<DanmakuBullet> get bullets => List.unmodifiable(_bullets);
  List<NeonSentinelDrone> get drones => List.unmodifiable(_drones);
  List<AbyssTidalBand> get tidalBands => List.unmodifiable(_tidalBands);
  List<DanmakuSpark> get sparks => List.unmodifiable(_sparks);

  /// Current opacity/strength (`0..1`) of the expanded lower abyssal tidal
  /// band, used to smoothly crossfade with the central [AbyssCurrent].
  double get expandedAbyssCurrentIntensity {
    if (!isEnabled || _world != PinballWorld.abyss) return 0;
    var maxIntensity = 0.0;
    for (final band in _tidalBands) {
      if (!band.isUpper && band.intensity > maxIntensity) {
        maxIntensity = band.intensity;
      }
    }
    return maxIntensity;
  }

  /// True while an expanded full-width abyssal current actively carries the
  /// central band, so the base box current yields instead of double-pushing.
  bool get hasExpandedAbyssCurrent => expandedAbyssCurrentIntensity > 0.35;

  void configure({
    required PinballWorld world,
    required PinballDifficulty difficulty,
    required bool bossStage,
    required int stageStep,
  }) {
    _world = world;
    _difficulty = difficulty;
    _bossStage = bossStage;
    _stageStep = stageStep.clamp(0, 2);
    resetDanmaku();
  }

  void resetDanmaku() {
    _elapsed = 0;
    _swellElapsed = 0;
    _waveCooldown = switch (_world) {
      PinballWorld.garden => 0.4,
      PinballWorld.neon => 0.55,
      PinballWorld.abyss => 0.45,
    };
    _bossWaveCooldown = 1.4;
    _waveIndex = 0;
    _bossWaveIndex = 0;
    _rngState =
        0x5A17C3E9 ^
        (_world.index * 0x1F3D5B79) ^
        (_difficulty.index * 0x09E3779B) ^
        (_stageStep * 0x45D9F3B);
    if (_rngState == 0) _rngState = 0x5A17C3E9;
    _grazeCount = 0;
    _dronesHitCount = 0;
    _wasBossExposed = false;
    _wasBossDefeated = false;
    _wasBossAttacking = false;
    _magicCircleAlpha = 0;
    _bossAuraAlpha = 0;
    _lastEmitterOrigin = Vector2(14, _bossStage ? 8.6 : 10.5);
    _bullets.clear();
    _drones.clear();
    _tidalBands.clear();
    _sparks.clear();
    _pendingEggs.clear();
    if (!isEnabled) return;
    if (_world == PinballWorld.neon) {
      _initializeNeonDrones();
    } else if (_world == PinballWorld.abyss) {
      _initializeAbyssTidalBands();
    }
  }

  /// Gracefully scatters and fades live projectiles when the ball drains or
  /// returns to the starting plunger instead of popping them out abruptly.
  void scatterForBallReset() {
    _pendingEggs.clear();
    _swellElapsed = 0;
    _waveCooldown = switch (_world) {
      PinballWorld.garden => 0.45,
      PinballWorld.neon => 0.6,
      PinballWorld.abyss => 0.5,
    };
    _bossWaveCooldown = 1.45;
    _wasBossExposed = false;
    _wasBossAttacking = false;

    for (final b in _bullets) {
      if (b.dissipating) continue;
      b.dissipating = true;
      final fadeLife = 0.72 + _sampleUnit() * 0.42;
      b.maxAge = math.min(b.maxAge, b.age + fadeLife);
      switch (b.kind) {
        case DanmakuBulletKind.gardenPetal:
        case DanmakuBulletKind.gardenOrb:
          final dx = b.x - _lastEmitterOrigin.x;
          final dy = b.y - _lastEmitterOrigin.y;
          final dist = math.sqrt(dx * dx + dy * dy);
          final nx = dist > 0.1 ? dx / dist : (_sampleUnit() - 0.5);
          final ny = dist > 0.1 ? dy / dist : 1.0;
          b.vx = b.vx * 0.65 + nx * (2.6 + _sampleUnit() * 2.4);
          b.vy = b.vy * 0.65 + ny * (2.6 + _sampleUnit() * 2.4);
        case DanmakuBulletKind.neonDecoy:
        case DanmakuBulletKind.neonLaser:
          b.vx = b.vx * 0.55 + (_sampleUnit() - 0.5) * 5.0;
          b.vy = b.vy * 0.35 - 1.2 + (_sampleUnit() - 0.5) * 3.0;
        case DanmakuBulletKind.abyssEgg:
        case DanmakuBulletKind.abyssPearl:
          b.vx = b.vx * 0.5 + (_sampleUnit() - 0.5) * 3.8;
          b.vy = -2.2 - _sampleUnit() * 2.6;
      }
    }

    for (final band in _tidalBands) {
      band.warning = false;
      band.entryCooldown = 0;
      band.ballInside = false;
      band.splashPosition = null;
    }
    if (_world == PinballWorld.neon && isEnabled) {
      _initializeNeonDrones();
    }
  }

  /// Shatters all live bullets into celebratory burst sparks (Touhou Spell Break).
  void triggerSpellBreak({Color? accent}) {
    if (_bullets.isEmpty && _pendingEggs.isEmpty) return;
    final stride = math.max(1, (_bullets.length / 36).ceil());
    for (var i = 0; i < _bullets.length; i += stride) {
      final b = _bullets[i];
      final angle = _sampleUnit() * math.pi * 2;
      final speed = 3.5 + _sampleUnit() * 6.5;
      _addSpark(
        DanmakuSpark(
          x: b.x,
          y: b.y,
          vx: math.cos(angle) * speed,
          vy: math.sin(angle) * speed,
          color: accent ?? _selectBulletSparkColor(b),
          radius: 0.24 + _sampleUnit() * 0.22,
          maxAge: 0.45 + _sampleUnit() * 0.2,
        ),
      );
    }
    _addSpark(
      DanmakuSpark(
        x: _lastEmitterOrigin.x,
        y: _lastEmitterOrigin.y,
        vx: 0,
        vy: 0,
        color: accent ?? PinballStyle.gold,
        radius: 5.5,
        maxAge: 0.42,
        isRing: true,
      ),
    );
    _bullets.clear();
    _pendingEggs.clear();
    _waveCooldown = math.max(_waveCooldown, 0.9);
  }

  bool _isPeriodicTidalBand(AbyssTidalBand band) {
    final introStage = !_bossStage && _stageStep == 0;
    return switch (_difficulty.danmakuTier) {
      1 => true,
      2 => band.isUpper || introStage,
      _ => introStage && band.isUpper,
    };
  }

  void updateDanmaku({
    required double dt,
    required bool ballActive,
    required Vector2? ballFrom,
    required PinballBall? ball,
    required BossEncounter boss,
    double? abyssBaseElapsed,
    void Function(Vector2 at, int points, String label)? onDroneHit,
  }) {
    if (!isEnabled || !dt.isFinite || dt <= 0) return;
    final step = math.min(dt, 0.05);

    _updateSparks(step);
    if (!ballActive) {
      _magicCircleAlpha = math.max(0, _magicCircleAlpha - step * 2.5);
      _bossAuraAlpha = math.max(0, _bossAuraAlpha - step * 2.5);
      if (_world == PinballWorld.abyss) {
        for (final band in _tidalBands) {
          band.warning = false;
          band.ballInside = false;
          band.entryCooldown = math.max(0, band.entryCooldown - step);
          band.surgeFlash = math.max(0, band.surgeFlash - step * 3.0);
          if (_isPeriodicTidalBand(band) && band.intensity > 0) {
            band.intensity = math.max(0, band.intensity - step * 3.2);
          }
        }
      }
      if (_bullets.isNotEmpty) {
        _updateBullets(step, null);
      }
      return;
    }

    _elapsed += step;
    _swellElapsed += step;
    final bossExposed =
        _bossStage && boss.visible && boss.shieldState == BossShieldState.exposed;
    final bossDefeated = _bossStage && boss.visible && boss.defeated;
    final bossAttacking =
        _bossStage &&
        boss.visible &&
        boss.active &&
        boss.shieldState == BossShieldState.attacking;
    if ((bossExposed && !_wasBossExposed) ||
        (bossDefeated && !_wasBossDefeated)) {
      triggerSpellBreak(accent: WorldVisualTheme.of(_world).accent);
    }
    _wasBossExposed = bossExposed;
    _wasBossDefeated = bossDefeated;

    final phase = _bossStage && boss.visible
        ? boss.phase
        : (_stageStep >= 1 ? 2 : 1);
    final emitter = _bossStage && boss.visible
        ? boss.position
        : Vector2(14 + math.sin(_elapsed * 0.45) * 1.4, 10.5);
    _lastEmitterOrigin = emitter;

    final canSpawn = !bossExposed && !bossDefeated;
    final targetCircle =
        _world == PinballWorld.garden && canSpawn ? 1.0 : 0.0;
    _magicCircleAlpha += (targetCircle - _magicCircleAlpha) *
        math.min(1.0, step * 4.2);
    final targetBossAura = _bossStage && boss.visible && canSpawn
        ? (bossAttacking ? 1.0 : 0.55)
        : 0.0;
    _bossAuraAlpha +=
        (targetBossAura - _bossAuraAlpha) * math.min(1.0, step * 4.5);

    if (_world == PinballWorld.abyss) {
      _updateAbyssTidalBands(
        step,
        ballFrom,
        ball,
        abyssBaseElapsed: abyssBaseElapsed,
      );
      _updatePendingEggs(step);
    }

    if (canSpawn) {
      _waveCooldown -= step;
      if (_waveCooldown <= 0) {
        _spawnWorldWave(emitter, phase);
      }
      if (_bossStage && boss.visible && boss.active) {
        if (bossAttacking && !_wasBossAttacking) {
          _spawnBossAttackSignature(emitter, phase);
        }
        _bossWaveCooldown -= step;
        if (_bossWaveCooldown <= 0) {
          _spawnBossExtraDanmaku(emitter, phase);
        }
      }
    }
    _wasBossAttacking = bossAttacking;

    if (_world == PinballWorld.neon) {
      _updateNeonDrones(
        dt: step,
        ballFrom: ballFrom,
        ball: ball,
        canFire: canSpawn,
        phase: phase,
        onDroneHit: onDroneHit,
      );
    }

    _updateBullets(step, ball);
  }

  void _initializeNeonDrones() {
    _drones.clear();
    final count = switch (_difficulty.danmakuTier) {
      1 => 1,
      2 => 2,
      _ => 3,
    };
    // Open mid-table corridors clear of bumpers, the rotating electrode,
    // upper slingshot, boost rail, and lower drop targets.
    const anchors = [
      (8.2, 31.2),
      (19.6, 28.2),
      (19.0, 20.6),
    ];
    for (var i = 0; i < count; i++) {
      final (ax, ay) = anchors[i];
      _drones.add(
        NeonSentinelDrone(
          id: i,
          x: ax,
          y: ay,
          anchorX: ax,
          anchorY: ay,
          orbitPhase: i * math.pi * 2 / count,
        )..fireCooldown = 2.0 + i * 0.9,
      );
    }
  }

  void _initializeAbyssTidalBands() {
    _tidalBands.clear();
    final introStage = !_bossStage && _stageStep == 0;
    final speedScale = introStage ? 0.84 : 1.0;
    final accelScale = introStage ? 0.82 : 1.0;
    switch (_difficulty.danmakuTier) {
      case 1:
        // Normal: periodic giant full-width swell centered over mid-field.
        _tidalBands.add(
          AbyssTidalBand(
            region: const Rect.fromLTRB(1.4, 24.5, 24.1, 34.0),
            direction: 1,
            period: 3.0,
            maxAscendingSpeed: 21.0 * speedScale,
            maxDescendingSpeed: 29.0 * speedScale,
            accelerationScale: 1.05 * accelScale,
            intensity: 0,
            isUpper: false,
          ),
        );
      case 2:
        // Hard: permanent full-width giant current + periodic upper counter-flow
        // (intro stage 3-1 pulses the lower band before 3-2 unlocks full tide).
        _tidalBands.add(
          AbyssTidalBand(
            region: const Rect.fromLTRB(1.4, 23.0, 24.1, 35.5),
            direction: 1,
            period: 2.4,
            maxAscendingSpeed: 25.0 * speedScale,
            maxDescendingSpeed: 35.5 * speedScale,
            accelerationScale: 1.28 * accelScale,
            intensity: introStage ? 0 : 1.0,
            isUpper: false,
          ),
        );
        if (!introStage) {
          _tidalBands.add(
            AbyssTidalBand(
              region: const Rect.fromLTRB(1.4, 14.5, 24.1, 22.2),
              direction: -1,
              period: 2.4,
              maxAscendingSpeed: 22.0,
              maxDescendingSpeed: 31.0,
              accelerationScale: 1.15,
              intensity: 0,
              isUpper: true,
            ),
          );
        }
      default:
        // Lunatic: permanent twin full-width counter-flowing giant currents
        // (intro stage 3-1 pulses the upper counter-flow so difficulty ramps).
        _tidalBands.add(
          AbyssTidalBand(
            region: const Rect.fromLTRB(1.4, 14.5, 24.1, 25.2),
            direction: -1,
            period: 2.0,
            maxAscendingSpeed: 28.0 * speedScale,
            maxDescendingSpeed: 39.5 * speedScale,
            accelerationScale: 1.42 * accelScale,
            intensity: introStage ? 0 : 1.0,
            isUpper: true,
          ),
        );
        _tidalBands.add(
          AbyssTidalBand(
            region: const Rect.fromLTRB(1.4, 28.8, 24.1, 40.2),
            direction: 1,
            period: 2.0,
            maxAscendingSpeed: 29.0 * speedScale,
            maxDescendingSpeed: 40.5 * speedScale,
            accelerationScale: 1.45 * accelScale,
            intensity: 1.0,
            isUpper: false,
          ),
        );
    }
  }

  void _spawnWorldWave(Vector2 origin, int phase) {
    _waveIndex++;
    switch (_world) {
      case PinballWorld.garden:
        _spawnGardenConcentricWave(origin, phase);
      case PinballWorld.neon:
        _spawnNeonDecoyWave(origin, phase);
      case PinballWorld.abyss:
        _spawnAbyssEggClutchWave(origin, phase);
    }
  }

  void _spawnBossExtraDanmaku(Vector2 origin, int phase) {
    _bossWaveIndex++;
    final tier = _difficulty.danmakuTier;
    final phaseSpeedup = phase == 3 ? 0.8 : phase == 2 ? 0.9 : 1.0;

    switch (_world) {
      case PinballWorld.garden:
        // Tsukibina adds an extra golden moon-orb blossom on phase 2+ / high tiers.
        if (tier >= 2 || phase >= 2) {
          _emitGardenRing(
            origin: origin,
            count: 8 + tier * 2 + phase * 2,
            speed: 6.4 + tier * 0.7,
            startAngle: _bossWaveIndex * 0.41,
            angularCurve: (_bossWaveIndex.isEven ? 1 : -1) * 0.45,
            palette: _bossWaveIndex % 2,
            kind: DanmakuBulletKind.gardenOrb,
          );
        }
        _bossWaveCooldown = (tier == 1 ? 3.4 : tier == 2 ? 2.4 : 1.75) * phaseSpeedup;

      case PinballWorld.neon:
        // Neon Sentinel fires crossing cyber plasma needles from twin wing turbines
        // and central reactor core.
        final fanCount = tier == 1
            ? (phase >= 2 ? 4 : 3)
            : tier == 2
            ? 5
            : 7;
        final needleSpeed = 9.5 + tier * 1.8 + phase * 0.6;
        final sweep = math.sin(_bossWaveIndex * 0.75) * 0.22;
        for (final side in const [-1.0, 1.0]) {
          final turbine = Vector2(origin.x + side * 5.3, origin.y - 1.8);
          final aimBase = math.pi / 2 - side * 0.24 + sweep * side;
          for (var i = 0; i < fanCount; i++) {
            final t = fanCount <= 1 ? 0.0 : (i / (fanCount - 1) - 0.5);
            final theta = aimBase + t * (0.72 + tier * 0.14);
            _addWorldBullet(
              DanmakuBullet(
                kind: DanmakuBulletKind.neonLaser,
                x: turbine.x,
                y: turbine.y,
                vx: math.cos(theta) * needleSpeed,
                vy: math.sin(theta) * needleSpeed,
                angle: theta,
                radius: 0.32,
                maxAge: 5.5,
                palette: side < 0 ? 0 : 1,
              ),
              cap: maxNeonBullets,
              kindCap: _selectBossExtraCap(tier),
            );
          }
          _addSpark(
            DanmakuSpark(
              x: turbine.x,
              y: turbine.y,
              vx: 0,
              vy: 0,
              color: WorldVisualTheme.neon.accent,
              radius: 1.5,
              maxAge: 0.28,
              isRing: true,
            ),
          );
        }
        if (tier >= 2 || phase >= 2) {
          final coreCount = tier == 3 ? 9 : 5;
          for (var i = 0; i < coreCount; i++) {
            final t = coreCount <= 1 ? 0.0 : (i / (coreCount - 1) - 0.5);
            final theta = math.pi / 2 + t * 1.15 - sweep;
            _addWorldBullet(
              DanmakuBullet(
                kind: DanmakuBulletKind.neonLaser,
                x: origin.x,
                y: origin.y + 0.6,
                vx: math.cos(theta) * (needleSpeed * 0.86),
                vy: math.sin(theta) * (needleSpeed * 0.86),
                angle: theta,
                radius: 0.34,
                maxAge: 6.0,
                angularCurve: (t >= 0 ? 1 : -1) * 0.22,
                palette: 2,
              ),
              cap: maxNeonBullets,
              kindCap: _selectBossExtraCap(tier),
            );
          }
        }
        _bossWaveCooldown = (tier == 1 ? 3.1 : tier == 2 ? 1.95 : 1.08) * phaseSpeedup;

      case PinballWorld.abyss:
        // Abyss Guardian radiates concentric bioluminescent pearl rings from its
        // central pearl and sweeps coral arcs from its left/right tentacles.
        final ringCount = tier == 1
            ? 10 + phase * 2
            : tier == 2
            ? 14 + phase * 2
            : 20 + phase * 2;
        final pearlSpeed = 6.2 + tier * 0.9;
        final startAngle = _bossWaveIndex * 0.31;
        for (var i = 0; i < ringCount; i++) {
          final theta = startAngle + i * math.pi * 2 / ringCount;
          _addWorldBullet(
            DanmakuBullet(
              kind: DanmakuBulletKind.abyssPearl,
              x: origin.x + math.cos(theta) * 0.9,
              y: origin.y + math.sin(theta) * 0.9,
              vx: math.cos(theta) * pearlSpeed,
              vy: math.sin(theta) * pearlSpeed,
              angle: theta,
              radius: 0.4,
              maxAge: 8.0,
              angularCurve: (_bossWaveIndex.isEven ? 1 : -1) * (0.28 + tier * 0.08),
              radialPulse: 0.16,
              wobblePhase: i * 0.6,
              palette: (i + _bossWaveIndex) % 3,
            ),
            cap: maxAbyssBullets,
            kindCap: _selectBossExtraCap(tier),
          );
        }
        if (tier >= 2 || phase >= 2) {
          final arcCount = tier == 3 ? 6 : 4;
          for (final side in const [-1.0, 1.0]) {
            final tip = Vector2(
              (origin.x + side * 6.8).clamp(3.0, 22.8),
              origin.y + 4.2,
            );
            for (var i = 0; i < arcCount; i++) {
              final t = arcCount <= 1 ? 0.0 : (i / (arcCount - 1) - 0.5);
              final theta = math.pi / 2 - side * 0.35 + t * 0.7;
              final spd = 7.4 + tier * 1.1;
              _addWorldBullet(
                DanmakuBullet(
                  kind: DanmakuBulletKind.abyssPearl,
                  x: tip.x,
                  y: tip.y,
                  vx: math.cos(theta) * spd,
                  vy: math.sin(theta) * spd,
                  angle: theta,
                  radius: 0.36,
                  maxAge: 7.2,
                  angularCurve: side * 0.38,
                  wobblePhase: i * 0.9,
                  palette: 1,
                ),
                cap: maxAbyssBullets,
                kindCap: _selectBossExtraCap(tier),
              );
            }
          }
        }
        _bossWaveCooldown = (tier == 1 ? 3.2 : tier == 2 ? 2.0 : 1.12) * phaseSpeedup;
    }
  }

  void _spawnBossAttackSignature(Vector2 origin, int phase) {
    final tier = _difficulty.danmakuTier;
    _addSpark(
      DanmakuSpark(
        x: origin.x,
        y: origin.y,
        vx: 0,
        vy: 0,
        color: WorldVisualTheme.of(_world).accent,
        radius: 4.8,
        maxAge: 0.45,
        isRing: true,
      ),
    );
    switch (_world) {
      case PinballWorld.garden:
        _emitGardenRing(
          origin: origin,
          count: 14 + tier * 4,
          speed: 8.6,
          startAngle: _elapsed * 0.5,
          angularCurve: 0.65,
          radialPulse: 0.2,
          palette: 2,
          kind: DanmakuBulletKind.gardenPetal,
        );
      case PinballWorld.neon:
        // Overdrive radial plasma fan + twin-turbine holo-decoy burst.
        final count = 10 + tier * 4;
        for (var i = 0; i < count; i++) {
          final theta = math.pi * 0.12 + (math.pi * 0.76) * i / (count - 1);
          _addWorldBullet(
            DanmakuBullet(
              kind: DanmakuBulletKind.neonLaser,
              x: origin.x + math.cos(theta) * 1.1,
              y: origin.y + math.sin(theta) * 1.1,
              vx: math.cos(theta) * (11.0 + tier * 1.8),
              vy: math.sin(theta) * (11.0 + tier * 1.8),
              angle: theta,
              radius: 0.34,
              maxAge: 5.8,
              palette: i % 3,
            ),
            cap: maxNeonBullets,
            kindCap: _selectBossExtraCap(tier),
          );
        }
        final decoys = 2 + tier * 2;
        for (var i = 0; i < decoys; i++) {
          final side = i.isEven ? -1.0 : 1.0;
          _addWorldBullet(
            DanmakuBullet(
              kind: DanmakuBulletKind.neonDecoy,
              x: (origin.x + side * 5.2).clamp(2.8, 22.8),
              y: origin.y + 0.5,
              vx: side * (4.0 + _sampleUnit() * 6.0),
              vy: 5.0 + _sampleUnit() * 6.0,
              angle: math.pi / 2,
              radius: 0.65 + _sampleUnit() * 0.05,
              maxAge: 7.0,
              wobblePhase: _sampleUnit() * math.pi * 2,
              palette: i % 3,
            ),
            cap: maxNeonBullets,
            kindCap: _selectNeonDecoyCap(),
          );
        }
      case PinballWorld.abyss:
        // Abyssal pressure ring + extra twin-tentacle egg cluster.
        final count = 12 + tier * 4;
        for (var i = 0; i < count; i++) {
          final theta = i * math.pi * 2 / count;
          _addWorldBullet(
            DanmakuBullet(
              kind: DanmakuBulletKind.abyssPearl,
              x: origin.x + math.cos(theta) * 1.1,
              y: origin.y + math.sin(theta) * 1.1,
              vx: math.cos(theta) * (7.8 + tier * 1.0),
              vy: math.sin(theta) * (7.8 + tier * 1.0),
              angle: theta,
              radius: 0.42,
              maxAge: 7.5,
              angularCurve: -0.32,
              palette: 2,
            ),
            cap: maxAbyssBullets,
            kindCap: _selectBossExtraCap(tier),
          );
        }
        _spawnAbyssEggClutchWave(origin, phase);
    }
  }

  int _selectNeonDecoyCap() => switch (_difficulty.danmakuTier) {
    1 => _bossStage ? 18 : 12,
    2 => _bossStage ? 44 : 30,
    _ => _bossStage ? 92 : 64,
  };

  int _selectAbyssEggCap() => switch (_difficulty.danmakuTier) {
    1 => _bossStage ? 24 : 16,
    2 => _bossStage ? 58 : 40,
    _ => _bossStage ? 115 : 80,
  };

  int _selectBossExtraCap(int tier) => switch (tier) {
    1 => 36,
    2 => 64,
    _ => 96,
  };

  void _addWorldBullet(
    DanmakuBullet bullet, {
    required int cap,
    int? kindCap,
  }) {
    if (kindCap != null) {
      var kindCount = 0;
      var oldestKindIndex = -1;
      var oldestDissipatingKindIndex = -1;
      for (var i = 0; i < _bullets.length; i++) {
        final existing = _bullets[i];
        if (existing.kind != bullet.kind) continue;
        kindCount++;
        if (oldestKindIndex == -1) oldestKindIndex = i;
        if (existing.dissipating && oldestDissipatingKindIndex == -1) {
          oldestDissipatingKindIndex = i;
        }
      }
      if (kindCount >= kindCap) {
        final dropIndex = oldestDissipatingKindIndex != -1
            ? oldestDissipatingKindIndex
            : oldestKindIndex;
        if (dropIndex != -1) {
          _bullets.removeAt(dropIndex);
        }
      }
    }
    if (_bullets.length >= cap) {
      final dropIndex = _bullets.indexWhere((b) => b.dissipating);
      _bullets.removeAt(dropIndex != -1 ? dropIndex : 0);
    }
    _bullets.add(bullet);
  }

  void _spawnGardenConcentricWave(Vector2 origin, int phase) {
    final tier = _difficulty.danmakuTier;
    final stageSlowdown = _bossStage ? 1.0 : 1.38;
    final phaseSpeedup = phase == 3 ? 0.78 : phase == 2 ? 0.9 : 1.0;

    if (tier == 1) {
      // Normal: clean blooming concentric petal ring; phase 2+ adds gentle dual ring.
      final count = 14 + phase * 2;
      final baseAngle = _waveIndex * 0.27;
      _emitGardenRing(
        origin: origin,
        count: count,
        speed: 7.4 + phase * 0.45,
        startAngle: baseAngle,
        angularCurve: (_waveIndex.isEven ? 1 : -1) * 0.34,
        palette: _waveIndex % 3,
        kind: DanmakuBulletKind.gardenPetal,
      );
      if (phase >= 2 && _bossStage) {
        _emitGardenRing(
          origin: origin,
          count: count - 2,
          speed: 5.8,
          startAngle: baseAngle + math.pi / count,
          angularCurve: (_waveIndex.isEven ? -1 : 1) * 0.42,
          palette: (_waveIndex + 2) % 3,
          kind: DanmakuBulletKind.gardenPetal,
        );
      }
      _waveCooldown = 1.85 * stageSlowdown * phaseSpeedup;
      return;
    }

    if (tier == 2) {
      // Hard: Touhou double counter-rotating concentric rings + wave modulation.
      final count = 16 + phase * 2;
      final baseAngle = _waveIndex * 0.34;
      _emitGardenRing(
        origin: origin,
        count: count,
        speed: 8.8,
        startAngle: baseAngle,
        angularCurve: 0.62,
        radialPulse: 0.22,
        palette: _waveIndex % 2,
        kind: DanmakuBulletKind.gardenPetal,
      );
      _emitGardenRing(
        origin: origin,
        count: count,
        speed: 6.8,
        startAngle: baseAngle + math.pi / count,
        angularCurve: -0.62,
        radialPulse: 0.18,
        palette: (_waveIndex + 1) % 3,
        kind: DanmakuBulletKind.gardenPetal,
      );
      if (phase >= 2) {
        _emitGardenRing(
          origin: origin,
          count: 10 + phase * 2,
          speed: 5.4,
          startAngle: -baseAngle * 0.5,
          angularCurve: 0.22,
          palette: 0,
          kind: DanmakuBulletKind.gardenOrb,
        );
      }
      _waveCooldown = 1.45 * stageSlowdown * phaseSpeedup;
      return;
    }

    // Lunatic: Imperishable Night kaleidoscope — 3 nested concentric rings + satellites.
    final baseAngle = _waveIndex * 0.23;
    final spinSign = _waveIndex.isEven ? 1.0 : -1.0;
    _emitGardenRing(
      origin: origin,
      count: 20 + phase * 2,
      speed: 10.6,
      startAngle: baseAngle,
      angularCurve: spinSign * 0.76,
      radialPulse: 0.24,
      palette: _waveIndex % 2,
      kind: DanmakuBulletKind.gardenPetal,
    );
    _emitGardenRing(
      origin: origin,
      count: 16 + phase * 2,
      speed: 8.2,
      startAngle: baseAngle + 0.16,
      angularCurve: -spinSign * 0.72,
      radialPulse: 0.2,
      palette: (_waveIndex + 1) % 3,
      kind: DanmakuBulletKind.gardenPetal,
    );
    _emitGardenRing(
      origin: origin,
      count: 12,
      speed: 6.4,
      startAngle: -baseAngle * 0.8,
      angularCurve: spinSign * 0.34,
      palette: _waveIndex % 2,
      kind: DanmakuBulletKind.gardenOrb,
    );
    if (phase >= 2 && _waveIndex.isEven) {
      for (final side in const [-1.0, 1.0]) {
        final lantern = Vector2(
          (origin.x + side * 5.4).clamp(4.2, 22.5),
          origin.y + 1.9,
        );
        _emitGardenRing(
          origin: lantern,
          count: 10,
          speed: 7.4,
          startAngle: baseAngle * side,
          angularCurve: -side * 0.55,
          palette: 2,
          kind: DanmakuBulletKind.gardenPetal,
        );
      }
    }
    _waveCooldown = 0.88 * stageSlowdown * phaseSpeedup;
  }

  void _emitGardenRing({
    required Vector2 origin,
    required int count,
    required double speed,
    required double startAngle,
    required double angularCurve,
    required int palette,
    required DanmakuBulletKind kind,
    double radialPulse = 0,
  }) {
    final stepAngle = math.pi * 2 / count;
    final radius = kind == DanmakuBulletKind.gardenOrb ? 0.34 : 0.48;
    final maxAge = kind == DanmakuBulletKind.gardenOrb ? 8.5 : 9.0;
    for (var i = 0; i < count; i++) {
      if (_bullets.length >= maxGardenBullets) {
        _bullets.removeAt(0);
      }
      final theta = startAngle + i * stepAngle;
      final vx = math.cos(theta) * speed;
      final vy = math.sin(theta) * speed;
      _bullets.add(
        DanmakuBullet(
          kind: kind,
          x: origin.x + math.cos(theta) * 0.9,
          y: origin.y + math.sin(theta) * 0.9,
          vx: vx,
          vy: vy,
          angle: theta,
          radius: radius,
          maxAge: maxAge,
          angularCurve: angularCurve,
          radialPulse: radialPulse,
          palette: palette,
        ),
      );
    }
  }

  void _spawnNeonDecoyWave(Vector2 origin, int phase) {
    final tier = _difficulty.danmakuTier;
    final stageSlowdown = _bossStage ? 1.0 : 1.35;
    final decoyCap = _selectNeonDecoyCap();
    final burstCount = switch (tier) {
      1 => 2 + (phase >= 2 ? 1 : 0),
      2 => 4 + phase,
      _ => 7 + phase * 2,
    };

    for (var i = 0; i < burstCount; i++) {
      final spread = burstCount <= 1 ? 0.0 : (i / (burstCount - 1) - 0.5) * 2;
      final spawnX = (origin.x + spread * 6.8 + (_sampleUnit() - 0.5) * 2.4)
          .clamp(2.8, 22.8);
      final spawnY = (origin.y + 1.4 + _sampleUnit() * 1.8).clamp(5.0, 16.0);
      final vx = spread * (7.5 + tier * 2.2) + (_sampleUnit() - 0.5) * 9.0;
      final vy = 3.5 + _sampleUnit() * (6.0 + tier * 2.5);
      _addWorldBullet(
        DanmakuBullet(
          kind: DanmakuBulletKind.neonDecoy,
          x: spawnX,
          y: spawnY,
          vx: vx,
          vy: vy,
          angle: math.atan2(vy, vx),
          radius: 0.63 + _sampleUnit() * 0.07,
          maxAge: 7.5,
          wobblePhase: _sampleUnit() * math.pi * 2,
          palette: (_waveIndex + i) % 3,
        ),
        cap: maxNeonBullets,
        kindCap: decoyCap,
      );
    }

    _waveCooldown = switch (tier) {
      1 => 1.75 * stageSlowdown,
      2 => 1.05 * stageSlowdown,
      _ => 0.58 * stageSlowdown,
    };
  }

  void _spawnAbyssEggClutchWave(Vector2 origin, int phase) {
    final tier = _difficulty.danmakuTier;
    final stageSlowdown = _bossStage ? 1.0 : 1.32;
    final clutchSize = switch (tier) {
      1 => 5 + phase,
      2 => 10 + phase * 2,
      _ => 16 + phase * 3,
    };
    final ventCount = tier == 1 ? 1 : 2;
    for (var vent = 0; vent < ventCount; vent++) {
      final side = ventCount == 1
          ? (_waveIndex.isEven ? -1.0 : 1.0)
          : (vent == 0 ? -1.0 : 1.0);
      final ventX = (origin.x + side * (4.4 + _sampleUnit() * 2.6)).clamp(
        3.2,
        22.2,
      );
      final ventY = (origin.y + 2.4 + _sampleUnit() * 1.6).clamp(7.0, 15.0);
      final perVent = (clutchSize / ventCount).ceil();
      for (var i = 0; i < perVent; i++) {
        _pendingEggs.add(
          _PendingEggSpawn(
            delay: i * 0.055 + _sampleUnit() * 0.03,
            originX: ventX + (_sampleUnit() - 0.5) * 1.4,
            originY: ventY + (_sampleUnit() - 0.5) * 0.7,
            driftX: side * (1.2 + _sampleUnit() * 3.0) +
                (_sampleUnit() - 0.5) * 4,
            palette: (_waveIndex + i + vent) % 3,
          ),
        );
      }
    }

    _waveCooldown = switch (tier) {
      1 => 3.1 * stageSlowdown,
      2 => 1.95 * stageSlowdown,
      _ => 1.12 * stageSlowdown,
    };
  }

  void _updatePendingEggs(double dt) {
    if (_pendingEggs.isEmpty) return;
    final eggCap = _selectAbyssEggCap();
    for (var i = _pendingEggs.length - 1; i >= 0; i--) {
      final pending = _pendingEggs[i];
      pending.delay -= dt;
      if (pending.delay > 0) continue;
      _pendingEggs.removeAt(i);
      _addWorldBullet(
        DanmakuBullet(
          kind: DanmakuBulletKind.abyssEgg,
          x: pending.originX.clamp(2.4, 23.0),
          y: pending.originY,
          vx: pending.driftX,
          vy: 1.8 + _sampleUnit() * 3.2,
          angle: 0,
          radius: 0.59 + _sampleUnit() * 0.1,
          maxAge: 9.0,
          wobblePhase: _sampleUnit() * math.pi * 2,
          palette: pending.palette,
        ),
        cap: maxAbyssBullets,
        kindCap: eggCap,
      );
    }
  }

  void _updateNeonDrones({
    required double dt,
    required Vector2? ballFrom,
    required PinballBall? ball,
    required bool canFire,
    required int phase,
    void Function(Vector2 at, int points, String label)? onDroneHit,
  }) {
    final tier = _difficulty.danmakuTier;
    final stageSlowdown = _bossStage ? 1.0 : 1.35;
    final ballPos = ball?.position;
    final ballVel = ball?.body.linearVelocity;
    final decoyCap = _selectNeonDecoyCap();

    for (final drone in _drones) {
      drone.flash = math.max(0, drone.flash - dt * 3.5);
      drone.hitCooldown = math.max(0, drone.hitCooldown - dt);
      drone.orbitPhase += dt * (1.1 + tier * 0.22);

      if (drone.stunRemaining > 0) {
        drone.stunRemaining = math.max(0, drone.stunRemaining - dt);
        drone.state = NeonDroneState.stunned;
        drone.vx *= math.exp(-3.6 * dt);
        drone.vy *= math.exp(-3.6 * dt);
        drone.x = (drone.x + drone.vx * dt).clamp(
          NeonSentinelDrone.minX,
          NeonSentinelDrone.maxX,
        );
        drone.y = (drone.y + drone.vy * dt).clamp(
          NeonSentinelDrone.minY,
          NeonSentinelDrone.maxY,
        );
        _pushDroneOutOfObstacles(drone);
        drone.lookAngle += dt * 11;
        if (drone.stunRemaining == 0) {
          drone.state = NeonDroneState.patrol;
          _addSpark(
            DanmakuSpark(
              x: drone.x,
              y: drone.y,
              vx: 0,
              vy: 0,
              color: WorldVisualTheme.neon.accent,
              radius: 2.0,
              maxAge: 0.3,
              isRing: true,
            ),
          );
        }
        continue;
      }

      // Compute autonomous steering target (sentient patrol / intercept / harass).
      var targetX =
          drone.anchorX + math.sin(drone.orbitPhase) * (3.2 + tier * 0.6);
      var targetY =
          drone.anchorY + math.sin(drone.orbitPhase * 1.7) * (1.9 + tier * 0.3);
      var maxSpeed = 4.6 + tier * 1.4;

      if (ballPos != null && ballVel != null) {
        final dx = ballPos.x - drone.x;
        final dy = ballPos.y - drone.y;
        final dist = math.sqrt(dx * dx + dy * dy);
        if (dist > 0.01) {
          final desiredLook = math.atan2(dy, dx);
          var diff = desiredLook - drone.lookAngle;
          while (diff > math.pi) {
            diff -= math.pi * 2;
          }
          while (diff < -math.pi) {
            diff += math.pi * 2;
          }
          drone.lookAngle += diff * math.min(1.0, dt * 10);
        }

        final senseRange = 8.5 + tier * 2.2;
        final ballMoving = ballVel.length2 > 4.0;
        if (ballMoving &&
            dist < senseRange &&
            ballPos.y >= 11.0 &&
            ballPos.y <= 43.0 &&
            ballPos.x < 23.6) {
          final harassRole = tier >= 2 && drone.id.isOdd;
          drone.state = harassRole
              ? NeonDroneState.harass
              : NeonDroneState.intercept;
          if (harassRole) {
            // Orbit around the ball at mid distance while firing decoys.
            final orbit = drone.orbitPhase * 1.6;
            targetX = ballPos.x + math.cos(orbit) * 4.6;
            targetY = ballPos.y + math.sin(orbit) * 3.4 - 1.2;
            maxSpeed = 6.2 + tier * 1.7;
          } else {
            // Lead the ball slightly to step into its path like an agile keeper.
            targetX = ballPos.x + (ballVel.x * 0.14).clamp(-3.0, 3.0);
            targetY = ballPos.y + (ballVel.y * 0.1).clamp(-2.5, 2.5);
            maxSpeed = 5.8 + tier * 1.8;
          }
        } else {
          drone.state = NeonDroneState.patrol;
        }
      }

      targetX = targetX.clamp(NeonSentinelDrone.minX, NeonSentinelDrone.maxX);
      targetY = targetY.clamp(NeonSentinelDrone.minY, NeonSentinelDrone.maxY);

      final steerX = (targetX - drone.x) * (2.6 + tier * 0.55);
      final steerY = (targetY - drone.y) * (2.6 + tier * 0.55);
      drone.vx += (steerX - drone.vx) * math.min(1.0, dt * 4.5);
      drone.vy += (steerY - drone.vy) * math.min(1.0, dt * 4.5);

      // Mutual repulsion keeps multi-drone squads cleanly spaced across the table.
      for (final other in _drones) {
        if (identical(other, drone)) continue;
        final rx = drone.x - other.x;
        final ry = drone.y - other.y;
        final r2 = rx * rx + ry * ry;
        if (r2 > 0.001 && r2 < 25.0) {
          final r = math.sqrt(r2);
          final push = (5.0 - r) * 9.5 * dt;
          drone.vx += (rx / r) * push;
          drone.vy += (ry / r) * push;
        }
      }

      _steerDroneAroundObstacles(drone, dt);

      final speed = math.sqrt(drone.vx * drone.vx + drone.vy * drone.vy);
      if (speed > maxSpeed) {
        drone.vx = drone.vx / speed * maxSpeed;
        drone.vy = drone.vy / speed * maxSpeed;
      }

      drone.x = (drone.x + drone.vx * dt).clamp(
        NeonSentinelDrone.minX,
        NeonSentinelDrone.maxX,
      );
      drone.y = (drone.y + drone.vy * dt).clamp(
        NeonSentinelDrone.minY,
        NeonSentinelDrone.maxY,
      );
      _pushDroneOutOfObstacles(drone);

      // Autonomous decoy emission from active drones on Hard / Lunatic (or Normal phase 2+).
      if (canFire && (tier >= 2 || phase >= 2)) {
        drone.fireCooldown -= dt;
        if (drone.fireCooldown <= 0) {
          final shots = tier >= 3 ? 2 : 1;
          for (var s = 0; s < shots; s++) {
            final aim =
                drone.lookAngle + (s - (shots - 1) * 0.5) * 0.42;
            final launchSpeed = 11.0 + tier * 2.5;
            _addWorldBullet(
              DanmakuBullet(
                kind: DanmakuBulletKind.neonDecoy,
                x: drone.x + math.cos(aim) * 1.1,
                y: drone.y + math.sin(aim) * 1.1,
                vx: math.cos(aim) * launchSpeed,
                vy: math.sin(aim) * launchSpeed,
                angle: aim,
                radius: 0.64 + _sampleUnit() * 0.06,
                maxAge: 6.2,
                wobblePhase: _sampleUnit() * math.pi * 2,
                palette: drone.id % 3,
              ),
              cap: maxNeonBullets,
              kindCap: decoyCap,
            );
          }
          drone.flash = 0.55;
          drone.fireCooldown =
              (switch (tier) {
                1 => 3.4,
                2 => 2.2,
                _ => 1.35,
              }) *
              stageSlowdown;
        }
      }

      // Swept physical deflection when the player's pinball strikes a drone.
      if (ball != null &&
          ballFrom != null &&
          ball.body.bodyType == BodyType.dynamic &&
          drone.hitCooldown <= 0) {
        final dronePos = Vector2(drone.x, drone.y);
        final hitReach = NeonSentinelDrone.radius + PinballBall.radius;
        final contactNormal = _findSweptCircleContactNormal(
          ballFrom,
          ball.position,
          dronePos,
          hitReach,
        );
        if (contactNormal != null) {
          final normal = contactNormal;
          final v = ball.body.linearVelocity;
          final inward = v.dot(normal);
          var reflected = inward < 0 ? v - normal * (1.45 * inward) : v.clone();
          reflected.add(normal * 4.5);
          // Act as a disruptive lateral/downward obstacle rather than a helpful
          // upward trampoline into the upper jewel cluster.
          if (v.y > 0 && reflected.y < 3.5) {
            final side = reflected.x.abs() > 0.5
                ? reflected.x.sign
                : (drone.x <= 14 ? 1.0 : -1.0);
            reflected.x = side * math.max(reflected.x.abs(), 11.5);
            reflected.y = math.max(reflected.y, 4.5);
          }
          final nextSpeed = reflected.length.clamp(14.0, 28.0);
          if (reflected.length2 > 1e-4) {
            reflected = reflected.normalized() * nextSpeed;
          } else {
            reflected = Vector2(drone.x <= 14 ? 12.0 : -12.0, 8.0);
          }
          ball.body.linearVelocity = reflected;

          drone.vx = -normal.x * 11.0;
          drone.vy = -normal.y * 11.0;
          drone.stunRemaining = 1.8;
          drone.hitCooldown = 0.35;
          drone.flash = 1.0;
          drone.state = NeonDroneState.stunned;
          _dronesHitCount++;

          _addSpark(
            DanmakuSpark(
              x: drone.x,
              y: drone.y,
              vx: 0,
              vy: 0,
              color: WorldVisualTheme.neon.secondary,
              radius: 2.6,
              maxAge: 0.36,
              isRing: true,
            ),
          );
          for (var k = 0; k < 6; k++) {
            final a = k * math.pi / 3 + _sampleUnit() * 0.3;
            _addSpark(
              DanmakuSpark(
                x: drone.x,
                y: drone.y,
                vx: math.cos(a) * 8.5,
                vy: math.sin(a) * 8.5,
                color: k.isEven
                    ? WorldVisualTheme.neon.accent
                    : WorldVisualTheme.neon.highlight,
                radius: 0.24,
                maxAge: 0.38,
              ),
            );
          }
          onDroneHit?.call(dronePos, 75, '감시 드론');
        }
      }
    }
  }

  void _steerDroneAroundObstacles(NeonSentinelDrone drone, double dt) {
    const pad = NeonSentinelDrone.radius + 0.95;
    for (final (cx, cy, r) in _neonDroneAvoidCircles) {
      final rx = drone.x - cx;
      final ry = drone.y - cy;
      final minDist = r + pad;
      final d2 = rx * rx + ry * ry;
      if (d2 < minDist * minDist && d2 > 1e-4) {
        final d = math.sqrt(d2);
        final push = (minDist - d) * 16.0 * dt;
        drone.vx += (rx / d) * push;
        drone.vy += (ry / d) * push;
      }
    }
    final (railX, railY) = _closestPointOnSegment(
      drone.x,
      drone.y,
      _neonRailStart.$1,
      _neonRailStart.$2,
      _neonRailEnd.$1,
      _neonRailEnd.$2,
    );
    final rx = drone.x - railX;
    final ry = drone.y - railY;
    final railAvoid = _neonRailAvoidRadius + pad;
    final rd2 = rx * rx + ry * ry;
    if (rd2 < railAvoid * railAvoid && rd2 > 1e-4) {
      final rd = math.sqrt(rd2);
      final push = (railAvoid - rd) * 16.0 * dt;
      drone.vx += (rx / rd) * push;
      drone.vy += (ry / rd) * push;
    }
  }

  void _pushDroneOutOfObstacles(NeonSentinelDrone drone) {
    const clearance = NeonSentinelDrone.radius + 0.18;
    for (var pass = 0; pass < 2; pass++) {
      for (final (cx, cy, r) in _neonDroneAvoidCircles) {
        final rx = drone.x - cx;
        final ry = drone.y - cy;
        final minDist = r + clearance;
        final d2 = rx * rx + ry * ry;
        if (d2 < minDist * minDist) {
          final d = d2 > 1e-6 ? math.sqrt(d2) : 0.0;
          final nx = d > 0 ? rx / d : (drone.x <= 14 ? -1.0 : 1.0);
          final ny = d > 0 ? ry / d : -1.0;
          drone.x = cx + nx * minDist;
          drone.y = cy + ny * minDist;
        }
      }
      final (railX, railY) = _closestPointOnSegment(
        drone.x,
        drone.y,
        _neonRailStart.$1,
        _neonRailStart.$2,
        _neonRailEnd.$1,
        _neonRailEnd.$2,
      );
      final rx = drone.x - railX;
      final ry = drone.y - railY;
      final minRail = _neonRailAvoidRadius + clearance;
      final rd2 = rx * rx + ry * ry;
      if (rd2 < minRail * minRail) {
        final rd = rd2 > 1e-6 ? math.sqrt(rd2) : 0.0;
        final nx = rd > 0 ? rx / rd : -0.8;
        final ny = rd > 0 ? ry / rd : -0.6;
        drone.x = railX + nx * minRail;
        drone.y = railY + ny * minRail;
      }
      drone.x = drone.x.clamp(NeonSentinelDrone.minX, NeonSentinelDrone.maxX);
      drone.y = drone.y.clamp(NeonSentinelDrone.minY, NeonSentinelDrone.maxY);
    }
  }

  static (double, double) _closestPointOnSegment(
    double px,
    double py,
    double ax,
    double ay,
    double bx,
    double by,
  ) {
    final dx = bx - ax;
    final dy = by - ay;
    final len2 = dx * dx + dy * dy;
    if (len2 <= 1e-6) return (ax, ay);
    final t = (((px - ax) * dx + (py - ay) * dy) / len2).clamp(0.0, 1.0);
    return (ax + dx * t, ay + dy * t);
  }

  /// Finds the outward unit normal at the earliest point where segment
  /// `[from, to]` enters circle `(center, radius)`, or `null` if no contact.
  static Vector2? _findSweptCircleContactNormal(
    Vector2 from,
    Vector2 to,
    Vector2 center,
    double radius,
  ) {
    final f = from - center;
    final r2 = radius * radius;
    final fallback = Vector2(center.x < 14 ? 0.6 : -0.6, 0.8)..normalize();
    if (f.length2 <= r2) {
      return f.length2 > 1e-4 ? f.normalized() : fallback;
    }
    final d = to - from;
    final a = d.length2;
    if (a <= 1e-8) return null;
    final b = 2 * f.dot(d);
    final c = f.length2 - r2;
    final disc = b * b - 4 * a * c;
    if (disc < 0) return null;
    final t = (-b - math.sqrt(disc)) / (2 * a);
    if (t < 0 || t > 1) return null;
    final hitOffset = (from + d * t) - center;
    return hitOffset.length2 > 1e-4 ? hitOffset.normalized() : fallback;
  }

  void _updateAbyssTidalBands(
    double dt,
    Vector2? ballFrom,
    PinballBall? ball, {
    double? abyssBaseElapsed,
  }) {
    final tier = _difficulty.danmakuTier;
    final introStage = !_bossStage && _stageStep == 0;
    for (final band in _tidalBands) {
      band.surgeFlash = math.max(0, band.surgeFlash - dt * 2.8);
      band.entryCooldown = math.max(0, band.entryCooldown - dt);
      // Keep Normal's expanding swell phase-locked with the base AbyssCurrent
      // so the central box swells outward smoothly in the exact same direction.
      final phaseTime =
          (tier == 1 && !band.isUpper && abyssBaseElapsed != null)
          ? abyssBaseElapsed
          : _elapsed;
      final cycle = phaseTime % band.period;
      final evenFlip = (phaseTime / band.period).floor().isEven;
      final baseSign = band.isUpper ? -1.0 : 1.0;
      band.direction = evenFlip ? baseSign : -baseSign;
      band.warning = cycle > band.period - 0.6;
      band.cycleRemaining = (1 - cycle / band.period).clamp(0.0, 1.0);

      // Compute band swell intensity by difficulty.
      double targetIntensity;
      if (tier == 1) {
        // Normal: periodic giant tidal swell every 8.0s for 3.4s (after 3.2s warm-up).
        final phase = _swellElapsed - 3.2;
        if (phase < 0) {
          targetIntensity = 0;
        } else {
          final mod = phase % 8.0;
          targetIntensity = mod < 3.4 ? 1.0 : 0.0;
        }
      } else if (tier == 2) {
        // Hard: lower giant band is always active (periodic on intro stage 3-1);
        // upper counter-current pulses on 3-2 / 3-3 / Arcade.
        if (!band.isUpper) {
          if (introStage) {
            final phase = _swellElapsed - 2.2;
            targetIntensity = phase >= 0 && (phase % 7.2) < 4.2 ? 1.0 : 0.0;
          } else {
            targetIntensity = 1.0;
          }
        } else {
          final mod = _swellElapsed % 7.2;
          targetIntensity = mod >= 2.2 && mod < 5.6 ? 1.0 : 0.0;
        }
      } else {
        // Lunatic: twin full-width counter-currents stay permanently surging
        // (intro stage 3-1 pulses the upper band to ease the ramp into 3-2).
        if (introStage && band.isUpper) {
          final mod = _swellElapsed % 6.0;
          targetIntensity = mod >= 1.6 && mod < 4.6 ? 1.0 : 0.0;
        } else {
          targetIntensity = 1.0;
        }
      }

      band.intensity +=
          (targetIntensity - band.intensity) * math.min(1.0, dt * 3.6);
      if (band.intensity < 0.01 && targetIntensity == 0) {
        band.intensity = 0;
      }

      if (band.intensity > 0.35 &&
          ball != null &&
          ballFrom != null &&
          ball.body.bodyType == BodyType.dynamic) {
        _applyTidalBandToBall(band, ballFrom, ball, dt);
      } else {
        band.ballInside = false;
      }
    }
  }

  void _applyTidalBandToBall(
    AbyssTidalBand band,
    Vector2 from,
    PinballBall ball,
    double dt,
  ) {
    final hitRegion = band.hitRegion;
    if (!_crossesRect(from, ball.position, hitRegion)) {
      band.ballInside = false;
      return;
    }

    final velocity = ball.body.linearVelocity;
    final carryWeight = ((velocity.y + 6) / 8).clamp(0.0, 1.0);
    final strength = band.intensity;
    final maxSpeed =
        (band.maxAscendingSpeed +
            (band.maxDescendingSpeed - band.maxAscendingSpeed) * carryWeight) *
        strength;
    final accel = (54.0 + 22.0 * carryWeight) * band.accelerationScale * strength;
    final entryImpulse = (5.0 + 4.5 * carryWeight) * strength;

    final entering = !band.ballInside && band.entryCooldown <= 0;
    if (entering) {
      band.entryCooldown = 0.25;
    }
    final signedSpeed = velocity.x * band.direction;
    var deltaX = 0.0;
    if (entering && signedSpeed < maxSpeed) {
      deltaX += math.min(maxSpeed - signedSpeed, entryImpulse);
    }
    final headroom = maxSpeed - (signedSpeed + deltaX);
    if (headroom > 0) {
      deltaX += math.min(headroom, accel * dt);
    }

    var nextVy = velocity.y;
    if (nextVy > _plungeDragThreshold) {
      var excess = nextVy - _plungeDragThreshold;
      if (entering) {
        excess *= 1 - _entryPlungeDamping * strength;
      }
      excess *= math.exp(-_plungeDragRate * dt);
      nextVy = _plungeDragThreshold + excess;
    }

    if (deltaX > 0 || nextVy != velocity.y) {
      ball.body.linearVelocity = Vector2(
        velocity.x + band.direction * deltaX,
        nextVy,
      );
    }

    band.ballInside = hitRegion.contains(
      Offset(ball.position.x, ball.position.y),
    );
    band.surgeFlash = 1.0;
    band.splashDirection = band.direction;
    band.splashPosition = Offset(
      ball.position.x.clamp(band.region.left + 0.4, band.region.right - 0.4),
      ball.position.y.clamp(band.region.top + 0.4, band.region.bottom - 0.4),
    );
  }

  void _updateBullets(double dt, PinballBall? ball) {
    final hasBall = ball != null && ball.body.bodyType == BodyType.dynamic;
    final bx = hasBall ? ball.position.x : -100.0;
    final by = hasBall ? ball.position.y : -100.0;

    for (var i = _bullets.length - 1; i >= 0; i--) {
      final b = _bullets[i];
      b.age += dt;
      b.grazeFlash = math.max(0, b.grazeFlash - dt * 3.8);
      if (b.age >= b.maxAge) {
        _bullets.removeAt(i);
        continue;
      }

      switch (b.kind) {
        case DanmakuBulletKind.gardenPetal:
        case DanmakuBulletKind.gardenOrb:
          if (b.angularCurve != 0) {
            // Spiral curvature blooms gracefully near the origin, then decays so
            // concentric flower waves sweep cleanly across the lower playfield.
            final turn = b.angularCurve * math.exp(-b.age * 0.75) * dt;
            final c = math.cos(turn);
            final s = math.sin(turn);
            final nvx = b.vx * c - b.vy * s;
            final nvy = b.vx * s + b.vy * c;
            b.vx = nvx;
            b.vy = nvy;
          }
          if (b.dissipating) {
            b.vx *= math.exp(-1.4 * dt);
            b.vy *= math.exp(-1.4 * dt);
          }
          final pulseScale = b.radialPulse == 0
              ? 1.0
              : 1.0 + b.radialPulse * math.sin(b.age * 3.8);
          b.x += b.vx * pulseScale * dt;
          b.y += b.vy * pulseScale * dt;
          b.angle = math.atan2(b.vy, b.vx);

        case DanmakuBulletKind.neonLaser:
          if (b.angularCurve != 0 && !b.dissipating) {
            final turn = b.angularCurve * math.exp(-b.age * 0.6) * dt;
            final c = math.cos(turn);
            final s = math.sin(turn);
            final nvx = b.vx * c - b.vy * s;
            final nvy = b.vx * s + b.vy * c;
            b.vx = nvx;
            b.vy = nvy;
          }
          if (b.dissipating) {
            b.vx *= math.exp(-1.8 * dt);
            b.vy *= math.exp(-1.8 * dt);
          }
          b.x += b.vx * dt;
          b.y += b.vy * dt;
          b.angle = math.atan2(b.vy, b.vx);

        case DanmakuBulletKind.neonDecoy:
          if (b.dissipating) {
            b.vx *= math.exp(-1.7 * dt);
            b.vy *= math.exp(-1.7 * dt);
            b.x += b.vx * dt;
            b.y += b.vy * dt;
          } else {
            // Pinball-like gravity and virtual rebounds off walls & bumpers.
            b.vy += 26.0 * dt;
            b.vx *= math.exp(-0.08 * dt);
            b.x += b.vx * dt;
            b.y += b.vy * dt;
            if (b.x < 1.85) {
              b.x = 1.85;
              b.vx = b.vx.abs() * 0.82;
            } else if (b.x > 23.55) {
              b.x = 23.55;
              b.vx = -b.vx.abs() * 0.82;
            }
            if (b.y < 1.8) {
              b.y = 1.8;
              b.vy = b.vy.abs() * 0.8;
            }
            _bounceOffVirtualBumpers(b, _neonVirtualBumpers, restitution: 1.05);
          }
          b.angle = math.atan2(b.vy, b.vx);

        case DanmakuBulletKind.abyssPearl:
          if (b.angularCurve != 0 && !b.dissipating) {
            final turn = b.angularCurve * math.exp(-b.age * 0.65) * dt;
            final c = math.cos(turn);
            final s = math.sin(turn);
            final nvx = b.vx * c - b.vy * s;
            final nvy = b.vx * s + b.vy * c;
            b.vx = nvx;
            b.vy = nvy;
          }
          if (b.dissipating) {
            b.vx *= math.exp(-1.5 * dt);
            b.vy *= math.exp(-1.5 * dt);
          }
          final sway = math.sin(b.age * 4.0 + b.wobblePhase) * 0.85;
          b.x += (b.vx + sway) * dt;
          b.y += b.vy * dt;
          b.angle = math.atan2(b.vy, b.vx);

        case DanmakuBulletKind.abyssEgg:
          if (b.dissipating) {
            final sway = math.sin(b.age * 5.0 + b.wobblePhase) * 1.8;
            b.vx *= math.exp(-1.5 * dt);
            b.x += (b.vx + sway) * dt;
            b.y += b.vy * dt;
          } else {
            // Gentle underwater fall + buoyancy wobble + swept by active giant tides.
            // Taper horizontal carry near walls so eggs disperse rather than stacking.
            b.vy = math.min(22.0, b.vy + 16.5 * dt);
            b.vx *= math.exp(-0.55 * dt);
            for (final band in _tidalBands) {
              if (band.isActive && band.region.contains(Offset(b.x, b.y))) {
                final wallTaper = band.direction > 0
                    ? ((23.2 - b.x) / 3.4).clamp(0.0, 1.0)
                    : ((b.x - 2.2) / 3.4).clamp(0.0, 1.0);
                final targetFlow =
                    band.direction * 13.5 * band.intensity * wallTaper;
                b.vx += (targetFlow - b.vx) * math.min(1.0, dt * 3.4);
                if (wallTaper < 0.35) {
                  b.vy = math.min(22.0, b.vy + 5.5 * dt);
                }
              }
            }
            final wobble = math.sin(b.age * 4.4 + b.wobblePhase) * 1.45;
            b.x += (b.vx + wobble) * dt;
            b.y += b.vy * dt;
            if (b.x < 1.95) {
              b.x = 1.95;
              b.vx = b.vx.abs() * 0.55 + 3.6;
              b.vy = math.min(22.0, b.vy + 1.4);
            } else if (b.x > 23.45) {
              b.x = 23.45;
              b.vx = -b.vx.abs() * 0.55 - 3.6;
              b.vy = math.min(22.0, b.vy + 1.4);
            }
            _bounceOffVirtualBumpers(b, _abyssVirtualBumpers, restitution: 0.72);
          }
          b.angle = math.atan2(b.vy, b.vx);
      }

      if (b.x < -3 || b.x > 31 || b.y < -4 || b.y > 59) {
        _bullets.removeAt(i);
        continue;
      }

      // Hybrid graze interaction: visual-only wake / glitch / bubble pop.
      if (hasBall && !b.dissipating) {
        final dx = b.x - bx;
        final dy = b.y - by;
        final d2 = dx * dx + dy * dy;
        if (b.kind == DanmakuBulletKind.abyssEgg) {
          final popReach = b.radius + PinballBall.radius + _eggPopPadding;
          if (d2 <= popReach * popReach) {
            _grazeCount++;
            _spawnEggPop(b);
            _bullets.removeAt(i);
            continue;
          }
        } else if (!b.grazed && d2 <= _whiteGrazeRadius * _whiteGrazeRadius) {
          b.grazed = true;
          b.grazeFlash = 1.0;
          _grazeCount++;
          // Gently part visual petals/decoys around the real ball for readability.
          final dist = math.sqrt(math.max(d2, 0.01));
          b.vx += (dx / dist) * 2.4;
          b.vy += (dy / dist) * 2.4;
          _addSpark(
            DanmakuSpark(
              x: (b.x + bx) * 0.5,
              y: (b.y + by) * 0.5,
              vx: (dx / dist) * 3.5,
              vy: (dy / dist) * 3.5,
              color: switch (b.kind) {
                DanmakuBulletKind.neonDecoy ||
                DanmakuBulletKind.neonLaser => WorldVisualTheme.neon.accent,
                DanmakuBulletKind.abyssPearl => WorldVisualTheme.abyss.accent,
                _ => PinballStyle.gold,
              },
              radius: 0.9,
              maxAge: 0.26,
              isRing: true,
            ),
          );
        }
      }
    }
  }

  void _bounceOffVirtualBumpers(
    DanmakuBullet b,
    List<(double, double, double)> bumpers, {
    required double restitution,
  }) {
    for (final (cx, cy, r) in bumpers) {
      final dx = b.x - cx;
      final dy = b.y - cy;
      final reach = r + b.radius;
      final d2 = dx * dx + dy * dy;
      if (d2 <= reach * reach && d2 > 1e-4) {
        final d = math.sqrt(d2);
        final nx = dx / d;
        final ny = dy / d;
        b.x = cx + nx * (reach + 0.02);
        b.y = cy + ny * (reach + 0.02);
        final dot = b.vx * nx + b.vy * ny;
        if (dot < 0) {
          b.vx -= (1 + restitution) * dot * nx;
          b.vy -= (1 + restitution) * dot * ny;
          if (b.kind == DanmakuBulletKind.neonDecoy &&
              _sparks.length < maxSparks - 2) {
            _addSpark(
              DanmakuSpark(
                x: cx + nx * r,
                y: cy + ny * r,
                vx: nx * 3.0,
                vy: ny * 3.0,
                color: WorldVisualTheme.neon.highlight,
                radius: 0.48,
                maxAge: 0.22,
                isRing: true,
              ),
            );
          }
        }
      }
    }
  }

  void _spawnEggPop(DanmakuBullet egg) {
    _addSpark(
      DanmakuSpark(
        x: egg.x,
        y: egg.y,
        vx: 0,
        vy: 0,
        color: WorldVisualTheme.abyss.accent,
        radius: 1.35,
        maxAge: 0.3,
        isRing: true,
      ),
    );
    for (var k = 0; k < 3; k++) {
      final a = egg.wobblePhase + k * math.pi * 2 / 3;
      _addSpark(
        DanmakuSpark(
          x: egg.x,
          y: egg.y,
          vx: math.cos(a) * 4.5,
          vy: math.sin(a) * 4.5 - 1.5,
          color: k == 0
              ? const Color(0xFFFFF6CF)
              : WorldVisualTheme.abyss.highlight,
          radius: 0.16,
          maxAge: 0.32,
        ),
      );
    }
  }

  void _updateSparks(double dt) {
    for (var i = _sparks.length - 1; i >= 0; i--) {
      final s = _sparks[i];
      s.age += dt;
      if (s.age >= s.maxAge) {
        _sparks.removeAt(i);
        continue;
      }
      s.x += s.vx * dt;
      s.y += s.vy * dt;
      s.vx *= math.exp(-2.8 * dt);
      s.vy *= math.exp(-2.8 * dt);
    }
  }

  void _addSpark(DanmakuSpark spark) {
    if (_sparks.length >= maxSparks) {
      _sparks.removeAt(0);
    }
    _sparks.add(spark);
  }

  Color _selectBulletSparkColor(DanmakuBullet b) => switch (b.kind) {
    DanmakuBulletKind.gardenPetal => switch (b.palette) {
      0 => const Color(0xFFFFA6E6),
      1 => const Color(0xFFD2A6FF),
      _ => const Color(0xFFFFE49A),
    },
    DanmakuBulletKind.gardenOrb => const Color(0xFFFFF0B8),
    DanmakuBulletKind.neonDecoy => WorldVisualTheme.neon.accent,
    DanmakuBulletKind.neonLaser => WorldVisualTheme.neon.highlight,
    DanmakuBulletKind.abyssEgg => WorldVisualTheme.abyss.accent,
    DanmakuBulletKind.abyssPearl => WorldVisualTheme.abyss.highlight,
  };

  double _sampleUnit() {
    var x = _rngState;
    x ^= (x << 13) & 0xFFFFFFFF;
    x ^= (x >>> 17) & 0xFFFFFFFF;
    x ^= (x << 5) & 0xFFFFFFFF;
    _rngState = x == 0 ? 0x5A17C3E9 : x;
    return (_rngState & 0xFFFFFF) / 0x1000000;
  }

  static bool _crossesRect(Vector2 from, Vector2 to, Rect rect) {
    var minT = 0.0;
    var maxT = 1.0;
    bool clip(double delta, double low, double high) {
      if (delta == 0) return low <= 0 && high >= 0;
      final t1 = low / delta;
      final t2 = high / delta;
      minT = math.max(minT, math.min(t1, t2));
      maxT = math.min(maxT, math.max(t1, t2));
      return minT <= maxT;
    }

    return clip(to.x - from.x, rect.left - from.x, rect.right - from.x) &&
        clip(to.y - from.y, rect.top - from.y, rect.bottom - from.y);
  }
}

/// Floor-level renderer for expanded Abyssal giant tidal bands (`priority: 2`).
class AbyssTidalOverlay extends Component
    with HasGameReference<MonPinballGame> {
  AbyssTidalOverlay(this.controller) : super(priority: 2);

  final WorldDanmakuController controller;

  @override
  void render(Canvas canvas) {
    if (!controller.isEnabled || controller.world != PinballWorld.abyss) return;
    final elapsed = controller.elapsed;
    canvas.save();
    canvas.clipRRect(MoonlitTable.playfield);
    for (final band in controller.tidalBands) {
      if (!band.isActive) continue;
      _drawTidalBand(canvas, band, elapsed);
    }
    canvas.restore();
  }

  void _drawTidalBand(Canvas canvas, AbyssTidalBand band, double elapsed) {
    final alpha = band.intensity.clamp(0.0, 1.0);
    final region = band.region;
    final warning = band.warning;
    final blink = warning
        ? 0.45 + 0.55 * math.sin(elapsed * 28).abs()
        : 0.0;
    final surge = band.surgeFlash;
    final dir = band.direction;
    final frame = RRect.fromRectAndRadius(region, const Radius.circular(0.85));

    canvas.drawRRect(
      frame,
      Paint()
        ..shader = LinearGradient(
          begin: dir > 0 ? Alignment.centerLeft : Alignment.centerRight,
          end: dir > 0 ? Alignment.centerRight : Alignment.centerLeft,
          colors: warning
              ? [
                  const Color(
                    0xFFFFD45C,
                  ).withValues(alpha: (0.12 + blink * 0.12) * alpha),
                  const Color(
                    0xFFFFB833,
                  ).withValues(alpha: (0.22 + blink * 0.22) * alpha),
                ]
              : [
                  const Color(0x160D4B58).withValues(alpha: 0.24 * alpha),
                  Color.lerp(
                    const Color(0xFF28C9BE),
                    const Color(0xFF7CFBF0),
                    surge,
                  )!.withValues(alpha: (0.28 + surge * 0.2) * alpha),
                ],
        ).createShader(region),
    );

    canvas.drawRRect(
      frame,
      PinballStyle.createStrokePaint(
        (warning
                ? Color.lerp(
                    const Color(0xFFFFCC47),
                    const Color(0xFFFFFFFF),
                    blink * 0.45,
                  )!
                : Color.lerp(
                    WorldVisualTheme.abyss.accent,
                    const Color(0xFFFFFFFF),
                    surge * 0.55,
                  )!)
            .withValues(alpha: (warning ? 0.72 : 0.42 + surge * 0.35) * alpha),
        (warning ? 0.11 : 0.07) + surge * 0.035,
      ),
    );

    final coreColor = (warning
            ? Color.lerp(
                const Color(0xFFFFCC47),
                const Color(0xFFFFFFFF),
                blink * 0.5,
              )!
            : Color.lerp(
                const Color(0xFF7BF7EC),
                const Color(0xFFFFFFFF),
                surge * 0.5,
              )!)
        .withValues(alpha: 0.85 * alpha);
    final glowStroke = PinballStyle.createStrokePaint(
      (warning ? const Color(0xFFFFD859) : const Color(0xFF39D9CC)).withValues(
        alpha: (0.18 + surge * 0.16) * alpha,
      ),
      0.3 + surge * 0.08,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    );
    final coreStroke = PinballStyle.createStrokePaint(
      coreColor,
      0.085 + surge * 0.025,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    );

    canvas.save();
    canvas.clipRRect(frame.deflate(0.08));
    final rows = region.height >= 9.0 ? 5 : 4;
    final leftX = region.left + 0.4;
    final rightX = region.right - 0.4;
    final spanX = rightX - leftX;
    const segments = 24;
    final stepX = spanX / segments;

    for (var row = 0; row < rows; row++) {
      final yFrac = (row + 0.5) / rows;
      final baseY = region.top + region.height * yFrac;
      final scroll = elapsed * dir * 5.2 + row * 1.4;
      final path = Path();
      for (var s = 0; s <= segments; s++) {
        final x = leftX + s * stepX;
        final y = baseY + math.sin((x - leftX) * 0.78 - scroll) * 0.28;
        if (s == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, glowStroke);
      canvas.drawPath(path, coreStroke);

      for (var head = 0; head < 4; head++) {
        final pos =
            (head * (spanX / 4) + row * 1.3 + elapsed * dir * 4.4) % spanX;
        final x = leftX + (pos < 0 ? pos + spanX : pos);
        final y = baseY + math.sin((x - leftX) * 0.78 - scroll) * 0.28;
        final arrow = Path()
          ..moveTo(x - dir * 0.42, y - 0.3)
          ..lineTo(x + dir * 0.28, y)
          ..lineTo(x - dir * 0.42, y + 0.3);
        canvas.drawPath(arrow, glowStroke);
        canvas.drawPath(arrow, coreStroke);
      }
    }

    if (surge > 0 && band.splashPosition != null) {
      final origin = band.splashPosition!;
      final sDir = band.splashDirection;
      final spread = 1 - surge;
      final wake = PinballStyle.createStrokePaint(
        const Color(0xFFFFFFFF).withValues(alpha: (surge * 0.85 * alpha).clamp(0, 1)),
        0.11,
        cap: StrokeCap.round,
        join: StrokeJoin.round,
      );
      for (var i = 0; i < 2; i++) {
        final reach = 1.2 + i * 0.65 + spread * 1.2;
        final halfSpan = 0.48 + i * 0.18 + spread * 0.26;
        final tipX = origin.dx + sDir * reach;
        canvas.drawPath(
          Path()
            ..moveTo(tipX - sDir * 0.42, origin.dy - halfSpan)
            ..lineTo(tipX, origin.dy)
            ..lineTo(tipX - sDir * 0.42, origin.dy + halfSpan),
          wake,
        );
      }
    }
    canvas.restore();

    // Bottom timer progress bar showing time until flow reversal.
    final barLeft = region.left + 0.8;
    final barRight = region.right - 0.8;
    final barY = region.bottom - 0.36;
    canvas.drawLine(
      Offset(barLeft, barY),
      Offset(barRight, barY),
      PinballStyle.createStrokePaint(
        const Color(0x8804161D).withValues(alpha: 0.6 * alpha),
        0.13,
        cap: StrokeCap.round,
      ),
    );
    canvas.drawLine(
      Offset(barLeft, barY),
      Offset(barLeft + (barRight - barLeft) * band.cycleRemaining, barY),
      PinballStyle.createStrokePaint(coreColor, 0.1, cap: StrokeCap.round),
    );
  }
}

/// Renders sentient Neon Sentinel Drones above obstacles and below the ball.
class NeonDroneLayer extends Component with HasGameReference<MonPinballGame> {
  NeonDroneLayer(this.controller) : super(priority: 12);

  final WorldDanmakuController controller;

  @override
  void render(Canvas canvas) {
    if (!controller.isEnabled || controller.world != PinballWorld.neon) return;
    final time = controller.elapsed;
    for (final drone in controller.drones) {
      _drawDrone(canvas, drone, time);
    }
  }

  void _drawDrone(Canvas canvas, NeonSentinelDrone drone, double time) {
    final stunned = drone.state == NeonDroneState.stunned;
    final alert =
        drone.state == NeonDroneState.intercept ||
        drone.state == NeonDroneState.harass;
    const theme = WorldVisualTheme.neon;
    const r = NeonSentinelDrone.radius;

    canvas.save();
    canvas.translate(drone.x, drone.y);

    // Subtle targeting ring when locking onto or harassing the ball.
    if (alert) {
      final lockRadius = r + 0.45 + math.sin(time * 9 + drone.id) * 0.08;
      final lockPaint = PinballStyle.createStrokePaint(
        (drone.state == NeonDroneState.intercept
                ? PinballStyle.coral
                : theme.accent)
            .withValues(alpha: 0.58),
        0.075,
        cap: StrokeCap.round,
      );
      for (var i = 0; i < 4; i++) {
        final start = time * 1.8 + i * math.pi / 2 + 0.28;
        canvas.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: lockRadius),
          start,
          math.pi / 2 - 0.56,
          false,
          lockPaint,
        );
      }
    }

    // Dark silhouette backing keeps the drone readable over floor circuits.
    canvas.drawCircle(Offset.zero, r + 0.24, PinballStyle.silhouettePaint);
    canvas.drawCircle(
      const Offset(0, 0.12),
      r,
      Paint()..color = const Color(0xCC030510),
    );

    // Tilt chassis slightly with horizontal velocity (or spin while stunned).
    final tilt = stunned
        ? time * 9.0 + drone.id
        : (drone.vx * 0.032).clamp(-0.28, 0.28);
    canvas.save();
    canvas.rotate(tilt);

    // Twin side thruster pods.
    for (final side in const [-1.0, 1.0]) {
      final pod = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(side * 0.96, 0.08), width: 0.34, height: 0.82),
        const Radius.circular(0.14),
      );
      canvas.drawRRect(
        pod,
        theme.createMetalPaint(pod.outerRect),
      );
      if (!stunned) {
        final jet = 0.24 + 0.1 * math.sin(time * 24 + drone.id + side);
        canvas.drawLine(
          Offset(side * 0.96, 0.5),
          Offset(side * 0.96, 0.5 + jet),
          PinballStyle.createStrokePaint(
            alert ? theme.highlight : theme.accent,
            0.14,
            cap: StrokeCap.round,
          ),
        );
      }
    }

    // Hexagonal armored cyber body.
    final hex = Path();
    for (var i = 0; i < 6; i++) {
      final a = -math.pi / 2 + i * math.pi / 3;
      final p = Offset(math.cos(a), math.sin(a)) * r;
      if (i == 0) {
        hex.moveTo(p.dx, p.dy);
      } else {
        hex.lineTo(p.dx, p.dy);
      }
    }
    hex.close();
    canvas.drawPath(
      hex,
      theme.createMetalPaint(Rect.fromCircle(center: Offset.zero, radius: r)),
    );
    canvas.drawPath(
      hex,
      PinballStyle.createStrokePaint(
        stunned
            ? PinballStyle.muted.withValues(alpha: 0.45)
            : Color.lerp(
                alert ? theme.highlight : theme.accent,
                const Color(0xFFFFFFFF),
                drone.flash,
              )!,
        0.09,
        join: StrokeJoin.round,
      ),
    );
    canvas.restore();

    // Inner visor housing + sentient eye tracking the real pinball.
    canvas.drawCircle(
      Offset.zero,
      r * 0.62,
      Paint()..color = const Color(0xFF140826),
    );
    if (stunned) {
      final progress = 1 - (drone.stunRemaining / 1.8).clamp(0.0, 1.0);
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: r * 0.48),
        -math.pi / 2,
        math.pi * 2 * progress,
        false,
        PinballStyle.createStrokePaint(
          PinballStyle.cyan,
          0.11,
          cap: StrokeCap.round,
        ),
      );
    } else {
      final eyeOffset =
          Offset(math.cos(drone.lookAngle), math.sin(drone.lookAngle)) * 0.24;
      final eyeColor = drone.state == NeonDroneState.intercept
          ? PinballStyle.coral
          : drone.state == NeonDroneState.harass
          ? theme.accent
          : PinballStyle.cyan;
      canvas.drawCircle(
        eyeOffset,
        0.34,
        Paint()..color = eyeColor.withValues(alpha: 0.35),
      );
      canvas.drawCircle(
        eyeOffset,
        0.22,
        Paint()..color = eyeColor,
      );
      canvas.drawCircle(
        eyeOffset - const Offset(0.05, 0.05),
        0.09,
        Paint()..color = const Color(0xFFFFFFFF),
      );
    }

    if (drone.flash > 0) {
      canvas.drawCircle(
        Offset.zero,
        r + 0.14,
        PinballStyle.createStrokePaint(
          const Color(0xFFFFFFFF).withValues(alpha: (drone.flash * 0.85).clamp(0, 1)),
          0.12,
        ),
      );
    }

    canvas.restore();
  }
}

/// Renders all world danmaku projectiles above obstacles and below the real ball.
class WorldDanmakuLayer extends Component
    with HasGameReference<MonPinballGame> {
  WorldDanmakuLayer(this.controller) : super(priority: 65);

  final WorldDanmakuController controller;

  static final _petalPath = Path()
    ..moveTo(0.56, 0)
    ..cubicTo(0.16, -0.34, -0.38, -0.32, -0.44, 0)
    ..cubicTo(-0.38, 0.32, 0.16, 0.34, 0.56, 0)
    ..close();

  // Pre-built no-blur radial shaders: per-bullet fade mutates only Paint.color alpha.
  static final List<Paint> _petalHalos = [
    Paint()
      ..shader = ui.Gradient.radial(Offset.zero, 0.82, const [
        Color(0x99FF64C8),
        Color(0x00FF64C8),
      ]),
    Paint()
      ..shader = ui.Gradient.radial(Offset.zero, 0.82, const [
        Color(0x99BE66FF),
        Color(0x00BE66FF),
      ]),
    Paint()
      ..shader = ui.Gradient.radial(Offset.zero, 0.82, const [
        Color(0x99FFD46B),
        Color(0x00FFD46B),
      ]),
  ];

  static final List<Paint> _petalBodies = [
    Paint()
      ..shader = ui.Gradient.radial(
        const Offset(0.12, 0),
        0.62,
        const [Color(0xFFFFFFFF), Color(0xFFFFA8E6), Color(0xFFD63B9E)],
        const [0, 0.45, 1],
      ),
    Paint()
      ..shader = ui.Gradient.radial(
        const Offset(0.12, 0),
        0.62,
        const [Color(0xFFFFF5FF), Color(0xFFD994FF), Color(0xFF833AD4)],
        const [0, 0.45, 1],
      ),
    Paint()
      ..shader = ui.Gradient.radial(
        const Offset(0.12, 0),
        0.62,
        const [Color(0xFFFFFFF2), Color(0xFFFFE49A), Color(0xFFD29332)],
        const [0, 0.45, 1],
      ),
  ];

  static final List<Color> _petalTrailColors = const [
    Color(0xFFFFA4E2),
    Color(0xFFD6AAFF),
    Color(0xFFFFE599),
  ];

  static final _trailPaint = Paint()
    ..strokeWidth = 0.065
    ..strokeCap = StrokeCap.round;

  static final _fillPaint = Paint();
  static final _strokePaint = Paint()..style = PaintingStyle.stroke;

  @override
  void render(Canvas canvas) {
    if (!controller.isEnabled) return;
    canvas.save();
    canvas.clipRRect(MoonlitTable.playfield);
    if (controller.world == PinballWorld.garden &&
        controller.magicCircleAlpha > 0.02) {
      _drawGardenMagicCircle(canvas);
    } else if (controller.world == PinballWorld.neon &&
        controller.bossAuraAlpha > 0.02) {
      _drawNeonBossMatrix(canvas);
    } else if (controller.world == PinballWorld.abyss &&
        controller.bossAuraAlpha > 0.02) {
      _drawAbyssBossResonance(canvas);
    }
    for (final b in controller.bullets) {
      switch (b.kind) {
        case DanmakuBulletKind.gardenPetal:
          _drawGardenPetal(canvas, b);
        case DanmakuBulletKind.gardenOrb:
          _drawGardenOrb(canvas, b);
        case DanmakuBulletKind.neonDecoy:
          _drawNeonDecoy(canvas, b);
        case DanmakuBulletKind.neonLaser:
          _drawNeonLaser(canvas, b);
        case DanmakuBulletKind.abyssEgg:
          _drawAbyssEgg(canvas, b);
        case DanmakuBulletKind.abyssPearl:
          _drawAbyssPearl(canvas, b);
      }
    }
    canvas.restore();
  }

  void _drawNeonBossMatrix(Canvas canvas) {
    final alpha = controller.bossAuraAlpha * 0.48;
    final origin = controller.emitterOrigin;
    final t = controller.elapsed;
    final r = 3.1 + math.sin(t * 4.2) * 0.16;

    canvas.save();
    canvas.translate(origin.x, origin.y);
    canvas.rotate(-t * 0.85);
    final hex = Path();
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3;
      final p = Offset(math.cos(a), math.sin(a)) * r;
      if (i == 0) {
        hex.moveTo(p.dx, p.dy);
      } else {
        hex.lineTo(p.dx, p.dy);
      }
    }
    hex.close();
    _strokePaint
      ..color = WorldVisualTheme.neon.accent.withValues(alpha: alpha)
      ..strokeWidth = 0.07;
    canvas.drawPath(hex, _strokePaint);
    canvas.restore();

    for (final side in const [-1.0, 1.0]) {
      final turbine = Offset(origin.x + side * 5.3, origin.y - 1.8);
      final pulseR = 1.25 + ((t * 1.4 + (side > 0 ? 0.5 : 0)) % 1) * 0.85;
      _strokePaint
        ..color = WorldVisualTheme.neon.highlight.withValues(
          alpha: alpha * (1.2 - (pulseR - 1.25) / 0.85).clamp(0.0, 1.0),
        )
        ..strokeWidth = 0.06;
      canvas.drawCircle(turbine, pulseR, _strokePaint);
    }
  }

  void _drawAbyssBossResonance(Canvas canvas) {
    final alpha = controller.bossAuraAlpha * 0.45;
    final origin = controller.emitterOrigin;
    final t = controller.elapsed;
    for (var ring = 0; ring < 2; ring++) {
      final phase = (t * 0.75 + ring * 0.5) % 1;
      final r = 1.9 + phase * 3.4;
      _strokePaint
        ..color = (ring == 0
                ? WorldVisualTheme.abyss.accent
                : WorldVisualTheme.abyss.highlight)
            .withValues(alpha: alpha * (1 - phase))
        ..strokeWidth = 0.075;
      canvas.drawCircle(Offset(origin.x, origin.y), r, _strokePaint);
    }
  }

  void _drawGardenMagicCircle(Canvas canvas) {
    final alpha = controller.magicCircleAlpha * 0.42;
    final origin = controller.emitterOrigin;
    final t = controller.elapsed;
    final radius = 3.2 + math.sin(t * 2.4) * 0.18;

    canvas.save();
    canvas.translate(origin.x, origin.y);
    canvas.rotate(t * 0.55);
    _strokePaint
      ..color = PinballStyle.gold.withValues(alpha: alpha)
      ..strokeWidth = 0.065;
    canvas.drawCircle(Offset.zero, radius, _strokePaint);
    _strokePaint
      ..color = const Color(0xFFD29BFF).withValues(alpha: alpha * 0.9)
      ..strokeWidth = 0.045;
    canvas.drawCircle(Offset.zero, radius * 0.78, _strokePaint);

    // 8-point Touhou lunar star geometry.
    final star = Path();
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      final outer = Offset(math.cos(a), math.sin(a)) * radius;
      final next = a + math.pi / 8;
      final inner = Offset(math.cos(next), math.sin(next)) * (radius * 0.72);
      if (i == 0) {
        star.moveTo(outer.dx, outer.dy);
      } else {
        star.lineTo(outer.dx, outer.dy);
      }
      star.lineTo(inner.dx, inner.dy);
    }
    star.close();
    canvas.drawPath(star, _strokePaint);
    canvas.restore();
  }

  void _drawGardenPetal(Canvas canvas, DanmakuBullet b) {
    final fadeIn = (b.age / 0.18).clamp(0.0, 1.0);
    final fadeWindow = b.dissipating ? 0.85 : 0.7;
    final fadeOut = ((b.maxAge - b.age) / fadeWindow).clamp(0.0, 1.0);
    final opacity = fadeIn * fadeOut;
    if (opacity <= 0.01) return;

    final palette = b.palette % 3;
    canvas.save();
    canvas.translate(b.x, b.y);
    canvas.rotate(b.angle);

    _trailPaint
      ..strokeWidth = 0.065
      ..color = _petalTrailColors[palette].withValues(
        alpha: opacity * 0.36,
      );
    canvas.drawLine(const Offset(-1.25, 0), const Offset(-0.42, 0), _trailPaint);

    final halo = _petalHalos[palette];
    halo.color = Color.fromRGBO(0, 0, 0, opacity * 0.9);
    canvas.drawCircle(const Offset(0.06, 0), 0.78, halo);

    final body = _petalBodies[palette];
    body.color = Color.fromRGBO(0, 0, 0, opacity);
    canvas.drawPath(_petalPath, body);

    if (b.grazeFlash > 0) {
      _fillPaint.color = const Color(0xFFFFFFFF).withValues(
        alpha: (b.grazeFlash * 0.85 * opacity).clamp(0, 1),
      );
      canvas.drawPath(_petalPath, _fillPaint);
    }
    canvas.restore();
  }

  void _drawGardenOrb(Canvas canvas, DanmakuBullet b) {
    final fadeIn = (b.age / 0.15).clamp(0.0, 1.0);
    final fadeWindow = b.dissipating ? 0.85 : 0.6;
    final fadeOut = ((b.maxAge - b.age) / fadeWindow).clamp(0.0, 1.0);
    final opacity = fadeIn * fadeOut;
    if (opacity <= 0.01) return;

    final rimColor = b.palette == 0
        ? const Color(0xFFFFD86E)
        : const Color(0xFF7BF5E6);
    final center = Offset(b.x, b.y);
    _fillPaint.color = rimColor.withValues(alpha: opacity * 0.3);
    canvas.drawCircle(center, b.radius * 1.9, _fillPaint);
    _fillPaint.color = rimColor.withValues(alpha: opacity * 0.92);
    canvas.drawCircle(center, b.radius, _fillPaint);
    _fillPaint.color = const Color(0xFFFFFFFF).withValues(alpha: opacity * 0.95);
    canvas.drawCircle(center, b.radius * 0.56, _fillPaint);
  }

  void _drawNeonDecoy(Canvas canvas, DanmakuBullet b) {
    final fadeIn = (b.age / 0.16).clamp(0.0, 1.0);
    final fadeWindow = b.dissipating ? 0.85 : 0.55;
    final fadeOut = ((b.maxAge - b.age) / fadeWindow).clamp(0.0, 1.0);
    final shimmer = 0.58 + 0.12 * math.sin(b.age * 16 + b.wobblePhase);
    final opacity = (fadeIn * fadeOut * shimmer).clamp(0.0, 0.85);
    if (opacity <= 0.01) return;

    final rimColor = switch (b.palette) {
      0 => WorldVisualTheme.neon.accent,
      1 => WorldVisualTheme.neon.highlight,
      _ => const Color(0xFFE7ECFF),
    };
    final r = b.radius;

    canvas.save();
    canvas.translate(b.x, b.y);

    // Faux speed tail closely resembling PinballBall's trail.
    final speed2 = b.vx * b.vx + b.vy * b.vy;
    if (speed2 > 6) {
      final speed = math.sqrt(speed2);
      final ux = b.vx / speed;
      final uy = b.vy / speed;
      final tailLen = (speed * 0.048).clamp(0.25, 2.7);
      final tail = Offset(-ux * tailLen, -uy * tailLen);
      final side = Offset(-uy, ux) * 0.3;
      canvas.drawPath(
        Path()
          ..moveTo(tail.dx, tail.dy)
          ..lineTo(side.dx, side.dy)
          ..lineTo(-side.dx, -side.dy)
          ..close(),
        _fillPaint..color = rimColor.withValues(alpha: opacity * 0.32),
      );
    }

    // Translucent pinball-lookalike body with crisp holo outline.
    _fillPaint.color = const Color(0xFF140924).withValues(alpha: opacity * 0.65);
    canvas.drawCircle(Offset.zero, r + 0.09, _fillPaint);
    _fillPaint.color = const Color(0xFFEAE3CF).withValues(alpha: opacity * 0.72);
    canvas.drawCircle(Offset.zero, r, _fillPaint);
    _fillPaint.color = const Color(0xFFFFF8DC).withValues(alpha: opacity * 0.85);
    canvas.drawCircle(Offset(-r * 0.2, -r * 0.2), r * 0.55, _fillPaint);
    _fillPaint.color = const Color(0xFFFFFFFF).withValues(alpha: opacity * 0.92);
    canvas.drawCircle(Offset(-r * 0.28, -r * 0.28), r * 0.24, _fillPaint);

    // Subtle holographic ring & glitch flash on graze so sharp eyes distinguish it.
    _strokePaint
      ..color = rimColor.withValues(
        alpha: (opacity * (0.65 + b.grazeFlash * 0.35)).clamp(0, 1),
      )
      ..strokeWidth = 0.075 + b.grazeFlash * 0.08;
    canvas.drawCircle(Offset.zero, r + 0.04, _strokePaint);
    if (b.grazeFlash > 0.1) {
      canvas.drawLine(
        Offset(-r * 1.15, 0),
        Offset(r * 1.15, 0),
        _strokePaint..color = const Color(0xFFFFFFFF).withValues(alpha: b.grazeFlash),
      );
    }

    canvas.restore();
  }

  void _drawNeonLaser(Canvas canvas, DanmakuBullet b) {
    final fadeIn = (b.age / 0.12).clamp(0.0, 1.0);
    final fadeWindow = b.dissipating ? 0.85 : 0.45;
    final fadeOut = ((b.maxAge - b.age) / fadeWindow).clamp(0.0, 1.0);
    final opacity = fadeIn * fadeOut;
    if (opacity <= 0.01) return;

    final color = switch (b.palette) {
      0 => WorldVisualTheme.neon.accent,
      1 => const Color(0xFFD06BFF),
      _ => WorldVisualTheme.neon.highlight,
    };

    canvas.save();
    canvas.translate(b.x, b.y);
    canvas.rotate(b.angle);

    _trailPaint
      ..color = color.withValues(alpha: opacity * 0.34)
      ..strokeWidth = 0.34;
    canvas.drawLine(const Offset(-1.25, 0), const Offset(0.55, 0), _trailPaint);

    final dart = Path()
      ..moveTo(0.75, 0)
      ..lineTo(-0.35, -0.24)
      ..lineTo(-0.12, 0)
      ..lineTo(-0.35, 0.24)
      ..close();
    _fillPaint.color = color.withValues(alpha: opacity * 0.92);
    canvas.drawPath(dart, _fillPaint);
    _trailPaint
      ..color = const Color(0xFFFFFFFF).withValues(alpha: opacity * 0.95)
      ..strokeWidth = 0.095;
    canvas.drawLine(const Offset(-0.45, 0), const Offset(0.62, 0), _trailPaint);

    canvas.restore();
  }

  void _drawAbyssEgg(Canvas canvas, DanmakuBullet b) {
    final fadeIn = (b.age / 0.18).clamp(0.0, 1.0);
    final fadeWindow = b.dissipating ? 0.85 : 0.65;
    final fadeOut = ((b.maxAge - b.age) / fadeWindow).clamp(0.0, 1.0);
    final opacity = fadeIn * fadeOut;
    if (opacity <= 0.01) return;

    final r = b.radius;
    final wobble = math.sin(b.age * 5.0 + b.wobblePhase) * 0.06;
    final tint = switch (b.palette) {
      0 => WorldVisualTheme.abyss.accent,
      1 => WorldVisualTheme.abyss.highlight,
      _ => const Color(0xFFE8C87A),
    };

    canvas.save();
    canvas.translate(b.x, b.y);
    canvas.scale(1 + wobble, 1 - wobble * 0.7);

    // Subtle deep-sea silhouette rim.
    _fillPaint.color = const Color(0xFF041418).withValues(alpha: opacity * 0.62);
    canvas.drawCircle(Offset.zero, r + 0.09, _fillPaint);

    // Translucent gelatinous outer egg membrane.
    _fillPaint.color = Color.lerp(
      const Color(0xFFD6EADF),
      tint,
      0.34,
    )!.withValues(alpha: opacity * 0.56);
    canvas.drawCircle(Offset.zero, r, _fillPaint);

    // Luminous ivory-gold yolk nucleus mirroring the pinball's pearl glow.
    final yolkOffset = Offset(-r * 0.1, -r * 0.08);
    _fillPaint.color = const Color(0xFFE8D8A6).withValues(alpha: opacity * 0.82);
    canvas.drawCircle(yolkOffset, r * 0.64, _fillPaint);
    _fillPaint.color = const Color(0xFFFFF7D8).withValues(alpha: opacity * 0.9);
    canvas.drawCircle(yolkOffset - Offset(r * 0.12, r * 0.12), r * 0.36, _fillPaint);

    // Tiny bioluminescent embryo dot & crisp water specular highlight.
    _fillPaint.color = tint.withValues(alpha: opacity * 0.85);
    canvas.drawCircle(Offset(r * 0.2, r * 0.18), r * 0.16, _fillPaint);
    _fillPaint.color = const Color(0xFFFFFFFF).withValues(alpha: opacity * 0.92);
    canvas.drawCircle(Offset(-r * 0.3, -r * 0.32), r * 0.18, _fillPaint);

    _strokePaint
      ..color = tint.withValues(alpha: opacity * 0.55)
      ..strokeWidth = 0.06;
    canvas.drawCircle(Offset.zero, r, _strokePaint);

    canvas.restore();
  }

  void _drawAbyssPearl(Canvas canvas, DanmakuBullet b) {
    final fadeIn = (b.age / 0.16).clamp(0.0, 1.0);
    final fadeWindow = b.dissipating ? 0.85 : 0.6;
    final fadeOut = ((b.maxAge - b.age) / fadeWindow).clamp(0.0, 1.0);
    final opacity = fadeIn * fadeOut;
    if (opacity <= 0.01) return;

    final color = switch (b.palette) {
      0 => WorldVisualTheme.abyss.accent,
      1 => WorldVisualTheme.abyss.highlight,
      _ => const Color(0xFFFFE599),
    };
    final center = Offset(b.x, b.y);
    final r = b.radius;

    _fillPaint.color = color.withValues(alpha: opacity * 0.28);
    canvas.drawCircle(center, r * 1.85, _fillPaint);
    _fillPaint.color = const Color(0xFF04181E).withValues(alpha: opacity * 0.72);
    canvas.drawCircle(center, r + 0.07, _fillPaint);
    _fillPaint.color = color.withValues(alpha: opacity * 0.92);
    canvas.drawCircle(center, r, _fillPaint);
    _fillPaint.color = const Color(0xFFFFFFFF).withValues(alpha: opacity * 0.95);
    canvas.drawCircle(center - Offset(r * 0.22, r * 0.22), r * 0.42, _fillPaint);
    _strokePaint
      ..color = const Color(0xFFFFFFFF).withValues(alpha: opacity * 0.55)
      ..strokeWidth = 0.055;
    canvas.drawCircle(center, r, _strokePaint);
  }
}

/// Renders graze, egg-pop, drone-stun, and Spell Break sparks above the ball.
class DanmakuSparkLayer extends Component
    with HasGameReference<MonPinballGame> {
  DanmakuSparkLayer(this.controller) : super(priority: 85);

  final WorldDanmakuController controller;
  final _fill = Paint();
  final _stroke = Paint()..style = PaintingStyle.stroke;

  @override
  void render(Canvas canvas) {
    if (!controller.isEnabled && controller.sparks.isEmpty) return;
    canvas.save();
    canvas.clipRRect(MoonlitTable.playfield);
    for (final s in controller.sparks) {
      final t = (s.age / s.maxAge).clamp(0.0, 1.0);
      final alpha = (1 - t).clamp(0.0, 1.0);
      if (alpha <= 0.01) continue;
      final center = Offset(s.x, s.y);
      if (s.isRing) {
        _stroke
          ..color = s.color.withValues(alpha: alpha * 0.85)
          ..strokeWidth = 0.08 + (1 - t) * 0.09;
        canvas.drawCircle(center, 0.25 + s.radius * t, _stroke);
      } else {
        _fill.color = s.color.withValues(alpha: alpha * 0.92);
        canvas.drawCircle(center, s.radius * (1 - t * 0.45), _fill);
        _fill.color = const Color(0xFFFFFFFF).withValues(alpha: alpha * 0.8);
        canvas.drawCircle(center, s.radius * 0.42 * (1 - t * 0.45), _fill);
      }
    }
    canvas.restore();
  }
}

/// Describes each world's active danmaku/hazard behavior for HUD and pause guides.
String selectDanmakuHint(PinballWorld world, PinballDifficulty difficulty) {
  if (!difficulty.hasDanmaku) {
    return 'EASY 난이도 · 탄막과 특수 이변 없이 기본 장치에 집중할 수 있습니다.';
  }
  final tierName = difficulty.danmakuLabel;
  return switch (world) {
    PinballWorld.garden =>
      '[$tierName] 동심원 꽃잎 탄막이 보드 전역으로 펼쳐집니다. 공이 스치면 파동이 일고, 보스 방어막을 깨면 탄막이 일제 소거됩니다.',
    PinballWorld.neon =>
      '[$tierName] 반투명 페이크탄과 자율 이동 드론이 경로를 방해하며, 보스전에서는 네온 감시자가 플라즈마 침탄을 추가 발사합니다. 드론을 치면 기절시키며 +1,500점!',
    PinballWorld.abyss =>
      '[$tierName] 대조류가 보드 전체 폭으로 확장되고 물고기 알이 산란·낙하하며, 보스전에서는 심연의 파수꾼이 진주 탄막을 추가 방출합니다.',
  };
}
