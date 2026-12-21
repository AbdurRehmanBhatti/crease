import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/local_event_store.dart';
import '../../domain/match_insights.dart';
import '../../domain/models.dart';
import '../../domain/tournament_engine.dart';
import '../../theme/crease_theme.dart';
import '../../widgets/crease_ui.dart';
import '../../widgets/glass_surface.dart';
import 'scorecard_screen.dart';

/// Computes a sensible default kickoff time: 2 hours ahead rounded to the
/// next hour if before 6 PM, otherwise tomorrow at 7:00 AM.
DateTime defaultMatchScheduleDateTime([DateTime? now]) {
  final ref = (now ?? DateTime.now()).toLocal();
  if (ref.hour < 18) {
    return DateTime(ref.year, ref.month, ref.day, ref.hour + 2, 0);
  }
  final tomorrow = ref.add(const Duration(days: 1));
  return DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 7, 0);
}

/// Reusable bottom sheet to pick or edit a match's scheduled date, time & venue.
Future<({DateTime scheduledAt, String? venue})?> showEditMatchScheduleSheet(
  BuildContext context, {
  DateTime? initialDateTime,
  String? initialVenue,
  String title = 'Schedule match',
  String? subtitle,
  String confirmLabel = 'Save schedule',
}) async {
  DateTime picked = initialDateTime?.toLocal() ?? defaultMatchScheduleDateTime();
  final venueCtrl = TextEditingController(text: initialVenue?.trim() ?? '');

  final confirmed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final c = ctx.crease;
      return StatefulBuilder(
        builder: (ctx, setModalState) {
          Future<void> pickDate() async {
            final now = DateTime.now();
            final initial = picked.isBefore(now.subtract(const Duration(days: 1)))
                ? now
                : picked;
            final date = await showDatePicker(
              context: ctx,
              initialDate: initial,
              firstDate: DateTime(now.year, now.month, now.day),
              lastDate: now.add(const Duration(days: 365 * 2)),
            );
            if (date == null) return;
            setModalState(() {
              picked = DateTime(
                date.year,
                date.month,
                date.day,
                picked.hour,
                picked.minute,
              );
            });
          }

          Future<void> pickTime() async {
            final tod = await showTimePicker(
              context: ctx,
              initialTime: TimeOfDay.fromDateTime(picked),
            );
            if (tod == null) return;
            setModalState(() {
              picked = DateTime(
                picked.year,
                picked.month,
                picked.day,
                tod.hour,
                tod.minute,
              );
            });
          }

          final dateText =
              '${picked.day} ${_monthShort(picked.month)} ${picked.year}';
          final timeText = MatchConfig.formatTime12h(picked);

          return GlassSurface(
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(CreaseRadius.sheet),
            ),
            fillColor: c.surfaceSheet,
            padding: EdgeInsets.fromLTRB(
              20,
              14,
              20,
              20 + MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CreaseSheetHeader(
                    title: title,
                    subtitle: subtitle ??
                        'Pick kickoff date, time, and ground. You can reschedule anytime before play starts.',
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _SchedulePickerTile(
                          label: 'Match date',
                          value: dateText,
                          icon: Icons.calendar_today_rounded,
                          onTap: pickDate,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _SchedulePickerTile(
                          label: 'Start time',
                          value: timeText,
                          icon: Icons.schedule_rounded,
                          onTap: pickTime,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: venueCtrl,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      labelText: 'Venue / Ground (optional)',
                      hintText: 'e.g. Bahria Town Phase 7',
                      prefixIcon: Icon(Icons.location_on_outlined, size: 20),
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: Text(confirmLabel),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );

  final venueClean = venueCtrl.text.trim();
  Future<void>.delayed(const Duration(milliseconds: 500), venueCtrl.dispose);
  if (confirmed != true) return null;
  return (
    scheduledAt: picked,
    venue: venueClean.isEmpty ? null : venueClean,
  );
}

/// Fast 2-tap Toss & Batting-First sheet shown when transitioning a scheduled
/// match into live scoring.
Future<
    ({
      MatchSide battingFirstSide,
      MatchSide? tossWinnerSide,
      TossDecision? tossDecision,
    })?> showStartScheduledMatchSheet(
  BuildContext context, {
  required MatchConfig config,
  Map<String, String> teamLogosById = const {},
}) async {
  MatchSide battingFirst = config.battingFirstSide;
  MatchSide? tossWinner = config.tossWinnerSide;

  final confirmed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final c = ctx.crease;
      return StatefulBuilder(
        builder: (ctx, setModalState) {
          return GlassSurface(
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(CreaseRadius.sheet),
            ),
            fillColor: c.surfaceSheet,
            padding: EdgeInsets.fromLTRB(
              20,
              14,
              20,
              20 + MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CreaseSheetHeader(
                    title: 'Start match',
                    subtitle:
                        'Confirm who bats first and (optionally) the toss winner. The shared link will switch live automatically.',
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: c.surfaceKey,
                      borderRadius: BorderRadius.circular(CreaseRadius.control),
                      border: Border.all(color: c.hairlineSubtle),
                    ),
                    child: Row(
                      children: [
                        CreaseTeamBadge(
                          name: config.teamA,
                          teamId: config.teamAId,
                          avatarUrl: config.teamAId != null
                              ? teamLogosById[config.teamAId!]
                              : null,
                          size: 30,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            config.teamA,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(ctx).textTheme.titleSmall,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Text(
                            'v',
                            style: Theme.of(ctx).textTheme.labelMedium,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            config.teamB,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.end,
                            style: Theme.of(ctx).textTheme.titleSmall,
                          ),
                        ),
                        const SizedBox(width: 8),
                        CreaseTeamBadge(
                          name: config.teamB,
                          teamId: config.teamBId,
                          avatarUrl: config.teamBId != null
                              ? teamLogosById[config.teamBId!]
                              : null,
                          size: 30,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Batting first',
                    style: Theme.of(ctx).textTheme.labelMedium,
                  ),
                  const SizedBox(height: 8),
                  CreaseSegmentedControl<MatchSide>(
                    selected: battingFirst,
                    onChanged: (v) => setModalState(() => battingFirst = v),
                    items: [
                      (value: MatchSide.a, label: config.teamA, icon: null),
                      (value: MatchSide.b, label: config.teamB, icon: null),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Text(
                        'Toss winner (optional)',
                        style: Theme.of(ctx).textTheme.labelMedium,
                      ),
                      const Spacer(),
                      if (tossWinner != null)
                        Text(
                          tossWinner == battingFirst
                              ? 'Chose to bat'
                              : 'Chose to bowl',
                          style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                                color: c.pitchGreen,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (final side in const [MatchSide.a, MatchSide.b]) ...[
                        Expanded(
                          child: ChoiceChip(
                            label: Center(
                              child: Text(
                                config.teamNameForSide(side),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            selected: tossWinner == side,
                            selectedColor: c.pitchGreen,
                            showCheckmark: false,
                            labelStyle: TextStyle(
                              color: tossWinner == side
                                  ? c.onPitchGreen
                                  : c.inkPrimary,
                              fontWeight: tossWinner == side
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                            side: BorderSide(
                              color: tossWinner == side
                                  ? c.pitchGreen
                                  : c.hairline,
                            ),
                            onSelected: (_) => setModalState(() {
                              tossWinner = tossWinner == side ? null : side;
                            }),
                          ),
                        ),
                        if (side == MatchSide.a) const SizedBox(width: 8),
                      ],
                    ],
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: () => Navigator.pop(ctx, true),
                    icon: const Icon(Icons.play_arrow_rounded, size: 20),
                    label: Text('Start ${config.formatLabel}'),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );

  if (confirmed != true) return null;
  final decision = tossWinner == null
      ? null
      : (tossWinner == battingFirst ? TossDecision.bat : TossDecision.bowl);
  return (
    battingFirstSide: battingFirst,
    tossWinnerSide: tossWinner,
    tossDecision: decision,
  );
}

/// Full Pre-Match Centre rendered inside `ScorecardScreen` whenever
/// `state.status == MatchStatus.scheduled`.
class PreMatchCentreView extends StatefulWidget {
  const PreMatchCentreView({
    super.key,
    required this.state,
    required this.isLocalOwner,
    this.isTeamAOwned = false,
    this.isTeamBOwned = false,
    this.canEditTeamA,
    this.canEditTeamB,
    required this.teamLogosById,
    required this.playerMetaById,
    this.tournamentName,
    this.headToHead,
    required this.onShareSchedule,
    this.onStartMatch,
    this.onEditSchedule,
    this.onAddPlayerToSide,
    this.onRemovePlayerFromSide,
    this.onToggleVisibility,
    this.onDeleteMatch,
  });

  final DerivedMatchState state;
  final bool isLocalOwner;
  final bool isTeamAOwned;
  final bool isTeamBOwned;
  final bool? canEditTeamA;
  final bool? canEditTeamB;
  final Map<String, String> teamLogosById;
  final Map<String, ({String role, String? designation})> playerMetaById;
  final String? tournamentName;
  final HeadToHeadSummary? headToHead;
  final VoidCallback onShareSchedule;
  final VoidCallback? onStartMatch;
  final VoidCallback? onEditSchedule;
  final Future<void> Function(MatchSide side)? onAddPlayerToSide;
  final Future<void> Function(MatchSide side, String playerId)?
      onRemovePlayerFromSide;
  final VoidCallback? onToggleVisibility;
  final VoidCallback? onDeleteMatch;

  @override
  State<PreMatchCentreView> createState() => _PreMatchCentreViewState();
}

class _PreMatchCentreViewState extends State<PreMatchCentreView> {
  MatchSide _squadSide = MatchSide.a;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final cfg = widget.state.config;
    final logoA = cfg.teamAId != null ? widget.teamLogosById[cfg.teamAId!] : null;
    final logoB = cfg.teamBId != null ? widget.teamLogosById[cfg.teamBId!] : null;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: c.ground,
        appBar: AppBar(
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Match Center'),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: c.pitchGreenSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Upcoming',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: c.pitchGreen,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            if (widget.isLocalOwner)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: CreaseMenuButton<String>(
                  tooltip: 'Schedule options',
                  sheetTitle: cfg.title,
                  onSelected: (v) {
                    if (v == 'edit') widget.onEditSchedule?.call();
                    if (v == 'visibility') widget.onToggleVisibility?.call();
                    if (v == 'delete') widget.onDeleteMatch?.call();
                  },
                  items: [
                    const CreaseMenuItem(
                      value: 'edit',
                      label: 'Edit date, time & venue',
                      subtitle: 'Reschedule kickoff or ground',
                      icon: Icons.edit_calendar_rounded,
                    ),
                    if (widget.onToggleVisibility != null && !cfg.isDemo)
                      CreaseMenuItem(
                        value: 'visibility',
                        label: cfg.isPublicLive
                            ? 'Make unlisted (link only)'
                            : 'Show on Live tab (Upcoming)',
                        subtitle: cfg.isPublicLive
                            ? 'Currently visible to everyone in Live tab'
                            : 'Let nearby players discover this fixture',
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
              ),
          ],
          bottom: TabBar(
            labelColor: c.inkPrimary,
            indicatorColor: c.pitchGreen,
            indicatorWeight: 2.5,
            unselectedLabelColor: c.inkSecondary,
            dividerColor: c.hairlineSubtle,
            labelStyle: Theme.of(context).textTheme.titleSmall,
            labelPadding: const EdgeInsets.symmetric(horizontal: 6),
            tabs: const [
              Tab(text: 'Summary'),
              Tab(text: 'Squads'),
              Tab(text: 'Head to Head'),
            ],
          ),
        ),
        body: SafeArea(
          top: false,
          child: TabBarView(
            children: [
              // 1. Summary tab: Countdown Hero + Match Info
              ListView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
                children: [
                  _CountdownHeroCard(
                    config: cfg,
                    logoA: logoA,
                    logoB: logoB,
                    tournamentName: widget.tournamentName,
                    isLocalOwner: widget.isLocalOwner,
                    onStartMatch: widget.onStartMatch,
                    onShareSchedule: widget.onShareSchedule,
                    onEditSchedule: widget.onEditSchedule,
                  ),
                  const SizedBox(height: 14),
                  _PreMatchSummarySection(
                    config: cfg,
                    tournamentName: widget.tournamentName,
                    isLocalOwner: widget.isLocalOwner,
                    onEditSchedule: widget.onEditSchedule,
                  ),
                ],
              ),

              // 2. Squads tab: full screen
              ListView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
                children: [
                  _PreMatchSquadsSection(
                    state: widget.state,
                    selectedSide: _squadSide,
                    onSelectSide: (s) => setState(() => _squadSide = s),
                    playerMetaById: widget.playerMetaById,
                    canEditSide: _squadSide == MatchSide.a
                        ? (widget.canEditTeamA ??
                            (widget.isTeamAOwned ||
                                (widget.isLocalOwner && !widget.isTeamBOwned)))
                        : (widget.canEditTeamB ??
                            (widget.isTeamBOwned ||
                                (widget.isLocalOwner &&
                                    (cfg.teamBId == null ||
                                        cfg.teamBId!.isEmpty)))),
                    onAddPlayer: widget.onAddPlayerToSide,
                    onRemovePlayer: widget.onRemovePlayerFromSide,
                  ),
                ],
              ),

              // 3. Head to Head tab: full screen
              ListView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
                children: [
                  _PreMatchHeadToHeadSection(
                    summary: widget.headToHead,
                    teamA: cfg.teamA,
                    teamB: cfg.teamB,
                    teamAId: cfg.teamAId,
                    teamBId: cfg.teamBId,
                    logoA: logoA,
                    logoB: logoB,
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

class _CountdownHeroCard extends StatelessWidget {
  const _CountdownHeroCard({
    required this.config,
    this.logoA,
    this.logoB,
    this.tournamentName,
    required this.isLocalOwner,
    this.onStartMatch,
    required this.onShareSchedule,
    this.onEditSchedule,
  });

  final MatchConfig config;
  final String? logoA;
  final String? logoB;
  final String? tournamentName;
  final bool isLocalOwner;
  final VoidCallback? onStartMatch;
  final VoidCallback onShareSchedule;
  final VoidCallback? onEditSchedule;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final scheduledAt = config.scheduledAt;

    final stageLabel = _stageLabel(config, tournamentName);

    return GlassSurface(
      fillColor: c.heroSurface,
      borderColor: c.heroHairline,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      child: Column(
        children: [
          // Top metadata pill row
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: c.heroSurfaceElevated,
                  borderRadius: BorderRadius.circular(CreaseRadius.badge),
                  border: Border.all(color: c.heroHairline),
                ),
                child: Text(
                  stageLabel,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: c.heroInkPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              const Spacer(),
              Text(
                '# ${config.shortCode}',
                style: creaseNumeralStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: c.heroInkSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Team badges + names
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  children: [
                    CreaseTeamBadge(
                      name: config.teamA,
                      teamId: config.teamAId,
                      avatarUrl: logoA,
                      size: 56,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      config.teamA,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            color: c.heroInkPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: c.heroSurfaceElevated,
                    shape: BoxShape.circle,
                    border: Border.all(color: c.heroHairline),
                  ),
                  child: Text(
                    'VS',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: c.heroInkSecondary,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  children: [
                    CreaseTeamBadge(
                      name: config.teamB,
                      teamId: config.teamBId,
                      avatarUrl: logoB,
                      size: 56,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      config.teamB,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            color: c.heroInkPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),
          Divider(height: 1, color: c.heroHairline),
          const SizedBox(height: 16),

          // Countdown block (isolated 1s timer so parent scaffold never rebuilds)
          if (scheduledAt != null) ...[
            _MatchCountdownBlock(
              scheduledAt: scheduledAt,
              isLocalOwner: isLocalOwner,
            ),
            const SizedBox(height: 16),
            Text(
              MatchConfig.formatScheduledFull(scheduledAt),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: c.heroInkPrimary,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            if (config.venue != null && config.venue!.trim().isNotEmpty) ...[
              const SizedBox(height: 5),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    size: 15,
                    color: c.heroInkSecondary,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      config.venue!.trim(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: c.heroInkSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                    ),
                  ),
                ],
              ),
            ],
          ],

          const SizedBox(height: 18),

          // Primary CTA(s)
          if (isLocalOwner && onStartMatch != null) ...[
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: c.heroAccentGreen,
                  foregroundColor: c.onPitchGreen,
                ),
                onPressed: onStartMatch,
                icon: const Icon(Icons.play_arrow_rounded, size: 20),
                label: const Text('Start match'),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: c.heroInkPrimary,
                  backgroundColor: c.heroSurfaceElevated,
                  side: BorderSide(color: c.heroHairline),
                ),
                onPressed: onShareSchedule,
                icon: const Icon(Icons.share_rounded, size: 17),
                label: const Text('Share schedule'),
              ),
            ),
          ] else
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: c.heroInkPrimary,
                  backgroundColor: c.heroSurfaceElevated,
                  side: BorderSide(color: c.heroHairline),
                ),
                onPressed: onShareSchedule,
                icon: const Icon(Icons.share_rounded, size: 18),
                label: const Text('Share match schedule'),
              ),
            ),
        ],
      ),
    );
  }
}

class _MatchCountdownBlock extends StatefulWidget {
  const _MatchCountdownBlock({
    required this.scheduledAt,
    required this.isLocalOwner,
  });

  final DateTime scheduledAt;
  final bool isLocalOwner;

  @override
  State<_MatchCountdownBlock> createState() => _MatchCountdownBlockState();
}

class _MatchCountdownBlockState extends State<_MatchCountdownBlock> {
  Timer? _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _syncTimer();
  }

  @override
  void didUpdateWidget(covariant _MatchCountdownBlock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scheduledAt != widget.scheduledAt) {
      _now = DateTime.now();
      _syncTimer();
    }
  }

  void _syncTimer() {
    _timer?.cancel();
    _timer = null;
    if (!widget.scheduledAt.isAfter(_now)) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final next = DateTime.now();
      setState(() => _now = next);
      if (!widget.scheduledAt.isAfter(next)) {
        _timer?.cancel();
        _timer = null;
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final remaining = widget.scheduledAt.difference(_now);
    final isPast = remaining.isNegative;
    final days = isPast ? 0 : remaining.inDays;
    final hours = isPast ? 0 : remaining.inHours % 24;
    final minutes = isPast ? 0 : remaining.inMinutes % 60;
    final seconds = isPast ? 0 : remaining.inSeconds % 60;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          isPast ? 'Kickoff time reached' : 'Match begins in',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: isPast ? c.heroAccentGreen : c.heroInkSecondary,
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 12),
        if (isPast)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: c.heroAccentGreen.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(CreaseRadius.control),
              border: Border.all(
                color: c.heroAccentGreen.withValues(alpha: 0.4),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.sports_cricket_rounded,
                  size: 16,
                  color: c.heroAccentGreen,
                ),
                const SizedBox(width: 8),
                Text(
                  widget.isLocalOwner
                      ? 'Ready for toss & first ball'
                      : 'Waiting for toss & first ball',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: c.heroAccentGreen,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ],
            ),
          )
        else
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _CountdownPill(value: days, label: 'DAYS'),
              const SizedBox(width: 10),
              _CountdownPill(value: hours, label: 'HRS'),
              const SizedBox(width: 10),
              _CountdownPill(value: minutes, label: 'MIN'),
              const SizedBox(width: 10),
              _CountdownPill(value: seconds, label: 'SEC'),
            ],
          ),
      ],
    );
  }
}

class _CountdownPill extends StatelessWidget {
  const _CountdownPill({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final formatted = value.toString().padLeft(2, '0');
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 62,
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: c.heroSurfaceElevated,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: c.heroHairline),
          ),
          child: Text(
            formatted,
            style: creaseNumeralStyle(
              fontSize: 27,
              fontWeight: FontWeight.w700,
              color: c.heroInkPrimary,
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontSize: 10,
                letterSpacing: 0.8,
                color: c.heroInkSecondary,
                fontWeight: FontWeight.w700,
              ),
        ),
      ],
    );
  }
}

class _PreMatchSummarySection extends StatelessWidget {
  const _PreMatchSummarySection({
    required this.config,
    this.tournamentName,
    required this.isLocalOwner,
    this.onEditSchedule,
  });

  final MatchConfig config;
  final String? tournamentName;
  final bool isLocalOwner;
  final VoidCallback? onEditSchedule;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final rows = <(String, String)>[
      (
        'Format',
        config.isTestMatch
            ? 'Test Match (Unlimited overs)'
            : '${config.oversLimit} Overs · ${config.formatLabel}',
      ),
      ('Squad size', '${config.playersPerSide} players per side'),
      if (config.maxOversPerBowler != null)
        (
          'Bowler limit',
          'Max ${config.maxOversPerBowler} over${config.maxOversPerBowler == 1 ? '' : 's'} per bowler',
        ),
      if (config.lastManStands) ('Special rule', 'Last Man Stands enabled'),
      if (config.venue != null && config.venue!.trim().isNotEmpty)
        ('Venue', config.venue!.trim()),
      if (tournamentName != null && tournamentName!.trim().isNotEmpty)
        (
          'Tournament',
          config.tournamentStage != null
              ? '${tournamentName!.trim()} · ${MatchStage.fromName(config.tournamentStage).label}'
              : tournamentName!.trim(),
        ),
      (
        'Visibility',
        config.isPublicLive
            ? 'Public (listed on Live tab)'
            : 'Unlisted (share link only)',
      ),
    ];

    return GlassSurface(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Match info',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 16, color: c.hairlineSubtle),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 112,
                  child: Text(
                    rows[i].$1,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: c.inkSecondary,
                        ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    rows[i].$2,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: c.inkPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _PreMatchSquadsSection extends StatelessWidget {
  const _PreMatchSquadsSection({
    required this.state,
    required this.selectedSide,
    required this.onSelectSide,
    required this.playerMetaById,
    required this.canEditSide,
    this.onAddPlayer,
    this.onRemovePlayer,
  });

  final DerivedMatchState state;
  final MatchSide selectedSide;
  final ValueChanged<MatchSide> onSelectSide;
  final Map<String, ({String role, String? designation})> playerMetaById;
  final bool canEditSide;
  final Future<void> Function(MatchSide side)? onAddPlayer;
  final Future<void> Function(MatchSide side, String playerId)? onRemovePlayer;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final cfg = state.config;
    final dir = LocalEventStore.instance.directory;
    final rosterIds = cfg.rosterIdsForSide(selectedSide);

    final players = <({String id, String name, String role, String? desig})>[];
    for (final pid in rosterIds) {
      final name = state.resolvedPlayerNames[pid] ??
          cfg.resolvePlayerName(pid, dir.playerNamesById);
      if (name.trim().isEmpty || isPlaceholderPlayerName(name)) continue;
      final localProfile = dir.playersById[pid];
      final remoteMeta = playerMetaById[pid];
      players.add((
        id: pid,
        name: name.trim(),
        role: localProfile?.role ?? remoteMeta?.role ?? '',
        desig: localProfile?.designation ?? remoteMeta?.designation,
      ));
    }

    return GlassSurface(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CreaseSegmentedControl<MatchSide>(
            selected: selectedSide,
            onChanged: onSelectSide,
            items: [
              (value: MatchSide.a, label: cfg.teamA, icon: null),
              (value: MatchSide.b, label: cfg.teamB, icon: null),
            ],
          ),
          const SizedBox(height: 14),
          if (players.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Column(
                children: [
                  Icon(
                    Icons.groups_outlined,
                    size: 28,
                    color: c.inkSecondary,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    canEditSide
                        ? 'Squad not listed yet'
                        : 'No squad selected yet',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    canEditSide
                        ? 'Pick players from your team roster before kickoff.'
                        : 'Missing players can still be added once the match begins.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            )
          else
            for (var i = 0; i < players.length; i++) ...[
              if (i > 0) Divider(height: 14, color: c.hairlineSubtle),
              Row(
                children: [
                  SizedBox(
                    width: 24,
                    child: Text(
                      '${i + 1}',
                      style: creaseNumeralStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: c.inkSecondary,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                players[i].name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                                      color: c.inkPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                            ),
                            if (players[i].desig != null &&
                                players[i].desig!.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: c.pitchGreenSoft,
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Text(
                                  players[i].desig!,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: c.pitchGreen,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (players[i].role.isNotEmpty)
                          Text(
                            players[i].role,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                  if (canEditSide && onRemovePlayer != null)
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Remove from match lineup',
                      icon: Icon(
                        Icons.close_rounded,
                        size: 16,
                        color: c.inkSecondary,
                      ),
                      onPressed: () =>
                          onRemovePlayer!(selectedSide, players[i].id),
                    ),
                ],
              ),
            ],
          if (canEditSide && onAddPlayer != null) ...[
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: () => onAddPlayer!(selectedSide),
              icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
              label: Text('Add player to ${cfg.teamNameForSide(selectedSide)}'),
            ),
          ] else if (players.isNotEmpty) ...[
            const SizedBox(height: 14),
            Divider(height: 1, color: c.hairlineSubtle),
            const SizedBox(height: 12),
            Text(
              'Only ${cfg.teamNameForSide(selectedSide)}\'s owner can update this squad before the match.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 11.5,
                    color: c.inkSecondary,
                  ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PreMatchHeadToHeadSection extends StatelessWidget {
  const _PreMatchHeadToHeadSection({
    required this.summary,
    required this.teamA,
    required this.teamB,
    this.teamAId,
    this.teamBId,
    this.logoA,
    this.logoB,
  });

  final HeadToHeadSummary? summary;
  final String teamA;
  final String teamB;
  final String? teamAId;
  final String? teamBId;
  final String? logoA;
  final String? logoB;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final h2h = summary;

    if (h2h == null || h2h.isEmpty) {
      return GlassSurface(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
        child: Column(
          children: [
            Icon(
              Icons.compare_arrows_rounded,
              size: 30,
              color: c.inkSecondary,
            ),
            const SizedBox(height: 10),
            Text(
              'First meeting on Crease',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(
              'No completed matches recorded between $teamA and $teamB yet.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      );
    }

    final total = h2h.totalPlayed;
    final aFlex = h2h.teamAWins;
    final tieFlex = h2h.tiesOrNoResult;
    final bFlex = h2h.teamBWins;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassSurface(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Text(
                '$total previous meeting${total == 1 ? '' : 's'}',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: c.inkSecondary,
                    ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        CreaseTeamBadge(
                          name: teamA,
                          teamId: teamAId,
                          avatarUrl: logoA,
                          size: 34,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${h2h.teamAWins}',
                          style: creaseNumeralStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w700,
                            color: c.pitchGreen,
                          ),
                        ),
                        Text(
                          teamA,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (h2h.tiesOrNoResult > 0)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Column(
                        children: [
                          Text(
                            '${h2h.tiesOrNoResult}',
                            style: creaseNumeralStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: c.inkSecondary,
                            ),
                          ),
                          Text(
                            'Tie / NR',
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ),
                  Expanded(
                    child: Column(
                      children: [
                        CreaseTeamBadge(
                          name: teamB,
                          teamId: teamBId,
                          avatarUrl: logoB,
                          size: 34,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${h2h.teamBWins}',
                          style: creaseNumeralStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w700,
                            color: c.chartSecondary,
                          ),
                        ),
                        Text(
                          teamB,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: SizedBox(
                  height: 8,
                  child: Row(
                    children: [
                      if (aFlex > 0)
                        Expanded(
                          flex: aFlex,
                          child: Container(color: c.pitchGreen),
                        ),
                      if (tieFlex > 0)
                        Expanded(
                          flex: tieFlex,
                          child: Container(color: c.hairline),
                        ),
                      if (bFlex > 0)
                        Expanded(
                          flex: bFlex,
                          child: Container(color: c.chartSecondary),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        GlassSurface(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Recent meetings',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < h2h.recentMeetings.length; i++) ...[
                if (i > 0) Divider(height: 12, color: c.hairlineSubtle),
                _MeetingRow(meeting: h2h.recentMeetings[i]),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _MeetingRow extends StatelessWidget {
  const _MeetingRow({required this.meeting});

  final HeadToHeadMeeting meeting;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final m = meeting.match;
    final inn1 = m.innings1;
    final inn2 = m.innings2;
    final date = m.config.createdAt.toLocal();
    final dateLabel = '${date.day} ${_monthShort(date.month)} ${date.year}';

    return CreasePressable(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => ScorecardScreen(matchId: m.config.id)),
      ),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '${m.config.formatLabel} · $dateLabel',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: c.inkSecondary,
                      ),
                ),
                const Spacer(),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: c.inkSecondary,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${inn1.battingTeam} ${inn1.scoreText} (${inn1.oversText})'
              '${inn2 != null ? '  ·  ${inn2.battingTeam} ${inn2.scoreText} (${inn2.oversText})' : ''}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            if (m.resultSummary != null) ...[
              const SizedBox(height: 2),
              Text(
                m.resultSummary!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: c.pitchGreen,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SchedulePickerTile extends StatelessWidget {
  const _SchedulePickerTile({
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
          color: c.surfaceKey,
          borderRadius: BorderRadius.circular(CreaseRadius.control),
          border: Border.all(color: c.hairline),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: c.pitchGreen),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontSize: 10.5,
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

String _stageLabel(MatchConfig cfg, String? tournamentName) {
  if (cfg.tournamentStage != null && cfg.tournamentStage!.isNotEmpty) {
    final stage = MatchStage.fromName(cfg.tournamentStage);
    if (tournamentName != null && tournamentName.trim().isNotEmpty) {
      return '${tournamentName.trim()} · ${stage.label}';
    }
    return stage.label;
  }
  return cfg.isTestMatch ? 'Test Match' : '${cfg.formatLabel} · Open Match';
}

String _monthShort(int month) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return months[(month - 1).clamp(0, 11)];
}
