import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/match_insights.dart';
import '../../../domain/models.dart';
import '../../../theme/crease_theme.dart';
import '../../../widgets/crease_ui.dart';
import '../../../widgets/glass_surface.dart';
import 'scorecard_shared_widgets.dart';

/// Interactive Charts tab (Worm graph, Manhattan, Scoring breakdown) inside `ScorecardScreen`.
class ScorecardChartsTab extends StatefulWidget {
  const ScorecardChartsTab({
    super.key,
    required this.state,
    required this.innings,
    required this.hasBothInnings,
    required this.selectedInnings,
    required this.onSelectInnings,
    this.onChartScrubChanged,
  });

  final DerivedMatchState state;
  final DerivedInningsState innings;
  final bool hasBothInnings;
  final int selectedInnings;
  final ValueChanged<int> onSelectInnings;
  final ValueChanged<bool>? onChartScrubChanged;

  @override
  State<ScorecardChartsTab> createState() => _ScorecardChartsTabState();
}

class _ScorecardChartsTabState extends State<ScorecardChartsTab> {
  int? _selectedWormOver;
  double? _wormScrubFraction;
  int? _selectedManhattanIndex;
  int _activeChartPointers = 0;

  void _setChartPointerActive(bool active) {
    final prev = _activeChartPointers > 0;
    _activeChartPointers =
        (_activeChartPointers + (active ? 1 : -1)).clamp(0, 10);
    final next = _activeChartPointers > 0;
    if (prev != next) {
      widget.onChartScrubChanged?.call(next);
    }
  }

  @override
  void dispose() {
    if (_activeChartPointers > 0) {
      final cb = widget.onChartScrubChanged;
      _activeChartPointers = 0;
      if (cb != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => cb(false));
      }
    }
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ScorecardChartsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedInnings != widget.selectedInnings) {
      _selectedManhattanIndex = null;
    }
  }

  void _scrubWorm(
    double dx,
    double width,
    int maxOvers, {
    required bool isRtl,
    bool continuous = false,
  }) {
    if (maxOvers <= 0) return;
    const axisPad = 28.0;
    const edgePad = 6.0;
    final chartStart = isRtl ? edgePad : axisPad;
    final chartW = (width - axisPad - edgePad).clamp(1.0, double.infinity);
    final rawRel = ((dx - chartStart) / chartW).clamp(0.0, 1.0);
    final rel = isRtl ? (1.0 - rawRel) : rawRel;
    final over = (rel * maxOvers).round().clamp(1, maxOvers);
    final nextFraction = continuous ? rel : null;
    if (over != _selectedWormOver) {
      HapticFeedback.selectionClick();
      setState(() {
        _selectedWormOver = over;
        _wormScrubFraction = nextFraction;
      });
    } else if (nextFraction != _wormScrubFraction) {
      setState(() => _wormScrubFraction = nextFraction);
    }
  }

  void _scrubManhattan(
    double dx,
    double width,
    int count, {
    required bool isRtl,
    bool toggle = false,
  }) {
    if (count <= 0) return;
    const axisPad = 24.0;
    final chartStart = isRtl ? 0.0 : axisPad;
    final chartW = (width - axisPad).clamp(1.0, double.infinity);
    final rawRel = ((dx - chartStart) / chartW).clamp(0.0, 0.9999);
    final rel = isRtl ? (1.0 - rawRel).clamp(0.0, 0.9999) : rawRel;
    final idx = (rel * count).floor().clamp(0, count - 1);
    if (toggle && idx == _selectedManhattanIndex) {
      HapticFeedback.selectionClick();
      setState(() => _selectedManhattanIndex = null);
    } else if (idx != _selectedManhattanIndex) {
      HapticFeedback.selectionClick();
      setState(() => _selectedManhattanIndex = idx);
    }
  }

  ({int over, int cumulativeRuns, int wickets})? _pointForOver(
    List<({int over, int cumulativeRuns, int wickets})> pts,
    int over,
  ) {
    for (final p in pts) {
      if (p.over == over) return p;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final state = widget.state;
    final innings = widget.innings;
    final worm1 = MatchInsights.wormPoints(state.innings1);
    final worm2 = state.innings2 != null
        ? MatchInsights.wormPoints(state.innings2!)
        : const <({int over, int cumulativeRuns, int wickets})>[];
    final allWorm = [...worm1, ...worm2];
    final maxWormOvers = allWorm.fold<int>(0, (p, e) => e.over > p ? e.over : p);
    final activeWormOver = (_selectedWormOver != null &&
            _selectedWormOver! >= 1 &&
            _selectedWormOver! <= maxWormOvers)
        ? _selectedWormOver
        : null;

    final overs = innings.overs;
    final activeManhattanIdx = (_selectedManhattanIndex != null &&
            _selectedManhattanIndex! >= 0 &&
            _selectedManhattanIndex! < overs.length)
        ? _selectedManhattanIndex
        : null;

    final breakdown = MatchInsights.breakdown(innings);

    final pt1 = activeWormOver != null ? _pointForOver(worm1, activeWormOver) : null;
    final pt2 = activeWormOver != null ? _pointForOver(worm2, activeWormOver) : null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
      children: [
        // 1. Interactive Worm Graph
        const ScorecardSectionTitle('Worm graph (cumulative runs)'),
        GlassSurface(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Wrap(
                      spacing: 14,
                      runSpacing: 4,
                      children: [
                        if (worm1.isNotEmpty)
                          _LegendDot(
                            color: c.chartSecondary,
                            label: state.innings1.battingTeam,
                          ),
                        if (worm2.isNotEmpty && state.innings2 != null)
                          _LegendDot(
                            color: c.pitchGreen,
                            label: state.innings2!.battingTeam,
                          ),
                      ],
                    ),
                  ),
                  if (maxWormOvers > 0) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      flex: 2,
                      child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: activeWormOver != null
                              ? TextButton(
                                  onPressed: () {
                                    HapticFeedback.selectionClick();
                                    setState(() => _selectedWormOver = null);
                                  },
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    minimumSize: const Size(48, 48),
                                    tapTargetSize:
                                        MaterialTapTargetSize.padded,
                                  ),
                                  child: Text(
                                    'Clear',
                                    maxLines: 1,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(
                                          fontSize: 11.5,
                                          color: c.pitchGreen,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                )
                              : ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minHeight: 48,
                                  ),
                                  child: Align(
                                    alignment: AlignmentDirectional.centerEnd,
                                    widthFactor: 1,
                                    child: Text(
                                      'Tap or drag',
                                      maxLines: 1,
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelMedium
                                          ?.copyWith(
                                            fontSize: 11,
                                            color: c.inkSecondary,
                                          ),
                                    ),
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              // Fixed-height readout slot prevents chart shift under an active finger
              Container(
                constraints: const BoxConstraints(minHeight: 34),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                alignment: AlignmentDirectional.centerStart,
                decoration: BoxDecoration(
                  color: activeWormOver != null
                      ? c.surfaceKey
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(CreaseRadius.badge),
                  border: Border.all(
                    color: activeWormOver != null
                        ? c.hairlineSubtle
                        : Colors.transparent,
                  ),
                ),
                child: activeWormOver != null
                    ? Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'After Ov $activeWormOver',
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(
                                  color: c.inkPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          if (pt1 != null)
                            _ReadoutChip(
                              color: c.chartSecondary,
                              text:
                                  '${state.innings1.battingTeam}: ${pt1.cumulativeRuns}${pt1.wickets > 0 ? ' (${pt1.wickets}w)' : ''}',
                            ),
                          if (pt2 != null && state.innings2 != null)
                            _ReadoutChip(
                              color: c.pitchGreen,
                              text:
                                  '${state.innings2!.battingTeam}: ${pt2.cumulativeRuns}${pt2.wickets > 0 ? ' (${pt2.wickets}w)' : ''}',
                            ),
                        ],
                      )
                    : Text(
                        maxWormOvers > 0
                            ? 'Scrub across the graph to compare runs at any over'
                            : 'No overs bowled yet',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: c.inkSecondary,
                              fontSize: 11.5,
                            ),
                      ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 172,
                child: Semantics(
                  label: activeWormOver != null
                      ? 'Worm graph, after over $activeWormOver'
                          '${pt1 != null ? ', ${state.innings1.battingTeam} ${pt1.cumulativeRuns} runs' : ''}'
                          '${pt2 != null && state.innings2 != null ? ', ${state.innings2!.battingTeam} ${pt2.cumulativeRuns} runs' : ''}'
                      : maxWormOvers > 0
                          ? 'Worm graph showing cumulative runs across $maxWormOvers overs. Tap or drag horizontally to inspect each over.'
                          : 'Worm graph, no overs bowled yet.',
                  child: LayoutBuilder(
                    builder: (context, constraints) => Listener(
                      onPointerDown: (_) => _setChartPointerActive(true),
                      onPointerUp: (_) => _setChartPointerActive(false),
                      onPointerCancel: (_) => _setChartPointerActive(false),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (d) => _scrubWorm(
                          d.localPosition.dx,
                          constraints.maxWidth,
                          maxWormOvers,
                          isRtl: isRtl,
                        ),
                        onHorizontalDragStart: (d) => _scrubWorm(
                          d.localPosition.dx,
                          constraints.maxWidth,
                          maxWormOvers,
                          isRtl: isRtl,
                          continuous: true,
                        ),
                        onHorizontalDragUpdate: (d) => _scrubWorm(
                          d.localPosition.dx,
                          constraints.maxWidth,
                          maxWormOvers,
                          isRtl: isRtl,
                          continuous: true,
                        ),
                        onHorizontalDragEnd: (_) {
                          if (_wormScrubFraction != null) {
                            setState(() => _wormScrubFraction = null);
                          }
                        },
                        onHorizontalDragCancel: () {
                          if (_wormScrubFraction != null) {
                            setState(() => _wormScrubFraction = null);
                          }
                        },
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0.0, end: 1.0),
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 460),
                          curve: Curves.easeOutCubic,
                          builder: (_, progress, _) => CustomPaint(
                            painter: _WormPainter(
                              series1: worm1,
                              series2: worm2,
                              color1: c.chartSecondary,
                              color2: c.pitchGreen,
                              wicketColor: c.wicketRed,
                              gridColor: c.hairlineSubtle,
                              labelColor: c.inkSecondary,
                              selectedOver: activeWormOver,
                              scrubFraction: _wormScrubFraction,
                              guideColor: c.inkPrimary.withValues(alpha: 0.28),
                              surfaceColor: c.surfaceGlass,
                              isRtl: isRtl,
                              progress: progress,
                            ),
                            size: Size.infinite,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        if (widget.hasBothInnings) ...[
          const SizedBox(height: 16),
          ScorecardInningsSwitcher(
            state: state,
            selectedInnings: widget.selectedInnings,
            onSelect: widget.onSelectInnings,
          ),
        ],

        const SizedBox(height: 16),

        // 2. Interactive Manhattan Chart
        const ScorecardSectionTitle('Manhattan (runs per over)'),
        GlassSurface(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: activeManhattanIdx != null
                        ? _ManhattanReadout(
                            over: overs[activeManhattanIdx],
                          )
                        : Text(
                            overs.isEmpty
                                ? 'No overs bowled yet'
                                : '${overs.length} over${overs.length == 1 ? '' : 's'} · ${innings.totalRuns} runs',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                  ),
                  if (overs.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    activeManhattanIdx != null
                        ? TextButton(
                            onPressed: () {
                              HapticFeedback.selectionClick();
                              setState(() => _selectedManhattanIndex = null);
                            },
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              minimumSize: const Size(48, 48),
                              tapTargetSize: MaterialTapTargetSize.padded,
                            ),
                            child: Text(
                              'Clear',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelMedium
                                  ?.copyWith(
                                    fontSize: 11.5,
                                    color: c.pitchGreen,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          )
                        : ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 48),
                            child: Align(
                              alignment: AlignmentDirectional.centerEnd,
                              widthFactor: 1,
                              child: Text(
                                'Tap a bar',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelMedium
                                    ?.copyWith(
                                      fontSize: 11,
                                      color: c.inkSecondary,
                                    ),
                              ),
                            ),
                          ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 146,
                child: Semantics(
                  label: activeManhattanIdx != null
                      ? 'Manhattan chart, over ${overs[activeManhattanIdx].overNumber} by ${overs[activeManhattanIdx].bowler}, ${overs[activeManhattanIdx].runsInOver} runs, ${overs[activeManhattanIdx].wicketsInOver} wickets.'
                      : overs.isNotEmpty
                          ? 'Manhattan runs-per-over bar chart, ${overs.length} overs, ${innings.totalRuns} total runs. Tap or drag horizontally to inspect an over.'
                          : 'Manhattan chart, no overs bowled yet.',
                  child: LayoutBuilder(
                    builder: (context, constraints) => Listener(
                      onPointerDown: (_) => _setChartPointerActive(true),
                      onPointerUp: (_) => _setChartPointerActive(false),
                      onPointerCancel: (_) => _setChartPointerActive(false),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (d) => _scrubManhattan(
                          d.localPosition.dx,
                          constraints.maxWidth,
                          overs.length,
                          isRtl: isRtl,
                          toggle: true,
                        ),
                        onHorizontalDragStart: (d) => _scrubManhattan(
                          d.localPosition.dx,
                          constraints.maxWidth,
                          overs.length,
                          isRtl: isRtl,
                        ),
                        onHorizontalDragUpdate: (d) => _scrubManhattan(
                          d.localPosition.dx,
                          constraints.maxWidth,
                          overs.length,
                          isRtl: isRtl,
                        ),
                        child: TweenAnimationBuilder<double>(
                          key: ValueKey('man-${widget.selectedInnings}'),
                          tween: Tween(begin: 0.0, end: 1.0),
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 420),
                          curve: Curves.easeOutCubic,
                          builder: (_, progress, _) => CustomPaint(
                            painter: _ManhattanPainter(
                              overs: overs,
                              barColor: c.pitchGreen,
                              wicketColor: c.wicketRed,
                              gridColor: c.hairlineSubtle,
                              labelColor: c.inkSecondary,
                              valueColor: c.inkPrimary,
                              selectedIndex: activeManhattanIdx,
                              isRtl: isRtl,
                              progress: progress,
                            ),
                            size: Size.infinite,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // 3. Scoring Breakdown (3 direct glass tiles — no nested cards)
        const ScorecardSectionTitle('Scoring breakdown'),
        Row(
          children: [
            _MiniMetric(
              label: 'Dot balls',
              numericValue: breakdown.dotPercent.round(),
              suffix: '%',
              sub: '${breakdown.dotBalls} of ${breakdown.legalBalls}',
            ),
            const SizedBox(width: 10),
            _MiniMetric(
              label: 'Boundaries',
              numericValue: breakdown.boundaryRunPercent.round(),
              suffix: '%',
              sub: '${breakdown.fours}×4 · ${breakdown.sixes}×6',
              highlight: true,
            ),
            const SizedBox(width: 10),
            _MiniMetric(
              label: 'Extras',
              numericValue: breakdown.extrasRuns,
              sub: 'runs',
            ),
          ],
        ),
      ],
    );
  }
}

class _ReadoutChip extends StatelessWidget {
  const _ReadoutChip({required this.color, required this.text});
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: context.crease.inkPrimary,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
      ],
    );
  }
}

class _ManhattanReadout extends StatelessWidget {
  const _ManhattanReadout({required this.over});
  final OverSummary over;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: c.pitchGreenSoft,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            'Ov ${over.overNumber}',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: c.pitchGreen,
                ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            '${over.bowler} · ${over.runsInOver} run${over.runsInOver == 1 ? '' : 's'}${over.wicketsInOver > 0 ? ' · ${over.wicketsInOver} wkt${over.wicketsInOver == 1 ? '' : 's'}' : ''}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: c.inkPrimary,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelMedium,
          ),
        ),
      ],
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({
    required this.label,
    required this.numericValue,
    required this.sub,
    this.suffix = '',
    this.highlight = false,
  });

  final String label;
  final int numericValue;
  final String suffix;
  final String sub;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    return Expanded(
      child: GlassSurface(
        fillColor: c.surfaceRecessed,
        borderRadius: BorderRadius.circular(CreaseRadius.card),
        borderColor: c.hairlineSubtle,
        elevationShadow: false,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: CreaseCountUpText(
                value: numericValue,
                suffix: suffix,
                style: creaseNumeralStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: highlight ? c.pitchGreen : c.inkPrimary,
                ),
              ),
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
            Text(
              sub,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context)
                  .textTheme
                  .labelMedium
                  ?.copyWith(fontSize: 10.5),
            ),
          ],
        ),
      ),
    );
  }
}

/// Interactive CustomPainter Worm Graph (cumulative runs per over + wicket dots + scrub guide).
class _WormPainter extends CustomPainter {
  const _WormPainter({
    required this.series1,
    required this.series2,
    required this.color1,
    required this.color2,
    required this.wicketColor,
    required this.gridColor,
    required this.labelColor,
    required this.selectedOver,
    this.scrubFraction,
    required this.guideColor,
    required this.surfaceColor,
    this.isRtl = false,
    this.progress = 1.0,
  });

  final List<({int over, int cumulativeRuns, int wickets})> series1;
  final List<({int over, int cumulativeRuns, int wickets})> series2;
  final Color color1;
  final Color color2;
  final Color wicketColor;
  final Color gridColor;
  final Color labelColor;
  final int? selectedOver;
  final double? scrubFraction;
  final Color guideColor;
  final Color surfaceColor;
  final bool isRtl;
  final double progress;

  void _drawLabel(
    Canvas canvas,
    String text,
    Offset offset, {
    TextAlign align = TextAlign.left,
    Color? color,
    FontWeight weight = FontWeight.w500,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color ?? labelColor,
          fontSize: 10,
          fontWeight: weight,
        ),
      ),
      textAlign: align,
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = switch (align) {
      TextAlign.right => offset.dx - tp.width,
      TextAlign.center => offset.dx - tp.width / 2,
      _ => offset.dx,
    };
    tp.paint(canvas, Offset(dx, offset.dy));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final all = [...series1, ...series2];
    if (all.isEmpty) return;

    const axisPad = 28.0;
    const edgePad = 6.0;
    const bottomPad = 18.0;
    const topPad = 8.0;
    final leftPad = isRtl ? edgePad : axisPad;
    final chartW = size.width - axisPad - edgePad;
    final chartH = size.height - bottomPad - topPad;
    double xForFraction(double frac) =>
        isRtl ? (leftPad + (1.0 - frac) * chartW) : (leftPad + frac * chartW);

    final maxOvers = all.fold<int>(1, (p, e) => e.over > p ? e.over : p);
    final maxRuns = all.fold<int>(
      10,
      (p, e) => e.cumulativeRuns > p ? e.cumulativeRuns : p,
    );

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;

    for (final frac in const [0.0, 0.5, 1.0]) {
      final y = topPad + chartH * (1 - frac);
      canvas.drawLine(
        Offset(leftPad, y),
        Offset(leftPad + chartW, y),
        gridPaint,
      );
      _drawLabel(
        canvas,
        '${(maxRuns * frac).round()}',
        Offset(isRtl ? leftPad + chartW + 6 : leftPad - 6, y - 6),
        align: isRtl ? TextAlign.left : TextAlign.right,
      );
    }

    // Accurate X-axis labels: origin is 0 overs; each over plots at over/maxOvers
    _drawLabel(
      canvas,
      '0',
      Offset(xForFraction(0), size.height - 13),
      align: isRtl ? TextAlign.right : TextAlign.left,
    );
    if (maxOvers <= 5) {
      for (var ov = 1; ov <= maxOvers; ov++) {
        final x = xForFraction(ov / maxOvers);
        _drawLabel(
          canvas,
          'Ov $ov',
          Offset(x, size.height - 13),
          align: ov == maxOvers
              ? (isRtl ? TextAlign.left : TextAlign.right)
              : TextAlign.center,
        );
      }
    } else {
      final mid = (maxOvers / 2).round();
      final midX = xForFraction(mid / maxOvers);
      _drawLabel(
        canvas,
        'Ov $mid',
        Offset(midX, size.height - 13),
        align: TextAlign.center,
      );
      _drawLabel(
        canvas,
        'Ov $maxOvers',
        Offset(xForFraction(1.0), size.height - 13),
        align: isRtl ? TextAlign.left : TextAlign.right,
      );
    }

    // Active vertical scrub rule (tracks finger 1:1 while dragging, snaps to over on release)
    if (selectedOver != null &&
        selectedOver! >= 1 &&
        selectedOver! <= maxOvers) {
      final frac = (scrubFraction ?? (selectedOver! / maxOvers)).clamp(0.0, 1.0);
      final gx = xForFraction(frac);
      canvas.drawLine(
        Offset(gx, topPad),
        Offset(gx, topPad + chartH),
        Paint()
          ..color = guideColor
          ..strokeWidth = 1.2,
      );
    }

    void drawSeries(
      List<({int over, int cumulativeRuns, int wickets})> pts,
      Color color,
    ) {
      if (pts.isEmpty) return;
      final linePaint = Paint()
        ..color = color
        ..strokeWidth = 2.4
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      final wktPaint = Paint()..color = wicketColor;

      final startX = xForFraction(0);
      final path = Path()..moveTo(startX, topPad + chartH);
      final fillPath = Path()..moveTo(startX, topPad + chartH);
      double lastX = startX;
      for (final p in pts) {
        final x = xForFraction(p.over / maxOvers);
        final y = topPad + chartH - ((p.cumulativeRuns / maxRuns) * chartH);
        path.lineTo(x, y);
        fillPath.lineTo(x, y);
        lastX = x;
      }
      fillPath
        ..lineTo(lastX, topPad + chartH)
        ..close();
      canvas.drawPath(
        fillPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              color.withValues(alpha: 0.14),
              color.withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromLTWH(leftPad, topPad, chartW, chartH)),
      );
      canvas.drawPath(path, linePaint);

      for (final p in pts) {
        final x = xForFraction(p.over / maxOvers);
        final y = topPad + chartH - ((p.cumulativeRuns / maxRuns) * chartH);
        if (p.wickets > 0) {
          canvas.drawCircle(
            Offset(x, y),
            5.2,
            Paint()..color = surfaceColor,
          );
          canvas.drawCircle(Offset(x, y), 3.4, wktPaint);
        }
        if (selectedOver != null && p.over == selectedOver) {
          canvas.drawCircle(
            Offset(x, y),
            7.5,
            Paint()..color = color.withValues(alpha: 0.22),
          );
          canvas.drawCircle(
            Offset(x, y),
            4.5,
            Paint()..color = surfaceColor,
          );
          canvas.drawCircle(
            Offset(x, y),
            3.2,
            Paint()..color = color,
          );
        }
      }
    }

    canvas.save();
    final clipW = (chartW + 16) * progress.clamp(0.0, 1.0);
    canvas.clipRect(
      Rect.fromLTWH(
        isRtl ? (leftPad + chartW + 8 - clipW) : (leftPad - 8),
        0,
        clipW,
        size.height,
      ),
    );
    drawSeries(series1, color1);
    drawSeries(series2, color2);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WormPainter oldDelegate) =>
      oldDelegate.series1 != series1 ||
      oldDelegate.series2 != series2 ||
      oldDelegate.selectedOver != selectedOver ||
      oldDelegate.scrubFraction != scrubFraction ||
      oldDelegate.isRtl != isRtl ||
      oldDelegate.progress != progress ||
      oldDelegate.color1 != color1 ||
      oldDelegate.color2 != color2 ||
      oldDelegate.gridColor != gridColor ||
      oldDelegate.labelColor != labelColor ||
      oldDelegate.surfaceColor != surfaceColor;
}

/// Interactive CustomPainter Manhattan chart with bar-centered X-axis labels & selection focus.
class _ManhattanPainter extends CustomPainter {
  const _ManhattanPainter({
    required this.overs,
    required this.barColor,
    required this.wicketColor,
    required this.gridColor,
    required this.labelColor,
    required this.valueColor,
    required this.selectedIndex,
    this.isRtl = false,
    this.progress = 1.0,
  });

  final List<OverSummary> overs;
  final Color barColor;
  final Color wicketColor;
  final Color gridColor;
  final Color labelColor;
  final Color valueColor;
  final int? selectedIndex;
  final bool isRtl;
  final double progress;

  void _drawLabel(
    Canvas canvas,
    String text,
    Offset offset, {
    TextAlign align = TextAlign.left,
    Color? color,
    FontWeight weight = FontWeight.w500,
    double fontSize = 10,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color ?? labelColor,
          fontSize: fontSize,
          fontWeight: weight,
        ),
      ),
      textAlign: align,
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = switch (align) {
      TextAlign.right => offset.dx - tp.width,
      TextAlign.center => offset.dx - tp.width / 2,
      _ => offset.dx,
    };
    tp.paint(canvas, Offset(dx, offset.dy));
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (overs.isEmpty) return;
    const axisPad = 24.0;
    const bottomPad = 18.0;
    const topPad = 18.0;
    final leftPad = isRtl ? 0.0 : axisPad;
    final chartW = size.width - axisPad;
    final chartH = size.height - bottomPad - topPad;

    final maxRuns = overs.fold<int>(
      6,
      (prev, o) => o.runsInOver > prev ? o.runsInOver : prev,
    );

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (final frac in const [0.0, 0.5, 1.0]) {
      final y = topPad + chartH * (1 - frac);
      canvas.drawLine(
        Offset(leftPad, y),
        Offset(leftPad + chartW, y),
        gridPaint,
      );
      _drawLabel(
        canvas,
        '${(maxRuns * frac).round()}',
        Offset(isRtl ? leftPad + chartW + 6 : leftPad - 6, y - 6),
        align: isRtl ? TextAlign.left : TextAlign.right,
      );
    }

    final slotWidth = chartW / overs.length;
    final barWidth = (slotWidth * 0.52).clamp(5.0, 28.0);
    final wktPaint = Paint()..color = wicketColor;

    for (var i = 0; i < overs.length; i++) {
      final ov = overs[i];
      final isSelected = selectedIndex == i;
      final isDimmed = selectedIndex != null && !isSelected;
      final h = (ov.runsInOver / maxRuns) * chartH * progress.clamp(0.0, 1.0);
      final cx = isRtl
          ? (leftPad + chartW - (i + 0.5) * slotWidth)
          : (leftPad + i * slotWidth + slotWidth / 2);
      final left = cx - barWidth / 2;
      final top = topPad + chartH - h;

      final barPaint = Paint()
        ..color = isDimmed ? barColor.withValues(alpha: 0.30) : barColor;

      final rect = RRect.fromRectAndCorners(
        Rect.fromLTWH(left, top, barWidth, h.clamp(2.5, chartH)),
        topLeft: const Radius.circular(5),
        topRight: const Radius.circular(5),
      );
      canvas.drawRRect(rect, barPaint);

      // Show run value above selected bar (or all bars when <= 8 overs)
      if (isSelected || (selectedIndex == null && overs.length <= 8)) {
        final labelY = (top - 14 - ov.wicketsInOver * 8).clamp(0.0, topPad + chartH - 14);
        _drawLabel(
          canvas,
          '${ov.runsInOver}',
          Offset(cx, labelY),
          align: TextAlign.center,
          color: isSelected ? valueColor : labelColor,
          weight: isSelected ? FontWeight.w700 : FontWeight.w600,
          fontSize: isSelected ? 10.5 : 9.5,
        );
      }

      for (var w = 0; w < ov.wicketsInOver; w++) {
        canvas.drawCircle(
          Offset(
            cx,
            (top - 6 - w * 8).clamp(4.0, topPad + chartH),
          ),
          3.2,
          isDimmed
              ? (Paint()..color = wicketColor.withValues(alpha: 0.35))
              : wktPaint,
        );
      }

      // Bar-centered X-axis labels
      final showAxisLabel = overs.length <= 6 ||
          i == 0 ||
          i == overs.length - 1 ||
          i == (overs.length ~/ 2) ||
          isSelected;
      if (showAxisLabel) {
        _drawLabel(
          canvas,
          'Ov ${ov.overNumber}',
          Offset(cx, size.height - 13),
          align: TextAlign.center,
          color: isSelected ? valueColor : labelColor,
          weight: isSelected ? FontWeight.w700 : FontWeight.w500,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ManhattanPainter oldDelegate) =>
      oldDelegate.overs != overs ||
      oldDelegate.selectedIndex != selectedIndex ||
      oldDelegate.isRtl != isRtl ||
      oldDelegate.progress != progress ||
      oldDelegate.barColor != barColor ||
      oldDelegate.wicketColor != wicketColor ||
      oldDelegate.gridColor != gridColor ||
      oldDelegate.labelColor != labelColor ||
      oldDelegate.valueColor != valueColor;
}
