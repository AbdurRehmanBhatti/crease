import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../data/sample_match.dart';
import '../../../domain/cricket_engine.dart';
import '../../../domain/match_summary.dart';
import '../../../domain/models.dart';
import '../../../theme/crease_theme.dart';
import '../../../widgets/crease_ui.dart';
import '../../scoring/dev/scoring_break_ui_sandbox.dart';
import '../widgets/scorecard_charts_tab.dart';
import '../widgets/scorecard_innings_tab.dart';
import '../widgets/scorecard_overs_tab.dart';
import '../widgets/scorecard_overview_tab.dart';

enum ScorecardBreakPreset { demo, worstCase, empty, completed }

/// Dev-only fixtures for stress-testing `ScorecardScreen` (AppBar, Overview,
/// Scorecard/Innings, Charts, Overs) with realistic worst-case cricket data.
class ScorecardBreakUiFixtures {
  ScorecardBreakUiFixtures._();

  static DerivedMatchState demo() => CricketEngine.derive(
        SampleMatchSeed.config(),
        SampleMatchSeed.events(),
      );

  static DerivedMatchState empty() => ScoringBreakUiFixtures.empty();

  static DerivedMatchState worstCaseLive() =>
      ScoringBreakUiFixtures.worstCaseLive();

  static DerivedMatchState worstCaseCompleted() =>
      ScoringBreakUiFixtures.worstCaseCompleted();
}

/// Dev-only sandbox for flipping `ScorecardScreen` between Demo, Worst case,
/// Empty, and Completed fixtures across all 4 tabs. Never mounted in release.
class ScorecardBreakUiSandbox extends StatefulWidget {
  const ScorecardBreakUiSandbox({
    super.key,
    this.initialPreset = ScorecardBreakPreset.demo,
    this.initialTab = 0,
  });

  final ScorecardBreakPreset initialPreset;
  final int initialTab;

  @override
  State<ScorecardBreakUiSandbox> createState() =>
      _ScorecardBreakUiSandboxState();
}

class _ScorecardBreakUiSandboxState extends State<ScorecardBreakUiSandbox>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController = TabController(
    length: 4,
    vsync: this,
    initialIndex: widget.initialTab,
  );
  late ScorecardBreakPreset _preset = widget.initialPreset;
  int _selectedInnings = 1;
  bool _userPickedInnings = false;

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  DerivedMatchState _buildState() => switch (_preset) {
        ScorecardBreakPreset.demo => ScorecardBreakUiFixtures.demo(),
        ScorecardBreakPreset.worstCase =>
          ScorecardBreakUiFixtures.worstCaseLive(),
        ScorecardBreakPreset.empty => ScorecardBreakUiFixtures.empty(),
        ScorecardBreakPreset.completed =>
          ScorecardBreakUiFixtures.worstCaseCompleted(),
      };

  @override
  Widget build(BuildContext context) {
    assert(kDebugMode, 'ScorecardBreakUiSandbox is dev-only.');
    final c = context.crease;
    final state = _buildState();
    final playedInnings = state.allInnings
        .where(
          (i) =>
              i.legalBalls > 0 ||
              i.isDeclared ||
              i.inningsNumber == state.activeInningsNumber,
        )
        .toList();
    final hasBothInnings = playedInnings.length > 1;
    final effectiveInnings =
        _userPickedInnings ? _selectedInnings : state.activeInningsNumber;
    final shownInnings = state.inningsByNumber(effectiveInnings);

    final activeInn = state.activeInnings;
    final isCompleted = state.status == MatchStatus.completed;
    final isStaleLive =
        MatchSummary.fromDerived(state).isStaleLive(state.config);
    final isLiveMatch = state.status == MatchStatus.live && !isStaleLive;
    final crr = activeInn.legalBalls > 0
        ? (activeInn.totalRuns * 6.0 / activeInn.legalBalls).toStringAsFixed(2)
        : null;
    final showAppBarCrr = crr != null &&
        isLiveMatch &&
        MediaQuery.sizeOf(context).width >= 360 &&
        MediaQuery.textScalerOf(context).scale(14) <= 18;

    return Scaffold(
      backgroundColor: c.ground,
      appBar: AppBar(
        backgroundColor: c.heroSurface,
        foregroundColor: c.heroInkPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 0,
        title: isCompleted
            ? Row(
                children: [
                  Flexible(
                    child: Text(
                      state.config.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            color: c.heroInkPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: c.heroAccentGreen.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'FINAL',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                            color: c.heroAccentGreen,
                          ),
                    ),
                  ),
                ],
              )
            : Row(
                children: [
                  if (isLiveMatch) ...[
                    CreaseLiveDot(size: 7, color: c.heroAccentGreen),
                    const SizedBox(width: 8),
                  ] else if (isStaleLive) ...[
                    Icon(
                      Icons.pause_circle_outline_rounded,
                      size: 14,
                      color: c.heroInkSecondary,
                    ),
                    const SizedBox(width: 6),
                  ],
                  Expanded(
                    child: Text(
                      activeInn.battingTeam,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            color: c.heroInkPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    flex: 0,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            activeInn.scoreText,
                            maxLines: 1,
                            style: creaseNumeralStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: c.heroInkPrimary,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '(${activeInn.oversText})',
                            maxLines: 1,
                            style: creaseNumeralStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: c.heroInkSecondary,
                            ),
                          ),
                          if (showAppBarCrr) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: c.heroAccentGreen.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'CRR $crr',
                                maxLines: 1,
                                style: creaseNumeralStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: c.heroAccentGreen,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
        actions: [
          if (!isCompleted)
            IconButton(
              tooltip: 'Resume scoring',
              icon: Icon(
                Icons.sports_cricket_rounded,
                size: 20,
                color: c.heroAccentGreen,
              ),
              onPressed: () {},
            ),
          IconButton(
            tooltip: 'Share match summary & live link',
            icon: Icon(Icons.share_rounded, color: c.heroInkPrimary),
            onPressed: () {},
          ),
        ],
      ),
      body: Stack(
        children: [
          SafeArea(
            top: false,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: CreaseTabBarPill(
                    controller: _tabController,
                    labels: const ['Overview', 'Scorecard', 'Charts', 'Overs'],
                  ),
                ),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      ScorecardOverviewTab(
                        state: state,
                        innings: shownInnings,
                      ),
                      ScorecardInningsTab(
                        state: state,
                        innings: shownInnings,
                        hasBothInnings: hasBothInnings,
                        selectedInnings: effectiveInnings,
                        onSelectInnings: (v) => setState(() {
                          _userPickedInnings = true;
                          _selectedInnings = v;
                        }),
                      ),
                      ScorecardChartsTab(
                        state: state,
                        innings: shownInnings,
                        hasBothInnings: hasBothInnings,
                        selectedInnings: effectiveInnings,
                        onSelectInnings: (v) => setState(() {
                          _userPickedInnings = true;
                          _selectedInnings = v;
                        }),
                      ),
                      ScorecardOversTab(
                        state: state,
                        innings: shownInnings,
                        hasBothInnings: hasBothInnings,
                        selectedInnings: effectiveInnings,
                        onSelectInnings: (v) => setState(() {
                          _userPickedInnings = true;
                          _selectedInnings = v;
                        }),
                        onEditBall: (_) {},
                      ),
                    ],
                  ),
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
                        (ScorecardBreakPreset.demo, 'Demo'),
                        (ScorecardBreakPreset.worstCase, 'Worst'),
                        (ScorecardBreakPreset.empty, 'Empty'),
                        (ScorecardBreakPreset.completed, 'Final'),
                      ])
                        GestureDetector(
                          onTap: () => setState(() {
                            _preset = entry.$1;
                            _userPickedInnings = false;
                          }),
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
