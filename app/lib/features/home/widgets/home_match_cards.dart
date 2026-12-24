import 'package:flutter/material.dart';

import '../../../domain/match_summary.dart';
import '../../../domain/models.dart';
import '../../../theme/crease_theme.dart';
import '../../../widgets/crease_ui.dart';
import '../../../widgets/glass_surface.dart';

/// Upcoming scheduled match card rendered on the Home `Matches` tab.
class HomeUpcomingMatchCard extends StatelessWidget {
  const HomeUpcomingMatchCard({
    super.key,
    required this.match,
    required this.onTap,
    required this.onShare,
    this.onToggleVisibility,
    required this.onDelete,
  });

  final MatchSummaryEntry match;
  final VoidCallback onTap;
  final VoidCallback onShare;
  final VoidCallback? onToggleVisibility;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final cfg = match.config;
    final scheduledAt = cfg.scheduledAt;

    return CreasePressable(
      onTap: onTap,
      child: GlassSurface(
        borderColor: c.hairline,
        padding: const EdgeInsets.fromLTRB(16, 4, 4, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.event_rounded,
                              size: 14,
                              color: c.pitchGreen,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                scheduledAt != null
                                    ? MatchConfig.formatScheduledCompact(
                                        scheduledAt,
                                      )
                                    : 'Scheduled',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .labelMedium
                                    ?.copyWith(
                                      color: c.pitchGreen,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: c.pillMutedBg,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            cfg.formatLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(
                                  fontSize: 10.5,
                                  color: c.inkPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                        if (cfg.isPublicLive)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: c.pitchGreenSoft,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Public',
                              maxLines: 1,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelMedium
                                  ?.copyWith(
                                    fontSize: 10,
                                    color: c.pitchGreen,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Share schedule poster',
                  icon: Icon(
                    Icons.share_outlined,
                    size: 18,
                    color: c.inkSecondary,
                  ),
                  onPressed: onShare,
                ),
                CreaseMenuButton<String>(
                  compact: true,
                  icon: Icons.more_horiz_rounded,
                  iconSize: 18,
                  tooltip: 'Match options',
                  sheetTitle: cfg.title,
                  onSelected: (v) {
                    if (v == 'open') onTap();
                    if (v == 'share') onShare();
                    if (v == 'visibility') onToggleVisibility?.call();
                    if (v == 'delete') onDelete();
                  },
                  items: [
                    const CreaseMenuItem(
                      value: 'open',
                      label: 'Open match centre',
                      subtitle: 'Countdown, squads, start match',
                      icon: Icons.sports_cricket_outlined,
                    ),
                    const CreaseMenuItem(
                      value: 'share',
                      label: 'Share schedule poster',
                      subtitle: 'Send WhatsApp card & live link',
                      icon: Icons.share_rounded,
                    ),
                    if (onToggleVisibility != null && !cfg.isDemo)
                      CreaseMenuItem(
                        value: 'visibility',
                        label: cfg.isPublicLive
                            ? 'Make unlisted (link only)'
                            : 'Show on Live tab',
                        subtitle: cfg.isPublicLive
                            ? 'Listed under Live · Upcoming'
                            : 'Let anyone discover this fixture',
                        icon: cfg.isPublicLive
                            ? Icons.visibility_off_outlined
                            : Icons.public_rounded,
                      ),
                    const CreaseMenuItem(
                      value: 'delete',
                      label: 'Cancel scheduled match',
                      subtitle: 'Removes this upcoming fixture',
                      icon: Icons.delete_outline_rounded,
                      isDestructive: true,
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Row(
                children: [
                  CreaseTeamBadge(
                    name: cfg.teamA,
                    teamId: cfg.teamAId,
                    size: 28,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      cfg.teamA,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      'vs',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: c.inkSecondary,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      cfg.teamB,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CreaseTeamBadge(
                    name: cfg.teamB,
                    teamId: cfg.teamBId,
                    size: 28,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Row(
                children: [
                  if (scheduledAt != null)
                    Flexible(
                      flex: 0,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: c.surfaceKey,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: c.hairlineSubtle),
                          ),
                          child: Text(
                            MatchConfig.formatCountdownChip(scheduledAt),
                            maxLines: 1,
                            style: creaseNumeralStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: c.inkPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (cfg.venue != null && cfg.venue!.trim().isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Icon(
                      Icons.location_on_outlined,
                      size: 13.5,
                      color: c.inkSecondary,
                    ),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Text(
                        cfg.venue!.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Live / Innings-break / Final match score card rendered on Home.
class HomeMatchScoreCard extends StatelessWidget {
  const HomeMatchScoreCard({
    super.key,
    required this.match,
    required this.onTap,
    required this.onOpenScoring,
    required this.onOpenScorecard,
    this.onToggleVisibility,
    required this.onDelete,
  });

  final MatchSummaryEntry match;
  final VoidCallback onTap;
  final VoidCallback onOpenScoring;
  final VoidCallback onOpenScorecard;
  final VoidCallback? onToggleVisibility;
  final VoidCallback onDelete;

  static String _idleAgeLabel(DateTime lastActivityAt) {
    final diff = DateTime.now().difference(lastActivityAt);
    if (diff.inDays >= 1) return '${diff.inDays}d ago';
    final hours = diff.inHours.clamp(1, 23);
    return '${hours}h ago';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final sum = match.summary;
    final isLive = sum.status == MatchStatus.live;
    final isStaleLive = sum.isStaleLive(match.config);
    final isActiveLive = isLive && !isStaleLive;
    final isBreak = sum.status == MatchStatus.inningsBreak;
    final isCompleted = sum.status == MatchStatus.completed;
    final inn2Started = sum.inn2Started;
    final team1Name = match.teamNameForSide(sum.inn1BattingSide);
    final team2Name = match.teamNameForSide(sum.inn1BowlingSide);
    final activeTeam = match.teamNameForSide(sum.activeBattingSide);

    final isHero = isActiveLive || isBreak;
    final primaryInk = isHero ? c.heroInkPrimary : c.inkPrimary;
    final secondaryInk = isHero ? c.heroInkSecondary : c.inkSecondary;
    final accentGreen = isHero ? c.heroAccentGreen : c.pitchGreen;
    final chipBg = isHero ? c.heroSurfaceElevated : c.pillMutedBg;
    final dividerColor = isHero ? c.heroHairline : c.hairlineSubtle;

    String? footerText;
    Color footerColor = secondaryInk;
    if (sum.resultSummary != null) {
      footerText = sum.resultSummary!;
      footerColor = accentGreen;
    } else if (sum.statusLine != null) {
      footerText = sum.statusLine!;
      footerColor = isBreak ? secondaryInk : (isHero ? accentGreen : primaryInk);
    }

    return CreasePressable(
      onTap: onTap,
      child: GlassSurface(
        fillColor: isHero ? c.heroSurface : c.surfaceGlass,
        borderColor: isHero ? c.heroHairline : c.hairline,
        padding: const EdgeInsets.fromLTRB(16, 4, 4, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (isActiveLive)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CreaseLiveDot(size: 7, color: accentGreen),
                              const SizedBox(width: 6),
                              Text(
                                'LIVE',
                                maxLines: 1,
                                style: Theme.of(context)
                                    .textTheme
                                    .labelMedium
                                    ?.copyWith(
                                      color: accentGreen,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.7,
                                      fontSize: 11,
                                    ),
                              ),
                            ],
                          )
                        else if (isStaleLive)
                          Row(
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
                                maxLines: 1,
                                style: Theme.of(context)
                                    .textTheme
                                    .labelMedium
                                    ?.copyWith(
                                      color: secondaryInk,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.6,
                                      fontSize: 11,
                                    ),
                              ),
                            ],
                          )
                        else
                          Text(
                            isBreak ? 'Innings break' : 'Final',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(
                                  color: secondaryInk,
                                ),
                          ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: chipBg,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            match.config.formatLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(
                                  fontSize: 10.5,
                                  color: primaryInk,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                        if (isStaleLive)
                          Text(
                            _idleAgeLabel(
                              sum.lastActivityAt ?? match.config.createdAt,
                            ),
                            maxLines: 1,
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(
                                  fontSize: 11,
                                  color: secondaryInk,
                                ),
                          ),
                        if (match.config.isPublicLive)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: isHero
                                  ? accentGreen.withValues(alpha: 0.18)
                                  : c.pitchGreenSoft,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Public',
                              maxLines: 1,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelMedium
                                  ?.copyWith(
                                    fontSize: 10,
                                    color: accentGreen,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                        if (sum.unsyncedCount > 0)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.cloud_off_rounded,
                                size: 13,
                                color: secondaryInk,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Offline',
                                maxLines: 1,
                                style: Theme.of(context)
                                    .textTheme
                                    .labelMedium
                                    ?.copyWith(
                                      fontSize: 11,
                                      color: secondaryInk,
                                    ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                CreaseMenuButton<String>(
                  compact: true,
                  iconSize: 18,
                  iconColor: secondaryInk,
                  sheetTitle: match.config.title,
                  tooltip: 'Match options',
                  items: [
                    if (isCompleted) ...[
                      const CreaseMenuItem(
                        value: 'scorecard',
                        label: 'View scorecard',
                        icon: Icons.table_chart_outlined,
                      ),
                      const CreaseMenuItem(
                        value: 'scoring',
                        label: 'Reopen scoring',
                        subtitle: 'Edit a ball or play Super Over',
                        icon: Icons.sports_cricket_rounded,
                      ),
                    ] else ...[
                      const CreaseMenuItem(
                        value: 'scoring',
                        label: 'Resume scoring',
                        icon: Icons.sports_cricket_rounded,
                      ),
                      const CreaseMenuItem(
                        value: 'scorecard',
                        label: 'View scorecard',
                        icon: Icons.table_chart_outlined,
                      ),
                      if (onToggleVisibility != null)
                        CreaseMenuItem(
                          value: 'visibility',
                          label: match.config.isPublicLive
                              ? 'Make unlisted'
                              : 'Show on Live tab',
                          subtitle: match.config.isPublicLive
                              ? 'Hide from Crease Live (link still works)'
                              : 'Broadcast live publicly on Crease Live',
                          icon: match.config.isPublicLive
                              ? Icons.lock_outline_rounded
                              : Icons.sensors_rounded,
                        ),
                    ],
                    const CreaseMenuItem(
                      value: 'delete',
                      label: 'Delete match',
                      icon: Icons.delete_outline_rounded,
                      isDestructive: true,
                    ),
                  ],
                  onSelected: (value) {
                    if (value == 'scorecard') {
                      onOpenScorecard();
                    } else if (value == 'scoring') {
                      onOpenScoring();
                    } else if (value == 'visibility') {
                      onToggleVisibility?.call();
                    } else if (value == 'delete') {
                      onDelete();
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: _TeamScoreRow(
                teamName: team1Name,
                teamId: match.config.teamIdForSide(sum.inn1BattingSide),
                score: sum.inn1ScoreText,
                overs: '${sum.inn1OversText} ov',
                isHighlighted: isLive && activeTeam == team1Name,
                onDarkHero: isHero,
                dimmed: isCompleted &&
                    sum.winnerSide != null &&
                    sum.winnerSide != sum.inn1BattingSide,
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: _TeamScoreRow(
                teamName: team2Name,
                teamId: match.config.teamIdForSide(sum.effectiveInn2BattingSide),
                score: inn2Started ? (sum.inn2ScoreText ?? '0/0') : null,
                overs: inn2Started
                    ? '${sum.inn2OversText ?? '0.0'} ov'
                    : 'Yet to bat',
                isHighlighted: isLive && activeTeam == team2Name,
                onDarkHero: isHero,
                dimmed: !inn2Started ||
                    (isCompleted &&
                        sum.winnerSide != null &&
                        sum.winnerSide != sum.inn1BowlingSide),
              ),
            ),
            if (footerText != null) ...[
              const SizedBox(height: 11),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Divider(height: 1, color: dividerColor),
                    const SizedBox(height: 9),
                    Text(
                      footerText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: footerColor,
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TeamScoreRow extends StatelessWidget {
  const _TeamScoreRow({
    required this.teamName,
    this.teamId,
    required this.score,
    required this.overs,
    required this.isHighlighted,
    required this.dimmed,
    this.onDarkHero = false,
  });

  final String teamName;
  final String? teamId;
  final String? score;
  final String overs;
  final bool isHighlighted;
  final bool dimmed;
  final bool onDarkHero;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final primaryInk = onDarkHero ? c.heroInkPrimary : c.inkPrimary;
    final secondaryInk = onDarkHero ? c.heroInkSecondary : c.inkSecondary;
    final nameColor = dimmed ? secondaryInk : primaryInk;
    return Row(
      children: [
        CreaseTeamBadge(
          name: teamName,
          teamId: teamId,
          size: 28,
          highlighted: isHighlighted,
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 3,
          child: Text(
            teamName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: nameColor,
                  fontWeight:
                      isHighlighted ? FontWeight.w700 : FontWeight.w600,
                ),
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
              child: score != null
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          overs,
                          maxLines: 1,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: secondaryInk,
                                    fontSize: 12,
                                  ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          score!,
                          maxLines: 1,
                          style: creaseNumeralStyle(
                            fontSize: onDarkHero ? 22 : 21,
                            fontWeight: FontWeight.w700,
                            color: nameColor,
                          ),
                        ),
                      ],
                    )
                  : Text(
                      overs,
                      maxLines: 1,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: secondaryInk,
                            fontSize: 12.5,
                          ),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}
