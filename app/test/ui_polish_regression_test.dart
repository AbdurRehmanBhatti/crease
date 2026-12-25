import 'package:crease/domain/cricket_engine.dart';
import 'package:crease/domain/models.dart';
import 'package:crease/domain/tournament_engine.dart';
import 'package:crease/features/live/live_tab_view.dart';
import 'package:crease/features/quick_match/sheets/match_team_picker_sheet.dart';
import 'package:crease/features/scorecard/widgets/scorecard_charts_tab.dart';
import 'package:crease/features/scoring/sheets/scoring_action_sheets.dart';
import 'package:crease/features/scoring/widgets/live_crease_card.dart';
import 'package:crease/features/scoring/widgets/scoring_header_widgets.dart';
import 'package:crease/features/tournaments/widgets/tournament_knockout_bracket.dart';
import 'package:crease/theme/crease_theme.dart';
import 'package:crease/widgets/crease_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  DerivedMatchState sampleMatchState({
    bool emptyOpeners = false,
    bool lastManStands = false,
    String teamA = 'Lahore Qalandars Metropolitan XI',
    String teamB = 'Karachi Kings Cricket Club International',
  }) {
    final config = MatchConfig(
      id: '11111111-1111-4111-8111-111111111111',
      teamA: teamA,
      teamB: teamB,
      oversLimit: 6,
      playersPerSide: lastManStands ? 1 : 11,
      lastManStands: lastManStands,
      formatLabel: '6 ov',
      openingStriker1Id: emptyOpeners ? null : 'p1',
      openingNonStriker1Id: emptyOpeners ? null : 'p2',
      openingBowler1Id: emptyOpeners ? null : 'b1',
      teamAPlayerIds: const ['p1', 'p2', 'p3'],
      teamBPlayerIds: const ['b1', 'b2', 'b3'],
      adHocPlayers: const {
        'p1': 'Aleksandra Wiśniewska-Kowalczyk',
        'p2': 'Muhammad Fakhar-uz-Zaman Siddiqui',
        'p3': 'Jo',
        'b1': 'Shaheen Shah Afridi Jr.',
        'b2': 'Haris Rauf Express',
        'b3': 'B',
      },
      createdAt: DateTime(2026, 12, 25),
    );
    final events = emptyOpeners
        ? const <BallEvent>[]
        : [
            for (var i = 1; i <= 12; i++)
              BallEvent(
                id: 'e$i',
                matchId: config.id,
                inningsNumber: 1,
                sequenceNumber: i,
                strikerId: 'p1',
                nonStrikerId: 'p2',
                bowlerId: i <= 6 ? 'b1' : 'b2',
                runsOffBat: i % 3 == 0 ? 4 : 1,
                isWicket: i == 6,
                wicketType: i == 6 ? WicketType.bowled : null,
                dismissedBatterId: i == 6 ? 'p1' : null,
                nextBatterId: i == 6 ? 'p3' : null,
                createdAt: DateTime(2026, 12, 25, 10, i),
              ),
          ];
    return CricketEngine.derive(
      config,
      events,
      playerNamesById: config.adHocPlayers,
    );
  }

  Future<List<String>> captureRenderErrors(
    WidgetTester tester, {
    required Widget child,
    required Size size,
    double textScale = 1.0,
    Brightness brightness = Brightness.light,
    TextDirection textDirection = TextDirection.ltr,
    EdgeInsets viewInsets = EdgeInsets.zero,
  }) async {
    final errors = <String>[];
    final prev = FlutterError.onError;
    FlutterError.onError = (details) => errors.add(details.toString());
    try {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        MaterialApp(
          theme: brightness == Brightness.dark
              ? CreaseTheme.dark()
              : CreaseTheme.light(),
          builder: (context, inner) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
              disableAnimations: true,
              viewInsets: viewInsets,
            ),
            child: Directionality(
              textDirection: textDirection,
              child: inner!,
            ),
          ),
          home: Scaffold(body: child),
        ),
      );
      await tester.pumpAndSettle();
    } finally {
      FlutterError.onError = prev;
      await tester.binding.setSurfaceSize(null);
    }
    return errors;
  }

  group('Break-UI: TournamentKnockoutBracket (#19)', () {
    List<ScheduledFixture> worstCaseEightTeamBracket() {
      final completed = sampleMatchState();
      return [
        ScheduledFixture(
          fixtureIndex: 1,
          stage: MatchStage.quarterFinal,
          label: 'Quarter-Final 1',
          roundNumber: 1,
          teamA: 'Royal Challengers of Metropolitan Cricket Club',
          teamB: 'Lahore Qalandars Tape-Ball Champions XI',
          match: completed,
        ),
        const ScheduledFixture(
          fixtureIndex: 2,
          stage: MatchStage.quarterFinal,
          label: 'Quarter-Final 2',
          roundNumber: 1,
          teamA: 'Jo XI',
          teamB: 'Islamabad United Warriors Federation',
        ),
        const ScheduledFixture(
          fixtureIndex: 3,
          stage: MatchStage.quarterFinal,
          label: 'Quarter-Final 3',
          roundNumber: 1,
          teamA: 'Multan Sultans Academy',
          teamB: 'Peshawar Zalmi Street Stars',
          lockedReason: 'Complete league first',
        ),
        const ScheduledFixture(
          fixtureIndex: 4,
          stage: MatchStage.quarterFinal,
          label: 'Quarter-Final 4',
          roundNumber: 1,
          teamA: 'Quetta Gladiators North',
          teamB: 'Faisalabad Wolves Club',
        ),
        const ScheduledFixture(
          fixtureIndex: 5,
          stage: MatchStage.semiFinal,
          label: 'Semi-Final 1',
          roundNumber: 2,
          teamAPlaceholder: 'Winner QF 1',
          teamBPlaceholder: 'Winner QF 2',
        ),
        const ScheduledFixture(
          fixtureIndex: 6,
          stage: MatchStage.semiFinal,
          label: 'Semi-Final 2',
          roundNumber: 2,
          teamAPlaceholder: 'Winner QF 3',
          teamBPlaceholder: 'Winner QF 4',
        ),
        const ScheduledFixture(
          fixtureIndex: 7,
          stage: MatchStage.finalMatch,
          label: 'Final',
          roundNumber: 3,
          teamAPlaceholder: 'Winner SF 1',
          teamBPlaceholder: 'Winner SF 2',
        ),
      ];
    }

    testWidgets(
      'holds up across 320px, 200% scale, dark mode, RTL, and fires tap callbacks',
      (tester) async {
        final fixtures = worstCaseEightTeamBracket();
        final configs = [
          (size: const Size(390, 844), scale: 1.0, b: Brightness.light, d: TextDirection.ltr),
          (size: const Size(320, 568), scale: 1.0, b: Brightness.light, d: TextDirection.ltr),
          (size: const Size(320, 568), scale: 1.35, b: Brightness.dark, d: TextDirection.rtl),
          (size: const Size(390, 844), scale: 2.0, b: Brightness.light, d: TextDirection.ltr),
        ];

        for (final cfg in configs) {
          ScheduledFixture? tapped;
          final errs = await captureRenderErrors(
            tester,
            size: cfg.size,
            textScale: cfg.scale,
            brightness: cfg.b,
            textDirection: cfg.d,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: TournamentKnockoutBracket(
                fixtures: fixtures,
                onTapFixture: (f) => tapped = f,
              ),
            ),
          );
          expect(
            errs,
            isEmpty,
            reason: 'Overflow/error for $cfg:\n${errs.join('\n')}',
          );
          await tester.tap(find.text('Quarter-Final 1'));
          await tester.pump();
          expect(tapped?.fixtureIndex, 1);
        }
      },
    );

    testWidgets('single-match direct Final renders cleanly without overflow',
        (tester) async {
      final errs = await captureRenderErrors(
        tester,
        size: const Size(320, 568),
        textScale: 2.0,
        brightness: Brightness.dark,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: TournamentKnockoutBracket(
            fixtures: const [
              ScheduledFixture(
                fixtureIndex: 1,
                stage: MatchStage.finalMatch,
                label: 'Final',
                roundNumber: 1,
                teamA: 'Royal Challengers of Metropolitan Cricket Club',
                teamB: 'Lahore Qalandars Tape-Ball Champions XI',
              ),
            ],
            onTapFixture: (_) {},
            onScheduleFixture: (_) {},
          ),
        ),
      );
      expect(errs, isEmpty, reason: errs.join('\n'));
    });

    testWidgets(
      '6-team & 10-team brackets separate rounds cleanly and hide TAP TO SCORE when readOnly',
      (tester) async {
        final tourney10 = Tournament(
          id: 't10',
          name: 'Ten Team Cup',
          oversLimit: 6,
          formatLabel: '6 ov',
          structure: TournamentStructure.knockout,
          entries: [
            for (var i = 1; i <= 10; i++)
              TournamentTeamEntry(
                id: 'e$i',
                tournamentId: 't10',
                adHocName: 'Club $i',
                seedOrder: i,
                createdAt: DateTime(2026, 12, 25),
              ),
          ],
          createdAt: DateTime(2026, 12, 25),
        );
        final overview10 = TournamentEngine.deriveOverview(tourney10, const []);
        final errs = await captureRenderErrors(
          tester,
          size: const Size(390, 844),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: TournamentKnockoutBracket(
              fixtures: overview10.knockoutFixtures,
              readOnly: true,
              onTapFixture: (_) {},
            ),
          ),
        );
        expect(errs, isEmpty, reason: errs.join('\n'));
        // Round 1 and Quarter-Finals must render as distinct round columns
        expect(find.text('ROUND 1'), findsOneWidget);
        expect(find.text('QUARTER-FINALS'), findsOneWidget);
        expect(find.text('SEMI-FINALS'), findsOneWidget);
        expect(find.text('FINAL'), findsOneWidget);
        // Spectators must never see TAP TO SCORE
        expect(find.text('TAP TO SCORE'), findsNothing);
        expect(find.text('UPCOMING'), findsWidgets);

        // Also verify 6-team bye bracket (QF with 2 matches -> SF with 2 matches -> Final)
        final tourney6 = Tournament(
          id: 't6',
          name: 'Six Team Cup',
          oversLimit: 6,
          formatLabel: '6 ov',
          structure: TournamentStructure.knockout,
          entries: [
            for (var i = 1; i <= 6; i++)
              TournamentTeamEntry(
                id: 'e6_$i',
                tournamentId: 't6',
                adHocName: 'Squad $i',
                seedOrder: i,
                createdAt: DateTime(2026, 12, 25),
              ),
          ],
          createdAt: DateTime(2026, 12, 25),
        );
        final overview6 = TournamentEngine.deriveOverview(tourney6, const []);
        final errs6 = await captureRenderErrors(
          tester,
          size: const Size(390, 844),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: TournamentKnockoutBracket(
              fixtures: overview6.knockoutFixtures,
              readOnly: true,
              onTapFixture: (_) {},
            ),
          ),
        );
        expect(errs6, isEmpty, reason: errs6.join('\n'));
        expect(find.text('QUARTER-FINALS'), findsOneWidget);
        expect(find.text('SEMI-FINALS'), findsOneWidget);
        expect(find.text('FINAL'), findsOneWidget);
      },
    );
  });

  group('Break-UI: CreasePinCodeInput & CreaseQrCodeCard (#18)', () {
    testWidgets(
      'fits 320px + dark + RTL + error state and auto-submits on 6th digit',
      (tester) async {
        final ctrl = TextEditingController();
        addTearDown(ctrl.dispose);
        String? completedCode;

        final errs = await captureRenderErrors(
          tester,
          size: const Size(320, 568),
          textScale: 1.5,
          brightness: Brightness.dark,
          textDirection: TextDirection.rtl,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                CreasePinCodeInput(
                  controller: ctrl,
                  autofocus: false,
                  errorText:
                      'Code not found or expired. Check the 6 digits with the current scorer.',
                  onCompleted: (c) => completedCode = c,
                ),
                const SizedBox(height: 16),
                const CreaseQrCodeCard(
                  data:
                      'https://abdurrehmanbhatti.github.io/crease/?scorer-code=482910',
                  size: 136,
                  caption: 'Scan with camera to take over scoring',
                ),
              ],
            ),
          ),
        );
        expect(errs, isEmpty, reason: errs.join('\n'));

        await tester.enterText(find.byType(EditableText), '482910');
        await tester.pump();
        expect(completedCode, '482910');
      },
    );
  });

  group('Break-UI: showOpeningPlayersSheet (#14)', () {
    testWidgets(
      'renders cleanly at 320px with worst-case names and Quick Start fills defaults',
      (tester) async {
        final state = sampleMatchState(emptyOpeners: true);
        OpeningPlayersResult? result;
        final errors = <String>[];
        final prev = FlutterError.onError;
        FlutterError.onError = (d) => errors.add(d.toString());

        try {
          await tester.binding.setSurfaceSize(const Size(320, 568));
          await tester.pumpWidget(
            MaterialApp(
              theme: CreaseTheme.dark(),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: const TextScaler.linear(1.35),
                  disableAnimations: true,
                ),
                child: child!,
              ),
              home: Builder(
                builder: (ctx) => Scaffold(
                  body: Center(
                    child: FilledButton(
                      onPressed: () async {
                        result = await showOpeningPlayersSheet(ctx, state);
                      },
                      child: const Text('Open'),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.tap(find.text('Open'));
          await tester.pumpAndSettle();

          expect(find.text('Set opening players'), findsOneWidget);
          await tester.ensureVisible(
            find.text('Quick start (Batter 1, Batter 2 · Bowler 1)'),
          );
          await tester.tap(
            find.text('Quick start (Batter 1, Batter 2 · Bowler 1)'),
          );
          await tester.pumpAndSettle();

          expect(result?.striker, 'Batter 1');
          expect(result?.nonStriker, 'Batter 2');
          expect(result?.bowler, 'Bowler 1');
          expect(errors, isEmpty, reason: errors.join('\n'));
        } finally {
          FlutterError.onError = prev;
          await tester.binding.setSurfaceSize(null);
        }
      },
    );

    testWidgets('hides Non-striker in Last Man Stands mode', (tester) async {
      final config = MatchConfig(
        id: '22222222-2222-4222-8222-222222222222',
        teamA: 'Solo XI',
        teamB: 'Bowlers XI',
        oversLimit: 6,
        playersPerSide: 1,
        lastManStands: true,
        formatLabel: '6 ov',
        openingStriker1Id: 'p1',
        teamAPlayerIds: const ['p1'],
        teamBPlayerIds: const ['b1'],
        adHocPlayers: const {'p1': 'Babar', 'b1': 'Shaheen'},
        createdAt: DateTime(2026, 12, 25),
      );
      final state = CricketEngine.derive(
        config,
        const [],
        playerNamesById: config.adHocPlayers,
      );
      expect(state.activeInnings.isLastManStanding, isTrue);

      OpeningPlayersResult? result;
      await tester.pumpWidget(
        MaterialApp(
          theme: CreaseTheme.light(),
          home: Builder(
            builder: (ctx) => Scaffold(
              body: FilledButton(
                onPressed: () async {
                  result = await showOpeningPlayersSheet(ctx, state);
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Non-striker'), findsNothing);
      await tester.tap(find.text('Quick start (Batter 1 · Bowler 1)'));
      await tester.pumpAndSettle();
      expect(result?.striker, 'Babar');
      expect(result?.nonStriker, isNull);
      expect(result?.bowler, 'Bowler 1');
    });
  });

  group('Break-UI: MatchTeamPickerSheet keyboard inset (#4 & #13)', () {
    testWidgets('survives 280dp software keyboard on 360x640 without overflow',
        (tester) async {
      final errors = <String>[];
      final prev = FlutterError.onError;
      FlutterError.onError = (d) => errors.add(d.toString());

      try {
        await tester.binding.setSurfaceSize(const Size(360, 640));
        await tester.pumpWidget(
          MaterialApp(
            theme: CreaseTheme.light(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                viewInsets: const EdgeInsets.only(bottom: 280),
                disableAnimations: true,
              ),
              child: child!,
            ),
            home: Builder(
              builder: (ctx) => Scaffold(
                body: FilledButton(
                  onPressed: () => showMatchTeamPickerSheet(
                    ctx,
                    isBatting: true,
                    isScheduleMode: false,
                    otherSideName: 'Karachi Kings',
                    otherSideId: null,
                    knownTeams: const {
                      'Lahore Qalandars Metropolitan XI': ['Babar', 'Shaheen'],
                      'Multan Sultans Academy': ['Rizwan'],
                      'Peshawar Zalmi': ['Saim'],
                    },
                    savedTeamIds: const {},
                    savedTeamIdByLowerName: const {},
                    savedTeamLocationByLowerName: const {},
                  ),
                  child: const Text('Pick'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Pick'));
        await tester.pumpAndSettle();

        expect(find.text('Lahore Qalandars Metropolitan XI'), findsOneWidget);
        // Dismiss sheet immediately — verifies deterministic StatefulWidget disposal (no delayed timer)
        Navigator.of(tester.element(find.text('Select batting team'))).pop();
        await tester.pumpAndSettle();
        expect(errors, isEmpty, reason: errors.join('\n'));
      } finally {
        FlutterError.onError = prev;
        await tester.binding.setSurfaceSize(null);
      }
    });
  });

  group('Regression: ScorecardChartsTab RTL, Semantics & scrub lock (#15)', () {
    testWidgets('fires onChartScrubChanged and exposes Semantics labels in RTL',
        (tester) async {
      final state = sampleMatchState();
      final scrubEvents = <bool>[];
      final errs = await captureRenderErrors(
        tester,
        size: const Size(390, 844),
        textDirection: TextDirection.rtl,
        child: ScorecardChartsTab(
          state: state,
          innings: state.innings1,
          hasBothInnings: false,
          selectedInnings: 1,
          onSelectInnings: (_) {},
          onChartScrubChanged: scrubEvents.add,
        ),
      );
      expect(errs, isEmpty, reason: errs.join('\n'));

      final wormSemantics =
          find.bySemanticsLabel(RegExp('Worm graph showing cumulative runs'));
      expect(wormSemantics, findsOneWidget);

      final gesture = await tester.startGesture(
        tester.getCenter(wormSemantics),
      );
      await tester.pump();
      expect(scrubEvents.last, isTrue);

      await gesture.moveBy(const Offset(-40, 0));
      await tester.pump();
      await gesture.up();
      await tester.pump();
      expect(scrubEvents.last, isFalse);
    });

    testWidgets(
      'unmounting ScorecardChartsTab mid-scrub does not throw locked-tree setState',
      (tester) async {
        final state = sampleMatchState();
        var showCharts = true;
        var scrubbing = false;
        late StateSetter parentSetState;

        await tester.pumpWidget(
          MaterialApp(
            theme: CreaseTheme.light(),
            home: StatefulBuilder(
              builder: (context, setState) {
                parentSetState = setState;
                return Scaffold(
                  body: showCharts
                      ? ScorecardChartsTab(
                          state: state,
                          innings: state.innings1,
                          hasBothInnings: false,
                          selectedInnings: 1,
                          onSelectInnings: (_) {},
                          onChartScrubChanged: (v) {
                            if (scrubbing != v) {
                              setState(() => scrubbing = v);
                            }
                          },
                        )
                      : const SizedBox.shrink(),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        final wormSemantics =
            find.bySemanticsLabel(RegExp('Worm graph showing cumulative runs'));
        final gesture = await tester.startGesture(
          tester.getCenter(wormSemantics),
        );
        await tester.pump();
        expect(scrubbing, isTrue);

        // Unmount while finger is still down (simulates back-swipe or tab swap)
        parentSetState(() => showCharts = false);
        await tester.pumpAndSettle();
        await gesture.up();
        await tester.pump();
        expect(scrubbing, isFalse);
      },
    );
  });

  group('Regression: Touch targets >= 48dp (#7) & Toast de-stacking (#12)', () {
    testWidgets('ScoringSyncPill, LiveCreaseCard, and CreaseSegmentedPill >= 48dp',
        (tester) async {
      final state = sampleMatchState();
      await tester.pumpWidget(
        MaterialApp(
          theme: CreaseTheme.light(),
          home: Scaffold(
            body: Column(
              children: [
                ScoringSyncPill(
                  unsyncedCount: 3,
                  isSyncing: false,
                  showOffline: true,
                  onRetry: () {},
                ),
                CreaseSegmentedPill<int>(
                  items: const [
                    (value: 0, label: 'All'),
                    (value: 1, label: 'Live'),
                  ],
                  selected: 0,
                  onChanged: (_) {},
                ),
                LiveCreaseCard(
                  strikerEmpty: false,
                  nonStrikerEmpty: false,
                  striker: state.innings1.batters.first,
                  nonStriker: state.innings1.batters.last,
                  bowler: state.innings1.bowlers.first,
                  needsNewBowler: false,
                  onSwapStrike: () {},
                  onSelectNextBatter: () {},
                  onSelectNextBowler: () {},
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      final pillSize = tester.getSize(find.byType(CreaseSegmentedPill<int>));
      expect(pillSize.height, greaterThanOrEqualTo(48));

      final syncHitTarget = find.descendant(
        of: find.byType(ScoringSyncPill),
        matching: find.byType(GestureDetector),
      );
      expect(
        tester.getSize(syncHitTarget.first).height,
        greaterThanOrEqualTo(48),
      );

      final batterInks = find.descendant(
        of: find.byType(LiveCreaseCard),
        matching: find.byType(InkWell),
      );
      for (var i = 0; i < batterInks.evaluate().length; i++) {
        expect(
          tester.getSize(batterInks.at(i)).height,
          greaterThanOrEqualTo(48),
        );
      }
    });

    testWidgets('showCreaseToast replaces previous toast instead of stacking',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: CreaseTheme.light(),
          home: Builder(
            builder: (ctx) => Scaffold(
              body: FilledButton(
                onPressed: () {
                  showCreaseToast(ctx, 'First toast');
                  showCreaseToast(ctx, 'Second toast');
                },
                child: const Text('Fire'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Fire'));
      await tester.pump();
      expect(find.text('Second toast'), findsOneWidget);
      expect(find.text('First toast'), findsNothing);
    });

    testWidgets('LiveTabView with isActive: false mounts cleanly without timer crash',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: CreaseTheme.light(),
          home: Scaffold(
            body: LiveTabView(
              isActive: false,
              headerSliver: const SliverToBoxAdapter(child: SizedBox.shrink()),
              onLiveCountChanged: (_) {},
              onStartMatch: () {},
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(find.byType(LiveTabView), findsOneWidget);
    });
  });
}
