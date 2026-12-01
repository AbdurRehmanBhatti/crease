import 'package:flutter/material.dart';

import '../../../data/local_event_store.dart';
import '../../../domain/models.dart';
import '../../../theme/crease_theme.dart';
import '../../../widgets/crease_ui.dart';

class QuickScheduleTile extends StatelessWidget {
  const QuickScheduleTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    return CreasePressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(CreaseRadius.control),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        decoration: BoxDecoration(
          color: c.surfaceGlass,
          borderRadius: BorderRadius.circular(CreaseRadius.control),
          border: Border.all(color: c.hairline),
        ),
        child: Row(
          children: [
            Icon(icon, size: 17, color: c.pitchGreen),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          color: c.inkSecondary,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TeamSelectorTile extends StatelessWidget {
  const TeamSelectorTile({
    super.key,
    required this.label,
    required this.teamName,
    this.teamId,
    this.subtitle,
    required this.onTap,
  });

  final String label;
  final String? teamName;
  final String? teamId;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final hasTeam = teamName != null && teamName!.isNotEmpty;
    final cleanSub = subtitle?.trim();
    final hasSub = hasTeam && cleanSub != null && cleanSub.isNotEmpty;
    return CreasePressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        decoration: BoxDecoration(
          color: c.surfaceGlass,
          borderRadius: BorderRadius.circular(CreaseRadius.control),
          border: Border.all(
            color: hasTeam ? c.pitchGreen.withValues(alpha: 0.45) : c.hairline,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontSize: 11,
                    color: c.inkSecondary,
                  ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                if (hasTeam)
                  CreaseTeamBadge(
                    name: teamName!,
                    teamId: teamId,
                    size: 24,
                  )
                else
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: c.pillMutedBg,
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Icon(
                      Icons.search_rounded,
                      size: 14,
                      color: c.inkSecondary,
                    ),
                  ),
                const SizedBox(width: 7),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        hasTeam ? teamName! : 'Select team',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              color: hasTeam ? c.inkPrimary : c.inkSecondary,
                              fontWeight:
                                  hasTeam ? FontWeight.w600 : FontWeight.w500,
                            ),
                      ),
                      if (hasSub)
                        Text(
                          cleanSub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    fontSize: 10,
                                    color: c.inkSecondary,
                                  ),
                        ),
                    ],
                  ),
                ),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: c.inkSecondary,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class PlayerSelectorField extends StatelessWidget {
  const PlayerSelectorField({
    super.key,
    required this.label,
    required this.playerName,
    required this.placeholder,
    required this.onTap,
  });

  final String label;
  final String playerName;
  final String placeholder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final display = playerName.isEmpty ? placeholder : playerName;
    final isPlaceholder =
        playerName.isEmpty || LocalEventStore.isPlaceholderPlayerName(playerName);
    return CreasePressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
        decoration: BoxDecoration(
          color: c.surfaceSheet,
          borderRadius: BorderRadius.circular(CreaseRadius.control - 2),
          border: Border.all(color: c.hairline),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          color: c.inkSecondary,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    display,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: isPlaceholder ? c.inkSecondary : c.inkPrimary,
                          fontWeight:
                              isPlaceholder ? FontWeight.w400 : FontWeight.w600,
                        ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.unfold_more_rounded,
              size: 16,
              color: c.inkSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

class QuickTossRow extends StatelessWidget {
  const QuickTossRow({
    super.key,
    required this.teamA,
    required this.teamB,
    required this.tossWinnerSide,
    required this.onSelect,
  });

  final String teamA;
  final String teamB;
  final MatchSide? tossWinnerSide;
  final ValueChanged<MatchSide> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final summary = tossWinnerSide == null
        ? 'Optional · Tap who won the toss'
        : tossWinnerSide == MatchSide.a
            ? '$teamA won & chose to bat'
            : '$teamB won & chose to bowl';
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: c.surfaceGlass,
        borderRadius: BorderRadius.circular(CreaseRadius.control),
        border: Border.all(
          color: tossWinnerSide != null
              ? c.pitchGreen.withValues(alpha: 0.45)
              : c.hairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Toss',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: c.inkPrimary,
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  summary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: tossWinnerSide != null
                            ? c.pitchGreen
                            : c.inkSecondary,
                        fontSize: 11.5,
                        fontWeight: tossWinnerSide != null
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _TossChoicePill(
                  label: teamA,
                  selected: tossWinnerSide == MatchSide.a,
                  onTap: () => onSelect(MatchSide.a),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _TossChoicePill(
                  label: teamB,
                  selected: tossWinnerSide == MatchSide.b,
                  onTap: () => onSelect(MatchSide.b),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TossChoicePill extends StatelessWidget {
  const _TossChoicePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    return CreasePressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(CreaseRadius.badge + 2),
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? c.pitchGreen : c.surfaceSheet,
          borderRadius: BorderRadius.circular(CreaseRadius.badge + 2),
          border: Border.all(color: selected ? c.pitchGreen : c.hairline),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: selected ? c.onPitchGreen : c.inkPrimary,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
        ),
      ),
    );
  }
}
