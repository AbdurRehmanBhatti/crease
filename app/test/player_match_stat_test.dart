import 'package:crease/data/local_event_store.dart';
import 'package:crease/domain/cricket_engine.dart';
import 'package:crease/domain/match_summary.dart';
import 'package:crease/domain/models.dart';
import 'package:crease/domain/player_match_stat.dart';
import 'package:crease/domain/stats_engine.dart';
import 'package:flutter_test/flutter_test.dart';

BallEvent _ball({
  required String id,
  required String matchId,
  required int innings,
  required int seq,
  required String strikerId,
  required String nonStrikerId,
  required String bowlerId,
  int runsOffBat = 0,
  bool isWicket = false,
  WicketType? wicketType,
  String? dismissedBatterId,
  String? fielderId,
  String? nextBatterId,
}) =>
    BallEvent(
      id: id,
      matchId: matchId,
      inningsNumber: innings,
      sequenceNumber: seq,
      strikerId: strikerId,
      nonStrikerId: nonStrikerId,
      bowlerId: bowlerId,
      runsOffBat: runsOffBat,
      isWicket: isWicket,
      wicketType: wicketType,
      dismissedBatterId: dismissedBatterId,
      fielderId: fielderId,
      nextBatterId: nextBatterId,
      createdAt: DateTime(2026, 12, 1, 10, 0, seq),
    );

void _expectStatsEqual(PlayerCareerStats actual, PlayerCareerStats expected) {
  expect(actual.playerId, expected.playerId);
  expect(actual.userId, expected.userId);
  expect(actual.name, expected.name);
  expect(actual.teamName, expected.teamName);
  expect(actual.matchesPlayed, expected.matchesPlayed);
  expect(actual.inningsBatted, expected.inningsBatted);
  expect(actual.runs, expected.runs);
  expect(actual.ballsFaced, expected.ballsFaced);
  expect(actual.fours, expected.fours);
  expect(actual.sixes, expected.sixes);
  expect(actual.notOuts, expected.notOuts);
  expect(actual.highestScore, expected.highestScore);
  expect(actual.highestNotOut, expected.highestNotOut);
  expect(actual.thirties, expected.thirties);
  expect(actual.fifties, expected.fifties);
  expect(actual.hundreds, expected.hundreds);
  expect(actual.ducks, expected.ducks);
  expect(actual.inningsBowled, expected.inningsBowled);
  expect(actual.legalBallsBowled, expected.legalBallsBowled);
  expect(actual.maidens, expected.maidens);
  expect(actual.runsConceded, expected.runsConceded);
  expect(actual.wickets, expected.wickets);
  expect(actual.bestBowlingWickets, expected.bestBowlingWickets);
  expect(actual.bestBowlingRuns, expected.bestBowlingRuns);
  expect(actual.fieldingDismissals, expected.fieldingDismissals);
  expect(actual.catches, expected.catches);
  expect(actual.stumpings, expected.stumpings);
  expect(actual.runOuts, expected.runOuts);
  expect(actual.mvpPoints, expected.mvpPoints);
}

void main() {
  group('PlayerMatchStat CQRS parity with StatsEngine.derive', () {
    const names = {
      'a1': 'Ali',
      'a2': 'Bilal',
      'a3': 'Usman',
      'b1': 'Hamza',
      'b2': 'Zain',
      'b3': 'Saad',
      'other_a1': 'Ali',
    };
    const userIds = {
      'a1': 'user-ali-1',
      'other_a1': 'user-ali-1',
    };
    const teams = {
      'team-a': 'Lahore Lions',
      'team-b': 'Karachi Kings',
      'team-c': 'Islamabad United',
    };

    List<DerivedMatchState> buildSampleMatches() {
      // Match 1: Completed limited-overs match with boundaries, maiden over,
      // caught wicket, duck, and Super Over (inn 3, excluded from stats).
      final cfg1 = MatchConfig(
        id: 'm1',
        teamA: 'Old Lions',
        teamB: 'Karachi Kings',
        teamAId: 'team-a',
        teamBId: 'team-b',
        oversLimit: 2,
        playersPerSide: 6,
        formatLabel: '2OV',
        tournamentId: 't1',
        openingStriker1Id: 'a1',
        openingNonStriker1Id: 'a2',
        openingBowler1Id: 'b1',
        teamAPlayerIds: const ['a1', 'a2', 'a3'],
        teamBPlayerIds: const ['b1', 'b2', 'b3'],
        createdAt: DateTime(2026, 12, 1, 10, 0),
      );
      final ev1 = [
        // Innings 1: Over 1 by b1 -> Ali hits 34 (5x6, 1x4), Over 2 by b2 -> maiden + wicket of Bilal (duck, caught b3)
        _ball(id: '1-1', matchId: 'm1', innings: 1, seq: 1, strikerId: 'a1', nonStrikerId: 'a2', bowlerId: 'b1', runsOffBat: 6),
        _ball(id: '1-2', matchId: 'm1', innings: 1, seq: 2, strikerId: 'a1', nonStrikerId: 'a2', bowlerId: 'b1', runsOffBat: 6),
        _ball(id: '1-3', matchId: 'm1', innings: 1, seq: 3, strikerId: 'a1', nonStrikerId: 'a2', bowlerId: 'b1', runsOffBat: 6),
        _ball(id: '1-4', matchId: 'm1', innings: 1, seq: 4, strikerId: 'a1', nonStrikerId: 'a2', bowlerId: 'b1', runsOffBat: 6),
        _ball(id: '1-5', matchId: 'm1', innings: 1, seq: 5, strikerId: 'a1', nonStrikerId: 'a2', bowlerId: 'b1', runsOffBat: 6),
        _ball(id: '1-6', matchId: 'm1', innings: 1, seq: 6, strikerId: 'a1', nonStrikerId: 'a2', bowlerId: 'b1', runsOffBat: 4),
        // Over 2: b2 bowls maiden, gets Bilal out for a duck caught by Saad
        _ball(
          id: '1-7',
          matchId: 'm1',
          innings: 1,
          seq: 7,
          strikerId: 'a2',
          nonStrikerId: 'a1',
          bowlerId: 'b2',
          isWicket: true,
          wicketType: WicketType.caught,
          dismissedBatterId: 'a2',
          fielderId: 'b3',
          nextBatterId: 'a3',
        ),
        for (var s = 8; s <= 12; s++)
          _ball(id: '1-$s', matchId: 'm1', innings: 1, seq: s, strikerId: 'a3', nonStrikerId: 'a1', bowlerId: 'b2'),
        // Innings 2: Ali bowls, takes 2 wickets (stumped + runOut assist by a3)
        _ball(
          id: '1-13',
          matchId: 'm1',
          innings: 2,
          seq: 1,
          strikerId: 'b1',
          nonStrikerId: 'b2',
          bowlerId: 'a1',
          isWicket: true,
          wicketType: WicketType.stumped,
          dismissedBatterId: 'b1',
          fielderId: 'a2',
          nextBatterId: 'b3',
        ),
        _ball(
          id: '1-14',
          matchId: 'm1',
          innings: 2,
          seq: 2,
          strikerId: 'b3',
          nonStrikerId: 'b2',
          bowlerId: 'a1',
          isWicket: true,
          wicketType: WicketType.bowled,
          dismissedBatterId: 'b3',
          nextBatterId: '',
        ),
        for (var s = 3; s <= 12; s++)
          _ball(id: '1-2-$s', matchId: 'm1', innings: 2, seq: s, strikerId: 'b2', nonStrikerId: 'a3', bowlerId: 'a1', runsOffBat: s == 12 ? 4 : 0),
        // Innings 3 Super Over (should be excluded for non-test match)
        _ball(id: '1-so-1', matchId: 'm1', innings: 3, seq: 1, strikerId: 'a1', nonStrikerId: 'a2', bowlerId: 'b1', runsOffBat: 6),
      ];

      // Match 2: Ali playing for Islamabad United under a linked playerId (`other_a1`)
      final cfg2 = MatchConfig(
        id: 'm2',
        teamA: 'Islamabad United',
        teamB: 'Lahore Lions',
        teamAId: 'team-c',
        teamBId: 'team-a',
        oversLimit: 1,
        playersPerSide: 6,
        formatLabel: 'T10',
        openingStriker1Id: 'other_a1',
        openingNonStriker1Id: 'b3',
        openingBowler1Id: 'a2',
        createdAt: DateTime(2026, 12, 2, 10, 0),
      );
      final ev2 = [
        _ball(id: '2-1', matchId: 'm2', innings: 1, seq: 1, strikerId: 'other_a1', nonStrikerId: 'b3', bowlerId: 'a2', runsOffBat: 50),
        for (var s = 2; s <= 6; s++)
          _ball(id: '2-$s', matchId: 'm2', innings: 1, seq: s, strikerId: 'other_a1', nonStrikerId: 'b3', bowlerId: 'a2'),
        for (var s = 1; s <= 6; s++)
          _ball(id: '2-2-$s', matchId: 'm2', innings: 2, seq: s, strikerId: 'a2', nonStrikerId: 'a3', bowlerId: 'b3', runsOffBat: 1),
      ];

      // Match 3: Scheduled match (should produce zero stat rows)
      final cfg3 = MatchConfig(
        id: 'm3-sched',
        teamA: 'Lahore Lions',
        teamB: 'Karachi Kings',
        teamAId: 'team-a',
        teamBId: 'team-b',
        oversLimit: 10,
        formatLabel: 'T10',
        scheduledAt: DateTime(2026, 12, 10),
        createdAt: DateTime(2026, 12, 3),
      );

      return [
        CricketEngine.derive(cfg1, ev1, playerNamesById: names, teamNamesById: teams),
        CricketEngine.derive(cfg2, ev2, playerNamesById: names, teamNamesById: teams),
        CricketEngine.derive(cfg3, const [], playerNamesById: names, teamNamesById: teams),
      ];
    }

    test('matches StatsEngine.derive bit-for-bit across overall, team, and tournament filters', () {
      final matches = buildSampleMatches();
      final records = [
        for (final m in matches) ...extractPlayerMatchStatRecords(m),
      ].map((r) => PlayerMatchStatRecord.fromSqlMap(r.toSqlMap())).toList();

      // Scheduled match produces zero stat rows
      expect(records.where((r) => r.matchId == 'm3-sched'), isEmpty);

      void verifyScope({String? tournamentId, String? teamId, String? teamName}) {
        final expected = StatsEngine.derive(
          matches,
          tournamentId: tournamentId,
          teamId: teamId,
          teamName: teamName,
          playerNamesById: names,
          playerUserIdsById: userIds,
        );
        final actual = aggregatePlayerMatchStats(
          records,
          tournamentId: tournamentId,
          teamId: teamId,
          teamName: teamName,
          playerNamesById: names,
          playerUserIdsById: userIds,
          teamNamesById: teams,
        );

        expect(actual.length, expected.length);
        final byIdActual = {
          for (final s in actual) (s.userId ?? s.playerId): s,
        };
        for (final exp in expected) {
          final act = byIdActual[exp.userId ?? exp.playerId];
          expect(act, isNotNull);
          _expectStatsEqual(act!, exp);
        }
      }

      verifyScope();
      verifyScope(tournamentId: 't1');
      verifyScope(teamId: 'team-a', teamName: 'Lahore Lions');
      verifyScope(teamId: 'team-b', teamName: 'Karachi Kings');
    });

    test('computeSummariesAndPlayerStatsBatch projects both summaries and stats together', () {
      final matches = buildSampleMatches();
      final configs = [for (final m in matches) m.config];
      final eventsByMatchId = {
        for (final m in matches)
          m.config.id: [
            for (final inn in m.allInnings)
              for (final ov in inn.overs) ...ov.balls,
          ],
      };

      final batch = computeSummariesAndPlayerStatsBatch(
        configs: configs,
        eventsByMatchId: eventsByMatchId,
        playerNamesById: names,
        teamNamesById: teams,
        updatedAtMs: 999999,
      );

      expect(batch.summaries.length, 3);
      expect(batch.playerStats, isNotEmpty);
      expect(batch.playerStats.where((r) => r.matchId == 'm3-sched'), isEmpty);
    });
  });

  group('Phase 3 Cloud CQRS & Delta Serialization', () {
    test('PlayerMatchStatRecord.toCloudMap and fromCloudMap round-trip booleans accurately', () {
      const rec = PlayerMatchStatRecord(
        matchId: '11111111-1111-4111-8111-111111111111',
        playerId: '22222222-2222-4222-8222-222222222222',
        playerName: 'Babar Azam',
        side: MatchSide.a,
        teamId: '33333333-3333-4333-8333-333333333333',
        teamName: 'Peshawar Zalmi',
        opponentTeamId: '44444444-4444-4444-8444-444444444444',
        opponentName: 'Lahore Qalandars',
        tournamentId: '55555555-5555-4555-8555-555555555555',
        formatLabel: 'T20',
        isDemo: false,
        matchCreatedAtMs: 1796100000000,
        inningsBatted: 1,
        runs: 78,
        ballsFaced: 48,
        fours: 8,
        sixes: 3,
        notOuts: 1,
        highestScore: 78,
        highestNotOut: true,
        fifties: 1,
        wickets: 0,
        bestBowlingWickets: 0,
        bestBowlingRuns: -1,
        fieldingDismissals: 1,
        catches: 1,
      );

      final cloudMap = rec.toCloudMap(updatedAtMs: 1796100050000);
      expect(cloudMap['is_demo'], isA<bool>());
      expect(cloudMap['highest_not_out'], isTrue);
      expect(cloudMap['updated_at'], 1796100050000);

      final decoded = PlayerMatchStatRecord.fromCloudMap(cloudMap);
      expect(decoded.matchId, rec.matchId);
      expect(decoded.playerId, rec.playerId);
      expect(decoded.runs, 78);
      expect(decoded.highestNotOut, isTrue);
      expect(decoded.catches, 1);
      expect(decoded.isDemo, isFalse);
    });

    test('MatchSummary.fromRemoteLiveSummaryMap projects scores, winnerSide, and legacy winner inference', () {
      final cfg = MatchConfig(
        id: 'm-cloud',
        teamA: 'Lahore Lions',
        teamB: 'Karachi Kings',
        oversLimit: 10,
        formatLabel: 'T10',
        createdAt: DateTime(2026, 12, 1),
      );

      final completed = MatchSummary.fromRemoteLiveSummaryMap(cfg, const {
        'status': 'completed',
        'active_innings': 2,
        'batting_side': 'b',
        'winner_side': 'b',
        'inn1_batting_side': 'a',
        'inn1_runs': 95,
        'inn1_wickets': 4,
        'inn1_overs': '10.0',
        'inn2_started': true,
        'inn2_batting_side': 'b',
        'inn2_runs': 96,
        'inn2_wickets': 3,
        'inn2_overs': '9.2',
        'status_line': 'Karachi Kings won by 7 wickets',
      });
      expect(completed.status, MatchStatus.completed);
      expect(completed.winnerSide, MatchSide.b);
      expect(completed.inn1ScoreText, '95/4');
      expect(completed.inn2ScoreText, '96/3');
      expect(completed.resultSummary, 'Karachi Kings won by 7 wickets');
      expect(completed.statusLine, isNull);

      final legacyCompleted = MatchSummary.fromRemoteLiveSummaryMap(cfg, const {
        'status': 'completed',
        'active_innings': 2,
        'batting_side': 'b',
        'inn1_batting_side': 'a',
        'inn1_runs': 110,
        'inn1_wickets': 2,
        'inn1_overs': '10.0',
        'inn2_started': true,
        'inn2_runs': 90,
        'inn2_wickets': 6,
        'inn2_overs': '10.0',
        'status_line': 'Lahore Lions won by 20 runs',
      });
      expect(legacyCompleted.winnerSide, MatchSide.a);

      final live = MatchSummary.fromRemoteLiveSummaryMap(cfg, const {
        'status': 'live',
        'active_innings': 2,
        'batting_side': 'b',
        'inn1_batting_side': 'a',
        'inn1_runs': 95,
        'inn1_wickets': 4,
        'inn1_overs': '10.0',
        'inn2_started': true,
        'inn2_runs': 40,
        'inn2_wickets': 1,
        'inn2_overs': '4.0',
        'status_line': 'Karachi Kings need 56 from 36 balls',
      });
      expect(live.status, MatchStatus.live);
      expect(live.statusLine, 'Karachi Kings need 56 from 36 balls');
      expect(live.resultSummary, isNull);
    });

    test('buildLiveSummaryPayload includes winner_side for completed matches', () {
      final cfg = MatchConfig(
        id: 'm-payload',
        teamA: 'Alpha',
        teamB: 'Beta',
        oversLimit: 1,
        playersPerSide: 6,
        formatLabel: '1OV',
        createdAt: DateTime(2026, 12, 1),
      );
      final evs = [
        for (var s = 1; s <= 6; s++)
          _ball(
            id: 'p1-$s',
            matchId: 'm-payload',
            innings: 1,
            seq: s,
            strikerId: 'a1',
            nonStrikerId: 'a2',
            bowlerId: 'b1',
            runsOffBat: 2,
          ),
        for (var s = 1; s <= 6; s++)
          _ball(
            id: 'p2-$s',
            matchId: 'm-payload',
            innings: 2,
            seq: s,
            strikerId: 'b1',
            nonStrikerId: 'b2',
            bowlerId: 'a1',
            runsOffBat: 1,
          ),
      ];
      final derived = CricketEngine.derive(cfg, evs);
      final payload =
          LocalEventStoreLiveFeed.buildLiveSummaryPayload(cfg, evs, derived);
      expect(payload['winner_side'], 'a');
      expect(payload['status'], 'completed');
    });
  });
}
