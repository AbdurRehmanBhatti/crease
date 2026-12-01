import 'package:crease/domain/cricket_engine.dart';
import 'package:crease/domain/match_summary.dart';
import 'package:crease/domain/models.dart';
import 'package:crease/features/home/widgets/home_matches_widgets.dart';
import 'package:crease/theme/crease_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

BallEvent _ball({
  required String id,
  required String matchId,
  required int innings,
  required int seq,
  int runsOffBat = 0,
  bool synced = true,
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
      synced: synced,
      createdAt: DateTime(2026, 12, 1, 10, 0, seq),
    );

DerivedMatchState _completedMatch({
  required String id,
  required String teamA,
  required String teamB,
  String? teamAId,
  String? teamBId,
  required DateTime createdAt,
  DateTime? scheduledAt,
  int runsInn1 = 12,
  int runsInn2 = 8,
  String formatLabel = 'T10',
  bool unsynced = false,
}) {
  final cfg = MatchConfig(
    id: id,
    teamA: teamA,
    teamB: teamB,
    teamAId: teamAId,
    teamBId: teamBId,
    oversLimit: 1,
    playersPerSide: 6,
    formatLabel: formatLabel,
    createdAt: createdAt,
    scheduledAt: scheduledAt,
  );
  final events = <BallEvent>[
    for (var s = 1; s <= 6; s++)
      _ball(
        id: '$id-1-$s',
        matchId: id,
        innings: 1,
        seq: s,
        runsOffBat: s == 1 ? runsInn1 : 0,
        synced: !unsynced,
      ),
    for (var s = 1; s <= 6; s++)
      _ball(
        id: '$id-2-$s',
        matchId: id,
        innings: 2,
        seq: s,
        runsOffBat: s == 1 ? runsInn2 : 0,
        synced: true,
      ),
  ];
  return CricketEngine.derive(cfg, events);
}

MatchSummaryEntry _completedSummaryEntry({
  required String id,
  required String teamA,
  required String teamB,
  required DateTime createdAt,
  DateTime? scheduledAt,
  int runsInn1 = 12,
  int runsInn2 = 8,
  String formatLabel = 'T10',
  bool unsynced = false,
}) {
  return MatchSummaryEntry.fromDerived(
    _completedMatch(
      id: id,
      teamA: teamA,
      teamB: teamB,
      createdAt: createdAt,
      scheduledAt: scheduledAt,
      runsInn1: runsInn1,
      runsInn2: runsInn2,
      formatLabel: formatLabel,
      unsynced: unsynced,
    ),
  );
}

Widget _wrap(Widget child, {ThemeMode mode = ThemeMode.dark}) {
  return MaterialApp(
    theme: CreaseTheme.light(),
    darkTheme: CreaseTheme.dark(),
    themeMode: mode,
    home: Scaffold(body: child),
  );
}

void main() {
  group('MatchSummary CQRS read-model & batch projection', () {
    test('round-trips JSON faithfully including chase statusLine and unsyncedCount', () {
      final cfg = MatchConfig(
        id: 'm-live',
        teamA: 'Test 1',
        teamB: 'Test 2',
        oversLimit: 2,
        playersPerSide: 6,
        formatLabel: '2OV',
        createdAt: DateTime(2026, 12, 1, 14, 0),
      );
      final events = [
        for (var s = 1; s <= 12; s++)
          _ball(
            id: 'b1-$s',
            matchId: 'm-live',
            innings: 1,
            seq: s,
            runsOffBat: s == 1 ? 20 : 0,
          ),
        _ball(
          id: 'b2-1',
          matchId: 'm-live',
          innings: 2,
          seq: 1,
          runsOffBat: 4,
          synced: false,
        ),
      ];
      final derived = CricketEngine.derive(cfg, events);
      final summary = MatchSummary.fromDerived(derived);
      final decoded = MatchSummary.fromJsonString(summary.toJsonString());

      expect(decoded.status, MatchStatus.live);
      expect(decoded.inn1ScoreText, '20/0');
      expect(decoded.inn1OversText, '2.0');
      expect(decoded.inn2Started, isTrue);
      expect(decoded.inn2ScoreText, '4/0');
      expect(decoded.statusLine, 'Test 2 need 17 from 11 balls');
      expect(decoded.unsyncedCount, 1);

      final synced = decoded.copyWith(unsyncedCount: 0);
      expect(synced.unsyncedCount, 0);
      expect(synced.statusLine, decoded.statusLine);
    });

    test('MatchSummary.fromConfigOnly sets scheduled status without events', () {
      final cfg = MatchConfig(
        id: 'm-sched',
        teamA: 'Lahore',
        teamB: 'Karachi',
        oversLimit: 20,
        formatLabel: 'T20',
        scheduledAt: DateTime(2026, 12, 10, 19, 0),
        createdAt: DateTime(2026, 12, 1, 10, 0),
      );
      final summary = MatchSummary.fromConfigOnly(cfg);
      expect(summary.status, MatchStatus.scheduled);
      expect(summary.inn2Started, isFalse);
      expect(summary.unsyncedCount, 0);
    });

    test('computeMatchSummaryRowsBatch & deriveMatchesBatch apply teamNamesById & sortTs', () {
      final kickoff = DateTime(2026, 12, 6, 7, 0);
      final created = DateTime(2026, 12, 1, 10, 0);
      final cfg = MatchConfig(
        id: 'm-rename',
        teamA: 'Old Tigers',
        teamB: 'Falcons',
        teamAId: 't-tigers',
        oversLimit: 1,
        playersPerSide: 6,
        formatLabel: '1OV',
        scheduledAt: kickoff,
        createdAt: created,
      );
      final events = [
        for (var s = 1; s <= 6; s++)
          _ball(id: '1-$s', matchId: 'm-rename', innings: 1, seq: s, runsOffBat: 2),
        for (var s = 1; s <= 6; s++)
          _ball(id: '2-$s', matchId: 'm-rename', innings: 2, seq: s, runsOffBat: 1),
      ];

      final rows = computeMatchSummaryRowsBatch(
        configs: [cfg],
        eventsByMatchId: {'m-rename': events},
        teamNamesById: const {'t-tigers': 'Royal Tigers'},
        updatedAtMs: 123456,
      );
      expect(rows.length, 1);
      final row = rows.single;
      expect(row.status, 'completed');
      expect(row.sortTs, kickoff.millisecondsSinceEpoch);
      expect(row.teamAId, 't-tigers');
      expect(row.updatedAt, 123456);

      final parsed = MatchSummary.fromJsonString(row.summaryJson);
      expect(parsed.winnerSide, MatchSide.a);
      expect(parsed.resultSummary, contains('Royal Tigers'));

      final batchDerived = deriveMatchesBatch(
        configs: [cfg],
        eventsByMatchId: {'m-rename': events},
        playerNamesById: const {},
        teamNamesById: const {'t-tigers': 'Royal Tigers'},
      );
      expect(batchDerived.single.innings1.battingTeam, 'Royal Tigers');
      expect(batchDerived.single.resultSummary, parsed.resultSummary);

      const counts = MatchStatusCounts(
        liveCount: 2,
        upcomingCount: 5,
        completedCount: 40,
      );
      expect(counts.total, 47);
    });
  });

  group('Home match archive date & month helpers', () {
    test('formatMonthYearLabel formats full month and year', () {
      expect(formatMonthYearLabel(DateTime(2026, 12, 1)), 'December 2026');
      expect(formatMonthYearLabel(DateTime(2025, 1, 15)), 'January 2025');
    });

    test('formatCompactMatchDate formats Today, Yesterday, same year, and prior year', () {
      final now = DateTime(2026, 12, 5, 18, 0);
      expect(formatCompactMatchDate(DateTime(2026, 12, 5, 9, 30), now: now), 'Today');
      expect(formatCompactMatchDate(DateTime(2026, 12, 4, 21, 0), now: now), 'Yesterday');
      expect(formatCompactMatchDate(DateTime(2026, 11, 28, 14, 0), now: now), '28 Nov');
      expect(formatCompactMatchDate(DateTime(2025, 11, 28, 14, 0), now: now), '28 Nov 2025');
    });

    test('groupCompletedMatchesByMonth buckets matches by scheduledAt ?? createdAt', () {
      final dec2 = _completedSummaryEntry(
        id: 'm1',
        teamA: 'Bhatti XI',
        teamB: 'Shera XI',
        createdAt: DateTime(2026, 11, 25),
        scheduledAt: DateTime(2026, 12, 2, 16, 0),
      );
      final dec1 = _completedSummaryEntry(
        id: 'm2',
        teamA: 'Alpha',
        teamB: 'Beta',
        createdAt: DateTime(2026, 12, 1, 15, 0),
      );
      final nov20 = _completedSummaryEntry(
        id: 'm3',
        teamA: 'Gamma',
        teamB: 'Delta',
        createdAt: DateTime(2026, 11, 20, 15, 0),
      );

      final groups = groupCompletedMatchesByMonth([dec2, dec1, nov20]);
      expect(groups.length, 2);
      expect(groups[0].label, 'December 2026');
      expect(groups[0].matches.map((m) => m.config.id), ['m1', 'm2']);
      expect(groups[1].label, 'November 2026');
      expect(groups[1].matches.map((m) => m.config.id), ['m3']);
    });
  });

  group('HomeMatchFilterRail', () {
    testWidgets('shows counts when positive and fires onSelected on tap', (tester) async {
      HomeMatchFilter? picked;
      await tester.pumpWidget(
        _wrap(
          HomeMatchFilterRail(
            selected: HomeMatchFilter.all,
            liveCount: 2,
            upcomingCount: 0,
            completedCount: 34,
            onSelected: (f) => picked = f,
          ),
        ),
      );

      expect(find.text('All'), findsOneWidget);
      expect(find.text('Live (2)'), findsOneWidget);
      expect(find.text('Upcoming'), findsOneWidget);
      expect(find.text('Completed (34)'), findsOneWidget);

      await tester.tap(find.text('All'));
      await tester.pump();
      expect(picked, isNull);

      await tester.tap(find.text('Completed (34)'));
      await tester.pump();
      expect(picked, HomeMatchFilter.completed);
    });
  });

  group('CompletedMonthGroupCard', () {
    testWidgets('renders compact grouped rows and handles row tap & unsynced badge', (tester) async {
      final m1 = _completedSummaryEntry(
        id: 'm1',
        teamA: 'Bhatti XI',
        teamB: 'Shera XI',
        createdAt: DateTime(2026, 12, 1, 12, 0),
        runsInn1: 14,
        runsInn2: 10,
        formatLabel: '8OV',
        unsynced: true,
      );
      final m2 = _completedSummaryEntry(
        id: 'm2',
        teamA: 'Warriors',
        teamB: 'Titans',
        createdAt: DateTime(2026, 12, 1, 9, 0),
        runsInn1: 8,
        runsInn2: 9,
        formatLabel: 'T10',
      );

      MatchSummaryEntry? opened;
      await tester.pumpWidget(
        _wrap(
          SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: CompletedMonthGroupCard(
              monthLabel: 'December 2026',
              matches: [m1, m2],
              onOpenScorecard: (m) => opened = m,
              onOpenScoring: (_) {},
              onDelete: (_) {},
            ),
          ),
        ),
      );

      expect(find.text('December 2026'), findsOneWidget);
      expect(find.text('· 2'), findsOneWidget);
      expect(find.text('Bhatti XI'), findsOneWidget);
      expect(find.text('Shera XI'), findsOneWidget);
      expect(find.text('14/0'), findsOneWidget);
      expect(find.text('10/0'), findsOneWidget);
      expect(find.text('8OV'), findsOneWidget);
      expect(find.text('T10'), findsOneWidget);
      expect(find.byIcon(Icons.cloud_off_rounded), findsOneWidget);
      expect(find.text(m1.summary.resultSummary!), findsOneWidget);

      await tester.tap(find.text('Warriors'));
      await tester.pump();
      expect(opened?.config.id, 'm2');
    });
  });
}
