import 'package:flutter/material.dart';

import '../../../domain/match_summary.dart';
import '../../../domain/models.dart';
import '../../../theme/crease_theme.dart';
import '../../../widgets/crease_ui.dart';
import '../../../widgets/glass_surface.dart';

enum _TeamMatchFilter { all, live, upcoming, won, lost }

/// Team-centric Matches tab showing live/upcoming/completed sections,
/// quick outcome/status filters, and two-row scoreboard cards.
class TeamMatchesTab extends StatefulWidget {
  const TeamMatchesTab({
    super.key,
    required this.teamId,
    required this.teamName,
    required this.teamMatches,
    required this.outcomeForMatch,
    required this.readOnlyPublic,
    required this.onOpenMatch,
  });

  final String teamId;
  final String teamName;
  final List<MatchSummaryEntry> teamMatches;
  final String? Function(MatchSummaryEntry match) outcomeForMatch;
  final bool readOnlyPublic;
  final ValueChanged<MatchSummaryEntry> onOpenMatch;

  @override
  State<TeamMatchesTab> createState() => _TeamMatchesTabState();
}

class _TeamMatchesTabState extends State<TeamMatchesTab> {
  _TeamMatchFilter _filter = _TeamMatchFilter.all;
  final _chipKeys = {
    for (final f in _TeamMatchFilter.values) f: GlobalKey(),
  };

  void _selectFilter(_TeamMatchFilter filter) {
    setState(() => _filter = filter);
    final chipCtx = _chipKeys[filter]?.currentContext;
    if (chipCtx != null) {
      Scrollable.ensureVisible(
        chipCtx,
        duration: MediaQuery.disableAnimationsOf(chipCtx)
            ? Duration.zero
            : const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        alignment: 0.5,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final all = widget.teamMatches;

    if (all.isEmpty) {
      return ListView(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 32 + bottomInset),
        children: [
          GlassSurface(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: c.pitchGreenSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.sports_cricket_outlined,
                    size: 22,
                    color: c.pitchGreen,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'No matches yet',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  'Matches played by ${widget.teamName} will appear here with scores, outcomes, and form.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      );
    }

    final live = <MatchSummaryEntry>[];
    final upcoming = <MatchSummaryEntry>[];
    final completed = <MatchSummaryEntry>[];
    final won = <MatchSummaryEntry>[];
    final lost = <MatchSummaryEntry>[];

    for (final m in all) {
      final status = m.summary.status;
      if (status == MatchStatus.live || status == MatchStatus.inningsBreak) {
        live.add(m);
      } else if (status == MatchStatus.scheduled) {
        upcoming.add(m);
      } else {
        completed.add(m);
        final o = widget.outcomeForMatch(m);
        if (o == 'W') won.add(m);
        if (o == 'L') lost.add(m);
      }
    }

    final effectiveFilter = switch (_filter) {
      _TeamMatchFilter.live when live.isEmpty => _TeamMatchFilter.all,
      _TeamMatchFilter.upcoming when upcoming.isEmpty => _TeamMatchFilter.all,
      _TeamMatchFilter.won when won.isEmpty => _TeamMatchFilter.all,
      _TeamMatchFilter.lost when lost.isEmpty => _TeamMatchFilter.all,
      _ => _filter,
    };

    final showFilterRail = all.length >= 2 &&
        ((live.isNotEmpty ? 1 : 0) +
                (upcoming.isNotEmpty ? 1 : 0) +
                (won.isNotEmpty ? 1 : 0) +
                (lost.isNotEmpty ? 1 : 0)) >=
            2;

    final filteredList = switch (effectiveFilter) {
      _TeamMatchFilter.live => live,
      _TeamMatchFilter.upcoming => upcoming,
      _TeamMatchFilter.won => won,
      _TeamMatchFilter.lost => lost,
      _TeamMatchFilter.all => all,
    };

    return CustomScrollView(
      slivers: [
        const SliverToBoxAdapter(child: SizedBox(height: 12)),
        if (showFilterRail)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    _FilterChipPill(
                      key: _chipKeys[_TeamMatchFilter.all],
                      label: 'All',
                      count: all.length,
                      selected: effectiveFilter == _TeamMatchFilter.all,
                      onTap: () => _selectFilter(_TeamMatchFilter.all),
                    ),
                    if (live.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      _FilterChipPill(
                        key: _chipKeys[_TeamMatchFilter.live],
                        label: 'Live',
                        count: live.length,
                        selected: effectiveFilter == _TeamMatchFilter.live,
                        accentDot: true,
                        onTap: () => _selectFilter(_TeamMatchFilter.live),
                      ),
                    ],
                    if (upcoming.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      _FilterChipPill(
                        key: _chipKeys[_TeamMatchFilter.upcoming],
                        label: 'Upcoming',
                        count: upcoming.length,
                        selected: effectiveFilter == _TeamMatchFilter.upcoming,
                        onTap: () => _selectFilter(_TeamMatchFilter.upcoming),
                      ),
                    ],
                    if (won.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      _FilterChipPill(
                        key: _chipKeys[_TeamMatchFilter.won],
                        label: 'Won',
                        count: won.length,
                        selected: effectiveFilter == _TeamMatchFilter.won,
                        onTap: () => _selectFilter(_TeamMatchFilter.won),
                      ),
                    ],
                    if (lost.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      _FilterChipPill(
                        key: _chipKeys[_TeamMatchFilter.lost],
                        label: 'Lost',
                        count: lost.length,
                        selected: effectiveFilter == _TeamMatchFilter.lost,
                        onTap: () => _selectFilter(_TeamMatchFilter.lost),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        if (effectiveFilter == _TeamMatchFilter.all) ...[
          if (live.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _SectionHeading(title: 'In progress', count: live.length),
              ),
            ),
            SliverList.builder(
              itemCount: live.length,
              itemBuilder: (_, i) => _buildCard(live[i]),
            ),
            if (upcoming.isNotEmpty || completed.isNotEmpty)
              const SliverToBoxAdapter(child: SizedBox(height: 10)),
          ],
          if (upcoming.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _SectionHeading(
                  title: 'Upcoming',
                  count: upcoming.length,
                ),
              ),
            ),
            SliverList.builder(
              itemCount: upcoming.length,
              itemBuilder: (_, i) => _buildCard(upcoming[i]),
            ),
            if (completed.isNotEmpty)
              const SliverToBoxAdapter(child: SizedBox(height: 10)),
          ],
          if (completed.isNotEmpty) ...[
            if (live.isNotEmpty || upcoming.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _SectionHeading(
                    title: 'Completed',
                    count: completed.length,
                  ),
                ),
              ),
            SliverList.builder(
              itemCount: completed.length,
              itemBuilder: (_, i) => _buildCard(completed[i]),
            ),
          ],
        ] else
          SliverList.builder(
            itemCount: filteredList.length,
            itemBuilder: (_, i) => _buildCard(filteredList[i]),
          ),
        SliverToBoxAdapter(child: SizedBox(height: 32 + bottomInset)),
      ],
    );
  }

  Widget _buildCard(MatchSummaryEntry m) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: TeamMatchCard(
        match: m,
        teamId: widget.teamId,
        teamName: widget.teamName,
        outcome: widget.outcomeForMatch(m),
        onTap: () => widget.onOpenMatch(m),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.title,
    required this.count,
  });

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(width: 6),
          Text(
            '$count',
            style: creaseNumeralStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: c.inkSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  const _FilterChipPill({
    super.key,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    this.accentDot = false,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final bool accentDot;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    return CreasePressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(CreaseRadius.control),
      scale: 0.96,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? c.pitchGreenSoft : c.surfaceGlass,
          borderRadius: BorderRadius.circular(CreaseRadius.control),
          border: Border.all(
            color: selected ? c.pitchGreen : c.hairline,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (accentDot) ...[
              const CreaseLiveDot(size: 6),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: selected ? c.pitchGreen : c.inkPrimary,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  ),
            ),
            const SizedBox(width: 5),
            Text(
              '$count',
              style: creaseNumeralStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: selected ? c.pitchGreen : c.inkSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Team-focused match card displaying W/L/T/Live/Scheduled status,
/// two-row scoreboard with tabular numerals, and outcome footer.
class TeamMatchCard extends StatelessWidget {
  const TeamMatchCard({
    super.key,
    required this.match,
    required this.teamId,
    required this.teamName,
    required this.outcome,
    required this.onTap,
  });

  final MatchSummaryEntry match;
  final String teamId;
  final String teamName;
  final String? outcome;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final cfg = match.config;
    final sum = match.summary;
    final isLive = sum.status == MatchStatus.live;
    final isStaleLive = sum.isStaleLive(cfg);
    final isActiveLive = isLive && !isStaleLive;
    final isBreak = sum.status == MatchStatus.inningsBreak;
    final isScheduled = sum.status == MatchStatus.scheduled;
    final isCompleted = sum.status == MatchStatus.completed;
    final inn2Started = sum.inn2Started;

    final teamSide = cfg.sideForTeam(
      teamId: teamId.isNotEmpty ? teamId : null,
      teamName: teamName,
    );
    final opponentSide =
        teamSide == MatchSide.a ? MatchSide.b : MatchSide.a;
    final opponentName = match.teamNameForSide(opponentSide);
    final opponentId = cfg.teamIdForSide(opponentSide);

    final team1Name = match.teamNameForSide(sum.inn1BattingSide);
    final team2Name = match.teamNameForSide(sum.inn1BowlingSide);
    final activeTeam = match.teamNameForSide(sum.activeBattingSide);

    String? footerText;
    Color footerColor = c.inkSecondary;
    if (sum.resultSummary != null) {
      footerText = sum.resultSummary!;
      footerColor = outcome == 'W' ? c.pitchGreen : c.inkSecondary;
    } else if (sum.statusLine != null) {
      footerText = sum.statusLine!;
      footerColor = isBreak ? c.inkSecondary : c.inkPrimary;
    }

    return CreasePressable(
      onTap: onTap,
      child: GlassSurface(
        borderColor:
            isActiveLive ? c.pitchGreen.withValues(alpha: 0.45) : c.hairline,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (isActiveLive) ...[
                  const CreaseLiveDot(size: 7),
                  const SizedBox(width: 6),
                  Text(
                    'Live',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: c.pitchGreen,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ] else if (isStaleLive) ...[
                  Icon(
                    Icons.pause_circle_outline_rounded,
                    size: 13.5,
                    color: c.inkSecondary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Paused',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: c.inkSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ] else if (isBreak)
                  Text(
                    'Innings break',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: c.inkSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                  )
                else if (isScheduled) ...[
                  Icon(Icons.event_rounded, size: 13.5, color: c.pitchGreen),
                  const SizedBox(width: 5),
                  Text(
                    cfg.scheduledAt != null
                        ? MatchConfig.formatScheduledCompact(cfg.scheduledAt!)
                        : 'Scheduled',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: c.pitchGreen,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ] else if (outcome != null)
                  _OutcomePill(outcome: outcome!)
                else
                  Text(
                    'Final',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                if (!isScheduled) ...[
                  const SizedBox(width: 8),
                  Text(
                    _formatMatchDate(cfg.createdAt),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: c.inkSecondary,
                          fontSize: 11.5,
                        ),
                  ),
                ],
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: c.pillMutedBg,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    cfg.formatLabel,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          fontSize: 10.5,
                          color: c.inkPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            if (isScheduled) ...[
              Row(
                children: [
                  CreaseTeamBadge(
                    name: teamName,
                    teamId: teamId.isNotEmpty ? teamId : null,
                    size: 28,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'vs',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: c.inkSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(width: 8),
                  CreaseTeamBadge(
                    name: opponentName,
                    teamId: opponentId,
                    size: 28,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      opponentName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  if (cfg.scheduledAt != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: c.surfaceKey,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: c.hairlineSubtle),
                      ),
                      child: Text(
                        MatchConfig.formatCountdownChip(cfg.scheduledAt!),
                        style: creaseNumeralStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: c.inkPrimary,
                        ),
                      ),
                    ),
                ],
              ),
              if (cfg.venue != null && cfg.venue!.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: 13.5,
                      color: c.inkSecondary,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        cfg.venue!.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ],
            ] else ...[
              _ScoreboardRow(
                teamName: team1Name,
                teamId: cfg.teamIdForSide(sum.inn1BattingSide),
                isCurrentTeam: sum.inn1BattingSide == teamSide,
                score: sum.inn1ScoreText,
                overs: '${sum.inn1OversText} ov',
                isHighlighted: isLive && activeTeam == team1Name,
                dimmed: isCompleted &&
                    sum.winnerSide != null &&
                    sum.winnerSide != sum.inn1BattingSide,
              ),
              const SizedBox(height: 8),
              _ScoreboardRow(
                teamName: team2Name,
                teamId: cfg.teamIdForSide(sum.effectiveInn2BattingSide),
                isCurrentTeam: sum.inn1BowlingSide == teamSide,
                score: inn2Started ? (sum.inn2ScoreText ?? '0/0') : null,
                overs: inn2Started
                    ? '${sum.inn2OversText ?? '0.0'} ov'
                    : 'Yet to bat',
                isHighlighted: isLive && activeTeam == team2Name,
                dimmed: !inn2Started ||
                    (isCompleted &&
                        sum.winnerSide != null &&
                        sum.winnerSide != sum.inn1BowlingSide),
              ),
            ],
            if (footerText != null) ...[
              const SizedBox(height: 11),
              Divider(height: 1, color: c.hairlineSubtle),
              const SizedBox(height: 9),
              Text(
                footerText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: footerColor,
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                    ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _OutcomePill extends StatelessWidget {
  const _OutcomePill({required this.outcome});

  final String outcome;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final (label, bg, fg) = switch (outcome) {
      'W' => ('WON', c.pitchGreenSoft, c.pitchGreen),
      'L' => ('LOST', c.wicketRed.withValues(alpha: 0.12), c.wicketRed),
      'T' => ('TIED', c.pillMutedBg, c.inkPrimary),
      _ => ('NR', c.pillMutedBg, c.inkSecondary),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              fontSize: 10.5,
              color: fg,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
      ),
    );
  }
}

class _ScoreboardRow extends StatelessWidget {
  const _ScoreboardRow({
    required this.teamName,
    this.teamId,
    required this.isCurrentTeam,
    required this.score,
    required this.overs,
    required this.isHighlighted,
    required this.dimmed,
  });

  final String teamName;
  final String? teamId;
  final bool isCurrentTeam;
  final String? score;
  final String overs;
  final bool isHighlighted;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final nameColor = dimmed ? c.inkSecondary : c.inkPrimary;
    return Row(
      children: [
        CreaseTeamBadge(
          name: teamName,
          teamId: teamId,
          size: 26,
          highlighted: isHighlighted,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            teamName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontSize: 15,
                  color: nameColor,
                  fontWeight: (isHighlighted || isCurrentTeam && !dimmed)
                      ? FontWeight.w700
                      : FontWeight.w600,
                ),
          ),
        ),
        const SizedBox(width: 10),
        if (score != null) ...[
          Text(
            overs,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: c.inkSecondary,
                  fontSize: 11.5,
                ),
          ),
          const SizedBox(width: 8),
          Text(
            score!,
            style: creaseNumeralStyle(
              fontSize: 19.5,
              fontWeight: FontWeight.w700,
              color: nameColor,
            ),
          ),
        ] else
          Text(
            overs,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: c.inkSecondary,
                  fontSize: 12,
                ),
          ),
      ],
    );
  }
}

String _formatMatchDate(DateTime dt) {
  final local = dt.toLocal();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(local.year, local.month, local.day);
  if (day == today) return 'Today';
  if (day == today.subtract(const Duration(days: 1))) return 'Yesterday';
  const months = [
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
  final base = '${local.day} ${months[local.month - 1]}';
  return local.year == now.year ? base : '$base ${local.year}';
}
