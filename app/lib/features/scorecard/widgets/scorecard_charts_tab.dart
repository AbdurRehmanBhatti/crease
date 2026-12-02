import 'package:flutter/material.dart';

import '../../../domain/match_insights.dart';
import '../../../domain/models.dart';
import '../../../theme/crease_theme.dart';
import '../../../widgets/glass_surface.dart';
import 'scorecard_shared_widgets.dart';

/// Charts tab (Worm graph, Manhattan, Scoring breakdown) inside `ScorecardScreen`.
class ScorecardChartsTab extends StatelessWidget {
  const ScorecardChartsTab({
    super.key,
    required this.state,
    required this.innings,
    required this.hasBothInnings,
    required this.selectedInnings,
    required this.onSelectInnings,
  });

  final DerivedMatchState state;
  final DerivedInningsState innings;
  final bool hasBothInnings;
  final int selectedInnings;
  final ValueChanged<int> onSelectInnings;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final worm1 = MatchInsights.wormPoints(state.innings1);
    final worm2 = state.innings2 != null
        ? MatchInsights.wormPoints(state.innings2!)
        : const <({int over, int cumulativeRuns, int wickets})>[];
    final breakdown = MatchInsights.breakdown(innings);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
      children: [
        // 1. Worm Graph (overlays both innings with Steel Slate vs Pitch Green)
        const ScorecardSectionTitle('Worm graph (cumulative runs)'),
        GlassSurface(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(
            children: [
              Row(
                children: [
                  if (worm1.isNotEmpty) ...[
                    _LegendDot(
                      color: c.chartSecondary,
                      label: state.innings1.battingTeam,
                    ),
                    const SizedBox(width: 14),
                  ],
                  if (worm2.isNotEmpty && state.innings2 != null)
                    _LegendDot(
                      color: c.pitchGreen,
                      label: state.innings2!.battingTeam,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 168,
                child: CustomPaint(
                  painter: _WormPainter(
                    series1: worm1,
                    series2: worm2,
                    color1: c.chartSecondary,
                    color2: c.pitchGreen,
                    wicketColor: c.wicketRed,
                    gridColor: c.hairlineSubtle,
                    labelColor: c.inkSecondary,
                  ),
                  size: Size.infinite,
                ),
              ),
            ],
          ),
        ),

        if (hasBothInnings) ...[
          const SizedBox(height: 16),
          ScorecardInningsSwitcher(
            state: state,
            selectedInnings: selectedInnings,
            onSelect: onSelectInnings,
          ),
        ],

        const SizedBox(height: 16),

        // 2. Manhattan Chart
        const ScorecardSectionTitle('Manhattan (runs per over)'),
        GlassSurface(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: SizedBox(
            height: 138,
            child: CustomPaint(
              painter: _ManhattanPainter(
                overs: innings.overs,
                barColor: c.pitchGreen,
                wicketColor: c.wicketRed,
                gridColor: c.hairlineSubtle,
                labelColor: c.inkSecondary,
              ),
              size: Size.infinite,
            ),
          ),
        ),

        const SizedBox(height: 16),

        // 3. Scoring Breakdown (3 direct glass tiles — no nested cards)
        const ScorecardSectionTitle('Scoring breakdown'),
        Row(
          children: [
            _MiniMetric(
              label: 'Dot balls',
              value: '${breakdown.dotPercent.toStringAsFixed(0)}%',
              sub: '${breakdown.dotBalls} of ${breakdown.legalBalls}',
            ),
            const SizedBox(width: 10),
            _MiniMetric(
              label: 'Boundaries',
              value: '${breakdown.boundaryRunPercent.toStringAsFixed(0)}%',
              sub: '${breakdown.fours}×4 · ${breakdown.sixes}×6',
              highlight: true,
            ),
            const SizedBox(width: 10),
            _MiniMetric(
              label: 'Extras',
              value: '${breakdown.extrasRuns}',
              sub: 'runs',
            ),
          ],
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
        Text(label, style: Theme.of(context).textTheme.labelMedium),
      ],
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({
    required this.label,
    required this.value,
    required this.sub,
    this.highlight = false,
  });

  final String label;
  final String value;
  final String sub;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    return Expanded(
      child: GlassSurface(
        borderRadius: BorderRadius.circular(CreaseRadius.card),
        borderColor: c.hairline,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: Column(
          children: [
            Text(
              value,
              style: creaseNumeralStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: highlight ? c.pitchGreen : c.inkPrimary,
              ),
            ),
            const SizedBox(height: 3),
            Text(label, style: Theme.of(context).textTheme.labelMedium),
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

/// Lightweight CustomPainter Worm Graph (cumulative runs per over + wicket dots + axis labels).
class _WormPainter extends CustomPainter {
  const _WormPainter({
    required this.series1,
    required this.series2,
    required this.color1,
    required this.color2,
    required this.wicketColor,
    required this.gridColor,
    required this.labelColor,
  });

  final List<({int over, int cumulativeRuns, int wickets})> series1;
  final List<({int over, int cumulativeRuns, int wickets})> series2;
  final Color color1;
  final Color color2;
  final Color wicketColor;
  final Color gridColor;
  final Color labelColor;

  void _drawLabel(Canvas canvas, String text, Offset offset,
      {TextAlign align = TextAlign.left}) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: labelColor,
          fontSize: 10,
          fontWeight: FontWeight.w500,
        ),
      ),
      textAlign: align,
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = align == TextAlign.right ? offset.dx - tp.width : offset.dx;
    tp.paint(canvas, Offset(dx, offset.dy));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final all = [...series1, ...series2];
    if (all.isEmpty) return;

    const leftPad = 28.0;
    const bottomPad = 18.0;
    const topPad = 6.0;
    final chartW = size.width - leftPad;
    final chartH = size.height - bottomPad - topPad;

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
      canvas.drawLine(Offset(leftPad, y), Offset(size.width, y), gridPaint);
      _drawLabel(
        canvas,
        '${(maxRuns * frac).round()}',
        Offset(leftPad - 6, y - 6),
        align: TextAlign.right,
      );
    }

    _drawLabel(canvas, 'Ov 1', Offset(leftPad, size.height - 13));
    if (maxOvers > 1) {
      _drawLabel(
        canvas,
        'Ov $maxOvers',
        Offset(size.width, size.height - 13),
        align: TextAlign.right,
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

      final path = Path()..moveTo(leftPad, topPad + chartH);
      final fillPath = Path()..moveTo(leftPad, topPad + chartH);
      double lastX = leftPad;
      for (final p in pts) {
        final x = leftPad + (p.over / maxOvers) * chartW;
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
        if (p.wickets > 0) {
          final x = leftPad + (p.over / maxOvers) * chartW;
          final y = topPad + chartH - ((p.cumulativeRuns / maxRuns) * chartH);
          canvas.drawCircle(
            Offset(x, y),
            5.2,
            Paint()..color = Colors.white,
          );
          canvas.drawCircle(Offset(x, y), 3.4, wktPaint);
        }
      }
    }

    drawSeries(series1, color1);
    drawSeries(series2, color2);
  }

  @override
  bool shouldRepaint(covariant _WormPainter oldDelegate) =>
      oldDelegate.series1 != series1 || oldDelegate.series2 != series2;
}

/// Ultra-lightweight CustomPainter Manhattan chart with Y/X axis labels.
class _ManhattanPainter extends CustomPainter {
  const _ManhattanPainter({
    required this.overs,
    required this.barColor,
    required this.wicketColor,
    required this.gridColor,
    required this.labelColor,
  });

  final List<OverSummary> overs;
  final Color barColor;
  final Color wicketColor;
  final Color gridColor;
  final Color labelColor;

  void _drawLabel(Canvas canvas, String text, Offset offset,
      {TextAlign align = TextAlign.left}) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: labelColor,
          fontSize: 10,
          fontWeight: FontWeight.w500,
        ),
      ),
      textAlign: align,
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = align == TextAlign.right ? offset.dx - tp.width : offset.dx;
    tp.paint(canvas, Offset(dx, offset.dy));
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (overs.isEmpty) return;
    const leftPad = 24.0;
    const bottomPad = 18.0;
    const topPad = 12.0;
    final chartW = size.width - leftPad;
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
      canvas.drawLine(Offset(leftPad, y), Offset(size.width, y), gridPaint);
      _drawLabel(
        canvas,
        '${(maxRuns * frac).round()}',
        Offset(leftPad - 6, y - 6),
        align: TextAlign.right,
      );
    }
    _drawLabel(
      canvas,
      'Ov ${overs.first.overNumber}',
      Offset(leftPad, size.height - 13),
    );
    if (overs.length > 1) {
      _drawLabel(
        canvas,
        'Ov ${overs.last.overNumber}',
        Offset(size.width, size.height - 13),
        align: TextAlign.right,
      );
    }

    final barPaint = Paint()..color = barColor;
    final wktPaint = Paint()..color = wicketColor;
    final slotWidth = chartW / overs.length;
    final barWidth = (slotWidth * 0.56).clamp(4.0, 18.0);

    for (var i = 0; i < overs.length; i++) {
      final ov = overs[i];
      final h = (ov.runsInOver / maxRuns) * chartH;
      final left = leftPad + i * slotWidth + (slotWidth - barWidth) / 2;
      final top = topPad + chartH - h;

      final rect = RRect.fromRectAndCorners(
        Rect.fromLTWH(left, top, barWidth, h.clamp(2.0, chartH)),
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      );
      canvas.drawRRect(rect, barPaint);

      for (var w = 0; w < ov.wicketsInOver; w++) {
        canvas.drawCircle(
          Offset(
            left + barWidth / 2,
            (top - 6 - w * 8).clamp(4.0, topPad + chartH),
          ),
          3.2,
          wktPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ManhattanPainter oldDelegate) =>
      oldDelegate.overs != overs;
}
