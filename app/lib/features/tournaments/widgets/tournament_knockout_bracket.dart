import 'package:flutter/material.dart';

import '../../../domain/models.dart';
import '../../../domain/tournament_engine.dart';
import '../../../theme/crease_theme.dart';
import '../../../widgets/crease_ui.dart';
import '../../../widgets/glass_surface.dart';

/// Visual connected Tournament Knockout Bracket showing progression across
/// knockout rounds (Round 1 / Quarter-Finals -> Semi-Finals -> Final) with
/// exact orthogonal winner connector lines for any bracket size (2–16 teams).
class TournamentKnockoutBracket extends StatelessWidget {
  const TournamentKnockoutBracket({
    super.key,
    required this.fixtures,
    required this.onTapFixture,
    this.champion,
    this.readOnly = false,
    this.onScheduleFixture,
  });

  final List<ScheduledFixture> fixtures;
  final ValueChanged<ScheduledFixture> onTapFixture;
  final String? champion;
  final bool readOnly;
  final ValueChanged<ScheduledFixture>? onScheduleFixture;

  List<({String title, List<ScheduledFixture> matches})> _groupRounds() {
    if (fixtures.isEmpty) return const [];
    final byRound = <int, List<ScheduledFixture>>{};
    for (final f in fixtures) {
      byRound.putIfAbsent(f.roundNumber, () => <ScheduledFixture>[]).add(f);
    }
    final sortedRoundNums = byRound.keys.toList()..sort();

    // Count how many distinct rounds share the quarterFinal stage (e.g. 9–16 teams)
    final qfRoundNums = sortedRoundNums
        .where(
          (r) => byRound[r]!.any((f) => f.stage == MatchStage.quarterFinal),
        )
        .toList();
    final lastQfRound = qfRoundNums.isEmpty ? null : qfRoundNums.last;

    return [
      for (final rNum in sortedRoundNums)
        () {
          final list = byRound[rNum]!;
          final stage = list.first.stage;
          final title = switch (stage) {
            MatchStage.finalMatch => 'Final',
            MatchStage.semiFinal => 'Semi-Finals',
            MatchStage.quarterFinal =>
              (lastQfRound != null && rNum != lastQfRound)
                  ? 'Round $rNum'
                  : 'Quarter-Finals',
            MatchStage.league => 'Knockouts',
          };
          return (title: title, matches: list);
        }(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final rounds = _groupRounds();
    if (rounds.isEmpty) return const SizedBox.shrink();

    // Clamp text scaling inside the fixed-height bracket tree so Android's
    // 200% accessibility font setting stays crisp without vertical clipping.
    final clampedScaler = MediaQuery.textScalerOf(context).clamp(
      minScaleFactor: 1.0,
      maxScaleFactor: 1.35,
    );

    // Direct 1-match Final (e.g. Top-2 League+KO): render a crisp full-width card
    if (rounds.length == 1 && rounds.first.matches.length == 1) {
      final f = rounds.first.matches.first;
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: clampedScaler),
        child: _BracketMatchCard(
          fixture: f,
          isFinal: f.stage == MatchStage.finalMatch,
          champion: champion,
          readOnly: readOnly,
          onTap: () => onTapFixture(f),
          onSchedule:
              (!readOnly && f.isReadyToStart && onScheduleFixture != null)
                  ? () => onScheduleFixture!(f)
                  : null,
        ),
      );
    }

    final c = context.crease;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final textScale = clampedScaler.scale(1.0);
    const nodeWidth = 220.0;
    const connectorWidth = 28.0;
    const nodeGap = 12.0;
    final nodeHeight = (116.0 * textScale).ceilToDouble();

    final maxRoundCount = rounds.fold<int>(
      1,
      (prev, r) => r.matches.length > prev ? r.matches.length : prev,
    );
    final treeHeight =
        maxRoundCount * nodeHeight + (maxRoundCount - 1) * nodeGap;

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: clampedScaler),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Round column headers
            Row(
              children: [
                for (var r = 0; r < rounds.length; r++) ...[
                  SizedBox(
                    width: nodeWidth,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(
                        start: 4,
                        bottom: 8,
                      ),
                      child: Row(
                        children: [
                          if (rounds[r].matches.length == 1 &&
                              rounds[r].matches.first.stage ==
                                  MatchStage.finalMatch) ...[
                            Icon(
                              Icons.emoji_events_rounded,
                              size: 13,
                              color: c.milestoneGold,
                            ),
                            const SizedBox(width: 5),
                          ],
                          Flexible(
                            child: Text(
                              rounds[r].title.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    letterSpacing: 0.6,
                                    fontWeight: FontWeight.w700,
                                    color: rounds[r].matches.length == 1 &&
                                            rounds[r].matches.first.stage ==
                                                MatchStage.finalMatch
                                        ? c.milestoneGold
                                        : c.inkSecondary,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (r < rounds.length - 1)
                    const SizedBox(width: connectorWidth),
                ],
              ],
            ),
            // Connected bracket columns
            SizedBox(
              height: treeHeight,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var r = 0; r < rounds.length; r++) ...[
                    SizedBox(
                      width: nodeWidth,
                      height: treeHeight,
                      child: _BracketRoundColumn(
                        matches: rounds[r].matches,
                        totalHeight: treeHeight,
                        nodeHeight: nodeHeight,
                        champion: champion,
                        readOnly: readOnly,
                        onTapFixture: onTapFixture,
                        onScheduleFixture: onScheduleFixture,
                      ),
                    ),
                    if (r < rounds.length - 1)
                      SizedBox(
                        width: connectorWidth,
                        height: treeHeight,
                        child: CustomPaint(
                          painter: _BracketConnectorPainter(
                            fromMatches: rounds[r].matches,
                            toMatches: rounds[r + 1].matches,
                            lineColor: c.hairline,
                            activeColor: c.pitchGreen,
                            isRtl: isRtl,
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BracketRoundColumn extends StatelessWidget {
  const _BracketRoundColumn({
    required this.matches,
    required this.totalHeight,
    required this.nodeHeight,
    required this.champion,
    required this.readOnly,
    required this.onTapFixture,
    required this.onScheduleFixture,
  });

  final List<ScheduledFixture> matches;
  final double totalHeight;
  final double nodeHeight;
  final String? champion;
  final bool readOnly;
  final ValueChanged<ScheduledFixture> onTapFixture;
  final ValueChanged<ScheduledFixture>? onScheduleFixture;

  @override
  Widget build(BuildContext context) {
    final count = matches.length;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (var i = 0; i < count; i++)
          Positioned(
            left: 0,
            right: 0,
            top: (totalHeight * (i + 0.5) / count - nodeHeight / 2).clamp(
              0.0,
              (totalHeight - nodeHeight).clamp(0.0, totalHeight),
            ),
            height: nodeHeight,
            child: _BracketMatchCard(
              fixture: matches[i],
              isFinal: matches[i].stage == MatchStage.finalMatch,
              champion: champion,
              readOnly: readOnly,
              compact: true,
              onTap: () => onTapFixture(matches[i]),
              onSchedule: (!readOnly &&
                      matches[i].isReadyToStart &&
                      onScheduleFixture != null)
                  ? () => onScheduleFixture!(matches[i])
                  : null,
            ),
          ),
      ],
    );
  }
}

class _BracketMatchCard extends StatelessWidget {
  const _BracketMatchCard({
    required this.fixture,
    required this.isFinal,
    required this.onTap,
    this.champion,
    this.readOnly = false,
    this.compact = false,
    this.onSchedule,
  });

  final ScheduledFixture fixture;
  final bool isFinal;
  final VoidCallback onTap;
  final String? champion;
  final bool readOnly;
  final bool compact;
  final VoidCallback? onSchedule;

  String? _scoreForSide(MatchSide side) {
    final m = fixture.match;
    if (m == null) return null;
    if (m.innings1.battingSide == side) {
      return m.innings1.scoreText;
    }
    if (m.innings2 != null && m.innings2!.battingSide == side) {
      return m.innings2!.scoreText;
    }
    return null;
  }

  MatchSide? _resolveWinnerSide() {
    final m = fixture.match;
    if (m == null || !fixture.isCompleted) return null;
    if (m.winnerSide != null) return m.winnerSide;
    // Tied/abandoned knockout decided by higher seed (Team A) or champion
    if (isFinal && champion != null) {
      final champLower = champion!.trim().toLowerCase();
      if (fixture.teamA?.trim().toLowerCase() == champLower) return MatchSide.a;
      if (fixture.teamB?.trim().toLowerCase() == champLower) return MatchSide.b;
    }
    if (fixture.teamA != null) return MatchSide.a;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final scoreA = _scoreForSide(MatchSide.a);
    final scoreB = _scoreForSide(MatchSide.b);
    final winnerSide = _resolveWinnerSide();
    final aWon = winnerSide == MatchSide.a;
    final bWon = winnerSide == MatchSide.b;
    final hasWinner = winnerSide != null;
    final isLocked = fixture.lockedReason != null;

    final borderColor = fixture.isLive
        ? c.pitchGreen.withValues(alpha: 0.55)
        : isFinal
            ? c.milestoneGold.withValues(alpha: 0.42)
            : c.hairline;

    final statusLabel = fixture.isLive
        ? 'LIVE'
        : fixture.isCompleted
            ? 'FINAL'
            : fixture.isScheduled && fixture.match?.config.scheduledAt != null
                ? MatchConfig.formatScheduledCompact(
                    fixture.match!.config.scheduledAt!,
                  )
                : isLocked
                    ? 'LOCKED'
                    : fixture.isReadyToStart
                        ? (readOnly ? 'UPCOMING' : 'TAP TO SCORE')
                        : 'TBD';

    final statusColor = fixture.isLive
        ? c.pitchGreen
        : fixture.isCompleted
            ? (isFinal ? c.milestoneGold : c.pitchGreen)
            : (fixture.isReadyToStart && !readOnly)
                ? c.pitchGreen
                : c.inkSecondary;

    return Semantics(
      button: true,
      label:
          '${fixture.label}: ${fixture.displayTeamA} versus ${fixture.displayTeamB}, $statusLabel',
      child: CreasePressable(
        onTap: onTap,
        borderRadius: BorderRadius.circular(CreaseRadius.card),
        scale: 0.975,
        child: GlassSurface(
          borderRadius: BorderRadius.circular(CreaseRadius.card),
          borderColor: borderColor,
          padding: EdgeInsets.fromLTRB(
            12,
            compact ? 9 : 12,
            12,
            compact ? 9 : 12,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (fixture.isLive) ...[
                    const CreaseLiveDot(size: 6),
                    const SizedBox(width: 5),
                  ] else if (isFinal) ...[
                    Icon(
                      Icons.emoji_events_rounded,
                      size: 12,
                      color: c.milestoneGold,
                    ),
                    const SizedBox(width: 4),
                  ],
                  Expanded(
                    child: Text(
                      fixture.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: isFinal ? c.milestoneGold : c.inkSecondary,
                          ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    statusLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.3,
                          color: statusColor,
                        ),
                  ),
                ],
              ),
              SizedBox(height: compact ? 6 : 8),
              _BracketTeamRow(
                name: fixture.displayTeamA,
                isPlaceholder: fixture.teamA == null,
                score: scoreA,
                isWinner: aWon,
                isEliminated: hasWinner && !aWon,
                isChampion: isFinal && aWon,
              ),
              Padding(
                padding: EdgeInsets.symmetric(vertical: compact ? 4 : 5),
                child: Divider(height: 1, color: c.hairlineSubtle),
              ),
              _BracketTeamRow(
                name: fixture.displayTeamB,
                isPlaceholder: fixture.teamB == null,
                score: scoreB,
                isWinner: bWon,
                isEliminated: hasWinner && !bWon,
                isChampion: isFinal && bWon,
              ),
              if (!compact && onSchedule != null) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton.icon(
                    onPressed: onSchedule,
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      minimumSize: const Size(48, 40),
                    ),
                    icon: const Icon(Icons.event_outlined, size: 15),
                    label: const Text('Schedule'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _BracketTeamRow extends StatelessWidget {
  const _BracketTeamRow({
    required this.name,
    required this.isPlaceholder,
    this.score,
    required this.isWinner,
    required this.isEliminated,
    required this.isChampion,
  });

  final String name;
  final bool isPlaceholder;
  final String? score;
  final bool isWinner;
  final bool isEliminated;
  final bool isChampion;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final accentColor = isChampion ? c.milestoneGold : c.pitchGreen;
    final fg = isPlaceholder
        ? c.inkSecondary
        : isWinner
            ? accentColor
            : isEliminated
                ? c.inkSecondary
                : c.inkPrimary;

    return Opacity(
      opacity: isEliminated ? 0.62 : 1.0,
      child: Row(
        children: [
          if (!isPlaceholder) ...[
            CreaseTeamBadge(
              name: name,
              size: 20,
              highlighted: isWinner,
            ),
            const SizedBox(width: 7),
          ],
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 13,
                    color: fg,
                    fontWeight: isWinner
                        ? FontWeight.w700
                        : isPlaceholder
                            ? FontWeight.w500
                            : FontWeight.w600,
                    fontStyle:
                        isPlaceholder ? FontStyle.italic : FontStyle.normal,
                  ),
            ),
          ),
          if (score != null) ...[
            const SizedBox(width: 6),
            Text(
              score!,
              style: creaseNumeralStyle(
                fontSize: 13,
                fontWeight: isWinner ? FontWeight.w700 : FontWeight.w600,
                color: fg,
              ),
            ),
          ] else if (isWinner) ...[
            const SizedBox(width: 4),
            Icon(
              isChampion
                  ? Icons.emoji_events_rounded
                  : Icons.check_circle_rounded,
              size: 14,
              color: accentColor,
            ),
          ],
        ],
      ),
    );
  }
}

/// Draws orthogonal bracket connectors from [fromMatches] into [toMatches] by
/// matching exact placeholder provenance (so bye-heavy 5/6/7-team brackets
/// never miswire), falling back to positional 2-to-1 pairing only when rounds
/// are power-of-two aligned.
class _BracketConnectorPainter extends CustomPainter {
  const _BracketConnectorPainter({
    required this.fromMatches,
    required this.toMatches,
    required this.lineColor,
    required this.activeColor,
    required this.isRtl,
  });

  final List<ScheduledFixture> fromMatches;
  final List<ScheduledFixture> toMatches;
  final Color lineColor;
  final Color activeColor;
  final bool isRtl;

  static bool _placeholderMatchesFeeder(String? placeholder, String label) {
    if (placeholder == null || placeholder.isEmpty) return false;
    final p = placeholder.trim().toLowerCase();
    final l = label.trim().toLowerCase();
    if (p == 'winner $l') return true;
    // Support League+KO shorthand ('Winner SF 1' for 'Semi-Final 1', 'Winner QF 1' for 'Quarter-Final 1')
    final sfShort = l.replaceFirst('semi-final', 'sf');
    if (p == 'winner $sfShort') return true;
    final qfShort = l.replaceFirst('quarter-final', 'qf');
    if (p == 'winner $qfShort') return true;
    return false;
  }

  int? _targetIndexFor(int fromIdx) {
    final label = fromMatches[fromIdx].label;
    for (var t = 0; t < toMatches.length; t++) {
      final target = toMatches[t];
      if (_placeholderMatchesFeeder(target.teamAPlaceholder, label) ||
          _placeholderMatchesFeeder(target.teamBPlaceholder, label)) {
        return t;
      }
    }
    if (fromMatches.length == toMatches.length * 2) {
      return fromIdx ~/ 2;
    }
    if (toMatches.length == 1) return 0;
    return null;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final fromCount = fromMatches.length;
    final toCount = toMatches.length;
    if (fromCount == 0 || toCount == 0) return;

    final startX = isRtl ? size.width : 0.0;
    final endX = isRtl ? 0.0 : size.width;
    final midX = size.width / 2;

    final basePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final activePaint = Paint()
      ..color = activeColor.withValues(alpha: 0.72)
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final feedersByTarget = <int, List<int>>{};
    for (var f = 0; f < fromCount; f++) {
      final t = _targetIndexFor(f);
      if (t != null && t >= 0 && t < toCount) {
        feedersByTarget.putIfAbsent(t, () => <int>[]).add(f);
      }
    }

    for (final entry in feedersByTarget.entries) {
      final t = entry.key;
      final feeders = entry.value;
      final toY = size.height * (t + 0.5) / toCount;
      var anyCompleted = false;
      for (final f in feeders) {
        final fromY = size.height * (f + 0.5) / fromCount;
        final isDone = fromMatches[f].isCompleted;
        if (isDone) anyCompleted = true;
        final path = Path()
          ..moveTo(startX, fromY)
          ..lineTo(midX, fromY)
          ..lineTo(midX, toY);
        canvas.drawPath(path, isDone ? activePaint : basePaint);
      }
      canvas.drawLine(
        Offset(midX, toY),
        Offset(endX, toY),
        anyCompleted ? activePaint : basePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BracketConnectorPainter oldDelegate) =>
      oldDelegate.fromMatches != fromMatches ||
      oldDelegate.toMatches != toMatches ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.isRtl != isRtl;
}
