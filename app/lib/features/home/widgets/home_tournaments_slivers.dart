import 'package:flutter/material.dart';

import '../../../domain/models.dart';
import '../../../domain/tournament_engine.dart';
import '../../../theme/crease_theme.dart';
import '../../../widgets/crease_ui.dart';
import '../../../widgets/glass_surface.dart';

/// Builds the slivers for the `My Tournaments` tab on Home.
List<Widget> buildHomeTournamentsSlivers(
  BuildContext context, {
  required List<Tournament> tournaments,
  required List<DerivedMatchState> tournamentMatches,
  required VoidCallback onCreateTournament,
  required ValueChanged<Tournament> onOpenTournament,
}) {
  final c = context.crease;
  if (tournaments.isEmpty) {
    return [
      SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: GlassSurface(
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
                      Icons.emoji_events_outlined,
                      size: 22,
                      color: c.pitchGreen,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'No tournaments yet',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Group fixtures together to track standings, points, and Net Run Rate.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: onCreateTournament,
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('New tournament'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ];
  }

  // Pre-group matches by tournamentId once in O(M) instead of scanning all
  // tournament matches inside itemBuilder on every scroll frame.
  final matchesByTournamentId = <String, List<DerivedMatchState>>{};
  for (final m in tournamentMatches) {
    final tid = m.config.tournamentId;
    if (tid != null && tid.isNotEmpty) {
      (matchesByTournamentId[tid] ??= <DerivedMatchState>[]).add(m);
    }
  }

  return [
    SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
        child: Text(
          '${tournaments.length} tournament${tournaments.length == 1 ? '' : 's'}',
          style: Theme.of(context).textTheme.labelMedium,
        ),
      ),
    ),
    SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 96),
      sliver: SliverList.separated(
        itemCount: tournaments.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final t = tournaments[index];
          final tMatches =
              matchesByTournamentId[t.id] ?? const <DerivedMatchState>[];
          final overview = TournamentEngine.deriveOverview(t, tMatches);
          final subtitle = overview.champion != null
              ? 'Champion: ${overview.champion} · ${t.formatLabel}'
              : overview.totalPlannedMatches > 0
                  ? '${t.structure.shortLabel} · ${overview.completedTotalCount}/${overview.totalPlannedMatches} matches · ${t.formatLabel}'
                  : '${t.teams.length} team${t.teams.length == 1 ? '' : 's'} · ${tMatches.length} match${tMatches.length == 1 ? '' : 'es'} · ${t.formatLabel}';
          return CreasePressable(
            onTap: () => onOpenTournament(t),
            child: GlassSurface(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CreaseTournamentBadge(
                    size: 40,
                    hasChampion: overview.champion != null,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: overview.champion != null
                                        ? c.pitchGreen
                                        : c.inkSecondary,
                                    fontWeight: overview.champion != null
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                  ),
                        ),
                        if ((t.location != null && t.location!.isNotEmpty) ||
                            t.dateRangeLabel != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            [
                              if (t.location != null && t.location!.isNotEmpty)
                                t.location!,
                              if (t.dateRangeLabel != null) t.dateRangeLabel!,
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: c.inkSecondary),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: c.inkSecondary,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  ];
}
