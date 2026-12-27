import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import 'moonlit_table.dart';
import 'pinball_game.dart';
import 'pinball_progress.dart';
import 'pinball_style.dart';
import 'world_danmaku.dart';

/// Floor-level renderer for expanded Abyssal giant tidal bands (`priority: 2`).
class AbyssTidalOverlay extends Component
    with HasGameReference<MonPinballGame> {
  AbyssTidalOverlay(this.controller) : super(priority: 2);

  final WorldDanmakuController controller;
  final _fillPaint = Paint();
  final _borderPaint = Paint()..style = PaintingStyle.stroke;
  final _glowStroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final _coreStroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final _wakePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.11
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final _barPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  final _wavePath = Path();
  final _arrowPath = Path();
  final _wakePath = Path();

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

    _fillPaint.shader = LinearGradient(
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
    ).createShader(region);
    canvas.drawRRect(frame, _fillPaint);

    _borderPaint
      ..color =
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
              .withValues(alpha: (warning ? 0.72 : 0.42 + surge * 0.35) * alpha)
      ..strokeWidth = (warning ? 0.11 : 0.07) + surge * 0.035;
    canvas.drawRRect(frame, _borderPaint);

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
    _glowStroke
      ..color = (warning ? const Color(0xFFFFD859) : const Color(0xFF39D9CC))
          .withValues(alpha: (0.18 + surge * 0.16) * alpha)
      ..strokeWidth = 0.3 + surge * 0.08;
    _coreStroke
      ..color = coreColor
      ..strokeWidth = 0.085 + surge * 0.025;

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
      _wavePath.reset();
      for (var s = 0; s <= segments; s++) {
        final x = leftX + s * stepX;
        final y = baseY + math.sin((x - leftX) * 0.78 - scroll) * 0.28;
        if (s == 0) {
          _wavePath.moveTo(x, y);
        } else {
          _wavePath.lineTo(x, y);
        }
      }
      canvas.drawPath(_wavePath, _glowStroke);
      canvas.drawPath(_wavePath, _coreStroke);

      for (var head = 0; head < 4; head++) {
        final pos =
            (head * (spanX / 4) + row * 1.3 + elapsed * dir * 4.4) % spanX;
        final x = leftX + (pos < 0 ? pos + spanX : pos);
        final y = baseY + math.sin((x - leftX) * 0.78 - scroll) * 0.28;
        _arrowPath
          ..reset()
          ..moveTo(x - dir * 0.42, y - 0.3)
          ..lineTo(x + dir * 0.28, y)
          ..lineTo(x - dir * 0.42, y + 0.3);
        canvas.drawPath(_arrowPath, _glowStroke);
        canvas.drawPath(_arrowPath, _coreStroke);
      }
    }

    if (surge > 0 && band.splashPosition != null) {
      final origin = band.splashPosition!;
      final sDir = band.splashDirection;
      final spread = 1 - surge;
      _wakePaint.color = const Color(
        0xFFFFFFFF,
      ).withValues(alpha: (surge * 0.85 * alpha).clamp(0, 1));
      for (var i = 0; i < 2; i++) {
        final reach = 1.2 + i * 0.65 + spread * 1.2;
        final halfSpan = 0.48 + i * 0.18 + spread * 0.26;
        final tipX = origin.dx + sDir * reach;
        _wakePath
          ..reset()
          ..moveTo(tipX - sDir * 0.42, origin.dy - halfSpan)
          ..lineTo(tipX, origin.dy)
          ..lineTo(tipX - sDir * 0.42, origin.dy + halfSpan);
        canvas.drawPath(_wakePath, _wakePaint);
      }
    }
    canvas.restore();

    // Bottom timer progress bar showing time until flow reversal.
    final barLeft = region.left + 0.8;
    final barRight = region.right - 0.8;
    final barY = region.bottom - 0.36;
    _barPaint
      ..color = const Color(0x8804161D).withValues(alpha: 0.6 * alpha)
      ..strokeWidth = 0.13;
    canvas.drawLine(Offset(barLeft, barY), Offset(barRight, barY), _barPaint);
    _barPaint
      ..color = coreColor
      ..strokeWidth = 0.1;
    canvas.drawLine(
      Offset(barLeft, barY),
      Offset(barLeft + (barRight - barLeft) * band.cycleRemaining, barY),
      _barPaint,
    );
  }
}

/// Renders sentient Neon Sentinel Drones above obstacles and below the ball.
class NeonDroneLayer extends Component with HasGameReference<MonPinballGame> {
  NeonDroneLayer(this.controller) : super(priority: 12);

  final WorldDanmakuController controller;

  static final Path _droneHexPath = () {
    const r = NeonSentinelDrone.radius;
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
    return hex..close();
  }();

  static final Paint _bodyMetalPaint = WorldVisualTheme.neon.createMetalPaint(
    Rect.fromCircle(center: Offset.zero, radius: NeonSentinelDrone.radius),
  );
  static final List<(RRect, Paint)> _thrusterPods = [
    for (final side in const [-1.0, 1.0])
      () {
        final pod = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(side * 0.96, 0.08),
            width: 0.34,
            height: 0.82,
          ),
          const Radius.circular(0.14),
        );
        return (pod, WorldVisualTheme.neon.createMetalPaint(pod.outerRect));
      }(),
  ];

  final _fillPaint = Paint();
  final _strokePaint = Paint()..style = PaintingStyle.stroke;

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
      _strokePaint
        ..color =
            (drone.state == NeonDroneState.intercept
                    ? PinballStyle.coral
                    : theme.accent)
                .withValues(alpha: 0.58)
        ..strokeWidth = 0.075
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.miter;
      for (var i = 0; i < 4; i++) {
        final start = time * 1.8 + i * math.pi / 2 + 0.28;
        canvas.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: lockRadius),
          start,
          math.pi / 2 - 0.56,
          false,
          _strokePaint,
        );
      }
    }

    // Dark silhouette backing keeps the drone readable over floor circuits.
    canvas.drawCircle(Offset.zero, r + 0.24, PinballStyle.silhouettePaint);
    _fillPaint.color = const Color(0xCC030510);
    canvas.drawCircle(const Offset(0, 0.12), r, _fillPaint);

    // Tilt chassis slightly with horizontal velocity (or spin while stunned).
    final tilt = stunned
        ? time * 9.0 + drone.id
        : (drone.vx * 0.032).clamp(-0.28, 0.28);
    canvas.save();
    canvas.rotate(tilt);

    // Twin side thruster pods.
    for (var i = 0; i < 2; i++) {
      final side = i == 0 ? -1.0 : 1.0;
      final (pod, podPaint) = _thrusterPods[i];
      canvas.drawRRect(pod, podPaint);
      if (!stunned) {
        final jet = 0.24 + 0.1 * math.sin(time * 24 + drone.id + side);
        _strokePaint
          ..color = alert ? theme.highlight : theme.accent
          ..strokeWidth = 0.14
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(
          Offset(side * 0.96, 0.5),
          Offset(side * 0.96, 0.5 + jet),
          _strokePaint,
        );
      }
    }

    // Hexagonal armored cyber body.
    canvas.drawPath(_droneHexPath, _bodyMetalPaint);
    _strokePaint
      ..color = stunned
          ? PinballStyle.muted.withValues(alpha: 0.45)
          : Color.lerp(
              alert ? theme.highlight : theme.accent,
              const Color(0xFFFFFFFF),
              drone.flash,
            )!
      ..strokeWidth = 0.09
      ..strokeCap = StrokeCap.butt
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(_droneHexPath, _strokePaint);
    canvas.restore();

    // Inner visor housing + sentient eye tracking the real pinball.
    _fillPaint.color = const Color(0xFF140826);
    canvas.drawCircle(Offset.zero, r * 0.62, _fillPaint);
    if (stunned) {
      final progress = 1 - (drone.stunRemaining / 1.8).clamp(0.0, 1.0);
      _strokePaint
        ..color = PinballStyle.cyan
        ..strokeWidth = 0.11
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: r * 0.48),
        -math.pi / 2,
        math.pi * 2 * progress,
        false,
        _strokePaint,
      );
    } else {
      final eyeOffset =
          Offset(math.cos(drone.lookAngle), math.sin(drone.lookAngle)) * 0.24;
      final eyeColor = drone.state == NeonDroneState.intercept
          ? PinballStyle.coral
          : drone.state == NeonDroneState.harass
          ? theme.accent
          : PinballStyle.cyan;
      _fillPaint.color = eyeColor.withValues(alpha: 0.35);
      canvas.drawCircle(eyeOffset, 0.34, _fillPaint);
      _fillPaint.color = eyeColor;
      canvas.drawCircle(eyeOffset, 0.22, _fillPaint);
      _fillPaint.color = const Color(0xFFFFFFFF);
      canvas.drawCircle(eyeOffset - const Offset(0.05, 0.05), 0.09, _fillPaint);
    }

    if (drone.flash > 0) {
      _strokePaint
        ..color = const Color(
          0xFFFFFFFF,
        ).withValues(alpha: (drone.flash * 0.85).clamp(0, 1))
        ..strokeWidth = 0.12;
      canvas.drawCircle(Offset.zero, r + 0.14, _strokePaint);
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

  static final _neonLaserPath = Path()
    ..moveTo(0.75, 0)
    ..lineTo(-0.35, -0.24)
    ..lineTo(-0.12, 0)
    ..lineTo(-0.35, 0.24)
    ..close();

  static final _unitHexPath = () {
    final hex = Path();
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3;
      final p = Offset(math.cos(a), math.sin(a));
      if (i == 0) {
        hex.moveTo(p.dx, p.dy);
      } else {
        hex.lineTo(p.dx, p.dy);
      }
    }
    return hex..close();
  }();

  static final _unitStarPath = () {
    final star = Path();
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      final outer = Offset(math.cos(a), math.sin(a));
      final next = a + math.pi / 8;
      final inner = Offset(math.cos(next), math.sin(next)) * 0.72;
      if (i == 0) {
        star.moveTo(outer.dx, outer.dy);
      } else {
        star.lineTo(outer.dx, outer.dy);
      }
      star.lineTo(inner.dx, inner.dy);
    }
    return star..close();
  }();

  final _decoyTailPath = Path();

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
    canvas.scale(r);
    _strokePaint
      ..color = WorldVisualTheme.neon.accent.withValues(alpha: alpha)
      ..strokeWidth = 0.07 / r;
    canvas.drawPath(_unitHexPath, _strokePaint);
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
    canvas.save();
    canvas.scale(radius);
    _strokePaint.strokeWidth = 0.045 / radius;
    canvas.drawPath(_unitStarPath, _strokePaint);
    canvas.restore();
    canvas.restore();
  }

  void _drawGardenPetal(Canvas canvas, DanmakuBullet b) {
    final fadeIn = (b.age / 0.18).clamp(0.0, 1.0);
    final fadeOut = ((b.maxAge - b.age) / 0.7).clamp(0.0, 1.0);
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
    final fadeOut = ((b.maxAge - b.age) / 0.6).clamp(0.0, 1.0);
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
    if (b.grazeFlash > 0) {
      _fillPaint.color = const Color(0xFFFFFFFF).withValues(
        alpha: (b.grazeFlash * 0.85 * opacity).clamp(0, 1),
      );
      canvas.drawCircle(center, b.radius * 1.15, _fillPaint);
    }
  }

  void _drawNeonDecoy(Canvas canvas, DanmakuBullet b) {
    final fadeIn = (b.age / 0.16).clamp(0.0, 1.0);
    final fadeOut = ((b.maxAge - b.age) / 0.55).clamp(0.0, 1.0);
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
      _decoyTailPath
        ..reset()
        ..moveTo(tail.dx, tail.dy)
        ..lineTo(side.dx, side.dy)
        ..lineTo(-side.dx, -side.dy)
        ..close();
      canvas.drawPath(
        _decoyTailPath,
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
    final fadeOut = ((b.maxAge - b.age) / 0.45).clamp(0.0, 1.0);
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

    _fillPaint.color = color.withValues(alpha: opacity * 0.92);
    canvas.drawPath(_neonLaserPath, _fillPaint);
    if (b.grazeFlash > 0) {
      _fillPaint.color = const Color(0xFFFFFFFF).withValues(
        alpha: (b.grazeFlash * 0.85 * opacity).clamp(0, 1),
      );
      canvas.drawPath(_neonLaserPath, _fillPaint);
    }
    _trailPaint
      ..color = const Color(0xFFFFFFFF).withValues(alpha: opacity * 0.95)
      ..strokeWidth = 0.095;
    canvas.drawLine(const Offset(-0.45, 0), const Offset(0.62, 0), _trailPaint);

    canvas.restore();
  }

  void _drawAbyssEgg(Canvas canvas, DanmakuBullet b) {
    final fadeIn = (b.age / 0.18).clamp(0.0, 1.0);
    final fadeOut = ((b.maxAge - b.age) / 0.65).clamp(0.0, 1.0);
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
    canvas.drawCircle(
      yolkOffset - Offset(r * 0.12, r * 0.12),
      r * 0.36,
      _fillPaint,
    );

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
    final fadeOut = ((b.maxAge - b.age) / 0.6).clamp(0.0, 1.0);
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
    if (b.grazeFlash > 0) {
      _fillPaint.color = const Color(0xFFFFFFFF).withValues(
        alpha: (b.grazeFlash * 0.85 * opacity).clamp(0, 1),
      );
      canvas.drawCircle(center, r * 1.15, _fillPaint);
    }
  }
}

/// Renders graze, egg-pop, drone-stun, and Spell Break shockwaves & sparks above the ball.
class DanmakuSparkLayer extends Component
    with HasGameReference<MonPinballGame> {
  DanmakuSparkLayer(this.controller) : super(priority: 85);

  static final Path _starPath = _buildStarPath();

  static Path _buildStarPath() {
    // Crisp 4-point Touhou sparkle centered at (0, 0) with unit outer radius.
    const inner = 0.28;
    return Path()
      ..moveTo(0, -1)
      ..lineTo(inner, -inner)
      ..lineTo(1, 0)
      ..lineTo(inner, inner)
      ..lineTo(0, 1)
      ..lineTo(-inner, inner)
      ..lineTo(-1, 0)
      ..lineTo(-inner, -inner)
      ..close();
  }

  final WorldDanmakuController controller;
  final _fill = Paint();
  final _stroke = Paint()..style = PaintingStyle.stroke;

  @override
  void render(Canvas canvas) {
    final flash = controller.spellBreakFlash;
    if (!controller.isEnabled && controller.sparks.isEmpty && flash <= 0) {
      return;
    }
    canvas.save();
    canvas.clipRRect(MoonlitTable.playfield);

    if (flash > 0.01) {
      _drawSpellBreakWave(canvas, flash);
    }

    for (final s in controller.sparks) {
      final t = (s.age / s.maxAge).clamp(0.0, 1.0);
      final alpha = (1 - t).clamp(0.0, 1.0);
      if (alpha <= 0.01) continue;
      final center = Offset(s.x, s.y);
      if (s.isRing) {
        _stroke
          ..color = s.color.withValues(alpha: alpha * 0.88)
          ..strokeWidth = 0.08 + (1 - t) * 0.11;
        canvas.drawCircle(center, 0.25 + s.radius * t, _stroke);
      } else if (s.isStar) {
        final size = s.radius * (1 - t * 0.38);
        canvas.save();
        canvas.translate(s.x, s.y);
        canvas.rotate(s.age * 4.5 + s.x * 0.5);
        canvas.scale(size);
        _fill.color = s.color.withValues(alpha: alpha * 0.94);
        canvas.drawPath(_starPath, _fill);
        canvas.scale(0.5);
        _fill.color = const Color(0xFFFFFFFF).withValues(alpha: alpha * 0.92);
        canvas.drawPath(_starPath, _fill);
        canvas.restore();
      } else {
        _fill.color = s.color.withValues(alpha: alpha * 0.92);
        canvas.drawCircle(center, s.radius * (1 - t * 0.45), _fill);
        _fill.color = const Color(0xFFFFFFFF).withValues(alpha: alpha * 0.8);
        canvas.drawCircle(center, s.radius * 0.42 * (1 - t * 0.45), _fill);
      }
    }
    canvas.restore();
  }

  void _drawSpellBreakWave(Canvas canvas, double flash) {
    final progress = (1 - flash).clamp(0.0, 1.0);
    final eased = 1 - (1 - progress) * (1 - progress);
    final origin = controller.spellBreakOrigin;
    final accent = controller.spellBreakColor;
    final defeated = controller.spellBreakDefeated;

    // Brief golden-white board wash that ties bullet cancellation to the break.
    final washAlpha = flash * flash * (defeated ? 0.24 : 0.16);
    if (washAlpha > 0.005) {
      _fill.color = PinballStyle.gold.withValues(alpha: washAlpha);
      canvas.drawRect(MoonlitTable.playfield.outerRect, _fill);
    }

    // Twin sweeping shockwave rings radiating across the entire table.
    final outerRadius = 1.4 + eased * (defeated ? 44.0 : 38.0);
    final innerRadius = 0.9 + eased * (defeated ? 32.0 : 26.5);
    _stroke
      ..color = PinballStyle.gold.withValues(alpha: flash * 0.9)
      ..strokeWidth = 0.10 + flash * 0.34;
    canvas.drawCircle(origin, outerRadius, _stroke);
    _stroke
      ..color = const Color(0xFFFFFFFF).withValues(alpha: flash * 0.85)
      ..strokeWidth = 0.05 + flash * 0.12;
    canvas.drawCircle(origin, outerRadius, _stroke);
    _stroke
      ..color = accent.withValues(alpha: flash * 0.82)
      ..strokeWidth = 0.08 + flash * 0.24;
    canvas.drawCircle(origin, innerRadius, _stroke);

    // Crisp 8-point starburst flash at the boss right as the shield shatters.
    final burstAlpha = ((flash - 0.22) / 0.78).clamp(0.0, 1.0);
    if (burstAlpha > 0.01) {
      final burstScale =
          (defeated ? 2.8 : 2.2) + (1 - burstAlpha) * (defeated ? 5.6 : 4.2);
      canvas.save();
      canvas.translate(origin.dx, origin.dy);
      canvas.scale(burstScale);
      _fill.color = accent.withValues(alpha: burstAlpha * 0.65);
      canvas.drawPath(_starPath, _fill);
      canvas.rotate(math.pi / 4);
      canvas.scale(0.76);
      _fill.color = PinballStyle.gold.withValues(alpha: burstAlpha * 0.82);
      canvas.drawPath(_starPath, _fill);
      canvas.scale(0.45);
      _fill.color = const Color(0xFFFFFFFF).withValues(alpha: burstAlpha * 0.95);
      canvas.drawPath(_starPath, _fill);
      canvas.restore();
    }
  }
}
