import 'package:crease/data/local_event_store.dart';
import 'package:crease/domain/cricket_engine.dart';
import 'package:crease/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

BallEvent _ball({
  required String id,
  int innings = 1,
  required int seq,
  int runsOffBat = 0,
  ExtraType extraType = ExtraType.none,
  int extraRuns = 0,
  bool isWicket = false,
  WicketType? wicketType,
  bool voided = false,
}) =>
    BallEvent(
      id: id,
      matchId: 'm-fh',
      inningsNumber: innings,
      sequenceNumber: seq,
      strikerId: 'p1',
      nonStrikerId: 'p2',
      bowlerId: 'b1',
      runsOffBat: runsOffBat,
      extraType: extraType,
      extraRuns: extraRuns,
      isWicket: isWicket,
      wicketType: wicketType,
      dismissedBatterId: isWicket ? 'p1' : null,
      voided: voided,
      createdAt: DateTime.fromMillisecondsSinceEpoch(1764300000000 + seq * 1000),
    );

void main() {
  group('Toss Record — serialization, summary & merge safety', () {
    test('MatchConfig defaults to null toss and formats broadcast tossSummary', () {
      final now = DateTime.fromMillisecondsSinceEpoch(1764300000000);
      final base = MatchConfig(
        id: 'm-toss',
        teamA: 'Lahore Lions',
        teamB: 'Karachi Titans',
        teamAId: 'ta',
        teamBId: 'tb',
        oversLimit: 20,
        formatLabel: 'T20',
        createdAt: now,
      );

      expect(base.tossWinnerSide, isNull);
      expect(base.tossDecision, isNull);
      expect(base.tossSummary, isNull);

      final batToss = base.copyWith(
        tossWinnerSide: MatchSide.a,
        tossDecision: TossDecision.bat,
      );
      expect(
        batToss.tossSummary,
        'Lahore Lions won the toss and elected to bat',
      );
      final restoredBat = MatchConfig.fromMap(batToss.toMap());
      expect(restoredBat.tossWinnerSide, MatchSide.a);
      expect(restoredBat.tossDecision, TossDecision.bat);

      final bowlToss = base.copyWith(
        tossWinnerSide: MatchSide.b,
        tossDecision: TossDecision.bowl,
      );
      expect(
        bowlToss.tossSummary,
        'Karachi Titans won the toss and elected to bowl',
      );

      // Live club rename propagates into tossSummary via CricketEngine.derive
      final derived = CricketEngine.derive(
        bowlToss,
        const [],
        teamNamesById: const {'tb': 'Karachi Kings'},
      );
      expect(
        derived.config.tossSummary,
        'Karachi Kings won the toss and elected to bowl',
      );

      // clearToss resets both fields cleanly
      final cleared = bowlToss.copyWith(clearToss: true);
      expect(cleared.tossWinnerSide, isNull);
      expect(cleared.tossDecision, isNull);
      expect(cleared.tossSummary, isNull);
    });

    test('mergeRemoteMatchConfig preserves local toss if remote payload omits toss keys', () {
      final local = MatchConfig(
        id: 'm-toss',
        teamA: 'Lahore Lions',
        teamB: 'Karachi Titans',
        oversLimit: 10,
        formatLabel: 'T10',
        tossWinnerSide: MatchSide.a,
        tossDecision: TossDecision.bat,
        createdAt: DateTime(2026, 11, 28),
      );
      final remoteOld = Map<String, Object?>.from(local.toMap())
        ..remove('toss_winner_side')
        ..remove('toss_decision');

      final merged = LocalEventStoreMatchesBalls.mergeRemoteMatchConfig(
        remoteOld,
        existingLocal: local,
      );
      expect(merged.tossWinnerSide, MatchSide.a);
      expect(merged.tossDecision, TossDecision.bat);
    });
  });

  group('ICC Free Hit derivation in CricketEngine', () {
    final limitedOvers = MatchConfig(
      id: 'm-fh',
      teamA: 'Lahore Lions',
      teamB: 'Karachi Titans',
      oversLimit: 6,
      formatLabel: '6OV',
      createdAt: DateTime(2026, 11, 28),
    );

    test('no-ball triggers Free Hit, wides/penalty/retiredHurt carry it over, legal delivery consumes it', () {
      // 1. Normal ball -> not a free hit
      final s1 = CricketEngine.derive(limitedOvers, [
        _ball(id: '1', seq: 1, runsOffBat: 1),
      ]);
      expect(s1.innings1.isFreeHit, isFalse);

      // 2. No-ball -> Free Hit active
      final s2 = CricketEngine.derive(limitedOvers, [
        _ball(id: '1', seq: 1, runsOffBat: 1),
        _ball(id: '2', seq: 2, extraType: ExtraType.noBall, extraRuns: 1),
      ]);
      expect(s2.innings1.isFreeHit, isTrue);

      // 3. Wide bowled on Free Hit -> carries over!
      final s3 = CricketEngine.derive(limitedOvers, [
        _ball(id: '1', seq: 1, runsOffBat: 1),
        _ball(id: '2', seq: 2, extraType: ExtraType.noBall, extraRuns: 1),
        _ball(id: '3', seq: 3, extraType: ExtraType.wide, extraRuns: 1),
      ]);
      expect(s3.innings1.isFreeHit, isTrue);

      // 4. Penalty + Retired hurt after wide -> still carries over!
      final s4 = CricketEngine.derive(limitedOvers, [
        _ball(id: '1', seq: 1, runsOffBat: 1),
        _ball(id: '2', seq: 2, extraType: ExtraType.noBall, extraRuns: 1),
        _ball(id: '3', seq: 3, extraType: ExtraType.wide, extraRuns: 1),
        _ball(id: '4', seq: 4, extraType: ExtraType.penalty, extraRuns: 5),
        _ball(
          id: '5',
          seq: 5,
          isWicket: true,
          wicketType: WicketType.retiredHurt,
        ),
      ]);
      expect(s4.innings1.isFreeHit, isTrue);

      // 5. Legal ball (six off free hit!) -> Free Hit consumed
      final s5 = CricketEngine.derive(limitedOvers, [
        _ball(id: '1', seq: 1, runsOffBat: 1),
        _ball(id: '2', seq: 2, extraType: ExtraType.noBall, extraRuns: 1),
        _ball(id: '3', seq: 3, extraType: ExtraType.wide, extraRuns: 1),
        _ball(id: '4', seq: 4, runsOffBat: 6),
      ]);
      expect(s5.innings1.isFreeHit, isFalse);

      // 6. Voiding (undoing) the no-ball clears Free Hit immediately
      final s6 = CricketEngine.derive(limitedOvers, [
        _ball(id: '1', seq: 1, runsOffBat: 1),
        _ball(
          id: '2',
          seq: 2,
          extraType: ExtraType.noBall,
          extraRuns: 1,
          voided: true,
        ),
      ]);
      expect(s6.innings1.isFreeHit, isFalse);
    });

    test('Test matches never trigger Free Hit on a no-ball', () {
      final testMatch = MatchConfig(
        id: 'm-test',
        teamA: 'Pakistan',
        teamB: 'Australia',
        oversLimit: 0,
        isTestMatch: true,
        formatLabel: 'TEST',
        createdAt: DateTime(2026, 11, 28),
      );
      final state = CricketEngine.derive(testMatch, [
        _ball(id: '1', seq: 1, extraType: ExtraType.noBall, extraRuns: 1),
      ]);
      expect(state.innings1.isFreeHit, isFalse);
    });

    test('Free Hit is false when innings completes on the no-ball (target chased)', () {
      final chaseCfg = limitedOvers.copyWith(firstInningsTargetOverride: 1);
      final state = CricketEngine.derive(chaseCfg, [
        _ball(
          id: '1',
          innings: 2,
          seq: 1,
          extraType: ExtraType.noBall,
          extraRuns: 1,
        ),
      ]);
      expect(state.innings2!.isComplete, isTrue);
      expect(state.innings2!.isFreeHit, isFalse);
    });
  });
}
