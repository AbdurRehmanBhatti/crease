import 'package:flutter/material.dart';

import '../../../domain/match_insights.dart';
import '../../../domain/models.dart';
import '../../../theme/crease_theme.dart';
import '../../../widgets/glass_surface.dart';
import '../../profile/player_profile_screen.dart';
import 'scorecard_shared_widgets.dart';

/// Scorecard tab (Batting, Bowling, Fall of wickets, Partnerships) inside `ScorecardScreen`.
class ScorecardInningsTab extends StatelessWidget {
  const ScorecardInningsTab({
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

        // Extras & total strip
        GlassSurface(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    flex: 3,
                    child: Text(
                      '${innings.battingTeam}  ${innings.scoreText} (${innings.oversText} ov)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    flex: 1,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerEnd,
                      child: Text(
                        'CRR ${innings.currentRunRate.toStringAsFixed(2)}',
                        maxLines: 1,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Extras ${innings.extrasTotal} (wd ${innings.wides}, nb ${innings.noBalls}, b ${innings.byes}, lb ${innings.legByes})',
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),
        const ScorecardSectionTitle('Batting'),
        GlassSurface(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Column(
            children: [
              const _ScorecardHeaderRow(
                col0: 'Batter',
                cols: ['R', 'B', '4s', '6s', 'SR'],
              ),
              const Divider(height: 14),
              for (final b in innings.batters) ...[
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => PlayerProfileScreen(
                        playerName: b.name,
                        playerId: b.playerId.isNotEmpty ? b.playerId : null,
                        teams: [innings.battingTeam],
                      ),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _ScorecardDataRow(
                          label: b.isOut ? b.name : '${b.name} *',
                          isHighlight: !b.isOut,
                          milestoneTag: b.runs >= 100
                              ? '100'
                              : (b.runs >= 50 ? '50' : null),
                          values: [
                            '${b.runs}',
                            '${b.balls}',
                            '${b.fours}',
                            '${b.sixes}',
                            b.strikeRate.toStringAsFixed(0),
                          ],
                        ),
                        if (b.dismissalText != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              b.dismissalText!,
                              style: Theme.of(context).textTheme.labelMedium,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (b != innings.batters.last) const Divider(height: 10),
              ],
            ],
          ),
        ),

        const SizedBox(height: 16),
        const ScorecardSectionTitle('Bowling'),
        GlassSurface(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Column(
            children: [
              const _ScorecardHeaderRow(
                col0: 'Bowler',
                cols: ['O', 'M', 'R', 'W', 'Econ'],
              ),
              const Divider(height: 14),
              for (final bw in innings.bowlers) ...[
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => PlayerProfileScreen(
                        playerName: bw.name,
                        playerId: bw.playerId.isNotEmpty ? bw.playerId : null,
                        teams: [innings.bowlingTeam],
                      ),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: _ScorecardDataRow(
                      label: bw.name,
                      milestoneTag: bw.wickets >= 5 ? '5W' : null,
                      values: [
                        bw.oversText,
                        '${bw.maidens}',
                        '${bw.runsConceded}',
                        '${bw.wickets}',
                        bw.economy.toStringAsFixed(1),
                      ],
                    ),
                  ),
                ),
                if (bw != innings.bowlers.last) const Divider(height: 10),
              ],
            ],
          ),
        ),

        if (innings.fallOfWickets.isNotEmpty) ...[
          const SizedBox(height: 16),
          const ScorecardSectionTitle('Fall of wickets'),
          GlassSurface(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Column(
              children: [
                for (var i = 0; i < innings.fallOfWickets.length; i++) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 24,
                          child: Text(
                            '${innings.fallOfWickets[i].wicketNumber}',
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            innings.fallOfWickets[i].batterName,
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                        ),
                        Text(
                          '${innings.fallOfWickets[i].runsAtFall} (${innings.fallOfWickets[i].oversAtFall})',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ],
                    ),
                  ),
                  if (i != innings.fallOfWickets.length - 1)
                    const Divider(height: 1),
                ],
              ],
            ),
          ),
        ],

        Builder(
          builder: (context) {
            final stands = MatchInsights.partnerships(innings);
            if (stands.isEmpty) return const SizedBox.shrink();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 16),
                const ScorecardSectionTitle('Partnerships'),
                GlassSurface(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Column(
                    children: [
                      for (var i = 0; i < stands.length; i++) ...[
                        _PartnershipContributionRow(segment: stands[i]),
                        if (i != stands.length - 1) const Divider(height: 14),
                      ],
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _PartnershipContributionRow extends StatelessWidget {
  const _PartnershipContributionRow({required this.segment});
  final PartnershipSegment segment;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final total = (segment.runsA + segment.runsB).clamp(1, 9999);
    final ratioA = (segment.runsA / total).clamp(0.0, 1.0);
    final ratioB = (segment.runsB / total).clamp(0.0, 1.0);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      segment.batterA,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                    ),
                    Text(
                      '${segment.runsA} (${segment.ballsA})',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Column(
                  children: [
                    Text(
                      '${segment.runs}${segment.isActive ? '*' : ''}',
                      style: creaseNumeralStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: segment.isActive ? c.pitchGreen : c.inkPrimary,
                      ),
                    ),
                    Text(
                      '${segment.balls}b',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      segment.batterB,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                    ),
                    Text(
                      '${segment.runsB} (${segment.ballsB})',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.0, end: 1.0),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 360),
            curve: Curves.easeOutCubic,
            builder: (_, progress, _) => Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FractionallySizedBox(
                      widthFactor: (ratioA * progress).clamp(0.0, 1.0),
                      child: Container(
                        height: 4,
                        decoration: BoxDecoration(
                          color: c.pitchGreen,
                          borderRadius: const BorderRadius.horizontal(
                            left: Radius.circular(2),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: (ratioB * progress).clamp(0.0, 1.0),
                      child: Container(
                        height: 4,
                        decoration: BoxDecoration(
                          color: c.chartSecondary,
                          borderRadius: const BorderRadius.horizontal(
                            right: Radius.circular(2),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ScorecardHeaderRow extends StatelessWidget {
  const _ScorecardHeaderRow({required this.col0, required this.cols});
  final String col0;
  final List<String> cols;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          flex: 14,
          child: Text(
            col0,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelMedium,
          ),
        ),
        for (var i = 0; i < cols.length; i++)
          Expanded(
            flex: i == cols.length - 1 ? 6 : 4,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerEnd,
              child: Text(
                cols[i],
                maxLines: 1,
                softWrap: false,
                textAlign: TextAlign.right,
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
          ),
      ],
    );
  }
}

class _ScorecardDataRow extends StatelessWidget {
  const _ScorecardDataRow({
    required this.label,
    required this.values,
    this.isHighlight = false,
    this.milestoneTag,
  });

  final String label;
  final List<String> values;
  final bool isHighlight;
  final String? milestoneTag;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    return Row(
      children: [
        Expanded(
          flex: 14,
          child: Row(
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        fontWeight:
                            isHighlight ? FontWeight.w600 : FontWeight.w400,
                        color: isHighlight ? c.pitchGreen : c.inkPrimary,
                      ),
                ),
              ),
              if (milestoneTag != null) ...[
                const SizedBox(width: 5),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: c.milestoneGoldSoft,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(
                      color: c.milestoneGold.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    milestoneTag!,
                    style: creaseNumeralStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: c.milestoneGold,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        for (var i = 0; i < values.length; i++)
          Expanded(
            flex: i == values.length - 1 ? 6 : 4,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerEnd,
              child: Text(
                values[i],
                maxLines: 1,
                softWrap: false,
                textAlign: TextAlign.right,
                style: creaseNumeralStyle(
                  fontSize: 13.5,
                  fontWeight: i == 0 ? FontWeight.w600 : FontWeight.w400,
                  color: i == 0 ? c.inkPrimary : c.inkSecondary,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
