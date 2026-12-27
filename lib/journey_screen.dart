import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'boss_encounter.dart';
import 'main.dart' show PinballScreen;
import 'moonlit_boss.dart';
import 'pinball_game.dart';
import 'pinball_progress.dart';
import 'pinball_style.dart';

String _formatScore(int score) => score.toString().replaceAllMapped(
  RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
  (match) => '${match[1]},',
);

String _shortBossName(PinballWorld world) => switch (world) {
  PinballWorld.garden => '츠키비나',
  PinballWorld.neon => '네온 감시자',
  PinballWorld.abyss => '심연의 파수꾼',
};

String _stageGoalBadge(StageDefinition stage) => switch (stage.goal) {
  StageGoal.score => '목표 ${_formatScore(stage.target)}점',
  StageGoal.bloom => '보석 ${stage.target}개 + 상단 게이트',
  StageGoal.combo => '${stage.target} 콤보 달성',
  StageGoal.targets => '하단 타깃 ${stage.target}개 + 게이트',
  StageGoal.boss => '보스 격파',
};

String _backplatePath(PinballWorld world) => switch (world) {
  PinballWorld.garden => 'assets/images/moonlit/garden.png',
  PinballWorld.neon => 'assets/images/journey/neon-backplate.png',
  PinballWorld.abyss => 'assets/images/journey/abyss-backplate.png',
};

/// Campaign selection and records share the same local progress instance.
class JourneyHome extends StatefulWidget {
  const JourneyHome({this.progress, super.key});

  final PinballProgress? progress;

  @override
  State<JourneyHome> createState() => _JourneyHomeState();
}

class _JourneyHomeState extends State<JourneyHome> {
  PinballProgress? _progress;
  PinballMode _mode = PinballMode.stage;
  PinballDifficulty _difficulty = PinballDifficulty.normal;
  PinballWorld _world = PinballWorld.garden;
  int _stageIndex = 0;
  bool _guideExpanded = false;
  bool _precachedAssets = false;

  @override
  void initState() {
    super.initState();
    _progress = widget.progress;
    if (_progress == null) _loadProgress();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_precachedAssets) return;
    _precachedAssets = true;
    for (final path in const [
      'assets/images/moonlit/garden.png',
      'assets/images/moonlit/tsukibina-atlas.png',
      'assets/images/journey/neon-backplate.png',
      'assets/images/journey/abyss-backplate.png',
      'assets/images/journey/neon-sentinel.png',
      'assets/images/journey/abyss-guardian.png',
    ]) {
      precacheImage(AssetImage(path), context).catchError((_) {});
    }
  }

  Future<void> _loadProgress() async {
    final progress = await PinballProgress.load();
    if (mounted) setState(() => _progress = progress);
  }

  int _countWorldStars(PinballProgress progress, PinballWorld world) {
    var total = 0;
    for (var i = 0; i < pinballStages.length; i++) {
      if (pinballStages[i].world == world) {
        total += progress.findStageStars(i, _difficulty);
      }
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    final progress = _progress;
    final theme = WorldVisualTheme.of(_world);
    return Scaffold(
      key: const ValueKey('journey-home'),
      backgroundColor: theme.surfaceDeep,
      body: progress == null
          ? const Center(child: CircularProgressIndicator())
          : ListenableBuilder(
              listenable: progress,
              builder: (context, _) => _buildHome(context, progress, theme),
            ),
      bottomNavigationBar: progress == null
          ? null
          : _buildLaunchDock(progress, theme),
    );
  }

  Widget _buildLaunchDock(PinballProgress progress, WorldVisualTheme theme) {
    final ctaLabel = _mode == PinballMode.stage
        ? '${pinballStages[_stageIndex].number} 스테이지 시작'
        : '${_world.label} 아케이드 시작';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.surfaceDeep.withValues(alpha: 0.96),
        border: Border(
          top: BorderSide(color: theme.trimColor.withValues(alpha: 0.42)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  key: const ValueKey('journey-start'),
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _startRun(progress),
                  child: Ink(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 15,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: PinballStyle.ctaGradientColors,
                      ),
                      border: Border.all(
                        color: PinballStyle.ctaBorder,
                        width: 1.15,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: PinballStyle.ctaShadow,
                          blurRadius: 12,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const DiamondOrnament(
                          color: PinballStyle.ctaForeground,
                          borderColor: Color(0xFF423A58),
                          size: 6,
                        ),
                        const SizedBox(width: 10),
                        const ArcadePlayIcon(
                          color: PinballStyle.ctaForeground,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            ctaLabel,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: PinballStyle.ctaForeground,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        const DiamondOrnament(
                          color: PinballStyle.ctaForeground,
                          borderColor: Color(0xFF423A58),
                          size: 6,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHome(
    BuildContext context,
    PinballProgress progress,
    WorldVisualTheme theme,
  ) {
    final stage = pinballStages[_stageIndex];
    final worldStars = _countWorldStars(progress, _world);
    return Stack(
      fit: StackFit.expand,
      children: [
        // Full-bleed illustrated world backplate framed behind the lobby.
        Positioned.fill(
          child: IgnorePointer(
            child: Image.asset(
              _backplatePath(_world),
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              gaplessPlayback: true,
              filterQuality: FilterQuality.medium,
              errorBuilder: (_, _, _) => ColoredBox(color: theme.surfaceDeep),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    theme.surfaceDeep.withValues(alpha: 0.8),
                    theme.surfaceDeep.withValues(alpha: 0.72),
                    theme.surfaceDeep.withValues(alpha: 0.94),
                  ],
                  stops: const [0, 0.45, 1],
                ),
              ),
            ),
          ),
        ),
        SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildTopHeader(theme),
                    const SizedBox(height: 14),
                    _WorldHeroBanner(
                      world: _world,
                      mode: _mode,
                      theme: theme,
                      stars: worldStars,
                      bestArcadeScore: progress.findBestArcadeScore(
                        _world,
                        _difficulty,
                      ),
                    ),
                    const SizedBox(height: 14),
                    _buildModeSwitch(theme),
                    const SizedBox(height: 16),
                    _SectionHeading(
                      title: '세 개의 세계',
                      trailing: _mode == PinballMode.stage
                          ? '별 $worldStars / 9'
                          : '${_difficulty.label} 기록',
                      accent: theme.trimColor,
                    ),
                    const SizedBox(height: 8),
                    _buildWorldSelector(progress, theme),
                    const SizedBox(height: 16),
                    _SectionHeading(
                      title: '난이도',
                      trailing: _difficulty.label,
                      accent: theme.trimColor,
                    ),
                    const SizedBox(height: 8),
                    _buildDifficultySelector(theme),
                    const SizedBox(height: 8),
                    _buildDifficultySummaryStrip(theme),
                    const SizedBox(height: 16),
                    if (_mode == PinballMode.stage) ...[
                      _SectionHeading(
                        title: '스테이지 선택',
                        trailing: '${stage.number} 선택됨',
                        accent: theme.trimColor,
                      ),
                      const SizedBox(height: 8),
                      for (var i = 0; i < pinballStages.length; i++)
                        if (pinballStages[i].world == _world)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _StageCard(
                              index: i,
                              selected: _stageIndex == i,
                              unlocked: progress.isStageUnlocked(i),
                              stars: progress.findStageStars(i, _difficulty),
                              best: progress.findBestStageScore(i, _difficulty),
                              onTap: () => setState(() => _stageIndex = i),
                            ),
                          ),
                      _MissionBriefBar(
                        title: '${stage.number} · ${stage.title}',
                        body: stage.hint,
                        theme: theme,
                      ),
                    ] else
                      _ArcadeRecordPlinth(
                        world: _world,
                        difficulty: _difficulty,
                        bestScore: progress.findBestArcadeScore(
                          _world,
                          _difficulty,
                        ),
                        bestCombo: progress.findBestArcadeCombo(
                          _world,
                          _difficulty,
                        ),
                        theme: theme,
                      ),
                    const SizedBox(height: 12),
                    _buildControlsAccordion(theme),
                    if (progress.storageError != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xCC2A111C),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: PinballStyle.coral.withValues(alpha: 0.6),
                          ),
                        ),
                        child: Text(
                          progress.storageError!,
                          style: const TextStyle(
                            color: PinballStyle.coral,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTopHeader(WorldVisualTheme theme) {
    return Row(
      children: [
        const CrescentMark(size: 28),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'MON PINBALL',
                style: TextStyle(
                  fontFamily: 'Rajdhani',
                  fontSize: 26,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 3.4,
                  height: 1.05,
                  color: PinballStyle.text,
                ),
              ),
              Text(
                '달빛을 넘어, 한 판 더.',
                style: TextStyle(
                  color: theme.highlight.withValues(alpha: 0.9),
                  fontSize: 11.5,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildModeSwitch(WorldVisualTheme theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: theme.surface.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: theme.trimColor.withValues(alpha: 0.45)),
          ),
          child: Row(
            children: [
              for (final mode in PinballMode.values)
                Expanded(
                  child: _ArcadeSegmentButton(
                    key: ValueKey('mode-${mode.name}'),
                    selected: _mode == mode,
                    accent: theme.accent,
                    leading: mode == PinballMode.stage
                        ? ArcadeSparkIcon(
                            color: _mode == mode
                                ? theme.accent
                                : PinballStyle.muted,
                            size: 14,
                          )
                        : DiamondOrnament(
                            color: _mode == mode
                                ? theme.accent
                                : PinballStyle.muted,
                            borderColor: theme.surfaceDeep,
                            size: 7,
                          ),
                    label: mode == PinballMode.stage
                        ? '스테이지 · 여정'
                        : '아케이드 · 기록',
                    onTap: () => setState(() => _mode = mode),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            _mode == PinballMode.stage
                ? '목표를 달성해 다음 스테이지와 새로운 세계를 여세요.'
                : '열린 세계에서 한 판을 오래 이어가세요. 보스를 쓰러뜨리면 다시 등장합니다.',
            style: const TextStyle(
              color: PinballStyle.muted,
              height: 1.5,
              fontSize: 11.5,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWorldSelector(
    PinballProgress progress,
    WorldVisualTheme activeTheme,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compactRow =
            constraints.maxWidth >= 310 &&
            MediaQuery.textScalerOf(context).scale(14) <= 20;
        final cards = [
          for (final world in PinballWorld.values)
            _WorldSelectorCard(
              world: world,
              selected: _world == world,
              unlocked: progress.isWorldUnlocked(world),
              stars: _countWorldStars(progress, world),
              onTap: progress.isWorldUnlocked(world)
                  ? () => setState(() {
                      _world = world;
                      _stageIndex = pinballStages.indexWhere(
                        (candidate) => candidate.world == world,
                      );
                    })
                  : null,
            ),
        ];
        if (compactRow) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(child: cards[i]),
              ],
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < cards.length; i++)
              Padding(
                padding: EdgeInsets.only(bottom: i == cards.length - 1 ? 0 : 8),
                child: cards[i],
              ),
          ],
        );
      },
    );
  }

  Widget _buildDifficultySelector(WorldVisualTheme theme) {
    Widget buildButton(PinballDifficulty difficulty) => _ArcadeSegmentButton(
      key: ValueKey('difficulty-${difficulty.name}'),
      selected: _difficulty == difficulty,
      accent: switch (difficulty) {
        PinballDifficulty.easy => PinballStyle.cyan,
        PinballDifficulty.normal => theme.accent,
        PinballDifficulty.hard => PinballStyle.coral,
        PinballDifficulty.lunatic => PinballStyle.lunatic,
      },
      label: difficulty.label,
      compact: true,
      onTap: () => setState(() => _difficulty = difficulty),
    );

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: theme.surface.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: theme.border.withValues(alpha: 0.8)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final singleRow =
              constraints.maxWidth >= 300 &&
              MediaQuery.textScalerOf(context).scale(14) <= 19;
          if (singleRow) {
            return Row(
              children: [
                for (final difficulty in PinballDifficulty.values)
                  Expanded(child: buildButton(difficulty)),
              ],
            );
          }
          return Column(
            children: [
              Row(
                children: [
                  Expanded(child: buildButton(PinballDifficulty.easy)),
                  Expanded(child: buildButton(PinballDifficulty.normal)),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(child: buildButton(PinballDifficulty.hard)),
                  Expanded(child: buildButton(PinballDifficulty.lunatic)),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildDifficultySummaryStrip(WorldVisualTheme theme) {
    final exposureValue = _difficulty.exposureSeconds * _world.exposureScale;
    final exposure = exposureValue == exposureValue.roundToDouble()
        ? exposureValue.toStringAsFixed(0)
        : exposureValue.toStringAsFixed(1);
    final accent = _difficulty == PinballDifficulty.lunatic
        ? PinballStyle.lunatic
        : theme.accent;
    final hazardTag = !_difficulty.hasDanmaku
        ? _difficulty.danmakuLabel
        : switch (_world) {
            PinballWorld.garden => '${_difficulty.danmakuLabel} · 동심원 꽃잎',
            PinballWorld.neon => '${_difficulty.danmakuLabel} · 투명탄·드론',
            PinballWorld.abyss => '${_difficulty.danmakuLabel} · 대조류·알 산란',
          };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: theme.surfaceDeep.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: _difficulty == PinballDifficulty.lunatic
              ? accent.withValues(alpha: 0.65)
              : theme.border.withValues(alpha: 0.55),
        ),
      ),
      child: Row(
        children: [
          DiamondOrnament(
            color: accent,
            borderColor: theme.surfaceDeep,
            size: 6,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '공 ${_difficulty.balls}개 · 방패 ${_difficulty.shieldHits + _world.shieldBonus}회 · '
              '약점 노출 $exposure초 · $hazardTag',
              key: const ValueKey('journey-difficulty-summary'),
              style: const TextStyle(
                fontSize: 11.5,
                height: 1.45,
                color: PinballStyle.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlsAccordion(WorldVisualTheme theme) {
    return Material(
      color: theme.surface.withValues(alpha: 0.84),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => _guideExpanded = !_guideExpanded),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: theme.border.withValues(alpha: 0.6)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.touch_app_outlined,
                    color: theme.trimColor,
                    size: 17,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '조작 및 별점 규칙',
                      style: TextStyle(
                        color: theme.trimColor,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(
                    _guideExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: PinballStyle.muted,
                    size: 20,
                  ),
                ],
              ),
              if (_guideExpanded) ...[
                const SizedBox(height: 10),
                const Text(
                  '· 오른쪽 발사대를 아래로 당겼다 놓아 발사\n'
                  '· 화면 왼쪽 / 오른쪽 터치로 각 플리퍼 조작 (키보드 A·D / Space / W 흔들기)\n'
                  '· 좌우 보석·하단 타깃으로 방어막을 열고 약점을 공략\n'
                  '· 클리어 별: 공 손실 0개 ★★★ · 1개 ★★ · 2개 이상 ★',
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.75,
                    color: PinballStyle.muted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _startRun(PinballProgress progress) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => JourneyPlayScreen(
          progress: progress,
          configuration: RunConfiguration(
            mode: _mode,
            difficulty: _difficulty,
            world: _world,
            stageIndex: _stageIndex,
          ),
        ),
      ),
    );
    if (mounted) setState(() {});
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.title,
    required this.trailing,
    required this.accent,
  });

  final String title;
  final String trailing;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        DiamondOrnament(color: accent, size: 6),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: PinballStyle.text,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            height: 1,
            color: accent.withValues(alpha: 0.25),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          trailing,
          style: TextStyle(
            fontFamily: 'Rajdhani',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: accent,
            letterSpacing: 1,
          ),
        ),
      ],
    );
  }
}

class _ArcadeSegmentButton extends StatelessWidget {
  const _ArcadeSegmentButton({
    required this.selected,
    required this.accent,
    required this.label,
    required this.onTap,
    this.leading,
    this.compact = false,
    super.key,
  });

  final bool selected;
  final Color accent;
  final String label;
  final VoidCallback onTap;
  final Widget? leading;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 6 : 10,
              vertical: compact ? 8 : 10,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              color: selected
                  ? accent.withValues(alpha: 0.18)
                  : Colors.transparent,
              border: Border.all(
                color: selected ? accent : Colors.transparent,
                width: 1.1,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (leading != null) ...[
                  leading!,
                  const SizedBox(width: 7),
                ],
                Flexible(
                  child: compact
                      ? FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            label,
                            maxLines: 1,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Rajdhani',
                              fontSize: 13.5,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              letterSpacing: 1.1,
                              color: selected
                                  ? PinballStyle.text
                                  : PinballStyle.muted,
                            ),
                          ),
                        )
                      : Text(
                          label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            letterSpacing: 0.2,
                            color: selected
                                ? PinballStyle.text
                                : PinballStyle.muted,
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WorldHeroBanner extends StatelessWidget {
  const _WorldHeroBanner({
    required this.world,
    required this.mode,
    required this.theme,
    required this.stars,
    required this.bestArcadeScore,
  });

  final PinballWorld world;
  final PinballMode mode;
  final WorldVisualTheme theme;
  final int stars;
  final int bestArcadeScore;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: theme.surface,
        border: Border.all(
          color: theme.trimColor.withValues(alpha: 0.72),
          width: 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: theme.accent.withValues(alpha: 0.16),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: Image.asset(
                _backplatePath(world),
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                gaplessPlayback: true,
                filterQuality: FilterQuality.medium,
                errorBuilder: (_, _, _) => ColoredBox(color: theme.surface),
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      theme.surfaceDeep.withValues(alpha: 0.94),
                      theme.surfaceDeep.withValues(alpha: 0.8),
                      theme.surfaceDeep.withValues(alpha: 0.2),
                    ],
                    stops: const [0, 0.58, 1],
                  ),
                ),
              ),
            ),
          ),
          // Guardian artwork showcased on the right flank of the marquee.
          Positioned(
            right: -12,
            top: 6,
            bottom: 6,
            width: 154,
            child: IgnorePointer(child: _WorldBossArtwork(world: world)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 15, 148, 15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    WorldEmblem(world: world, size: 15),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        theme.subtitleEn,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Rajdhani',
                          color: theme.accent,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.6,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  world.label,
                  style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    color: PinballStyle.text,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  world.bossName,
                  style: TextStyle(
                    fontSize: 11,
                    color: theme.highlight,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  world.tagline,
                  style: const TextStyle(
                    color: PinballStyle.muted,
                    fontSize: 11.5,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: theme.surfaceDeep.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: theme.trimColor.withValues(alpha: 0.55),
                    ),
                  ),
                  child: Text(
                    mode == PinballMode.stage
                        ? '획득 별 $stars / 9'
                        : bestArcadeScore == 0
                        ? '첫 아케이드 기록에 도전하세요'
                        : '보스 연속 격파 · 최고 기록 갱신',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: theme.trimColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Renders each world's real illustrated guardian in the home hero card.
class _WorldBossArtwork extends StatelessWidget {
  const _WorldBossArtwork({required this.world});

  final PinballWorld world;

  @override
  Widget build(BuildContext context) {
    return switch (world) {
      PinballWorld.garden => const _TsukibinaPortrait(),
      PinballWorld.neon => Image.asset(
        'assets/images/journey/neon-sentinel.png',
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      ),
      PinballWorld.abyss => Image.asset(
        'assets/images/journey/abyss-guardian.png',
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      ),
    };
  }
}

class _TsukibinaPortrait extends StatefulWidget {
  const _TsukibinaPortrait();

  @override
  State<_TsukibinaPortrait> createState() => _TsukibinaPortraitState();
}

class _TsukibinaPortraitState extends State<_TsukibinaPortrait> {
  static const _provider = AssetImage('assets/images/moonlit/tsukibina-atlas.png');
  ImageStream? _stream;
  ImageStreamListener? _listener;
  ImageInfo? _imageInfo;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_stream != null) return;
    final stream = _provider.resolve(createLocalImageConfiguration(context));
    _stream = stream;
    _listener = ImageStreamListener(
      _handleImageFrame,
      onError: (_, _) {},
    );
    stream.addListener(_listener!);
  }

  void _handleImageFrame(ImageInfo info, bool synchronousCall) {
    final previous = _imageInfo;
    _imageInfo = info;
    if (previous != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
    }
    if (!synchronousCall && mounted) setState(() {});
  }

  @override
  void dispose() {
    if (_stream != null && _listener != null) {
      _stream!.removeListener(_listener!);
    }
    _imageInfo?.dispose();
    _imageInfo = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final atlas = _imageInfo?.image;
    if (atlas == null) return const SizedBox.shrink();
    return CustomPaint(painter: _TsukibinaPortraitPainter(atlas));
  }
}

class _TsukibinaPortraitPainter extends CustomPainter {
  const _TsukibinaPortraitPainter(this.atlas);

  final ui.Image atlas;

  @override
  void paint(Canvas canvas, Size size) {
    MoonlitBoss.paintPortrait(canvas, size, atlas);
  }

  @override
  bool shouldRepaint(_TsukibinaPortraitPainter oldDelegate) =>
      atlas != oldDelegate.atlas;
}

class _WorldSelectorCard extends StatelessWidget {
  const _WorldSelectorCard({
    required this.world,
    required this.selected,
    required this.unlocked,
    required this.stars,
    required this.onTap,
  });

  final PinballWorld world;
  final bool selected;
  final bool unlocked;
  final int stars;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = WorldVisualTheme.of(world);
    return Semantics(
      button: true,
      selected: selected,
      enabled: unlocked,
      child: Tooltip(
        message: unlocked
            ? world.tagline
            : '앞 세계의 마지막 스테이지를 클리어하면 열립니다.',
        child: Material(
          color: selected
              ? theme.accent.withValues(alpha: 0.16)
              : theme.surface.withValues(alpha: unlocked ? 0.88 : 0.52),
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            key: ValueKey('world-${world.name}'),
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: selected
                      ? theme.accent
                      : unlocked
                      ? theme.border.withValues(alpha: 0.8)
                      : PinballStyle.line.withValues(alpha: 0.35),
                  width: selected ? 1.4 : 1,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  WorldEmblem(world: world, size: 22, locked: !unlocked),
                  const SizedBox(height: 6),
                  Text(
                    world.label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: unlocked
                          ? PinballStyle.text
                          : PinballStyle.muted.withValues(alpha: 0.65),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    unlocked ? '★ $stars/9' : '잠금',
                    style: TextStyle(
                      fontSize: 10,
                      color: unlocked
                          ? theme.trimColor
                          : PinballStyle.muted.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StageCard extends StatelessWidget {
  const _StageCard({
    required this.index,
    required this.selected,
    required this.unlocked,
    required this.stars,
    required this.best,
    required this.onTap,
  });

  final int index;
  final bool selected;
  final bool unlocked;
  final int stars;
  final int best;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final stage = pinballStages[index];
    final theme = WorldVisualTheme.of(stage.world);
    final isBoss = stage.goal == StageGoal.boss;
    return Semantics(
      button: true,
      selected: selected,
      enabled: unlocked,
      child: Material(
        color: selected
            ? theme.accent.withValues(alpha: 0.16)
            : theme.surface.withValues(alpha: unlocked ? 0.9 : 0.58),
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          key: ValueKey('stage-$index'),
          borderRadius: BorderRadius.circular(13),
          onTap: unlocked ? onTap : null,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: selected
                    ? theme.accent
                    : unlocked
                    ? theme.border.withValues(alpha: 0.78)
                    : PinballStyle.line.withValues(alpha: 0.35),
                width: selected ? 1.4 : 1,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Stage number medallion.
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: !unlocked
                        ? theme.surfaceDeep.withValues(alpha: 0.8)
                        : selected
                        ? theme.accent
                        : theme.surfaceDeep.withValues(alpha: 0.9),
                    border: Border.all(
                      color: !unlocked
                          ? PinballStyle.line.withValues(alpha: 0.4)
                          : isBoss
                          ? PinballStyle.gold
                          : theme.trimColor.withValues(alpha: 0.65),
                    ),
                  ),
                  child: !unlocked
                      ? const Icon(
                          Icons.lock_outline_rounded,
                          color: PinballStyle.muted,
                          size: 19,
                        )
                      : Text(
                          stage.number,
                          style: TextStyle(
                            fontFamily: 'Rajdhani',
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: selected
                                ? const Color(0xFF111528)
                                : isBoss
                                ? PinballStyle.gold
                                : PinballStyle.text,
                          ),
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            stage.title,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              height: 1.35,
                              color: unlocked
                                  ? PinballStyle.text
                                  : PinballStyle.muted.withValues(alpha: 0.7),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: isBoss
                                  ? PinballStyle.gold.withValues(alpha: 0.16)
                                  : theme.surfaceDeep.withValues(alpha: 0.75),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: isBoss
                                    ? PinballStyle.gold.withValues(alpha: 0.5)
                                    : theme.border.withValues(alpha: 0.6),
                              ),
                            ),
                            child: Text(
                              _stageGoalBadge(stage),
                              style: TextStyle(
                                fontSize: 10,
                                color: isBoss
                                    ? PinballStyle.gold
                                    : theme.highlight,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      if (unlocked)
                        Wrap(
                          spacing: 12,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            StarRankRow(stars: stars, size: 15, spacing: 3),
                            Text(
                              best == 0
                                  ? '첫 기록을 남겨보세요'
                                  : '최고 ${_formatScore(best)}점',
                              style: const TextStyle(
                                color: PinballStyle.muted,
                                fontSize: 11,
                                height: 1.4,
                              ),
                            ),
                          ],
                        )
                      else
                        const Text(
                          '이전 스테이지 클리어 후 열림',
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.4,
                            color: PinballStyle.muted,
                          ),
                        ),
                    ],
                  ),
                ),
                if (selected && unlocked) ...[
                  const SizedBox(width: 8),
                  ArcadePlayIcon(color: theme.accent, size: 14),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MissionBriefBar extends StatelessWidget {
  const _MissionBriefBar({
    required this.title,
    required this.body,
    required this.theme,
  });

  final String title;
  final String body;
  final WorldVisualTheme theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: theme.surfaceDeep.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.trimColor.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(Icons.flag_rounded, color: theme.accent, size: 17),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: theme.accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: const TextStyle(
                    fontSize: 11.5,
                    height: 1.6,
                    color: PinballStyle.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ArcadeRecordPlinth extends StatelessWidget {
  const _ArcadeRecordPlinth({
    required this.world,
    required this.difficulty,
    required this.bestScore,
    required this.bestCombo,
    required this.theme,
  });

  final PinballWorld world;
  final PinballDifficulty difficulty;
  final int bestScore;
  final int bestCombo;
  final WorldVisualTheme theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.surface.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.trimColor.withValues(alpha: 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              DiamondOrnament(color: theme.trimColor, size: 6),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  '${world.label} · ${difficulty.label} 최고 기록',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: theme.accent,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              DiamondOrnament(color: theme.trimColor, size: 6),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 30,
            child: DotMatrixScore(
              score: bestScore,
              onColor: theme.scoreOn,
              glowColor: theme.scoreGlow,
              offColor: theme.scoreOff,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '${_formatScore(bestScore)}점  ·  최고 $bestCombo 콤보',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: theme.trimColor,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            '난이도별로 기록됩니다. 공을 모두 잃으면 한 판이 끝납니다.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              height: 1.6,
              color: PinballStyle.muted,
            ),
          ),
        ],
      ),
    );
  }
}

/// The existing table and touch controls stay mounted through pause and results.
class JourneyPlayScreen extends StatefulWidget {
  const JourneyPlayScreen({
    required this.configuration,
    required this.progress,
    super.key,
  });

  final RunConfiguration configuration;
  final PinballProgress progress;

  @override
  State<JourneyPlayScreen> createState() => _JourneyPlayScreenState();
}

class _JourneyPlayScreenState extends State<JourneyPlayScreen>
    with WidgetsBindingObserver {
  late final _game = MonPinballGame(
    configuration: widget.configuration,
    progress: widget.progress,
  );
  bool _paused = false;
  bool _allowExit = false;
  bool _wasResultOverlayVisible = false;
  bool _resultTapLocked = false;
  Timer? _resultTapLockTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _game.hud.addListener(_syncResultOverlayGuard);
  }

  @override
  void dispose() {
    _resultTapLockTimer?.cancel();
    _game.hud.removeListener(_syncResultOverlayGuard);
    WidgetsBinding.instance.removeObserver(this);
    _game.pauseEngine();
    super.dispose();
  }

  void _syncResultOverlayGuard() {
    final resultVisible = _game.stageCleared || _game.hud.value.gameOver;
    if (resultVisible && !_wasResultOverlayVisible) {
      _wasResultOverlayVisible = true;
      if (_game.hasRecentPlayfieldTouch) {
        _resultTapLockTimer?.cancel();
        if (mounted) setState(() => _resultTapLocked = true);
        _resultTapLockTimer = Timer(const Duration(milliseconds: 550), () {
          if (mounted) setState(() => _resultTapLocked = false);
        });
      }
    } else if (!resultVisible && _wasResultOverlayVisible) {
      _wasResultOverlayVisible = false;
      _resultTapLockTimer?.cancel();
      if (_resultTapLocked && mounted) {
        setState(() => _resultTapLocked = false);
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed &&
        !_paused &&
        !_game.stageCleared &&
        !_game.hud.value.gameOver) {
      _pauseRun();
    }
  }

  void _pauseRun() {
    _game.cancelAllInput();
    _game.pauseEngine();
    if (mounted) setState(() => _paused = true);
  }

  void _resumeRun() {
    setState(() => _paused = false);
    _game.resumeEngine();
  }

  void _retryRun() {
    _game.restartGame();
    _resumeRun();
  }

  void _leaveRun() {
    _game.cancelAllInput();
    _game.pauseEngine();
    setState(() => _allowExit = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  String _describeBossCue(BossEncounter boss) => switch (boss.shieldState) {
    BossShieldState.shielded =>
      '방패 ${boss.shieldCharge}/${boss.requiredShieldHits} · 좌우 보석·하단 타깃을 노리세요',
    BossShieldState.exposed =>
      '약점 노출 ${boss.exposureRemaining.toStringAsFixed(1)}초 · 상단 보스를 노리세요',
    BossShieldState.attacking =>
      boss.sealsLeftLane && boss.sealsRightLane
          ? '양쪽 레인 봉쇄 · 중앙 길을 노리세요'
          : boss.sealsRightLane
          ? '오른쪽 레인 봉쇄 · 왼쪽 경로를 노리세요'
          : boss.sealsLeftLane
          ? '왼쪽 레인 봉쇄 · 오른쪽 경로를 노리세요'
          : boss.warnsLeftLane && boss.warnsRightLane
          ? '촉수 예고 · 중앙 길로 이동하세요'
          : boss.warnsRightLane
          ? '오른쪽 조준 · 반대편을 노리세요'
          : boss.warnsLeftLane
          ? '왼쪽 조준 · 반대편을 노리세요'
          : '공격 예고 · 공을 살려두세요',
    BossShieldState.defeated => '보스 격파! +50,000점',
  };

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _allowExit,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop &&
          !_paused &&
          !_game.stageCleared &&
          !_game.hud.value.gameOver) {
        _pauseRun();
      }
    },
    child: PinballScreen(
      gameFactory: () => _game,
      dashboardBuilder: (game, wide) => _buildDashboard(context, wide),
      overlayBuilder: (context, game) => ValueListenableBuilder(
        valueListenable: game.hud,
        builder: (context, snapshot, _) {
          if (_paused || game.stageCleared || snapshot.gameOver) {
            return _buildRunOverlay(context, snapshot);
          }
          return const SizedBox.shrink();
        },
      ),
    ),
  );

  Color _selectCueColor(BossEncounter boss, WorldVisualTheme theme) =>
      boss.visible
      ? switch (boss.shieldState) {
          BossShieldState.exposed => PinballStyle.gold,
          BossShieldState.attacking => PinballStyle.coral,
          BossShieldState.defeated => PinballStyle.gold,
          BossShieldState.shielded => PinballStyle.muted,
        }
      : (_game.gateArmed ? theme.accent : PinballStyle.muted);

  static double _measureTextWidth(
    BuildContext context,
    String text,
    TextStyle style,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  Widget _buildDashboard(
    BuildContext context,
    bool wide,
  ) => ValueListenableBuilder(
    valueListenable: _game.hud,
    builder: (context, snapshot, _) {
      final configuration = _game.configuration!;
      final world = _game.currentWorld;
      final theme = WorldVisualTheme.of(world);
      return wide
          ? _buildWideSidebar(configuration, snapshot, world, theme)
          : _buildPortraitHeader(context, configuration, snapshot, world, theme);
    },
  );

  Widget _buildPortraitHeader(
    BuildContext context,
    RunConfiguration configuration,
    PinballSnapshot snapshot,
    PinballWorld world,
    WorldVisualTheme theme,
  ) {
    final arcade = configuration.mode == PinballMode.arcade;
    final boss = _game.boss;
    final ballSave = _game.ballSaveRemaining > 0;
    final title = arcade
        ? '${world.label} · 아케이드'
        : '${configuration.stage.number} ${configuration.stage.title}';
    final bossRemaining = snapshot.bossMaxHealth > 0
        ? (snapshot.bossHealth / snapshot.bossMaxHealth).clamp(0.0, 1.0)
        : 0.0;
    final cueText = boss.visible
        ? _describeBossCue(boss)
        : _game.missionDescription;
    final cueColor = _selectCueColor(boss, theme);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Row 1: World emblem + title | LED DotMatrix score | Pause control
        Row(
          children: [
            WorldEmblem(world: world, size: 22),
            const SizedBox(width: 7),
            Flexible(
              flex: 6,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: PinballStyle.text,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                      ),
                    ),
                    Text(
                      arcade
                          ? '${configuration.difficulty.label} · 격파 ${_game.arcadeBossesDefeated}'
                          : '${world.label} · ${configuration.difficulty.label}',
                      style: TextStyle(
                        color: theme.highlight.withValues(alpha: 0.9),
                        fontSize: 9.5,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              width: 1,
              height: 28,
              margin: const EdgeInsets.symmetric(horizontal: 7),
              color: theme.border,
            ),
            Expanded(
              flex: 5,
              child: SizedBox(
                height: 21,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: DotMatrixScore(
                    score: snapshot.score,
                    onColor: theme.scoreOn,
                    glowColor: theme.scoreGlow,
                    offColor: theme.scoreOff,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 3),
            _ArcadePauseButton(theme: theme, onPressed: _pauseRun),
          ],
        ),
        const SizedBox(height: 5),
        // Row 2: Pinball lives | Fixed-height status or Ball Save pill | Combo ring
        Row(
          children: [
            Semantics(
              label: '남은 공 ${snapshot.lives}',
              excludeSemantics: true,
              child: LivesIndicator(
                lives: snapshot.lives,
                capacity: configuration.difficulty.balls,
                size: configuration.difficulty.balls > 3 ? 11.5 : 13.5,
                emptyColor: theme.border,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ballSave
                  ? Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: PinballStyle.cyan.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: PinballStyle.cyan.withValues(alpha: 0.7),
                          ),
                        ),
                        child: Text(
                          '볼 세이브 ${_game.ballSaveRemaining.toStringAsFixed(1)}초',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 9.5,
                            height: 1.2,
                            color: PinballStyle.cyan,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    )
                  : Text(
                      snapshot.status,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        height: 1.25,
                        color: snapshot.gameOver
                            ? PinballStyle.coral
                            : PinballStyle.muted,
                      ),
                    ),
            ),
            const SizedBox(width: 8),
            ComboRingBadge(
              combo: snapshot.combo,
              ringColor: theme.comboRing,
              fillColor: theme.comboFill,
              textColor: theme.comboText,
              label: boss.defeated && !arcade ? '격파' : 'COMBO',
              labelColor: boss.defeated && !arcade
                  ? PinballStyle.gold
                  : PinballStyle.muted,
              compact: true,
            ),
          ],
        ),
        const SizedBox(height: 5),
        // Row 3: Boss health bar (consistent remaining HP) or mission progress
        if (boss.visible) ...[
          _buildPortraitBossRow(
            context: context,
            world: world,
            theme: theme,
            boss: boss,
            snapshot: snapshot,
            bossRemaining: bossRemaining,
          ),
        ] else ...[
          Row(
            children: [
              DiamondOrnament(color: theme.accent, size: 6),
              const SizedBox(width: 6),
              Expanded(
                child: Semantics(
                  label: '스테이지 진행',
                  child: HealthBar(
                    value: _game.missionProgress,
                    startColor: theme.progressStart,
                    endColor: theme.progressEnd,
                    borderColor: theme.trimColor,
                    height: 9,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '${(_game.missionProgress * 100).round()}%',
                style: TextStyle(
                  fontFamily: 'Rajdhani',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: theme.accent,
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 2),
        Text(
          cueText,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10,
            height: 1.3,
            color: cueColor,
          ),
        ),
      ],
    );
  }

  Widget _buildPortraitBossRow({
    required BuildContext context,
    required PinballWorld world,
    required WorldVisualTheme theme,
    required BossEncounter boss,
    required PinballSnapshot snapshot,
    required double bossRemaining,
  }) {
    const minInlineBar = 96.0;
    const nameStyle = TextStyle(
      fontSize: 11.5,
      fontWeight: FontWeight.w600,
      color: PinballStyle.text,
    );
    final hpStyle = TextStyle(
      fontFamily: 'Rajdhani',
      fontSize: 11.5,
      fontWeight: FontWeight.w600,
      color: theme.trimColor,
    );
    final bossName = _shortBossName(world);
    final hpText = _formatScore(snapshot.bossHealth);
    final bar = Semantics(
      label: '보스 남은 체력 ${snapshot.bossHealth}',
      child: HealthBar(
        key: const ValueKey('journey-boss-health'),
        value: bossRemaining,
        defeated: snapshot.bossDefeated,
        startColor: theme.healthStart,
        endColor: theme.healthEnd,
        borderColor: theme.trimColor,
        height: 10,
      ),
    );
    final pips = ShieldPips(
      charged: boss.shieldCharge,
      total: boss.requiredShieldHits,
      exposed: boss.shieldState == BossShieldState.exposed,
      accent: theme.accent,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final pipsWidth = boss.requiredShieldHits > 0
            ? boss.requiredShieldHits * 7.0 +
                  (boss.requiredShieldHits - 1) * 4.0
            : 0.0;
        final fixed =
            36.0 +
            pipsWidth +
            _measureTextWidth(context, bossName, nameStyle) +
            _measureTextWidth(context, hpText, hpStyle);
        if (constraints.maxWidth - fixed >= minInlineBar) {
          return Row(
            children: [
              DiamondOrnament(color: theme.trimColor, size: 6),
              const SizedBox(width: 6),
              Text(bossName, style: nameStyle),
              const SizedBox(width: 6),
              pips,
              const SizedBox(width: 8),
              Expanded(child: bar),
              const SizedBox(width: 6),
              Text(hpText, style: hpStyle),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DiamondOrnament(color: theme.trimColor, size: 6),
                    const SizedBox(width: 6),
                    Text(bossName, style: nameStyle),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    pips,
                    const SizedBox(width: 6),
                    Text(hpText, style: hpStyle),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 4),
            bar,
          ],
        );
      },
    );
  }

  Widget _buildWideSidebar(
    RunConfiguration configuration,
    PinballSnapshot snapshot,
    PinballWorld world,
    WorldVisualTheme theme,
  ) {
    final arcade = configuration.mode == PinballMode.arcade;
    final boss = _game.boss;
    final bossRemaining = snapshot.bossMaxHealth > 0
        ? (snapshot.bossHealth / snapshot.bossMaxHealth).clamp(0.0, 1.0)
        : 0.0;
    final cueText = boss.visible
        ? _describeBossCue(boss)
        : _game.missionDescription;

    Widget buildPanel(Widget child) => Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.surface.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.border.withValues(alpha: 0.85)),
      ),
      child: child,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            WorldEmblem(world: world, size: 26),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    arcade
                        ? '${world.label} · 아케이드'
                        : '${configuration.stage.number} ${configuration.stage.title}',
                    style: TextStyle(
                      color: PinballStyle.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    arcade
                        ? '${configuration.difficulty.label} · 보스 ${_game.arcadeBossesDefeated}회 격파'
                        : '${world.label} · ${configuration.difficulty.label}',
                    style: TextStyle(
                      color: theme.highlight,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 3),
            _ArcadePauseButton(theme: theme, onPressed: _pauseRun),
          ],
        ),
        const SizedBox(height: 10),
        buildPanel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '점수',
                style: TextStyle(fontSize: 10, color: PinballStyle.muted),
              ),
              const SizedBox(height: 4),
              SizedBox(
                height: 30,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: DotMatrixScore(
                    score: snapshot.score,
                    onColor: theme.scoreOn,
                    glowColor: theme.scoreGlow,
                    offColor: theme.scoreOff,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        buildPanel(
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: [
              Semantics(
                label: '남은 공 ${snapshot.lives}',
                excludeSemantics: true,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      '공',
                      style: TextStyle(fontSize: 12, color: PinballStyle.muted),
                    ),
                    const SizedBox(width: 8),
                    LivesIndicator(
                      lives: snapshot.lives,
                      capacity: configuration.difficulty.balls,
                      size: 13.5,
                      emptyColor: theme.border,
                    ),
                  ],
                ),
              ),
              ComboRingBadge(
                combo: snapshot.combo,
                ringColor: theme.comboRing,
                fillColor: theme.comboFill,
                textColor: theme.comboText,
                label: boss.defeated && !arcade ? '격파' : 'COMBO',
                labelColor: boss.defeated && !arcade
                    ? PinballStyle.gold
                    : PinballStyle.muted,
                compact: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        buildPanel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (boss.visible) ...[
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        DiamondOrnament(color: theme.trimColor, size: 6),
                        const SizedBox(width: 6),
                        Text(
                          _shortBossName(world),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: PinballStyle.text,
                          ),
                        ),
                      ],
                    ),
                    ShieldPips(
                      charged: boss.shieldCharge,
                      total: boss.requiredShieldHits,
                      exposed: boss.shieldState == BossShieldState.exposed,
                      accent: theme.accent,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                HealthBar(
                  value: bossRemaining,
                  defeated: snapshot.bossDefeated,
                  startColor: theme.healthStart,
                  endColor: theme.healthEnd,
                  borderColor: theme.trimColor,
                  height: 11,
                ),
                const SizedBox(height: 6),
                Text(
                  '남은 체력 ${_formatScore(snapshot.bossHealth)} / ${_formatScore(snapshot.bossMaxHealth)}',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: theme.trimColor,
                  ),
                ),
              ] else ...[
                Row(
                  children: [
                    DiamondOrnament(color: theme.accent, size: 6),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        '스테이지 목표',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '${(_game.missionProgress * 100).round()}%',
                      style: TextStyle(
                        fontFamily: 'Rajdhani',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: theme.accent,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                HealthBar(
                  value: _game.missionProgress,
                  startColor: theme.progressStart,
                  endColor: theme.progressEnd,
                  borderColor: theme.trimColor,
                  height: 10,
                ),
              ],
              const SizedBox(height: 8),
              Text(
                cueText,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.5,
                  color: _selectCueColor(boss, theme),
                ),
              ),
              if (_game.ballSaveRemaining > 0) ...[
                const SizedBox(height: 6),
                Text(
                  '볼 세이브 ${_game.ballSaveRemaining.toStringAsFixed(1)}초 · 자동 복귀',
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: PinballStyle.cyan,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        buildPanel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.gamepad_outlined, color: theme.trimColor, size: 15),
                  const SizedBox(width: 6),
                  Text(
                    '조작 · 월드 장치',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: theme.trimColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              for (final item in const [
                ('A / ←', '왼쪽 플리퍼'),
                ('D / →', '오른쪽 플리퍼'),
                ('Space / ↓', '충전 · 발사'),
                ('W / ↑', '테이블 흔들기'),
                ('R', '다시 시작'),
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 82,
                        child: Text(
                          item.$1,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: theme.accent,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          item.$2,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: PinballStyle.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                _game.worldDeviceHint,
                style: const TextStyle(
                  fontSize: 11,
                  height: 1.55,
                  color: PinballStyle.muted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRunOverlay(BuildContext context, PinballSnapshot snapshot) {
    final configuration = _game.configuration!;
    final cleared = _game.stageCleared;
    final lastStage = configuration.stageIndex >= pinballStages.length - 1;
    final arcade = configuration.mode == PinballMode.arcade;
    final world = _game.currentWorld;
    final theme = WorldVisualTheme.of(world);
    // A failed stage saves nothing; stage records are written only on a clear.
    final recordNote = arcade
        ? '아케이드 기록에 반영했습니다.'
        : cleared
        ? '스테이지 기록에 반영했습니다.'
        : '스테이지 기록은 클리어할 때 저장됩니다.';

    return BlockSemantics(
      child: ColoredBox(
        color: const Color(0xE6050816),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: theme.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: theme.trimColor.withValues(alpha: 0.78),
                      width: 1.4,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: theme.accent.withValues(alpha: 0.2),
                        blurRadius: 18,
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Ornate emblem crest
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          DiamondOrnament(color: theme.trimColor, size: 6),
                          Container(
                            width: 34,
                            height: 1,
                            margin: const EdgeInsets.symmetric(horizontal: 10),
                            color: theme.trimColor.withValues(alpha: 0.45),
                          ),
                          Container(
                            width: 54,
                            height: 54,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: theme.surfaceDeep,
                              border: Border.all(
                                color: cleared
                                    ? PinballStyle.gold
                                    : theme.accent,
                                width: 1.5,
                              ),
                            ),
                            child: _paused
                                ? ArcadePauseIcon(
                                    color: theme.accent,
                                    size: 24,
                                  )
                                : cleared
                                ? const ArcadeSparkIcon(
                                    color: PinballStyle.gold,
                                    size: 28,
                                  )
                                : WorldEmblem(world: world, size: 28),
                          ),
                          Container(
                            width: 34,
                            height: 1,
                            margin: const EdgeInsets.symmetric(horizontal: 10),
                            color: theme.trimColor.withValues(alpha: 0.45),
                          ),
                          DiamondOrnament(color: theme.trimColor, size: 6),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        _paused
                            ? '잠시 쉬어가기'
                            : cleared
                            ? lastStage
                                  ? '세 세계의 여정 완료!'
                                  : '스테이지 클리어!'
                            : '멋진 한 판이었어요',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          height: 1.35,
                          color: PinballStyle.text,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (!_paused && cleared) ...[
                        Center(
                          child: StarRankRow(
                            stars: _game.stageStars,
                            size: 32,
                            spacing: 8,
                            semanticsLabel: '별 ${_game.stageStars}개 획득',
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (_paused)
                        Text(
                          '${configuration.difficulty.label} · 진행 중인 공은 그대로 기다립니다.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: PinballStyle.muted,
                            fontSize: 12,
                            height: 1.6,
                          ),
                        )
                      else ...[
                        // Two-column arcade stat plinth
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: theme.surfaceDeep.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: theme.border.withValues(alpha: 0.7),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  children: [
                                    const Text(
                                      '최종 점수',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: PinballStyle.muted,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        '${_formatScore(snapshot.score)}점',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontFamily: 'Rajdhani',
                                          fontSize: 20,
                                          fontWeight: FontWeight.w700,
                                          color: theme.scoreOn,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                width: 1,
                                height: 32,
                                color: theme.border.withValues(alpha: 0.6),
                              ),
                              Expanded(
                                child: Column(
                                  children: [
                                    const Text(
                                      '최고 콤보',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: PinballStyle.muted,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        '${_game.bestCombo} 콤보',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontFamily: 'Rajdhani',
                                          fontSize: 20,
                                          fontWeight: FontWeight.w700,
                                          color: theme.accent,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          recordNote,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: cleared || arcade
                                ? theme.trimColor
                                : PinballStyle.muted,
                            fontSize: 11.5,
                            height: 1.5,
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      if (_paused)
                        FilledButton.icon(
                          key: const ValueKey('overlay-primary-cta'),
                          style: FilledButton.styleFrom(
                            backgroundColor: PinballStyle.ctaPrimary,
                            foregroundColor: PinballStyle.ctaForeground,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: _resumeRun,
                          icon: const ArcadePlayIcon(
                            color: PinballStyle.ctaForeground,
                            size: 15,
                          ),
                          label: const Text(
                            '계속 플레이',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        )
                      else if (cleared)
                        FilledButton.icon(
                          key: const ValueKey('overlay-primary-cta'),
                          style: FilledButton.styleFrom(
                            backgroundColor: PinballStyle.ctaPrimary,
                            foregroundColor: PinballStyle.ctaForeground,
                            disabledBackgroundColor: PinballStyle.ctaPrimary
                                .withValues(alpha: 0.72),
                            disabledForegroundColor: PinballStyle.ctaForeground,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: _resultTapLocked
                              ? null
                              : (lastStage
                                    ? _leaveRun
                                    : () {
                                        _game.advanceStage();
                                        setState(() {});
                                        _game.resumeEngine();
                                      }),
                          icon: lastStage
                              ? const ArcadeSparkIcon(
                                  color: PinballStyle.ctaForeground,
                                  size: 16,
                                )
                              : const ArcadePlayIcon(
                                  color: PinballStyle.ctaForeground,
                                  size: 15,
                                ),
                          label: Text(
                            lastStage ? '여정으로 돌아가기' : '다음 스테이지',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        )
                      else
                        FilledButton.icon(
                          key: const ValueKey('overlay-primary-cta'),
                          style: FilledButton.styleFrom(
                            backgroundColor: PinballStyle.ctaPrimary,
                            foregroundColor: PinballStyle.ctaForeground,
                            disabledBackgroundColor: PinballStyle.ctaPrimary
                                .withValues(alpha: 0.72),
                            disabledForegroundColor: PinballStyle.ctaForeground,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: _resultTapLocked ? null : _retryRun,
                          icon: const Icon(Icons.replay_rounded),
                          label: const Text(
                            '다시 도전',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      if (_paused || cleared) ...[
                        const SizedBox(height: 8),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: PinballStyle.text,
                            side: BorderSide(
                              color: theme.trimColor.withValues(alpha: 0.65),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: (!_paused && _resultTapLocked)
                              ? null
                              : _retryRun,
                          child: const Text('처음부터 다시'),
                        ),
                      ],
                      if (_paused || !cleared || !lastStage) ...[
                        const SizedBox(height: 6),
                        TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: PinballStyle.muted,
                          ),
                          onPressed: (!_paused && _resultTapLocked)
                              ? null
                              : _leaveRun,
                          child: const Text('여정으로 돌아가기'),
                        ),
                      ],
                      if (_paused) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: theme.surfaceDeep.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: theme.border.withValues(alpha: 0.6),
                            ),
                          ),
                          child: Text(
                            _game.worldDeviceHint,
                            style: const TextStyle(
                              color: PinballStyle.muted,
                              fontSize: 11.5,
                              height: 1.55,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ArcadePauseButton extends StatelessWidget {
  const _ArcadePauseButton({required this.theme, required this.onPressed});

  final WorldVisualTheme theme;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '일시정지',
      excludeSemantics: true,
      child: Tooltip(
        message: '일시정지',
        excludeFromSemantics: true,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onPressed,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Center(
                child: Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: theme.surfaceDeep.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: theme.trimColor.withValues(alpha: 0.85),
                      width: 1.15,
                    ),
                  ),
                  child: const ArcadePauseIcon(
                    size: 18,
                    color: PinballStyle.text,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
