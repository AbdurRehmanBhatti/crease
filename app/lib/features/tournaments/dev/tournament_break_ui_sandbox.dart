import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../domain/cricket_engine.dart';
import '../../../domain/models.dart';
import '../../../domain/stats_engine.dart';
import '../../../domain/tournament_engine.dart';
import '../../../theme/crease_theme.dart';
import '../../../widgets/crease_ui.dart';
import '../widgets/tournament_fixtures_tab.dart';
import '../widgets/tournament_standings_tab.dart';
import '../widgets/tournament_teams_tab.dart';

enum TournamentBreakPreset { demo, worstCase, empty, singleTeam }

/// Dev-only fixtures for stress-testing `TournamentDetailScreen` across
/// Standings, Fixtures, and Teams tabs.
class TournamentBreakUiFixtures {
  TournamentBreakUiFixtures._();

  static const _tId = '00000000-0000-4000-8000-000000006666';

  static ({
    Tournament tournament,
    List<DerivedMatchState> matches,
    TournamentOverview overview,
    PlayerCareerStats? mvp,
  }) demo() {
    final now = DateTime(2026, 12, 10);
    final t = Tournament(
      id: _tId,
      name: 'Lahore Winter Cup',
      location: 'Model Town, Lahore',
      startDate: DateTime(2026, 12, 1),
      endDate: DateTime(2026, 12, 20),
      oversLimit: 10,
      playersPerSide: 11,
      formatLabel: 'T10',
      structure: TournamentStructure.leagueKnockout,
      knockoutQualifiers: 2,
      entries: [
        TournamentTeamEntry(
          id: 'd1',
          tournamentId: _tId,
          adHocName: 'LHR Lions',
          createdAt: now,
        ),
        TournamentTeamEntry(
          id: 'd2',
          tournamentId: _tId,
          adHocName: 'KHI Kites',
          createdAt: now,
        ),
        TournamentTeamEntry(
          id: 'd3',
          tournamentId: _tId,
          adHocName: 'ISB Eagles',
          createdAt: now,
        ),
      ],
      createdAt: now,
    );
    final overview = TournamentEngine.deriveOverview(t, const []);
    return (tournament: t, matches: const [], overview: overview, mvp: null);
  }

  static ({
    Tournament tournament,
    List<DerivedMatchState> matches,
    TournamentOverview overview,
    PlayerCareerStats? mvp,
  }) empty() {
    final now = DateTime(2026, 12, 10);
    final t = Tournament(
      id: _tId,
      name: 'Empty Cup',
      oversLimit: 10,
      formatLabel: 'T10',
      structure: TournamentStructure.leagueKnockout,
      entries: const [],
      createdAt: now,
    );
    final overview = TournamentEngine.deriveOverview(t, const []);
    return (tournament: t, matches: const [], overview: overview, mvp: null);
  }

  static ({
    Tournament tournament,
    List<DerivedMatchState> matches,
    TournamentOverview overview,
    PlayerCareerStats? mvp,
  }) singleTeam() {
    final now = DateTime(2026, 12, 10);
    final t = Tournament(
      id: _tId,
      name: 'Solo Entry Cup',
      oversLimit: 10,
      formatLabel: 'T10',
      structure: TournamentStructure.leagueKnockout,
      knockoutQualifiers: 2,
      entries: [
        TournamentTeamEntry(
          id: 's1',
          tournamentId: _tId,
          adHocName: 'J',
          createdAt: now,
        ),
      ],
      createdAt: now,
    );
    final overview = TournamentEngine.deriveOverview(t, const []);
    return (tournament: t, matches: const [], overview: overview, mvp: null);
  }

  static ({
    Tournament tournament,
    List<DerivedMatchState> matches,
    TournamentOverview overview,
    PlayerCareerStats? mvp,
  }) worstCase() {
    final now = DateTime(2026, 12, 24, 14, 0);
    const tA = '🏏 Gulberg Gymkhana Warriors XI — Lahore Central';
    const tB = 'نور الهدى کرکٹ کلب — Rawalpindi Cantt';
    const tC = 'Aleksandra Wiśniewska-Kowalczyk CC';
    const tD = 'Konstantin Oberhauser-Wettstein XI';

    final t = Tournament(
      id: _tId,
      name: '🏆 All-Punjab Winter Night Tape-Ball Champions League 2026',
      location: 'Gaddafi Stadium Outer Ground Pitch #4, Gulberg III, Lahore',
      startDate: DateTime(2026, 12, 1),
      endDate: DateTime(2026, 12, 31),
      oversLimit: 50,
      playersPerSide: 11,
      formatLabel: '50-OVER ODI',
      structure: TournamentStructure.leagueKnockout,
      knockoutQualifiers: 2, // Produces exactly 1 knockout fixture ("1 matches")
      visibility: BroadcastVisibility.public,
      entries: [
        TournamentTeamEntry(
          id: 'w1',
          tournamentId: _tId,
          adHocName: tA,
          createdAt: now,
        ),
        TournamentTeamEntry(
          id: 'w2',
          tournamentId: _tId,
          adHocName: tB,
          createdAt: now,
        ),
        TournamentTeamEntry(
          id: 'w3',
          tournamentId: _tId,
          adHocName: tC,
          createdAt: now,
        ),
        TournamentTeamEntry(
          id: 'w4',
          tournamentId: _tId,
          adHocName: tD,
          createdAt: now,
        ),
      ],
      createdAt: now,
    );

    const p1 = 'p-mvp';
    const p2 = 'p-ns';
    const bw = 'p-bw';
    const names = {
      p1: 'Muhammad Fakhar-ud-Din Al-Qureshi III',
      p2: 'Đặng Thị Ngọc Hân',
      bw: '🦊 Fox',
    };

    // Match 1 (completed league match — high score + big NRR swing)
    final m1Cfg = MatchConfig(
      id: '00000000-0000-4000-8000-000000006601',
      teamA: tA,
      teamB: tB,
      oversLimit: 1,
      playersPerSide: 11,
      formatLabel: '50-OVER ODI',
      tournamentId: _tId,
      tournamentStage: MatchStage.league.name,
      fixtureIndex: 1,
      adHocPlayers: names,
      createdAt: now,
    );
    final m1Events = <BallEvent>[
      for (var i = 1; i <= 6; i++)
        BallEvent(
          id: 'tm1-1-$i',
          matchId: m1Cfg.id,
          inningsNumber: 1,
          sequenceNumber: i,
          strikerId: p1,
          nonStrikerId: p2,
          bowlerId: bw,
          runsOffBat: 6,
          createdAt: now.add(Duration(seconds: i * 10)),
        ),
      for (var i = 1; i <= 6; i++)
        BallEvent(
          id: 'tm1-2-$i',
          matchId: m1Cfg.id,
          inningsNumber: 2,
          sequenceNumber: 6 + i,
          strikerId: bw,
          nonStrikerId: p2,
          bowlerId: p1,
          runsOffBat: 0,
          isWicket: i == 6,
          wicketType: i == 6 ? WicketType.bowled : null,
          dismissedBatterId: i == 6 ? bw : null,
          createdAt: now.add(Duration(minutes: 1, seconds: i * 10)),
        ),
    ];

    // Match 2 (live league match)
    final m2Cfg = MatchConfig(
      id: '00000000-0000-4000-8000-000000006602',
      teamA: tC,
      teamB: tD,
      oversLimit: 50,
      playersPerSide: 11,
      formatLabel: '50-OVER ODI',
      tournamentId: _tId,
      tournamentStage: MatchStage.league.name,
      fixtureIndex: 2,
      adHocPlayers: names,
      createdAt: DateTime.now(),
    );
    final m2Events = <BallEvent>[
      for (var i = 1; i <= 4; i++)
        BallEvent(
          id: 'tm2-1-$i',
          matchId: m2Cfg.id,
          inningsNumber: 1,
          sequenceNumber: i,
          strikerId: p1,
          nonStrikerId: p2,
          bowlerId: bw,
          runsOffBat: 6,
          createdAt: DateTime.now(),
        ),
    ];

    // Match 3 (scheduled league match with long venue & countdown)
    final m3Cfg = MatchConfig(
      id: '00000000-0000-4000-8000-000000006603',
      teamA: tA,
      teamB: tC,
      oversLimit: 50,
      playersPerSide: 11,
      formatLabel: '50-OVER ODI',
      tournamentId: _tId,
      tournamentStage: MatchStage.league.name,
      fixtureIndex: 3,
      venue: 'Gaddafi Stadium Outer Ground Pitch #4, Gulberg III, Lahore',
      scheduledAt: DateTime.now().add(const Duration(days: 2, hours: 4)),
      createdAt: now,
    );

    // Match 4 (completed Final so champion banner renders too!)
    final m4Cfg = MatchConfig(
      id: '00000000-0000-4000-8000-000000006604',
      teamA: tA,
      teamB: tB,
      oversLimit: 1,
      playersPerSide: 11,
      formatLabel: '50-OVER ODI',
      tournamentId: _tId,
      tournamentStage: MatchStage.finalMatch.name,
      fixtureIndex: 7,
      adHocPlayers: names,
      createdAt: now,
    );

    final matches = [
      CricketEngine.derive(m1Cfg, m1Events),
      CricketEngine.derive(m2Cfg, m2Events),
      CricketEngine.derive(m3Cfg, const []),
      CricketEngine.derive(m4Cfg, m1Events),
    ];
    final overview = TournamentEngine.deriveOverview(
      t,
      matches,
      forceUnlockKnockouts: false,
    );
    final mvpList = StatsEngine.byMvp(
      StatsEngine.derive(matches, playerNamesById: names),
    );
    return (
      tournament: t,
      matches: matches,
      overview: overview,
      mvp: mvpList.isNotEmpty ? mvpList.first : null,
    );
  }
}

/// Dev-only sandbox for flipping `TournamentDetailScreen` tabs between Demo,
/// Worst case, Empty, and Single-team fixtures. Never mounted in release.
class TournamentBreakUiSandbox extends StatefulWidget {
  const TournamentBreakUiSandbox({
    super.key,
    this.initialPreset = TournamentBreakPreset.demo,
    this.initialTab = 0,
  });

  final TournamentBreakPreset initialPreset;
  final int initialTab;

  @override
  State<TournamentBreakUiSandbox> createState() =>
      _TournamentBreakUiSandboxState();
}

class _TournamentBreakUiSandboxState extends State<TournamentBreakUiSandbox>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController = TabController(
    length: 3,
    vsync: this,
    initialIndex: widget.initialTab,
  );
  late TournamentBreakPreset _preset = widget.initialPreset;

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    assert(kDebugMode, 'TournamentBreakUiSandbox is dev-only.');
    final c = context.crease;
    final bundle = switch (_preset) {
      TournamentBreakPreset.demo => TournamentBreakUiFixtures.demo(),
      TournamentBreakPreset.worstCase => TournamentBreakUiFixtures.worstCase(),
      TournamentBreakPreset.empty => TournamentBreakUiFixtures.empty(),
      TournamentBreakPreset.singleTeam =>
        TournamentBreakUiFixtures.singleTeam(),
    };
    final t = bundle.tournament;
    final overview = bundle.overview;
    final mvp = bundle.mvp;

    return Scaffold(
      backgroundColor: c.ground,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              [
                '${t.structure.shortLabel} · ${t.formatLabel} · ${t.teams.length} team${t.teams.length == 1 ? '' : 's'}',
                if (t.location != null && t.location!.isNotEmpty) t.location!,
                if (t.dateRangeLabel != null) t.dateRangeLabel!,
              ].join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Share tournament',
            icon: const Icon(Icons.share_rounded, size: 20),
            onPressed: () {},
          ),
          IconButton(
            tooltip: 'Tournament options',
            icon: const Icon(Icons.more_horiz_rounded, size: 22),
            onPressed: () {},
          ),
        ],
        bottom: CreaseTabBarPill(
          labels: const ['Standings', 'Fixtures', 'Teams'],
          controller: _tabController,
        ),
      ),
      body: Stack(
        children: [
          SafeArea(
            top: false,
            child: TabBarView(
              controller: _tabController,
              children: [
                TournamentStandingsTab(
                  tournament: t,
                  overview: overview,
                  tournamentMvp: mvp,
                  onAddTeams: () {},
                  onTapFixture: (_) {},
                  onUnlockKnockoutsEarly: () {},
                  onTapTeam: (_) {},
                  onTapMvp: mvp != null ? () {} : null,
                ),
                TournamentFixturesTab(
                  tournament: t,
                  overview: overview,
                  tournamentMvp: mvp,
                  onAddTeams: () {},
                  onTapFixture: (_) {},
                  onTapExtraMatch: (_) {},
                  onDiscardLiveMatch: (_, _) {},
                  onUnlockKnockoutsEarly: () {},
                  onScheduleFixture: (_) {},
                  onShareSchedule: (_) {},
                  onRescheduleMatch: (_) {},
                  onCancelSchedule: (_, _) {},
                ),
                TournamentTeamsTab(
                  tournament: t,
                  canEditTeams: true,
                  playedTeams: const {},
                  onAddTeam: () {},
                  onRemoveTeam: (_) {},
                  onAddPlayer: (_) {},
                  onRenamePlayer: (_, _) {},
                  onRemovePlayer: (_, _) {},
                  onOpenTeam: (_) {},
                ),
              ],
            ),
          ),
          // Plain dev-only toggle fixed at bottom-center
          Positioned(
            left: 12,
            right: 12,
            bottom: 8,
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
                          (TournamentBreakPreset.demo, 'Demo'),
                          (TournamentBreakPreset.worstCase, 'Worst'),
                          (TournamentBreakPreset.empty, 'Empty'),
                          (TournamentBreakPreset.singleTeam, '1 Team'),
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
