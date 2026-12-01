import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/match_summary.dart';
import '../../../theme/crease_theme.dart';
import '../../../widgets/crease_ui.dart';
import '../../../widgets/glass_surface.dart';

enum HomeMatchFilter {
  all('All'),
  live('Live'),
  upcoming('Upcoming'),
  completed('Completed');

  const HomeMatchFilter(this.label);
  final String label;
}

const List<String> _monthFullNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

const List<String> _monthShortNames = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String formatMonthYearLabel(DateTime dt) {
  final local = dt.toLocal();
  return '${_monthFullNames[local.month - 1]} ${local.year}';
}

String formatCompactMatchDate(DateTime dt, {DateTime? now}) {
  final local = dt.toLocal();
  final ref = (now ?? DateTime.now()).toLocal();
  final localDay = DateTime(local.year, local.month, local.day);
  final refDay = DateTime(ref.year, ref.month, ref.day);
  final diff = refDay.difference(localDay).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  if (local.year == ref.year) {
    return '${local.day} ${_monthShortNames[local.month - 1]}';
  }
  return '${local.day} ${_monthShortNames[local.month - 1]} ${local.year}';
}

/// Groups completed matches into ordered month buckets (e.g. `December 2026`,
/// `November 2026`), preserving the input newest-first ordering.
List<({String label, List<MatchSummaryEntry> matches})>
    groupCompletedMatchesByMonth(List<MatchSummaryEntry> matches) {
  final groups = <({String label, List<MatchSummaryEntry> matches})>[];
  final byKey = <String, List<MatchSummaryEntry>>{};

  for (final m in matches) {
    final dt = (m.config.scheduledAt ?? m.config.createdAt).toLocal();
    final key = '${dt.year}-${dt.month}';
    final bucket = byKey[key];
    if (bucket != null) {
      bucket.add(m);
    } else {
      final list = <MatchSummaryEntry>[m];
      byKey[key] = list;
      groups.add((label: formatMonthYearLabel(dt), matches: list));
    }
  }
  return groups;
}

/// Adaptive horizontal filter rail shown on Home once the user has > 5 matches.
/// Mirrors `LiveTabView`'s filter rail for cross-tab consistency.
class HomeMatchFilterRail extends StatelessWidget {
  const HomeMatchFilterRail({
    super.key,
    required this.selected,
    required this.liveCount,
    required this.upcomingCount,
    required this.completedCount,
    required this.onSelected,
  });

  final HomeMatchFilter selected;
  final int liveCount;
  final int upcomingCount;
  final int completedCount;
  final ValueChanged<HomeMatchFilter> onSelected;

  String _chipLabel(HomeMatchFilter f) {
    return switch (f) {
      HomeMatchFilter.all => f.label,
      HomeMatchFilter.live =>
        liveCount > 0 ? '${f.label} ($liveCount)' : f.label,
      HomeMatchFilter.upcoming =>
        upcomingCount > 0 ? '${f.label} ($upcomingCount)' : f.label,
      HomeMatchFilter.completed =>
        completedCount > 0 ? '${f.label} ($completedCount)' : f.label,
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            for (final f in HomeMatchFilter.values) ...[
              Builder(
                builder: (chipCtx) => ChoiceChip(
                  label: Text(_chipLabel(f)),
                  selected: selected == f,
                  selectedColor: c.pitchGreen,
                  backgroundColor: c.surfaceGlass,
                  showCheckmark: false,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                  visualDensity: const VisualDensity(horizontal: -2, vertical: -1),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    color: selected == f ? c.onPitchGreen : c.inkPrimary,
                    fontWeight:
                        selected == f ? FontWeight.w700 : FontWeight.w500,
                  ),
                  side: BorderSide(
                    color: selected == f ? c.pitchGreen : c.hairline,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(CreaseRadius.control),
                  ),
                  onSelected: (_) {
                    if (selected == f) return;
                    HapticFeedback.selectionClick();
                    onSelected(f);
                    Scrollable.ensureVisible(
                      chipCtx,
                      duration: MediaQuery.disableAnimationsOf(chipCtx)
                          ? Duration.zero
                          : const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      alignment: 0.5,
                    );
                  },
                ),
              ),
              if (f != HomeMatchFilter.values.last) const SizedBox(width: 6),
            ],
          ],
        ),
      ),
    );
  }
}

/// Month-grouped archive surface for completed matches: one elevated card per
/// month with `1px` hairline dividers and high-density rows (~2× more scannable
/// than stacking separate full-height cards).
class CompletedMonthGroupCard extends StatelessWidget {
  const CompletedMonthGroupCard({
    super.key,
    required this.monthLabel,
    required this.matches,
    required this.onOpenScorecard,
    required this.onOpenScoring,
    required this.onDelete,
  });

  final String monthLabel;
  final List<MatchSummaryEntry> matches;
  final ValueChanged<MatchSummaryEntry> onOpenScorecard;
  final ValueChanged<MatchSummaryEntry> onOpenScoring;
  final ValueChanged<MatchSummaryEntry> onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Row(
            children: [
              Text(
                monthLabel,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: c.inkSecondary,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(width: 6),
              Text(
                '· ${matches.length}',
                style: creaseNumeralStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: c.inkSecondary,
                ),
              ),
            ],
          ),
        ),
        GlassSurface(
          padding: EdgeInsets.zero,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(CreaseRadius.card - 1),
            child: Column(
              children: [
                for (var i = 0; i < matches.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: c.hairlineSubtle),
                  _CompletedMatchRow(
                    match: matches[i],
                    onTap: () => onOpenScorecard(matches[i]),
                    onOpenScorecard: () => onOpenScorecard(matches[i]),
                    onOpenScoring: () => onOpenScoring(matches[i]),
                    onDelete: () => onDelete(matches[i]),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CompletedMatchRow extends StatelessWidget {
  const _CompletedMatchRow({
    required this.match,
    required this.onTap,
    required this.onOpenScorecard,
    required this.onOpenScoring,
    required this.onDelete,
  });

  final MatchSummaryEntry match;
  final VoidCallback onTap;
  final VoidCallback onOpenScorecard;
  final VoidCallback onOpenScoring;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final cfg = match.config;
    final sum = match.summary;
    final inn2Started = sum.inn2Started;

    final team1Won = sum.winnerSide == sum.inn1BattingSide;
    final team2Won =
        sum.winnerSide != null && sum.winnerSide == sum.inn1BowlingSide;
    final dateText = formatCompactMatchDate(cfg.scheduledAt ?? cfg.createdAt);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        onLongPress: onDelete,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 9, 8, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Compact meta strip: date · format · menu
              Row(
                children: [
                  Text(
                    dateText,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: c.inkSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(width: 7),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: c.pillMutedBg,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      cfg.formatLabel,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            fontSize: 10,
                            color: c.inkPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  if (sum.unsyncedCount > 0) ...[
                    const SizedBox(width: 6),
                    Icon(
                      Icons.cloud_off_rounded,
                      size: 12,
                      color: c.inkSecondary,
                    ),
                  ],
                  const Spacer(),
                  Tooltip(
                    message: 'Match options',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () async {
                        HapticFeedback.selectionClick();
                        final picked = await showCreaseActionSheet<String>(
                          context,
                          title: cfg.title,
                          items: const [
                            CreaseMenuItem(
                              value: 'scorecard',
                              label: 'View scorecard & charts',
                              subtitle: 'Full innings, overs, and MVP stats',
                              icon: Icons.bar_chart_rounded,
                            ),
                            CreaseMenuItem(
                              value: 'scoring',
                              label: 'Edit / review scoring',
                              subtitle:
                                  'Open the scoring pad to inspect or undo',
                              icon: Icons.sports_cricket_outlined,
                            ),
                            CreaseMenuItem(
                              value: 'delete',
                              label: 'Delete match',
                              subtitle: 'Permanently remove from device',
                              icon: Icons.delete_outline_rounded,
                              isDestructive: true,
                            ),
                          ],
                        );
                        if (picked == 'scorecard') onOpenScorecard();
                        if (picked == 'scoring') onOpenScoring();
                        if (picked == 'delete') onDelete();
                      },
                      child: SizedBox(
                        width: 34,
                        height: 24,
                        child: Icon(
                          Icons.more_horiz_rounded,
                          size: 17,
                          color: c.inkSecondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),

              // Compact 2-line score comparison
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Column(
                  children: [
                    _CompactScoreLine(
                      teamName: match.teamNameForSide(sum.inn1BattingSide),
                      teamId: cfg.teamIdForSide(sum.inn1BattingSide),
                      scoreText: sum.inn1ScoreText,
                      oversText: '${sum.inn1OversText} ov',
                      emphasized: team1Won || sum.winnerSide == null,
                      muted: team2Won,
                    ),
                    const SizedBox(height: 4),
                    _CompactScoreLine(
                      teamName: match.teamNameForSide(sum.inn1BowlingSide),
                      teamId: cfg.teamIdForSide(sum.inn1BowlingSide),
                      scoreText: inn2Started ? (sum.inn2ScoreText ?? '0/0') : '—',
                      oversText: inn2Started ? '${sum.inn2OversText ?? '0.0'} ov' : null,
                      emphasized: team2Won || sum.winnerSide == null,
                      muted: team1Won,
                    ),
                  ],
                ),
              ),

              if (sum.resultSummary != null) ...[
                const SizedBox(height: 5),
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Text(
                    sum.resultSummary!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: c.pitchGreen,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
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

class _CompactScoreLine extends StatelessWidget {
  const _CompactScoreLine({
    required this.teamName,
    this.teamId,
    required this.scoreText,
    this.oversText,
    required this.emphasized,
    required this.muted,
  });

  final String teamName;
  final String? teamId;
  final String scoreText;
  final String? oversText;
  final bool emphasized;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final textColor = muted ? c.inkSecondary : c.inkPrimary;
    return Row(
      children: [
        CreaseTeamBadge(
          name: teamName,
          teamId: teamId,
          size: 22,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            teamName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: textColor,
                  fontWeight: emphasized ? FontWeight.w700 : FontWeight.w500,
                ),
          ),
        ),
        if (oversText != null) ...[
          Text(
            oversText!,
            style: creaseNumeralStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: c.inkSecondary,
            ),
          ),
          const SizedBox(width: 8),
        ],
        Text(
          scoreText,
          style: creaseNumeralStyle(
            fontSize: 15.5,
            fontWeight: emphasized ? FontWeight.w700 : FontWeight.w600,
            color: textColor,
          ),
        ),
      ],
    );
  }
}
