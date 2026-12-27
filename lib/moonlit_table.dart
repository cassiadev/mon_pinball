import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import 'pinball_game.dart';
import 'pinball_progress.dart';
import 'pinball_style.dart';

/// Static garden art contains no collision objects: physics stays independent.
class MoonlitTable extends Component {
  MoonlitTable(
    this.garden, {
    this.shouldRender,
    this.enhancedVignette = false,
  }) : super(priority: -100);

  static const double centerX = 14;
  static const moonCenter = Offset(centerX, 36.8);
  static const board = Rect.fromLTWH(0, 0, 28, 56);

  /// The inside of the gold frame; the boss is clipped to it.
  static final playfield = RRect.fromRectAndRadius(
    board.deflate(0.16),
    const Radius.circular(3),
  );

  final ui.Image garden;
  final bool Function()? shouldRender;
  final bool enhancedVignette;

  /// The static art, pre-rendered at screen resolution. Redrawing the garden
  /// plate, shading, guides and frame from scratch every frame cost several
  /// milliseconds of GPU time per frame on a 120 Hz phone.
  ui.Image? _baked;
  double _bakedScale = 0;
  static final _bakedBounds = board.inflate(0.3);

  /// The pre-rendered static art, so tests can guard that it is reused.
  @visibleForTesting
  ui.Image? get bakedArt => _baked;
  final _blit = Paint()..filterQuality = FilterQuality.low;

  @override
  void render(Canvas canvas) {
    if (shouldRender != null && !shouldRender!()) return;
    final view = WidgetsBinding.instance.platformDispatcher.implicitView;
    // Device pixels per board unit at the current camera zoom.
    final scale = canvas.getTransform()[0] * (view?.devicePixelRatio ?? 1);
    if (_baked == null || (scale - _bakedScale).abs() > 0.5) {
      _baked?.dispose();
      _baked = _bake(scale);
      _bakedScale = scale;
    }
    final image = _baked!;
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      _bakedBounds,
      _blit,
    );
  }

  @override
  void onRemove() {
    _baked?.dispose();
    _baked = null;
    super.onRemove();
  }

  ui.Image _bake(double scale) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(scale)
      ..translate(-_bakedBounds.left, -_bakedBounds.top);
    _paintStatic(canvas);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(
      (_bakedBounds.width * scale).ceil(),
      (_bakedBounds.height * scale).ceil(),
    );
    picture.dispose();
    return image;
  }

  void _paintStatic(Canvas canvas) {
    canvas.save();
    canvas.clipRRect(playfield);
    // Cover the portrait board, keeping the garden's centre line on x = 14.
    final sourceWidth = garden.height * board.width / board.height;
    canvas.drawImageRect(
      garden,
      Rect.fromLTWH(
        (garden.width - sourceWidth) / 2,
        0,
        sourceWidth,
        garden.height.toDouble(),
      ),
      board,
      Paint()..filterQuality = FilterQuality.medium,
    );
    // Quiet the middle so balls and jewels read; foliage stays at the rim.
    canvas.drawRect(
      board,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.15),
          radius: 0.95,
          colors: enhancedVignette
              ? const [
                  Color(0xC805091E),
                  Color(0x8805091E),
                  Color(0x1A05091E),
                ]
              : const [
                  Color(0xA6070D26),
                  Color(0x70070D26),
                  Color(0x18070D26),
                ],
          stops: enhancedVignette ? const [0, 0.58, 1] : const [0, 0.62, 1],
        ).createShader(board),
    );
    _drawGuides(canvas);
    canvas.restore();

    canvas.drawRRect(
      playfield,
      Paint()
        ..color = const Color(0xFF030614)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.5,
    );
    canvas.drawRRect(
      playfield,
      PinballStyle.createMetalPaint(board)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.32,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(board.deflate(0.42), const Radius.circular(2.8)),
      Paint()
        ..color = PinballStyle.gold.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.05,
    );
  }

  void _drawGuides(Canvas canvas) {
    final faint = Paint()
      ..color = PinballStyle.cyan.withValues(alpha: 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.04;
    for (final radius in [3.4, 4.4, 6.2]) {
      canvas.drawCircle(moonCenter, radius, faint);
    }
    canvas.drawLine(
      const Offset(centerX, 20.4),
      const Offset(centerX, 52),
      Paint()
        ..color = PinballStyle.gold.withValues(alpha: 0.28)
        ..strokeWidth = 0.035,
    );
    _drawDiamond(canvas, const Offset(centerX, 22.6), 0.32, PinballStyle.gold);
    _drawDiamond(canvas, const Offset(centerX, 24.7), 0.24, PinballStyle.red);
    _drawDiamond(canvas, const Offset(centerX, 44.2), 0.18, PinballStyle.gold);
    // Hanging lamps above the two spinners.
    for (final lamp in const [(5.75, 24.6, 28.6), (20.7, 22.4, 28.6)]) {
      canvas.drawLine(
        Offset(lamp.$1, lamp.$2),
        Offset(lamp.$1, lamp.$3),
        Paint()
          ..color = PinballStyle.gold.withValues(alpha: 0.45)
          ..strokeWidth = 0.03,
      );
      _drawDiamond(canvas, Offset(lamp.$1, lamp.$2), 0.34, PinballStyle.text);
    }
    for (final flower in const [
      Offset(4.6, 26.6),
      Offset(9.8, 33.4),
      Offset(18.2, 33.4),
      Offset(9.4, 36.8),
      Offset(18.6, 36.8),
    ]) {
      _drawSakura(canvas, flower, 0.42);
    }
  }
}

/// World-themed trim above the walls: crest arch, rail rivets, and lane cap.
class TableTrim extends Component with HasGameReference<MonPinballGame> {
  TableTrim() : super(priority: -8);

  static const _rivets = [
    Offset(1.1, 17.5),
    Offset(1.1, 24.7),
    Offset(1.1, 28.2),
    Offset(1.1, 40.6),
    Offset(26.9, 17.5),
    Offset(26.9, 24.7),
    Offset(26.9, 35.3),
    Offset(2.2, 2.4),
    Offset(25.8, 2.4),
    Offset(7.2, 0.6),
    Offset(20.8, 0.6),
  ];

  @override
  void render(Canvas canvas) {
    final world = game.currentWorld;
    if (world == PinballWorld.garden) {
      _renderGardenTrim(canvas);
      return;
    }
    _renderWorldTrim(canvas, world);
  }

  void _renderGardenTrim(Canvas canvas) {
    final arch = Path()
      ..moveTo(9.4, 0.2)
      ..cubicTo(10.4, -0.85, 17.6, -0.85, 18.6, 0.2);
    for (final (width, color) in [
      (0.5, const Color(0xFF030614)),
      (0.24, PinballStyle.gold),
    ]) {
      canvas.drawPath(
        arch,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(10.2, 0.35)
        ..cubicTo(11.2, -0.4, 16.8, -0.4, 17.8, 0.35),
      Paint()
        ..color = PinballStyle.gold.withValues(alpha: 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.06,
    );
    _drawStud(canvas, const Offset(centerX, -0.55), 0.3);

    for (final rivet in _rivets) {
      canvas.drawCircle(rivet, 0.36, Paint()..color = const Color(0xFF0A0E22));
      canvas.drawCircle(
        rivet,
        0.32,
        Paint()
          ..color = PinballStyle.gold
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.09,
      );
    }
    // The lane's inner wall ends in a gold cap where the orbit drops back in.
    canvas.drawLine(
      const Offset(24.4, 21.05),
      const Offset(24.4, 24.4),
      Paint()
        ..color = PinballStyle.gold
        ..strokeWidth = 0.16
        ..strokeCap = StrokeCap.round,
    );
    _drawStud(canvas, const Offset(24.4, 21), 0.24);
  }

  void _renderWorldTrim(Canvas canvas, PinballWorld world) {
    final theme = WorldVisualTheme.of(world);
    final neon = world == PinballWorld.neon;
    final crest = neon
        ? (Path()
            ..moveTo(9.2, 0.22)
            ..lineTo(10.6, -0.68)
            ..lineTo(17.4, -0.68)
            ..lineTo(18.8, 0.22))
        : (Path()
            ..moveTo(9.4, 0.2)
            ..cubicTo(10.4, -0.88, 17.6, -0.88, 18.6, 0.2));
    canvas.drawPath(
      crest,
      Paint()
        ..color = const Color(0xFF030812)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.52
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      crest,
      theme.createMetalPaint(const Rect.fromLTRB(9, -1, 19, 0.5))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.26
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      neon
          ? (Path()
              ..moveTo(10.8, -0.45)
              ..lineTo(17.2, -0.45))
          : (Path()
              ..moveTo(10.2, 0.35)
              ..cubicTo(11.2, -0.42, 16.8, -0.42, 17.8, 0.35)),
      Paint()
        ..color = theme.accent.withValues(alpha: 0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.065
        ..strokeCap = StrokeCap.round,
    );
    _drawThemedStud(canvas, const Offset(centerX, -0.62), 0.34, theme);
    canvas.drawCircle(
      const Offset(centerX, -0.62),
      0.16,
      Paint()..color = theme.accent,
    );

    for (final rivet in _rivets) {
      canvas.drawCircle(rivet, 0.36, Paint()..color = theme.surfaceDeep);
      canvas.drawCircle(
        rivet,
        0.32,
        Paint()
          ..color = theme.trimColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.09,
      );
      canvas.drawCircle(
        rivet,
        0.11,
        Paint()..color = theme.accent.withValues(alpha: 0.8),
      );
    }

    canvas.drawLine(
      const Offset(24.4, 21.05),
      const Offset(24.4, 24.4),
      Paint()
        ..color = theme.trimColor
        ..strokeWidth = 0.17
        ..strokeCap = StrokeCap.round,
    );
    _drawThemedStud(canvas, const Offset(24.4, 21), 0.26, theme);
    canvas.drawCircle(
      const Offset(24.4, 21),
      0.11,
      Paint()..color = theme.accent,
    );
  }

  static const double centerX = MoonlitTable.centerX;
}

void _drawStud(Canvas canvas, Offset center, double radius) {
  canvas.drawCircle(
    center,
    radius,
    PinballStyle.createMetalPaint(
      Rect.fromCircle(center: center, radius: radius),
    ),
  );
  canvas.drawCircle(
    center - Offset(radius, radius) * 0.3,
    radius * 0.3,
    Paint()..color = Colors.white.withValues(alpha: 0.55),
  );
}

void _drawThemedStud(
  Canvas canvas,
  Offset center,
  double radius,
  WorldVisualTheme theme,
) {
  canvas.drawCircle(
    center,
    radius,
    theme.createMetalPaint(Rect.fromCircle(center: center, radius: radius)),
  );
  canvas.drawCircle(
    center - Offset(radius, radius) * 0.28,
    radius * 0.26,
    Paint()..color = Colors.white.withValues(alpha: 0.5),
  );
}

void _drawDiamond(Canvas canvas, Offset center, double size, Color color) {
  final path = Path()
    ..moveTo(center.dx, center.dy - size)
    ..lineTo(center.dx + size * 0.7, center.dy)
    ..lineTo(center.dx, center.dy + size)
    ..lineTo(center.dx - size * 0.7, center.dy)
    ..close();
  canvas.drawPath(path, Paint()..color = color.withValues(alpha: 0.85));
  canvas.drawPath(
    path,
    Paint()
      ..color = PinballStyle.gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.05,
  );
}

void _drawSakura(Canvas canvas, Offset center, double radius) {
  final petal = Paint()..color = const Color(0xFF9C7DC4).withValues(alpha: 0.7);
  for (var i = 0; i < 5; i++) {
    final a = -math.pi / 2 + i * math.pi * 2 / 5;
    canvas.drawCircle(
      center + Offset(math.cos(a), math.sin(a)) * radius * 0.5,
      radius * 0.36,
      petal,
    );
  }
  canvas.drawCircle(
    center,
    radius * 0.18,
    Paint()..color = PinballStyle.gold.withValues(alpha: 0.8),
  );
}

/// The moon emblem bumper, drawn around its own centre; it brightens on hits.
void drawMoonBumper(
  Canvas canvas,
  double radius,
  double flash, {
  bool darkSilhouette = false,
}) {
  canvas.save();
  canvas.scale(radius / 2.6);
  const center = Offset.zero;
  if (darkSilhouette) {
    canvas.drawCircle(
      center,
      2.88,
      Paint()..color = PinballStyle.silhouetteHalo,
    );
  }
  canvas.drawCircle(center, 2.6, Paint()..color = const Color(0xE60B2633));
  canvas.drawCircle(
    center,
    2.6,
    PinballStyle.createMetalPaint(Rect.fromCircle(center: center, radius: 2.6))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.14,
  );
  canvas.save();
  canvas.clipPath(
    Path()..addOval(Rect.fromCircle(center: center, radius: 1.25)),
  );
  canvas.drawCircle(center, 1.25, Paint()..color = PinballStyle.text);
  final wave = Paint()
    ..color = const Color(0xFF2F5866)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.16;
  for (final dy in [-0.5, 0.05, 0.6]) {
    canvas.drawPath(
      Path()
        ..moveTo(center.dx - 1.4, center.dy + dy)
        ..cubicTo(
          center.dx - 0.4,
          center.dy - 0.7 + dy,
          center.dx + 0.4,
          center.dy + 0.7 + dy,
          center.dx + 1.4,
          center.dy + dy,
        ),
      wave,
    );
  }
  canvas.restore();
  // Two reed-like ripples under the disc.
  final ripple = Paint()
    ..color = PinballStyle.cyan.withValues(alpha: 0.35)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.05;
  for (final width in [2.4, 3.4]) {
    canvas.drawArc(
      Rect.fromCenter(
        center: center + const Offset(0, 1.75),
        width: width,
        height: 0.6,
      ),
      0,
      math.pi,
      false,
      ripple,
    );
  }
  if (flash > 0) {
    canvas.drawCircle(
      center,
      1.32,
      Paint()..color = Colors.white.withValues(alpha: (flash * 0.92).clamp(0, 1)),
    );
    canvas.drawCircle(
      center,
      2.95,
      Paint()
        ..color = PinballStyle.text.withValues(alpha: flash * 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.14,
    );
  }
  canvas.restore();
}

/// A small gold post with a coloured lens, for the mid-field mini bumpers.
void drawGoldPost(
  Canvas canvas,
  double radius,
  Color color,
  double flash, {
  bool darkSilhouette = false,
}) {
  final bounds = Rect.fromCircle(center: Offset.zero, radius: radius);
  if (darkSilhouette) {
    canvas.drawCircle(
      Offset.zero,
      radius + 0.22,
      Paint()..color = PinballStyle.silhouetteHalo,
    );
  }
  canvas.drawCircle(
    const Offset(0, 0.14),
    radius,
    Paint()..color = const Color(0xDD020613),
  );
  canvas.drawCircle(Offset.zero, radius, PinballStyle.createMetalPaint(bounds));
  canvas.drawCircle(
    Offset.zero,
    radius * 0.62,
    Paint()..color = const Color(0xFF14102A),
  );
  canvas.drawCircle(
    Offset.zero,
    radius * 0.5,
    PinballStyle.createLensPaint(bounds.deflate(radius * 0.5), color, flash),
  );
  if (flash > 0) {
    canvas.drawCircle(
      Offset.zero,
      radius * 0.52,
      Paint()..color = Colors.white.withValues(alpha: (flash * 0.9).clamp(0, 1)),
    );
    canvas.drawCircle(
      Offset.zero,
      radius + 0.22,
      Paint()
        ..color = Color.lerp(color, Colors.white, 0.5)!
            .withValues(alpha: flash * 0.88)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.1,
    );
  }
}

/// Draw a jewel inside the physical bumper's existing circular footprint.
void drawJewelBumper(
  Canvas canvas,
  double radius,
  Color color,
  double flash, {
  bool darkSilhouette = false,
}) {
  final outline = Path();
  for (var i = 0; i < 8; i++) {
    final angle = math.pi / 8 + i * math.pi / 4;
    final p = Offset(math.cos(angle), math.sin(angle)) * radius;
    if (i == 0) {
      outline.moveTo(p.dx, p.dy);
    } else {
      outline.lineTo(p.dx, p.dy);
    }
  }
  outline.close();
  if (darkSilhouette) {
    canvas.drawCircle(
      Offset.zero,
      radius + 0.24,
      Paint()..color = PinballStyle.silhouetteHalo,
    );
  }
  canvas.drawPath(
    outline.shift(const Offset(0, 0.14)),
    Paint()..color = Colors.black,
  );
  canvas.drawPath(outline, Paint()..color = const Color(0xFF090B1C));
  canvas.drawPath(
    outline,
    Paint()
      ..color = PinballStyle.gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.085,
  );
  for (var i = 0; i < 8; i++) {
    final a = math.pi / 8 + i * math.pi / 4;
    final b = a + math.pi / 4;
    final p1 = Offset(math.cos(a), math.sin(a)) * radius * 0.86;
    final p2 = Offset(math.cos(b), math.sin(b)) * radius * 0.86;
    final facet = Path()
      ..moveTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..lineTo(p2.dx * 0.52, p2.dy * 0.52)
      ..lineTo(p1.dx * 0.52, p1.dy * 0.52)
      ..close();
    canvas.drawPath(
      facet,
      Paint()
        ..color = Color.lerp(color, i < 4 ? Colors.black : Colors.white, 0.2)!,
    );
    canvas.drawPath(
      facet,
      Paint()
        ..color = const Color(0xFF101528)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.045,
    );
  }
  final lens = Rect.fromCircle(center: Offset.zero, radius: radius * 0.43);
  canvas.drawCircle(
    Offset.zero,
    radius * 0.46,
    Paint()..color = PinballStyle.text,
  );
  canvas.drawCircle(
    Offset.zero,
    radius * 0.42,
    PinballStyle.createLensPaint(lens, color, flash),
  );
  if (flash > 0) {
    canvas.drawCircle(
      Offset.zero,
      radius * 0.44,
      Paint()..color = Colors.white.withValues(alpha: (flash * 0.92).clamp(0, 1)),
    );
    canvas.drawCircle(
      Offset.zero,
      radius + 0.26,
      Paint()
        ..color = Color.lerp(color, Colors.white, 0.5)!
            .withValues(alpha: flash * 0.88)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.1,
    );
  }
}
