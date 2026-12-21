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

/// Bottom navigation bar for switching between Matches, Live, Teams, and
/// Tournaments.
class CreaseBottomNav extends StatelessWidget {
  const CreaseBottomNav({
    super.key,
    required this.selectedIndex,
    required this.hasActiveLive,
    required this.onSelect,
  });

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

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return Container(
      decoration: BoxDecoration(
        color: c.surfaceSheet,
        border: Border(top: BorderSide(color: c.hairlineSubtle, width: 1)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 62,
            child: Row(
              children: [
                for (var i = 0; i < _items.length; i++)
                  Expanded(
                    child: InkWell(
                      onTap: () => onSelect(i),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedContainer(
                            duration: disableAnimations
                                ? Duration.zero
                                : const Duration(milliseconds: 160),
                            curve: Curves.easeOutCubic,
                            width: selectedIndex == i ? 20 : 0,
                            height: 2.5,
                            margin: const EdgeInsets.only(bottom: 5),
                            decoration: BoxDecoration(
                              color: c.pitchGreen,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Icon(
                                selectedIndex == i
                                    ? _items[i].activeIcon
                                    : _items[i].icon,
                                size: 22,
                                color: selectedIndex == i
                                    ? c.pitchGreen
                                    : c.inkSecondary,
                              ),
                              if (i == 1 && hasActiveLive && selectedIndex != 1)
                                Positioned(
                                  right: -3,
                                  top: -2,
                                  child: Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: c.pitchGreen,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: c.surfaceSheet,
                                        width: 1.5,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _items[i].label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(
                                  fontSize: 11,
                                  color: selectedIndex == i
                                      ? c.pitchGreen
                                      : c.inkSecondary,
                                  fontWeight: selectedIndex == i
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
