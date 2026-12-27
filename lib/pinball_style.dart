import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'pinball_progress.dart';

abstract final class PinballStyle {
  static const background = Color(0xFF070B20);
  static const panel = Color(0xFF11162F);
  static const line = Color(0xFF544B83);
  static const text = Color(0xFFF4EDD7);
  static const muted = Color(0xFFBFB8DE);
  static const cyan = Color(0xFF61DDC5);
  static const yellow = Color(0xFFEAC66F);
  static const red = Color(0xFFF389AC);
  static const coral = Color(0xFFFF684E);
  static const chrome = Color(0xFFD7B771);
  static const violet = Color(0xFFA38AEA);
  static const gold = Color(0xFFD7B771);
  static const neon = Color(0xFF8E9BFF);
  static const pink = Color(0xFFE77BC8);

  /// Brand gold tokens shared by primary CTA actions across all worlds.
  static const ctaPrimary = Color(0xFFEAC66F);
  static const ctaForeground = Color(0xFF141122);
  static const ctaBorder = Color(0x99FFF5D6);
  static const ctaShadow = Color(0x4DEAC66F);
  static const ctaGradientColors = [
    Color(0xFFFFEAB1),
    Color(0xFFEAC66F),
    Color(0xFFC59B47),
  ];

  /// High-opacity dark silhouette halo used to separate obstacles from floor art.
  static const silhouetteHalo = Color(0xE6030714);

  /// Shared read-only fill paint for [silhouetteHalo].
  static final Paint silhouettePaint = Paint()..color = silhouetteHalo;

  /// Creates a stroke [Paint] for no-blur outline and layered glow rendering.
  static Paint createStrokePaint(
    Color color,
    double width, {
    StrokeCap cap = StrokeCap.butt,
    StrokeJoin join = StrokeJoin.miter,
  }) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = cap
    ..strokeJoin = join;

  /// Draws a round-capped line through stacked `(color, width)` layers for
  /// crisp no-blur energy beams and plasma cores.
  static void drawLayeredLine(
    Canvas canvas,
    Offset from,
    Offset to,
    List<(Color, double)> layers,
  ) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (final (color, width) in layers) {
      paint
        ..color = color
        ..strokeWidth = width;
      canvas.drawLine(from, to, paint);
    }
  }

  /// Duration in seconds of the visual hit-punch scale pop (`1.0 -> 1.12 -> 1.0`).
  static const double hitPunchDuration = 0.12;

  /// Computes a smooth render scale pop (`1.0 -> 1.12 -> 1.0`) from normalized
  /// remaining punch time (`1.0` at impact, `0.0` at rest).
  static double calculateHitPunchScale(double punchRemaining) {
    if (punchRemaining <= 0) return 1;
    final progress = 1 - punchRemaining.clamp(0.0, 1.0);
    return 1 + 0.12 * math.sin(progress * math.pi);
  }

  static const _goldMetalColors = [
    Color(0xFFFFEAB1),
    Color(0xFFD8BA78),
    Color(0xFF8E6D39),
    Color(0xFFFFEBC2),
    Color(0xFFC6A566),
    Color(0xFF70532E),
    Color(0xFFE6CA89),
  ];

  static const _metalStops = [0.0, 0.16, 0.35, 0.48, 0.61, 0.82, 1.0];

  static Paint createMetalPaint(
    Rect bounds, {
    List<Color> colors = _goldMetalColors,
  }) =>
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
          stops: _metalStops,
        ).createShader(bounds);

  static Paint createLensPaint(Rect bounds, Color color, double flash) =>
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.36, -0.48),
          radius: 0.8,
          colors: [
            Color.lerp(color, Colors.white, 0.7 + flash * 0.3)!,
            Color.lerp(color, Colors.white, flash * 0.8)!,
            Color.lerp(color, Colors.black, 0.4 - flash * 0.3)!,
          ],
          stops: const [0, 0.35, 1],
        ).createShader(bounds);
}

/// Shared visual palette and material tokens for each of the three worlds.
class WorldVisualTheme {
  const WorldVisualTheme({
    required this.world,
    required this.subtitleEn,
    required this.accent,
    required this.highlight,
    required this.secondary,
    required this.railColor,
    required this.railCore,
    required this.surface,
    required this.surfaceDeep,
    required this.border,
    required this.trimColor,
    required this.metalColors,
    required this.healthStart,
    required this.healthEnd,
    required this.progressStart,
    required this.progressEnd,
    required this.scoreOn,
    required this.scoreGlow,
    required this.scoreOff,
    required this.comboRing,
    required this.comboFill,
    required this.comboText,
    required this.backplateAsset,
    required this.backdropDim,
    required this.backdropGradient,
  });

  final PinballWorld world;
  final String subtitleEn;
  final Color accent;
  final Color highlight;
  final Color secondary;
  final Color railColor;
  final Color railCore;
  final Color surface;
  final Color surfaceDeep;
  final Color border;
  final Color trimColor;
  final List<Color> metalColors;
  final Color healthStart;
  final Color healthEnd;
  final Color progressStart;
  final Color progressEnd;
  final Color scoreOn;
  final Color scoreGlow;
  final Color scoreOff;
  final Color comboRing;
  final Color comboFill;
  final Color comboText;
  final String backplateAsset;
  final Color backdropDim;
  final List<Color> backdropGradient;

  static const garden = WorldVisualTheme(
    world: PinballWorld.garden,
    subtitleEn: 'MOONLIT GARDEN',
    accent: Color(0xFFEAC66F),
    highlight: Color(0xFFD0B6F7),
    secondary: Color(0xFF61DDC5),
    railColor: PinballStyle.neon,
    railCore: Color(0xFFE7ECFF),
    surface: Color(0xFF11162F),
    surfaceDeep: Color(0xFF070B20),
    border: Color(0xFF544B83),
    trimColor: PinballStyle.gold,
    metalColors: PinballStyle._goldMetalColors,
    healthStart: Color(0xFF9B7CF2),
    healthEnd: PinballStyle.pink,
    progressStart: Color(0xFF9B7CF2),
    progressEnd: Color(0xFFEAC66F),
    scoreOn: Color(0xFFFFD98A),
    scoreGlow: Color(0x40F2B84B),
    scoreOff: Color(0xFF2B2638),
    comboRing: PinballStyle.pink,
    comboFill: Color(0xCC1A1036),
    comboText: Color(0xFFF2B8E4),
    backplateAsset: 'moonlit/garden.png',
    backdropDim: Color(0x7A050817),
    backdropGradient: [Color(0xFF1D1840), Color(0xFF070B20)],
  );

  static const neon = WorldVisualTheme(
    world: PinballWorld.neon,
    subtitleEn: 'NEON SENTINEL',
    accent: Color(0xFFFF70CE),
    highlight: Color(0xFFFFC168),
    secondary: Color(0xFFFFA63D),
    railColor: Color(0xFFE052E0),
    railCore: Color(0xFFFFECFF),
    surface: Color(0xFF161028),
    surfaceDeep: Color(0xFF0A0716),
    border: Color(0xFF5D3878),
    trimColor: Color(0xFFD8C2E8),
    metalColors: [
      Color(0xFFF6ECFF),
      Color(0xFFB5A0C9),
      Color(0xFF47375C),
      Color(0xFFFFD8A6),
      Color(0xFF836F9C),
      Color(0xFF281F3B),
      Color(0xFFC4ADD9),
    ],
    healthStart: Color(0xFFFF52B8),
    healthEnd: Color(0xFFFFB84D),
    progressStart: Color(0xFFD06BFF),
    progressEnd: Color(0xFFFF70CE),
    scoreOn: Color(0xFFFFB8EC),
    scoreGlow: Color(0x45FF55C8),
    scoreOff: Color(0xFF2D1B38),
    comboRing: Color(0xFFFF70CE),
    comboFill: Color(0xCC260E30),
    comboText: Color(0xFFFFD8F4),
    backplateAsset: 'journey/neon-backplate.png',
    backdropDim: Color(0x8C0A0618),
    backdropGradient: [Color(0xFF2B1442), Color(0xFF0A0716)],
  );

  static const abyss = WorldVisualTheme(
    world: PinballWorld.abyss,
    subtitleEn: 'ABYSSAL SANCTUM',
    accent: Color(0xFF4BEBD6),
    highlight: Color(0xFFFF9684),
    secondary: Color(0xFFFF7A66),
    railColor: Color(0xFF34D8C6),
    railCore: Color(0xFFE2FFF8),
    surface: Color(0xFF071E23),
    surfaceDeep: Color(0xFF031015),
    border: Color(0xFF216263),
    trimColor: Color(0xFFD6B06B),
    metalColors: [
      Color(0xFFF9E4B4),
      Color(0xFFD4AC64),
      Color(0xFF725934),
      Color(0xFFF3D99F),
      Color(0xFF9C7E48),
      Color(0xFF453622),
      Color(0xFFC5A161),
    ],
    healthStart: Color(0xFF2EC9B8),
    healthEnd: Color(0xFFFF8270),
    progressStart: Color(0xFF2EC9B8),
    progressEnd: Color(0xFFE8C476),
    scoreOn: Color(0xFF9BFFF0),
    scoreGlow: Color(0x453AE6D0),
    scoreOff: Color(0xFF102A2E),
    comboRing: Color(0xFF4BEBD6),
    comboFill: Color(0xCC062428),
    comboText: Color(0xFFC6FFF7),
    backplateAsset: 'journey/abyss-backplate.png',
    backdropDim: Color(0x8C031318),
    backdropGradient: [Color(0xFF0C3B3E), Color(0xFF031015)],
  );

  static WorldVisualTheme of(PinballWorld world) => switch (world) {
    PinballWorld.garden => garden,
    PinballWorld.neon => neon,
    PinballWorld.abyss => abyss,
  };

  Paint createMetalPaint(Rect bounds) =>
      PinballStyle.createMetalPaint(bounds, colors: metalColors);
}

class DotMatrixScore extends StatelessWidget {
  const DotMatrixScore({
    required this.score,
    this.onColor = const Color(0xFFFFD98A),
    this.glowColor = const Color(0x40F2B84B),
    this.offColor = const Color(0xFF2B2638),
    this.minDigits = 8,
    super.key,
  });

  final int score;
  final Color onColor;
  final Color glowColor;
  final Color offColor;
  final int minDigits;

  @override
  Widget build(BuildContext context) {
    final digits = score.toString().padLeft(minDigits, '0');
    return Semantics(
      label: '점수 $score점',
      child: SizedBox(
        height: 42,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: CustomPaint(
              size: Size((digits.length * 6 - 1) * 6, 42),
              painter: _DotMatrixPainter(
                digits,
                onColor: onColor,
                glowColor: glowColor,
                offColor: offColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DotMatrixPainter extends CustomPainter {
  const _DotMatrixPainter(
    this.digits, {
    required this.onColor,
    required this.glowColor,
    required this.offColor,
  });

  final String digits;
  final Color onColor;
  final Color glowColor;
  final Color offColor;

  // The same 5 x 7 glyphs as the approved design's review.js.
  static const _glyphs = [
    '01110100011001110101110011000101110',
    '00100011000010000100001000010001110',
    '01110100010000100010001000100011111',
    '11110000010000101110000010000111110',
    '00010001100101010010111110001000010',
    '11111100001000011110000010000111110',
    '01110100001000011110100011000101110',
    '11111000010001000100010000100001000',
    '01110100011000101110100011000101110',
    '01110100011000101111000010000101110',
  ];

  @override
  void paint(Canvas canvas, Size size) {
    // A wide translucent dot instead of a blurred glow keeps this cheap to
    // redraw every frame.
    final glow = Paint()..color = glowColor;
    final on = Paint()..color = onColor;
    final off = Paint()..color = offColor;
    for (var digit = 0; digit < digits.length; digit++) {
      final glyph = _glyphs[int.parse(digits[digit])];
      for (var row = 0; row < 7; row++) {
        for (var col = 0; col < 5; col++) {
          final center = Offset((digit * 6 + col + 0.5) * 6, (row + 0.5) * 6);
          if (glyph[row * 5 + col] == '1') {
            // Lit dots nearly touch so digits stay legible at header size.
            canvas.drawCircle(center, 3.3, glow);
            canvas.drawCircle(center, 2.55, on);
          } else {
            canvas.drawCircle(center, 1.7, off);
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(_DotMatrixPainter oldDelegate) =>
      digits != oldDelegate.digits ||
      onColor != oldDelegate.onColor ||
      glowColor != oldDelegate.glowColor ||
      offColor != oldDelegate.offColor;
}

/// Remaining balls drawn as ivory pinballs; lost balls stay as dim outlines.
class LivesIndicator extends StatelessWidget {
  const LivesIndicator({
    required this.lives,
    this.capacity = 3,
    this.size = 15,
    this.emptyColor = PinballStyle.line,
    super.key,
  });

  final int lives;
  final int capacity;
  final double size;
  final Color emptyColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var index = 0; index < capacity; index++)
          Padding(
            padding: EdgeInsets.only(left: index == 0 ? 0 : size * 0.35),
            child: CustomPaint(
              size: Size.square(size),
              painter: _BallPainter(
                lit: index < lives,
                emptyColor: emptyColor,
              ),
            ),
          ),
      ],
    );
  }
}

class _BallPainter extends CustomPainter {
  const _BallPainter({required this.lit, required this.emptyColor});

  final bool lit;
  final Color emptyColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    if (!lit) {
      canvas.drawCircle(
        center,
        radius - 0.75,
        Paint()
          ..color = emptyColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
      return;
    }
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.4),
          colors: const [Colors.white, Color(0xFFFFF3D2), Color(0xFFC9BC94)],
          stops: const [0, 0.55, 1],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
  }

  @override
  bool shouldRepaint(_BallPainter oldDelegate) =>
      lit != oldDelegate.lit || emptyColor != oldDelegate.emptyColor;
}

/// The gold crescent used as the title mark.
class CrescentMark extends StatelessWidget {
  const CrescentMark({this.size = 26, super.key});

  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _CrescentPainter());
}

class _CrescentPainter extends CustomPainter {
  const _CrescentPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final c = size.center(Offset.zero);
    final moon = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: c, radius: r * 0.92)),
      Path()..addOval(
        Rect.fromCircle(
          center: c + Offset(r * 0.42, -r * 0.2),
          radius: r * 0.78,
        ),
      ),
    );
    canvas.drawPath(moon, Paint()..color = PinballStyle.gold);
  }

  @override
  bool shouldRepaint(_CrescentPainter oldDelegate) => false;
}

/// Custom-drawn world crest: gold crescent, cyber reactor, or abyssal pearl.
class WorldEmblem extends StatelessWidget {
  const WorldEmblem({
    required this.world,
    this.size = 22,
    this.locked = false,
    super.key,
  });

  final PinballWorld world;
  final double size;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    if (locked) {
      return Icon(
        Icons.lock_outline_rounded,
        size: size * 0.85,
        color: PinballStyle.muted.withValues(alpha: 0.7),
      );
    }
    return CustomPaint(
      size: Size.square(size),
      painter: _WorldEmblemPainter(world),
    );
  }
}

class _WorldEmblemPainter extends CustomPainter {
  const _WorldEmblemPainter(this.world);

  final PinballWorld world;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    switch (world) {
      case PinballWorld.garden:
        const _CrescentPainter().paint(canvas, size);
      case PinballWorld.neon:
        final outer = Path();
        for (var i = 0; i < 6; i++) {
          final a = -math.pi / 2 + i * math.pi / 3;
          final p = c + Offset(math.cos(a), math.sin(a)) * r * 0.88;
          if (i == 0) {
            outer.moveTo(p.dx, p.dy);
          } else {
            outer.lineTo(p.dx, p.dy);
          }
        }
        outer.close();
        canvas.drawPath(
          outer,
          Paint()
            ..color = const Color(0xFF220E33)
            ..style = PaintingStyle.fill,
        );
        canvas.drawPath(
          outer,
          Paint()
            ..color = WorldVisualTheme.neon.accent
            ..style = PaintingStyle.stroke
            ..strokeWidth = size.shortestSide * 0.085,
        );
        canvas.drawCircle(
          c,
          r * 0.36,
          Paint()..color = WorldVisualTheme.neon.secondary,
        );
        canvas.drawCircle(c, r * 0.18, Paint()..color = Colors.white);
      case PinballWorld.abyss:
        final crest = Path()
          ..moveTo(c.dx, c.dy - r * 0.9)
          ..lineTo(c.dx + r * 0.68, c.dy)
          ..lineTo(c.dx, c.dy + r * 0.9)
          ..lineTo(c.dx - r * 0.68, c.dy)
          ..close();
        canvas.drawPath(
          crest,
          Paint()..color = const Color(0xFF07282A),
        );
        canvas.drawPath(
          crest,
          Paint()
            ..color = WorldVisualTheme.abyss.trimColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = size.shortestSide * 0.085,
        );
        canvas.drawCircle(
          c,
          r * 0.35,
          Paint()
            ..shader = const RadialGradient(
              center: Alignment(-0.35, -0.35),
              colors: [Colors.white, Color(0xFF8FF8EC), Color(0xFF2B8D84)],
            ).createShader(Rect.fromCircle(center: c, radius: r * 0.35)),
        );
    }
  }

  @override
  bool shouldRepaint(_WorldEmblemPainter oldDelegate) =>
      world != oldDelegate.world;
}

/// Small rotated gold/themed diamond ornament used alongside bars and titles.
class DiamondOrnament extends StatelessWidget {
  const DiamondOrnament({
    this.color = PinballStyle.gold,
    this.borderColor = const Color(0xFF6E5428),
    this.size = 7,
    super.key,
  });

  final Color color;
  final Color borderColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: math.pi / 4,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          border: Border.all(color: borderColor, width: 0.8),
        ),
      ),
    );
  }
}

/// A rimmed bar filled with a gradient up to [value].
///
/// It paints the gradient directly rather than masking a progress indicator,
/// which would need an offscreen layer every frame.
class HealthBar extends StatelessWidget {
  const HealthBar({
    required this.value,
    this.defeated = false,
    this.startColor = const Color(0xFF9B7CF2),
    this.endColor = PinballStyle.pink,
    this.borderColor = PinballStyle.gold,
    this.height = 11,
    super.key,
  });

  final double value;
  final bool defeated;
  final Color startColor;
  final Color endColor;
  final Color borderColor;
  final double height;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.fromHeight(height),
      painter: _HealthBarPainter(
        value.clamp(0.0, 1.0),
        defeated: defeated,
        startColor: startColor,
        endColor: endColor,
        borderColor: borderColor,
      ),
    );
  }
}

class _HealthBarPainter extends CustomPainter {
  const _HealthBarPainter(
    this.value, {
    required this.defeated,
    required this.startColor,
    required this.endColor,
    required this.borderColor,
  });

  final double value;
  final bool defeated;
  final Color startColor;
  final Color endColor;
  final Color borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    final outerRadius = (size.height / 11) * 6;
    final innerRadius = (size.height / 11) * 4;
    final frame = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(outerRadius),
    );
    canvas.drawRRect(frame, Paint()..color = const Color(0xE6090C22));
    final track = Offset.zero & size;
    final inner = track.deflate(2);
    if (value > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            inner.left,
            inner.top,
            inner.width * value,
            inner.height,
          ),
          Radius.circular(innerRadius),
        ),
        Paint()
          ..shader = LinearGradient(
            colors: defeated
                ? [borderColor, borderColor]
                : [startColor, endColor],
          ).createShader(inner),
      );
    }
    canvas.drawRRect(
      frame.deflate(0.5),
      Paint()
        ..color = borderColor.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_HealthBarPainter oldDelegate) =>
      value != oldDelegate.value ||
      defeated != oldDelegate.defeated ||
      startColor != oldDelegate.startColor ||
      endColor != oldDelegate.endColor ||
      borderColor != oldDelegate.borderColor;
}

/// Faceted 5-point gold stars for stage cards and clear results.
class StarRankRow extends StatelessWidget {
  const StarRankRow({
    required this.stars,
    this.total = 3,
    this.size = 16,
    this.spacing = 4,
    this.semanticsLabel,
    super.key,
  });

  final int stars;
  final int total;
  final double size;
  final double spacing;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticsLabel ?? '별 $stars개',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < total; i++)
            Padding(
              padding: EdgeInsets.only(left: i == 0 ? 0 : spacing),
              child: CustomPaint(
                size: Size.square(size),
                painter: _StarPainter(filled: i < stars),
              ),
            ),
        ],
      ),
    );
  }
}

class _StarPainter extends CustomPainter {
  const _StarPainter({required this.filled});

  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final outer = size.shortestSide * 0.48;
    final inner = outer * 0.44;
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5;
      final r = i.isEven ? outer : inner;
      final p = c + Offset(math.cos(a), math.sin(a)) * r;
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    if (filled) {
      canvas.drawPath(
        path,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFF4C7), Color(0xFFEAC66F), Color(0xFFA97B35)],
          ).createShader(Offset.zero & size),
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFFFFF3CC)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8,
      );
    } else {
      canvas.drawPath(path, Paint()..color = const Color(0x6619203A));
      canvas.drawPath(
        path,
        Paint()
          ..color = PinballStyle.gold.withValues(alpha: 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }
  }

  @override
  bool shouldRepaint(_StarPainter oldDelegate) => filled != oldDelegate.filled;
}

/// Compact diamond pips visualizing boss shield charge or exposed vulnerability.
class ShieldPips extends StatelessWidget {
  const ShieldPips({
    required this.charged,
    required this.total,
    required this.exposed,
    required this.accent,
    super.key,
  });

  final int charged;
  final int total;
  final bool exposed;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < total; i++)
            Padding(
              padding: EdgeInsets.only(left: i == 0 ? 0 : 4),
              child: Transform.rotate(
                angle: math.pi / 4,
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: exposed
                        ? PinballStyle.gold
                        : i < charged
                        ? accent
                        : const Color(0xFF151C36),
                    border: Border.all(
                      color: exposed
                          ? const Color(0xFFFFF1C1)
                          : i < charged
                          ? Colors.white.withValues(alpha: 0.85)
                          : accent.withValues(alpha: 0.45),
                      width: 0.9,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Crisp geometric play triangle painter matching the gold-line arcade chrome.
class ArcadePlayIcon extends StatelessWidget {
  const ArcadePlayIcon({required this.color, this.size = 16, super.key});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _ArcadePlayPainter(color),
  );
}

class _ArcadePlayPainter extends CustomPainter {
  const _ArcadePlayPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w * 0.24, h * 0.14)
      ..lineTo(w * 0.86, h * 0.5)
      ..lineTo(w * 0.24, h * 0.86)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_ArcadePlayPainter oldDelegate) =>
      color != oldDelegate.color;
}

/// Crisp geometric pause bars matching `_ReplayPainter` in `main.dart`.
class ArcadePauseIcon extends StatelessWidget {
  const ArcadePauseIcon({required this.color, this.size = 16, super.key});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _ArcadePausePainter(color),
  );
}

class _ArcadePausePainter extends CustomPainter {
  const _ArcadePausePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final barW = w * 0.22;
    final paint = Paint()..color = color;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.2, h * 0.16, barW, h * 0.68),
        Radius.circular(barW * 0.45),
      ),
      paint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.58, h * 0.16, barW, h * 0.68),
        Radius.circular(barW * 0.45),
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(_ArcadePausePainter oldDelegate) =>
      color != oldDelegate.color;
}

/// Four-point celestial starburst for stage clear crests and journey mode tab.
class ArcadeSparkIcon extends StatelessWidget {
  const ArcadeSparkIcon({required this.color, this.size = 18, super.key});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _ArcadeSparkPainter(color),
  );
}

class _ArcadeSparkPainter extends CustomPainter {
  const _ArcadeSparkPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide * 0.46;
    final inner = r * 0.28;
    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx + inner * 0.4, c.dy - inner * 0.4, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx + inner * 0.4, c.dy + inner * 0.4, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx - inner * 0.4, c.dy + inner * 0.4, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx - inner * 0.4, c.dy - inner * 0.4, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_ArcadeSparkPainter oldDelegate) =>
      color != oldDelegate.color;
}

/// Shared combo ring badge matching the moonlit mockup while supporting world themes.
class ComboRingBadge extends StatelessWidget {
  const ComboRingBadge({
    required this.combo,
    this.ringColor = PinballStyle.pink,
    this.fillColor = const Color(0xCC1A1036),
    this.textColor = const Color(0xFFF2B8E4),
    this.label = 'COMBO',
    this.labelColor = PinballStyle.muted,
    this.compact = false,
    this.excludeSemantics = false,
    super.key,
  });

  final int combo;
  final Color ringColor;
  final Color fillColor;
  final Color textColor;
  final String label;
  final Color labelColor;
  final bool compact;
  final bool excludeSemantics;

  @override
  Widget build(BuildContext context) {
    final badgeSize = compact ? 22.0 : 26.0;
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          constraints: BoxConstraints(
            minWidth: badgeSize,
            minHeight: badgeSize,
          ),
          padding: EdgeInsets.symmetric(horizontal: compact ? 4 : 5),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.rectangle,
            borderRadius: BorderRadius.circular(badgeSize / 2),
            border: Border.all(color: ringColor, width: 1.5),
            color: fillColor,
            boxShadow: [
              BoxShadow(
                color: ringColor.withValues(alpha: 0.35),
                blurRadius: 6,
              ),
            ],
          ),
          child: Text(
            '$combo',
            style: TextStyle(
              fontSize: compact ? 11.5 : 13,
              height: 1,
              color: textColor,
            ),
          ),
        ),
        SizedBox(width: compact ? 5 : 7),
        Text(
          label,
          style: TextStyle(
            fontFamily: 'Rajdhani',
            fontSize: compact ? 12 : 14,
            fontWeight: FontWeight.w600,
            letterSpacing: compact ? 1.2 : 1.6,
            color: labelColor,
          ),
        ),
      ],
    );
    if (excludeSemantics) {
      return ExcludeSemantics(child: content);
    }
    return Semantics(
      label: label == 'COMBO' ? '$combo 콤보' : '$combo 콤보, $label',
      excludeSemantics: true,
      child: content,
    );
  }
}
