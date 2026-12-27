import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame_forge2d/flame_forge2d.dart';
import 'package:flutter/material.dart';

import 'pinball_game.dart';
import 'pinball_progress.dart';
import 'pinball_style.dart';

/// A yielding leaf: the picture and the bounded physical hinge turn together.
class GardenPetalFlap extends BodyComponent<MonPinballGame> {
  GardenPetalFlap({required this.right})
    : super(priority: 5, renderBody: false);

  final bool right;
  late Body _pivot;
  late RevoluteJoint _joint;
  double get _restAngle => right ? -0.5 : 0.5;
  Vector2 get _center => Vector2(right ? 20.7 : 5.75, 31.2);

  @override
  Body createBody() {
    final active = game.currentWorld == PinballWorld.garden;
    _pivot = world.createBody(BodyDef(position: _center, active: active));
    final leaf = world.createBody(
      BodyDef(
        type: BodyType.dynamic,
        position: _center,
        angle: _restAngle,
        active: active,
        gravityScale: Vector2.zero(),
        angularDamping: 1.5,
        userData: this,
      ),
    );
    leaf.createFixture(
      FixtureDef(
        PolygonShape()..setAsBoxXY(1.75, 0.28),
        density: 0.6,
        friction: 0.08,
        restitution: 0.45,
        userData: this,
      ),
    );
    _joint = RevoluteJoint(
      RevoluteJointDef()
        ..initialize(_pivot, leaf, _center)
        ..enableLimit = true
        ..lowerAngle = -0.65
        ..upperAngle = 0.65
        ..enableMotor = true
        ..motorSpeed = 0
        ..maxMotorTorque = 3,
    );
    world.createJoint(_joint);
    return leaf;
  }

  void selectLayout() {
    final active = game.currentWorld == PinballWorld.garden;
    _pivot.setActive(active);
    body.setActive(active);
    body.setTransform(_center, _restAngle);
    body.linearVelocity = Vector2.zero();
    body.angularVelocity = 0;
    _joint.motorSpeed = 0;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (body.isActive) {
      _joint.motorSpeed = (-_joint.jointAngle() * 4).clamp(-2.0, 2.0);
    }
  }

  @override
  void render(Canvas canvas) {
    if (!body.isActive) return;
    const bounds = Rect.fromLTRB(-1.75, -0.28, 1.75, 0.28);
    final capsule = RRect.fromRectAndRadius(bounds, const Radius.circular(0.28));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        bounds.inflate(0.16),
        const Radius.circular(0.4),
      ),
      Paint()..color = PinballStyle.silhouetteHalo,
    );
    canvas.drawRRect(
      capsule.shift(const Offset(0, 0.14)),
      Paint()..color = const Color(0xCC020612),
    );
    canvas.drawRRect(
      capsule,
      PinballStyle.createLensPaint(bounds, const Color(0xFF7CF5CE), 0.22),
    );
    canvas.drawLine(
      const Offset(-1.35, -0.14),
      const Offset(1.35, -0.14),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.6)
        ..strokeWidth = 0.065
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawRRect(
      capsule,
      Paint()
        ..color = const Color(0xFFFFF1C2)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.09,
    );
    final vein = Paint()
      ..color = const Color(0xFF144740)
      ..strokeWidth = 0.06;
    canvas.drawLine(const Offset(-1.55, 0), const Offset(1.55, 0), vein);
    for (final x in [-1.1, -0.6, 0.6, 1.1]) {
      canvas.drawLine(Offset(x, 0), Offset(x + 0.2, -0.18), vein);
      canvas.drawLine(Offset(x, 0), Offset(x + 0.2, 0.18), vein);
    }
    canvas.drawCircle(
      Offset.zero,
      0.33,
      PinballStyle.createMetalPaint(
        Rect.fromCircle(center: Offset.zero, radius: 0.33),
      ),
    );
    canvas.drawCircle(
      Offset.zero,
      0.16,
      Paint()..color = const Color(0xFFFFE7A3),
    );
  }

  @override
  void onRemove() {
    // Destroying the extra anchor also destroys its joint, before the leaf.
    if (!world.isRemoving || world.destroyBodiesOnRemove) {
      world.destroyBody(_pivot);
    }
    super.onRemove();
  }
}

/// A short, visible catch and kick. It is a field, not a solid cup or a trap.
class GardenLotusScoop extends Component with HasGameReference<MonPinballGame> {
  GardenLotusScoop() : super(priority: 4);

  static final center = Vector2(14, 28.8);
  PinballBall? _heldBall;
  double _holdRemaining = 0;
  double _cooldown = 0;
  double _elapsed = 0;
  double _exitSide = 1;
  bool get isActive =>
      game.currentWorld == PinballWorld.garden && game.usesSecondaryWorldDevice;
  bool get isHolding => _heldBall != null;

  void resetBallState() {
    _heldBall = null;
    _holdRemaining = 0;
    _cooldown = 0;
  }

  void selectLayout() {
    resetBallState();
    _elapsed = 0;
  }

  void updateBall(PinballBall ball, Vector2? from, double dt) {
    if (!isActive || dt <= 0) return;
    _elapsed += dt;
    _cooldown = math.max(0, _cooldown - dt);
    if (_heldBall != null) {
      _holdRemaining -= dt;
      if (_holdRemaining <= 0) {
        _heldBall = null;
        _cooldown = 1.0;
        ball.body.setType(BodyType.dynamic);
        ball.body.setAwake(true);
        ball.body.linearVelocity = Vector2(_exitSide * 14, -50);
        game.addScore(150, center, const Color(0xFFFFBDE2), '수련 발사');
      }
      return;
    }
    if (_cooldown > 0 ||
        from == null ||
        ball.body.bodyType != BodyType.dynamic ||
        ball.body.linearVelocity.y <= 0 ||
        from.y > center.y + 0.4) {
      return;
    }
    final delta = ball.position - from;
    final t = delta.length2 == 0
        ? 0.0
        : ((center - from).dot(delta) / delta.length2).clamp(0.0, 1.0);
    if ((from + delta * t).distanceTo(center) > 1.05) return;
    _exitSide = from.x < center.x ? 1 : -1;
    _heldBall = ball;
    _holdRemaining = 0.3;
    ball.body.setType(BodyType.static);
    ball.body.setTransform(center, 0);
    ball.body.linearVelocity = Vector2.zero();
  }

  @override
  void render(Canvas canvas) {
    if (!isActive) return;
    canvas.save();
    canvas.translate(center.x, center.y);
    canvas.drawCircle(
      Offset.zero,
      1.76,
      Paint()..color = PinballStyle.silhouetteHalo,
    );
    canvas.drawCircle(
      const Offset(0, 0.14),
      1.62,
      Paint()..color = const Color(0x99020612),
    );
    for (var petal = 0; petal < 8; petal++) {
      canvas.save();
      canvas.rotate(petal * math.pi / 4);
      final oval = Rect.fromCenter(
        center: const Offset(0, -0.92),
        width: isHolding ? 0.6 : 0.86,
        height: isHolding ? 1.08 : 1.46,
      );
      canvas.drawOval(
        oval,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: petal.isEven
                ? const [Color(0xFFFFD8F1), Color(0xFFE07EC2)]
                : const [Color(0xFFE0ACE3), Color(0xFF8A54A6)],
          ).createShader(oval),
      );
      canvas.drawOval(
        oval,
        Paint()
          ..color = const Color(0x88FFE9B2)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.055,
      );
      canvas.restore();
    }
    canvas.drawCircle(
      Offset.zero,
      1.05,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF4A8E96), Color(0xFF17313D)],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1.05)),
    );
    canvas.drawCircle(
      Offset.zero,
      1.05,
      PinballStyle.createMetalPaint(
        Rect.fromCircle(center: Offset.zero, radius: 1.05),
      )
        ..style = PaintingStyle.stroke
        ..strokeWidth = isHolding ? 0.15 : 0.09,
    );
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: 0.82),
      -math.pi / 2,
      math.pi * 2 * (isHolding ? _holdRemaining / 0.3 : 0.18),
      false,
      Paint()
        ..color = const Color(0xFFFFEEBD)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.12
        ..strokeCap = StrokeCap.round,
    );
    if (isHolding) {
      _drawEjectionPreview(canvas);
    }
    final ripple = 1.85 + math.sin(_elapsed * 2) * 0.12;
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: ripple),
      0.2,
      math.pi * 0.7,
      false,
      Paint()
        ..color = const Color(0x667CE0CE)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.055,
    );
    canvas.restore();
  }

  void _drawEjectionPreview(Canvas canvas) {
    final launchAngle = math.atan2(-50, _exitSide * 14);
    final charge = (1 - _holdRemaining / 0.3).clamp(0.0, 1.0);
    final tipX = 3.05 + charge * 0.45;
    canvas.save();
    canvas.rotate(launchAngle);
    final shaft = Path()
      ..moveTo(1.32, 0)
      ..lineTo(tipX, 0);
    final frontHead = Path()
      ..moveTo(tipX - 0.52, -0.42)
      ..lineTo(tipX + 0.08, 0)
      ..lineTo(tipX - 0.52, 0.42);
    final trailingHead = Path()
      ..moveTo(tipX - 1.02, -0.34)
      ..lineTo(tipX - 0.52, 0)
      ..lineTo(tipX - 1.02, 0.34);
    final backing = Paint()
      ..color = PinballStyle.silhouetteHalo
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.34
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(shaft, backing);
    canvas.drawPath(frontHead, backing);
    final glow = Paint()
      ..color = const Color(0xFFFFB8E6).withValues(alpha: 0.45 + charge * 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.22
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(shaft, glow);
    canvas.drawPath(frontHead, glow);
    final core = Paint()
      ..color = Color.lerp(const Color(0xFFFFE599), Colors.white, charge * 0.6)!
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.115
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(shaft, core);
    canvas.drawPath(frontHead, core);
    canvas.drawPath(
      trailingHead,
      core..color = const Color(0xFFFFD1EB).withValues(alpha: 0.65 + charge * 0.3),
    );
    canvas.restore();
  }
}

/// A painted directional lane with one bounded kick for each forward entry.
class NeonBoostRail extends Component with HasGameReference<MonPinballGame> {
  NeonBoostRail() : super(priority: 3);

  static final start = Vector2(21.5, 36.2);
  static final end = Vector2(19.1, 32.6);
  static final _direction = (end - start)..normalize();
  static final _angle = math.atan2(_direction.y, _direction.x);
  static const _region = Rect.fromLTRB(-0.3, -0.75, 4.63, 0.75);
  bool _inside = false;
  double _cooldown = 0;
  double _flash = 0;
  double _elapsed = 0;
  bool get isActive =>
      game.currentWorld == PinballWorld.neon && game.usesSecondaryWorldDevice;

  void resetBallState() {
    _inside = false;
    _cooldown = 0;
    _flash = 0;
  }

  void selectLayout() {
    resetBallState();
    _elapsed = 0;
  }

  Vector2 _toLocal(Vector2 at) {
    final delta = at - start;
    return Vector2(
      delta.dot(_direction),
      delta.x * -_direction.y + delta.y * _direction.x,
    );
  }

  void updateBall(PinballBall ball, Vector2? from, double dt) {
    if (!isActive || dt <= 0) return;
    _elapsed += dt;
    _cooldown = math.max(0, _cooldown - dt);
    _flash = math.max(0, _flash - dt * 3);
    if (from == null || ball.body.bodyType != BodyType.dynamic) return;
    final local = _toLocal(ball.position);
    final inside = _region.contains(Offset(local.x, local.y));
    if (!_inside &&
        _cooldown <= 0 &&
        _crossesRegion(_toLocal(from), local, _region) &&
        ball.body.linearVelocity.dot(_direction) > 2) {
      final speed = (ball.body.linearVelocity.length + 24).clamp(32.0, 60.0);
      ball.body.linearVelocity = _direction * speed;
      _cooldown = 0.35;
      _flash = 1;
      game.addScore(100, ball.position, const Color(0xFFD8FF66), '가속 레일');
    }
    _inside = inside;
  }

  @override
  void render(Canvas canvas) {
    if (!isActive) return;
    const theme = WorldVisualTheme.neon;
    const lime = Color(0xFFD2FF4F);
    const goldLime = Color(0xFFFFE77A);
    canvas.save();
    canvas.translate(start.x, start.y);
    canvas.rotate(_angle);
    final frame = RRect.fromRectAndRadius(_region, const Radius.circular(0.34));
    // Dark silhouette backing lifts the rail cleanly off the floor circuits.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        _region.inflate(0.18),
        const Radius.circular(0.46),
      ),
      Paint()..color = PinballStyle.silhouetteHalo,
    );
    // Entry guide funnel arc signalling where to enter the boost lane.
    final entryPulse = 0.5 + 0.5 * math.sin(_elapsed * 4.2);
    final entryArcRect = Rect.fromCenter(
      center: Offset(_region.left + 0.12, 0),
      width: 1.05,
      height: _region.height + 0.45,
    );
    canvas.drawArc(
      entryArcRect,
      math.pi * 0.64,
      math.pi * 0.72,
      false,
      Paint()
        ..color = lime.withValues(alpha: 0.25 + entryPulse * 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.24
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawArc(
      entryArcRect,
      math.pi * 0.64,
      math.pi * 0.72,
      false,
      Paint()
        ..color = Color.lerp(lime, Colors.white, 0.35 + entryPulse * 0.45)!
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.095
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawRRect(
      frame,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            const Color(0xC01B1233),
            Color.lerp(
              const Color(0xD62A2C1C),
              const Color(0xE6E4FF7A),
              _flash,
            )!,
          ],
        ).createShader(_region),
    );
    final edge = Paint()
      ..color = Color.lerp(lime, Colors.white, _flash)!
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.095
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawRRect(frame, edge);
    for (final x in [_region.left + 0.16, _region.right - 0.16]) {
      canvas.drawLine(
        Offset(x, _region.top + 0.05),
        Offset(x, _region.bottom - 0.05),
        theme.createMetalPaint(_region)..strokeWidth = 0.15,
      );
    }
    // Four fixed chevrons centered symmetrically between the end metal bars
    // (`x = -0.065` .. `4.395`) and lit sequentially in a forward chase pulse.
    const chevronCount = 4;
    const firstX = 0.65;
    const lastX = 3.8;
    const step = (lastX - firstX) / (chevronCount - 1);
    final phase = (_elapsed * 5.2) % chevronCount;
    for (var i = 0; i < chevronCount; i++) {
      final x = firstX + i * step;
      final dist = (phase - i + chevronCount) % chevronCount;
      final wave = dist < 1.35 ? (1 - dist / 1.35) : 0.0;
      final lit = math.max(_flash, 0.25 + wave * 0.75);
      final chevron = Path()
        ..moveTo(x - 0.34, -0.44)
        ..lineTo(x + 0.22, 0)
        ..lineTo(x - 0.34, 0.44);
      canvas.drawPath(
        chevron,
        Paint()
          ..color = lime.withValues(alpha: 0.14 + lit * 0.36)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.28
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawPath(
        chevron,
        Paint()
          ..color = Color.lerp(
            Color.lerp(lime, goldLime, 0.45)!,
            Colors.white,
            (lit - 0.25).clamp(0.0, 1.0) * 0.8,
          )!
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.13
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
    canvas.restore();
  }
}

/// A horizontal current; gravity and an open vertical escape stay intact.
class AbyssCurrent extends Component with HasGameReference<MonPinballGame> {
  AbyssCurrent() : super(priority: 2);

  static const region = Rect.fromLTRB(10, 26.5, 18, 31.5);

  /// Swept contact box expanded by half a ball radius so balls visually grazing
  /// the water border catch the current without infringing on the side sluices.
  static final hitRegion = region.inflate(PinballBall.radius * 0.5);

  static const double ascendingMaxFlowSpeed = 20.0;
  static const double descendingMaxFlowSpeed = 28.0;
  static const double ascendingAcceleration = 54.0;
  static const double descendingAcceleration = 76.0;
  static const double ascendingEntryImpulse = 5.0;
  static const double descendingEntryImpulse = 9.5;
  static const double plungeDragThreshold = 18.0;
  static const double entryPlungeDamping = 0.3;
  static const double plungeDragRate = 4.0;

  double _elapsed = 0;
  double _entryCooldown = 0;
  double _surge = 0;
  bool _ballInside = false;
  Offset? _splashPos;
  double _splashDirection = 1;

  bool get isActive =>
      game.currentWorld == PinballWorld.abyss && game.usesSecondaryWorldDevice;
  double get _direction => (_elapsed / 3).floor().isEven ? 1 : -1;

  @visibleForTesting
  double get surgeStrength => _surge;

  @visibleForTesting
  double get splashDirection => _splashDirection;

  void resetBallState() {
    _ballInside = false;
    _entryCooldown = 0;
    _surge = 0;
    _splashPos = null;
    _splashDirection = 1;
  }

  void selectLayout() {
    _elapsed = 0;
    resetBallState();
  }

  void updateBall(PinballBall ball, Vector2? from, double dt) {
    if (!isActive || dt <= 0) return;
    _elapsed += dt;
    _entryCooldown = math.max(0, _entryCooldown - dt);
    _surge = math.max(0, _surge - dt * 2.8);
    if (from == null || ball.body.bodyType != BodyType.dynamic) {
      _ballInside = false;
      return;
    }
    final crossed = _crossesRegion(from, ball.position, hitRegion);
    if (!crossed) {
      _ballInside = false;
      return;
    }
    final velocity = ball.body.linearVelocity;
    final entering = !_ballInside && _entryCooldown <= 0;
    if (entering) {
      _entryCooldown = 0.25;
    }

    // Smoothly blend between controllable upward boss-aiming carry (vy <= -6)
    // and full downward/lateral carry (vy >= 2) so strong flipper shots upward
    // stay predictable with no cliff at an arbitrary speed threshold.
    final carryWeight = ((velocity.y + 6) / 8).clamp(0.0, 1.0);
    final maxSpeed =
        ascendingMaxFlowSpeed +
        (descendingMaxFlowSpeed - ascendingMaxFlowSpeed) * carryWeight;
    final accel =
        ascendingAcceleration +
        (descendingAcceleration - ascendingAcceleration) * carryWeight;
    final entryImpulse =
        ascendingEntryImpulse +
        (descendingEntryImpulse - ascendingEntryImpulse) * carryWeight;

    // Push horizontal velocity toward the bounded flow without braking a ball
    // already moving faster in the current's direction.
    final signedSpeed = velocity.x * _direction;
    var deltaX = 0.0;
    if (entering && signedSpeed < maxSpeed) {
      deltaX += math.min(maxSpeed - signedSpeed, entryImpulse);
    }
    final remainingHeadroom = maxSpeed - (signedSpeed + deltaX);
    if (remainingHeadroom > 0) {
      deltaX += math.min(remainingHeadroom, accel * dt);
    }

    // Cushion only high-speed downward plunges so descending balls visibly
    // catch the current, while keeping slow drops and upward shots untouched.
    var nextVy = velocity.y;
    if (nextVy > plungeDragThreshold) {
      var excess = nextVy - plungeDragThreshold;
      if (entering) {
        excess *= 1 - entryPlungeDamping;
      }
      excess *= math.exp(-plungeDragRate * dt);
      nextVy = plungeDragThreshold + excess;
    }

    if (deltaX > 0 || nextVy != velocity.y) {
      ball.body.linearVelocity = Vector2(
        velocity.x + _direction * deltaX,
        nextVy,
      );
    }
    _ballInside = hitRegion.contains(
      Offset(ball.position.x, ball.position.y),
    );
    _surge = 1;
    _splashDirection = _direction;
    _splashPos = Offset(
      ball.position.x.clamp(region.left + 0.3, region.right - 0.3),
      ball.position.y.clamp(region.top + 0.3, region.bottom - 0.3),
    );
  }

  @override
  void render(Canvas canvas) {
    if (!isActive) return;
    final cycle = _elapsed % 3;
    final warning = cycle > 2.4;
    final warningBlink = warning
        ? 0.45 + 0.55 * math.sin((cycle - 2.4) * 28).abs()
        : 0.0;
    final frame = RRect.fromRectAndRadius(region, const Radius.circular(0.7));
    canvas.drawRRect(
      frame,
      Paint()
        ..shader = LinearGradient(
          begin: _direction > 0 ? Alignment.centerLeft : Alignment.centerRight,
          end: _direction > 0 ? Alignment.centerRight : Alignment.centerLeft,
          colors: warning
              ? [
                  const Color(
                    0xFFFFD45C,
                  ).withValues(alpha: 0.16 + warningBlink * 0.12),
                  const Color(
                    0xFFFFB833,
                  ).withValues(alpha: 0.24 + warningBlink * 0.26),
                ]
              : [
                  const Color(0x20105C68),
                  Color.lerp(
                    const Color(0x4832D6CA),
                    const Color(0x787CFBF0),
                    _surge,
                  )!,
                ],
        ).createShader(region),
    );
    canvas.drawRRect(
      frame,
      Paint()
        ..color = warning
            ? Color.lerp(
                const Color(0xFFFFCC47),
                Colors.white,
                warningBlink * 0.45,
              )!.withValues(alpha: 0.65 + warningBlink * 0.35)
            : Color.lerp(
                WorldVisualTheme.abyss.accent.withValues(alpha: 0.45),
                Colors.white.withValues(alpha: 0.92),
                _surge * 0.65,
              )!
        ..style = PaintingStyle.stroke
        ..strokeWidth = (warning ? 0.115 : 0.065) + _surge * 0.045,
    );

    final baseCoreColor = warning
        ? Color.lerp(
            const Color(0xFFFFCC47),
            Colors.white,
            warningBlink * 0.55,
          )!
        : const Color(0xFF7BF7EC);
    final ribbonCoreColor = Color.lerp(
      baseCoreColor,
      Colors.white,
      _surge * 0.55,
    )!;
    final ribbonGlowColor = warning
        ? const Color(0xFFFFD859).withValues(alpha: 0.22 + warningBlink * 0.24)
        : const Color(0xFF39D9CC).withValues(alpha: 0.24 + _surge * 0.22);
    final glowStroke = Paint()
      ..color = ribbonGlowColor
      ..strokeWidth = 0.32 + _surge * 0.08
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final coreStroke = Paint()
      ..color = ribbonCoreColor
      ..strokeWidth = (warning ? 0.105 : 0.088) + _surge * 0.025
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final arrowCoreStroke = Paint()
      ..color = ribbonCoreColor
      ..strokeWidth = 0.11 + _surge * 0.03
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    canvas.save();
    canvas.clipRRect(frame.deflate(0.08));
    // Three continuous flowing water ribbons with riding directional arrowheads.
    const leftX = 10.35;
    const rightX = 17.65;
    const segments = 16;
    const stepX = (rightX - leftX) / segments;
    for (var row = 0; row < 3; row++) {
      final baseY = 27.35 + row * 1.48;
      final scroll = _elapsed * _direction * 4.4 + row * 1.5;
      final ribbon = Path();
      for (var s = 0; s <= segments; s++) {
        final x = leftX + s * stepX;
        final y = baseY + math.sin((x - leftX) * 1.2 - scroll) * 0.23;
        if (s == 0) {
          ribbon.moveTo(x, y);
        } else {
          ribbon.lineTo(x, y);
        }
      }
      canvas.drawPath(ribbon, glowStroke);
      canvas.drawPath(ribbon, coreStroke);

      for (var head = 0; head < 2; head++) {
        final x =
            10.8 + ((head * 3.4 + row * 1.15 + _elapsed * _direction * 2.8) % 6.4);
        final y = baseY + math.sin((x - leftX) * 1.2 - scroll) * 0.23;
        final arrow = Path()
          ..moveTo(x - _direction * 0.34, y - 0.26)
          ..lineTo(x + _direction * 0.24, y)
          ..lineTo(x - _direction * 0.34, y + 0.26);
        canvas.drawPath(arrow, glowStroke);
        canvas.drawPath(arrow, arrowCoreStroke);
      }
    }
    if (_surge > 0 && _splashPos != null) {
      _drawCurrentWake(canvas, _splashPos!, _splashDirection, ribbonCoreColor);
    }
    canvas.restore();

    final remaining = 1 - cycle / 3;
    canvas.drawLine(
      const Offset(10.5, 31.12),
      const Offset(17.5, 31.12),
      Paint()
        ..color = const Color(0x8804161D)
        ..strokeWidth = 0.14
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      const Offset(10.5, 31.12),
      Offset(10.5 + 7.0 * remaining, 31.12),
      Paint()
        ..color = ribbonCoreColor
        ..strokeWidth = 0.11
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawCurrentWake(
    Canvas canvas,
    Offset origin,
    double direction,
    Color color,
  ) {
    final spread = 1 - _surge;
    final shimmer = math.sin(_elapsed * 16) * 0.08 * _surge;
    final wakePaint = Paint()
      ..color = Colors.white.withValues(alpha: (_surge * 0.88).clamp(0, 1))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.11
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final haloPaint = Paint()
      ..color = color.withValues(alpha: (_surge * 0.5).clamp(0, 1))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.24
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (var i = 0; i < 2; i++) {
      final reach = 1.15 + i * 0.58 + spread * 1.1 + shimmer;
      final halfSpan = 0.44 + i * 0.15 + spread * 0.24;
      final tipX = origin.dx + direction * reach;
      final chevron = Path()
        ..moveTo(tipX - direction * 0.38, origin.dy - halfSpan)
        ..lineTo(tipX, origin.dy)
        ..lineTo(tipX - direction * 0.38, origin.dy + halfSpan);
      canvas.drawPath(chevron, haloPaint);
      canvas.drawPath(chevron, wakePaint);
    }
    final dropletPaint = Paint()
      ..color = Colors.white.withValues(alpha: (_surge * 0.85).clamp(0, 1));
    for (final offset in const [(1.35, -0.48), (1.85, 0.04), (1.5, 0.5)]) {
      canvas.drawCircle(
        Offset(
          origin.dx + direction * (offset.$1 + spread * 1.25 + shimmer),
          origin.dy + offset.$2 * (1 + spread * 0.6),
        ),
        0.1,
        dropletPaint,
      );
    }
  }
}

bool _crossesRegion(Vector2 from, Vector2 to, Rect region) {
  var low = 0.0;
  var high = 1.0;
  for (final axis in [
    (from.x, to.x - from.x, region.left, region.right),
    (from.y, to.y - from.y, region.top, region.bottom),
  ]) {
    if (axis.$2.abs() < 1e-9) {
      if (axis.$1 < axis.$3 || axis.$1 > axis.$4) return false;
      continue;
    }
    final first = (axis.$3 - axis.$1) / axis.$2;
    final last = (axis.$4 - axis.$1) / axis.$2;
    low = math.max(low, math.min(first, last));
    high = math.min(high, math.max(first, last));
    if (low > high) return false;
  }
  return true;
}
