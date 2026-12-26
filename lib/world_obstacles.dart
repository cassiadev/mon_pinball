import 'dart:math' as math;

import 'package:flame_forge2d/flame_forge2d.dart';
import 'package:flutter/material.dart';

import 'pinball_game.dart';
import 'pinball_progress.dart';
import 'pinball_style.dart';

/// A motor-driven electrode. Its painted arms are its two physical rectangles.
class NeonElectrode extends BodyComponent<MonPinballGame> {
  NeonElectrode() : super(priority: 5, renderBody: false);

  static const halfLength = 3.5;
  static const halfThickness = 0.18;
  static final electrodeCenter = Vector2(14, 28.8);

  @override
  Body createBody() {
    final body = world.createBody(
      BodyDef(
        type: BodyType.kinematic,
        position: electrodeCenter,
        active: game.currentWorld == PinballWorld.neon,
        allowSleep: false,
      ),
    );
    for (final angle in [0.0, math.pi / 2]) {
      body.createFixture(
        FixtureDef(
          PolygonShape()
            ..setAsBox(halfLength, halfThickness, Vector2.zero(), angle),
          friction: 0.05,
          restitution: 0.9,
        ),
      );
    }
    return body;
  }

  void selectWorld() {
    body.setActive(game.currentWorld == PinballWorld.neon);
    body.setTransform(electrodeCenter, 0);
    body.angularVelocity = 0;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (!body.isActive) return;
    body.angularVelocity = switch (game.configuration!.difficulty) {
      PinballDifficulty.easy => 0.8,
      PinballDifficulty.normal => 0.95,
      PinballDifficulty.hard => 1.1,
    };
  }

  @override
  void render(Canvas canvas) {
    if (!body.isActive) return;
    const theme = WorldVisualTheme.neon;
    const bounds = Rect.fromLTRB(
      -halfLength,
      -halfThickness,
      halfLength,
      halfThickness,
    );
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.055;
    for (var arm = 0; arm < 2; arm++) {
      canvas.drawRect(
        bounds.shift(const Offset(0, 0.13)),
        Paint()..color = const Color(0xBB020714),
      );
      canvas.drawRect(
        bounds,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF286985), Color(0xFF0E2B42), Color(0xFF1F4B66)],
          ).createShader(bounds),
      );
      canvas.drawLine(
        const Offset(-halfLength + 0.35, 0),
        const Offset(halfLength - 0.35, 0),
        Paint()
          ..color = const Color(0xFF83FBF2).withValues(alpha: 0.5)
          ..strokeWidth = 0.05,
      );
      canvas.drawRect(bounds, edge..color = const Color(0xFF8EFDF8));
      for (final end in [-1.0, 1.0]) {
        final tip = Rect.fromLTRB(
          end > 0 ? 2.65 : -halfLength,
          -halfThickness,
          end > 0 ? halfLength : -2.65,
          halfThickness,
        );
        canvas.drawRect(tip, theme.createMetalPaint(tip));
        canvas.drawLine(
          Offset(end * 2.65, -halfThickness),
          Offset(end * 2.65, halfThickness),
          edge..color = const Color(0xFFFF8CE3),
        );
      }
      canvas.rotate(math.pi / 2);
    }
    canvas.drawCircle(
      const Offset(0, 0.12),
      0.56,
      Paint()..color = const Color(0xCC020612),
    );
    canvas.drawCircle(
      Offset.zero,
      0.54,
      theme.createMetalPaint(Rect.fromCircle(center: Offset.zero, radius: 0.54)),
    );
    canvas.drawCircle(
      Offset.zero,
      0.38,
      Paint()..color = const Color(0xFF0A1F33),
    );
    canvas.drawCircle(
      Offset.zero,
      0.28,
      PinballStyle.createLensPaint(
        Rect.fromCircle(center: Offset.zero, radius: 0.28),
        theme.accent,
        0.25,
      ),
    );
  }
}

/// Slow side-to-side stone gates leave both the center and wall lanes open.
class AbyssSluice extends BodyComponent<MonPinballGame> {
  AbyssSluice({required this.right}) : super(priority: 5, renderBody: false);

  static const halfWidth = 0.28;
  static const halfHeight = 2.4;
  static const travel = 0.8;
  static const period = 5.0;
  final bool right;
  double _elapsed = 0;

  Vector2 get _center => Vector2(right ? 21 : 6.5, 29);
  double get _direction => right ? -1 : 1;

  @override
  Body createBody() {
    final body = world.createBody(
      BodyDef(
        type: BodyType.kinematic,
        position: _center,
        linearVelocity: Vector2(_direction * travel * math.pi * 2 / period, 0),
        active: game.currentWorld == PinballWorld.abyss,
        allowSleep: false,
      ),
    );
    body.createFixture(
      FixtureDef(
        PolygonShape()..setAsBoxXY(halfWidth, halfHeight),
        friction: 0.08,
        restitution: 0.85,
      ),
    );
    return body;
  }

  void selectWorld() {
    _elapsed = 0;
    body.setActive(game.currentWorld == PinballWorld.abyss);
    body.setTransform(_center, 0);
    body.linearVelocity = Vector2(
      body.isActive ? _direction * travel * math.pi * 2 / period : 0,
      0,
    );
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (!body.isActive || dt <= 0) return;
    _elapsed += dt;
    final nextX =
        _center.x +
        _direction * travel * math.sin((_elapsed + dt) * math.pi * 2 / period);
    body.linearVelocity = Vector2((nextX - position.x) / dt, 0);
  }

  @override
  void render(Canvas canvas) {
    if (!body.isActive) return;
    const theme = WorldVisualTheme.abyss;
    const bounds = Rect.fromLTRB(
      -halfWidth,
      -halfHeight,
      halfWidth,
      halfHeight,
    );
    canvas.drawRect(
      bounds.shift(const Offset(0, 0.14)),
      Paint()..color = const Color(0xCC020912),
    );
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0xFF4F7278), Color(0xFF28454F), Color(0xFF1A313B)],
        ).createShader(bounds),
    );
    for (final end in [-1.0, 1.0]) {
      final cap = Rect.fromLTRB(
        -halfWidth,
        end < 0 ? -halfHeight : halfHeight - 0.36,
        halfWidth,
        end < 0 ? -halfHeight + 0.36 : halfHeight,
      );
      canvas.drawRect(cap, theme.createMetalPaint(cap));
    }
    canvas.drawRect(
      bounds,
      theme.createMetalPaint(bounds)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.065,
    );
    final rune = Paint()
      ..color = const Color(0xFF77EFE6)
      ..strokeWidth = 0.065
      ..strokeCap = StrokeCap.round;
    for (var y = -1.6; y <= 1.61; y += 0.8) {
      canvas.drawLine(Offset(-0.12, y), Offset(0.12, y + 0.16), rune);
      canvas.drawLine(Offset(0, y - 0.15), Offset(0, y + 0.31), rune);
    }
  }
}

/// Circular trim follows the same silhouette as the existing circle fixture.
void drawWorldBumper(
  Canvas canvas,
  PinballWorld world,
  BumperStyle style,
  double radius,
  double flash,
) {
  final neon = world == PinballWorld.neon;
  final theme = WorldVisualTheme.of(world);
  final bounds = Rect.fromCircle(center: Offset.zero, radius: radius);
  final accent = neon
      ? (style == BumperStyle.moon
            ? const Color(0xFFD69BFF)
            : const Color(0xFF72FFF4))
      : (style == BumperStyle.moon
            ? const Color(0xFFFFE5A6)
            : const Color(0xFF79EAE0));

  // Contact shadow and beveled metallic housing inside exact collision radius.
  canvas.drawCircle(
    const Offset(0, 0.14),
    radius,
    Paint()..color = const Color(0xDD020612),
  );
  canvas.drawCircle(Offset.zero, radius, theme.createMetalPaint(bounds));
  canvas.drawCircle(
    Offset.zero,
    radius * 0.87,
    Paint()..color = neon ? const Color(0xFF0A1428) : const Color(0xFF0A202B),
  );

  // Faceted inner ring for material depth matching Moonlit's jewel richness.
  final facetCount = neon ? 6 : 8;
  final innerColor = neon
      ? const Color(0xFF287396)
      : const Color(0xFF39767A);
  for (var i = 0; i < facetCount; i++) {
    final a = -math.pi / 2 + i * math.pi * 2 / facetCount;
    final b = a + math.pi * 2 / facetCount;
    final p1 = Offset(math.cos(a), math.sin(a)) * radius * 0.82;
    final p2 = Offset(math.cos(b), math.sin(b)) * radius * 0.82;
    final facet = Path()
      ..moveTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..lineTo(p2.dx * 0.56, p2.dy * 0.56)
      ..lineTo(p1.dx * 0.56, p1.dy * 0.56)
      ..close();
    canvas.drawPath(
      facet,
      Paint()
        ..color = Color.lerp(
          innerColor,
          i < facetCount ~/ 2 ? Colors.white : Colors.black,
          0.18,
        )!,
    );
    canvas.drawPath(
      facet,
      Paint()
        ..color = theme.surfaceDeep
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.04,
    );
  }

  final edge = Paint()
    ..color = Color.lerp(accent, Colors.white, flash)!
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.075;
  canvas.drawCircle(Offset.zero, radius * 0.84, edge);

  // Luminous glass lens core.
  final coreR = radius * 0.48;
  canvas.drawCircle(
    Offset.zero,
    coreR + 0.05,
    Paint()..color = theme.trimColor,
  );
  canvas.drawCircle(
    Offset.zero,
    coreR,
    PinballStyle.createLensPaint(
      Rect.fromCircle(center: Offset.zero, radius: coreR),
      accent,
      flash,
    ),
  );

  if (neon) {
    final inset = radius * 0.28;
    for (final side in [-1.0, 1.0]) {
      canvas.drawLine(
        Offset(side * inset, -radius * 0.25),
        Offset(side * inset, radius * 0.25),
        edge
          ..color = Colors.white.withValues(alpha: 0.78)
          ..strokeWidth = style == BumperStyle.post ? 0.07 : 0.11,
      );
    }
    canvas.drawLine(Offset(-inset, 0), Offset(inset, 0), edge);
  } else {
    final rune = Path()
      ..moveTo(0, -radius * 0.34)
      ..lineTo(radius * 0.22, 0)
      ..lineTo(0, radius * 0.34)
      ..lineTo(-radius * 0.22, 0)
      ..close();
    canvas.drawPath(
      rune,
      edge
        ..color = Colors.white.withValues(alpha: 0.82)
        ..strokeWidth = 0.085,
    );
  }

  if (flash > 0) {
    canvas.drawCircle(
      Offset.zero,
      radius + 0.24,
      Paint()
        ..color = accent.withValues(alpha: flash * 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.095,
    );
  }
}

void drawWorldSlingshot(
  Canvas canvas,
  PinballWorld world,
  List<Vector2> vertices,
  double flash,
) {
  final neon = world == PinballWorld.neon;
  final theme = WorldVisualTheme.of(world);
  final points = vertices.map((vertex) => Offset(vertex.x, vertex.y)).toList();
  final center = points.reduce((a, b) => a + b) / points.length.toDouble();
  final outline = Path()..addPolygon(points, true);
  final bounds = outline.getBounds();
  final inset = points
      .map((point) => center + (point - center) * 0.78)
      .toList();
  final innerFace = Path()..addPolygon(inset, true);

  canvas.drawPath(
    outline.shift(const Offset(0, 0.14)),
    Paint()..color = const Color(0xDD020612),
  );
  canvas.drawPath(outline, theme.createMetalPaint(bounds));
  canvas.drawPath(
    innerFace,
    PinballStyle.createLensPaint(
      bounds,
      neon ? const Color(0xFF287D9C) : const Color(0xFF2E6B6D),
      flash,
    ),
  );

  final accent = neon ? const Color(0xFF7CF8EE) : const Color(0xFF9DECE0);
  final line = Paint()
    ..color = Color.lerp(accent, Colors.white, flash)!
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.065
    ..strokeJoin = StrokeJoin.round;
  canvas.drawPath(innerFace, line);

  if (neon) {
    for (var i = 0; i < inset.length; i++) {
      final from = inset[i];
      final end = center + (inset[(i + 1) % inset.length] - center) * 0.45;
      canvas.drawPath(
        Path()
          ..moveTo(from.dx, from.dy)
          ..lineTo(center.dx, from.dy)
          ..lineTo(center.dx, end.dy),
        line..strokeWidth = 0.045,
      );
    }
    canvas.drawCircle(
      center,
      0.22,
      Paint()..color = const Color(0xFFFF96E5),
    );
  } else {
    final rune = Path()
      ..moveTo(center.dx, center.dy - 0.58)
      ..lineTo(center.dx + 0.36, center.dy)
      ..lineTo(center.dx, center.dy + 0.58)
      ..lineTo(center.dx - 0.36, center.dy)
      ..close();
    canvas.drawPath(rune, line..strokeWidth = 0.085);
    for (final point in inset) {
      canvas.drawLine(
        point,
        center + (point - center) * 0.58,
        line..strokeWidth = 0.05,
      );
    }
  }

  for (final point in points) {
    canvas.drawCircle(
      point,
      0.21,
      theme.createMetalPaint(Rect.fromCircle(center: point, radius: 0.21)),
    );
    canvas.drawCircle(
      point,
      0.08,
      Paint()..color = neon ? const Color(0xFFFF8DDD) : theme.accent,
    );
  }
}

void drawWorldTarget(
  Canvas canvas,
  PinballWorld world,
  Rect bounds,
  double flash,
) {
  final neon = world == PinballWorld.neon;
  final theme = WorldVisualTheme.of(world);
  final accent = neon ? const Color(0xFF83FFF4) : const Color(0xFF8CEAD8);

  canvas.drawRRect(
    RRect.fromRectAndRadius(
      bounds.shift(const Offset(0, 0.14)),
      const Radius.circular(0.14),
    ),
    Paint()..color = const Color(0xDD020612),
  );
  final body = bounds.deflate(0.05);
  canvas.drawRRect(
    RRect.fromRectAndRadius(body, const Radius.circular(0.1)),
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: neon
            ? [
                Color.lerp(const Color(0xFF2E7C9C), Colors.white, flash * 0.6)!,
                Color.lerp(const Color(0xFF132D47), Colors.white, flash * 0.4)!,
              ]
            : [
                Color.lerp(const Color(0xFF3F7E7A), Colors.white, flash * 0.6)!,
                Color.lerp(const Color(0xFF1A3D43), Colors.white, flash * 0.4)!,
              ],
      ).createShader(body),
  );
  final line = Paint()
    ..color = Color.lerp(accent, Colors.white, flash)!
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.065;
  canvas.drawRRect(
    RRect.fromRectAndRadius(body, const Radius.circular(0.1)),
    line,
  );

  if (neon) {
    canvas.drawRect(const Rect.fromLTWH(-0.62, -0.22, 1.24, 0.44), line);
    canvas.drawLine(
      const Offset(-0.46, 0.12),
      const Offset(0.46, -0.12),
      line..color = const Color(0xFFFF9BE6),
    );
  } else {
    for (final x in [-0.65, 0.0, 0.65]) {
      canvas.drawPath(
        Path()
          ..moveTo(x - 0.18, -0.22)
          ..lineTo(x, 0)
          ..lineTo(x + 0.18, -0.22)
          ..moveTo(x, 0)
          ..lineTo(x, 0.26),
        line,
      );
    }
  }

  for (final end in [-1.0, 1.0]) {
    final cap = Rect.fromCenter(
      center: Offset(end * (bounds.width / 2 - 0.2), 0),
      width: 0.42,
      height: bounds.height + 0.05,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(cap, const Radius.circular(0.12)),
      theme.createMetalPaint(cap),
    );
  }
}
