import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/models.dart';
import '../../../theme/crease_theme.dart';
import '../../../widgets/crease_ui.dart';
import '../../../widgets/glass_surface.dart';
import 'scorecard_shared_widgets.dart';

/// Over-by-over timeline tab inside `ScorecardScreen`.
/// Tap any ball circle to inspect the exact delivery readout inline.
class ScorecardOversTab extends StatefulWidget {
  const ScorecardOversTab({
    super.key,
    required this.state,
    required this.innings,
    required this.hasBothInnings,
    required this.selectedInnings,
    required this.onSelectInnings,
    this.onEditBall,
  });

  final DerivedMatchState state;
  final DerivedInningsState innings;
  final bool hasBothInnings;
  final int selectedInnings;
  final ValueChanged<int> onSelectInnings;
  final ValueChanged<BallEvent>? onEditBall;

  @override
  State<ScorecardOversTab> createState() => _ScorecardOversTabState();
}

class _ScorecardOversTabState extends State<ScorecardOversTab> {
  String? _selectedBallId;

  @override
  void didUpdateWidget(covariant ScorecardOversTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedInnings != widget.selectedInnings) {
      _selectedBallId = null;
    }
  }

  String _describeBall(OverSummary ov, int indexInOver, BallEvent b) {
    final names = widget.state.resolvedPlayerNames;
    final bowler = names[b.bowlerId] ?? ov.bowler;
    final batter = names[b.strikerId] ?? 'Batter';

    var legalCount = 0;
    for (var i = 0; i <= indexInOver; i++) {
      if (ov.balls[i].isLegalDelivery) legalCount++;
    }
    final ballNo = '${ov.overNumber - 1}.${legalCount.clamp(1, 6)}';

    final String outcome;
    if (b.isWicket) {
      final summary = b.dismissalSummary(names);
      outcome = summary ?? (b.wicketType?.label ?? 'Wicket');
    } else if (b.extraType != ExtraType.none) {
      final extraName = b.extraType.displayLabel;
      final runLabel = b.totalRuns == 1 ? '1 run' : '${b.totalRuns} runs';
      outcome = '$extraName · $runLabel';
    } else if (b.runsOffBat == 6) {
      outcome = 'SIX (6 runs)';
    } else if (b.runsOffBat == 4) {
      outcome = 'FOUR (4 runs)';
    } else if (b.runsOffBat == 0) {
      outcome = 'Dot ball';
    } else {
      outcome = b.runsOffBat == 1 ? '1 run' : '${b.runsOffBat} runs';
    }

    return '$ballNo · $bowler to $batter · $outcome';
  }

  Widget _buildSelectedBallCard(
    BuildContext context,
    OverSummary ov,
    int selectedIndex,
    BallEvent selectedBall,
  ) {
    final c = context.crease;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: selectedBall.isWicket
            ? c.wicketRedSoft
            : (selectedBall.runsOffBat == 4 || selectedBall.runsOffBat == 6)
                ? c.pitchGreenSoft
                : c.surfaceKey,
        borderRadius: BorderRadius.circular(CreaseRadius.badge),
        border: Border.all(
          color: selectedBall.isWicket
              ? c.wicketRed.withValues(alpha: 0.28)
              : c.hairlineSubtle,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _describeBall(ov, selectedIndex, selectedBall),
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: selectedBall.isWicket ? c.wicketRed : c.inkPrimary,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
          if (widget.onEditBall != null) ...[
            const SizedBox(width: 8),
            TextButton.icon(
              onPressed: () => widget.onEditBall!(selectedBall),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: const Size(48, 48),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              icon: const Icon(Icons.edit_outlined, size: 14),
              label: const Text('Edit'),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final nonEmptyOvers = widget.innings.overs
        .where((o) => o.balls.isNotEmpty)
        .toList()
        .reversed
        .toList();

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.hasBothInnings) ...[
                  ScorecardInningsSwitcher(
                    state: widget.state,
                    selectedInnings: widget.selectedInnings,
                    onSelect: widget.onSelectInnings,
                  ),
                  const SizedBox(height: 14),
                ],
                if (nonEmptyOvers.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 48),
                    child: Center(
                      child: Text(
                        'No balls bowled yet.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: 4,
                      bottom: 8,
                    ),
                    child: Text(
                      widget.onEditBall != null
                          ? 'Tap any delivery to inspect or edit'
                          : 'Tap any delivery to inspect ball details',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: c.inkSecondary,
                          ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (nonEmptyOvers.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            sliver: SliverList.separated(
              itemCount: nonEmptyOvers.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final ov = nonEmptyOvers[i];
                final wickets = ov.balls.where((b) => b.isWicket).toList();
                final selectedIndex = ov.balls
                    .indexWhere((b) => b.id == _selectedBallId);
                final selectedBall =
                    selectedIndex >= 0 ? ov.balls[selectedIndex] : null;

                return GlassSurface(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            flex: 3,
                            child: Text(
                              'Over ${ov.overNumber} · ${ov.bowler}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            flex: 2,
                            child: Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: AlignmentDirectional.centerEnd,
                                child: Text(
                                  '${ov.runsInOver} run${ov.runsInOver == 1 ? '' : 's'}${ov.wicketsInOver > 0 ? ' · ${ov.wicketsInOver} wkt${ov.wicketsInOver == 1 ? '' : 's'}' : ''}',
                                  maxLines: 1,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelMedium
                                      ?.copyWith(
                                        color: ov.wicketsInOver > 0
                                            ? c.wicketRed
                                            : c.inkSecondary,
                                      ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 2,
                        runSpacing: 2,
                        children: [
                          for (final b in ov.balls)
                            CreasePressable(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() {
                                  _selectedBallId =
                                      _selectedBallId == b.id ? null : b.id;
                                });
                              },
                              borderRadius: BorderRadius.circular(999),
                              scale: 0.92,
                              child: SizedBox(
                                width: 48,
                                height: 48,
                                child: Center(
                                  child: ScorecardSmallBallBadge(
                                    ball: b,
                                    isSelected: _selectedBallId == b.id,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (disableAnimations)
                        if (selectedBall != null)
                          _buildSelectedBallCard(
                            context,
                            ov,
                            selectedIndex,
                            selectedBall,
                          )
                        else
                          const SizedBox.shrink()
                      else
                        AnimatedSize(
                          duration: const Duration(milliseconds: 180),
                          curve: Curves.easeOutCubic,
                          alignment: Alignment.topCenter,
                          child: selectedBall != null
                              ? _buildSelectedBallCard(
                                  context,
                                  ov,
                                  selectedIndex,
                                  selectedBall,
                                )
                              : const SizedBox.shrink(),
                        ),
                      for (final w in wickets)
                        if (w.id != _selectedBallId &&
                            w.dismissalSummary(widget.state.resolvedPlayerNames) !=
                                null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              w.dismissalSummary(
                                widget.state.resolvedPlayerNames,
                              )!,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelMedium
                                  ?.copyWith(color: c.wicketRed),
                            ),
                          ),
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
