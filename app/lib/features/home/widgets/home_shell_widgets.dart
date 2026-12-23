import 'dart:ui';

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
                                  child: Image.network(
                                    profile.avatarUrl!,
                                    width: double.infinity,
                                    height: double.infinity,
                                    cacheWidth: (42 *
                                            MediaQuery.devicePixelRatioOf(
                                              context,
                                            ))
                                        .round()
                                        .clamp(48, 256),
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) =>
                                        _avatarFallback(c),
                                  ),
                                )
                              : _avatarFallback(c),
                        ),
                        if (isGuestAccount)
                          Positioned(
                            right: -2,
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

/// Floating pill navigation dock (One UI / iOS style) for switching between
/// Matches, Live, Teams, and Tournaments, paired with an optional detached
/// circular primary action button (`+`).
class CreaseBottomNav extends StatelessWidget {
  const CreaseBottomNav({
    super.key,
    required this.selectedIndex,
    required this.hasActiveLive,
    required this.onSelect,
    this.onActionTap,
    this.actionTooltip,
  });

  /// Total vertical clearance needed by scrollable bodies above the bottom
  /// safe-area inset so the last card never hides behind the floating dock.
  static const double scrollClearance = 96;

  final int selectedIndex;
  final bool hasActiveLive;
  final ValueChanged<int> onSelect;
  final VoidCallback? onActionTap;
  final String? actionTooltip;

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

  static const double _dockHeight = 64;
  static const double _pillInset = 5;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final animDuration =
        disableAnimations ? Duration.zero : const Duration(milliseconds: 240);

    final clampedIndex = selectedIndex.clamp(0, _items.length - 1);
    final indicatorX = -1.0 + (2.0 * clampedIndex) / (_items.length - 1);

    final pillBg = isDark
        ? const Color(0xFF1A2026).withValues(alpha: 0.88)
        : Colors.white.withValues(alpha: 0.90);
    final pillBorder = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : c.hairline.withValues(alpha: 0.90);
    final activePillBg = isDark
        ? c.pitchGreen.withValues(alpha: 0.18)
        : c.pitchGreenSoft;

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: Row(
          children: [
            Expanded(
              child: Container(
                height: _dockHeight,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(CreaseRadius.pill),
                  boxShadow: [
                    BoxShadow(
                      color: isDark
                          ? Colors.black.withValues(alpha: 0.46)
                          : const Color(0xFF101315).withValues(alpha: 0.10),
                      blurRadius: 26,
                      offset: const Offset(0, 10),
                      spreadRadius: -4,
                    ),
                    BoxShadow(
                      color: isDark
                          ? Colors.black.withValues(alpha: 0.22)
                          : const Color(0xFF101315).withValues(alpha: 0.05),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(CreaseRadius.pill),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: pillBg,
                        borderRadius: BorderRadius.circular(CreaseRadius.pill),
                        border: Border.all(color: pillBorder, width: 1),
                      ),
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
                                        label: _items[i].label,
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
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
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
                                                            ? _items[i]
                                                                .activeIcon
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
                                                      Positioned(
                                                        right: -3,
                                                        top: -2,
                                                        child: Container(
                                                          width: 8,
                                                          height: 8,
                                                          decoration:
                                                              BoxDecoration(
                                                            color: c.pitchGreen,
                                                            shape:
                                                                BoxShape.circle,
                                                            border: Border.all(
                                                              color: isDark
                                                                  ? const Color(
                                                                      0xFF1A2026,
                                                                    )
                                                                  : Colors
                                                                      .white,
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
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .labelMedium
                                                      ?.copyWith(
                                                        fontSize: 10.5,
                                                        height: 1.15,
                                                        color: clampedIndex == i
                                                            ? c.pitchGreen
                                                            : c.inkSecondary,
                                                        fontWeight:
                                                            clampedIndex == i
                                                                ? FontWeight
                                                                    .w700
                                                                : FontWeight
                                                                    .w500,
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
              ),
            ),
            AnimatedSize(
              duration: animDuration,
              curve: Curves.easeOutCubic,
              child: onActionTap == null
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsetsDirectional.only(start: 10),
                      child: Tooltip(
                        message: actionTooltip ?? 'Create',
                        child: Semantics(
                          button: true,
                          label: actionTooltip ?? 'Create',
                          child: CreasePressable(
                            onTap: onActionTap,
                            borderRadius: BorderRadius.circular(
                              CreaseRadius.pill,
                            ),
                            scale: 0.92,
                            child: Container(
                              width: _dockHeight,
                              height: _dockHeight,
                              decoration: BoxDecoration(
                                color: c.pitchGreen,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: c.pitchGreen.withValues(
                                      alpha: isDark ? 0.36 : 0.32,
                                    ),
                                    blurRadius: 20,
                                    offset: const Offset(0, 8),
                                    spreadRadius: -3,
                                  ),
                                ],
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                Icons.add_rounded,
                                size: 28,
                                color: c.onPitchGreen,
                              ),
                            ),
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
