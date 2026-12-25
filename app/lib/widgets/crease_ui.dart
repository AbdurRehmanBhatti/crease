import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pinput/pinput.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../config/security_guards.dart';
import '../data/local_event_store.dart';
import '../theme/crease_theme.dart';
import 'glass_surface.dart';

/// Minimalist geometric Crease brand emblem: popping crease line + seam mark.
class CreaseMark extends StatelessWidget {
  const CreaseMark({super.key, this.size = 28});

  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _CreaseMarkPainter(
          bg: c.pitchGreen,
          line: Colors.white,
        ),
      ),
    );
  }
}

class _CreaseMarkPainter extends CustomPainter {
  const _CreaseMarkPainter({required this.bg, required this.line});

  final Color bg;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.width * 0.28),
    );
    canvas.drawRRect(rrect, Paint()..color = bg);

    final stroke = Paint()
      ..color = line
      ..strokeWidth = size.width * 0.09
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // Popping crease horizontal bar
    final creaseY = size.height * 0.68;
    canvas.drawLine(
      Offset(size.width * 0.2, creaseY),
      Offset(size.width * 0.8, creaseY),
      stroke,
    );

    // Three clean wicket/stump verticals rising behind the crease
    final topY = size.height * 0.24;
    final bottomY = size.height * 0.54;
    for (final xFrac in const [0.35, 0.5, 0.65]) {
      canvas.drawLine(
        Offset(size.width * xFrac, topY),
        Offset(size.width * xFrac, bottomY),
        stroke,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CreaseMarkPainter oldDelegate) =>
      oldDelegate.bg != bg || oldDelegate.line != line;
}

/// Tactile pressable wrapper with subtle physical scale-down and ripple.
/// Respects system "Remove animations" accessibility preference.
class CreasePressable extends StatefulWidget {
  const CreasePressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.borderRadius = const BorderRadius.all(
      Radius.circular(CreaseRadius.card),
    ),
    this.scale = 0.985,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final BorderRadius borderRadius;
  final double scale;

  @override
  State<CreasePressable> createState() => _CreasePressableState();
}

class _CreasePressableState extends State<CreasePressable> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final child = Material(
      color: Colors.transparent,
      borderRadius: widget.borderRadius,
      child: InkWell(
        borderRadius: widget.borderRadius,
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        onHighlightChanged: (v) {
          if (widget.onTap != null || widget.onLongPress != null) {
            _setPressed(v);
          }
        },
        child: widget.child,
      ),
    );

    if (disableAnim) return child;
    return AnimatedScale(
      scale: _pressed ? widget.scale : 1.0,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOutCubic,
      child: child,
    );
  }
}

/// Subtle pulsing live indicator dot (respects reduced-motion settings).
class CreaseLiveDot extends StatefulWidget {
  const CreaseLiveDot({super.key, this.size = 7, this.color});

  final double size;
  final Color? color;

  @override
  State<CreaseLiveDot> createState() => _CreaseLiveDotState();
}

class _CreaseLiveDotState extends State<CreaseLiveDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disabled = MediaQuery.disableAnimationsOf(context);
    if (disabled) {
      if (_ctrl.isAnimating) _ctrl.stop();
    } else if (!_ctrl.isAnimating) {
      _ctrl.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? context.crease.pitchGreen;
    if (MediaQuery.disableAnimationsOf(context)) {
      return Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
    }

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          final opacity = 0.45 + (_ctrl.value * 0.55);
          return Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              color: color.withValues(alpha: opacity),
              shape: BoxShape.circle,
            ),
          );
        },
      ),
    );
  }
}

/// Consistent squircle team monogram with deterministic, muted sports-team tones
/// so different teams are instantly distinguishable across cards and tables.
class CreaseTeamBadge extends StatelessWidget {
  const CreaseTeamBadge({
    super.key,
    required this.name,
    this.teamId,
    this.size = 36,
    this.highlighted = false,
    this.avatarUrl,
  });

  final String name;
  final String? teamId;
  final double size;
  final bool highlighted;
  final String? avatarUrl;

  static const _lightPalettes = [
    (bg: Color(0xFFE8EEF5), fg: Color(0xFF2B4C73)), // Steel Navy
    (bg: Color(0xFFE6F2EC), fg: Color(0xFF0E6B44)), // Pitch Forest
    (bg: Color(0xFFF5EAEB), fg: Color(0xFF9E333E)), // Heritage Crimson
    (bg: Color(0xFFF3EFE4), fg: Color(0xFF8C6218)), // Warm Ochre
    (bg: Color(0xFFECEAF5), fg: Color(0xFF4B3F82)), // Deep Indigo
    (bg: Color(0xFFE9EEEF), fg: Color(0xFF3A4952)), // Architectural Slate
  ];

  static const _darkPalettes = [
    (bg: Color(0xFF1A2633), fg: Color(0xFF8AB4E1)),
    (bg: Color(0xFF142D22), fg: Color(0xFF56C993)),
    (bg: Color(0xFF331B1E), fg: Color(0xFFE6838D)),
    (bg: Color(0xFF2E2616), fg: Color(0xFFE0B45C)),
    (bg: Color(0xFF231F36), fg: Color(0xFFA89CE6)),
    (bg: Color(0xFF1E2429), fg: Color(0xFF9EB0BC)),
  ];

  int get _hashIndex {
    final normalized = name.trim().toLowerCase();
    var hash = 0;
    for (var i = 0; i < normalized.length; i++) {
      hash = (hash * 31 + normalized.codeUnitAt(i)) & 0x7FFFFFFF;
    }
    return hash % _lightPalettes.length;
  }

  static final _wsRe = RegExp(r'\s+');
  static final _leadingEdgeNoiseRe = RegExp(r'^[^\p{L}\p{N}]+', unicode: true);
  static final _suffixes = {'jr', 'jr.', 'sr', 'sr.', 'ii', 'iii', 'iv', 'v'};

  /// Grapheme-safe monogram extractor that never splits UTF-16 surrogate pairs
  /// (e.g. `'🏏 Lahore'` -> `'LA'`, `'🦊 Fox'` -> `'FO'`, `'🏏'` -> `'🏏'`).
  static String safeMonogram(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '?';
    final rawParts =
        trimmed.split(_wsRe).where((p) => p.isNotEmpty).toList();
    final cleanParts = <String>[];
    for (final part in rawParts) {
      final stripped = part.replaceFirst(_leadingEdgeNoiseRe, '');
      if (stripped.isNotEmpty) {
        cleanParts.add(stripped);
      }
    }
    if (cleanParts.isEmpty) {
      return trimmed.characters.first;
    }
    if (cleanParts.length > 2 &&
        _suffixes.contains(cleanParts.last.toLowerCase())) {
      cleanParts.removeLast();
    }
    if (cleanParts.length == 1) {
      final chars = cleanParts.first.characters;
      return chars.take(2).toString().toUpperCase();
    }
    return (cleanParts.first.characters.first +
            cleanParts[1].characters.first)
        .toUpperCase();
  }

  String get _initials => safeMonogram(name);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = isDark
        ? _darkPalettes[_hashIndex]
        : _lightPalettes[_hashIndex];

    final radius = BorderRadius.circular(size * 0.28);
    Widget buildFallback() => Text(
      _initials,
      style: creaseNumeralStyle(
        fontSize: size * 0.36,
        fontWeight: FontWeight.w700,
        color: palette.fg,
        letterSpacing: 0.2,
      ),
    );
    final explicitUrl = avatarUrl?.trim();
    final rawUrl = (explicitUrl != null && explicitUrl.isNotEmpty)
        ? explicitUrl
        : (teamId != null && teamId!.isNotEmpty)
            ? LocalEventStore.instance.directory.teamLogosById[teamId!]
            : null;
    final url = CreaseSecurity.sanitizeImageUrl(rawUrl);
    final hasPhoto = url != null;
    final decodePx = hasPhoto
        ? (size * MediaQuery.devicePixelRatioOf(context)).round().clamp(32, 512)
        : null;

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: palette.bg,
        borderRadius: radius,
        border: Border.all(
          color: palette.fg.withValues(alpha: isDark ? 0.24 : 0.16),
          width: 1,
        ),
      ),
      child: hasPhoto
          ? ClipRRect(
              borderRadius: BorderRadius.circular((size * 0.28) - 1),
              child: CachedNetworkImage(
                imageUrl: url,
                width: size,
                height: size,
                memCacheWidth: decodePx,
                fit: BoxFit.cover,
                fadeInDuration: Duration.zero,
                placeholder: (_, _) => buildFallback(),
                errorWidget: (_, _, _) => buildFallback(),
              ),
            )
          : buildFallback(),
    );
  }
}

/// Circular avatar for human players — visually distinct from the squircle
/// [CreaseTeamBadge] used for clubs/teams and [CreaseTournamentBadge] for
/// competitions.
class CreasePlayerAvatar extends StatelessWidget {
  const CreasePlayerAvatar({
    super.key,
    required this.name,
    this.size = 36,
    this.highlighted = false,
    this.avatarUrl,
  });

  final String name;
  final double size;
  final bool highlighted;
  final String? avatarUrl;

  int get _hashIndex {
    final normalized = name.trim().toLowerCase();
    var hash = 0;
    for (var i = 0; i < normalized.length; i++) {
      hash = (hash * 31 + normalized.codeUnitAt(i)) & 0x7FFFFFFF;
    }
    return hash % CreaseTeamBadge._lightPalettes.length;
  }

  String get _initials => CreaseTeamBadge.safeMonogram(name);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = isDark
        ? CreaseTeamBadge._darkPalettes[_hashIndex]
        : CreaseTeamBadge._lightPalettes[_hashIndex];

    Widget buildFallback() => Text(
      _initials,
      style: creaseNumeralStyle(
        fontSize: size * 0.36,
        fontWeight: FontWeight.w700,
        color: palette.fg,
        letterSpacing: 0.2,
      ),
    );
    final url = CreaseSecurity.sanitizeImageUrl(
      avatarUrl,
      allowGoogleProfilePhotos: true,
    );
    final hasPhoto = url != null;
    final decodePx = hasPhoto
        ? (size * MediaQuery.devicePixelRatioOf(context)).round().clamp(32, 512)
        : null;

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: palette.bg,
        shape: BoxShape.circle,
        border: Border.all(
          color: palette.fg.withValues(
            alpha: highlighted ? (isDark ? 0.45 : 0.34) : (isDark ? 0.24 : 0.16),
          ),
          width: highlighted ? 1.4 : 1,
        ),
      ),
      child: hasPhoto
          ? ClipOval(
              child: CachedNetworkImage(
                imageUrl: url,
                width: size,
                height: size,
                memCacheWidth: decodePx,
                fit: BoxFit.cover,
                fadeInDuration: Duration.zero,
                placeholder: (_, _) => buildFallback(),
                errorWidget: (_, _, _) => buildFallback(),
              ),
            )
          : buildFallback(),
    );
  }
}

/// Trophy badge for tournaments & leagues — visually distinct from team
/// monograms and circular player avatars.
class CreaseTournamentBadge extends StatelessWidget {
  const CreaseTournamentBadge({
    super.key,
    this.size = 40,
    this.hasChampion = false,
  });

  final double size;
  final bool hasChampion;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final Color bg;
    final Color fg;
    if (hasChampion) {
      bg = c.milestoneGoldSoft;
      fg = c.milestoneGold;
    } else {
      bg = c.pitchGreenSoft;
      fg = c.pitchGreen;
    }

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(
          color: fg.withValues(alpha: isDark ? 0.28 : 0.2),
          width: 1,
        ),
      ),
      child: Icon(
        Icons.emoji_events_rounded,
        size: size * 0.5,
        color: fg,
      ),
    );
  }
}

/// Consistent segmented control with a physical gliding thumb pill used across
/// Stats, Scorecard, Team Hub, Edit Ball, and Profile.
class CreaseSegmentedControl<T> extends StatelessWidget {
  const CreaseSegmentedControl({
    super.key,
    required this.items,
    required this.selected,
    required this.onChanged,
  });

  final List<({T value, String label, IconData? icon})> items;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final count = items.length;
    final selectedIdx = items.indexWhere((e) => e.value == selected);
    final safeIdx = selectedIdx < 0 ? 0 : selectedIdx;
    final alignX = count <= 1 ? 0.0 : -1.0 + (2.0 * safeIdx / (count - 1));

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: c.pillMutedBg,
        borderRadius: BorderRadius.circular(CreaseRadius.control),
        border: Border.all(color: c.hairlineSubtle, width: 1),
      ),
      child: Stack(
        children: [
          if (count > 0)
            Positioned.fill(
              child: AnimatedAlign(
                duration: disableAnim
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                alignment: AlignmentDirectional(alignX, 0),
                child: FractionallySizedBox(
                  widthFactor: 1 / count,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: c.surfaceGlass,
                      borderRadius:
                          BorderRadius.circular(CreaseRadius.badge + 1),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 6,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          Row(
            children: [
              for (final item in items)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: selected == item.value,
                    excludeSemantics: true,
                    label: item.label,
                    child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      if (item.value != selected) {
                        HapticFeedback.selectionClick();
                        onChanged(item.value);
                      }
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 11,
                        horizontal: 6,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (item.icon != null) ...[
                            Icon(
                              item.icon,
                              size: 15,
                              color: selected == item.value
                                  ? c.inkPrimary
                                  : c.inkSecondary,
                            ),
                            const SizedBox(width: 5),
                          ],
                          Flexible(
                            child: AnimatedDefaultTextStyle(
                              duration: disableAnim
                                  ? Duration.zero
                                  : const Duration(milliseconds: 160),
                              style: Theme.of(context)
                                      .textTheme
                                      .labelMedium
                                      ?.copyWith(
                                        fontSize: 12.5,
                                        color: selected == item.value
                                            ? c.inkPrimary
                                            : c.inkSecondary,
                                        fontWeight: selected == item.value
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                      ) ??
                                  const TextStyle(fontSize: 12.5),
                              child: Text(
                                item.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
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
        ],
      ),
    );
  }
}

/// Floating-dock-style segmented pill with a gliding soft-green active capsule.
/// Used across Live filter rail, Home match filter rail, and Scorecard tabs to
/// echo [CreaseBottomNav]'s visual language.
class CreaseSegmentedPill<T> extends StatelessWidget {
  const CreaseSegmentedPill({
    super.key,
    required this.items,
    required this.selected,
    required this.onChanged,
    this.compact = false,
  });

  final List<({T value, String label})> items;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final count = items.length;
    final selectedIdx = items.indexWhere((e) => e.value == selected);
    final safeIdx = selectedIdx < 0 ? 0 : selectedIdx;
    final alignX = count <= 1 ? 0.0 : -1.0 + (2.0 * safeIdx / (count - 1));
    final activeBg = isDark
        ? c.pitchGreen.withValues(alpha: 0.20)
        : c.pitchGreenSoft;

    final clampedScaler = MediaQuery.textScalerOf(context).clamp(
      minScaleFactor: 1.0,
      maxScaleFactor: 1.28,
    );

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: clampedScaler),
      child: Container(
        height: 48,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: isDark ? c.heroSurface : c.surfaceGlass,
          borderRadius: BorderRadius.circular(CreaseRadius.pill),
          border: Border.all(color: c.hairline, width: 1),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Stack(
            children: [
              if (count > 0)
                Positioned.fill(
                  child: AnimatedAlign(
                    duration: disableAnim
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    alignment: AlignmentDirectional(alignX, 0),
                    child: FractionallySizedBox(
                      widthFactor: 1 / count,
                      heightFactor: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: activeBg,
                          borderRadius:
                              BorderRadius.circular(CreaseRadius.pill),
                        ),
                      ),
                    ),
                  ),
                ),
              Row(
                children: [
                  for (final item in items)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: selected == item.value,
                        excludeSemantics: true,
                        label: item.label,
                        child: InkWell(
                          borderRadius:
                              BorderRadius.circular(CreaseRadius.pill),
                          onTap: () {
                            if (item.value != selected) {
                              HapticFeedback.selectionClick();
                              onChanged(item.value);
                            }
                          },
                          child: Center(
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 4),
                              child: AnimatedDefaultTextStyle(
                                duration: disableAnim
                                    ? Duration.zero
                                    : const Duration(milliseconds: 160),
                                style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(
                                          fontSize: compact ? 11.5 : 12,
                                          letterSpacing: 0.1,
                                          color: selected == item.value
                                              ? c.pitchGreen
                                              : c.inkSecondary,
                                          fontWeight: selected == item.value
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                        ) ??
                                    const TextStyle(fontSize: 12),
                                child: Text(
                                  item.label,
                                  maxLines: 1,
                                  softWrap: false,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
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
    );
  }
}

/// `PreferredSizeWidget` pill tab bar that tracks [TabController.animation]
/// 1:1 during horizontal `TabBarView` swipes (Apple Fluid Interfaces) and
/// respects `MediaQuery.disableAnimationsOf`.
class CreaseTabBarPill extends StatelessWidget implements PreferredSizeWidget {
  const CreaseTabBarPill({
    super.key,
    required this.labels,
    this.controller,
  });

  final List<String> labels;
  final TabController? controller;

  @override
  Size get preferredSize => const Size.fromHeight(62);

  @override
  Widget build(BuildContext context) {
    final tabController = controller ?? DefaultTabController.maybeOf(context);
    if (tabController == null || labels.isEmpty) {
      return const SizedBox.shrink();
    }
    final c = context.crease;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final clampedScaler = MediaQuery.textScalerOf(context).clamp(
      minScaleFactor: 1.0,
      maxScaleFactor: 1.28,
    );
    final activeBg = isDark
        ? c.pitchGreen.withValues(alpha: 0.20)
        : c.pitchGreenSoft;
    final count = labels.length;
    final listenable = tabController.animation ?? tabController;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: clampedScaler),
        child: Container(
          height: 48,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: isDark ? c.heroSurface : c.surfaceGlass,
          borderRadius: BorderRadius.circular(CreaseRadius.pill),
          border: Border.all(color: c.hairline, width: 1),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: AnimatedBuilder(
            animation: listenable,
            builder: (context, _) {
              final rawPos = (tabController.animation?.value ??
                      tabController.index.toDouble())
                  .clamp(0.0, (count - 1).toDouble());
              final alignX = count <= 1
                  ? 0.0
                  : -1.0 + (2.0 * rawPos / (count - 1));
              final selectedIdx = rawPos.round();

              return Stack(
                children: [
                  Positioned.fill(
                    child: Align(
                      alignment: AlignmentDirectional(alignX, 0),
                      child: FractionallySizedBox(
                        widthFactor: 1 / count,
                        heightFactor: 1,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: activeBg,
                            borderRadius: BorderRadius.circular(
                              CreaseRadius.pill,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (var i = 0; i < count; i++)
                        Expanded(
                          child: Semantics(
                            button: true,
                            selected: selectedIdx == i,
                            excludeSemantics: true,
                            label: labels[i],
                            child: InkWell(
                              borderRadius: BorderRadius.circular(
                                CreaseRadius.pill,
                              ),
                              onTap: () {
                                if (i != tabController.index) {
                                  HapticFeedback.selectionClick();
                                  tabController.animateTo(
                                    i,
                                    duration: disableAnim
                                        ? Duration.zero
                                        : const Duration(milliseconds: 240),
                                    curve: Curves.easeOutCubic,
                                  );
                                }
                              },
                              child: Center(
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 4),
                                  child: Text(
                                    labels[i],
                                    maxLines: 1,
                                    softWrap: false,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(
                                          fontSize: 12,
                                          letterSpacing: 0.1,
                                          color: Color.lerp(
                                            c.inkSecondary,
                                            c.pitchGreen,
                                            (1.0 - (rawPos - i).abs())
                                                .clamp(0.0, 1.0),
                                          ),
                                          fontWeight: selectedIdx == i
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                        ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
      ),
    );
  }
}

/// Displays a sleek floating obsidian pill toast with a status icon and optional
/// inline action button.
void showCreaseToast(
  BuildContext context,
  String message, {
  IconData icon = Icons.check_circle_rounded,
  bool isError = false,
  String? actionLabel,
  VoidCallback? onAction,
  Duration duration = const Duration(seconds: 3),
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  showCreaseToastWithMessenger(
    messenger,
    message,
    icon: icon,
    isError: isError,
    actionLabel: actionLabel,
    onAction: onAction,
    duration: duration,
  );
}

/// Variant of [showCreaseToast] for top-level callers that hold a
/// [ScaffoldMessengerState] directly (e.g. via a global key).
void showCreaseToastWithMessenger(
  ScaffoldMessengerState messenger,
  String message, {
  IconData icon = Icons.check_circle_rounded,
  bool isError = false,
  String? actionLabel,
  VoidCallback? onAction,
  Duration duration = const Duration(seconds: 3),
}) {
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        duration: duration,
        behavior: SnackBarBehavior.floating,
        content: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isError ? Icons.error_outline_rounded : icon,
              size: 18,
              color: isError
                  ? CreaseColors.wicketRedDark
                  : CreaseColors.heroAccentGreenDark,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        action: (actionLabel != null && onAction != null)
            ? SnackBarAction(label: actionLabel, onPressed: onAction)
            : null,
      ),
    );
}

/// Standardized Crease modal bottom sheet with edge-to-edge SafeArea,
/// outer IME keyboard inset handling, and [GlassSurface] chrome.
Future<T?> showCreaseSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
  bool isDismissible = true,
  bool enableDrag = true,
  bool wrapInGlass = true,
  double? maxHeightFraction,
  EdgeInsetsGeometry padding = const EdgeInsets.fromLTRB(20, 14, 20, 24),
  Color? fillColor,
  Color? borderColor,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final child = builder(ctx);
      if (!wrapInGlass) return child;
      final c = ctx.crease;
      Widget surface = GlassSurface(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(CreaseRadius.sheet),
        ),
        fillColor: fillColor ?? c.surfaceSheet,
        borderColor: borderColor,
        padding: padding,
        child: SafeArea(top: false, child: child),
      );
      if (maxHeightFraction != null) {
        surface = ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * maxHeightFraction,
          ),
          child: surface,
        );
      }
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: surface,
      );
    },
  );
}

/// Standard modal sheet header with drag pill + title + close button + optional subtitle.
class CreaseSheetHeader extends StatelessWidget {
  const CreaseSheetHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.showCloseButton = true,
    this.onClose,
  });

  final String title;
  final String? subtitle;
  final bool showCloseButton;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: c.inkSecondary.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(title, style: Theme.of(context).textTheme.titleLarge),
            ),
            if (showCloseButton)
              IconButton(
                tooltip: 'Close',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: Icon(
                  Icons.close_rounded,
                  size: 20,
                  color: c.inkSecondary,
                ),
                onPressed: onClose ?? () => Navigator.of(context).maybePop(),
              ),
          ],
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(subtitle!, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ],
    );
  }
}

/// Subtle pulse skeleton placeholder for loading states (no generic spinners).
class CreaseSkeletonBox extends StatefulWidget {
  const CreaseSkeletonBox({
    super.key,
    required this.height,
    this.width,
    this.borderRadius = const BorderRadius.all(
      Radius.circular(CreaseRadius.card),
    ),
  });

  final double height;
  final double? width;
  final BorderRadius borderRadius;

  @override
  State<CreaseSkeletonBox> createState() => _CreaseSkeletonBoxState();
}

class _CreaseSkeletonBoxState extends State<CreaseSkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disabled = MediaQuery.disableAnimationsOf(context);
    if (disabled) {
      if (_ctrl.isAnimating) _ctrl.stop();
    } else if (!_ctrl.isAnimating) {
      _ctrl.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    if (MediaQuery.disableAnimationsOf(context)) {
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: c.pillMutedBg,
          borderRadius: widget.borderRadius,
        ),
      );
    }

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          final color = Color.lerp(
            c.pillMutedBg,
            c.hairlineSubtle,
            _ctrl.value,
          );
          return Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              color: color,
              borderRadius: widget.borderRadius,
            ),
          );
        },
      ),
    );
  }
}

/// Authentic 4-color Google "G" mark painted cleanly for the Sign-In button.
class GoogleGMark extends StatelessWidget {
  const GoogleGMark({super.key, this.size = 18});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GoogleGPainter()),
    );
  }
}

class _GoogleGPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.2;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );

    Paint arc(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    // Red top-left to top-right
    canvas.drawArc(rect, -2.55, 1.85, false, arc(const Color(0xFFEA4335)));
    // Yellow left
    canvas.drawArc(rect, 2.45, 1.30, false, arc(const Color(0xFFFBBC05)));
    // Green bottom
    canvas.drawArc(rect, 0.72, 1.75, false, arc(const Color(0xFF34A853)));
    // Blue right
    canvas.drawArc(rect, -0.05, 0.82, false, arc(const Color(0xFF4285F4)));

    // Horizontal blue bar
    canvas.drawLine(
      Offset(size.width * 0.52, size.height * 0.5),
      Offset(size.width * 0.94, size.height * 0.5),
      Paint()
        ..color = const Color(0xFF4285F4)
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Option descriptor for [showCreaseActionSheet] and [CreaseMenuButton].
class CreaseMenuItem<T> {
  const CreaseMenuItem({
    required this.value,
    required this.label,
    required this.icon,
    this.subtitle,
    this.isDestructive = false,
  });

  final T value;
  final String label;
  final IconData icon;
  final String? subtitle;
  final bool isDestructive;
}

/// Unified, thumb-friendly Crease bottom action sheet replacing stock Material
/// popup menus across the app.
Future<T?> showCreaseActionSheet<T>(
  BuildContext context, {
  String? title,
  required List<CreaseMenuItem<T>> items,
}) {
  return showCreaseSheet<T>(
    context: context,
    isScrollControlled: false,
    padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
    builder: (ctx) {
      final c = ctx.crease;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: c.hairline,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          if (title != null && title.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              title,
              style: Theme.of(ctx).textTheme.titleMedium,
            ),
          ],
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: c.surfaceKey,
              borderRadius: BorderRadius.circular(CreaseRadius.card),
              border: Border.all(color: c.hairlineSubtle),
            ),
            clipBehavior: Clip.antiAlias,
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: c.hairlineSubtle),
                    _CreaseActionRow<T>(item: items[i]),
                  ],
                ],
              ),
            ),
          ),
        ],
      );
    },
  );
}

class _CreaseActionRow<T> extends StatelessWidget {
  const _CreaseActionRow({required this.item});

  final CreaseMenuItem<T> item;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final fg = item.isDestructive ? c.wicketRed : c.inkPrimary;
    final iconBg = item.isDestructive ? c.wicketRedSoft : c.pillMutedBg;
    final iconColor = item.isDestructive ? c.wicketRed : c.inkPrimary;

    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        Navigator.of(context).pop(item.value);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(item.icon, size: 18, color: iconColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.label,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: fg,
                        ),
                  ),
                  if (item.subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      item.subtitle!,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: item.isDestructive
                  ? c.wicketRed.withValues(alpha: 0.7)
                  : c.inkSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

/// Drop-in replacement for [PopupMenuButton] that opens [showCreaseActionSheet].
class CreaseMenuButton<T> extends StatelessWidget {
  const CreaseMenuButton({
    super.key,
    required this.items,
    required this.onSelected,
    this.sheetTitle,
    this.tooltip = 'More options',
    this.icon = Icons.more_vert_rounded,
    this.iconSize = 20,
    this.iconColor,
    this.compact = false,
  });

  final List<CreaseMenuItem<T>> items;
  final ValueChanged<T> onSelected;
  final String? sheetTitle;
  final String tooltip;
  final IconData icon;
  final double iconSize;
  final Color? iconColor;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    return IconButton(
      tooltip: tooltip,
      padding: compact ? EdgeInsets.zero : null,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      icon: Icon(icon, size: iconSize, color: iconColor ?? c.inkSecondary),
      onPressed: () async {
        HapticFeedback.selectionClick();
        final picked = await showCreaseActionSheet<T>(
          context,
          title: sheetTitle,
          items: items,
        );
        if (picked != null) onSelected(picked);
      },
    );
  }
}

/// Unified option picker bottom sheet replacing raw Material dropdowns.
Future<T?> showCreaseOptionPicker<T>(
  BuildContext context, {
  required String title,
  String? subtitle,
  required List<({T value, String label, String? subtitle})> options,
  required T selectedValue,
}) {
  return showCreaseSheet<T>(
    context: context,
    maxHeightFraction: 0.65,
    padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
    builder: (ctx) {
      final c = ctx.crease;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CreaseSheetHeader(title: title, subtitle: subtitle),
          const SizedBox(height: 12),
          Flexible(
            child: Container(
              decoration: BoxDecoration(
                color: c.surfaceKey,
                borderRadius: BorderRadius.circular(CreaseRadius.card),
                border: Border.all(color: c.hairlineSubtle),
              ),
              clipBehavior: Clip.antiAlias,
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: options.length,
                separatorBuilder: (_, _) =>
                    Divider(height: 1, color: c.hairlineSubtle),
                itemBuilder: (_, index) {
                  final opt = options[index];
                  final isSelected = opt.value == selectedValue;
                  return ListTile(
                    dense: true,
                    title: Text(
                      opt.label,
                      style: Theme.of(ctx).textTheme.bodyLarge?.copyWith(
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color: isSelected ? c.pitchGreen : c.inkPrimary,
                          ),
                    ),
                    subtitle: opt.subtitle != null ? Text(opt.subtitle!) : null,
                    trailing: isSelected
                        ? Icon(
                            Icons.check_circle_rounded,
                            size: 20,
                            color: c.pitchGreen,
                          )
                        : null,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      Navigator.of(ctx).pop(opt.value);
                    },
                  );
                },
              ),
            ),
          ),
        ],
      );
    },
  );
}

/// Unified bottom sheet explaining the exact deterministic `StatsEngine` MVP
/// point weights, shared across Match Center Overview and Team Stats.
Future<void> showCreaseMvpFormulaSheet(BuildContext context) {
  final c = context.crease;
  HapticFeedback.selectionClick();
  return showCreaseSheet<void>(
    context: context,
    padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
    builder: (ctx) => SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const CreaseSheetHeader(
            title: 'How MVP points work',
            subtitle: 'Derived directly from ball-by-ball match events.',
          ),
          const SizedBox(height: 12),
          for (final item in [
            ('1 run scored', '+1 pt', c.pitchGreen),
            ('Four (4)', '+1 bonus', c.pitchGreen),
            ('Six (6)', '+2 bonus', c.pitchGreen),
            ('Half-century (50+)', '+10 bonus', c.milestoneGold),
            ('Century (100+)', '+25 bonus', c.milestoneGold),
            ('Wicket taken', '+20 pts', c.wicketRed),
            ('Maiden over', '+10 pts', c.pitchGreen),
            ('Catch / Stumping / Run-out', '+8 pts', c.inkPrimary),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      item.$1,
                      style: Theme.of(ctx).textTheme.bodyMedium,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    item.$2,
                    style: creaseNumeralStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: item.$3,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Got it'),
          ),
        ],
      ),
    ),
  );
}

/// Unified platform-native route inheriting [ThemeData.pageTransitionsTheme]
/// (iOS interactive swipe-back with parallax, Android 14+ predictive back).
class CreasePageRoute<T> extends MaterialPageRoute<T> {
  CreasePageRoute({required super.builder});
}

/// Smooth numeric count-up text widget for hero points, percentages, and
/// summary counters. Renders instantaneously when reduced motion is enabled.
class CreaseCountUpText extends StatelessWidget {
  const CreaseCountUpText({
    super.key,
    required this.value,
    this.prefix = '',
    this.suffix = '',
    this.style,
    this.duration = const Duration(milliseconds: 340),
  });

  final int value;
  final String prefix;
  final String suffix;
  final TextStyle? style;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return Text('$prefix$value$suffix', style: style);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: value.toDouble()),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => Text('$prefix${v.round()}$suffix', style: style),
    );
  }
}

/// Light, capped staggered fade-and-rise entrance for list cards (`<= 180ms`
/// stagger cap so scrolling never feels delayed).
class CreaseStaggerItem extends StatelessWidget {
  const CreaseStaggerItem({
    super.key,
    required this.index,
    required this.child,
  });

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (index >= 6 || MediaQuery.disableAnimationsOf(context)) return child;
    final clamped = index.clamp(0, 4);
    final delayMs = clamped * 45;
    final totalMs = 220 + delayMs;
    final startFrac = delayMs / totalMs;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: totalMs),
      curve: Interval(startFrac, 1.0, curve: Curves.easeOutCubic),
      builder: (_, t, c) {
        if (t >= 0.999) return c!;
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 10),
            child: c,
          ),
        );
      },
      child: child,
    );
  }
}

/// 6-digit Crease OTP / handover / team-invite code input powered by [Pinput],
/// featuring tabular numerals, 3+3 visual rhythm, haptic ticks, paste cleanup,
/// and auto-submit on the 6th digit.
class CreasePinCodeInput extends StatelessWidget {
  const CreasePinCodeInput({
    super.key,
    required this.controller,
    this.autofocus = true,
    this.enabled = true,
    this.errorText,
    this.onChanged,
    this.onCompleted,
  });

  final TextEditingController controller;
  final bool autofocus;
  final bool enabled;
  final String? errorText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onCompleted;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final hasError = errorText != null && errorText!.isNotEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (ctx, constraints) {
            // Compute responsive cell width so 6 cells + 3+3 gap fit even on 320dp screens
            const gapNormal = 6.0;
            const gapCenter = 14.0;
            const totalGaps = gapNormal * 4 + gapCenter;
            final cellW =
                ((constraints.maxWidth - totalGaps) / 6).clamp(38.0, 52.0);
            final baseTheme = PinTheme(
              width: cellW,
              height: 54,
              textStyle: creaseNumeralStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: c.inkPrimary,
              ),
              decoration: BoxDecoration(
                color: c.surfaceKey,
                borderRadius: BorderRadius.circular(CreaseRadius.control),
                border: Border.all(
                  color: hasError ? c.wicketRed : c.hairline,
                  width: hasError ? 1.4 : 1,
                ),
              ),
            );
            final focusedTheme = baseTheme.copyWith(
              decoration: BoxDecoration(
                color: c.pitchGreenSoft.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(CreaseRadius.control),
                border: Border.all(color: c.pitchGreen, width: 1.8),
              ),
            );
            final submittedTheme = baseTheme.copyWith(
              decoration: BoxDecoration(
                color: c.surfaceGlass,
                borderRadius: BorderRadius.circular(CreaseRadius.control),
                border: Border.all(
                  color: hasError
                      ? c.wicketRed
                      : c.pitchGreen.withValues(alpha: 0.5),
                  width: 1.3,
                ),
              ),
            );

            return Directionality(
              textDirection: TextDirection.ltr,
              child: Center(
                child: Pinput(
                  length: 6,
                  controller: controller,
                  autofocus: autofocus,
                  enabled: enabled,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  hapticFeedbackType: HapticFeedbackType.selectionClick,
                  defaultPinTheme: baseTheme,
                  focusedPinTheme: focusedTheme,
                  submittedPinTheme: submittedTheme,
                  errorPinTheme: baseTheme.copyWith(
                    decoration: BoxDecoration(
                      color: c.wicketRedSoft,
                      borderRadius:
                          BorderRadius.circular(CreaseRadius.control),
                      border: Border.all(color: c.wicketRed, width: 1.5),
                    ),
                  ),
                  forceErrorState: hasError,
                  separatorBuilder: (index) =>
                      SizedBox(width: index == 2 ? gapCenter : gapNormal),
                  onChanged: onChanged,
                  onCompleted: onCompleted,
                  onClipboardFound: (value) {
                    if (!enabled || controller.text.trim().isNotEmpty) return;
                    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
                    if (digits.length >= 6) {
                      controller.text = digits.substring(0, 6);
                    }
                  },
                ),
              ),
            );
          },
        ),
        if (hasError) ...[
          const SizedBox(height: 10),
          Text(
            errorText!,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: c.wicketRed,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ],
    );
  }
}

/// High-contrast scannable QR code card (always dark modules on crisp white so
/// phone cameras lock instantly in sunlight or night matches).
class CreaseQrCodeCard extends StatelessWidget {
  const CreaseQrCodeCard({
    super.key,
    required this.data,
    this.size = 140,
    this.caption,
  });

  final String data;
  final double size;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    return Semantics(
      label: caption ?? 'Scannable QR code',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(CreaseRadius.card - 2),
              border: Border.all(
                color: c.pitchGreen.withValues(alpha: 0.22),
                width: 1,
              ),
            ),
            child: QrImageView(
              data: data,
              version: QrVersions.auto,
              size: size,
              padding: EdgeInsets.zero,
              eyeStyle: const QrEyeStyle(
                eyeShape: QrEyeShape.square,
                color: Color(0xFF101315),
              ),
              dataModuleStyle: const QrDataModuleStyle(
                dataModuleShape: QrDataModuleShape.square,
                color: Color(0xFF101315),
              ),
            ),
          ),
          if (caption != null && caption!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              caption!,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: c.pitchGreen,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ],
      ),
    );
  }
}
