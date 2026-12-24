import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/match_summary.dart';
import '../../../domain/models.dart';
import '../../../domain/stats_engine.dart';
import '../../../theme/crease_theme.dart';
import '../../../widgets/crease_ui.dart';
import '../../../widgets/glass_surface.dart';
import '../../profile/player_profile_screen.dart';
import 'scorecard_shared_widgets.dart';

/// Overview tab inside `ScorecardScreen`.
class ScorecardOverviewTab extends StatelessWidget {
  const ScorecardOverviewTab({
    super.key,
    required this.state,
    required this.innings,
  });

  final DerivedMatchState state;
  final DerivedInningsState innings;

  static String _formatPendingCount(int count) {
    if (count > 9999) return '9,999+';
    final s = '$count';
    if (s.length <= 3) return s;
    return '${s.substring(0, s.length - 3)},${s.substring(s.length - 3)}';
  }

  void _openPlayer(
    BuildContext context, {
    required String name,
    String? playerId,
    List<String> teams = const [],
  }) {
    if (name.trim().isEmpty) return;
    HapticFeedback.selectionClick();
    Navigator.of(context).push(
      CreasePageRoute(
        builder: (_) => PlayerProfileScreen(
          playerName: name,
          playerId: (playerId != null && playerId.isNotEmpty) ? playerId : null,
          teams: teams,
        ),
      ),
    );
  }

  void _showMvpFormulaSheet(BuildContext context) {
    showCreaseMvpFormulaSheet(context);
  }

  List<String> _teamsForPlayer(String playerId, String name) {
    if (playerId.isNotEmpty) {
      if (state.config.teamAPlayerIds.contains(playerId)) {
        return [state.config.teamA];
      }
      if (state.config.teamBPlayerIds.contains(playerId)) {
        return [state.config.teamB];
      }
    }
    for (final inn in state.allInnings) {
      if (inn.batters.any((b) =>
          (playerId.isNotEmpty && b.playerId == playerId) || b.name == name)) {
        return [inn.battingTeam];
      }
      if (inn.bowlers.any((bw) =>
          (playerId.isNotEmpty && bw.playerId == playerId) || bw.name == name)) {
        return [inn.bowlingTeam];
      }
    }
    return const [];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final mvpList = StatsEngine.byMvp(
      StatsEngine.derive(
        [state],
        playerNamesById: state.resolvedPlayerNames,
      ),
    );
    final mvp = mvpList.isNotEmpty ? mvpList.first : null;

    final allBatters = [
      for (final inn in state.allInnings)
        for (final b in inn.batters) (stat: b, team: inn.battingTeam),
    ]..sort((a, b) => b.stat.runs.compareTo(a.stat.runs));
    final allBowlers = [
      for (final inn in state.allInnings)
        for (final bw in inn.bowlers) (stat: bw, team: inn.bowlingTeam),
    ]..sort((a, b) {
        final w = b.stat.wickets.compareTo(a.stat.wickets);
        return w != 0 ? w : a.stat.economy.compareTo(b.stat.economy);
      });

    final isStaleLive =
        MatchSummary.fromDerived(state).isStaleLive(state.config);
    final isActiveLive = state.status == MatchStatus.live && !isStaleLive;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
      children: [
        // Broadcast Hero Scoreboard (dark obsidian anchor above daylight cards)
        GlassSurface(
          fillColor: c.heroSurface,
          borderColor: c.heroHairline,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (isActiveLive) ...[
                    CreaseLiveDot(size: 7, color: c.heroAccentGreen),
                    const SizedBox(width: 6),
                    Text(
                      'LIVE',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: c.heroAccentGreen,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                            fontSize: 10.5,
                          ),
                    ),
                    const SizedBox(width: 8),
                  ] else if (isStaleLive) ...[
                    Icon(
                      Icons.pause_circle_outline_rounded,
                      size: 13.5,
                      color: c.heroInkSecondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'PAUSED',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: c.heroInkSecondary,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                            fontSize: 10.5,
                          ),
                    ),
                    const SizedBox(width: 8),
                  ] else if (state.status == MatchStatus.completed) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: c.heroAccentGreen.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'FINAL',
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              color: c.heroAccentGreen,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.7,
                              fontSize: 10,
                            ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(
                      '${state.config.title} · ${state.config.formatLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: c.heroInkSecondary,
                          ),
                    ),
                  ),
                ],
              ),
              if (state.config.tossSummary != null) ...[
                const SizedBox(height: 5),
                Text(
                  state.config.tossSummary!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: c.heroInkSecondary,
                        fontSize: 12,
                      ),
                ),
              ],
              const SizedBox(height: 12),
              for (final inn in state.allInnings)
                if (inn.legalBalls > 0 ||
                    inn.isDeclared ||
                    inn.inningsNumber == state.activeInningsNumber) ...[
                  _OverviewScoreRow(
                    team: state.config.isTestMatch
                        ? '${inn.battingTeam} (${inn.inningsNumber})'
                        : inn.battingTeam,
                    score: inn.scoreText,
                    overs: '${inn.oversText} ov',
                    isActive: inn.inningsNumber == state.activeInningsNumber,
                  ),
                  const SizedBox(height: 8),
                ],
              Divider(height: 14, color: c.heroHairline),
              if (state.resultSummary != null)
                Text(
                  state.resultSummary!,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: c.heroAccentGreen,
                        fontWeight: FontWeight.w700,
                      ),
                )
              else if (innings.runsNeeded != null)
                Text(
                  '${innings.battingTeam} need ${innings.runsNeeded} from ${innings.ballsRemaining} ball${innings.ballsRemaining == 1 ? '' : 's'} · RRR ${innings.requiredRunRate?.toStringAsFixed(1) ?? '-'}',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: c.heroAccentGreen,
                        fontWeight: FontWeight.w600,
                      ),
                )
              else
                Text(
                  state.config.isTestMatch || innings.oversLimit <= 0
                      ? 'CRR ${innings.currentRunRate.toStringAsFixed(2)}'
                      : 'CRR ${innings.currentRunRate.toStringAsFixed(2)} · ${innings.ballsRemaining} ball${innings.ballsRemaining == 1 ? '' : 's'} left',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: c.heroInkSecondary,
                      ),
                ),
            ],
          ),
        ),

        if (mvp != null) ...[
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    'Match MVP',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _showMvpFormulaSheet(context),
                  style: TextButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    minimumSize: const Size(0, 32),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: Icon(
                    Icons.info_outline_rounded,
                    size: 14,
                    color: c.inkSecondary,
                  ),
                  label: Text(
                    'Formula',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          fontSize: 11.5,
                          color: c.inkSecondary,
                        ),
                  ),
                ),
              ],
            ),
          ),
          CreasePressable(
            onTap: () => _openPlayer(
              context,
              name: mvp.name,
              playerId: mvp.playerId,
              teams: _teamsForPlayer(mvp.playerId, mvp.name),
            ),
            borderRadius: BorderRadius.circular(CreaseRadius.card),
            child: GlassSurface(
              borderColor: c.milestoneGold.withValues(alpha: 0.34),
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      CreasePlayerAvatar(
                        name: mvp.name,
                        size: 42,
                        highlighted: true,
                      ),
                      Positioned(
                        right: -3,
                        bottom: -3,
                        child: Container(
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            color: c.milestoneGold,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: c.surfaceGlass,
                              width: 1.8,
                            ),
                          ),
                          child: Icon(
                            Icons.emoji_events_rounded,
                            size: 10,
                            color: c.onMilestoneGold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          mvp.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '${mvp.runs} (${mvp.ballsFaced}) · ${mvp.wickets} wkt${mvp.wickets == 1 ? '' : 's'} · ${mvp.fieldingDismissals} fielding',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    flex: 2,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerEnd,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: c.milestoneGoldSoft,
                          borderRadius: BorderRadius.circular(
                            CreaseRadius.badge,
                          ),
                        ),
                        child: CreaseCountUpText(
                          value: mvp.mvpPoints,
                          suffix: ' pts',
                          style: creaseNumeralStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: c.milestoneGold,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: c.inkSecondary,
                  ),
                ],
              ),
            ),
          ),
        ],

        if (allBatters.isNotEmpty || allBowlers.isNotEmpty) ...[
          const SizedBox(height: 16),
          const ScorecardSectionTitle('Top performers'),
          GlassSurface(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final entry in allBatters.take(2))
                  InkWell(
                    borderRadius: BorderRadius.circular(CreaseRadius.badge),
                    onTap: () => _openPlayer(
                      context,
                      name: entry.stat.name,
                      playerId: entry.stat.playerId,
                      teams: [entry.team],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 5,
                            child: Text(
                              entry.stat.isOut
                                  ? entry.stat.name
                                  : '${entry.stat.name} *',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            flex: 4,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerEnd,
                              child: Text(
                                '${entry.stat.runs} (${entry.stat.balls}) · SR ${entry.stat.strikeRate.toStringAsFixed(0)}',
                                maxLines: 1,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 16,
                            color: c.inkSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                if (allBatters.isNotEmpty && allBowlers.isNotEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6),
                    child: Divider(height: 10),
                  ),
                for (final entry in allBowlers.take(2))
                  InkWell(
                    borderRadius: BorderRadius.circular(CreaseRadius.badge),
                    onTap: () => _openPlayer(
                      context,
                      name: entry.stat.name,
                      playerId: entry.stat.playerId,
                      teams: [entry.team],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 5,
                            child: Text(
                              entry.stat.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            flex: 4,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerEnd,
                              child: Text(
                                '${entry.stat.figuresText} · Econ ${entry.stat.economy.toStringAsFixed(1)}',
                                maxLines: 1,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 16,
                            color: c.inkSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],

        // Match Info & Squads (interactive player pills)
        const SizedBox(height: 16),
        const ScorecardSectionTitle('Match info & squads'),
        GlassSurface(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _InfoRow(
                'Format',
                state.config.isTestMatch || state.config.oversLimit <= 0
                    ? '${state.config.formatLabel} (Unlimited overs)'
                    : '${state.config.formatLabel} (${state.config.oversLimit} overs)',
              ),
              const Divider(height: 14),
              _InfoRow('Players / side', '${state.config.playersPerSide}'),
              const Divider(height: 14),
              _InfoRow(
                'Status',
                state.unsyncedCount == 0
                    ? 'Backed up'
                    : 'Offline · ${_formatPendingCount(state.unsyncedCount)} pending',
              ),
              if (state.config.teamAPlayerIds.isNotEmpty) ...[
                const Divider(height: 18),
                Text(
                  state.config.teamA,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final id in state.config.teamAPlayerIds)
                      if ((state.resolvedPlayerNames[id] ?? '').isNotEmpty)
                        _SquadPlayerPill(
                          name: state.resolvedPlayerNames[id]!,
                          onTap: () => _openPlayer(
                            context,
                            name: state.resolvedPlayerNames[id]!,
                            playerId: id,
                            teams: [state.config.teamA],
                          ),
                        ),
                  ],
                ),
              ],
              if (state.config.teamBPlayerIds.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  state.config.teamB,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final id in state.config.teamBPlayerIds)
                      if ((state.resolvedPlayerNames[id] ?? '').isNotEmpty)
                        _SquadPlayerPill(
                          name: state.resolvedPlayerNames[id]!,
                          onTap: () => _openPlayer(
                            context,
                            name: state.resolvedPlayerNames[id]!,
                            playerId: id,
                            teams: [state.config.teamB],
                          ),
                        ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _SquadPlayerPill extends StatelessWidget {
  const _SquadPlayerPill({required this.name, required this.onTap});
  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    return Material(
      color: c.surfaceKey,
      borderRadius: BorderRadius.circular(CreaseRadius.badge),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(CreaseRadius.badge),
            border: Border.all(color: c.hairlineSubtle),
          ),
          child: Text(
            name,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: c.inkPrimary,
                  fontWeight: FontWeight.w500,
                ),
          ),
        ),
      ),
    );
  }
}

class _OverviewScoreRow extends StatelessWidget {
  const _OverviewScoreRow({
    required this.team,
    required this.score,
    required this.overs,
    required this.isActive,
  });

  final String team;
  final String score;
  final String overs;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          flex: 3,
          child: Text(
            team,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                  color: isActive ? c.heroInkPrimary : c.heroInkSecondary,
                ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          flex: 2,
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerEnd,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    score,
                    maxLines: 1,
                    style: creaseNumeralStyle(
                      fontSize: 24,
                      fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                      color: isActive ? c.heroInkPrimary : c.heroInkSecondary,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    overs,
                    maxLines: 1,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: c.heroInkSecondary,
                          fontSize: 12.5,
                        ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
      ],
    );
  }
}
