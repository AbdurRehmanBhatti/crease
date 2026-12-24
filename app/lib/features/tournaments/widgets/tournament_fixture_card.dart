import 'package:flutter/material.dart';

import '../../../domain/match_summary.dart';
import '../../../domain/models.dart';
import '../../../domain/stats_engine.dart';
import '../../../domain/tournament_engine.dart';
import '../../../theme/crease_theme.dart';
import '../../../widgets/crease_ui.dart';
import '../../../widgets/glass_surface.dart';

bool isUnstartedLiveMatch(DerivedMatchState? match) {
  if (match == null || match.status != MatchStatus.live) return false;
  return match.innings1.totalRuns == 0 &&
      match.innings1.wickets == 0 &&
      match.innings1.legalBalls == 0 &&
      match.innings2 == null;
}

class TournamentChampionBanner extends StatelessWidget {
  const TournamentChampionBanner({
    super.key,
    required this.champion,
    this.mvp,
    this.onTapMvp,
  });

  final String champion;
  final PlayerCareerStats? mvp;
  final VoidCallback? onTapMvp;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    return GlassSurface(
      fillColor: c.heroSurface,
      borderColor: c.milestoneGold.withValues(alpha: 0.42),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: c.milestoneGold,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.emoji_events_rounded,
              color: c.onMilestoneGold,
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TOURNAMENT CHAMPION',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: c.milestoneGold,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                        fontSize: 10.5,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  champion,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: c.heroInkPrimary,
                      ),
                ),
                if (mvp != null) ...[
                  const SizedBox(height: 4),
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: onTapMvp,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              'Tournament MVP · ${mvp!.name} (${mvp!.mvpPoints} pts)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: c.heroInkSecondary,
                                    fontWeight: onTapMvp != null
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                  ),
                            ),
                          ),
                          if (onTapMvp != null) ...[
                            const SizedBox(width: 2),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 15,
                              color: c.heroInkSecondary,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class TournamentFixtureCard extends StatelessWidget {
  const TournamentFixtureCard({
    super.key,
    required this.fixture,
    required this.onTap,
    this.onDiscardLiveMatch,
    this.onScheduleFixture,
    this.onShareSchedule,
    this.onReschedule,
    this.onCancelSchedule,
  });

  final ScheduledFixture fixture;
  final VoidCallback onTap;
  final VoidCallback? onDiscardLiveMatch;
  final VoidCallback? onScheduleFixture;
  final VoidCallback? onShareSchedule;
  final VoidCallback? onReschedule;
  final VoidCallback? onCancelSchedule;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final match = fixture.match;
    final isLocked = fixture.lockedReason != null && match == null;
    final isScheduled = fixture.isScheduled;
    final winner = match != null ? TournamentEngine.winnerOf(match) : null;

    String? scoreFor(String teamName) {
      if (match == null || isScheduled) return null;
      if (match.innings1.battingTeam.toLowerCase() == teamName.toLowerCase()) {
        return '${match.innings1.scoreText} (${match.innings1.oversText})';
      }
      final inn2 = match.innings2;
      if (inn2 != null &&
          inn2.battingTeam.toLowerCase() == teamName.toLowerCase() &&
          (inn2.legalBalls > 0 || inn2.isDeclared)) {
        return '${inn2.scoreText} (${inn2.oversText})';
      }
      return null;
    }

    final teamA = fixture.displayTeamA;
    final teamB = fixture.displayTeamB;
    final scoreA = fixture.teamA != null ? scoreFor(fixture.teamA!) : null;
    final scoreB = fixture.teamB != null ? scoreFor(fixture.teamB!) : null;

    final isStaleLive = match != null &&
        MatchSummary.fromDerived(match).isStaleLive(match.config);
    final isActiveLive = fixture.isLive && !isStaleLive;
    final isHero = isActiveLive;
    final secondaryInk = isHero ? c.heroInkSecondary : c.inkSecondary;
    final accentGreen = isHero ? c.heroAccentGreen : c.pitchGreen;

    Widget statusPill() {
      if (isActiveLive) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CreaseLiveDot(size: 6, color: accentGreen),
            const SizedBox(width: 5),
            Text(
              'LIVE',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: accentGreen,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    fontSize: 11,
                  ),
            ),
          ],
        );
      }
      if (fixture.isLive && isStaleLive) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.pause_circle_outline_rounded,
              size: 13.5,
              color: secondaryInk,
            ),
            const SizedBox(width: 4),
            Text(
              'PAUSED',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: secondaryInk,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    fontSize: 11,
                  ),
            ),
          ],
        );
      }
      if (isScheduled && match?.config.scheduledAt != null) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: c.pitchGreenSoft,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.event_rounded, size: 12, color: c.pitchGreen),
              const SizedBox(width: 4),
              Text(
                MatchConfig.formatScheduledCompact(match!.config.scheduledAt!),
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontSize: 11,
                      color: c.pitchGreen,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
        );
      }
      if (fixture.isCompleted) {
        return Text(
          'Result',
          style: Theme.of(context).textTheme.labelMedium,
        );
      }
      if (isLocked) {
        return Icon(Icons.lock_outline_rounded, size: 15, color: c.inkSecondary);
      }
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: c.pitchGreenSoft,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          'Play',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontSize: 11,
                color: c.pitchGreen,
                fontWeight: FontWeight.w700,
              ),
        ),
      );
    }

    final menuItems = <CreaseMenuItem<String>>[
      if (onScheduleFixture != null)
        const CreaseMenuItem(
          value: 'schedule',
          label: 'Schedule fixture',
          subtitle: 'Set kickoff date, time & venue',
          icon: Icons.event_rounded,
        ),
      if (onShareSchedule != null)
        const CreaseMenuItem(
          value: 'share_schedule',
          label: 'Share schedule poster',
          subtitle: 'Send WhatsApp card & live link',
          icon: Icons.share_rounded,
        ),
      if (onReschedule != null)
        const CreaseMenuItem(
          value: 'reschedule',
          label: 'Edit date & venue',
          subtitle: 'Reschedule kickoff time or ground',
          icon: Icons.edit_calendar_rounded,
        ),
      if (onCancelSchedule != null)
        const CreaseMenuItem(
          value: 'cancel_schedule',
          label: 'Remove schedule',
          subtitle: 'Returns fixture to unscheduled',
          icon: Icons.event_busy_rounded,
          isDestructive: true,
        ),
      if (onDiscardLiveMatch != null)
        const CreaseMenuItem(
          value: 'discard',
          label: 'Discard unstarted match',
          subtitle: 'Returns this fixture to upcoming',
          icon: Icons.delete_outline_rounded,
          isDestructive: true,
        ),
    ];

    return CreasePressable(
      onTap: isLocked ? null : onTap,
      child: GlassSurface(
        fillColor: isHero
            ? c.heroSurface
            : isLocked
                ? c.surfaceKey
                : null,
        borderColor: isHero
            ? c.heroHairline
            : isLocked
                ? c.hairlineSubtle
                : null,
        padding: const EdgeInsets.fromLTRB(15, 12, 15, 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    fixture.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: fixture.stage == MatchStage.finalMatch
                              ? accentGreen
                              : secondaryInk,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  flex: 4,
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerEnd,
                      child: statusPill(),
                    ),
                  ),
                ),
                if (menuItems.isNotEmpty) ...[
                  const SizedBox(width: 4),
                  CreaseMenuButton<String>(
                    compact: true,
                    icon: Icons.more_horiz_rounded,
                    iconSize: 18,
                    iconColor: secondaryInk,
                    tooltip: 'Match options',
                    sheetTitle: fixture.label,
                    onSelected: (v) {
                      if (v == 'schedule') onScheduleFixture?.call();
                      if (v == 'share_schedule') onShareSchedule?.call();
                      if (v == 'reschedule') onReschedule?.call();
                      if (v == 'cancel_schedule') onCancelSchedule?.call();
                      if (v == 'discard') onDiscardLiveMatch?.call();
                    },
                    items: menuItems,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            _FixtureTeamRow(
              name: teamA,
              hasRealTeam: fixture.teamA != null,
              score: scoreA,
              onDarkHero: isHero,
              isWinner:
                  winner != null && winner.toLowerCase() == teamA.toLowerCase(),
              isLoser:
                  winner != null && winner.toLowerCase() != teamA.toLowerCase(),
            ),
            const SizedBox(height: 7),
            _FixtureTeamRow(
              name: teamB,
              hasRealTeam: fixture.teamB != null,
              score: scoreB,
              onDarkHero: isHero,
              isWinner:
                  winner != null && winner.toLowerCase() == teamB.toLowerCase(),
              isLoser:
                  winner != null && winner.toLowerCase() != teamB.toLowerCase(),
            ),
            if (isScheduled && match?.config.scheduledAt != null) ...[
              const SizedBox(height: 9),
              Divider(height: 1, color: c.hairlineSubtle),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    Icons.schedule_rounded,
                    size: 13.5,
                    color: c.pitchGreen,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    flex: 0,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        MatchConfig.formatCountdownChip(
                          match!.config.scheduledAt!,
                        ),
                        maxLines: 1,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: c.pitchGreen,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                  ),
                  if (match.config.venue != null &&
                      match.config.venue!.trim().isNotEmpty) ...[
                    Text(
                      '  ·  ',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    Expanded(
                      child: Text(
                        match.config.venue!.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ],
              ),
            ] else if (match?.resultSummary != null) ...[
              const SizedBox(height: 9),
              Divider(height: 1, color: c.hairlineSubtle),
              const SizedBox(height: 8),
              Text(
                match!.resultSummary!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: c.pitchGreen,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ] else if (isLocked) ...[
              const SizedBox(height: 8),
              Text(
                fixture.lockedReason!,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FixtureTeamRow extends StatelessWidget {
  const _FixtureTeamRow({
    required this.name,
    required this.hasRealTeam,
    this.score,
    required this.isWinner,
    required this.isLoser,
    this.onDarkHero = false,
  });

  final String name;
  final bool hasRealTeam;
  final String? score;
  final bool isWinner;
  final bool isLoser;
  final bool onDarkHero;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final primaryInk = onDarkHero ? c.heroInkPrimary : c.inkPrimary;
    final secondaryInk = onDarkHero ? c.heroInkSecondary : c.inkSecondary;
    final textColor = !hasRealTeam || isLoser ? secondaryInk : primaryInk;
    return Row(
      children: [
        if (hasRealTeam)
          CreaseTeamBadge(name: name, size: 24)
        else
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: onDarkHero ? c.heroSurfaceElevated : c.pillMutedBg,
              borderRadius: BorderRadius.circular(7),
            ),
            child: Text(
              '?',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: secondaryInk,
                  ),
            ),
          ),
        const SizedBox(width: 9),
        Expanded(
          flex: 3,
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: textColor,
                  fontWeight: isWinner ? FontWeight.w700 : FontWeight.w600,
                ),
          ),
        ),
        if (score != null) ...[
          const SizedBox(width: 8),
          Flexible(
            flex: 2,
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerEnd,
                child: Text(
                  score!,
                  maxLines: 1,
                  style: creaseNumeralStyle(
                    fontSize: onDarkHero ? 16.5 : 15.5,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
