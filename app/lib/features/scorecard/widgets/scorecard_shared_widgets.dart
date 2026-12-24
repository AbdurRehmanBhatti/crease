import 'package:flutter/material.dart';

import '../../../domain/models.dart';
import '../../../theme/crease_theme.dart';
import '../../../widgets/crease_ui.dart';

/// Innings selector shared across Scorecard, Charts, and Overs tabs.
class ScorecardInningsSwitcher extends StatelessWidget {
  const ScorecardInningsSwitcher({
    super.key,
    required this.state,
    required this.selectedInnings,
    required this.onSelect,
  });

  final DerivedMatchState state;
  final int selectedInnings;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final list = state.allInnings
        .where((i) =>
            i.legalBalls > 0 ||
            i.isDeclared ||
            i.inningsNumber == state.activeInningsNumber)
        .toList();

    if (list.length == 2) {
      return CreaseSegmentedControl<int>(
        items: [
          for (final inn in list)
            (
              value: inn.inningsNumber,
              label: '${inn.battingTeam} (${inn.scoreText})',
              icon: null,
            ),
        ],
        selected: selectedInnings,
        onChanged: onSelect,
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final inn in list)
            Builder(
              builder: (chipCtx) => Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(
                    !state.config.isTestMatch && inn.inningsNumber >= 3
                        ? '${inn.battingTeam} SO (${inn.scoreText})'
                        : '${inn.battingTeam} #${inn.inningsNumber} (${inn.scoreText})',
                  ),
                  selected: selectedInnings == inn.inningsNumber,
                  selectedColor: c.pitchGreen,
                  checkmarkColor: c.onPitchGreen,
                  labelStyle: TextStyle(
                    color: selectedInnings == inn.inningsNumber
                        ? c.onPitchGreen
                        : c.inkPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                  side: BorderSide(
                    color: selectedInnings == inn.inningsNumber
                        ? c.pitchGreen
                        : c.hairline,
                  ),
                  onSelected: (_) {
                    onSelect(inn.inningsNumber);
                    Scrollable.ensureVisible(
                      chipCtx,
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      alignment: 0.5,
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Small ball outcome circle used in the Overs timeline.
class ScorecardSmallBallBadge extends StatelessWidget {
  const ScorecardSmallBallBadge({
    super.key,
    required this.ball,
    this.isSelected = false,
  });

  final BallEvent ball;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final isBoundary =
        !ball.isWicket && (ball.runsOffBat == 4 || ball.runsOffBat == 6);
    Color bg = c.surfaceKey;
    Color border = c.hairline;
    Color fg = c.inkPrimary;
    if (ball.isWicket) {
      bg = c.wicketRed;
      border = c.wicketRed;
      fg = c.onWicketRed;
    } else if (isBoundary) {
      bg = c.pitchGreenSoft;
      border = c.pitchGreen;
      fg = c.pitchGreen;
    }

    return AnimatedContainer(
      duration:
          disableAnimations ? Duration.zero : const Duration(milliseconds: 150),
      curve: Curves.easeOutCubic,
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
        border: Border.all(
          color: isSelected
              ? (ball.isWicket ? c.inkPrimary : c.pitchGreen)
              : border,
          width: isSelected ? 2 : 1,
        ),
        boxShadow: isSelected
            ? [
                BoxShadow(
                  color: (ball.isWicket ? c.wicketRed : c.pitchGreen)
                      .withValues(alpha: 0.24),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            ball.shortMark,
            maxLines: 1,
            style: creaseNumeralStyle(
              color: fg,
              fontSize: ball.shortMark.length > 2 ? 10 : 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

/// Section title shared across Scorecard tabs.
class ScorecardSectionTitle extends StatelessWidget {
  const ScorecardSectionTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleSmall,
      ),
    );
  }
}
