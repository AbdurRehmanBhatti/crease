import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../domain/user_profile.dart';
import '../../../theme/crease_theme.dart';
import '../../../widgets/crease_ui.dart';

/// Top sliver header shared across Home tabs (`Crease`, `Live`, `My Teams`,
/// `My Tournaments`) with Search and Profile controls.
class HomeHeaderSliver extends StatelessWidget {
  const HomeHeaderSliver({
    super.key,
    required this.navIndex,
    required this.heading,
    required this.profile,
    required this.isGuestAccount,
    required this.onOpenSearch,
    required this.onOpenProfile,
  });

  final int navIndex;
  final String heading;
  final UserProfile profile;
  final bool isGuestAccount;
  final VoidCallback onOpenSearch;
  final VoidCallback onOpenProfile;

  Widget _avatarFallback(CreaseThemeExtension c) {
    if (profile.initials.isNotEmpty) {
      return Text(
        profile.initials,
        style: creaseNumeralStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: c.pitchGreen,
        ),
      );
    }
    return Icon(
      Icons.person_outline_rounded,
      size: 20,
      color: c.inkPrimary,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
        child: Row(
          children: [
            if (navIndex == 0) ...[
              const CreaseMark(size: 28),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Text(
                heading,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.6,
                    ),
              ),
            ),
            const SizedBox(width: 8),
            Tooltip(
              message: 'Search Crease',
              child: CreasePressable(
                onTap: onOpenSearch,
                borderRadius: BorderRadius.circular(CreaseRadius.control),
                scale: 0.94,
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: Center(
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: c.surfaceGlass,
                        borderRadius:
                            BorderRadius.circular(CreaseRadius.control),
                        border: Border.all(color: c.hairline),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: c.inkPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            Tooltip(
              message: 'Profile & account',
              child: CreasePressable(
                onTap: onOpenProfile,
                borderRadius: BorderRadius.circular(999),
                scale: 0.94,
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: Center(
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: c.surfaceGlass,
                            shape: BoxShape.circle,
                            border: Border.all(color: c.hairline),
                          ),
                          alignment: Alignment.center,
                          child: (profile.avatarUrl != null &&
                                  profile.avatarUrl!.isNotEmpty)
                              ? ClipOval(
                                  child: CachedNetworkImage(
                                    imageUrl: profile.avatarUrl!,
                                    width: double.infinity,
                                    height: double.infinity,
                                    memCacheWidth: (42 *
                                            MediaQuery.devicePixelRatioOf(
                                              context,
                                            ))
                                        .round()
                                        .clamp(48, 256),
                                    fit: BoxFit.cover,
                                    fadeInDuration: Duration.zero,
                                    placeholder: (_, _) => _avatarFallback(c),
                                    errorWidget: (_, _, _) =>
                                        _avatarFallback(c),
                                  ),
                                )
                              : _avatarFallback(c),
                        ),
                        if (isGuestAccount)
                          PositionedDirectional(
                            end: -2,
                            top: -2,
                            child: Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: c.pitchGreen,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: c.ground,
                                  width: 2,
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
          ],
        ),
      ),
    );
  }
}

/// Solid, GPU-light floating pill navigation dock for switching between
/// Matches, Live, Teams, and Tournaments.
class CreaseBottomNav extends StatelessWidget {
  const CreaseBottomNav({
    super.key,
    required this.selectedIndex,
    required this.hasActiveLive,
    required this.onSelect,
  });

  /// Vertical clearance needed by scrollable bodies above the bottom
  /// safe-area inset when only the floating pill dock is shown (e.g. Live tab).
  static const double scrollClearance = 96;

  /// Vertical clearance needed when [CreaseDockFab] floats above the dock.
  static const double scrollClearanceWithFab = 140;

  final int selectedIndex;
  final bool hasActiveLive;
  final ValueChanged<int> onSelect;

  static const _items = [
    (
      label: 'Matches',
      icon: Icons.sports_cricket_outlined,
      activeIcon: Icons.sports_cricket_rounded,
    ),
    (
      label: 'Live',
      icon: Icons.sensors_outlined,
      activeIcon: Icons.sensors_rounded,
    ),
    (
      label: 'Teams',
      icon: Icons.groups_outlined,
      activeIcon: Icons.groups_rounded,
    ),
    (
      label: 'Tournaments',
      icon: Icons.emoji_events_outlined,
      activeIcon: Icons.emoji_events_rounded,
    ),
  ];

  static const double _dockHeight = 60;
  static const double _pillInset = 4;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final animDuration =
        disableAnimations ? Duration.zero : const Duration(milliseconds: 220);

    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final clampedIndex = selectedIndex.clamp(0, _items.length - 1);
    final indicatorX = -1.0 + (2.0 * clampedIndex) / (_items.length - 1);

    // Solid theme-tokenized surfaces per DESIGN.md (zero BackdropFilter GPU pass)
    final pillBg = isDark ? c.heroSurface : c.surfaceGlass;
    final pillBorder = c.hairline;
    final activePillBg = isDark
        ? c.pitchGreen.withValues(alpha: 0.18)
        : c.pitchGreenSoft;

    final clampedTextScaler = MediaQuery.textScalerOf(context).clamp(
      minScaleFactor: 1.0,
      maxScaleFactor: 1.25,
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 4, 16, bottomInset + 10),
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: clampedTextScaler),
        child: Container(
          height: _dockHeight,
          decoration: BoxDecoration(
            color: pillBg,
            borderRadius: BorderRadius.circular(CreaseRadius.pill),
            border: Border.all(color: pillBorder, width: 1),
            boxShadow: [
              BoxShadow(
                color: isDark
                    ? Colors.black.withValues(alpha: 0.42)
                    : const Color(0xFF101315).withValues(alpha: 0.09),
                blurRadius: 20,
                offset: const Offset(0, 8),
                spreadRadius: -4,
              ),
              BoxShadow(
                color: isDark
                    ? Colors.black.withValues(alpha: 0.20)
                    : const Color(0xFF101315).withValues(alpha: 0.04),
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(CreaseRadius.pill),
            child: Material(
              type: MaterialType.transparency,
              child: Padding(
                padding: const EdgeInsets.all(_pillInset),
                child: Stack(
                  children: [
                    // Gliding active-tab capsule
                    Positioned.fill(
                      child: AnimatedAlign(
                        duration: animDuration,
                        curve: Curves.easeOutCubic,
                        alignment: AlignmentDirectional(indicatorX, 0),
                        child: FractionallySizedBox(
                          widthFactor: 1 / _items.length,
                          heightFactor: 1,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: activePillBg,
                              borderRadius: BorderRadius.circular(
                                CreaseRadius.pill,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    // Tab items
                    Row(
                      children: [
                        for (var i = 0; i < _items.length; i++)
                          Expanded(
                            child: Semantics(
                              button: true,
                              selected: clampedIndex == i,
                              excludeSemantics: true,
                              label: i == 1 && hasActiveLive
                                  ? '${_items[i].label}, active matches'
                                  : _items[i].label,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(
                                  CreaseRadius.pill,
                                ),
                                onTap: () => onSelect(i),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 2,
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Stack(
                                        clipBehavior: Clip.none,
                                        children: [
                                          AnimatedScale(
                                            duration: animDuration,
                                            curve: Curves.easeOutCubic,
                                            scale: clampedIndex == i
                                                ? 1.06
                                                : 1.0,
                                            child: Icon(
                                              clampedIndex == i
                                                  ? _items[i].activeIcon
                                                  : _items[i].icon,
                                              size: 21,
                                              color: clampedIndex == i
                                                  ? c.pitchGreen
                                                  : c.inkSecondary,
                                            ),
                                          ),
                                          if (i == 1 &&
                                              hasActiveLive &&
                                              clampedIndex != 1)
                                            PositionedDirectional(
                                              end: -3,
                                              top: -2,
                                              child: Container(
                                                width: 8,
                                                height: 8,
                                                decoration: BoxDecoration(
                                                  color: c.pitchGreen,
                                                  shape: BoxShape.circle,
                                                  border: Border.all(
                                                    color: pillBg,
                                                    width: 1.5,
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _items[i].label,
                                        maxLines: 1,
                                        softWrap: false,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelMedium
                                            ?.copyWith(
                                              fontSize: 11,
                                              height: 1.15,
                                              letterSpacing: 0.1,
                                              color: clampedIndex == i
                                                  ? c.pitchGreen
                                                  : c.inkSecondary,
                                              fontWeight: clampedIndex == i
                                                  ? FontWeight.w700
                                                  : FontWeight.w500,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Positions [CreaseDockFab] cleanly 14dp above the floating pill dock
/// (tighter than Material's default 16dp + scrim padding) with exact hit-testing.
class CreaseDockFabLocation extends StandardFabLocation
    with FabEndOffsetX, FabFloatOffsetY {
  const CreaseDockFabLocation();

  @override
  double getOffsetY(
    ScaffoldPrelayoutGeometry scaffoldGeometry,
    double adjustment,
  ) {
    return super.getOffsetY(scaffoldGeometry, adjustment) + 6;
  }
}

/// Compact labeled primary action pill floated above [CreaseBottomNav] so the
/// navigation dock stays spatially locked across tabs and the action is always
/// self-describing (`New match`, `New team`, `New tournament`).
class CreaseDockFab extends StatelessWidget {
  const CreaseDockFab({
    super.key,
    required this.label,
    required this.semanticLabel,
    required this.onTap,
  });

  final String label;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Semantics(
      button: true,
      excludeSemantics: true,
      label: semanticLabel,
      child: CreasePressable(
        onTap: onTap,
        borderRadius: BorderRadius.circular(CreaseRadius.pill),
        scale: 0.94,
        child: Container(
          height: 48,
          padding: const EdgeInsetsDirectional.fromSTEB(14, 0, 18, 0),
          decoration: BoxDecoration(
            color: c.pitchGreen,
            borderRadius: BorderRadius.circular(CreaseRadius.pill),
            boxShadow: [
              BoxShadow(
                color: c.pitchGreen.withValues(alpha: isDark ? 0.34 : 0.28),
                blurRadius: 16,
                offset: const Offset(0, 6),
                spreadRadius: -3,
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.10),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.add_rounded,
                size: 20,
                color: c.onPitchGreen,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.0,
                      color: c.onPitchGreen,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Floating obsidian "Now Scoring" mini-pill shown above [CreaseBottomNav]
/// whenever an actively live local match is running while the user browses
/// Live, Teams, or Tournaments.
class CreaseNowScoringPill extends StatelessWidget {
  const CreaseNowScoringPill({
    super.key,
    required this.teamName,
    required this.scoreText,
    required this.oversText,
    required this.onResume,
  });

  final String teamName;
  final String scoreText;
  final String oversText;
  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final clampedScaler = MediaQuery.textScalerOf(context).clamp(
      minScaleFactor: 1.0,
      maxScaleFactor: 1.25,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: clampedScaler),
        child: Semantics(
          button: true,
          label: 'Resume scoring $teamName $scoreText in $oversText overs',
          excludeSemantics: true,
          child: CreasePressable(
            onTap: onResume,
            borderRadius: BorderRadius.circular(CreaseRadius.pill),
            scale: 0.97,
            child: Container(
              height: 48,
              padding: const EdgeInsetsDirectional.fromSTEB(14, 0, 6, 0),
              decoration: BoxDecoration(
                color: c.heroSurface,
                borderRadius: BorderRadius.circular(CreaseRadius.pill),
                border: Border.all(
                  color: c.heroHairline,
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: (isDark ? Colors.black : const Color(0xFF101315))
                        .withValues(alpha: isDark ? 0.36 : 0.10),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                    spreadRadius: -3,
                  ),
                ],
              ),
            child: Row(
              children: [
                CreaseLiveDot(size: 7, color: c.heroAccentGreen),
                const SizedBox(width: 9),
                Expanded(
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Text(
                          teamName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.labelLarge?.copyWith(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: c.heroInkPrimary,
                                  ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        flex: 2,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerEnd,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                scoreText,
                                maxLines: 1,
                                style: creaseNumeralStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: c.heroInkPrimary,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '($oversText)',
                                maxLines: 1,
                                style: creaseNumeralStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: c.heroInkSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: c.pitchGreen,
                    borderRadius: BorderRadius.circular(CreaseRadius.pill),
                  ),
                  alignment: Alignment.center,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Resume',
                        style:
                            Theme.of(context).textTheme.labelMedium?.copyWith(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: c.onPitchGreen,
                                ),
                      ),
                      const SizedBox(width: 3),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 14,
                        color: c.onPitchGreen,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        ),
      ),
    );
  }
}
