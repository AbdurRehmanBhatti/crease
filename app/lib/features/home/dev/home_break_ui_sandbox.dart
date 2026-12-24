import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../data/sample_match.dart';
import '../../../domain/cricket_engine.dart';
import '../../../domain/match_summary.dart';
import '../../../domain/models.dart';
import '../../../domain/tournament_engine.dart';
import '../../../domain/user_profile.dart';
import '../../../theme/crease_theme.dart';
import '../../scoring/dev/scoring_break_ui_sandbox.dart';
import '../widgets/home_match_cards.dart';
import '../widgets/home_matches_widgets.dart';
import '../widgets/home_shell_widgets.dart';
import '../widgets/home_tournaments_slivers.dart';

enum HomeBreakPreset { demo, worstCase, empty, tournaments }

/// Dev-only fixtures for stress-testing `HomeScreen` (header, filter rail,
/// upcoming/live/paused/completed cards, month archive, tournaments, dock,
/// and Now Scoring pill).
class HomeBreakUiFixtures {
  HomeBreakUiFixtures._();

  static MatchSummaryEntry demoLive() {
    final d = CricketEngine.derive(
      SampleMatchSeed.config(),
      SampleMatchSeed.events(),
    );
    return MatchSummaryEntry.fromDerived(d);
  }

  static MatchSummaryEntry worstCaseLive() =>
      MatchSummaryEntry.fromDerived(ScoringBreakUiFixtures.worstCaseLive());

  static MatchSummaryEntry worstCasePaused() {
    final oldTime = DateTime.now().subtract(const Duration(days: 12));
    final cfg = MatchConfig(
      id: '00000000-0000-4000-8000-000000007777',
      teamA: '🏏 Gulberg Gymkhana Warriors XI — Lahore Central',
      teamB: 'نور الهدى کرکٹ کلب — Rawalpindi Cantt',
      oversLimit: 50,
      playersPerSide: 11,
      formatLabel: '50-OVER ODI',
      visibility: BroadcastVisibility.public,
      createdAt: oldTime,
    );
    final events = [
      BallEvent(
        id: 'stale-1',
        matchId: cfg.id,
        inningsNumber: 1,
        sequenceNumber: 1,
        strikerId: 'p1',
        nonStrikerId: 'p2',
        bowlerId: 'b1',
        runsOffBat: 4,
        synced: false,
        createdAt: oldTime,
      ),
    ];
    return MatchSummaryEntry.fromDerived(CricketEngine.derive(cfg, events));
  }

  static MatchSummaryEntry worstCaseUpcoming() {
    final cfg = MatchConfig(
      id: '00000000-0000-4000-8000-000000008888',
      teamA: '🏏 Gulberg Gymkhana Warriors XI — Lahore Central',
      teamB: 'نور الهدى کرکٹ کلب — Rawalpindi Cantt',
      oversLimit: 50,
      playersPerSide: 11,
      formatLabel: '50-OVER ODI',
      visibility: BroadcastVisibility.public,
      venue: 'Gaddafi Stadium Outer Ground Pitch #4, Gulberg III, Lahore',
      scheduledAt: DateTime.now().add(const Duration(days: 3, hours: 5)),
      createdAt: DateTime.now(),
    );
    return MatchSummaryEntry.fromDerived(CricketEngine.derive(cfg, const []));
  }

  static MatchSummaryEntry worstCaseCompleted() => MatchSummaryEntry.fromDerived(
        ScoringBreakUiFixtures.worstCaseCompleted(),
      );

  static List<Tournament> worstCaseTournaments() => [
        Tournament(
          id: 't-worst-1',
          name: '🏆 All-Punjab Winter Night Tape-Ball Champions League 2026',
          formatLabel: '50-OVER ODI',
          oversLimit: 50,
          playersPerSide: 11,
          entries: [
            TournamentTeamEntry(
              id: 'e1',
              tournamentId: 't-worst-1',
              adHocName: '🏏 Gulberg Gymkhana Warriors XI — Lahore Central',
              createdAt: DateTime(2026, 11, 20),
            ),
            TournamentTeamEntry(
              id: 'e2',
              tournamentId: 't-worst-1',
              adHocName: 'نور الهدى کرکٹ کلب — Rawalpindi Cantt',
              createdAt: DateTime(2026, 11, 20),
            ),
          ],
          location: 'Model Town Park Ground & Gaddafi Annex, Lahore',
          startDate: DateTime(2026, 12, 1),
          endDate: DateTime(2026, 12, 31),
          createdAt: DateTime(2026, 11, 20),
        ),
      ];
}

/// Dev-only sandbox for flipping `HomeScreen` widgets between Demo, Worst case,
/// Empty, and Tournaments presets. Never mounted in release builds.
class HomeBreakUiSandbox extends StatefulWidget {
  const HomeBreakUiSandbox({
    super.key,
    this.initialPreset = HomeBreakPreset.demo,
  });

  final HomeBreakPreset initialPreset;

  @override
  State<HomeBreakUiSandbox> createState() => _HomeBreakUiSandboxState();
}

class _HomeBreakUiSandboxState extends State<HomeBreakUiSandbox> {
  late HomeBreakPreset _preset = widget.initialPreset;
  HomeMatchFilter _filter = HomeMatchFilter.all;

  @override
  Widget build(BuildContext context) {
    assert(kDebugMode, 'HomeBreakUiSandbox is dev-only.');
    final c = context.crease;
    final isWorst = _preset == HomeBreakPreset.worstCase;
    final isTournaments = _preset == HomeBreakPreset.tournaments;
    final profile = isWorst
        ? const UserProfile(
            displayName: '🦊 Aleksandra Wiśniewska-Kowalczyk',
          )
        : const UserProfile(displayName: 'Babar Azam');

    final slivers = <Widget>[
      HomeHeaderSliver(
        navIndex: isTournaments ? 3 : 0,
        heading: isTournaments
            ? 'My Tournaments'
            : (isWorst ? 'Crease · Lahore Central' : 'Crease'),
        profile: profile,
        isGuestAccount: isWorst,
        onOpenSearch: () {},
        onOpenProfile: () {},
      ),
    ];

    if (isTournaments) {
      slivers.addAll(
        buildHomeTournamentsSlivers(
          context,
          tournaments: HomeBreakUiFixtures.worstCaseTournaments(),
          tournamentMatches: [ScoringBreakUiFixtures.worstCaseCompleted()],
          onCreateTournament: () {},
          onOpenTournament: (_) {},
        ),
      );
    } else if (_preset == HomeBreakPreset.empty) {
      slivers.addAll(
        buildHomeTournamentsSlivers(
          context,
          tournaments: const [],
          tournamentMatches: const [],
          onCreateTournament: () {},
          onOpenTournament: (_) {},
        ),
      );
    } else if (_preset == HomeBreakPreset.demo) {
      final live = HomeBreakUiFixtures.demoLive();
      slivers.add(
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 140),
          sliver: SliverList.list(
            children: [
              HomeMatchScoreCard(
                match: live,
                onTap: () {},
                onOpenScoring: () {},
                onOpenScorecard: () {},
                onToggleVisibility: () {},
                onDelete: () {},
              ),
            ],
          ),
        ),
      );
    } else {
      final live = HomeBreakUiFixtures.worstCaseLive();
      final paused = HomeBreakUiFixtures.worstCasePaused();
      final upcoming = HomeBreakUiFixtures.worstCaseUpcoming();
      final completed = HomeBreakUiFixtures.worstCaseCompleted();
      slivers.add(
        SliverToBoxAdapter(
          child: HomeMatchFilterRail(
            selected: _filter,
            liveCount: 12,
            upcomingCount: 45,
            completedCount: 1284,
            onSelected: (f) => setState(() => _filter = f),
          ),
        ),
      );
      slivers.add(
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 150),
          sliver: SliverList.list(
            children: [
              HomeMatchScoreCard(
                match: live,
                onTap: () {},
                onOpenScoring: () {},
                onOpenScorecard: () {},
                onToggleVisibility: () {},
                onDelete: () {},
              ),
              const SizedBox(height: 12),
              HomeMatchScoreCard(
                match: paused,
                onTap: () {},
                onOpenScoring: () {},
                onOpenScorecard: () {},
                onToggleVisibility: () {},
                onDelete: () {},
              ),
              const SizedBox(height: 12),
              HomeUpcomingMatchCard(
                match: upcoming,
                onTap: () {},
                onShare: () {},
                onToggleVisibility: () {},
                onDelete: () {},
              ),
              const SizedBox(height: 12),
              CompletedMonthGroupCard(
                monthLabel: 'December 2026',
                matches: [completed],
                onOpenScorecard: (_) {},
                onOpenScoring: (_) {},
                onDelete: (_) {},
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: c.ground,
      body: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: CustomScrollView(slivers: slivers),
          ),
          // Bottom dock + Now Scoring pill (on worstCase / tournaments)
          Positioned(
            left: 0,
            right: 0,
            bottom: 36,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isWorst || isTournaments)
                  CreaseNowScoringPill(
                    teamName: '🏏 Gulberg Gymkhana Warriors XI — Lahore Central',
                    scoreText: '387/9',
                    oversText: '49.5',
                    onResume: () {},
                  ),
                CreaseBottomNav(
                  selectedIndex: isTournaments ? 3 : 0,
                  hasActiveLive: true,
                  onSelect: (_) {},
                ),
              ],
            ),
          ),
          // Plain dev-only toggle fixed at bottom-center
          Positioned(
            left: 12,
            right: 12,
            bottom: 6,
            child: Center(
              child: Material(
                color: const Color(0xFFE5E7EB),
                borderRadius: BorderRadius.circular(999),
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final entry in const [
                          (HomeBreakPreset.demo, 'Demo'),
                          (HomeBreakPreset.worstCase, 'Worst'),
                          (HomeBreakPreset.empty, 'Empty'),
                          (HomeBreakPreset.tournaments, 'Tournaments'),
                        ])
                          GestureDetector(
                            onTap: () => setState(() => _preset = entry.$1),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: _preset == entry.$1
                                    ? Colors.white
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                entry.$2,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF111827),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
