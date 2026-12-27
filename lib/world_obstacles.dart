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
      ..strokeWidth = 0.08;
    // Draw dark silhouette halos first so both arms cut cleanly across floor art.
    for (var arm = 0; arm < 2; arm++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          bounds.inflate(0.16),
          const Radius.circular(0.18),
        ),
        Paint()..color = PinballStyle.silhouetteHalo,
      );
      canvas.rotate(math.pi / 2);
    }
    for (var arm = 0; arm < 2; arm++) {
      canvas.drawRect(
        bounds.shift(const Offset(0, 0.13)),
        Paint()..color = const Color(0xCC020510),
      );
      canvas.drawRect(
        bounds,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF9E3EC4), Color(0xFF47186B), Color(0xFF7D2DA3)],
          ).createShader(bounds),
      );
      canvas.drawRect(bounds, edge..color = const Color(0xFFFFA3EB));
      // High-luminance hot-pink and white plasma core line along the arm.
      canvas.drawLine(
        const Offset(-halfLength + 0.2, 0),
        const Offset(halfLength - 0.2, 0),
        Paint()
          ..color = const Color(0xFFFF5CD1)
          ..strokeWidth = 0.11
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        const Offset(-halfLength + 0.25, 0),
        const Offset(halfLength - 0.25, 0),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.92)
          ..strokeWidth = 0.048
          ..strokeCap = StrokeCap.round,
      );
      for (final end in [-1.0, 1.0]) {
        final tip = Rect.fromLTRB(
          end > 0 ? 2.55 : -halfLength,
          -halfThickness,
          end > 0 ? halfLength : -2.55,
          halfThickness,
        );
        canvas.drawRect(tip, theme.createMetalPaint(tip));
        canvas.drawLine(
          Offset(end * 2.55, -halfThickness),
          Offset(end * 2.55, halfThickness),
          Paint()
            ..color = const Color(0xFFFFB84D)
            ..strokeWidth = 0.085,
        );
        canvas.drawLine(
          Offset(end * 2.7, 0),
          Offset(end * (halfLength - 0.06), 0),
          Paint()
            ..color = const Color(0xFFFF6EDB)
            ..strokeWidth = 0.14
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawLine(
          Offset(end * 2.75, 0),
          Offset(end * (halfLength - 0.06), 0),
          Paint()
            ..color = Colors.white
            ..strokeWidth = 0.06
            ..strokeCap = StrokeCap.round,
        );
      }
      canvas.rotate(math.pi / 2);
    }
    canvas.drawCircle(
      Offset.zero,
      0.72,
      Paint()..color = PinballStyle.silhouetteHalo,
    );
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
      0.39,
      Paint()..color = const Color(0xFF1C0C2E),
    );
    canvas.drawCircle(
      Offset.zero,
      0.3,
      PinballStyle.createLensPaint(
        Rect.fromCircle(center: Offset.zero, radius: 0.3),
        theme.secondary,
        0.35,
      ),
    );
    canvas.drawCircle(
      Offset.zero,
      0.11,
      Paint()..color = Colors.white.withValues(alpha: 0.9),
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
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        bounds.inflate(0.18),
        const Radius.circular(0.18),
      ),
      Paint()..color = PinballStyle.silhouetteHalo,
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
          colors: [Color(0xFFE0BF7E), Color(0xFF9E7A44), Color(0xFF6E522B)],
        ).createShader(bounds),
    );
    for (final end in [-1.0, 1.0]) {
      final cap = Rect.fromLTRB(
        -halfWidth,
        end < 0 ? -halfHeight : halfHeight - 0.38,
        halfWidth,
        end < 0 ? -halfHeight + 0.38 : halfHeight,
      );
      canvas.drawRect(cap, theme.createMetalPaint(cap));
    }
    // Bright bronze-ivory outer rim elevates the moving sluice off the channel.
    canvas.drawRect(
      bounds,
      Paint()
        ..color = const Color(0xFFFFF2CE)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.088,
    );
    // Luminous coral glow + ivory-gold rune spine down the center.
    canvas.drawLine(
      const Offset(0, -1.9),
      const Offset(0, 1.9),
      Paint()
        ..color = const Color(0xFFFF7A66).withValues(alpha: 0.72)
        ..strokeWidth = 0.17
        ..strokeCap = StrokeCap.round,
    );
    final rune = Paint()
      ..color = const Color(0xFFFFF6D6)
      ..strokeWidth = 0.072
      ..strokeCap = StrokeCap.round;
    for (var y = -1.6; y <= 1.61; y += 0.8) {
      canvas.drawLine(Offset(-0.14, y), Offset(0.14, y + 0.16), rune);
      canvas.drawLine(Offset(0, y - 0.16), Offset(0, y + 0.32), rune);
    }
  }
}

(Color, Color, Color) _selectWorldBumperPalette(
  PinballWorld world,
  BumperStyle style,
  Color? roleColor,
) => world == PinballWorld.neon
    ? switch (style) {
        BumperStyle.post => (
          const Color(0xFFFFB84D),
          const Color(0xFFC4641C),
          const Color(0xFFFFE59A),
        ),
        BumperStyle.moon => (
          const Color(0xFFFF68CE),
          const Color(0xFF9E2578),
          const Color(0xFFFFD88A),
        ),
        BumperStyle.jewel =>
          roleColor == PinballStyle.yellow
              ? (
                  const Color(0xFFFFB84D),
                  const Color(0xFFC4641C),
                  const Color(0xFFFFE59A),
                )
              : roleColor == PinballStyle.red
              ? (
                  const Color(0xFFFF5AC8),
                  const Color(0xFFA8237D),
                  const Color(0xFFFFC4EE),
                )
              : (
                  const Color(0xFFE978FF),
                  const Color(0xFF832BA8),
                  const Color(0xFFF4D0FF),
                ),
      }
    : switch (style) {
        BumperStyle.moon => (
          const Color(0xFFFFD46B),
          const Color(0xFFA36E24),
          const Color(0xFFFFF0C2),
        ),
        BumperStyle.post => (
          const Color(0xFFFFD46B),
          const Color(0xFFA36E24),
          const Color(0xFFFFF0C2),
        ),
        BumperStyle.jewel =>
          roleColor == PinballStyle.yellow
              ? (
                  const Color(0xFFFFD46B),
                  const Color(0xFFA36E24),
                  const Color(0xFFFFF0C2),
                )
              : roleColor == PinballStyle.red
              ? (
                  const Color(0xFFFF7664),
                  const Color(0xFFA83E35),
                  const Color(0xFFFFC9BE),
                )
              : (
                  const Color(0xFFFFA55E),
                  const Color(0xFF9C5129),
                  const Color(0xFFFFDFB8),
                ),
      };

(Color, Color, Color) _selectWorldSlingshotPalette(
  PinballWorld world,
  Color? roleColor,
) => world == PinballWorld.neon
    ? (roleColor == PinballStyle.yellow
          ? (
              const Color(0xFFDE7F26),
              const Color(0xFFFFDA7A),
              const Color(0xFFFF63CB),
            )
          : roleColor == PinballStyle.red
          ? (
              const Color(0xFFDB3D98),
              const Color(0xFFFFA3E4),
              const Color(0xFFFFC059),
            )
          : (
              const Color(0xFFB83CC8),
              const Color(0xFFF6A3FF),
              const Color(0xFFFFB84D),
            ))
    : (roleColor == PinballStyle.yellow
          ? (
              const Color(0xFFC98A2E),
              const Color(0xFFFFE699),
              const Color(0xFFFF7B68),
            )
          : roleColor == PinballStyle.red
          ? (
              const Color(0xFFCF4F43),
              const Color(0xFFFFBEB3),
              const Color(0xFFFFE08A),
            )
          : (
              const Color(0xFFC86C42),
              const Color(0xFFFFD59E),
              const Color(0xFF5CF2E0),
            ));

/// Returns the impact pulse color matching the bumper's rendered world palette.
Color selectBumperHitColor(
  PinballWorld world,
  BumperStyle style,
  Color roleColor,
) => world == PinballWorld.garden
    ? roleColor
    : _selectWorldBumperPalette(world, style, roleColor).$1;

/// Returns the impact pulse color matching the slingshot's rendered palette.
Color selectSlingshotHitColor(PinballWorld world, Color roleColor) =>
    world == PinballWorld.garden
    ? roleColor
    : _selectWorldSlingshotPalette(world, roleColor).$2;

/// Returns the impact pulse color matching the drop target's rendered palette.
Color selectTargetHitColor(PinballWorld world) => switch (world) {
  PinballWorld.garden => PinballStyle.red,
  PinballWorld.neon => const Color(0xFFFFB84D),
  PinballWorld.abyss => const Color(0xFFFF8875),
};

/// Circular trim follows the same silhouette as the existing circle fixture.
void drawWorldBumper(
  Canvas canvas,
  PinballWorld world,
  BumperStyle style,
  double radius,
  double flash, {
  Color? roleColor,
}) {
  final neon = world == PinballWorld.neon;
  final theme = WorldVisualTheme.of(world);
  final bounds = Rect.fromCircle(center: Offset.zero, radius: radius);

  // Warm high-saturation obstacle accents separated from cool dark floor art.
  final (accent, innerColor, coreRim) = _selectWorldBumperPalette(
    world,
    style,
    roleColor,
  );

  // Dark silhouette halo separates the bumper from background geometric lines.
  canvas.drawCircle(
    Offset.zero,
    radius + 0.24,
    Paint()..color = PinballStyle.silhouetteHalo,
  );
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
    Paint()..color = neon ? const Color(0xFF150A24) : const Color(0xFF0A1D22),
  );

  // Faceted inner ring for material depth matching Moonlit's jewel richness.
  final facetCount = neon ? 6 : 8;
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
          0.2,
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
    ..strokeWidth = 0.095;
  canvas.drawCircle(Offset.zero, radius * 0.84, edge);

  // Luminous glass lens core.
  final coreR = radius * 0.49;
  canvas.drawCircle(
    Offset.zero,
    coreR + 0.06,
    Paint()..color = coreRim,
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
          ..color = Colors.white.withValues(alpha: 0.85)
          ..strokeWidth = style == BumperStyle.post ? 0.075 : 0.115,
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
        ..color = Colors.white.withValues(alpha: 0.88)
        ..strokeWidth = 0.09,
    );
  }

  if (flash > 0) {
    canvas.drawCircle(
      Offset.zero,
      coreR + 0.04,
      Paint()..color = Colors.white.withValues(alpha: (flash * 0.92).clamp(0, 1)),
    );
    canvas.drawCircle(
      Offset.zero,
      radius + 0.28,
      Paint()
        ..color = Color.lerp(accent, Colors.white, 0.5)!
            .withValues(alpha: flash * 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.115,
    );
  }
}

void drawWorldSlingshot(
  Canvas canvas,
  PinballWorld world,
  List<Vector2> vertices,
  double flash, {
  Color? roleColor,
}) {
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

  final (faceColor, accent, nodeColor) = _selectWorldSlingshotPalette(
    world,
    roleColor,
  );

  // Dark silhouette halo separates the slingshot cleanly from floor rails.
  canvas.drawPath(
    outline,
    Paint()
      ..color = PinballStyle.silhouetteHalo
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.44
      ..strokeJoin = StrokeJoin.round,
  );
  canvas.drawPath(
    outline.shift(const Offset(0, 0.14)),
    Paint()..color = const Color(0xDD020612),
  );
  canvas.drawPath(outline, theme.createMetalPaint(bounds));
  canvas.drawPath(
    innerFace,
    PinballStyle.createLensPaint(bounds, faceColor, flash),
  );

  final line = Paint()
    ..color = Color.lerp(accent, Colors.white, flash)!
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.08
    ..strokeJoin = StrokeJoin.round;
  canvas.drawPath(innerFace, line);

  if (neon) {
    canvas.save();
    canvas.clipPath(innerFace);
    for (var i = 0; i < inset.length; i++) {
      final from = inset[i];
      final end = center + (inset[(i + 1) % inset.length] - center) * 0.45;
      canvas.drawPath(
        Path()
          ..moveTo(from.dx, from.dy)
          ..lineTo(center.dx, from.dy)
          ..lineTo(center.dx, end.dy),
        line..strokeWidth = 0.055,
      );
    }
    canvas.restore();
    canvas.drawCircle(center, 0.25, Paint()..color = nodeColor);
    canvas.drawCircle(
      center,
      0.1,
      Paint()..color = Colors.white.withValues(alpha: 0.85),
    );
  } else {
    final rune = Path()
      ..moveTo(center.dx, center.dy - 0.58)
      ..lineTo(center.dx + 0.36, center.dy)
      ..lineTo(center.dx, center.dy + 0.58)
      ..lineTo(center.dx - 0.36, center.dy)
      ..close();
    canvas.drawPath(rune, line..strokeWidth = 0.09);
    for (final point in inset) {
      canvas.drawLine(
        point,
        center + (point - center) * 0.58,
        line..strokeWidth = 0.055,
      );
    }
  }

  if (flash > 0) {
    canvas.drawPath(
      innerFace,
      Paint()..color = Colors.white.withValues(alpha: (flash * 0.72).clamp(0, 1)),
    );
    canvas.drawPath(
      outline,
      Paint()
        ..color = Colors.white.withValues(alpha: flash * 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.14
        ..strokeJoin = StrokeJoin.round,
    );
  }

  for (final point in points) {
    canvas.drawCircle(
      point,
      0.22,
      theme.createMetalPaint(Rect.fromCircle(center: point, radius: 0.22)),
    );
    canvas.drawCircle(point, 0.09, Paint()..color = nodeColor);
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
  final accent = neon ? const Color(0xFFFFE38A) : const Color(0xFFFFE999);
  final rim = neon ? const Color(0xFFFFD875) : const Color(0xFFFFC2B3);

  canvas.drawRRect(
    RRect.fromRectAndRadius(
      bounds.inflate(0.18),
      const Radius.circular(0.22),
    ),
    Paint()..color = PinballStyle.silhouetteHalo,
  );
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
                Color.lerp(const Color(0xFFFFA338), Colors.white, flash * 0.75)!,
                Color.lerp(const Color(0xFFBF4414), Colors.white, flash * 0.5)!,
              ]
            : [
                Color.lerp(const Color(0xFFEB6B59), Colors.white, flash * 0.75)!,
                Color.lerp(const Color(0xFF942F2B), Colors.white, flash * 0.5)!,
              ],
      ).createShader(body),
  );
  final line = Paint()
    ..color = Color.lerp(rim, Colors.white, flash)!
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.08;
  canvas.drawRRect(
    RRect.fromRectAndRadius(body, const Radius.circular(0.1)),
    line,
  );

  if (neon) {
    canvas.drawRect(
      const Rect.fromLTWH(-0.66, -0.24, 1.32, 0.48),
      line..color = Color.lerp(accent, Colors.white, flash)!,
    );
    canvas.drawLine(
      const Offset(-0.5, 0.13),
      const Offset(0.5, -0.13),
      Paint()
        ..color = Color.lerp(const Color(0xFFFF7CE0), Colors.white, flash)!
        ..strokeWidth = 0.095
        ..strokeCap = StrokeCap.round,
    );
  } else {
    final rune = Paint()
      ..color = Color.lerp(accent, Colors.white, flash)!
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.085
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final x in [-0.65, 0.0, 0.65]) {
      canvas.drawPath(
        Path()
          ..moveTo(x - 0.18, -0.22)
          ..lineTo(x, 0)
          ..lineTo(x + 0.18, -0.22)
          ..moveTo(x, 0)
          ..lineTo(x, 0.26),
        rune,
      );
    }
  }

  if (flash > 0) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(body.deflate(0.14), const Radius.circular(0.08)),
      Paint()..color = Colors.white.withValues(alpha: (flash * 0.85).clamp(0, 1)),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        bounds.inflate(0.14),
        const Radius.circular(0.2),
      ),
      Paint()
        ..color = Colors.white.withValues(alpha: flash * 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.1,
    );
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
