import 'package:flutter/material.dart';

import '../../../domain/models.dart';
import '../../../theme/crease_theme.dart';
import '../../../widgets/glass_surface.dart';
import 'scorecard_shared_widgets.dart';

/// Over-by-over timeline tab inside `ScorecardScreen`.
class ScorecardOversTab extends StatelessWidget {
  const ScorecardOversTab({
    super.key,
    required this.state,
    required this.innings,
    required this.hasBothInnings,
    required this.selectedInnings,
    required this.onSelectInnings,
  });

  final DerivedMatchState state;
  final DerivedInningsState innings;
  final bool hasBothInnings;
  final int selectedInnings;
  final ValueChanged<int> onSelectInnings;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final nonEmptyOvers =
        innings.overs.where((o) => o.balls.isNotEmpty).toList().reversed.toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
      children: [
        if (hasBothInnings) ...[
          ScorecardInningsSwitcher(
            state: state,
            selectedInnings: selectedInnings,
            onSelect: onSelectInnings,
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
          for (var i = 0; i < nonEmptyOvers.length; i++) ...[
            Builder(
              builder: (context) {
                final ov = nonEmptyOvers[i];
                final wickets = ov.balls.where((b) => b.isWicket).toList();
                return GlassSurface(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Over ${ov.overNumber} · ${ov.bowler}',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          Text(
                            '${ov.runsInOver} run${ov.runsInOver == 1 ? '' : 's'}${ov.wicketsInOver > 0 ? ' · ${ov.wicketsInOver} wkt' : ''}',
                            style:
                                Theme.of(context).textTheme.labelMedium?.copyWith(
                                      color: ov.wicketsInOver > 0
                                          ? c.wicketRed
                                          : c.inkSecondary,
                                    ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final b in ov.balls)
                            ScorecardSmallBallBadge(ball: b),
                        ],
                      ),
                      for (final w in wickets)
                        if (w.dismissalSummary(state.resolvedPlayerNames) != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              w.dismissalSummary(state.resolvedPlayerNames)!,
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
            if (i != nonEmptyOvers.length - 1) const SizedBox(height: 10),
          ],
      ],
    );
  }
}
