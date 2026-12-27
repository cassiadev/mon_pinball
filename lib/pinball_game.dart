import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/input.dart';
import 'package:flame_forge2d/flame_forge2d.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'pinball_style.dart';
import 'moonlit_table.dart';
import 'boss_encounter.dart';
import 'moonlit_boss.dart';
import 'pinball_progress.dart';
import 'journey_table.dart';
import 'journey_boss.dart';
import 'world_obstacles.dart';
import 'world_devices.dart';
import 'world_danmaku.dart';

class PinballSnapshot {
  const PinballSnapshot({
    required this.score,
    required this.lives,
    required this.launchCharge,
    required this.status,
    required this.gameOver,
    this.bossHealth = 16000,
    this.bossMaxHealth = 16000,
    this.bossDefeated = false,
    this.combo = 0,
  });

  final int score;
  final int lives;
  final double launchCharge;
  final String status;
  final bool gameOver;
  final int bossHealth;
  final int bossMaxHealth;
  final bool bossDefeated;
  final int combo;
}

class MonPinballGame extends Forge2DGame with KeyboardEvents {
  MonPinballGame({RunConfiguration? configuration, this.progress})
    : _configuration = configuration,
      hud = ValueNotifier<PinballSnapshot>(
        const PinballSnapshot(
          score: 0,
          lives: _initialLives,
          launchCharge: 0,
          status: 'Drag right plunger',
          gameOver: false,
        ),
      ),
      super(gravity: Vector2(0, 36), zoom: 12) {
    if (configuration != null) {
      _lives = configuration.difficulty.balls;
      _status = '오른쪽 발사대를 아래로 당기세요';
      _configureEncounter();
    }
  }

  static const double boardWidth = 28;
  static const double boardHeight = 56;
  static const int _initialLives = 3;

  /// Share of the game viewport the board occupies, leaving room for trim.
  static const double boardFill = 0.96;

  /// Maps a board point to the game widget's local coordinates.
  static Offset boardToViewport(Offset board, Size viewport) {
    final zoom =
        math.min(viewport.width / boardWidth, viewport.height / boardHeight) *
        boardFill;
    return viewport.center(Offset.zero) +
        (board - const Offset(boardWidth / 2, boardHeight / 2)) * zoom;
  }

  /// The plunger lane between its inner wall and the right wall, in board
  /// units; its bottom is the plunger face the waiting ball rests on.
  static const launchLane = Rect.fromLTRB(24.4, 21, 26.9, 46.2);

  /// How far a full pull draws the plunger head (and the waiting ball) down.
  static const double plungerTravel = 2.2;

  /// One continuous boundary, so no two wall pieces meet at a ball-sized gap:
  /// left inlane guide, rounded top, right wall and the plunger face.
  static final List<Vector2> outerWall = [
    // The guide ends just above the flipper's top face, right of its pivot,
    // so a rolling ball drops onto the flipper instead of cradling beside it.
    Vector2(7.1, 50.95),
    Vector2(1.1, 44),
    ..._buildArc(Vector2(5.1, 4.6), math.pi, math.pi * 1.5),
    ..._buildArc(Vector2(22.9, 4.6), math.pi * 1.5, math.pi * 2),
    Vector2(26.9, launchLane.bottom),
    Vector2(launchLane.left, launchLane.bottom),
  ];

  /// The lane's inner wall runs straight into the right inlane guide, which
  /// mirrors the left guide about the shared centre line x = 14.
  static final List<Vector2> laneWall = [
    Vector2(launchLane.left, launchLane.top),
    Vector2(launchLane.left, 46.896),
    Vector2(20.9, 50.95),
  ];

  static List<Vector2> _buildArc(Vector2 center, double from, double to) => [
    for (var i = 0; i <= 8; i++)
      center +
          Vector2(
                math.cos(from + (to - from) * i / 8),
                math.sin(from + (to - from) * i / 8),
              ) *
              4,
  ];

  final ValueNotifier<PinballSnapshot> hud;
  final BossEncounter boss = BossEncounter();
  final WorldDanmakuController danmaku = WorldDanmakuController();
  RunConfiguration? _configuration;
  final PinballProgress? progress;

  RunConfiguration? get configuration => _configuration;
  PinballWorld get currentWorld => _configuration?.mode == PinballMode.stage
      ? _configuration!.stage.world
      : _configuration?.world ?? PinballWorld.garden;
  int get arcadeBossesDefeated => _arcadeBossesDefeated;
  int get bestCombo => _bestCombo;
  int get inputEpoch => _inputEpoch;
  bool get stageCleared => _stageCleared;
  int get stageStars => _stageStars;
  double get ballSaveRemaining => _ballSaveRemaining;
  bool get hasLaunchedOnce => _hasLaunchedOnce;
  double get plungerReboundOffset =>
      _isLoadedLauncher ? _launcherView.reboundOffset : 0;
  @visibleForTesting
  double get plungerHeadOffset =>
      _isLoadedLauncher ? _launcherView.headOffset : 0;
  bool get _isLoadedLauncher => isLoaded && _launcherView.isMounted;
  bool get isGateMission =>
      configuration?.mode == PinballMode.stage &&
      (configuration!.stage.goal == StageGoal.bloom ||
          configuration!.stage.goal == StageGoal.targets);
  bool get gateArmed => _gateArmed;
  bool get usesSecondaryWorldDevice =>
      configuration != null &&
      (configuration!.mode == PinballMode.arcade ||
          configuration!.stageIndex % 3 != 0);
  String get worldDeviceHint {
    final base = switch (currentWorld) {
      PinballWorld.garden =>
        usesSecondaryWorldDevice
            ? '꽃잎은 공에 밀려 젖혀지고, 수련은 내려오는 공을 받아 위로 쏩니다.'
            : '꽃잎은 공에 밀려 젖혀졌다가 돌아옵니다. 통과할 각도를 노리세요.',
      PinballWorld.neon =>
        usesSecondaryWorldDevice
            ? '회전 전극의 틈을 노리세요. 가속 레일은 화살표 방향으로 진입하면 작동합니다.'
            : '중앙 전극이 계속 회전합니다. 팔 사이의 빈틈을 노리세요.',
      PinballWorld.abyss =>
        usesSecondaryWorldDevice
            ? switch (configuration?.difficulty) {
                PinballDifficulty.hard =>
                  '수문 사이로 공을 보내세요. 대조류는 2.4초마다 방향이 바뀌며 상단 역류가 주기적으로 열립니다.',
                PinballDifficulty.lunatic =>
                  '수문 사이로 공을 보내세요. 상·하 2단 대조류가 2초마다 반대로 뒤집힙니다.',
                _ => '수문 사이로 공을 보내세요. 중앙 물살은 3초마다 방향이 바뀝니다.',
              }
            : '수문이 좌우로 왕복합니다. 열린 중앙 길과 바깥 통로를 활용하세요.',
    };
    final config = configuration;
    if (config == null) return base;
    return '$base\n${selectDanmakuHint(currentWorld, config.difficulty)}';
  }
  bool isMissionHitLit(String id) => _missionHits.contains(id);

  /// Whether [id] should show a breathing target cue for an active shield or
  /// uncompleted stage objective.
  bool isActiveObjectiveTarget(String id) {
    final config = configuration;
    if (config == null || !_canPlay) return false;
    if (_bossEnabled &&
        boss.usesShield &&
        !boss.defeated &&
        boss.shieldState != BossShieldState.exposed) {
      return id == 'jewel-left' ||
          id == 'jewel-right' ||
          id.startsWith('target-');
    }
    if (config.mode == PinballMode.stage && !_gateArmed) {
      final goal = config.stage.goal;
      if (goal == StageGoal.bloom && id.startsWith('jewel-')) {
        return !isMissionHitLit(id);
      }
      if (goal == StageGoal.targets && id.startsWith('target-')) {
        return !isMissionHitLit(id);
      }
    }
    return false;
  }

  Vector2 findMissionHitPosition(String id) => switch (id) {
    'jewel-left' => switch (currentWorld) {
      PinballWorld.garden => Vector2(9.6, 13.7),
      PinballWorld.neon => Vector2(8.6, 13.6),
      PinballWorld.abyss => Vector2(8.2, 15),
    },
    'jewel-right' => switch (currentWorld) {
      PinballWorld.garden => Vector2(18.4, 13.7),
      PinballWorld.neon => Vector2(19.2, 15.6),
      PinballWorld.abyss => Vector2(19.8, 15),
    },
    'jewel-center' => switch (currentWorld) {
      PinballWorld.garden => Vector2(14, 18.1),
      PinballWorld.neon => Vector2(14, 20.5),
      PinballWorld.abyss => Vector2(14, 22.2),
    },
    'target-0' => Vector2(5.25, 39.3),
    'target-1' => Vector2(9.9, 40.85),
    'target-2' => Vector2(18.1, 40.85),
    'target-3' => Vector2(22.75, 39.3),
    _ => throw ArgumentError.value(id, 'id', 'Unknown mission hit'),
  };

  double get missionProgress {
    final config = configuration;
    if (config == null) return 0;
    if (_stageCleared) return 1;
    if (config.mode == PinballMode.arcade ||
        config.stage.goal == StageGoal.boss) {
      return 1 - boss.health / boss.maxHealth;
    }
    return switch (config.stage.goal) {
      StageGoal.score => (_score / config.stage.target).clamp(0.0, 1.0),
      StageGoal.combo => (_combo / config.stage.target).clamp(0.0, 1.0),
      _ => (_missionHits.length / config.stage.target).clamp(0.0, 1.0),
    };
  }

  String get missionDescription {
    final config = configuration;
    if (config == null) return '';
    if (config.mode == PinballMode.arcade ||
        config.stage.goal == StageGoal.boss) {
      if (boss.defeated) return '보스 격파! +50,000점 · 다음 소환 준비';
      if (boss.shieldState == BossShieldState.exposed) {
        return '약점 노출 ${boss.exposureRemaining.toStringAsFixed(1)}초 · 상단 보스를 노리세요';
      }
      if (boss.sealsLeftLane && boss.sealsRightLane) {
        return '양쪽 레인 봉쇄 · 중앙 경로와 타깃을 노리세요';
      }
      if (boss.sealsRightLane) return '오른쪽 레인 봉쇄 · 왼쪽 경로와 타깃을 노리세요';
      if (boss.sealsLeftLane) return '왼쪽 레인 봉쇄 · 오른쪽 경로와 타깃을 노리세요';
      return '좌우 보석·하단 타깃 ${boss.shieldCharge}/${boss.requiredShieldHits} · 방어막을 여세요';
    }
    return switch (config.stage.goal) {
      StageGoal.score => '$_score / ${config.stage.target}점 · 10콤보마다 +10,000점',
      StageGoal.combo => '$_combo / ${config.stage.target}콤보 · 공을 잃으면 초기화',
      StageGoal.bloom =>
        _gateArmed
            ? 'Lunar Bloom! · 빛나는 상단 게이트를 통과하세요'
            : '서로 다른 위쪽 보석 ${_missionHits.length}/3 충전',
      StageGoal.targets =>
        _gateArmed
            ? '봉인 해제! · 빛나는 상단 게이트를 통과하세요'
            : '서로 다른 하단 타깃 ${_missionHits.length}/4 해제',
      _ => config.stage.hint,
    };
  }

  bool _stageCleared = false;
  int _stageStars = 0;
  double _ballSaveRemaining = 0;
  int _arcadeBossesDefeated = 0;
  int _bestCombo = 0;
  int _inputEpoch = 0;
  final _missionHits = <String>{};
  bool _gateArmed = false;
  bool _pendingStageClear = false;
  bool _saveAvailable = true;
  bool _hasLaunchedOnce = false;
  double _hudElapsed = 0;
  double _nudgeCooldown = 0;
  double _previousBallVelocityY = 0;
  int _activePlayfieldTouches = 0;
  double _recentPlayfieldTouchSeconds = 0;

  static const double _playfieldTouchGuardWindow = 0.5;

  /// Tracks active playfield pointers and recent touch release using game-step
  /// time so newly displayed result overlays guard against in-flight flipper
  /// taps (including held flippers) deterministically without wall-clock races.
  void beginPlayfieldTouch() {
    _activePlayfieldTouches++;
    _recentPlayfieldTouchSeconds = _playfieldTouchGuardWindow;
  }

  void endPlayfieldTouch() {
    _activePlayfieldTouches = math.max(0, _activePlayfieldTouches - 1);
    _recentPlayfieldTouchSeconds = _playfieldTouchGuardWindow;
  }

  bool get hasRecentPlayfieldTouch =>
      _activePlayfieldTouches > 0 || _recentPlayfieldTouchSeconds > 0;

  bool get _bossEnabled =>
      configuration == null ||
      configuration!.mode == PinballMode.arcade ||
      configuration!.stage.goal == StageGoal.boss;
  bool get _canPlay =>
      !_gameOver && !_stageCleared && (configuration != null || !boss.defeated);

  void _configureEncounter() {
    final difficulty = configuration!.difficulty;
    final world = currentWorld;
    boss.configure(
      pattern: switch (world) {
        PinballWorld.garden => BossPattern.garden,
        PinballWorld.neon => BossPattern.neon,
        PinballWorld.abyss => BossPattern.abyss,
      },
      maxHealth: world.selectBossHealth(difficulty),
      shieldHits: difficulty.shieldHits + world.shieldBonus,
      exposureSeconds: difficulty.exposureSeconds * world.exposureScale,
      attackInterval: difficulty.attackInterval * world.attackScale,
      emitPetals: !difficulty.hasDanmaku,
    );
    boss.visible = _bossEnabled;
    danmaku.configure(
      world: world,
      difficulty: difficulty,
      bossStage: _bossEnabled,
      stageStep: configuration!.mode == PinballMode.arcade
          ? 2
          : configuration!.stageIndex % 3,
    );
  }

  void advanceStage() {
    final config = configuration;
    if (config == null ||
        config.mode != PinballMode.stage ||
        !_stageCleared ||
        config.stageIndex >= pinballStages.length - 1) {
      return;
    }
    _configuration = RunConfiguration(
      difficulty: config.difficulty,
      world: pinballStages[config.stageIndex + 1].world,
      stageIndex: config.stageIndex + 1,
    );
    restartGame();
  }

  /// Cancels held controls on pause or navigation without launching the ball.
  void cancelAllInput() {
    if (_activePlayfieldTouches > 0) {
      _recentPlayfieldTouchSeconds = _playfieldTouchGuardWindow;
      _activePlayfieldTouches = 0;
    }
    _inputEpoch++;
    _isChargingLauncher = false;
    _keyboardLauncherDown = false;
    _launchCharge = 0;
    if (!isLoaded) return;
    setLeftFlipper(false);
    setRightFlipper(false);
    _launcherView.reset();
    _showCharge();
    _emitHud();
  }

  @visibleForTesting
  bool get isLeftFlipperPressed =>
      _leftFlipper.isMounted && _leftFlipper.isPressed;

  @visibleForTesting
  bool get isRightFlipperPressed =>
      _rightFlipper.isMounted && _rightFlipper.isPressed;

  late final PinballBall _ball;
  late final Flipper _leftFlipper;
  late final Flipper _rightFlipper;
  late final LauncherView _launcherView;

  int _score = 0;
  int _combo = 0;
  int _lives = _initialLives;
  double _launchCharge = 0;
  bool _isChargingLauncher = false;
  bool _keyboardLauncherDown = false;
  bool _gameOver = false;
  String _status = 'Drag right plunger';
  BossDamagePopup? _damagePopup;
  final _scorePulses = <PulseRing>{};
  EncounterLaneGate? _rightEncounterGate;
  GardenLotusScoop? _lotusScoop;
  NeonBoostRail? _boostRail;
  AbyssCurrent? _abyssCurrent;

  // The Flutter garden backdrop shows around the board.
  @override
  Color backgroundColor() => const Color(0x00000000);

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    camera.viewfinder.position = Vector2(boardWidth / 2, boardHeight / 2);
    camera.viewfinder.anchor = Anchor.center;

    final art = await Future.wait([
      images.load('moonlit/garden.png'),
      Flame.images.load('moonlit/tsukibina-atlas.png'),
      if (configuration != null) ...[
        images.load('journey/neon-sentinel.png'),
        images.load('journey/abyss-guardian.png'),
        images.load('journey/neon-backplate.png'),
        images.load('journey/abyss-backplate.png'),
      ],
    ]);
    world.add(
      MoonlitTable(
        art.first,
        shouldRender: () =>
            configuration == null || currentWorld == PinballWorld.garden,
        enhancedVignette: configuration != null,
      ),
    );
    if (configuration != null) world.add(JourneyTable());
    world.add(TableTrim());
    world.add(
      MoonlitBoss(
        boss,
        shouldRender: () =>
            boss.visible &&
            (configuration == null || currentWorld == PinballWorld.garden),
      ),
    );
    world.add(
      BossPetals(
        boss,
        shouldRender: () =>
            configuration == null || !configuration!.difficulty.hasDanmaku,
      ),
    );
    world.add(BossWeakPoint(boss));
    if (configuration != null) {
      world.add(JourneyBoss());
      world.add(JourneyObjectives());
      world.add(EncounterLaneGate());
      world.addAll([
        AbyssTidalOverlay(danmaku),
        NeonDroneLayer(danmaku),
        WorldDanmakuLayer(danmaku),
        DanmakuSparkLayer(danmaku),
      ]);
      if (currentWorld != PinballWorld.garden) {
        _rightEncounterGate = EncounterLaneGate(right: true);
        world.add(_rightEncounterGate!);
      }
    }
    world.addAll(_buildWalls());
    world.addAll(_buildBumpers());
    world.addAll(_buildTargets());
    if (configuration != null) {
      world.addAll([
        NeonElectrode(),
        AbyssSluice(right: false),
        AbyssSluice(right: true),
        GardenPetalFlap(right: false),
        GardenPetalFlap(right: true),
        _lotusScoop = GardenLotusScoop(),
        _boostRail = NeonBoostRail(),
        _abyssCurrent = AbyssCurrent(),
      ]);
    }

    _leftFlipper = Flipper.left(Vector2(6.6, 52.3));
    _rightFlipper = Flipper.right(Vector2(21.4, 52.3));
    world.add(_leftFlipper);
    world.add(_rightFlipper);

    _launcherView = LauncherView();
    world.add(_launcherView);

    _ball = PinballBall(startPosition: launchPosition);
    world.add(_ball);

    _emitHud();
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    final zoomX = size.x / boardWidth;
    final zoomY = size.y / boardHeight;
    camera.viewfinder.zoom = math.min(zoomX, zoomY) * boardFill;
  }

  @override
  void update(double dt) {
    if (!dt.isFinite || dt < 0) return;
    if (configuration != null && dt > 1 / 60) {
      // Forge2D caps travel at two board units per step. Short steps preserve
      // launch energy on slow frames; cap catch-up after a long render stall.
      final elapsed = math.min(dt, 0.25);
      final steps = (elapsed * 60).ceil();
      for (var step = 0; step < steps; step++) {
        update(elapsed / steps);
      }
      return;
    }
    final from =
        isLoaded && _ball.isMounted && _ball.body.bodyType == BodyType.dynamic
        ? _ball.position.clone()
        : null;
    _previousBallVelocityY = from != null ? _ball.body.linearVelocity.y : 0;
    boss.update(dt);
    _ballSaveRemaining = math.max(0, _ballSaveRemaining - dt);
    _nudgeCooldown = math.max(0, _nudgeCooldown - dt);
    if (_activePlayfieldTouches > 0) {
      _recentPlayfieldTouchSeconds = _playfieldTouchGuardWindow;
    } else if (_recentPlayfieldTouchSeconds > 0) {
      _recentPlayfieldTouchSeconds = math.max(
        0,
        _recentPlayfieldTouchSeconds - dt,
      );
    }
    super.update(dt);
    if (configuration != null && _ball.isMounted) {
      if (_canPlay) {
        _lotusScoop?.updateBall(_ball, from, dt);
        _boostRail?.updateBall(_ball, from, dt);
        _abyssCurrent?.updateBall(_ball, from, dt);
      }
      danmaku.updateDanmaku(
        dt: dt,
        ballActive:
            _canPlay &&
            _hasLaunchedOnce &&
            (_ball.body.bodyType == BodyType.dynamic ||
                _lotusScoop?.isHolding == true),
        ballFrom: from,
        ball: _ball,
        boss: boss,
        abyssBaseElapsed: _abyssCurrent?.isActive == true
            ? _abyssCurrent!.elapsed
            : null,
        onDroneHit: (at, points, label) => addBonusScore(
          points,
          at,
          WorldVisualTheme.neon.highlight,
          label,
        ),
      );
    }
    _scorePulses.removeWhere((pulse) => pulse.parent == null);

    if (from != null && boss.active && _canPlay) {
      final damage = boss.takeHit(
        from,
        _ball.position,
        ballRadius: PinballBall.radius,
      );
      if (damage > 0) {
        final critical = boss.lastHitCritical;
        _awardScore(
          damage,
          critical ? boss.position : _ball.position.clone(),
          critical ? PinballStyle.gold : PinballStyle.violet,
          critical ? '약점 격파' : '몸통 적중',
        );
        _damagePopup?.removeFromParent();
        _damagePopup = BossDamagePopup(
          damage: damage,
          critical: critical,
          position: critical
              ? boss.position + Vector2(2.2, -2.3)
              : _ball.position + Vector2(0, -1.6),
        );
        world.add(_damagePopup!);
        if (boss.defeated) {
          if (danmaku.isEnabled) {
            danmaku.triggerSpellBreak(
              accent: WorldVisualTheme.of(currentWorld).accent,
              defeated: true,
              origin: boss.position,
            );
          }
          if (configuration == null) {
            cancelAllInput();
            _resetBall();
            _status = '승리! 츠키비나 격파 · 다시 시작';
            _emitHud();
          } else if (configuration!.mode == PinballMode.stage) {
            _pendingStageClear = true;
          } else {
            _arcadeBossesDefeated++;
            _score += 50000;
            _status = '보스 격파! +50,000점';
            _recordArcade();
            _emitHud();
          }
        }
      }
    }

    if (configuration?.mode == PinballMode.arcade &&
        boss.vanished &&
        _canPlay) {
      boss.reset();
      if (!_canLaunchBall) boss.start();
    }

    if (from != null &&
        _gateArmed &&
        _canPlay &&
        _crossesGate(from, _ball.position)) {
      _pendingStageClear = true;
    }
    if (_pendingStageClear) _completeStage();

    if (_isChargingLauncher && _canPlay) {
      _launchCharge = (_launchCharge + dt * 0.8).clamp(0.0, 1.0);
      _showCharge();
      _emitHud();
    }

    if (_canPlay &&
        _ball.isMounted &&
        _ball.body.bodyType == BodyType.dynamic) {
      if (_ball.position.y > boardHeight + 4) {
        _drainBall();
      } else if (_handlePlungerLanding()) {
        // Cushioned or re-armed directly on impact with the spring head.
      } else if (_isRestingOnPlunger()) {
        _rearmBall();
      }
    }
    if (configuration != null) {
      _hudElapsed += dt;
      if (_hudElapsed >= 0.1) {
        _hudElapsed = 0;
        _emitHud();
      }
    }
  }

  bool _crossesGate(Vector2 from, Vector2 to) {
    final center = Vector2(14, 4);
    final delta = to - from;
    final fraction = delta.length2 == 0
        ? 0.0
        : ((center - from).dot(delta) / delta.length2).clamp(0.0, 1.0);
    return (from + delta * fraction).distanceTo(center) <=
        2.1 + PinballBall.radius;
  }

  void _completeStage() {
    _pendingStageClear = false;
    if (_stageCleared || configuration?.mode != PinballMode.stage) return;
    _stageCleared = true;
    final lostBalls = configuration!.difficulty.balls - _lives;
    _stageStars = lostBalls == 0
        ? 3
        : lostBalls == 1
        ? 2
        : 1;
    boss.pause();
    danmaku.releaseForBallReset();
    cancelAllInput();
    _resetBall();
    _status = '스테이지 클리어 · 별 $_stageStars개';
    progress?.recordStageClear(
      stageIndex: configuration!.stageIndex,
      difficulty: configuration!.difficulty,
      stars: _stageStars,
      score: _score,
    );
    _emitHud();
  }

  void _recordArcade() {
    if (configuration?.mode != PinballMode.arcade) return;
    progress?.recordArcade(
      world: currentWorld,
      difficulty: configuration!.difficulty,
      score: _score,
      combo: _bestCombo,
    );
  }

  /// A ball that rolls back down the lane settles on the plunger face.
  bool _isRestingOnPlunger() =>
      _ball.position.x > launchLane.left &&
      _ball.position.y > launchLane.bottom - PinballBall.radius - 0.3 &&
      _ball.body.linearVelocity.length2 < 2.25;

  /// Cushions a descending ball hitting the plunger head and drives the
  /// spring's compression and rebound motion.
  bool _handlePlungerLanding() {
    if (_ball.position.x <= launchLane.left ||
        _ball.position.y < launchLane.bottom - PinballBall.radius - 1.1) {
      return false;
    }
    final velocity = _ball.body.linearVelocity;
    final struckFloor =
        _previousBallVelocityY > 2.5 &&
        velocity.y < _previousBallVelocityY * 0.5;
    if (!struckFloor) {
      return false;
    }
    final dampedY = velocity.y < 0 ? velocity.y * 0.42 : velocity.y;
    if (dampedY.abs() < 4.5 && velocity.x.abs() < 2.5) {
      _rearmBall(impactSpeed: _previousBallVelocityY);
      return true;
    }
    _launcherView.triggerImpact(_previousBallVelocityY);
    _ball.body.linearVelocity = Vector2(velocity.x * 0.55, dampedY);
    return true;
  }

  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) {
    if (configuration != null && paused) return KeyEventResult.ignored;
    final leftPressed =
        keysPressed.contains(LogicalKeyboardKey.arrowLeft) ||
        keysPressed.contains(LogicalKeyboardKey.keyA);
    final rightPressed =
        keysPressed.contains(LogicalKeyboardKey.arrowRight) ||
        keysPressed.contains(LogicalKeyboardKey.keyD);
    setLeftFlipper(leftPressed);
    setRightFlipper(rightPressed);

    final launcherPressed =
        keysPressed.contains(LogicalKeyboardKey.space) ||
        keysPressed.contains(LogicalKeyboardKey.arrowDown) ||
        keysPressed.contains(LogicalKeyboardKey.keyS);
    if (launcherPressed && !_keyboardLauncherDown) {
      startLauncherCharge();
    } else if (!launcherPressed && _keyboardLauncherDown) {
      releaseLauncher();
    }
    _keyboardLauncherDown = launcherPressed;

    if (event is KeyDownEvent) {
      if (event.logicalKey == LogicalKeyboardKey.keyR) {
        restartGame();
      } else if (event.logicalKey == LogicalKeyboardKey.arrowUp ||
          event.logicalKey == LogicalKeyboardKey.keyW) {
        nudge();
      }
    }

    return KeyEventResult.handled;
  }

  void setLeftFlipper(bool pressed) {
    if (_leftFlipper.isMounted) {
      _leftFlipper.isPressed = pressed;
    }
  }

  void setRightFlipper(bool pressed) {
    if (_rightFlipper.isMounted) {
      _rightFlipper.isPressed = pressed;
    }
  }

  bool isLauncherTouch(Offset screenPosition) {
    final worldPosition = screenToWorld(
      Vector2(screenPosition.dx, screenPosition.dy),
    );
    return worldPosition.x >= 24.0 &&
        worldPosition.x <= boardWidth &&
        worldPosition.y >= 38 &&
        worldPosition.y <= boardHeight;
  }

  double calculateLauncherDragCharge({
    required Offset startScreenPosition,
    required Offset currentScreenPosition,
  }) {
    final startWorld = screenToWorld(
      Vector2(startScreenPosition.dx, startScreenPosition.dy),
    );
    final currentWorld = screenToWorld(
      Vector2(currentScreenPosition.dx, currentScreenPosition.dy),
    );
    return ((currentWorld.y - startWorld.y) / 6.2).clamp(0.0, 1.0);
  }

  bool get _canLaunchBall =>
      _ball.isMounted &&
      _ball.body.bodyType == BodyType.static &&
      _lotusScoop?.isHolding != true;

  void startLauncherCharge({bool timed = true}) {
    if (_stageCleared) return;
    if (_gameOver || configuration == null && boss.defeated) {
      restartGame();
      if (!timed) {
        return;
      }
    }
    if (!_canLaunchBall) {
      return;
    }
    _isChargingLauncher = timed;
    _status = configuration == null ? 'Charging launcher' : '발사대 충전 중';
    _emitHud();
  }

  void setLauncherDragCharge(double charge) {
    if (_stageCleared || !charge.isFinite) return;
    if (_gameOver || configuration == null && boss.defeated) {
      restartGame();
    }
    if (!_canLaunchBall) {
      return;
    }
    _isChargingLauncher = false;
    _launchCharge = charge.clamp(0.0, 1.0);
    _showCharge();
    _status = configuration == null
        ? (_launchCharge <= 0 ? 'Pull plunger down' : 'Release to launch')
        : (_launchCharge <= 0 ? '발사대를 아래로 당기세요' : '손을 떼면 발사');
    _emitHud();
  }

  void releaseLauncher() {
    if (_stageCleared) return;
    if (_gameOver || configuration == null && boss.defeated) {
      restartGame();
      return;
    }
    if (!_canLaunchBall) {
      return;
    }

    final fromCharge = _launchCharge;
    final power = math.max(fromCharge, 0.2);
    _isChargingLauncher = false;
    _launchCharge = 0;
    _launcherView.triggerLaunch(fromCharge);

    // The head snaps back to the lane floor and strikes the ball from there.
    _ball.body.setTransform(launchPosition, 0);
    _ball.launch(power);
    _hasLaunchedOnce = true;
    if (_bossEnabled) boss.start();
    if (configuration != null && _saveAvailable) {
      _ballSaveRemaining = configuration!.difficulty.ballSaveSeconds;
      _saveAvailable = false;
    }
    _status = configuration == null ? 'Launched' : '발사!';
    _emitHud();
  }

  void nudge() {
    if (!_canPlay ||
        !_ball.isMounted ||
        configuration != null && (_canLaunchBall || _nudgeCooldown > 0)) {
      return;
    }
    _ball.body.applyLinearImpulse(Vector2(0, -10));
    _nudgeCooldown = 1;
    _status = configuration == null ? 'Table nudge' : '테이블 밀기';
    _emitHud();
  }

  void addScore(
    int points,
    Vector2 at,
    Color color,
    String reason, {
    String? hitId,
  }) {
    if (!_canPlay || _pendingStageClear || points <= 0) {
      return;
    }
    _awardScore(
      configuration == null ? points : points * 20,
      at,
      color,
      reason,
    );
    if (configuration == null) return;
    if (hitId != null) {
      if (_bossEnabled &&
          (hitId == 'jewel-left' ||
              hitId == 'jewel-right' ||
              hitId.startsWith('target-'))) {
        boss.chargeShield();
      }
      if (configuration!.mode == PinballMode.stage) {
        final goal = configuration!.stage.goal;
        if (goal == StageGoal.bloom && hitId.startsWith('jewel-') ||
            goal == StageGoal.targets && hitId.startsWith('target-')) {
          _missionHits.add(hitId);
          _gateArmed = _missionHits.length >= configuration!.stage.target;
        }
      }
    }
    if (configuration!.mode == PinballMode.stage) {
      final stage = configuration!.stage;
      if (stage.goal == StageGoal.score && _score >= stage.target ||
          stage.goal == StageGoal.combo && _combo >= stage.target) {
        _pendingStageClear = true;
      }
    }
    _emitHud();
  }

  /// Awards non-combo bonus points (e.g., stunning an enemy drone) without
  /// inflating combo-stage counters.
  void addBonusScore(int points, Vector2 at, Color color, String reason) {
    if (!_canPlay || _pendingStageClear || points <= 0) {
      return;
    }
    final awarded = configuration == null ? points : points * 20;
    _score += awarded;
    _status = '+$awarded $reason';
    final pulse = PulseRing(position: at.clone(), color: color);
    _scorePulses.add(pulse);
    world.add(pulse);
    if (configuration?.mode == PinballMode.stage) {
      final stage = configuration!.stage;
      if (stage.goal == StageGoal.score && _score >= stage.target) {
        _pendingStageClear = true;
      }
    }
    _emitHud();
  }

  void _awardScore(int points, Vector2 at, Color color, String reason) {
    _score += points;
    // Every scoring hit counts toward the current ball's combo.
    _combo += 1;
    _bestCombo = math.max(_bestCombo, _combo);
    final label = configuration == null
        ? reason
        : switch (reason) {
            'bumper' => '범퍼',
            'spinner' => '회전 타깃',
            'target' => '하단 타깃',
            'slingshot' => '반발대',
            _ => reason,
          };
    _status = '+$points $label';
    if (configuration != null && _combo % 10 == 0) {
      _score += 10000;
      _status = '$_combo콤보! +10,000점';
    }
    final pulse = PulseRing(position: at.clone(), color: color);
    _scorePulses.add(pulse);
    world.add(pulse);
    _emitHud();
  }

  void restartGame() {
    if (!isLoaded) return;
    cancelAllInput();
    boss.reset();
    if (configuration != null) _configureEncounter();
    _clearCombatEffects();
    _score = 0;
    _combo = 0;
    _lives = configuration?.difficulty.balls ?? _initialLives;
    _gameOver = false;
    _status = configuration == null
        ? 'Drag right plunger'
        : '오른쪽 발사대를 아래로 당기세요';
    _launchCharge = 0;
    _isChargingLauncher = false;
    _keyboardLauncherDown = false;
    _stageCleared = false;
    _stageStars = 0;
    _pendingStageClear = false;
    _missionHits.clear();
    _gateArmed = false;
    _bestCombo = 0;
    _arcadeBossesDefeated = 0;
    _ballSaveRemaining = 0;
    _saveAvailable = true;
    _hasLaunchedOnce = false;
    _nudgeCooldown = 0;
    _activePlayfieldTouches = 0;
    _recentPlayfieldTouchSeconds = 0;
    setLeftFlipper(false);
    setRightFlipper(false);
    _launcherView.reset();
    _resetBall();
    _selectWorldLayout();
    _emitHud();
  }

  // World changes happen after a clear, while the ball waits on the plunger.
  void _selectWorldLayout() {
    for (final bumper in world.children.whereType<Bumper>()) {
      bumper.selectWorld();
    }
    for (final slingshot in world.children.whereType<Slingshot>()) {
      slingshot.resetFeedback();
    }
    for (final target in world.children.whereType<DropTarget>()) {
      target.resetFeedback();
    }
    for (final spinner in world.children.whereType<Spinner>()) {
      spinner.body.setActive(configuration == null);
    }
    for (final flap in world.children.whereType<GardenPetalFlap>()) {
      flap.selectLayout();
    }
    _lotusScoop?.selectLayout();
    _boostRail?.selectLayout();
    _abyssCurrent?.selectLayout();
    for (final electrode in world.children.whereType<NeonElectrode>()) {
      electrode.selectWorld();
    }
    for (final sluice in world.children.whereType<AbyssSluice>()) {
      sluice.selectWorld();
    }
    for (final gate in world.children.whereType<EncounterLaneGate>()) {
      gate.selectWorld();
    }
    if (configuration != null &&
        currentWorld != PinballWorld.garden &&
        _rightEncounterGate == null) {
      _rightEncounterGate = EncounterLaneGate(right: true);
      world.add(_rightEncounterGate!);
    }
  }

  List<Component> _buildWalls() {
    return [
      TableWall(outerWall),
      TableWall(laneWall),
      Slingshot(
        vertices: [Vector2(2.9, 18.9), Vector2(7.1, 21.5), Vector2(3.65, 23.8)],
        color: PinballStyle.cyan,
      ),
      // Each lower slingshot keeps a full-ball inlane channel beside its guide.
      Slingshot(
        vertices: [Vector2(4.8, 43.4), Vector2(9.4, 46), Vector2(7.9, 49)],
        color: PinballStyle.red,
      ),
      Slingshot(
        vertices: [
          // Flush with the lane wall: a ball against the wall lands on the
          // sloping top face instead of balancing on the corner.
          Vector2(23.9, 43.4),
          Vector2(18.6, 46),
          Vector2(20.1, 49),
        ],
        color: PinballStyle.yellow,
      ),
    ];
  }

  List<Component> _buildBumpers() {
    return [
      // Tight gaps between the upper jewels keep the ball rattling under the
      // boss; each gap still passes a ball.
      Bumper(
        missionId: 'jewel-left',
        bumperCenter: findMissionHitPosition('jewel-left'),
        radius: 2.2,
        points: 250,
        color: PinballStyle.yellow,
      ),
      Bumper(
        missionId: 'jewel-right',
        bumperCenter: findMissionHitPosition('jewel-right'),
        radius: 2.2,
        points: 250,
        color: PinballStyle.red,
      ),
      Bumper(
        missionId: 'jewel-center',
        bumperCenter: findMissionHitPosition('jewel-center'),
        radius: 2.2,
        points: 400,
        color: PinballStyle.cyan,
      ),
      // Gold posts break up the open mid-field.
      Bumper(
        bumperCenter: Vector2(9.8, 24.4),
        radius: 1.25,
        points: 100,
        color: PinballStyle.gold,
        style: BumperStyle.post,
        kick: 16,
      ),
      Bumper(
        bumperCenter: Vector2(18.2, 24.4),
        radius: 1.25,
        points: 100,
        color: PinballStyle.gold,
        style: BumperStyle.post,
        kick: 16,
      ),
      // The moon emblem is a bumper on the shared centre line.
      Bumper(
        bumperCenter: Vector2(
          MoonlitTable.moonCenter.dx,
          MoonlitTable.moonCenter.dy,
        ),
        radius: 2.5,
        points: 300,
        color: PinballStyle.text,
        style: BumperStyle.moon,
      ),
      // Mirrored bars: the left one reads as \ and the right one as /.
      Spinner(spinnerCenter: Vector2(5.75, 30.15), barAngle: 0.5, points: 150),
      Spinner(spinnerCenter: Vector2(20.7, 30.15), barAngle: -0.5, points: 150),
    ];
  }

  List<Component> _buildTargets() {
    return [
      // Paired targets leave a full ball width between them; a narrower gap
      // lets the ball balance on both corners.
      DropTarget(
        targetCenter: Vector2(5.25, 39.3),
        targetAngle: 0.42,
        missionId: 'target-0',
      ),
      DropTarget(
        targetCenter: Vector2(9.9, 40.85),
        targetAngle: 0.25,
        missionId: 'target-1',
      ),
      DropTarget(
        targetCenter: Vector2(18.1, 40.85),
        targetAngle: -0.25,
        missionId: 'target-2',
      ),
      // Its upper corner passes the centre of a ball resting on the wall.
      DropTarget(
        targetCenter: Vector2(22.75, 39.3),
        targetAngle: -0.42,
        missionId: 'target-3',
      ),
    ];
  }

  void _drainBall() {
    boss.pause();
    danmaku.releaseForBallReset();
    _clearCombatEffects();
    _combo = 0;
    cancelAllInput();
    if (configuration != null && _ballSaveRemaining > 0) {
      _ballSaveRemaining = 0;
      _status = '볼 세이브! · 공을 다시 발사하세요';
      _resetBall();
      _launcherView.triggerImpact(9.0);
      _emitHud();
      return;
    }
    _saveAvailable = true;
    _lives -= 1;
    if (_lives <= 0) {
      _gameOver = true;
      _recordArcade();
      _status = configuration == null
          ? 'Game over - tap launch or R'
          : '공을 모두 사용했습니다';
      _resetBall();
    } else {
      _status = configuration == null
          ? 'Ball drained - $_lives left'
          : '공 $_lives개 남음 · 다시 발사하세요';
      _resetBall();
      _launcherView.triggerImpact(9.0);
    }
    _emitHud();
  }

  void _rearmBall({double impactSpeed = 0}) {
    boss.pause();
    danmaku.releaseForBallReset();
    _isChargingLauncher = false;
    _launchCharge = 0;
    _launcherView.charge = 0;
    if (!_launcherView.isAnimating || impactSpeed > 0) {
      _launcherView.triggerImpact(math.max(impactSpeed, 7.5));
    }
    _resetBall();
    _status = configuration == null
        ? 'Ball returned - drag plunger'
        : '발사대로 돌아왔습니다 · 다시 발사하세요';
    _emitHud();
  }

  void _clearCombatEffects() {
    _damagePopup?.removeFromParent();
    _damagePopup = null;
    for (final pulse in _scorePulses) {
      pulse.removeFromParent();
    }
    _scorePulses.clear();
  }

  /// Draws the plunger head down and lets the waiting ball ride on it.
  void _showCharge() {
    _launcherView.charge = _launchCharge;
    if (_canLaunchBall) {
      _ball.body.setTransform(
        launchPosition + Vector2(0, _launchCharge * plungerTravel),
        0,
      );
    }
  }

  void _resetBall() {
    _lotusScoop?.resetBallState();
    _boostRail?.resetBallState();
    _abyssCurrent?.resetBallState();
    if (!_ball.isMounted) {
      return;
    }
    _ball.body.setType(BodyType.static);
    _ball.body.setTransform(launchPosition, 0);
    _ball.body.linearVelocity = Vector2.zero();
    _ball.body.angularVelocity = 0;
  }

  Vector2 get launchPosition =>
      Vector2(launchLane.center.dx, launchLane.bottom - PinballBall.radius);

  void _emitHud() {
    hud.value = PinballSnapshot(
      score: _score,
      lives: _lives,
      launchCharge: _launchCharge,
      status: _status,
      gameOver: _gameOver,
      bossHealth: boss.health,
      bossMaxHealth: boss.maxHealth,
      bossDefeated: boss.defeated,
      combo: _combo,
    );
  }
}

/// Boss side barriers leave a wide center route and the launcher unobstructed.
class EncounterLaneGate extends BodyComponent<MonPinballGame> {
  EncounterLaneGate({this.right = false})
    : super(priority: 45, renderBody: false);

  final bool right;
  late final Fixture _fixture;
  bool _closed = false;
  double _time = 0;

  Vector2 get _center => Vector2(
    right ? 21.3 : 4.9,
    game.currentWorld == PinballWorld.abyss ? 33.5 : 27.3,
  );

  @override
  Body createBody() {
    final body = world.createBody(BodyDef(position: _center));
    _fixture = body.createFixture(
      FixtureDef(
        PolygonShape()..setAsBoxXY(3, 0.12),
        isSensor: true,
        restitution: 0.9,
      ),
    );
    return body;
  }

  void selectWorld() {
    _closed = false;
    _time = 0;
    _fixture.setSensor(true);
    body.setTransform(_center, 0);
    body.setActive(!right || game.currentWorld != PinballWorld.garden);
  }

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
    final closed =
        game.boss.visible &&
        (right ? game.boss.sealsRightLane : game.boss.sealsLeftLane) &&
        game._canPlay;
    if (closed != _closed) {
      _closed = closed;
      _fixture.setSensor(!closed);
    }
  }

  /// Local x coordinate of the right-side visual anchor; pulled inside the
  /// plunger lane wall (`x = 24.4`) on the right gate while keeping the
  /// physical fixture unchanged.
  @visibleForTesting
  double get visualRightEnd => right ? 2.48 : 3.0;

  @override
  void render(Canvas canvas) {
    final warning =
        game.boss.visible &&
        game._canPlay &&
        (right ? game.boss.warnsRightLane : game.boss.warnsLeftLane);
    if (!_closed && !warning) return;
    final theme = WorldVisualTheme.of(game.currentWorld);
    const leftEnd = -3.0;
    final rightEnd = visualRightEnd;
    if (warning) {
      final progress = game.boss.attackWarningProgress;
      const hazard = Color(0xFFFFD866);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(leftEnd, -0.3, rightEnd, 0.3),
          const Radius.circular(0.18),
        ),
        Paint()..color = hazard.withValues(alpha: 0.12 + progress * 0.2),
      );
      final dash = Paint()
        ..color = hazard.withValues(alpha: 0.45 + progress * 0.5)
        ..strokeWidth = 0.16 + progress * 0.06
        ..strokeCap = StrokeCap.round;
      final dashEnd = rightEnd - 0.25;
      for (var x = leftEnd + 0.25; x < dashEnd; x += 0.65) {
        canvas.drawLine(
          Offset(x, 0),
          Offset(math.min(x + 0.36, dashEnd), 0),
          dash,
        );
      }
      for (final x in [leftEnd, rightEnd]) {
        _drawAnchorNode(canvas, Offset(x, 0), hazard, progress, theme);
      }
      return;
    }

    // Dark hazard backing + thick multi-layer plasma energy beam.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(leftEnd - 0.15, -0.44, rightEnd + 0.15, 0.44),
        const Radius.circular(0.32),
      ),
      Paint()..color = const Color(0xCC06030E),
    );
    final beamStart = Offset(leftEnd, 0);
    final beamEnd = Offset(rightEnd, 0);
    for (final (color, width) in [
      (PinballStyle.coral.withValues(alpha: 0.34), 0.78),
      (PinballStyle.coral.withValues(alpha: 0.85), 0.42),
      (const Color(0xFFFFD2C4), 0.2),
    ]) {
      canvas.drawLine(
        beamStart,
        beamEnd,
        PinballStyle.createStrokePaint(color, width, cap: StrokeCap.round),
      );
    }
    final arc = Path();
    const steps = 16;
    final arcStart = leftEnd + 0.35;
    final arcSpan = (rightEnd - 0.35) - arcStart;
    for (var i = 0; i <= steps; i++) {
      final x = arcStart + (arcSpan * i / steps);
      final y = math.sin(x * 3.1 + _time * 18) * 0.15;
      if (i == 0) {
        arc.moveTo(x, y);
      } else {
        arc.lineTo(x, y);
      }
    }
    canvas.drawPath(
      arc,
      PinballStyle.createStrokePaint(
        Colors.white.withValues(alpha: 0.88),
        0.07,
        join: StrokeJoin.round,
      ),
    );
    canvas.drawLine(
      beamStart,
      beamEnd,
      PinballStyle.createStrokePaint(Colors.white, 0.085, cap: StrokeCap.round),
    );
    final pulse = 0.5 + 0.5 * math.sin(_time * 14);
    for (final x in [leftEnd, rightEnd]) {
      _drawAnchorNode(canvas, Offset(x, 0), PinballStyle.coral, pulse, theme);
    }
  }

  void _drawAnchorNode(
    Canvas canvas,
    Offset at,
    Color coreColor,
    double pulse,
    WorldVisualTheme theme,
  ) {
    canvas.drawCircle(at, 0.58, PinballStyle.silhouettePaint);
    canvas.drawCircle(
      at,
      0.44,
      theme.createMetalPaint(Rect.fromCircle(center: at, radius: 0.44)),
    );
    canvas.drawCircle(at, 0.3, Paint()..color = const Color(0xFF140916));
    canvas.drawCircle(
      at,
      0.21 + pulse * 0.05,
      Paint()..color = coreColor,
    );
    canvas.drawCircle(
      at,
      0.1,
      Paint()..color = Colors.white.withValues(alpha: 0.92),
    );
  }
}

/// The outline shares the exact center and radius used by the hit sensor.
class BossWeakPoint extends Component with HasGameReference<MonPinballGame> {
  BossWeakPoint(this.boss) : super(priority: 40);

  final BossEncounter boss;

  @override
  void render(Canvas canvas) {
    if (!boss.visible || boss.defeated) return;
    final center = boss.position.toOffset();
    final theme = WorldVisualTheme.of(game.currentWorld);
    if (boss.usesShield && boss.shieldState != BossShieldState.exposed) {
      final shieldColor = boss.laneSealed ? PinballStyle.coral : theme.accent;
      final barrierRect = Rect.fromCenter(
        center: center - const Offset(0, 0.55),
        width: 6.8,
        height: 10.4,
      );
      canvas.drawOval(
        barrierRect,
        Paint()
          ..color = shieldColor.withValues(alpha: 0.14)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.42,
      );
      final hex = Path();
      final hexCenter = barrierRect.center;
      const rx = 3.55;
      const ry = 5.3;
      for (var i = 0; i < 6; i++) {
        final angle = -math.pi / 2 + i * math.pi / 3;
        final p = Offset(
          hexCenter.dx + math.cos(angle) * rx,
          hexCenter.dy + math.sin(angle) * ry,
        );
        if (i == 0) {
          hex.moveTo(p.dx, p.dy);
        } else {
          hex.lineTo(p.dx, p.dy);
        }
      }
      hex.close();
      canvas.drawPath(
        hex,
        Paint()
          ..color = shieldColor.withValues(alpha: 0.42)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.08,
      );
      canvas.drawOval(
        barrierRect,
        Paint()
          ..color = shieldColor.withValues(alpha: 0.72)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.1,
      );
      // Shield charge pips around the lower rim of the barrier.
      final total = boss.requiredShieldHits;
      for (var i = 0; i < total; i++) {
        final t = total <= 1 ? 0.5 : i / (total - 1);
        final angle = math.pi * (0.28 + t * 0.44);
        final pip = Offset(
          hexCenter.dx + math.cos(angle) * 3.4,
          hexCenter.dy + math.sin(angle) * 5.2,
        );
        final lit = i < boss.shieldCharge;
        canvas.drawCircle(
          pip,
          lit ? 0.28 : 0.2,
          Paint()
            ..color = lit
                ? PinballStyle.gold
                : shieldColor.withValues(alpha: 0.35),
        );
        if (lit) {
          canvas.drawCircle(
            pip,
            0.12,
            Paint()..color = Colors.white,
          );
        }
      }
      return;
    }
    canvas.drawCircle(
      center,
      boss.weakPointRadius,
      Paint()
        ..color = PinballStyle.gold.withValues(alpha: boss.usesShield ? 0.85 : 0.42)
        ..style = PaintingStyle.stroke
        ..strokeWidth = boss.usesShield ? 0.1 : 0.055,
    );
    if (boss.usesShield) {
      final pulse = 1 + math.sin(boss.poseTime * 8) * 0.1;
      final outer = boss.weakPointRadius * 1.48 * pulse;
      final bracket = Paint()
        ..color = const Color(0xFFFFE59B).withValues(alpha: 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.085
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 4; i++) {
        final start = i * math.pi / 2 + 0.35;
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: outer),
          start,
          math.pi / 2 - 0.7,
          false,
          bracket,
        );
      }
    }
    final glint = Paint()
      ..color = PinballStyle.gold.withValues(alpha: 0.8)
      ..strokeWidth = 0.045;
    canvas.drawLine(
      center - const Offset(0.22, 0),
      center + const Offset(0.22, 0),
      glint,
    );
    canvas.drawLine(
      center - const Offset(0, 0.3),
      center + const Offset(0, 0.3),
      glint,
    );
  }
}

/// A rising damage number: gold and large for a brooch critical, lilac and
/// smaller for a body hit.
class BossDamagePopup extends PositionComponent {
  BossDamagePopup({
    required this.damage,
    required super.position,
    this.critical = true,
  }) : super(priority: 120);

  final int damage;
  final bool critical;
  double _age = 0;
  TextPainter? _text;
  double _textOpacity = -1;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    position.y -= dt * 1.2;
    if (_age >= 0.9) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    // Fade in coarse steps so the text is laid out a few times, not per frame.
    final opacity =
        (((0.9 - _age) / 0.3).clamp(0.0, 1.0) * 8).roundToDouble() / 8;
    if (opacity != _textOpacity) {
      _text?.dispose();
      _text = _buildText(opacity);
      _textOpacity = opacity;
    }
    final text = _text!;
    text.paint(canvas, Offset(-text.width / 2, -text.height / 2));
  }

  TextPainter _buildText(double opacity) {
    final color = critical ? PinballStyle.gold : const Color(0xFFD9C2FF);
    return TextPainter(
      text: TextSpan(
        text: '−$damage',
        children: [
          if (critical)
            const TextSpan(text: '\n약점 격파', style: TextStyle(fontSize: 0.8)),
        ],
        style: TextStyle(
          color: color.withValues(alpha: opacity),
          fontFamily: 'Rajdhani',
          fontFamilyFallback: const ['sans-serif'],
          fontSize: critical ? 1.3 : 0.95,
          fontWeight: FontWeight.w600,
          height: 1.1,
          shadows: const [Shadow(color: Colors.black, offset: Offset(0, 0.08))],
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout();
  }

  @override
  void onRemove() {
    _text?.dispose();
    _text = null;
    super.onRemove();
  }
}

/// A continuous neon guide. Chain vertices share endpoints, so the ball can
/// never wedge between two separately placed rail pieces.
class TableWall extends BodyComponent<MonPinballGame> {
  TableWall(this.points) : super(priority: -10, renderBody: false);

  final List<Vector2> points;

  @override
  Body createBody() {
    final shape = ChainShape()..createChain(points);
    return world.createBody(BodyDef())
      ..createFixture(FixtureDef(shape, friction: 0.08, restitution: 0.6));
  }

  late final Path _path = () {
    final path = Path()..moveTo(points.first.x, points.first.y);
    for (final point in points.skip(1)) {
      path.lineTo(point.x, point.y);
    }
    return path;
  }();

  // Widening translucent strokes stand in for a blurred glow, which would
  // cost a board-sized offscreen pass every frame.
  static List<Paint> _buildTubeLayers(Color outer, Color core) => [
    for (final (color, width) in [
      (outer.withValues(alpha: 0.1), 0.62),
      (outer.withValues(alpha: 0.22), 0.36),
      (outer, 0.13),
      (core, 0.04),
    ])
      PinballStyle.createStrokePaint(
        color,
        width,
        cap: StrokeCap.round,
        join: StrokeJoin.round,
      ),
  ];

  static final _layers = _buildTubeLayers(
    PinballStyle.neon,
    const Color(0xFFE7ECFF),
  );
  static final _neonLayers = _buildTubeLayers(
    WorldVisualTheme.neon.railColor,
    WorldVisualTheme.neon.railCore,
  );
  static final _abyssLayers = _buildTubeLayers(
    WorldVisualTheme.abyss.railColor,
    WorldVisualTheme.abyss.railCore,
  );
  static final _shadow = PinballStyle.createStrokePaint(
    const Color(0xCC020612),
    0.42,
    cap: StrokeCap.round,
    join: StrokeJoin.round,
  );

  @override
  void render(Canvas canvas) {
    canvas.save();
    canvas.translate(0, 0.1);
    canvas.drawPath(_path, _shadow);
    canvas.restore();
    final layers = switch (game.currentWorld) {
      PinballWorld.garden => _layers,
      PinballWorld.neon => _neonLayers,
      PinballWorld.abyss => _abyssLayers,
    };
    for (final layer in layers) {
      canvas.drawPath(_path, layer);
    }
  }
}

class Slingshot extends BodyComponent<MonPinballGame> with ContactCallbacks {
  Slingshot({required this.vertices, required this.color})
    : super(priority: 1, renderBody: false);

  final List<Vector2> vertices;
  final Color color;
  double _flash = 0;
  double _punch = 0;
  late final Vector2 _center = _calculateCenter();

  @visibleForTesting
  double get hitPunchScale => PinballStyle.calculateHitPunchScale(_punch);

  @override
  Body createBody() {
    final shape = PolygonShape()..set(vertices);
    final body = world.createBody(BodyDef(userData: this));
    body.createFixture(
      FixtureDef(shape, userData: this, friction: 0.2, restitution: 1.25),
    );
    return body;
  }

  void resetFeedback() {
    _flash = 0;
    _punch = 0;
  }

  @override
  void beginContact(Object other, Contact contact) {
    if (other is PinballBall) {
      _flash = 1;
      _punch = 1;
      game.addScore(
        75,
        _center,
        selectSlingshotHitColor(game.currentWorld, color),
        'slingshot',
      );
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    _flash = math.max(0, _flash - dt * 4.8);
    _punch = math.max(0, _punch - dt / PinballStyle.hitPunchDuration);
  }

  @override
  void render(Canvas canvas) {
    final punchScale = hitPunchScale;
    final hasPunch = punchScale != 1;
    if (hasPunch) {
      canvas.save();
      canvas.translate(_center.x, _center.y);
      canvas.scale(punchScale);
      canvas.translate(-_center.x, -_center.y);
    }
    if (game.currentWorld != PinballWorld.garden) {
      drawWorldSlingshot(
        canvas,
        game.currentWorld,
        vertices,
        _flash,
        roleColor: color,
      );
      if (hasPunch) canvas.restore();
      return;
    }
    final points = vertices.map((v) => v.toOffset()).toList();
    final center = _center.toOffset();
    final path = Path()..addPolygon(points, true);
    final bounds = path.getBounds();
    if (game.configuration != null) {
      canvas.drawPath(
        path,
        PinballStyle.createStrokePaint(
          PinballStyle.silhouetteHalo,
          0.42,
          join: StrokeJoin.round,
        ),
      );
    }
    canvas.drawPath(
      path.shift(const Offset(0, 0.14)),
      Paint()..color = const Color(0xDD020613),
    );
    // A gold setting around a faceted glass face, as in the table mockup.
    canvas.drawPath(path, PinballStyle.createMetalPaint(bounds));
    final inset = [for (final point in points) center + (point - center) * 0.8];
    final face = Path()..addPolygon(inset, true);
    canvas.drawPath(face, PinballStyle.createLensPaint(bounds, color, _flash));
    final facet = Paint()
      ..color = Colors.white.withValues(alpha: 0.32 + _flash * 0.45)
      ..strokeWidth = 0.045;
    for (var i = 0; i < 3; i++) {
      final opposite = (inset[(i + 1) % 3] + inset[(i + 2) % 3]) / 2;
      canvas.drawLine(inset[i], opposite, facet);
    }
    if (_flash > 0) {
      canvas.drawPath(
        face,
        Paint()
          ..color = Colors.white.withValues(alpha: (_flash * 0.65).clamp(0, 1)),
      );
      canvas.drawPath(
        path,
        PinballStyle.createStrokePaint(
          Colors.white.withValues(alpha: _flash * 0.8),
          0.12,
          join: StrokeJoin.round,
        ),
      );
    }
    canvas.drawPath(
      face,
      Paint()
        ..color = Color.lerp(color, Colors.black, 0.55)!
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.06,
    );
    for (final point in points) {
      _drawGoldStud(canvas, point, 0.22);
    }
    if (hasPunch) canvas.restore();
  }

  Vector2 _calculateCenter() {
    final center = Vector2.zero();
    for (final vertex in vertices) {
      center.add(vertex);
    }
    return center..scale(1 / vertices.length);
  }
}

enum BumperStyle { jewel, post, moon }

class Bumper extends BodyComponent<MonPinballGame> with ContactCallbacks {
  Bumper({
    required this.bumperCenter,
    required double radius,
    required this.points,
    required this.color,
    this.style = BumperStyle.jewel,
    this.kick = 22,
    this.missionId,
  }) : _baseRadius = radius,
       super(priority: 5, renderBody: false);

  final Vector2 bumperCenter;
  final double _baseRadius;
  double get radius =>
      game.configuration != null &&
          game.currentWorld == PinballWorld.abyss &&
          style == BumperStyle.moon
      ? 2
      : _baseRadius;
  final int points;
  final Color color;
  final BumperStyle style;
  final String? missionId;

  /// Impulse added on contact, on top of the bouncy restitution.
  final double kick;
  double _flash = 0;
  double _punch = 0;
  double _cooldown = 0;

  @visibleForTesting
  double get hitPunchScale => PinballStyle.calculateHitPunchScale(_punch);

  @override
  Body createBody() {
    _selectCenter();
    final body = world.createBody(
      BodyDef(
        position: bumperCenter,
        userData: this,
        active:
            !(game.currentWorld == PinballWorld.abyss &&
                style == BumperStyle.post),
      ),
    );
    _createFixture(body);
    return body;
  }

  void _createFixture(Body body) {
    body.createFixture(
      FixtureDef(
        CircleShape()..radius = radius,
        userData: this,
        friction: 0.02,
        restitution: 1.55,
      ),
    );
  }

  void _selectCenter() {
    if (missionId != null) {
      bumperCenter.setFrom(game.findMissionHitPosition(missionId!));
    } else if (style == BumperStyle.post) {
      final left = bumperCenter.x < MonPinballGame.boardWidth / 2;
      bumperCenter.x = game.currentWorld == PinballWorld.neon
          ? (left ? 9 : 19)
          : (left ? 9.8 : 18.2);
    } else if (style == BumperStyle.moon) {
      // Leave the abyss's advertised center route open. The smaller radius
      // also keeps a full-ball gap above its mandatory lower-left target.
      bumperCenter.setValues(
        game.configuration != null && game.currentWorld == PinballWorld.abyss
            ? 10.5
            : MoonlitTable.moonCenter.dx,
        MoonlitTable.moonCenter.dy,
      );
    }
  }

  void selectWorld() {
    _selectCenter();
    body.setActive(
      !(game.currentWorld == PinballWorld.abyss && style == BumperStyle.post),
    );
    body.setTransform(bumperCenter, 0);
    final fixture = body.fixtures.single;
    if ((fixture.shape as CircleShape).radius != radius) {
      body.destroyFixture(fixture);
      _createFixture(body);
    }
    _flash = 0;
    _punch = 0;
    _cooldown = 0;
  }

  @override
  void beginContact(Object other, Contact contact) {
    if (other is PinballBall && _cooldown <= 0) {
      _flash = 1;
      _punch = 1;
      _cooldown = 0.18;
      final push = other.position - position;
      if (push.length2 > 0) {
        push.normalize();
        other.body.applyLinearImpulse(push..scale(kick));
      }
      game.addScore(
        points,
        position,
        selectBumperHitColor(game.currentWorld, style, color),
        'bumper',
        hitId: missionId,
      );
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    _flash = math.max(0, _flash - dt * 4.5);
    _punch = math.max(0, _punch - dt / PinballStyle.hitPunchDuration);
    _cooldown = math.max(0, _cooldown - dt);
  }

  @override
  void render(Canvas canvas) {
    if (!body.isActive) return;
    final punchScale = hitPunchScale;
    final hasPunch = punchScale != 1;
    if (hasPunch) {
      canvas.save();
      canvas.scale(punchScale);
    }
    if (game.currentWorld != PinballWorld.garden) {
      drawWorldBumper(
        canvas,
        game.currentWorld,
        style,
        radius,
        _flash,
        roleColor: color,
      );
      if (hasPunch) canvas.restore();
      return;
    }
    final darkSilhouette = game.configuration != null;
    switch (style) {
      case BumperStyle.jewel:
        drawJewelBumper(
          canvas,
          radius,
          color,
          _flash,
          darkSilhouette: darkSilhouette,
        );
      case BumperStyle.post:
        drawGoldPost(
          canvas,
          radius,
          color,
          _flash,
          darkSilhouette: darkSilhouette,
        );
      case BumperStyle.moon:
        drawMoonBumper(
          canvas,
          radius,
          _flash,
          darkSilhouette: darkSilhouette,
        );
    }
    if (hasPunch) canvas.restore();
  }
}

/// A pivoting bar beside the moon: hits spin it once and score.
class Spinner extends BodyComponent<MonPinballGame> with ContactCallbacks {
  Spinner({
    required this.spinnerCenter,
    required this.barAngle,
    required this.points,
  }) : super(priority: 4, renderBody: false);

  static const double halfLength = 1.75;
  static const double halfThickness = 0.3;

  final Vector2 spinnerCenter;

  /// Rest angle in radians; positive reads as \ on screen, negative as /.
  final double barAngle;
  final int points;
  double _spin = 0;
  double _cooldown = 0;

  @override
  Body createBody() {
    final shape = PolygonShape()
      ..setAsBox(halfLength, halfThickness, Vector2.zero(), barAngle);
    final body = world.createBody(
      BodyDef(
        position: spinnerCenter,
        userData: this,
        active: game.configuration == null,
      ),
    );
    body.createFixture(
      FixtureDef(shape, userData: this, friction: 0.05, restitution: 1.1),
    );
    return body;
  }

  @override
  void beginContact(Object other, Contact contact) {
    if (other is PinballBall && _cooldown <= 0) {
      _spin = 1;
      _cooldown = 0.12;
      game.addScore(points, position, PinballStyle.cyan, 'spinner');
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    _spin = math.max(0, _spin - dt * 2.8);
    _cooldown = math.max(0, _cooldown - dt);
  }

  @override
  void render(Canvas canvas) {
    if (!body.isActive) return;
    canvas.save();
    canvas.rotate(barAngle + _spin * math.pi * 2);
    const bounds = Rect.fromLTRB(
      -halfLength,
      -halfThickness,
      halfLength,
      halfThickness,
    );
    final capsule = RRect.fromRectAndRadius(
      bounds,
      const Radius.circular(halfThickness),
    );
    canvas.drawRRect(
      capsule.shift(const Offset(0, 0.15)),
      Paint()..color = const Color(0xDD030712),
    );
    canvas.drawRRect(
      capsule,
      PinballStyle.createLensPaint(bounds, PinballStyle.cyan, 0),
    );
    canvas.drawRRect(
      capsule,
      Paint()
        ..color = const Color(0xFF0E3C3A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.06,
    );
    canvas.drawLine(
      const Offset(-halfLength + 0.45, -0.12),
      const Offset(halfLength - 0.45, -0.12),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..strokeWidth = 0.05
        ..strokeCap = StrokeCap.round,
    );
    for (final end in const [-1.0, 1.0]) {
      final cap = Offset(end * (halfLength - 0.3), 0);
      _drawGoldStud(canvas, cap, 0.36);
      canvas.drawCircle(cap, 0.15, Paint()..color = const Color(0xFF1B1630));
    }
    canvas.restore();
  }
}

class DropTarget extends BodyComponent<MonPinballGame> with ContactCallbacks {
  DropTarget({
    required this.targetCenter,
    required this.targetAngle,
    this.missionId,
  }) : super(priority: 4, renderBody: false);

  static const double halfLength = 1.5;
  static const double halfHeight = 0.55;

  final Vector2 targetCenter;
  final double targetAngle;
  final String? missionId;
  double _flash = 0;
  double _punch = 0;
  double _cooldown = 0;

  @visibleForTesting
  double get hitPunchScale => PinballStyle.calculateHitPunchScale(_punch);

  @override
  Body createBody() {
    final shape = PolygonShape()..setAsBoxXY(halfLength, halfHeight);
    final body = world.createBody(
      BodyDef(position: targetCenter, angle: targetAngle, userData: this),
    );
    body.createFixture(
      FixtureDef(shape, userData: this, friction: 0.15, restitution: 1.0),
    );
    return body;
  }

  void resetFeedback() {
    _flash = 0;
    _punch = 0;
    _cooldown = 0;
  }

  @override
  void beginContact(Object other, Contact contact) {
    if (other is PinballBall && _cooldown <= 0) {
      _flash = 1;
      _punch = 1;
      _cooldown = 0.2;
      game.addScore(
        125,
        position,
        selectTargetHitColor(game.currentWorld),
        'target',
        hitId: missionId,
      );
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    _flash = math.max(0, _flash - dt * 5);
    _punch = math.max(0, _punch - dt / PinballStyle.hitPunchDuration);
    _cooldown = math.max(0, _cooldown - dt);
  }

  @override
  void render(Canvas canvas) {
    const bounds = Rect.fromLTRB(
      -halfLength,
      -halfHeight,
      halfLength,
      halfHeight,
    );
    final punchScale = hitPunchScale;
    final hasPunch = punchScale != 1;
    if (hasPunch) {
      canvas.save();
      canvas.scale(punchScale);
    }
    if (game.currentWorld != PinballWorld.garden) {
      drawWorldTarget(canvas, game.currentWorld, bounds, _flash);
      if (hasPunch) canvas.restore();
      return;
    }
    if (game.configuration != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          bounds.inflate(0.18),
          const Radius.circular(0.22),
        ),
        PinballStyle.silhouettePaint,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        bounds.shift(const Offset(0, 0.14)),
        const Radius.circular(0.14),
      ),
      Paint()..color = const Color(0xDD020613),
    );
    // A lacquered red tag between two gold caps with a stitched seam.
    final tag = bounds.deflate(0.06);
    canvas.drawRRect(
      RRect.fromRectAndRadius(tag, const Radius.circular(0.1)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(const Color(0xFFF0605A), Colors.white, _flash * 0.7)!,
            Color.lerp(const Color(0xFFC3302E), Colors.white, _flash * 0.45)!,
          ],
        ).createShader(tag),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(tag, const Radius.circular(0.1)),
      Paint()
        ..color = const Color(0xFF6B1418)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.05,
    );
    final seam = Paint()
      ..color = const Color(0xFF5A1015)
      ..strokeWidth = 0.06
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(-0.75, 0), const Offset(0.75, 0), seam);
    for (var i = 0; i < 4; i++) {
      final x = -0.42 + i * 0.28;
      canvas.drawLine(Offset(x + 0.08, -0.26), Offset(x - 0.08, 0.26), seam);
    }
    if (_flash > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(tag.deflate(0.14), const Radius.circular(0.08)),
        Paint()
          ..color = Colors.white.withValues(alpha: (_flash * 0.85).clamp(0, 1)),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          bounds.inflate(0.14),
          const Radius.circular(0.2),
        ),
        PinballStyle.createStrokePaint(
          Colors.white.withValues(alpha: _flash * 0.85),
          0.1,
        ),
      );
    }
    for (final end in const [-1.0, 1.0]) {
      final cap = Rect.fromCenter(
        center: Offset(end * (halfLength - 0.2), 0),
        width: 0.42,
        height: halfHeight * 2 + 0.06,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(cap, const Radius.circular(0.12)),
        PinballStyle.createMetalPaint(cap),
      );
    }
    if (hasPunch) canvas.restore();
  }
}

class Flipper extends BodyComponent<MonPinballGame> {
  Flipper._({
    required this.pivot,
    required this.isLeft,
    required this.restAngle,
    required this.activeAngle,
  }) : super(priority: 10, renderBody: false);

  factory Flipper.left(Vector2 pivot) => Flipper._(
    pivot: pivot,
    isLeft: true,
    restAngle: 0.44,
    activeAngle: -0.42,
  );

  factory Flipper.right(Vector2 pivot) => Flipper._(
    pivot: pivot,
    isLeft: false,
    restAngle: -0.44,
    activeAngle: 0.42,
  );

  static const double length = 5.9;
  static const double baseRadius = 0.75;
  static const double tipRadius = 0.42;

  final Vector2 pivot;
  final bool isLeft;
  final double restAngle;
  final double activeAngle;
  bool isPressed = false;

  double get _direction => isLeft ? 1.0 : -1.0;

  /// Outer tangents of the base and tip circles, clockwise from the base top.
  List<Vector2> get _tangents {
    final sine = (baseRadius - tipRadius) / length;
    final cosine = math.sqrt(1 - sine * sine);
    final dx = _direction;
    return [
      Vector2(dx * baseRadius * sine, -baseRadius * cosine),
      Vector2(dx * (length + tipRadius * sine), -tipRadius * cosine),
      Vector2(dx * (length + tipRadius * sine), tipRadius * cosine),
      Vector2(dx * baseRadius * sine, baseRadius * cosine),
    ];
  }

  @override
  Body createBody() {
    final body = world.createBody(
      BodyDef(
        type: BodyType.kinematic,
        position: pivot,
        angle: restAngle,
        allowSleep: false,
      ),
    );
    // The tapered blade: a rounded base, a rounded tip and the hull between.
    for (final shape in <Shape>[
      CircleShape(radius: baseRadius),
      CircleShape(radius: tipRadius, position: Vector2(_direction * length, 0)),
      PolygonShape()..set(_tangents),
    ]) {
      body.createFixture(
        FixtureDef(shape, density: 4, friction: 0.22, restitution: 0.18),
      );
    }
    return body;
  }

  @override
  void update(double dt) {
    super.update(dt);
    final target = isPressed ? activeAngle : restAngle;
    final delta = target - body.angle;
    if (delta.abs() < 0.025) {
      body.angularVelocity = 0;
      if (!world.physicsWorld.isLocked) {
        body.setTransform(pivot, target);
      }
      return;
    }
    body.angularVelocity = (delta * 24).clamp(-24.0, 24.0);
  }

  @override
  void render(Canvas canvas) {
    final tip = Offset(_direction * length, 0);
    final t = _tangents.map((v) => v.toOffset()).toList();
    final shape = Path()
      ..moveTo(t[0].dx, t[0].dy)
      ..lineTo(t[1].dx, t[1].dy)
      ..arcToPoint(
        t[2],
        radius: const Radius.circular(tipRadius),
        clockwise: isLeft,
      )
      ..lineTo(t[3].dx, t[3].dy)
      ..arcToPoint(
        t[0],
        radius: const Radius.circular(baseRadius),
        clockwise: isLeft,
      )
      ..close();
    final world = game.currentWorld;
    final theme = WorldVisualTheme.of(world);
    final bladeColor = switch (world) {
      PinballWorld.garden => PinballStyle.cyan,
      PinballWorld.neon => const Color(0xFFE958C6),
      PinballWorld.abyss => const Color(0xFF39C7B9),
    };
    canvas.drawPath(
      shape.shift(const Offset(0, 0.16)),
      Paint()..color = const Color(0xDD000000),
    );
    canvas.drawPath(
      shape,
      PinballStyle.createLensPaint(
        shape.getBounds(),
        bladeColor,
        isPressed ? 0.5 : 0,
      ),
    );
    canvas.drawPath(
      shape,
      Paint()
        ..color = theme.trimColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.08,
    );
    canvas.drawLine(
      Offset(_direction * 1.1, -0.36),
      tip + Offset(-_direction * 0.4, -0.24),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.7)
        ..strokeWidth = 0.06
        ..strokeCap = StrokeCap.round,
    );
    if (world == PinballWorld.garden) {
      _drawGoldStud(canvas, tip, 0.3);
      // Gold mon cap with a five-petal flower over the pivot.
      _drawGoldStud(canvas, Offset.zero, 0.64);
      canvas.drawCircle(
        Offset.zero,
        0.48,
        Paint()..color = const Color(0xFF1A1733),
      );
      for (var i = 0; i < 5; i++) {
        final a = -math.pi / 2 + i * math.pi * 2 / 5;
        canvas.drawCircle(
          Offset(math.cos(a), math.sin(a)) * 0.2,
          0.13,
          Paint()..color = PinballStyle.text,
        );
      }
      canvas.drawCircle(Offset.zero, 0.08, Paint()..color = PinballStyle.gold);
    } else if (world == PinballWorld.neon) {
      _drawThemedPinStud(canvas, tip, 0.3, theme);
      _drawThemedPinStud(canvas, Offset.zero, 0.64, theme);
      canvas.drawCircle(
        Offset.zero,
        0.48,
        Paint()..color = const Color(0xFF1F0D2E),
      );
      final hex = Path();
      for (var i = 0; i < 6; i++) {
        final a = -math.pi / 2 + i * math.pi / 3;
        final p = Offset(math.cos(a), math.sin(a)) * 0.32;
        if (i == 0) {
          hex.moveTo(p.dx, p.dy);
        } else {
          hex.lineTo(p.dx, p.dy);
        }
      }
      hex.close();
      canvas.drawPath(
        hex,
        Paint()
          ..color = theme.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.08,
      );
      canvas.drawCircle(Offset.zero, 0.14, Paint()..color = theme.secondary);
    } else {
      _drawThemedPinStud(canvas, tip, 0.3, theme);
      _drawThemedPinStud(canvas, Offset.zero, 0.64, theme);
      canvas.drawCircle(
        Offset.zero,
        0.48,
        Paint()..color = const Color(0xFF072429),
      );
      canvas.drawCircle(
        Offset.zero,
        0.3,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.35, -0.35),
            colors: [Colors.white, Color(0xFF9DF7EE), Color(0xFF3E8E9E)],
          ).createShader(Rect.fromCircle(center: Offset.zero, radius: 0.3)),
      );
    }
  }
}

class PinballBall extends BodyComponent<MonPinballGame> with ContactCallbacks {
  PinballBall({required this.startPosition})
    : super(priority: 80, renderBody: false);

  final Vector2 startPosition;
  static const double radius = 0.7;

  @override
  Body createBody() {
    final shape = CircleShape()..radius = radius;
    final body = world.createBody(
      BodyDef(
        // Hold the ball at the plunger until the player launches it.
        type: BodyType.static,
        position: startPosition,
        linearDamping: 0.08,
        angularDamping: 0.18,
        bullet: true,
        allowSleep: false,
        userData: this,
      ),
    );
    body.createFixture(
      FixtureDef(
        shape,
        userData: this,
        density: 2.3,
        friction: 0.18,
        restitution: 0.72,
      ),
    );
    return body;
  }

  void launch(double power) {
    body.setType(BodyType.dynamic);
    body.setAwake(true);
    body.linearVelocity = Vector2(0, -57.5 - 42.5 * power);
    body.angularVelocity = 18 * power;
  }

  @override
  void render(Canvas canvas) {
    final seatedSpringOffset =
        body.bodyType == BodyType.static &&
            game.hud.value.launchCharge == 0 &&
            game._lotusScoop?.isHolding != true
        ? game.plungerReboundOffset
        : 0.0;
    if (seatedSpringOffset != 0) {
      canvas.save();
      canvas.translate(0, seatedSpringOffset);
    }
    final velocity = body.linearVelocity;
    if (body.bodyType == BodyType.dynamic && velocity.length2 > 4) {
      final a = body.angle;
      final local = Offset(
        velocity.x * math.cos(a) + velocity.y * math.sin(a),
        -velocity.x * math.sin(a) + velocity.y * math.cos(a),
      );
      final unit = local / local.distance;
      final tail = unit * -(local.distance * 0.05).clamp(0.2, 3.0);
      final side = Offset(-unit.dy, unit.dx) * 0.32;
      canvas.drawPath(
        Path()
          ..moveTo(tail.dx, tail.dy)
          ..lineTo(side.dx, side.dy)
          ..lineTo(-side.dx, -side.dy)
          ..close(),
        Paint()
          ..shader = ui.Gradient.linear(tail, Offset.zero, [
            PinballStyle.cyan.withValues(alpha: 0),
            PinballStyle.text.withValues(alpha: 0.65),
          ]),
      );
    }
    canvas.drawCircle(
      Offset.zero,
      radius + 0.12,
      Paint()..color = const Color(0xFF090C20),
    );
    canvas.drawCircle(
      Offset.zero,
      radius,
      Paint()
        ..shader = ui.Gradient.radial(
          const Offset(-0.2, -0.2),
          radius * 1.5,
          const [Colors.white, Color(0xFFFFF6CF), Color(0xFFD8CEA5)],
          const [0, 0.6, 1],
        ),
    );
    if (seatedSpringOffset != 0) {
      canvas.restore();
    }
  }
}

/// The plunger housing below the lane floor, with charge ticks above it.
class LauncherView extends Component with HasGameReference<MonPinballGame> {
  LauncherView() : super(priority: 15);

  static const double _springStiffness = 260;
  static const double _springDamping = 14.5;
  static const double _minOvershoot = -0.32;

  double _charge = 0;
  double _springOffset = 0;
  double _springVelocity = 0;

  double get charge => _charge;
  set charge(double value) {
    _charge = value.clamp(0.0, 1.0);
    if (_charge > 0) {
      _springOffset = 0;
      _springVelocity = 0;
    }
  }

  double get reboundOffset => _charge > 0 ? 0 : _springOffset;
  double get headOffset =>
      _charge > 0 ? _charge * MonPinballGame.plungerTravel : _springOffset;
  bool get isAnimating =>
      _springOffset.abs() > 0.004 || _springVelocity.abs() > 0.02;

  void reset() {
    _charge = 0;
    _springOffset = 0;
    _springVelocity = 0;
  }

  /// Compresses the coil downward when a ball lands or resets onto the plunger.
  void triggerImpact(double impactSpeed) {
    if (_charge > 0) return;
    final clamped = impactSpeed.clamp(4.0, 45.0);
    final impulse = 9.0 + clamped * 0.62;
    _springVelocity = math.max(_springVelocity, impulse);
    _springOffset = math.max(_springOffset, 0.12);
  }

  /// Snaps the plunger head upward with elastic recoil after releasing a shot.
  void triggerLaunch(double fromCharge) {
    final clamped = fromCharge.clamp(0.0, 1.0);
    _charge = 0;
    _springOffset = clamped * MonPinballGame.plungerTravel;
    _springVelocity = -28.0 - clamped * 28.0;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_charge > 0 || !isAnimating || !dt.isFinite || dt <= 0) return;
    final clampedDt = math.min(dt, 0.1);
    final steps = math.max(1, (clampedDt * 120).ceil());
    final stepDt = clampedDt / steps;
    for (var i = 0; i < steps; i++) {
      final acceleration =
          -_springStiffness * _springOffset - _springDamping * _springVelocity;
      _springVelocity += acceleration * stepDt;
      _springOffset = (_springOffset + _springVelocity * stepDt).clamp(
        _minOvershoot,
        MonPinballGame.plungerTravel + 0.2,
      );
    }
    if (!isAnimating) {
      _springOffset = 0;
      _springVelocity = 0;
    }
  }

  @override
  void render(Canvas canvas) {
    const lane = MonPinballGame.launchLane;
    final world = game.currentWorld;
    final theme = WorldVisualTheme.of(world);
    final tickColor = world == PinballWorld.garden
        ? PinballStyle.cyan
        : theme.accent;
    final x = lane.center.dx;
    for (var tick = 0; tick < 5; tick++) {
      final lit = _charge * 5 > tick;
      canvas.drawLine(
        Offset(x - 0.42, lane.bottom - 1.8 - tick * 0.9),
        Offset(x + 0.42, lane.bottom - 1.8 - tick * 0.9),
        Paint()
          ..color = tickColor.withValues(alpha: lit ? 0.95 : 0.3)
          ..strokeWidth = 0.14,
      );
    }

    // Pulling or ball impact draws the head down and compresses the coil on a
    // fixed base; release snaps it upward with damped elastic rebound.
    final housing = Rect.fromLTRB(
      lane.left + 0.15,
      lane.bottom + 0.15,
      lane.right - 0.15,
      lane.bottom + 5.6,
    );
    final capsule = RRect.fromRectAndRadius(
      housing,
      const Radius.circular(0.55),
    );
    canvas.drawRRect(capsule, Paint()..color = const Color(0xFF070B1A));
    canvas.drawRRect(
      capsule,
      theme.createMetalPaint(housing)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.16,
    );
    final displacement = headOffset;
    final compression = (displacement / MonPinballGame.plungerTravel).clamp(
      0.0,
      1.0,
    );
    final headTop = lane.bottom + displacement;
    final springTop = headTop + 0.62;
    final base = Rect.fromLTRB(
      x - 0.6,
      housing.bottom - 0.62,
      x + 0.6,
      housing.bottom - 0.2,
    );
    canvas.drawLine(
      Offset(x, springTop),
      Offset(x, base.top),
      Paint()
        ..color = const Color(0xFF6F7C92)
        ..strokeWidth = 0.14,
    );
    const turns = 8;
    final coil = (base.top - springTop) / turns;
    final spring = Path()..moveTo(x, springTop);
    for (var turn = 0; turn < turns; turn++) {
      spring
        ..lineTo(x - 0.62, springTop + (turn + 0.25) * coil)
        ..lineTo(x + 0.62, springTop + (turn + 0.75) * coil);
    }
    spring.lineTo(x, base.top);
    canvas.drawPath(
      spring,
      Paint()
        ..color = Color.lerp(
          const Color(0xFFC9D3E6),
          tickColor,
          compression * 0.5,
        )!
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.1,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(base, const Radius.circular(0.1)),
      theme.createMetalPaint(base),
    );
    final head = Rect.fromLTWH(x - 0.72, headTop - 0.04, 1.44, 0.66);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        head,
        topLeft: const Radius.circular(0.3),
        topRight: const Radius.circular(0.3),
        bottomLeft: const Radius.circular(0.12),
        bottomRight: const Radius.circular(0.12),
      ),
      theme.createMetalPaint(head),
    );
  }
}

class PulseRing extends PositionComponent {
  PulseRing({required Vector2 position, required this.color})
    : super(position: position, priority: 50);

  final Color color;
  double _age = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    if (_age >= 0.45) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final t = (_age / 0.45).clamp(0.0, 1.0);
    canvas.drawCircle(
      Offset.zero,
      0.8 + t * 2.2,
      Paint()
        ..color = color.withValues(alpha: (1 - t) * 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.16,
    );
  }
}

void _drawGoldStud(Canvas canvas, Offset center, double radius) {
  final bounds = Rect.fromCircle(center: center, radius: radius);
  canvas.drawCircle(center, radius, PinballStyle.createMetalPaint(bounds));
  canvas.drawCircle(
    center,
    radius,
    Paint()
      ..color = const Color(0xFF5B421F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * 0.16,
  );
  canvas.drawCircle(
    center - Offset(radius, radius) * 0.3,
    radius * 0.25,
    Paint()..color = Colors.white.withValues(alpha: 0.55),
  );
}

void _drawThemedPinStud(
  Canvas canvas,
  Offset center,
  double radius,
  WorldVisualTheme theme,
) {
  final bounds = Rect.fromCircle(center: center, radius: radius);
  canvas.drawCircle(center, radius, theme.createMetalPaint(bounds));
  canvas.drawCircle(
    center,
    radius,
    Paint()
      ..color = theme.surfaceDeep
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * 0.16,
  );
  canvas.drawCircle(
    center - Offset(radius, radius) * 0.3,
    radius * 0.25,
    Paint()..color = Colors.white.withValues(alpha: 0.5),
  );
}
