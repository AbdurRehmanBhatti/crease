import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/local_event_store.dart';
import '../../domain/cricket_engine.dart';
import '../../domain/match_insights.dart';
import '../../domain/match_summary.dart';
import '../../domain/models.dart';
import '../../theme/crease_theme.dart';
import '../../widgets/crease_ui.dart';
import '../../widgets/glass_surface.dart';
import '../auth/auth_sheet.dart';
import '../scoring/scoring_screen.dart';
import '../scoring/sheets/scoring_action_sheets.dart';
import 'match_schedule_poster.dart';
import 'match_summary_poster.dart';
import 'pre_match_view.dart';
import 'widgets/scorecard_charts_tab.dart';
import 'widgets/scorecard_innings_tab.dart';
import 'widgets/scorecard_overs_tab.dart';
import 'widgets/scorecard_overview_tab.dart';

/// 4-tab Daylight Glass Match Center: Overview · Scorecard · Charts · Overs.
/// Works seamlessly for both local matches and shared remote matches (with live updates).
class ScorecardScreen extends StatefulWidget {
  const ScorecardScreen({super.key, required this.matchId});

  final String matchId;

  @override
  State<ScorecardScreen> createState() => _ScorecardScreenState();
}

class _ScorecardScreenState extends State<ScorecardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  DerivedMatchState? _state;
  MatchConfig? _remoteConfig;
  List<BallEvent> _remoteEvents = [];
  Map<String, String> _remotePlayerNames = const {};
  Map<String, String> _remoteTeamNames = const {};
  Map<String, String> _remoteTeamLogos = const {};
  Map<String, ({String role, String? designation})> _remotePlayerMeta =
      const {};
  String? _tournamentName;
  HeadToHeadSummary? _headToHead;
  bool _isTeamAOwned = false;
  bool _isTeamBOwned = false;
  bool _loading = true;
  bool _isRemoteLive = false;
  int _selectedInnings = 1;
  bool _userPickedInnings = false;
  bool _chartScrubbing = false;
  RealtimeChannel? _realtimeChannel;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    final channel = _realtimeChannel;
    if (channel != null) {
      try {
        Supabase.instance.client.removeChannel(channel);
      } catch (_) {}
    }
    super.dispose();
  }

  Future<void> _loadPreMatchExtras(MatchConfig cfg) async {
    final store = LocalEventStore.instance;
    String? tName;
    if (cfg.tournamentId != null && cfg.tournamentId!.isNotEmpty) {
      final t = await store.getTournament(cfg.tournamentId!);
      tName = t?.name;
    }
    final allDerived = await store.getAllDerivedMatchesBatched();
    final derivedAll = allDerived
        .where(
          (m) =>
              m.config.id != cfg.id &&
              !m.config.isDemo &&
              !m.config.isScheduled,
        )
        .toList();
    final h2h = MatchInsights.headToHead(cfg, derivedAll);
    final teamAOwned = cfg.teamAId != null &&
        cfg.teamAId!.isNotEmpty &&
        (await store.getTeam(cfg.teamAId!))?.isOwner == true;
    final teamBOwned = cfg.teamBId != null &&
        cfg.teamBId!.isNotEmpty &&
        (await store.getTeam(cfg.teamBId!))?.isOwner == true;
    if (!mounted) return;
    setState(() {
      _tournamentName = tName;
      _headToHead = h2h;
      _isTeamAOwned = teamAOwned;
      _isTeamBOwned = teamBOwned;
    });
  }

  Future<void> _load() async {
    final store = LocalEventStore.instance;
    await store.ensureMatchBallsHydrated(widget.matchId);
    final localConfig = await store.getMatch(widget.matchId);
    if (localConfig != null) {
      await store.refreshDirectory();
      final events = await store.getBallEvents(widget.matchId);
      if (!mounted) return;
      final derived = store.deriveMatch(localConfig, events);
      setState(() {
        _state = derived;
        _isRemoteLive = false;
        if (!_userPickedInnings) {
          _selectedInnings = derived.activeInningsNumber;
        }
        _loading = false;
      });
      if (derived.status == MatchStatus.scheduled) {
        _loadPreMatchExtras(localConfig);
        if (store.isSignedInAccount) {
          _subscribeRemoteUpdates();
        }
      }
      return;
    }

    // Not stored locally (e.g. opened via shared deep link) — fetch from cloud & watch live.
    final remote = await store.fetchRemoteMatch(widget.matchId);
    if (!mounted) return;
    if (remote == null) {
      setState(() {
        _state = null;
        _loading = false;
      });
      return;
    }
    _remoteConfig = remote.config;
    _remoteEvents = List<BallEvent>.from(remote.events);
    _remotePlayerNames = remote.playerNamesById;
    _remoteTeamNames = remote.teamNamesById;
    _remoteTeamLogos = remote.teamLogosById;
    _remotePlayerMeta = remote.playerMetaById;
    final derived = CricketEngine.derive(
      remote.config,
      _remoteEvents,
      playerNamesById: _remotePlayerNames,
      teamNamesById: _remoteTeamNames,
    );
    setState(() {
      _state = derived;
      _isRemoteLive = true;
      if (!_userPickedInnings) {
        _selectedInnings = derived.activeInningsNumber;
      }
      _loading = false;
    });
    if (derived.status == MatchStatus.scheduled) {
      _loadPreMatchExtras(remote.config);
    }
    _subscribeRemoteUpdates();
  }

  void _subscribeRemoteUpdates() {
    if (_realtimeChannel != null) return;
    try {
      final client = Supabase.instance.client;
      _realtimeChannel = client
          .channel('scorecard-${widget.matchId}')
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'ball_events',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'match_id',
              value: widget.matchId,
            ),
            callback: _onRemoteBallInserted,
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'ball_events',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'match_id',
              value: widget.matchId,
            ),
            callback: (_) => _refreshRemote(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.delete,
            schema: 'public',
            table: 'ball_events',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'match_id',
              value: widget.matchId,
            ),
            callback: (_) => _refreshRemote(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'matches',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'id',
              value: widget.matchId,
            ),
            callback: (_) => _refreshRemote(),
          )
          .subscribe();
    } catch (_) {}
  }

  void _onRemoteBallInserted(PostgresChangePayload payload) {
    final cfg = _remoteConfig;
    if (cfg == null || !mounted) {
      _refreshRemote();
      return;
    }
    try {
      final incoming = BallEvent.fromMap(
        Map<String, Object?>.from(payload.newRecord),
      ).copyWith(synced: true);

      // If the ball references a newly added mid-match player we don't know
      // yet, fall back to a full bundle fetch so names stay resolved.
      final neededIds = [
        incoming.strikerId,
        incoming.nonStrikerId,
        incoming.bowlerId,
        if (incoming.dismissedBatterId != null) incoming.dismissedBatterId!,
        if (incoming.fielderId != null) incoming.fielderId!,
        if (incoming.nextBatterId != null) incoming.nextBatterId!,
      ];
      final hasUnknownPlayer = neededIds.any(
        (id) =>
            id.isNotEmpty &&
            !_remotePlayerNames.containsKey(id) &&
            !cfg.adHocPlayers.containsKey(id),
      );
      if (hasUnknownPlayer) {
        _refreshRemote();
        return;
      }

      final next = List<BallEvent>.from(_remoteEvents);
      final idx = next.indexWhere((e) => e.id == incoming.id);
      if (idx >= 0) {
        next[idx] = incoming;
      } else {
        next.add(incoming);
      }
      next.sort((a, b) {
        final innCmp = a.inningsNumber.compareTo(b.inningsNumber);
        return innCmp != 0
            ? innCmp
            : a.sequenceNumber.compareTo(b.sequenceNumber);
      });
      _remoteEvents = next;

      final derived = CricketEngine.derive(
        cfg,
        next,
        playerNamesById: _remotePlayerNames,
        teamNamesById: _remoteTeamNames,
      );
      setState(() {
        _state = derived;
        if (!_userPickedInnings) {
          _selectedInnings = derived.activeInningsNumber;
        }
      });
    } catch (_) {
      _refreshRemote();
    }
  }

  Future<void> _refreshRemote() async {
    if (!_isRemoteLive) {
      await LocalEventStore.instance.pullRemoteMatchToLocal(widget.matchId);
      if (!mounted) return;
      await _load();
      return;
    }
    final remote =
        await LocalEventStore.instance.fetchRemoteMatch(widget.matchId);
    if (!mounted || remote == null) return;
    _remoteConfig = remote.config;
    _remoteEvents = List<BallEvent>.from(remote.events);
    _remotePlayerNames = remote.playerNamesById;
    _remoteTeamNames = remote.teamNamesById;
    _remoteTeamLogos = remote.teamLogosById;
    _remotePlayerMeta = remote.playerMetaById;
    final derived = CricketEngine.derive(
      remote.config,
      _remoteEvents,
      playerNamesById: _remotePlayerNames,
      teamNamesById: _remoteTeamNames,
    );
    setState(() {
      _state = derived;
      if (!_userPickedInnings) {
        _selectedInnings = derived.activeInningsNumber;
      }
    });
  }

  Future<void> _shareFullScorecard(DerivedMatchState state) async {
    await MatchSummaryPoster.shareMatch(state);
  }

  Future<void> _shareMatchSchedule(DerivedMatchState state) async {
    final cfg = state.config;
    final logos = _isRemoteLive
        ? _remoteTeamLogos
        : LocalEventStore.instance.directory.teamLogosById;
    await MatchSchedulePoster.shareSchedule(
      cfg,
      teamALogoUrl: cfg.teamAId != null ? logos[cfg.teamAId!] : null,
      teamBLogoUrl: cfg.teamBId != null ? logos[cfg.teamBId!] : null,
      tournamentName: _tournamentName,
    );
  }

  Future<void> _startScheduledMatch(DerivedMatchState state) async {
    final logos = LocalEventStore.instance.directory.teamLogosById;
    final picked = await showStartScheduledMatchSheet(
      context,
      config: state.config,
      teamLogosById: logos,
    );
    if (picked == null || !mounted) return;
    final started = await LocalEventStore.instance.startScheduledMatch(
      state.config.id,
      battingFirstSide: picked.battingFirstSide,
      tossWinnerSide: picked.tossWinnerSide,
      tossDecision: picked.tossDecision,
    );
    if (started == null || !mounted) return;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => ScoringScreen(matchId: started.id)),
    );
  }

  Future<void> _editMatchSchedule(DerivedMatchState state) async {
    final cfg = state.config;
    final picked = await showEditMatchScheduleSheet(
      context,
      initialDateTime: cfg.scheduledAt,
      initialVenue: cfg.venue,
      title: 'Reschedule match',
      confirmLabel: 'Update schedule',
    );
    if (picked == null || !mounted) return;
    await LocalEventStore.instance.updateMatchSchedule(
      cfg.id,
      scheduledAt: picked.scheduledAt,
      venue: picked.venue,
      clearVenue: picked.venue == null,
    );
    if (!mounted) return;
    await _load();
  }

  Future<void> _addPlayerToScheduledSide(
    DerivedMatchState state,
    MatchSide side,
  ) async {
    final cfg = state.config;
    final teamId = cfg.teamIdForSide(side);
    final teamName = cfg.teamNameForSide(side);

    if (teamId != null && teamId.isNotEmpty) {
      final store = LocalEventStore.instance;
      var team = await store.getTeam(teamId);
      if ((team == null || team.squad.isEmpty) && store.isSignedInAccount) {
        await store.pullRostersForLocalTeams();
        team = await store.getTeam(teamId);
      }
      if (!mounted) return;
      final existingIds = cfg.rosterIdsForSide(side).toSet();
      final candidates = (team?.squad ?? const [])
          .where((p) => !existingIds.contains(p.id))
          .toList()
        ..sort(
          (a, b) => a.displayName
              .toLowerCase()
              .compareTo(b.displayName.toLowerCase()),
        );

      final pickedIds = await _showPickFromRosterSheet(
        teamName: teamName,
        candidates: candidates,
        hasAnyRoster: (team?.squad ?? const []).isNotEmpty,
      );
      if (pickedIds == null || pickedIds.isEmpty || !mounted) return;

      final nextIds = <String>[
        ...cfg.rosterIdsForSide(side),
        for (final id in pickedIds)
          if (!existingIds.contains(id)) id,
      ];
      await store.setScheduledMatchSideSquad(
        cfg.id,
        side: side,
        playerIds: nextIds,
      );
      if (!mounted) return;
      if (_isRemoteLive) {
        await _refreshRemote();
      } else {
        await _load();
      }
      return;
    }

    // Ad-hoc unlinked team fallback
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Add to $teamName'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Player name',
            hintText: 'e.g. Ali Raza',
          ),
          onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    Future<void>.delayed(const Duration(milliseconds: 500), ctrl.dispose);
    if (name == null || name.isEmpty || !mounted) return;
    await LocalEventStore.instance.addPlayerToMatchSide(
      cfg.id,
      side: side,
      playerName: name,
      addToOwnedSquad: false,
    );
    if (LocalEventStore.instance.isSignedInAccount && !cfg.isDemo) {
      try {
        await LocalEventStore.instance.ensureMatchSyncedToSupabase(cfg.id);
      } catch (_) {}
    }
    if (!mounted) return;
    await _load();
  }

  Future<List<String>?> _showPickFromRosterSheet({
    required String teamName,
    required List<dynamic> candidates,
    required bool hasAnyRoster,
  }) async {
    final selected = <String>{};
    return showCreaseSheet<List<String>>(
      context: context,
      wrapInGlass: false,
      builder: (ctx) {
        final c = ctx.crease;
        final maxHeight = MediaQuery.sizeOf(ctx).height * 0.72;
        return StatefulBuilder(
          builder: (ctx, setModalState) => GlassSurface(
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(CreaseRadius.sheet),
            ),
            fillColor: c.surfaceSheet,
            padding: EdgeInsets.fromLTRB(
              20,
              14,
              20,
              20 + MediaQuery.paddingOf(ctx).bottom,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CreaseSheetHeader(
                    title: 'Add to $teamName',
                    subtitle:
                        'Select players from $teamName\'s club roster for this match.',
                  ),
                  const SizedBox(height: 12),
                  if (candidates.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      child: Text(
                        hasAnyRoster
                            ? 'All players from $teamName\'s roster are already in this match lineup.'
                            : 'No players on $teamName\'s roster yet. Add players on the Team page first.',
                        textAlign: TextAlign.center,
                        style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                              color: c.inkSecondary,
                            ),
                      ),
                    )
                  else
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: candidates.length,
                        separatorBuilder: (_, _) =>
                            Divider(height: 1, color: c.hairlineSubtle),
                        itemBuilder: (_, i) {
                          final p = candidates[i];
                          final id = p.id as String;
                          final name = p.displayName as String;
                          final role = (p.role as String?) ?? '';
                          final isPicked = selected.contains(id);
                          return InkWell(
                            onTap: () => setModalState(() {
                              if (isPicked) {
                                selected.remove(id);
                              } else {
                                selected.add(id);
                              }
                            }),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Row(
                                children: [
                                  CreasePlayerAvatar(
                                    name: name,
                                    avatarUrl: p.avatarUrl as String?,
                                    size: 36,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(ctx)
                                              .textTheme
                                              .bodyLarge
                                              ?.copyWith(
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                        if (role.isNotEmpty)
                                          Text(
                                            role,
                                            style: Theme.of(ctx)
                                                .textTheme
                                                .bodySmall,
                                          ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    isPicked
                                        ? Icons.check_circle_rounded
                                        : Icons.radio_button_unchecked_rounded,
                                    color: isPicked
                                        ? c.pitchGreen
                                        : c.inkSecondary,
                                    size: 22,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 14),
                  if (candidates.isEmpty)
                    OutlinedButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Close'),
                    )
                  else
                    FilledButton(
                      onPressed: selected.isEmpty
                          ? null
                          : () => Navigator.pop(ctx, selected.toList()),
                      child: Text(
                        selected.isEmpty
                            ? 'Select players'
                            : 'Add ${selected.length} player${selected.length == 1 ? '' : 's'}',
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _removePlayerFromScheduledSide(
    DerivedMatchState state,
    MatchSide side,
    String playerId,
  ) async {
    final cfg = state.config;
    final teamId = cfg.teamIdForSide(side);
    if (teamId != null && teamId.isNotEmpty) {
      final nextIds = cfg
          .rosterIdsForSide(side)
          .where((id) => id != playerId)
          .toList();
      await LocalEventStore.instance.setScheduledMatchSideSquad(
        cfg.id,
        side: side,
        playerIds: nextIds,
      );
      if (!mounted) return;
      if (_isRemoteLive) {
        await _refreshRemote();
      } else {
        await _load();
      }
      return;
    }
    await LocalEventStore.instance.removePlayerFromMatchSide(
      cfg.id,
      side: side,
      playerId: playerId,
    );
    if (LocalEventStore.instance.isSignedInAccount && !cfg.isDemo) {
      try {
        await LocalEventStore.instance.ensureMatchSyncedToSupabase(cfg.id);
      } catch (_) {}
    }
    if (!mounted) return;
    await _load();
  }

  Future<void> _toggleScheduledVisibility(DerivedMatchState state) async {
    final cfg = state.config;
    final next = cfg.isPublicLive
        ? BroadcastVisibility.unlisted
        : BroadcastVisibility.public;
    if (next.isPublic) {
      final ok = await requireSignedInAccount(
        context,
        title: 'Sign in to show on Live tab',
        subtitle:
            'Publishing an upcoming fixture to the public Live tab requires a Crease account.',
      );
      if (!ok || !mounted) return;
    }
    await LocalEventStore.instance.setMatchVisibility(cfg.id, next);
    if (!mounted) return;
    await _load();
    if (!mounted) return;
    showCreaseToast(
      context,
      next.isPublic
          ? 'Fixture is now visible under Live · Upcoming'
          : 'Fixture set to unlisted (link only)',
      icon: next.isPublic ? Icons.public_rounded : Icons.link_rounded,
    );
  }

  Future<void> _confirmDeleteScheduledMatch(DerivedMatchState state) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel scheduled match?'),
        content: Text(
          'This removes ${state.config.title} from your upcoming matches.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ctx.crease.wicketRed,
              foregroundColor: ctx.crease.onWicketRed,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancel match'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await LocalEventStore.instance.deleteMatch(state.config.id);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _editBallFromOvers(
    DerivedMatchState state,
    BallEvent ball,
  ) async {
    final inn = state.inningsByNumber(ball.inningsNumber);
    final bowlingSide =
        inn.battingSide == MatchSide.a ? MatchSide.b : MatchSide.a;
    final seen = <String>{};
    final fielders = <({String id, String name})>[];
    void addFielder(String id) {
      if (id.isEmpty || !seen.add(id)) return;
      final name = state.resolvedPlayerNames[id]?.trim() ?? '';
      if (name.isEmpty) return;
      fielders.add((id: id, name: name));
    }

    for (final id in state.config.rosterIdsForSide(bowlingSide)) {
      addFielder(id);
    }
    for (final bw in inn.bowlers) {
      addFielder(bw.playerId);
    }

    final result = await showEditBallSheet(
      context,
      ball,
      playerNamesById: state.resolvedPlayerNames,
      fielders: fielders,
    );
    if (result == null) return;

    switch (result) {
      case EditBallDelete():
        await LocalEventStore.instance.voidBallById(ball.id);
      case EditBallSave():
        await LocalEventStore.instance.updateBallEvent(result.applyTo(ball));
    }
    await _load();
    // Fire-and-forget cloud sync for signed-in accounts
    LocalEventStore.instance.syncPendingToSupabase(widget.matchId);
    if (!mounted) return;
    showCreaseToast(
      context,
      'Ball updated. Scorecard recalculated.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    if (_loading) {
      return Scaffold(
        backgroundColor: c.ground,
        appBar: AppBar(title: const Text('Match Center')),
        body: const Padding(
          padding: EdgeInsets.all(20),
          child: Column(
            children: [
              CreaseSkeletonBox(height: 140),
              SizedBox(height: 14),
              CreaseSkeletonBox(height: 92),
              SizedBox(height: 14),
              CreaseSkeletonBox(height: 180),
            ],
          ),
        ),
      );
    }

    final state = _state;
    if (state == null) {
      return Scaffold(
        backgroundColor: c.ground,
        appBar: AppBar(title: const Text('Match Center')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Match not found yet. Ask the scorer to sync online and try again.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    if (state.status == MatchStatus.scheduled) {
      final logos = _isRemoteLive
          ? _remoteTeamLogos
          : LocalEventStore.instance.directory.teamLogosById;
      final canEditA = _isTeamAOwned || (!_isRemoteLive && !_isTeamBOwned);
      final canEditB = _isTeamBOwned ||
          (!_isRemoteLive &&
              (state.config.teamBId == null || state.config.teamBId!.isEmpty));
      final canEditAnySquad = canEditA || canEditB;
      return PreMatchCentreView(
        state: state,
        isLocalOwner: !_isRemoteLive,
        isTeamAOwned: _isTeamAOwned,
        isTeamBOwned: _isTeamBOwned,
        canEditTeamA: canEditA,
        canEditTeamB: canEditB,
        teamLogosById: logos,
        playerMetaById: _remotePlayerMeta,
        tournamentName: _tournamentName,
        headToHead: _headToHead,
        onShareSchedule: () => _shareMatchSchedule(state),
        onStartMatch:
            !_isRemoteLive ? () => _startScheduledMatch(state) : null,
        onEditSchedule:
            !_isRemoteLive ? () => _editMatchSchedule(state) : null,
        onAddPlayerToSide: canEditAnySquad
            ? (side) => _addPlayerToScheduledSide(state, side)
            : null,
        onRemovePlayerFromSide: canEditAnySquad
            ? (side, pid) => _removePlayerFromScheduledSide(state, side, pid)
            : null,
        onToggleVisibility:
            !_isRemoteLive ? () => _toggleScheduledVisibility(state) : null,
        onDeleteMatch:
            !_isRemoteLive ? () => _confirmDeleteScheduledMatch(state) : null,
      );
    }

    final playedInnings = state.allInnings
        .where((i) => i.legalBalls > 0 || i.isDeclared || i.inningsNumber == state.activeInningsNumber)
        .toList();
    final hasBothInnings = playedInnings.length > 1;
    final shownInnings = state.inningsByNumber(_selectedInnings);

    final activeInn = state.activeInnings;
    final isCompleted = state.status == MatchStatus.completed;
    final isStaleLive =
        MatchSummary.fromDerived(state).isStaleLive(state.config);
    final isLiveMatch = state.status == MatchStatus.live && !isStaleLive;
    final crr = activeInn.legalBalls > 0
        ? (activeInn.totalRuns * 6.0 / activeInn.legalBalls).toStringAsFixed(2)
        : null;
    final showAppBarCrr = crr != null &&
        isLiveMatch &&
        MediaQuery.sizeOf(context).width >= 360 &&
        MediaQuery.textScalerOf(context).scale(14) <= 18;

    return Scaffold(
      backgroundColor: c.ground,
      appBar: AppBar(
        backgroundColor: c.heroSurface,
        foregroundColor: c.heroInkPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 0,
        title: isCompleted
            ? Row(
                children: [
                  Flexible(
                    child: Text(
                      state.config.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            color: c.heroInkPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: c.heroAccentGreen.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'FINAL',
                      maxLines: 1,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                            color: c.heroAccentGreen,
                          ),
                    ),
                  ),
                ],
              )
            : Row(
                children: [
                  if (isLiveMatch) ...[
                    CreaseLiveDot(size: 7, color: c.heroAccentGreen),
                    const SizedBox(width: 8),
                  ] else if (isStaleLive) ...[
                    Icon(
                      Icons.pause_circle_outline_rounded,
                      size: 14,
                      color: c.heroInkSecondary,
                    ),
                    const SizedBox(width: 6),
                  ],
                  Expanded(
                    child: Text(
                      activeInn.battingTeam,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            color: c.heroInkPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    flex: 0,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            activeInn.scoreText,
                            maxLines: 1,
                            style: creaseNumeralStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: c.heroInkPrimary,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '(${activeInn.oversText})',
                            maxLines: 1,
                            style: creaseNumeralStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: c.heroInkSecondary,
                            ),
                          ),
                          if (showAppBarCrr) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: c.heroAccentGreen.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'CRR $crr',
                                maxLines: 1,
                                style: creaseNumeralStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: c.heroAccentGreen,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
        actions: [
          if (!_isRemoteLive && !isCompleted)
            IconButton(
              tooltip: 'Resume scoring',
              icon: Icon(
                Icons.sports_cricket_rounded,
                size: 20,
                color: c.heroAccentGreen,
              ),
              onPressed: () async {
                await Navigator.of(context).push(
                  CreasePageRoute(
                    builder: (_) => ScoringScreen(matchId: state.config.id),
                  ),
                );
                _load();
              },
            ),
          IconButton(
            tooltip: 'Share match summary & live link',
            icon: Icon(Icons.share_rounded, color: c.heroInkPrimary),
            onPressed: () => _shareFullScorecard(state),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: CreaseTabBarPill(
                controller: _tabController,
                labels: const ['Overview', 'Scorecard', 'Charts', 'Overs'],
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                physics: _chartScrubbing
                    ? const NeverScrollableScrollPhysics()
                    : null,
                children: [
                  ScorecardOverviewTab(state: state, innings: shownInnings),
                  ScorecardInningsTab(
                    state: state,
                    innings: shownInnings,
                    hasBothInnings: hasBothInnings,
                    selectedInnings: _selectedInnings,
                    onSelectInnings: (v) => setState(() {
                      _userPickedInnings = true;
                      _selectedInnings = v;
                    }),
                  ),
                  ScorecardChartsTab(
                    state: state,
                    innings: shownInnings,
                    hasBothInnings: hasBothInnings,
                    selectedInnings: _selectedInnings,
                    onSelectInnings: (v) => setState(() {
                      _userPickedInnings = true;
                      _selectedInnings = v;
                    }),
                    onChartScrubChanged: (scrubbing) {
                      if (_chartScrubbing != scrubbing && mounted) {
                        setState(() => _chartScrubbing = scrubbing);
                      }
                    },
                  ),
                  ScorecardOversTab(
                    state: state,
                    innings: shownInnings,
                    hasBothInnings: hasBothInnings,
                    selectedInnings: _selectedInnings,
                    onSelectInnings: (v) => setState(() {
                      _userPickedInnings = true;
                      _selectedInnings = v;
                    }),
                    onEditBall: !_isRemoteLive
                        ? (ball) => _editBallFromOvers(state, ball)
                        : null,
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
