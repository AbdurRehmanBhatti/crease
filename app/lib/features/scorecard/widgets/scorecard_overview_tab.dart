import 'package:flutter/material.dart';

import '../../../domain/models.dart';
import '../../../domain/stats_engine.dart';
import '../../../theme/crease_theme.dart';
import '../../../widgets/crease_ui.dart';
import '../../../widgets/glass_surface.dart';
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
      for (final inn in state.allInnings) ...inn.batters,
    ]..sort((a, b) => b.runs.compareTo(a.runs));
    final allBowlers = [
      for (final inn in state.allInnings) ...inn.bowlers,
    ]..sort((a, b) {
        final w = b.wickets.compareTo(a.wickets);
        return w != 0 ? w : a.economy.compareTo(b.economy);
      });
    final topBatters = allBatters;
    final topBowlers = allBowlers;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
      children: [
        // Hero score summary (shows both teams cleanly)
        GlassSurface(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${state.config.title} · ${state.config.formatLabel}',
                style: Theme.of(context).textTheme.labelMedium,
              ),
              if (state.config.tossSummary != null) ...[
                const SizedBox(height: 4),
                Text(
                  state.config.tossSummary!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: c.inkSecondary,
                        fontSize: 12,
                      ),
                ),
              ],
              const SizedBox(height: 10),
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
                  const SizedBox(height: 6),
                ],
              const SizedBox(height: 8),
              if (state.resultSummary != null)
                Text(
                  state.resultSummary!,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(color: c.pitchGreen),
                )
              else if (innings.runsNeeded != null)
                Text(
                  '${innings.battingTeam} need ${innings.runsNeeded} from ${innings.ballsRemaining} balls · RRR ${innings.requiredRunRate?.toStringAsFixed(1) ?? '-'}',
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: c.pitchGreen, fontWeight: FontWeight.w600),
                )
              else
                Text(
                  state.config.isTestMatch || innings.oversLimit <= 0
                      ? 'CRR ${innings.currentRunRate.toStringAsFixed(2)}'
                      : 'CRR ${innings.currentRunRate.toStringAsFixed(2)} · ${innings.ballsRemaining} balls left',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
            ],
          ),
        ),

        if (mvp != null) ...[
          const SizedBox(height: 16),
          const ScorecardSectionTitle('Match MVP'),
          GlassSurface(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CreaseTeamBadge(
                  name: mvp.name,
                  size: 40,
                  highlighted: true,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        mvp.name,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '${mvp.runs} (${mvp.ballsFaced}) · ${mvp.wickets} wkts · ${mvp.fieldingDismissals} fielding',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                Text(
                  '${mvp.mvpPoints} pts',
                  style: creaseNumeralStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: c.pitchGreen,
                  ),
                ),
              ],
            ),
          ),
        ],

        if (topBatters.isNotEmpty || topBowlers.isNotEmpty) ...[
          const SizedBox(height: 16),
          const ScorecardSectionTitle('Top performers'),
          GlassSurface(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final b in topBatters.take(2))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          b.isOut ? b.name : '${b.name} *',
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                        Text(
                          '${b.runs} (${b.balls}) · SR ${b.strikeRate.toStringAsFixed(0)}',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ],
                    ),
                  ),
                if (topBatters.isNotEmpty && topBowlers.isNotEmpty)
                  const Divider(height: 16),
                for (final bw in topBowlers.take(2))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          bw.name,
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                        Text(
                          '${bw.figuresText} · Econ ${bw.economy.toStringAsFixed(1)}',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],

        // Match Info & Squads (cleanly integrated so there's no empty Info tab)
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
                    : 'Offline · ${state.unsyncedCount} pending',
              ),
              if (state.config.teamAPlayerIds.isNotEmpty) ...[
                const Divider(height: 16),
                Text(state.config.teamA,
                    style: Theme.of(context).textTheme.labelMedium),
                const SizedBox(height: 6),
                Text(
                  state.config.teamAPlayerIds
                      .map((id) => state.resolvedPlayerNames[id] ?? '')
                      .where((n) => n.isNotEmpty)
                      .join(' · '),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
              if (state.config.teamBPlayerIds.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(state.config.teamB,
                    style: Theme.of(context).textTheme.labelMedium),
                const SizedBox(height: 6),
                Text(
                  state.config.teamBPlayerIds
                      .map((id) => state.resolvedPlayerNames[id] ?? '')
                      .where((n) => n.isNotEmpty)
                      .join(' · '),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ],
          ),
        ),
      ],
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
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Text(
            team,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                  color: isActive ? c.inkPrimary : c.inkSecondary,
                ),
          ),
        ),
        Text(
          score,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                color: isActive ? c.inkPrimary : c.inkSecondary,
              ),
        ),
        const SizedBox(width: 6),
        Text(
          overs,
          style: Theme.of(context).textTheme.bodyMedium,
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
      children: [
        Text(label, style: Theme.of(context).textTheme.bodyMedium),
        Text(value, style: Theme.of(context).textTheme.titleSmall),
      ],
    );
  }
}
