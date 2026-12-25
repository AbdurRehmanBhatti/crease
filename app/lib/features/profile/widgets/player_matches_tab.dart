import 'package:flutter/material.dart';

import '../../../domain/match_summary.dart';
import '../../../domain/models.dart';
import '../../../domain/stats_engine.dart';
import '../../../theme/crease_theme.dart';
import '../../../widgets/crease_ui.dart';
import '../../../widgets/glass_surface.dart';

enum _PlayerMatchFilter { all, live, batted, bowled, milestones }

/// Player-focused Matches tab showing live/completed grouping, quick filters,
/// opponent-first cards, W/L outcome pills, and tabular Bat/Bowl stat chips.
class PlayerMatchesTab extends StatefulWidget {
  const PlayerMatchesTab({
    super.key,
    required this.playerName,
    required this.contributions,
    required this.onOpenMatch,
  });

  final String playerName;
  final List<PlayerMatchContribution> contributions;
  final ValueChanged<DerivedMatchState> onOpenMatch;

  @override
  State<PlayerMatchesTab> createState() => _PlayerMatchesTabState();
}

class _PlayerMatchesTabState extends State<PlayerMatchesTab> {
  _PlayerMatchFilter _filter = _PlayerMatchFilter.all;
  final _chipKeys = {
    for (final f in _PlayerMatchFilter.values) f: GlobalKey(),
  };

  void _selectFilter(_PlayerMatchFilter filter) {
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

  bool _isLive(PlayerMatchContribution item) =>
      item.match.status == MatchStatus.live ||
      item.match.status == MatchStatus.inningsBreak;

  bool _isMilestone(PlayerMatchContribution item) =>
      (item.batRuns ?? 0) >= 50 || (item.bowlWickets ?? 0) >= 3;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final all = widget.contributions;

    if (all.isEmpty) {
      return ListView(
        padding: EdgeInsets.fromLTRB(20, 16, 20, 32 + bottomInset),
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
                  'Matches played by ${widget.playerName} will appear here with batting, bowling, and result details.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      );
    }

    final live = <PlayerMatchContribution>[];
    final completed = <PlayerMatchContribution>[];
    final batted = <PlayerMatchContribution>[];
    final bowled = <PlayerMatchContribution>[];
    final milestones = <PlayerMatchContribution>[];
    final playerTeamNames = <String>{};

    for (final item in all) {
      if (_isLive(item)) {
        live.add(item);
      } else {
        completed.add(item);
      }
      if (item.batLabel != null) batted.add(item);
      if (item.bowlLabel != null) bowled.add(item);
      if (_isMilestone(item)) milestones.add(item);

      final side = item.playerSide;
      if (side != null) {
        final teamName =
            side == MatchSide.a ? item.match.config.teamA : item.match.config.teamB;
        if (teamName.trim().isNotEmpty) {
          playerTeamNames.add(teamName.trim().toLowerCase());
        }
      }
    }

    final showPlayerTeamLabel = playerTeamNames.length > 1;

    final effectiveFilter = switch (_filter) {
      _PlayerMatchFilter.live when live.isEmpty => _PlayerMatchFilter.all,
      _PlayerMatchFilter.batted when batted.isEmpty => _PlayerMatchFilter.all,
      _PlayerMatchFilter.bowled when bowled.isEmpty => _PlayerMatchFilter.all,
      _PlayerMatchFilter.milestones when milestones.isEmpty =>
        _PlayerMatchFilter.all,
      _ => _filter,
    };

    final showFilterRail = all.length >= 2 &&
        ((live.isNotEmpty ? 1 : 0) +
                (batted.isNotEmpty ? 1 : 0) +
                (bowled.isNotEmpty ? 1 : 0) +
                (milestones.isNotEmpty ? 1 : 0)) >=
            2;

    final filteredList = switch (effectiveFilter) {
      _PlayerMatchFilter.live => live,
      _PlayerMatchFilter.batted => batted,
      _PlayerMatchFilter.bowled => bowled,
      _PlayerMatchFilter.milestones => milestones,
      _PlayerMatchFilter.all => all,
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
                    _FilterPill(
                      key: _chipKeys[_PlayerMatchFilter.all],
                      label: 'All',
                      count: all.length,
                      selected: effectiveFilter == _PlayerMatchFilter.all,
                      onTap: () => _selectFilter(_PlayerMatchFilter.all),
                    ),
                    if (live.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      _FilterPill(
                        key: _chipKeys[_PlayerMatchFilter.live],
                        label: 'Live',
                        count: live.length,
                        selected: effectiveFilter == _PlayerMatchFilter.live,
                        accentDot: true,
                        onTap: () => _selectFilter(_PlayerMatchFilter.live),
                      ),
                    ],
                    if (batted.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      _FilterPill(
                        key: _chipKeys[_PlayerMatchFilter.batted],
                        label: 'Batted',
                        count: batted.length,
                        selected: effectiveFilter == _PlayerMatchFilter.batted,
                        onTap: () => _selectFilter(_PlayerMatchFilter.batted),
                      ),
                    ],
                    if (bowled.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      _FilterPill(
                        key: _chipKeys[_PlayerMatchFilter.bowled],
                        label: 'Bowled',
                        count: bowled.length,
                        selected: effectiveFilter == _PlayerMatchFilter.bowled,
                        onTap: () => _selectFilter(_PlayerMatchFilter.bowled),
                      ),
                    ],
                    if (milestones.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      _FilterPill(
                        key: _chipKeys[_PlayerMatchFilter.milestones],
                        label: '50+ / 3W+',
                        count: milestones.length,
                        selected:
                            effectiveFilter == _PlayerMatchFilter.milestones,
                        onTap: () =>
                            _selectFilter(_PlayerMatchFilter.milestones),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        if (effectiveFilter == _PlayerMatchFilter.all) ...[
          if (live.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _SectionHeading(title: 'In progress', count: live.length),
              ),
            ),
            SliverList.builder(
              itemCount: live.length,
              itemBuilder: (_, i) => _buildCard(
                live[i],
                showPlayerTeamLabel: showPlayerTeamLabel,
              ),
            ),
            if (completed.isNotEmpty)
              const SliverToBoxAdapter(child: SizedBox(height: 10)),
          ],
          if (completed.isNotEmpty) ...[
            if (live.isNotEmpty)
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
              itemBuilder: (_, i) => _buildCard(
                completed[i],
                showPlayerTeamLabel: showPlayerTeamLabel,
              ),
            ),
          ],
        ] else
          SliverList.builder(
            itemCount: filteredList.length,
            itemBuilder: (_, i) => _buildCard(
              filteredList[i],
              showPlayerTeamLabel: showPlayerTeamLabel,
            ),
          ),
        SliverToBoxAdapter(child: SizedBox(height: 32 + bottomInset)),
      ],
    );
  }

  Widget _buildCard(
    PlayerMatchContribution item, {
    required bool showPlayerTeamLabel,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: _PlayerMatchCard(
        item: item,
        showPlayerTeamLabel: showPlayerTeamLabel,
        onTap: () => widget.onOpenMatch(item.match),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.count});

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

class _FilterPill extends StatelessWidget {
  const _FilterPill({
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

class _PlayerMatchCard extends StatelessWidget {
  const _PlayerMatchCard({
    required this.item,
    required this.showPlayerTeamLabel,
    required this.onTap,
  });

  final PlayerMatchContribution item;
  final bool showPlayerTeamLabel;
  final VoidCallback onTap;

  String? _outcomeForPlayerTeam(DerivedMatchState m, MatchSide? side) {
    if (m.status != MatchStatus.completed || side == null) return null;
    if (m.config.isAbandoned) return 'NR';
    if (m.winnerSide == side) return 'W';
    if (m.winnerSide != null) return 'L';
    final summary = (m.resultSummary ?? '').toLowerCase();
    if (summary.contains('tied') || summary.contains('draw')) return 'T';
    if (summary.contains('abandoned') || summary.contains('no result')) {
      return 'NR';
    }
    return 'L';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final m = item.match;
    final cfg = m.config;
    final summary = MatchSummary.fromDerived(m);
    final isLive = m.status == MatchStatus.live;
    final isStaleLive = summary.isStaleLive(cfg);
    final isActiveLive = isLive && !isStaleLive;
    final isBreak = m.status == MatchStatus.inningsBreak;
    final outcome = _outcomeForPlayerTeam(m, item.playerSide);

    final opponentSide = item.playerSide == null
        ? null
        : (item.playerSide == MatchSide.a ? MatchSide.b : MatchSide.a);
    final opponentId =
        opponentSide != null ? cfg.teamIdForSide(opponentSide) : null;
    final playerTeamName = item.playerSide == null
        ? null
        : (item.playerSide == MatchSide.a ? cfg.teamA : cfg.teamB);

    final isBatMilestone = (item.batRuns ?? 0) >= 50;
    final isBowlMilestone = (item.bowlWickets ?? 0) >= 3;

    String? footerText;
    Color footerColor = c.inkSecondary;
    if (m.resultSummary != null) {
      footerText = m.resultSummary!;
      footerColor = outcome == 'W' ? c.pitchGreen : c.inkSecondary;
    } else {
      final liveLine = summary.statusLine;
      if (liveLine != null) {
        footerText = liveLine;
        footerColor = isBreak ? c.inkSecondary : c.inkPrimary;
      }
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
                else if (outcome != null)
                  _OutcomePill(outcome: outcome)
                else
                  Text(
                    'Final',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                const SizedBox(width: 8),
                Text(
                  _formatMatchDate(cfg.createdAt),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: c.inkSecondary,
                        fontSize: 11.5,
                      ),
                ),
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
            const SizedBox(height: 10),
            Row(
              children: [
                CreaseTeamBadge(
                  name: item.opponent,
                  teamId: opponentId,
                  size: 28,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'vs ${item.opponent}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                ),
                      ),
                      if (showPlayerTeamLabel && playerTeamName != null) ...[
                        const SizedBox(height: 1),
                        Text(
                          'for $playerTeamName',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: c.inkSecondary,
                                    fontSize: 11.5,
                                  ),
                        ),
                      ],
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: c.inkSecondary,
                ),
              ],
            ),
            if (item.batLabel != null || item.bowlLabel != null) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (item.batLabel != null)
                    _StatChip(
                      label: 'BAT',
                      value: item.batLabel!,
                      suffix: (item.batBalls != null && item.batBalls! > 0)
                          ? '(${item.batBalls})'
                          : null,
                      highlighted: isBatMilestone,
                    ),
                  if (item.bowlLabel != null)
                    _StatChip(
                      label: 'BOWL',
                      value: item.bowlLabel!,
                      suffix: (item.bowlBalls != null && item.bowlBalls! > 0)
                          ? '${item.bowlBalls! ~/ 6}.${item.bowlBalls! % 6} ov'
                          : null,
                      highlighted: isBowlMilestone,
                    ),
                ],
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

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.label,
    required this.value,
    this.suffix,
    required this.highlighted,
  });

  final String label;
  final String value;
  final String? suffix;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: highlighted ? c.pitchGreenSoft : c.surfaceKey,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: highlighted
              ? c.pitchGreen.withValues(alpha: 0.35)
              : c.hairlineSubtle,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontSize: 10,
                  color: highlighted ? c.pitchGreen : c.inkSecondary,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                ),
          ),
          const SizedBox(width: 6),
          Text(
            value,
            style: creaseNumeralStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w700,
              color: highlighted ? c.pitchGreen : c.inkPrimary,
            ),
          ),
          if (suffix != null) ...[
            const SizedBox(width: 4),
            Text(
              suffix!,
              style: creaseNumeralStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: c.inkSecondary,
              ),
            ),
          ],
        ],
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
