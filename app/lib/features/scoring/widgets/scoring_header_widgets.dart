import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/models.dart';
import '../../../theme/crease_theme.dart';
import '../../../widgets/crease_ui.dart';

/// Compact, unobtrusive offline / sync pill shown directly below [TopMatchBar]
/// when local ball events are pending cloud upload, briefly morphing to a
/// crisp green `Synced` confirmation once upload finishes.
class ScoringSyncPill extends StatefulWidget {
  const ScoringSyncPill({
    super.key,
    required this.unsyncedCount,
    required this.isSyncing,
    required this.showOffline,
    required this.onRetry,
  });

  final int unsyncedCount;
  final bool isSyncing;
  final bool showOffline;
  final VoidCallback onRetry;

  @override
  State<ScoringSyncPill> createState() => _ScoringSyncPillState();
}

class _ScoringSyncPillState extends State<ScoringSyncPill> {
  bool _justSynced = false;
  Timer? _syncedTimer;

  @override
  void didUpdateWidget(covariant ScoringSyncPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    final wasPending = oldWidget.showOffline && oldWidget.unsyncedCount > 0;
    final nowSynced = widget.unsyncedCount == 0 && !widget.isSyncing;
    if (wasPending && nowSynced) {
      _syncedTimer?.cancel();
      setState(() => _justSynced = true);
      _syncedTimer = Timer(const Duration(milliseconds: 1200), () {
        if (mounted) setState(() => _justSynced = false);
      });
    } else if (widget.unsyncedCount > 0 && _justSynced) {
      _syncedTimer?.cancel();
      _justSynced = false;
    }
  }

  @override
  void dispose() {
    _syncedTimer?.cancel();
    super.dispose();
  }

  static String _formatPendingCount(int count) {
    if (count > 9999) return '9,999+';
    final s = '$count';
    if (s.length <= 3) return s;
    return '${s.substring(0, s.length - 3)},${s.substring(s.length - 3)}';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final showPending = widget.showOffline && widget.unsyncedCount > 0;
    final visible = showPending || _justSynced;

    final content = !visible
        ? const SizedBox.shrink(key: ValueKey('sync-hidden'))
        : Padding(
            key: ValueKey(
              _justSynced
                  ? 'sync-done'
                  : (widget.isSyncing ? 'sync-busy' : 'sync-offline'),
            ),
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 2),
            child: Center(
              child: Semantics(
                button: !_justSynced && !widget.isSyncing,
                label: _justSynced
                    ? 'Match synced to cloud'
                    : (widget.isSyncing
                        ? 'Syncing match to cloud'
                        : 'Saved offline, ${widget.unsyncedCount} pending. Tap to retry sync.'),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: (_justSynced || widget.isSyncing)
                      ? null
                      : () {
                          HapticFeedback.selectionClick();
                          widget.onRetry();
                        },
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: 48,
                      minWidth: 48,
                    ),
                    child: Center(
                      widthFactor: 1,
                      child: Material(
                        color: _justSynced ? c.pitchGreenSoft : c.pillMutedBg,
                        shape: StadiumBorder(
                          side: BorderSide(
                            color: _justSynced
                                ? c.pitchGreen.withValues(alpha: 0.35)
                                : c.hairlineSubtle,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: (_justSynced || widget.isSyncing)
                              ? null
                              : () {
                                  HapticFeedback.selectionClick();
                                  widget.onRetry();
                                },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 5,
                            ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_justSynced) ...[
                              Icon(
                                Icons.cloud_done_rounded,
                                size: 13.5,
                                color: c.pitchGreen,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'Synced',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelMedium
                                      ?.copyWith(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: c.pitchGreen,
                                      ),
                                ),
                              ),
                            ] else if (widget.isSyncing) ...[
                              SizedBox(
                                width: 12,
                                height: 12,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.8,
                                  color: c.pitchGreen,
                                ),
                              ),
                              const SizedBox(width: 7),
                              Flexible(
                                child: Text(
                                  'Syncing…',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelMedium
                                      ?.copyWith(
                                        fontSize: 11.5,
                                        color: c.inkSecondary,
                                      ),
                                ),
                              ),
                            ] else ...[
                              Icon(
                                Icons.cloud_off_rounded,
                                size: 13.5,
                                color: c.inkSecondary,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'Saved offline · ${_formatPendingCount(widget.unsyncedCount)} pending',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelMedium
                                      ?.copyWith(
                                        fontSize: 11.5,
                                        color: c.inkSecondary,
                                      ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Retry',
                                maxLines: 1,
                                style: Theme.of(context)
                                    .textTheme
                                    .labelMedium
                                    ?.copyWith(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: c.pitchGreen,
                                    ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

    if (disableAnim) return content;

    return AnimatedSize(
      duration: const Duration(milliseconds: 190),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: content,
      ),
    );
  }
}

class TopMatchBar extends StatelessWidget {
  const TopMatchBar({
    super.key,
    required this.title,
    required this.formatLabel,
    required this.isLive,
    this.isPaused = false,
    this.isPublicLive = false,
    required this.onBack,
    required this.onOptions,
    required this.onScorecard,
  });

  final String title;
  final String formatLabel;
  final bool isLive;
  final bool isPaused;
  final bool isPublicLive;
  final VoidCallback onBack;
  final VoidCallback onOptions;
  final VoidCallback onScorecard;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 8, 4),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back_rounded, size: 22),
            onPressed: onBack,
          ),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(CreaseRadius.control),
              onTap: onScorecard,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (isLive) ...[
                      const CreaseLiveDot(size: 7),
                      const SizedBox(width: 7),
                    ] else if (isPaused) ...[
                      Icon(
                        Icons.pause_circle_outline_rounded,
                        size: 14,
                        color: c.inkSecondary,
                      ),
                      const SizedBox(width: 6),
                    ],
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(width: 6),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 72),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: c.pillMutedBg,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          formatLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.labelMedium?.copyWith(
                                    fontSize: 10.5,
                                    color: c.inkPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                      ),
                    ),
                    if (isPublicLive) ...[
                      const SizedBox(width: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: c.pitchGreenSoft,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'LIVE',
                          maxLines: 1,
                          style:
                              Theme.of(context).textTheme.labelMedium?.copyWith(
                                    fontSize: 9.5,
                                    color: c.pitchGreen,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.4,
                                  ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Scorecard & charts',
            icon: const Icon(Icons.table_chart_outlined, size: 20),
            onPressed: onScorecard,
          ),
          IconButton(
            tooltip: 'Match options',
            icon: const Icon(Icons.more_horiz_rounded, size: 22),
            onPressed: onOptions,
          ),
        ],
      ),
    );
  }
}

class ChaseOrRateStack extends StatelessWidget {
  const ChaseOrRateStack({
    super.key,
    required this.innings,
    required this.status,
    required this.isTestMatch,
    required this.leadTrailText,
    required this.resultSummary,
    required this.onShare,
  });

  final DerivedInningsState innings;
  final MatchStatus status;
  final bool isTestMatch;
  final String? leadTrailText;
  final String? resultSummary;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    if (status == MatchStatus.completed && resultSummary != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: c.pitchGreenSoft,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              'Final',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: c.pitchGreen,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
            ),
          ),
          const SizedBox(height: 5),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 148),
            child: Text(
              resultSummary!,
              textAlign: TextAlign.right,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        ],
      );
    }

    if (isTestMatch) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            'Innings ${innings.inningsNumber}',
            style: Theme.of(context).textTheme.labelMedium,
          ),
          const SizedBox(height: 3),
          if (leadTrailText != null)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 148),
              child: Text(
                leadTrailText!,
                textAlign: TextAlign.right,
                style: Theme.of(context)
                    .textTheme
                    .bodyLarge
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          const SizedBox(height: 3),
          Text(
            'CRR ${innings.currentRunRate.toStringAsFixed(2)}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      );
    }

    if (innings.target != null && innings.runsNeeded != null) {
      final rrr = innings.requiredRunRate;
      final isCritical =
          (rrr != null && rrr >= 12.0) ||
          (innings.ballsRemaining <= 6 && innings.runsNeeded! > 0);
      final isHighPressure =
          isCritical ||
          (rrr != null && rrr >= 10.0) ||
          innings.ballsRemaining <= 12;
      final accentInk = isCritical
          ? c.wicketRed
          : isHighPressure
              ? c.pitchGreen
              : c.inkPrimary;
      final badgeBg = isCritical
          ? c.wicketRedSoft
          : isHighPressure
              ? c.pitchGreenSoft
              : c.pillMutedBg;
      final badgeBorder = isCritical
          ? c.wicketRed.withValues(alpha: 0.35)
          : isHighPressure
              ? c.pitchGreen.withValues(alpha: 0.30)
              : Colors.transparent;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'Need ',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                TextSpan(
                  text: '${innings.runsNeeded}',
                  style: creaseNumeralStyle(
                    fontSize: isHighPressure ? 21 : 19,
                    fontWeight: FontWeight.w700,
                    color: accentInk,
                  ),
                ),
              ],
            ),
          ),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'off ',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                TextSpan(
                  text: '${innings.ballsRemaining}',
                  style: creaseNumeralStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: isCritical ? c.wicketRed : c.inkPrimary,
                  ),
                ),
                TextSpan(
                  text: innings.ballsRemaining == 1 ? ' ball' : ' balls',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: badgeBorder),
            ),
            child: Text(
              rrr == null ? 'RRR -' : 'RRR ${rrr.toStringAsFixed(1)}',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: accentInk,
                    fontWeight:
                        isHighPressure ? FontWeight.w700 : FontWeight.w600,
                    fontSize: 11.5,
                  ),
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          '1st innings',
          style: Theme.of(context).textTheme.labelMedium,
        ),
        const SizedBox(height: 2),
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              'CRR ',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            Text(
              innings.currentRunRate.toStringAsFixed(2),
              style: creaseNumeralStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: c.inkPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          '${innings.ballsRemaining} ball${innings.ballsRemaining == 1 ? '' : 's'} left',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class OverTimeline extends StatelessWidget {
  const OverTimeline({
    super.key,
    required this.previousOver,
    required this.currentOver,
    required this.recentWicket,
    required this.onBallTap,
    this.hideEmptySlots = false,
    this.playerNamesById = const {},
  });

  final OverSummary? previousOver;
  final OverSummary? currentOver;
  final BallEvent? recentWicket;
  final ValueChanged<BallEvent> onBallTap;
  final bool hideEmptySlots;
  final Map<String, String> playerNamesById;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final currentBalls = currentOver?.balls ?? const <BallEvent>[];
    final legalCount = currentOver?.legalBallsInOver ?? 0;
    final emptySlots = hideEmptySlots ? 0 : (6 - legalCount).clamp(0, 6);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          reverse: true,
          child: Row(
            children: [
              if (previousOver != null) ...[
                Opacity(
                  opacity: 0.72,
                  child: Row(
                    children: [
                      Text(
                        'Ov ${previousOver!.overNumber}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      const SizedBox(width: 6),
                      for (final b in previousOver!.balls.length > 2
                          ? previousOver!.balls
                              .sublist(previousOver!.balls.length - 2)
                          : previousOver!.balls)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: _BallCircle(
                            ball: b,
                            onTap: () => onBallTap(b),
                          ),
                        ),
                    ],
                  ),
                ),
                Container(
                  width: 1,
                  height: 18,
                  margin: const EdgeInsets.only(left: 2, right: 10),
                  color: c.hairline,
                ),
              ],
              if (currentOver != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: c.pillMutedBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Ov ${currentOver!.overNumber}',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: c.inkPrimary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              for (final b in currentBalls)
                Padding(
                  key: ValueKey('ball-${b.id}'),
                  padding: const EdgeInsets.only(right: 7),
                  child: _BallCircle(
                    ball: b,
                    onTap: () => onBallTap(b),
                  ),
                ),
              for (var i = 0; i < emptySlots; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 7),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: c.surfaceGlass.withValues(alpha: 0.5),
                      border: Border.all(color: c.hairline, width: 1),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (recentWicket?.dismissalSummary(playerNamesById) != null) ...[
          const SizedBox(height: 4),
          Tooltip(
            message: recentWicket!.dismissalSummary(playerNamesById)!,
            child: InkWell(
              borderRadius: BorderRadius.circular(CreaseRadius.badge),
              onTap: () => onBallTap(recentWicket!),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: c.wicketRedSoft,
                  borderRadius: BorderRadius.circular(CreaseRadius.badge),
                ),
                child: Text(
                  recentWicket!.dismissalSummary(playerNamesById)!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: c.wicketRed,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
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

class _BallCircle extends StatelessWidget {
  const _BallCircle({required this.ball, required this.onTap});

  final BallEvent ball;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final isBoundary =
        !ball.isWicket && (ball.runsOffBat == 4 || ball.runsOffBat == 6);

    Color bg = c.surfaceGlass;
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

    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final circle = Semantics(
      button: true,
      label: 'Edit delivery ${ball.shortMark}',
      child: CreasePressable(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        scale: 0.9,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: Container(
              width: 34,
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 2),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: bg,
                shape: BoxShape.circle,
                border: Border.all(color: border, width: 1.1),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  ball.shortMark,
                  style: creaseNumeralStyle(
                    fontSize: ball.shortMark.length > 2 ? 10.5 : 14,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (disableAnim) return circle;
    return TweenAnimationBuilder<double>(
      key: ValueKey('pop-${ball.id}'),
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.scale(
          scale: 0.78 + 0.22 * t,
          child: child,
        ),
      ),
      child: circle,
    );
  }
}
