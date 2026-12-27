import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import 'moonlit_table.dart';
import 'pinball_game.dart';
import 'pinball_progress.dart';
import 'pinball_style.dart';

Color selectWorldAccent(PinballWorld world) =>
    WorldVisualTheme.of(world).accent;

/// Illustrated backplates stay independent of the world's collision objects.
class JourneyTable extends Component with HasGameReference<MonPinballGame> {
  JourneyTable() : super(priority: -90);

  static const _board = MoonlitTable.board;
  static final _playfield = MoonlitTable.playfield;
  static final _bakedBounds = _board.inflate(0.3);
  static const _amber = Color(0xFFFFA63D);
  static const _bronze = Color(0xFFD6B06B);
  final _blit = Paint()..filterQuality = FilterQuality.low;
  final _motion = Paint()..style = PaintingStyle.stroke;
  ui.Image? _baked;
  PinballWorld? _bakedWorld;
  double _bakedScale = 0;
  bool _bakedHasPlate = false;
  double _time = 0;

  @visibleForTesting
  ui.Image? get bakedArt => _baked;

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
  }

  @override
  void render(Canvas canvas) {
    final world = game.currentWorld;
    if (world == PinballWorld.garden) return;
    final view = WidgetsBinding.instance.platformDispatcher.implicitView;
    final scale =
        (canvas.getTransform()[0].abs() * (view?.devicePixelRatio ?? 1)).clamp(
          1.0,
          100.0,
        );
    final hasPlate = game.images.containsKey(
      WorldVisualTheme.of(world).backplateAsset,
    );
    if (_baked == null ||
        _bakedWorld != world ||
        _bakedHasPlate != hasPlate ||
        (scale - _bakedScale).abs() > 0.5) {
      _baked?.dispose();
      _baked = _bakeArt(world, scale);
      _bakedWorld = world;
      _bakedScale = scale;
      _bakedHasPlate = hasPlate;
    }
    final image = _baked!;
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      _bakedBounds,
      _blit,
    );
    _drawAmbientMotion(canvas, world);
  }

  @override
  void onRemove() {
    _baked?.dispose();
    _baked = null;
    super.onRemove();
  }

  ui.Image _bakeArt(PinballWorld world, double scale) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(scale)
      ..translate(-_bakedBounds.left, -_bakedBounds.top);
    _drawBackplate(canvas, world);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(
      (_bakedBounds.width * scale).ceil(),
      (_bakedBounds.height * scale).ceil(),
    );
    picture.dispose();
    return image;
  }

  void _drawBackplate(Canvas canvas, PinballWorld world) {
    final neon = world == PinballWorld.neon;
    final theme = WorldVisualTheme.of(world);
    final accent = theme.accent;

    canvas.save();
    canvas.clipRRect(_playfield);
    if (game.images.containsKey(theme.backplateAsset)) {
      final plate = game.images.fromCache(theme.backplateAsset);
      final sourceWidth = plate.height * _board.width / _board.height;
      canvas.drawImageRect(
        plate,
        Rect.fromLTWH(
          (plate.width - sourceWidth) / 2,
          0,
          sourceWidth,
          plate.height.toDouble(),
        ),
        _board,
        Paint()..filterQuality = FilterQuality.medium,
      );
      // Quiet the middle so ball, bumpers, and boss read sharply; scenery
      // remains luminous along the outer perimeter.
      canvas.drawRect(
        _board,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0, -0.15),
            radius: 0.95,
            colors: neon
                ? const [
                    Color(0xCC090616),
                    Color(0x8C090616),
                    Color(0x1A090616),
                  ]
                : const [
                    Color(0xCC031419),
                    Color(0x8C031419),
                    Color(0x1A031419),
                  ],
            stops: const [0, 0.58, 1],
          ).createShader(_board),
      );
    } else {
      canvas.drawRect(
        _board,
        Paint()
          ..shader = ui.Gradient.linear(
            const Offset(0, 0),
            const Offset(25, 56),
            neon
                ? const [
                    Color(0xFF140B24),
                    Color(0xFF211033),
                    Color(0xFF0A0716),
                  ]
                : const [
                    Color(0xFF072B2E),
                    Color(0xFF061E24),
                    Color(0xFF031015),
                  ],
            const [0, 0.52, 1],
          ),
      );
    }

    if (neon) {
      _drawNeonFloorInlays(canvas, accent);
    } else {
      _drawAbyssFloorInlays(canvas, accent);
    }
    canvas.restore();

    // Outer metallic frame matching MoonlitTable's 3-pass bevel structure.
    canvas.drawRRect(
      _playfield,
      Paint()
        ..color = const Color(0xFF030614)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.5,
    );
    canvas.drawRRect(
      _playfield,
      theme.createMetalPaint(_board)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.32,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(_board.deflate(0.42), const Radius.circular(2.8)),
      Paint()
        ..color = accent.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.05,
    );
  }

  void _drawNeonFloorInlays(Canvas canvas, Color accent) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.045
      ..strokeJoin = StrokeJoin.round
      ..color = accent.withValues(alpha: 0.17);
    for (final side in [-1.0, 1.0]) {
      line.color = accent.withValues(alpha: 0.17);
      canvas.save();
      canvas.translate(14, 0);
      canvas.scale(side, 1);
      for (var route = 0; route < 2; route++) {
        final x = 5.4 + route * 1.4;
        canvas.drawPath(
          Path()
            ..moveTo(x, 18.0 + route)
            ..lineTo(x, 23.8 + route)
            ..lineTo(4.2 + route, 26.5 + route)
            ..lineTo(4.2 + route, 32.8 + route)
            ..lineTo(6.3 + route, 35.1 + route)
            ..lineTo(6.3 + route, 40.5),
          line,
        );
        canvas.drawCircle(Offset(x, 18.0 + route), 0.15, line);
      }
      for (var i = 0; i < 3; i++) {
        final y = 25.0 + i * 3.1;
        canvas.drawPath(
          Path()
            ..moveTo(8.9, y)
            ..lineTo(8.35, y + 0.55)
            ..lineTo(8.9, y + 1.1),
          line..color = _amber.withValues(alpha: 0.24),
        );
      }
      canvas.restore();
    }

    // Recessed mechanical bearing ring grounding the central rotating electrode.
    canvas.drawCircle(
      const Offset(14, 28.8),
      4.35,
      Paint()..color = const Color(0x5C060310),
    );
    line
      ..color = accent.withValues(alpha: 0.24)
      ..strokeWidth = 0.055;
    canvas.drawCircle(const Offset(14, 28.8), 4.15, line);
    canvas.drawCircle(
      const Offset(14, 28.8),
      4.5,
      line..color = _amber.withValues(alpha: 0.26),
    );
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      canvas.drawLine(
        Offset(14 + math.cos(a) * 4.15, 28.8 + math.sin(a) * 4.15),
        Offset(14 + math.cos(a) * 4.5, 28.8 + math.sin(a) * 4.5),
        line..color = accent.withValues(alpha: 0.28),
      );
    }
    _drawDiamond(canvas, const Offset(14, 23.6), 0.26, _amber);
    _drawDiamond(canvas, const Offset(14, 34.0), 0.26, accent);
  }

  void _drawAbyssFloorInlays(Canvas canvas, Color accent) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.045
      ..color = _bronze.withValues(alpha: 0.18);

    // Carved sunken stone channels grounding the two reciprocating sluices.
    for (final x in [6.5, 21.0]) {
      final track = Rect.fromCenter(
        center: Offset(x, 29),
        width: 2.35,
        height: 6.9,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(track, const Radius.circular(0.45)),
        Paint()..color = const Color(0x8C021216),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(track, const Radius.circular(0.45)),
        line
          ..strokeWidth = 0.07
          ..color = _bronze.withValues(alpha: 0.42),
      );
      canvas.drawLine(
        Offset(x - 0.85, 29),
        Offset(x + 0.85, 29),
        line
          ..strokeWidth = 0.05
          ..color = accent.withValues(alpha: 0.25),
      );
      for (final y in [25.0, 33.0]) {
        _drawDiamond(
          canvas,
          Offset(x, y),
          0.28,
          _bronze.withValues(alpha: 0.72),
        );
      }
    }

    // Subtle astrolabe arcs framing the central current corridor.
    line
      ..strokeWidth = 0.04
      ..color = accent.withValues(alpha: 0.12);
    for (final r in [3.2, 4.4]) {
      canvas.drawCircle(const Offset(14, 29), r, line);
    }
    _drawDiamond(canvas, const Offset(14, 24.4), 0.24, _bronze);
    _drawDiamond(canvas, const Offset(14, 33.6), 0.24, accent);
  }

  void _drawAmbientMotion(Canvas canvas, PinballWorld world) {
    final neon = world == PinballWorld.neon;
    final accent = selectWorldAccent(world);
    _motion
      ..strokeWidth = neon ? 0.095 : 0.055
      ..color = accent.withValues(alpha: neon ? 0.45 : 0.28);
    // Only eight moving details, confined to the rails and backdrop margins.
    for (var i = 0; i < 8; i++) {
      final left = i.isEven;
      final x = left ? 3.5 + i % 3 * 0.45 : 23.0 + i % 3 * 0.4;
      final y = neon
          ? 20 + ((_time * 3.2 + i * 4.1) % 21)
          : 42 - ((_time * 1.25 + i * 4.7) % 29);
      if (neon) {
        canvas.drawLine(Offset(x, y), Offset(x, y + 0.65), _motion);
      } else {
        canvas.drawCircle(
          Offset(x + math.sin(_time + i) * 0.18, y),
          0.11 + i % 3 * 0.045,
          _motion,
        );
      }
    }
  }
}

class JourneyObjectives extends Component
    with HasGameReference<MonPinballGame> {
  JourneyObjectives() : super(priority: 42);

  static const _targetAngles = [0.42, 0.25, -0.25, -0.42];
  double _time = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
  }

  @override
  void render(Canvas canvas) {
    if (game.configuration == null) return;
    final theme = WorldVisualTheme.of(game.currentWorld);
    final accent = theme.accent;
    final breath = 0.5 + 0.5 * math.sin(_time * 3.4);
    final pulseColor = Color.lerp(
      PinballStyle.gold,
      Colors.white,
      0.28 + breath * 0.52,
    )!;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.12;
    for (final id in const ['jewel-left', 'jewel-right', 'jewel-center']) {
      final at = game.findMissionHitPosition(id);
      final offset = Offset(at.x, at.y);
      if (game.isMissionHitLit(id)) {
        canvas.drawCircle(
          offset,
          2.68,
          paint
            ..color = accent.withValues(alpha: 0.35)
            ..strokeWidth = 0.2,
        );
        canvas.drawCircle(
          offset,
          2.5,
          paint
            ..color = accent
            ..strokeWidth = 0.1,
        );
      } else if (game.isActiveObjectiveTarget(id)) {
        _drawJewelObjectivePulse(canvas, offset, pulseColor, breath);
      }
    }
    // Clip lower target cues to the playfield interior left of the plunger
    // lane wall (x = 24.4) so target-3 never bleeds across the glowing rail.
    canvas.save();
    canvas.clipRect(const Rect.fromLTRB(1.2, 34, 24.22, 46));
    for (var index = 0; index < 4; index++) {
      final id = 'target-$index';
      final at = game.findMissionHitPosition(id);
      final offset = Offset(at.x, at.y);
      final angle = _targetAngles[index];
      if (game.isMissionHitLit(id)) {
        canvas.save();
        canvas.translate(offset.dx, offset.dy);
        canvas.rotate(angle);
        const litRect = Rect.fromLTRB(-1.7, -0.74, 1.7, 0.74);
        canvas.drawRRect(
          RRect.fromRectAndRadius(litRect, const Radius.circular(0.26)),
          paint
            ..color = accent.withValues(alpha: 0.34)
            ..strokeWidth = 0.2,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(litRect, const Radius.circular(0.26)),
          paint
            ..color = accent
            ..strokeWidth = 0.1,
        );
        canvas.restore();
      } else if (game.isActiveObjectiveTarget(id)) {
        _drawTargetObjectivePulse(canvas, offset, angle, pulseColor, breath);
      }
    }
    canvas.restore();
    if (!game.isGateMission) return;
    final active = game.gateArmed;
    final color = active ? accent : accent.withValues(alpha: 0.3);
    _drawGatePortal(canvas, theme, active);
    _drawCaption(
      canvas,
      active ? 'GATE OPEN' : 'CHARGE',
      const Offset(14, 6.4),
      color,
      size: 0.65,
    );
  }

  void _drawJewelObjectivePulse(
    Canvas canvas,
    Offset center,
    Color color,
    double breath,
  ) {
    final radius = 2.56 + breath * 0.22;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = color.withValues(alpha: 0.18 + breath * 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.26,
    );
    final backing = Paint()
      ..color = const Color(0xB8030714)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.24
      ..strokeCap = StrokeCap.round;
    final bracket = Paint()
      ..color = color.withValues(alpha: 0.72 + breath * 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.12
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      final start = i * math.pi / 2 + 0.32;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        math.pi / 2 - 0.64,
        false,
        backing,
      );
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        math.pi / 2 - 0.64,
        false,
        bracket,
      );
      final glintAngle = math.pi / 4 + i * math.pi / 2;
      final glint =
          center +
          Offset(math.cos(glintAngle), math.sin(glintAngle)) * (radius + 0.08);
      _drawDiamond(
        canvas,
        glint,
        0.16 + breath * 0.07,
        Colors.white.withValues(alpha: 0.72 + breath * 0.28),
      );
    }
  }

  void _drawTargetObjectivePulse(
    Canvas canvas,
    Offset center,
    double angle,
    Color color,
    double breath,
  ) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    final hw = 1.7 + breath * 0.1;
    final hh = 0.74 + breath * 0.08;
    final rect = Rect.fromLTRB(-hw, -hh, hw, hh);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(0.28)),
      Paint()
        ..color = color.withValues(alpha: 0.18 + breath * 0.24)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.22,
    );
    final bracket = Paint()
      ..color = color.withValues(alpha: 0.68 + breath * 0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.11
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    const armX = 0.56;
    const armY = 0.36;
    for (final sx in const [-1.0, 1.0]) {
      for (final sy in const [-1.0, 1.0]) {
        final corner = Offset(sx * hw, sy * hh);
        canvas.drawPath(
          Path()
            ..moveTo(corner.dx - sx * armX, corner.dy)
            ..lineTo(corner.dx, corner.dy)
            ..lineTo(corner.dx, corner.dy - sy * armY),
          bracket,
        );
        _drawDiamond(
          canvas,
          corner,
          0.12 + breath * 0.05,
          Colors.white.withValues(alpha: 0.65 + breath * 0.35),
        );
      }
    }
    canvas.restore();
  }

  void _drawGatePortal(
    Canvas canvas,
    WorldVisualTheme theme,
    bool active,
  ) {
    final accent = theme.accent;
    final line = Paint()..style = PaintingStyle.stroke;
    const portal = Rect.fromLTWH(11.8, 2.2, 4.4, 3.6);
    canvas.drawOval(
      portal,
      Paint()
        ..shader = RadialGradient(
          colors: active
              ? [accent.withValues(alpha: 0.35), const Color(0xD803101D)]
              : const [Color(0x99051222), Color(0xD8030A16)],
        ).createShader(portal),
    );
    canvas.drawOval(
      portal,
      theme.createMetalPaint(portal)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.28,
    );
    canvas.drawOval(
      portal.deflate(0.22),
      line
        ..strokeWidth = 0.09
        ..color = accent.withValues(alpha: active ? 1 : 0.3),
    );
    canvas.drawOval(
      portal.deflate(0.55),
      line
        ..strokeWidth = 0.055
        ..color = accent.withValues(alpha: active ? 0.55 : 0.14),
    );
    for (final side in [-1.0, 1.0]) {
      final bracket = Path()
        ..moveTo(14 + side * 1.8, 2.1)
        ..lineTo(14 + side * 2.6, 2.6)
        ..lineTo(14 + side * 2.6, 5.2)
        ..lineTo(14 + side * 1.8, 5.8);
      canvas.drawPath(
        bracket,
        theme.createMetalPaint(portal.inflate(0.8))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.2,
      );
      canvas.drawLine(
        Offset(14 + side * 2.6, 3.1),
        Offset(14 + side * 2.6, 4.7),
        line
          ..strokeWidth = 0.09
          ..color = accent.withValues(alpha: active ? 0.9 : 0.25),
      );
    }
    if (active) {
      for (final dy in [-0.25, 0.35]) {
        canvas.drawPath(
          Path()
            ..moveTo(13.2, 4.0 + dy)
            ..lineTo(14, 3.3 + dy)
            ..lineTo(14.8, 4.0 + dy),
          line
            ..strokeWidth = 0.11
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..color = accent,
        );
      }
    }
  }
}

void _drawDiamond(Canvas canvas, Offset at, double radius, Color color) {
  canvas.drawPath(
    Path()
      ..moveTo(at.dx, at.dy - radius)
      ..lineTo(at.dx + radius * 0.72, at.dy)
      ..lineTo(at.dx, at.dy + radius)
      ..lineTo(at.dx - radius * 0.72, at.dy)
      ..close(),
    Paint()..color = color,
  );
}

void _drawCaption(
  Canvas canvas,
  String text,
  Offset center,
  Color color, {
  double size = 0.85,
}) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: 'Rajdhani',
        color: color,
        fontSize: size,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.14,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  painter.paint(canvas, center - Offset(painter.width / 2, painter.height / 2));
  painter.dispose();
}
