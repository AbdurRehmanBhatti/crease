import 'package:crease/data/local_event_store.dart';
import 'package:crease/domain/cricket_engine.dart';
import 'package:crease/domain/live_feed.dart';
import 'package:crease/domain/match_insights.dart';
import 'package:crease/domain/models.dart';
import 'package:crease/domain/stats_engine.dart';
import 'package:crease/domain/tournament_engine.dart';
import 'package:crease/features/live/widgets/live_broadcast_toggle.dart';
import 'package:crease/features/scorecard/match_schedule_poster.dart';
import 'package:crease/features/scorecard/pre_match_view.dart';
import 'package:crease/features/tournaments/widgets/tournament_fixture_card.dart';
import 'package:crease/theme/crease_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

BallEvent _ball({
  required String id,
  required String matchId,
  int innings = 1,
  required int seq,
  int runsOffBat = 0,
  bool isWicket = false,
}) =>
    BallEvent(
      id: id,
      matchId: matchId,
      inningsNumber: innings,
      sequenceNumber: seq,
      strikerId: 'p1',
      nonStrikerId: 'p2',
      bowlerId: 'b1',
      runsOffBat: runsOffBat,
      isWicket: isWicket,
      wicketType: isWicket ? WicketType.bowled : null,
      dismissedBatterId: isWicket ? 'p1' : null,
      createdAt: DateTime.fromMillisecondsSinceEpoch(1764300000000 + seq * 1000),
    );

DerivedMatchState _completed1OverMatch({
  required String id,
  required String teamA,
  required String teamB,
  String? teamAId,
  String? teamBId,
  required int runsInn1,
  required int runsInn2,
  bool abandoned = false,
  required int createdAtMs,
}) {
  final cfg = MatchConfig(
    id: id,
    teamA: teamA,
    teamB: teamB,
    teamAId: teamAId,
    teamBId: teamBId,
    oversLimit: 1,
    playersPerSide: 6,
    formatLabel: '1OV',
    declaredInnings: abandoned ? const [-1] : const [],
    createdAt: DateTime.fromMillisecondsSinceEpoch(createdAtMs),
  );
  if (abandoned) {
    return CricketEngine.derive(cfg, const []);
  }
  final events = <BallEvent>[
    for (var s = 1; s <= 6; s++)
      _ball(
        id: '$id-1-$s',
        matchId: id,
        innings: 1,
        seq: s,
        runsOffBat: s == 1 ? runsInn1 : 0,
      ),
    for (var s = 1; s <= 6; s++)
      _ball(
        id: '$id-2-$s',
        matchId: id,
        innings: 2,
        seq: s,
        runsOffBat: s == 1 ? runsInn2 : 0,
      ),
  ];
  return CricketEngine.derive(cfg, events);
}

void main() {
  group('MatchConfig scheduling & formatting', () {
    test('round-trips scheduled_at and started_at and preserves merge safety', () {
      final created = DateTime.fromMillisecondsSinceEpoch(1796000000000);
      final kickoff = DateTime(2026, 12, 6, 7, 0);
      final cfg = MatchConfig(
        id: 'qgau0482-1111-4444-8888-aaaaaaaaaaaa',
        teamA: 'Bhatti XI',
        teamB: 'Shera XI',
        teamAId: 'team-bhatti',
        teamBId: 'team-shera',
        oversLimit: 8,
        formatLabel: '8OV',
        venue: 'Bahria Town Phase 7',
        scheduledAt: kickoff,
        createdAt: created,
      );

      expect(cfg.isScheduled, isTrue);
      expect(cfg.shortCode, 'qgau0482');

      final restored = MatchConfig.fromMap(cfg.toMap());
      expect(restored.scheduledAt, kickoff);
      expect(restored.startedAt, isNull);
      expect(restored.isScheduled, isTrue);
      expect(restored.venue, 'Bahria Town Phase 7');

      final startedAt = DateTime(2026, 12, 6, 7, 5);
      final started = restored.copyWith(startedAt: startedAt);
      expect(started.isScheduled, isFalse);
      final restoredStarted = MatchConfig.fromMap(started.toMap());
      expect(restoredStarted.startedAt, startedAt);
      expect(restoredStarted.scheduledAt, kickoff);

      // Older server payload without scheduled_at/started_at preserves local fields
      final legacyPayload = Map<String, Object?>.from(started.toMap())
        ..remove('scheduled_at')
        ..remove('started_at');
      final merged = LocalEventStoreMatchesBalls.mergeRemoteMatchConfig(
        legacyPayload,
        existingLocal: started,
      );
      expect(merged.scheduledAt, kickoff);
      expect(merged.startedAt, startedAt);
    });

    test('formats countdown chips and relative dates cleanly', () {
      final now = DateTime(2026, 12, 1, 9, 0);
      expect(
        MatchConfig.formatCountdownChip(
          DateTime(2026, 12, 6, 19, 0),
          now: now,
        ),
        'In 5d 10h',
      );
      expect(
        MatchConfig.formatCountdownChip(
          DateTime(2026, 12, 1, 11, 30),
          now: now,
        ),
        'In 2h 30m',
      );
      expect(
        MatchConfig.formatCountdownChip(
          DateTime(2026, 12, 1, 8, 55),
          now: now,
        ),
        'Starts shortly',
      );
      expect(
        MatchConfig.formatScheduledCompact(
          DateTime(2026, 12, 2, 7, 0),
          now: now,
        ),
        'Tomorrow · 7:00 AM',
      );
    });
  });

  group('CricketEngine scheduled state machine', () {
    test('derives MatchStatus.scheduled until startedAt or first ball event', () {
      final created = DateTime.fromMillisecondsSinceEpoch(1796000000000);
      final kickoff = DateTime(2026, 12, 6, 7, 0);
      final scheduledCfg = MatchConfig(
        id: 'm-sched',
        teamA: 'Bhatti XI',
        teamB: 'Shera XI',
        oversLimit: 8,
        formatLabel: '8OV',
        scheduledAt: kickoff,
        createdAt: created,
      );

      // 1. Unstarted scheduled match
      final preMatch = CricketEngine.derive(scheduledCfg, const []);
      expect(preMatch.status, MatchStatus.scheduled);

      // 2. Explicit Start Match stamps startedAt -> immediately live
      final startedCfg = scheduledCfg.copyWith(
        startedAt: DateTime(2026, 12, 6, 7, 2),
      );
      final liveAfterStart = CricketEngine.derive(startedCfg, const []);
      expect(liveAfterStart.status, MatchStatus.live);

      // 3. Defensive invariant: if a ball event arrives before startedAt syncs, live wins
      final liveAfterBall = CricketEngine.derive(
        scheduledCfg,
        [_ball(id: 'b1', matchId: 'm-sched', seq: 1, runsOffBat: 4)],
      );
      expect(liveAfterBall.status, MatchStatus.live);

      // 4. Test match scheduled state
      final testScheduled = MatchConfig(
        id: 'm-test-sched',
        teamA: 'Bhatti XI',
        teamB: 'Shera XI',
        oversLimit: 0,
        formatLabel: 'TEST',
        isTestMatch: true,
        scheduledAt: kickoff,
        createdAt: created,
      );
      expect(
        CricketEngine.derive(testScheduled, const []).status,
        MatchStatus.scheduled,
      );

      // 5. Legacy match (scheduledAt == null) stays live
      final legacyCfg = MatchConfig(
        id: 'm-legacy',
        teamA: 'Bhatti XI',
        teamB: 'Shera XI',
        oversLimit: 6,
        formatLabel: '6OV',
        createdAt: created,
      );
      expect(CricketEngine.derive(legacyCfg, const []).status, MatchStatus.live);
    });
  });

  group('StatsEngine & TournamentEngine scheduled exclusions', () {
    test('StatsEngine skips scheduled matches completely', () {
      final scheduled = CricketEngine.derive(
        MatchConfig(
          id: 'm-sched',
          teamA: 'Bhatti XI',
          teamB: 'Shera XI',
          oversLimit: 8,
          formatLabel: '8OV',
          teamAPlayerIds: const ['p1'],
          adHocPlayers: const {'p1': 'Ali'},
          scheduledAt: DateTime(2026, 12, 6, 7, 0),
          createdAt: DateTime.fromMillisecondsSinceEpoch(1796000000000),
        ),
        const [],
      );
      final stats = StatsEngine.derive([scheduled]);
      expect(stats, isEmpty);
    });

    test('Tournament ScheduledFixture marks scheduled separately from live and excludes from standings', () {
      final t = Tournament(
        id: 't1',
        name: 'Winter Cup',
        oversLimit: 8,
        formatLabel: '8OV',
        structure: TournamentStructure.leagueKnockout,
        entries: [
          TournamentTeamEntry(
            id: 'e1',
            tournamentId: 't1',
            teamId: 'ta',
            resolvedTeamName: 'Bhatti XI',
            createdAt: DateTime(2026, 12, 1),
          ),
          TournamentTeamEntry(
            id: 'e2',
            tournamentId: 't1',
            teamId: 'tb',
            resolvedTeamName: 'Shera XI',
            createdAt: DateTime(2026, 12, 1),
          ),
        ],
        createdAt: DateTime(2026, 12, 1),
      );

      final scheduledMatch = CricketEngine.derive(
        MatchConfig(
          id: 'm-tf-1',
          teamA: 'Bhatti XI',
          teamB: 'Shera XI',
          teamAId: 'ta',
          teamBId: 'tb',
          oversLimit: 8,
          formatLabel: '8OV',
          tournamentId: 't1',
          tournamentStage: MatchStage.league.name,
          fixtureIndex: 1,
          scheduledAt: DateTime(2026, 12, 6, 7, 0),
          createdAt: DateTime(2026, 12, 1),
        ),
        const [],
      );

      final overview = TournamentEngine.deriveOverview(t, [scheduledMatch]);
      expect(overview.leagueFixtures.length, 1);
      final f = overview.leagueFixtures.first;
      expect(f.isScheduled, isTrue);
      expect(f.isLive, isFalse);
      expect(f.isCompleted, isFalse);
      expect(overview.completedLeagueCount, 0);
      expect(overview.standings.every((row) => row.played == 0), isTrue);
    });
  });

  group('MatchInsights.headToHead', () {
    test('computes wins across direct and swapped sides plus ties/NR', () {
      final target = MatchConfig(
        id: 'target',
        teamA: 'Bhatti XI',
        teamB: 'Shera XI',
        teamAId: 'ta',
        teamBId: 'tb',
        oversLimit: 8,
        formatLabel: '8OV',
        scheduledAt: DateTime(2026, 12, 6, 7, 0),
        createdAt: DateTime(2026, 12, 1),
      );

      // Direct: Bhatti XI wins (inn1=20, inn2=12)
      final m1 = _completed1OverMatch(
        id: 'm1',
        teamA: 'Bhatti XI',
        teamB: 'Shera XI',
        teamAId: 'ta',
        teamBId: 'tb',
        runsInn1: 20,
        runsInn2: 12,
        createdAtMs: 1795000000000,
      );
      // Swapped: Shera XI (teamA) beats Bhatti XI (teamB)
      final m2 = _completed1OverMatch(
        id: 'm2',
        teamA: 'Shera XI',
        teamB: 'Bhatti XI',
        teamAId: 'tb',
        teamBId: 'ta',
        runsInn1: 18,
        runsInn2: 10,
        createdAtMs: 1795500000000,
      );
      // Swapped: Bhatti XI (teamB) beats Shera XI (teamA)
      final m3 = _completed1OverMatch(
        id: 'm3',
        teamA: 'Shera XI',
        teamB: 'Bhatti XI',
        teamAId: 'tb',
        teamBId: 'ta',
        runsInn1: 10,
        runsInn2: 14,
        createdAtMs: 1795800000000,
      );
      // Abandoned
      final m4 = _completed1OverMatch(
        id: 'm4',
        teamA: 'Bhatti XI',
        teamB: 'Shera XI',
        teamAId: 'ta',
        teamBId: 'tb',
        runsInn1: 0,
        runsInn2: 0,
        abandoned: true,
        createdAtMs: 1795900000000,
      );
      // Unrelated opponent (must be ignored)
      final unrelated = _completed1OverMatch(
        id: 'm5',
        teamA: 'Bhatti XI',
        teamB: 'Lahore Lions',
        teamAId: 'ta',
        teamBId: 'tc',
        runsInn1: 20,
        runsInn2: 10,
        createdAtMs: 1795950000000,
      );

      final h2h = MatchInsights.headToHead(target, [m1, m2, m3, m4, unrelated]);
      expect(h2h.totalPlayed, 4);
      expect(h2h.teamAWins, 2);
      expect(h2h.teamBWins, 1);
      expect(h2h.tiesOrNoResult, 1);
      expect(h2h.recentMeetings.first.match.config.id, 'm4');
    });
  });

  group('Live feed CQRS projection & upcoming_matches parsing', () {
    test('buildLiveSummaryPayload emits scheduled status and LiveFeedSnapshot parses upcoming_matches', () {
      final kickoff = DateTime(2026, 12, 6, 7, 0);
      final cfg = MatchConfig(
        id: 'm-pub-sched',
        teamA: 'Bhatti XI',
        teamB: 'Shera XI',
        oversLimit: 8,
        formatLabel: '8OV',
        visibility: BroadcastVisibility.public,
        venue: 'Bahria Town Phase 7',
        scheduledAt: kickoff,
        createdAt: DateTime(2026, 12, 1),
      );
      final derived = CricketEngine.derive(cfg, const []);
      final payload = LocalEventStoreLiveFeed.buildLiveSummaryPayload(
        cfg,
        const [],
        derived,
      );
      expect(payload['status'], 'scheduled');
      expect(payload['balls_count'], 0);
      expect((payload['status_line'] as String), startsWith('Scheduled ·'));

      final snap = LiveFeedSnapshot.fromMap({
        'server_now_ms': DateTime(2026, 12, 1, 10, 0).millisecondsSinceEpoch,
        'live_matches': const [],
        'upcoming_matches': [
          {
            'id': 'm-pub-sched',
            'team_a': 'Bhatti XI',
            'team_b': 'Shera XI',
            'format_label': '8OV',
            'overs_limit': 8,
            'is_test_match': false,
            'venue': 'Bahria Town Phase 7',
            'scheduled_at': kickoff.millisecondsSinceEpoch,
            'status': 'scheduled',
            'active_innings': 1,
            'batting_side': 'a',
            'inn1_batting_side': 'a',
            'inn1_runs': 0,
            'inn1_wickets': 0,
            'inn1_overs': '0.0',
            'inn2_started': false,
            'inn2_runs': 0,
            'inn2_wickets': 0,
            'inn2_overs': '0.0',
            'balls_count': 0,
            'last_event_at': kickoff.millisecondsSinceEpoch,
          },
        ],
        'recent_matches': const [],
        'tournaments': const [],
      });

      expect(snap.isEmpty, isFalse);
      expect(snap.upcomingMatches.length, 1);
      expect(snap.upcomingMatches.first.isScheduled, isTrue);
      expect(snap.upcomingMatches.first.scheduledAt, kickoff);
      expect(snap.upcomingMatches.first.venue, 'Bahria Town Phase 7');
    });
  });

  group('MatchSchedulePoster.buildShareCaption', () {
    test('formats signed-in live link and offline guest captions cleanly', () {
      final cfg = MatchConfig(
        id: '11111111-2222-4333-8444-555555555555',
        teamA: 'Bhatti XI',
        teamB: 'Shera XI',
        oversLimit: 8,
        formatLabel: '8OV',
        venue: 'Bahria Town Phase 7',
        scheduledAt: DateTime(2026, 12, 6, 7, 0),
        createdAt: DateTime(2026, 12, 1),
      );

      final liveCaption = MatchSchedulePoster.buildShareCaption(
        cfg,
        includeLiveLink: true,
        tournamentName: 'Winter Cup',
      );
      expect(liveCaption, contains('Bhatti XI vs Shera XI'));
      expect(liveCaption, contains('Winter Cup'));
      expect(liveCaption, contains('Venue: Bahria Town Phase 7'));
      expect(liveCaption, contains('Follow live score on Crease:'));
      expect(liveCaption, contains(cfg.id));

      final guestCaption = MatchSchedulePoster.buildShareCaption(
        cfg,
        includeLiveLink: false,
      );
      expect(guestCaption, contains('Bhatti XI vs Shera XI'));
      expect(guestCaption, contains('Scored with Crease'));
      expect(guestCaption, isNot(contains('http')));
    });
  });

  group('LiveBroadcastToggleTile widget', () {
    testWidgets('shows busy spinner, custom label, and locks taps while syncing', (tester) async {
      var tapCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: CreaseTheme.dark(),
          home: Scaffold(
            body: LiveBroadcastToggleTile(
              isPublic: false,
              busy: true,
              busyLabel: 'Going live…',
              onChanged: (_) => tapCount++,
            ),
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(Switch), findsNothing);
      expect(find.text('Going live…'), findsOneWidget);

      await tester.tap(find.byType(LiveBroadcastToggleTile));
      await tester.pump();
      expect(tapCount, 0);
    });

    testWidgets('shows scheduled-specific public copy when isScheduled is true', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: CreaseTheme.light(),
          home: Scaffold(
            body: LiveBroadcastToggleTile(
              isPublic: true,
              isScheduled: true,
              onChanged: (_) {},
            ),
          ),
        ),
      );

      expect(
        find.text('Public · Appears under Live · Upcoming until kickoff'),
        findsOneWidget,
      );
      expect(find.byType(Switch), findsOneWidget);
    });
  });

  group('PreMatchCentreView widget', () {
    testWidgets('renders top tabs, owner actions, match-only opponent squad CTA, and remove action', (tester) async {
      final futureKickoff = DateTime.now().add(const Duration(days: 2, hours: 3));
      final cfg = MatchConfig(
        id: 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee',
        teamA: 'My Club',
        teamB: 'Opponent Club',
        teamAId: 'team-mine',
        teamBId: 'team-opp',
        oversLimit: 20,
        formatLabel: 'T20',
        venue: 'Bahria Phase 7',
        teamAPlayerIds: const ['p-a1'],
        teamBPlayerIds: const ['p-b1'],
        adHocPlayers: const {'p-a1': 'Sangi', 'p-b1': 'Ali'},
        scheduledAt: futureKickoff,
        createdAt: DateTime.now(),
      );
      final state = CricketEngine.derive(cfg, const []);

      MatchSide? removedSide;
      String? removedPlayerId;

      await tester.pumpWidget(
        MaterialApp(
          theme: CreaseTheme.dark(),
          home: PreMatchCentreView(
            state: state,
            isLocalOwner: true,
            isTeamAOwned: true,
            isTeamBOwned: false,
            teamLogosById: const {},
            playerMetaById: const {},
            onShareSchedule: () {},
            onStartMatch: () {},
            onAddPlayerToSide: (_) async {},
            onRemovePlayerFromSide: (side, pid) async {
              removedSide = side;
              removedPlayerId = pid;
            },
          ),
        ),
      );

      // Summary tab visible by default with owner CTAs
      expect(find.text('Summary'), findsOneWidget);
      expect(find.text('Squads'), findsOneWidget);
      expect(find.text('Head to Head'), findsOneWidget);
      expect(find.text('Start match'), findsOneWidget);
      expect(find.text('Share schedule'), findsOneWidget);
      expect(find.text('Bahria Phase 7'), findsOneWidget);

      // Switch to Squads tab
      await tester.tap(find.text('Squads'));
      await tester.pumpAndSettle();

      // Owned side (Team A) shows normal add button + remove icon
      expect(find.text('Sangi'), findsOneWidget);
      expect(find.text('Add player to My Club'), findsOneWidget);

      // Remove player triggers callback cleanly
      await tester.tap(find.byTooltip('Remove from match lineup'));
      await tester.pump();
      expect(removedSide, MatchSide.a);
      expect(removedPlayerId, 'p-a1');

      // Switch to non-owned opponent club (Team B) -> read-only
      await tester.tap(find.text('Opponent Club'));
      await tester.pumpAndSettle();
      expect(find.text('Ali'), findsOneWidget);
      expect(find.text('Add match-only player'), findsNothing);
      expect(find.text('Add player to Opponent Club'), findsNothing);
      expect(find.byTooltip('Remove from match lineup'), findsNothing);
      expect(
        find.text(
          'Only Opponent Club\'s owner can update this squad before the match.',
        ),
        findsOneWidget,
      );

      // Switch to Head to Head tab (empty state)
      await tester.tap(find.text('Head to Head'));
      await tester.pumpAndSettle();
      expect(find.text('First meeting on Crease'), findsOneWidget);
    });
  });

  group('TournamentFixtureCard widget', () {
    testWidgets('shows scheduled kickoff badge and venue without 0/0 score', (tester) async {
      final kickoff = DateTime.now().add(const Duration(days: 3, hours: 2));
      final scheduledMatch = CricketEngine.derive(
        MatchConfig(
          id: 'm-fix-sched',
          teamA: 'Bhatti XI',
          teamB: 'Shera XI',
          oversLimit: 8,
          formatLabel: '8OV',
          venue: 'Bahria Phase 7',
          scheduledAt: kickoff,
          createdAt: DateTime.now(),
        ),
        const [],
      );
      final fixture = ScheduledFixture(
        fixtureIndex: 1,
        stage: MatchStage.semiFinal,
        label: 'Semi-Final 1',
        roundNumber: 1,
        teamA: 'Bhatti XI',
        teamB: 'Shera XI',
        match: scheduledMatch,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: CreaseTheme.dark(),
          home: Scaffold(
            body: TournamentFixtureCard(
              fixture: fixture,
              onTap: () {},
            ),
          ),
        ),
      );

      expect(find.text('Semi-Final 1'), findsOneWidget);
      expect(find.text('Bhatti XI'), findsOneWidget);
      expect(find.text('Shera XI'), findsOneWidget);
      expect(find.text('Bahria Phase 7'), findsOneWidget);
      expect(find.text('0/0 (0.0)'), findsNothing);
    });
  });
}
