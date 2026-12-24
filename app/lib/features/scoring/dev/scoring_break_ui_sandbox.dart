import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../data/sample_match.dart';
import '../../../domain/cricket_engine.dart';
import '../../../domain/models.dart';
import '../../../theme/crease_theme.dart';
import '../../../widgets/crease_ui.dart';
import '../widgets/live_crease_card.dart';
import '../widgets/scoring_header_widgets.dart';
import '../widgets/scoring_keypad_sheet.dart';

enum ScoringBreakPreset { demo, worstCase, empty, inningsBreak, completed }

/// Dev-only fixtures for stress-testing the Scoring Screen with realistic
/// worst-case data (long names, high scores, emoji/diacritics/RTL, 0-item
/// states, max-overs badges, long dismissal summaries, and offline queues).
class ScoringBreakUiFixtures {
  ScoringBreakUiFixtures._();

  static const _matchId = '00000000-0000-4000-8000-000000009999';

  static DerivedMatchState demo() {
    return CricketEngine.derive(
      SampleMatchSeed.config(),
      SampleMatchSeed.events(),
    );
  }

  static DerivedMatchState empty() {
    final cfg = MatchConfig(
      id: _matchId,
      teamA: 'J',
      teamB: 'X',
      oversLimit: 1,
      playersPerSide: 6,
      formatLabel: '1ov',
      battingFirstSide: MatchSide.a,
      createdAt: DateTime(2026, 12, 24, 15, 0),
    );
    return CricketEngine.derive(cfg, const []);
  }

  static DerivedMatchState worstCaseLive() {
    const teamA = '🏏 Gulberg Gymkhana Warriors XI — Lahore Central';
    const teamB = 'نور الهدى کرکٹ کلب — Rawalpindi Cantt';
    const strikerId = 'p-striker';
    const nonStrikerId = 'p-nonstriker';
    const outBatterId = 'p-out';
    const bowlerId = 'p-bowler';
    const fielderId = 'p-fielder';

    const names = <String, String>{
      strikerId: 'Muhammad Fakhar-ud-Din Al-Qureshi III',
      nonStrikerId: 'Đặng Thị Ngọc Hân',
      outBatterId: '🦊 Fox',
      bowlerId: 'Aleksandra Wiśniewska-Kowalczyk',
      fielderId: 'Konstantin Oberhauser-Wettstein',
    };

    final cfg = MatchConfig(
      id: _matchId,
      teamA: teamA,
      teamB: teamB,
      oversLimit: 50,
      playersPerSide: 11,
      maxOversPerBowler: 10,
      formatLabel: '50-OVER ODI',
      visibility: BroadcastVisibility.public,
      battingFirstSide: MatchSide.b,
      firstInningsTargetOverride: 412,
      openingStriker2Id: strikerId,
      openingNonStriker2Id: nonStrikerId,
      openingBowler2Id: bowlerId,
      teamAPlayerIds: const [strikerId, nonStrikerId, outBatterId],
      teamBPlayerIds: const [bowlerId, fielderId],
      adHocPlayers: names,
      createdAt: DateTime(2026, 12, 24, 14, 0),
    );

    final baseTime = DateTime(2026, 12, 24, 14, 5);
    final events = <BallEvent>[];
    var seq = 1;

    // 49 completed overs + 5 balls in the 50th over (high total, 9 wickets,
    // bowler at 10.0 overs max, extras, free-hit active, recent wicket).
    // Keep event count compact but realistic: 10 overs by Aleksandra (60 legal
    // balls, 104 runs, 5 wickets) + 39 overs + 5 balls by fielderId.
    for (var ov = 0; ov < 49; ov++) {
      final bw = ov < 10 ? bowlerId : fielderId;
      for (var b = 0; b < 6; b++) {
        final isWkt = ov < 5 && b == 5;
        final runs = isWkt ? 0 : (b == 0 ? 6 : (b == 1 ? 4 : 1));
        events.add(
          BallEvent(
            id: 'wc-$seq',
            matchId: _matchId,
            inningsNumber: 2,
            sequenceNumber: seq,
            strikerId: isWkt ? outBatterId : strikerId,
            nonStrikerId: nonStrikerId,
            bowlerId: bw,
            runsOffBat: runs,
            isWicket: isWkt,
            wicketType: isWkt ? WicketType.caught : null,
            dismissedBatterId: isWkt ? outBatterId : null,
            fielderId: isWkt ? fielderId : null,
            nextBatterId: isWkt ? strikerId : null,
            synced: false,
            createdAt: baseTime.add(Duration(seconds: seq * 15)),
          ),
        );
        seq++;
      }
    }

    // Current over (over 50): 5 legal balls + wides + no-ball (leaving Free Hit active!)
    final finalOverBalls = <BallEvent>[
      BallEvent(
        id: 'wc-$seq',
        matchId: _matchId,
        inningsNumber: 2,
        sequenceNumber: seq++,
        strikerId: strikerId,
        nonStrikerId: nonStrikerId,
        bowlerId: bowlerId,
        extraType: ExtraType.wide,
        extraRuns: 5,
        synced: false,
        createdAt: baseTime.add(Duration(seconds: seq * 15)),
      ),
      BallEvent(
        id: 'wc-$seq',
        matchId: _matchId,
        inningsNumber: 2,
        sequenceNumber: seq++,
        strikerId: strikerId,
        nonStrikerId: nonStrikerId,
        bowlerId: bowlerId,
        runsOffBat: 6,
        synced: false,
        createdAt: baseTime.add(Duration(seconds: seq * 15)),
      ),
      BallEvent(
        id: 'wc-$seq',
        matchId: _matchId,
        inningsNumber: 2,
        sequenceNumber: seq++,
        strikerId: strikerId,
        nonStrikerId: nonStrikerId,
        bowlerId: bowlerId,
        runsOffBat: 4,
        synced: false,
        createdAt: baseTime.add(Duration(seconds: seq * 15)),
      ),
      BallEvent(
        id: 'wc-$seq',
        matchId: _matchId,
        inningsNumber: 2,
        sequenceNumber: seq++,
        strikerId: outBatterId,
        nonStrikerId: nonStrikerId,
        bowlerId: bowlerId,
        isWicket: true,
        wicketType: WicketType.caught,
        dismissedBatterId: outBatterId,
        fielderId: fielderId,
        nextBatterId: strikerId,
        synced: false,
        createdAt: baseTime.add(Duration(seconds: seq * 15)),
      ),
      BallEvent(
        id: 'wc-$seq',
        matchId: _matchId,
        inningsNumber: 2,
        sequenceNumber: seq++,
        strikerId: strikerId,
        nonStrikerId: nonStrikerId,
        bowlerId: bowlerId,
        extraType: ExtraType.legBye,
        extraRuns: 4,
        synced: false,
        createdAt: baseTime.add(Duration(seconds: seq * 15)),
      ),
      BallEvent(
        id: 'wc-$seq',
        matchId: _matchId,
        inningsNumber: 2,
        sequenceNumber: seq++,
        strikerId: strikerId,
        nonStrikerId: nonStrikerId,
        bowlerId: bowlerId,
        runsOffBat: 2,
        synced: false,
        createdAt: baseTime.add(Duration(seconds: seq * 15)),
      ),
      BallEvent(
        id: 'wc-$seq',
        matchId: _matchId,
        inningsNumber: 2,
        sequenceNumber: seq++,
        strikerId: strikerId,
        nonStrikerId: nonStrikerId,
        bowlerId: bowlerId,
        runsOffBat: 4,
        extraType: ExtraType.noBall,
        extraRuns: 1,
        synced: false,
        createdAt: baseTime.add(Duration(seconds: seq * 15)),
      ),
    ];
    events.addAll(finalOverBalls);

    return CricketEngine.derive(
      cfg,
      events,
      forcedInnings: 2,
      manualStrikerIdOverride: strikerId,
      manualNonStrikerIdOverride: nonStrikerId,
      manualBowlerIdOverride: bowlerId,
    );
  }

  static DerivedMatchState worstCaseInningsBreak() {
    const teamA = '🏏 Gulberg Gymkhana Warriors XI — Lahore Central';
    const teamB = 'نور الهدى کرکٹ کلب — Rawalpindi Cantt';
    const strikerId = 'p-striker';
    const nonStrikerId = 'p-nonstriker';
    const bowlerId = 'p-bowler';

    final cfg = MatchConfig(
      id: _matchId,
      teamA: teamA,
      teamB: teamB,
      oversLimit: 1,
      playersPerSide: 11,
      formatLabel: '50-OVER ODI',
      battingFirstSide: MatchSide.a,
      openingStriker1Id: strikerId,
      openingNonStriker1Id: nonStrikerId,
      openingBowler1Id: bowlerId,
      adHocPlayers: const {
        strikerId: 'Muhammad Fakhar-ud-Din Al-Qureshi III',
        nonStrikerId: 'Đặng Thị Ngọc Hân',
        bowlerId: 'Aleksandra Wiśniewska-Kowalczyk',
      },
      createdAt: DateTime(2026, 12, 24, 14, 0),
    );

    final events = <BallEvent>[
      for (var i = 1; i <= 6; i++)
        BallEvent(
          id: 'ib-$i',
          matchId: _matchId,
          inningsNumber: 1,
          sequenceNumber: i,
          strikerId: strikerId,
          nonStrikerId: nonStrikerId,
          bowlerId: bowlerId,
          runsOffBat: 6,
          createdAt: DateTime(2026, 12, 24, 14, 0, i * 10),
        ),
    ];
    return CricketEngine.derive(cfg, events);
  }

  static DerivedMatchState worstCaseCompleted() {
    const teamA = '🏏 Gulberg Gymkhana Warriors XI — Lahore Central';
    const teamB = 'نور الهدى کرکٹ کلب — Rawalpindi Cantt';
    const p1 = 'p-mvp';
    const p2 = 'p-ns';
    const bw = 'p-bw';

    final cfg = MatchConfig(
      id: _matchId,
      teamA: teamA,
      teamB: teamB,
      oversLimit: 1,
      playersPerSide: 11,
      formatLabel: '50-OVER ODI',
      tournamentId: 'tour-1',
      battingFirstSide: MatchSide.a,
      openingStriker1Id: p1,
      openingNonStriker1Id: p2,
      openingBowler1Id: bw,
      openingStriker2Id: bw,
      openingNonStriker2Id: p2,
      openingBowler2Id: p1,
      adHocPlayers: const {
        p1: '🦊 Fox-Al-Qureshi-Montgomery III',
        p2: 'Đặng Thị Ngọc Hân',
        bw: 'Aleksandra Wiśniewska-Kowalczyk',
      },
      createdAt: DateTime(2026, 12, 24, 14, 0),
    );

    final events = <BallEvent>[
      for (var i = 1; i <= 6; i++)
        BallEvent(
          id: 'c1-$i',
          matchId: _matchId,
          inningsNumber: 1,
          sequenceNumber: i,
          strikerId: p1,
          nonStrikerId: p2,
          bowlerId: bw,
          runsOffBat: 6,
          createdAt: DateTime(2026, 12, 24, 14, 0, i * 10),
        ),
      for (var i = 1; i <= 6; i++)
        BallEvent(
          id: 'c2-$i',
          matchId: _matchId,
          inningsNumber: 2,
          sequenceNumber: 6 + i,
          strikerId: bw,
          nonStrikerId: p2,
          bowlerId: p1,
          runsOffBat: i == 6 ? 0 : 6,
          isWicket: i == 6,
          wicketType: i == 6 ? WicketType.bowled : null,
          dismissedBatterId: i == 6 ? bw : null,
          createdAt: DateTime(2026, 12, 24, 14, 2, i * 10),
        ),
    ];
    return CricketEngine.derive(cfg, events);
  }
}

/// Dev-only sandbox for flipping the Scoring Screen between Demo, Worst case,
/// Empty, Innings Break, and Completed fixtures. Never mounted in release builds.
class ScoringBreakUiSandbox extends StatefulWidget {
  const ScoringBreakUiSandbox({
    super.key,
    this.initialPreset = ScoringBreakPreset.demo,
  });

  final ScoringBreakPreset initialPreset;

  @override
  State<ScoringBreakUiSandbox> createState() => _ScoringBreakUiSandboxState();
}

class _ScoringBreakUiSandboxState extends State<ScoringBreakUiSandbox> {
  late ScoringBreakPreset _preset = widget.initialPreset;

  DerivedMatchState _buildState() => switch (_preset) {
        ScoringBreakPreset.demo => ScoringBreakUiFixtures.demo(),
        ScoringBreakPreset.worstCase => ScoringBreakUiFixtures.worstCaseLive(),
        ScoringBreakPreset.empty => ScoringBreakUiFixtures.empty(),
        ScoringBreakPreset.inningsBreak =>
          ScoringBreakUiFixtures.worstCaseInningsBreak(),
        ScoringBreakPreset.completed =>
          ScoringBreakUiFixtures.worstCaseCompleted(),
      };

  @override
  Widget build(BuildContext context) {
    assert(kDebugMode, 'ScoringBreakUiSandbox is dev-only.');
    final c = context.crease;
    final state = _buildState();
    final inn = state.activeInnings;
    final strikerStats = inn.batterByName(inn.striker);
    final nonStrikerStats = inn.batterByName(inn.nonStriker);
    final bowlerStats = inn.bowlerByName(inn.currentBowler);
    final currentOver = inn.overs.isNotEmpty ? inn.overs.last : null;
    final previousOver =
        inn.overs.length >= 2 ? inn.overs[inn.overs.length - 2] : null;
    BallEvent? recentWicket;
    if (currentOver != null) {
      for (final b in currentOver.balls.reversed) {
        if (b.isWicket) {
          recentWicket = b;
          break;
        }
      }
    }

    return Scaffold(
      backgroundColor: c.ground,
      body: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                TopMatchBar(
                  title: state.config.title,
                  formatLabel: state.config.formatLabel,
                  isLive: state.status == MatchStatus.live,
                  isPublicLive: state.config.isPublicLive,
                  onBack: () {},
                  onOptions: () {},
                  onScorecard: () {},
                ),
                ScoringSyncPill(
                  unsyncedCount: _preset == ScoringBreakPreset.worstCase
                      ? 1284
                      : state.unsyncedCount,
                  isSyncing: false,
                  showOffline: _preset == ScoringBreakPreset.worstCase,
                  onRetry: () {},
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 64),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              flex: 3,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      CreaseTeamBadge(
                                        name: inn.battingTeam,
                                        size: 22,
                                        highlighted: true,
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          inn.battingTeam,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleSmall
                                              ?.copyWith(
                                                color: c.pitchGreen,
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: AlignmentDirectional.centerStart,
                                    child: Text.rich(
                                      TextSpan(
                                        children: [
                                          TextSpan(
                                            text: '${inn.totalRuns}',
                                            style: creaseNumeralStyle(
                                              fontSize: 60,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: -1.6,
                                              height: 0.98,
                                              color: c.inkPrimary,
                                            ),
                                          ),
                                          TextSpan(
                                            text: '/${inn.wickets}',
                                            style: creaseNumeralStyle(
                                              fontSize: 46,
                                              fontWeight: FontWeight.w500,
                                              letterSpacing: -0.8,
                                              height: 0.98,
                                              color: c.inkSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${inn.oversText}${inn.oversLimit > 0 ? ' / ${inn.oversLimit}' : ''} ov · Extras ${inn.wides + inn.noBalls + inn.byes + inn.legByes}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(fontSize: 13),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Flexible(
                              flex: 2,
                              child: Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: AlignmentDirectional.centerEnd,
                                  child: ChaseOrRateStack(
                                    innings: inn,
                                    status: state.status,
                                    isTestMatch: state.config.isTestMatch,
                                    leadTrailText: state.leadTrailText,
                                    resultSummary: state.resultSummary,
                                    onShare: () {},
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        LiveCreaseCard(
                          strikerEmpty: inn.striker.isEmpty,
                          nonStrikerEmpty: inn.nonStriker.isEmpty,
                          isLastManStanding: inn.isLastManStanding,
                          maxOversPerBowler: state.config.maxOversPerBowler,
                          striker: strikerStats,
                          nonStriker: nonStrikerStats,
                          bowler: bowlerStats,
                          needsNewBowler: inn.currentBowler.isEmpty,
                          isOpeningSelection:
                              inn.legalBalls == 0 && inn.wickets == 0,
                          onSwapStrike: () {},
                          onSelectNextBatter: () {},
                          onSelectNonStriker: () {},
                          onSelectNextBowler: () {},
                        ),
                        const SizedBox(height: 12),
                        OverTimeline(
                          previousOver: previousOver,
                          currentOver: currentOver,
                          recentWicket: recentWicket,
                          hideEmptySlots: state.status == MatchStatus.completed,
                          playerNamesById: state.resolvedPlayerNames,
                          onBallTap: (_) {},
                        ),
                      ],
                    ),
                  ),
                ),
                if (state.status == MatchStatus.inningsBreak)
                  InningsBreakSheet(
                    state: state,
                    onStartNextInnings: () {},
                    onHandOver: () {},
                    onUndoLastBall: () {},
                    onEnforceFollowOn: () {},
                  )
                else if (state.status == MatchStatus.completed)
                  MatchCompleteSheet(
                    state: state,
                    onShare: () {},
                    onViewScorecard: () {},
                    onUndoLastBall: () {},
                    onDone: () {},
                    onPlaySuperOver: () {},
                    onPlayerTap: (_) {},
                    onSignInToBackup: () {},
                  )
                else
                  GlassScoringSheet(
                    onRunTap: (_) {},
                    onExtraTap: (_) {},
                    onWicketTap: () {},
                    onRunOutTap: () {},
                    onUndoTap: () {},
                  ),
              ],
            ),
          ),
          // Plain, neutral dev-only toggle fixed at bottom-center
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
                          (ScoringBreakPreset.demo, 'Demo'),
                          (ScoringBreakPreset.worstCase, 'Worst'),
                          (ScoringBreakPreset.empty, 'Empty'),
                          (ScoringBreakPreset.inningsBreak, 'Break'),
                          (ScoringBreakPreset.completed, 'Final'),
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
