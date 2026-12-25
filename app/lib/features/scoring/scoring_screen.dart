import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../data/local_event_store.dart';
import '../../domain/match_summary.dart';
import '../../domain/models.dart';
import '../../theme/crease_theme.dart';
import '../../widgets/crease_ui.dart';
import '../auth/auth_sheet.dart';
import '../profile/player_profile_screen.dart';
import '../scorecard/match_summary_poster.dart';
import '../scorecard/scorecard_screen.dart';
import 'scorer_handover_sheets.dart';
import 'sheets/match_options_sheets.dart';
import 'sheets/scoring_action_sheets.dart';
import 'widgets/live_crease_card.dart';
import 'widgets/scoring_header_widgets.dart';
import 'widgets/scoring_keypad_sheet.dart';

class ScoringScreen extends StatefulWidget {
  const ScoringScreen({super.key, required this.matchId});

  final String matchId;

  @override
  State<ScoringScreen> createState() => _ScoringScreenState();
}

class _ScoringScreenState extends State<ScoringScreen> {
  static const _uuid = Uuid();

  MatchConfig? _config;
  List<BallEvent> _events = [];
  bool _loading = true;

  int? _forcedInnings;
  String? _manualStriker;
  String? _manualNonStriker;
  String? _manualBowler;

  bool _handedOverToOther = false;
  bool _reclaiming = false;
  bool _recordingBall = false;
  bool _bowlerSheetOpen = false;
  bool _scoreRollReverse = false;
  Future<void> _persistChain = Future<void>.value();
  RealtimeChannel? _handoverChannel;

  /// Serializes all SQLite ball mutations (append / undo / redo) in exact
  /// tap order so rapid optimistic updates never drop taps or race in SQLite.
  Future<void> _enqueuePersist(Future<void> Function() task) {
    final next = _persistChain.then((_) => task()).catchError((Object _) {
      if (mounted) {
        unawaited(_load());
      }
    });
    _persistChain = next;
    return next;
  }

  final ValueNotifier<({bool syncing, bool offline})> _syncUi =
      ValueNotifier((syncing: false, offline: false));

  Timer? _eventCueTimer;
  final ValueNotifier<
      ({String label, String? detail, _BroadcastCueTone tone, int seq})?>
      _eventCue = ValueNotifier(null);
  int _eventCueSeq = 0;

  Timer? _undoRedoTimer;
  final ValueNotifier<({BallEvent ball, int seq})?> _lastUndoneBall =
      ValueNotifier(null);
  int _undoRedoSeq = 0;

  // Memoized DerivedMatchState cache so repeated reads inside build() and
  // event handlers never re-run CricketEngine.derive() on identical inputs.
  DerivedMatchState? _cachedDerived;
  MatchConfig? _cachedConfig;
  List<BallEvent>? _cachedEvents;
  Object? _cachedDirectory;
  int? _cachedForcedInnings;
  String? _cachedManualStriker;
  String? _cachedManualNonStriker;
  String? _cachedManualBowler;

  @override
  void initState() {
    super.initState();
    _load();
    _initHandoverWatcher();
  }

  @override
  void dispose() {
    _eventCueTimer?.cancel();
    _undoRedoTimer?.cancel();
    _syncUi.dispose();
    _eventCue.dispose();
    _lastUndoneBall.dispose();
    final ch = _handoverChannel;
    if (ch != null) {
      try {
        Supabase.instance.client.removeChannel(ch);
      } catch (_) {}
    }
    super.dispose();
  }

  Future<void> _initHandoverWatcher() async {
    try {
      final client = Supabase.instance.client;
      final myUid = client.auth.currentUser?.id;
      final activeId =
          await LocalEventStore.instance.fetchActiveScorerId(widget.matchId);
      if (mounted &&
          activeId != null &&
          myUid != null &&
          activeId != myUid) {
        setState(() => _handedOverToOther = true);
        await LocalEventStore.instance.pullRemoteMatchToLocal(widget.matchId);
        await _load();
      }

      _handoverChannel = client
          .channel('scoring-baton-${widget.matchId}')
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'matches',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'id',
              value: widget.matchId,
            ),
            callback: (payload) async {
              final nextActive =
                  payload.newRecord['active_scorer_id'] as String?;
              final currentUid = client.auth.currentUser?.id;
              if (nextActive == null || currentUid == null || !mounted) return;
              final otherHasBaton = nextActive != currentUid;
              if (otherHasBaton != _handedOverToOther) {
                setState(() => _handedOverToOther = otherHasBaton);
              }
              if (otherHasBaton) {
                await LocalEventStore.instance
                    .pullRemoteMatchToLocal(widget.matchId);
                await _load();
              }
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'ball_events',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'match_id',
              value: widget.matchId,
            ),
            callback: (_) async {
              if (!_handedOverToOther || !mounted) return;
              await LocalEventStore.instance
                  .pullRemoteMatchToLocal(widget.matchId);
              await _load();
            },
          )
          .subscribe();
    } catch (_) {
      // Offline or Supabase not initialized — local scoring continues seamlessly.
    }
  }

  Future<void> _reclaimScoring() async {
    setState(() => _reclaiming = true);
    try {
      await LocalEventStore.instance.reclaimScorerBaton(widget.matchId);
      await _load();
      if (!mounted) return;
      setState(() {
        _handedOverToOther = false;
        _reclaiming = false;
      });
      _showSnack('Scoring is back on this device.');
    } catch (_) {
      if (!mounted) return;
      setState(() => _reclaiming = false);
      _showSnack('Could not reclaim scoring right now. Check connection.');
    }
  }

  Future<void> _load() async {
    final store = LocalEventStore.instance;
    await store.ensureMatchBallsHydrated(widget.matchId);
    final config = await store.getMatch(widget.matchId);
    final events = await store.getBallEvents(widget.matchId);
    if (!mounted) return;
    final hasUnsynced = events.any((e) => !e.synced);
    setState(() {
      _config = config;
      _events = events;
      _loading = false;
    });
    if (!hasUnsynced && _syncUi.value.offline) {
      _syncUi.value = (syncing: _syncUi.value.syncing, offline: false);
    }
    if (hasUnsynced && !_syncUi.value.syncing) {
      _syncInBackground();
    }
  }

  Future<void> _syncInBackground({bool showFeedback = false}) async {
    if (_syncUi.value.syncing) return;
    if (mounted) {
      _syncUi.value = (syncing: true, offline: _syncUi.value.offline);
    }
    var totalSynced = 0;
    List<BallEvent> refreshed;
    int stillPending;
    while (true) {
      final synced =
          await LocalEventStore.instance.syncPendingToSupabase(widget.matchId);
      totalSynced += synced;
      refreshed = await LocalEventStore.instance.getBallEvents(widget.matchId);
      stillPending = refreshed.where((e) => !e.synced).length;
      // If new balls were recorded while a successful sync was in flight,
      // drain them right away instead of flagging offline.
      if (synced > 0 && stillPending > 0) {
        continue;
      }
      break;
    }
    if (!mounted) return;
    _syncUi.value = (syncing: false, offline: stillPending > 0);
    if (totalSynced > 0 || refreshed.length != _events.length) {
      setState(() {
        _events = refreshed;
      });
    }
    if (showFeedback) {
      if (stillPending == 0 && totalSynced > 0) {
        _showSnack(
          'Synced $totalSynced ball${totalSynced == 1 ? '' : 's'} to cloud.',
        );
      } else if (stillPending == 0) {
        _showSnack('Match is up to date.');
      } else {
        _showSnack('Still offline — saved locally, will sync when connected.');
      }
    }
  }

  DerivedMatchState? get _matchState {
    final config = _config;
    if (config == null) return null;
    final dir = LocalEventStore.instance.directory;
    if (_cachedDerived != null &&
        identical(_cachedConfig, config) &&
        identical(_cachedEvents, _events) &&
        identical(_cachedDirectory, dir) &&
        _cachedForcedInnings == _forcedInnings &&
        _cachedManualStriker == _manualStriker &&
        _cachedManualNonStriker == _manualNonStriker &&
        _cachedManualBowler == _manualBowler) {
      return _cachedDerived;
    }
    final derived = LocalEventStore.instance.deriveMatch(
      config,
      _events,
      forcedInnings: _forcedInnings,
      manualStrikerIdOverride: _manualStriker,
      manualNonStrikerIdOverride: _manualNonStriker,
      manualBowlerIdOverride: _manualBowler,
    );
    _cachedDerived = derived;
    _cachedConfig = config;
    _cachedEvents = _events;
    _cachedDirectory = dir;
    _cachedForcedInnings = _forcedInnings;
    _cachedManualStriker = _manualStriker;
    _cachedManualNonStriker = _manualNonStriker;
    _cachedManualBowler = _manualBowler;
    return derived;
  }

  int get _nextSequenceNumber {
    if (_events.isEmpty) return 1;
    var maxSeq = 0;
    for (final e in _events) {
      if (e.sequenceNumber > maxSeq) maxSeq = e.sequenceNumber;
    }
    return maxSeq + 1;
  }

  bool _needsNewBowler(DerivedInningsState inn) {
    if (inn.isComplete) return false;
    if (inn.currentBowler.isEmpty) return true;
    final curBalls =
        inn.overs.isNotEmpty ? inn.overs.last.balls : const <BallEvent>[];
    final overHasDelivery = curBalls.any(
      (b) =>
          b.extraType != ExtraType.penalty &&
          b.wicketType != WicketType.retiredHurt,
    );
    return inn.legalBalls > 0 &&
        inn.legalBalls % 6 == 0 &&
        !overHasDelivery &&
        _manualBowler == null;
  }

  Future<void> _recordBall({
    int runsOffBat = 0,
    ExtraType extraType = ExtraType.none,
    int extraRuns = 0,
    bool isWicket = false,
    WicketType? wicketType,
    String? dismissedBatterId,
    String? fielderId,
    String? nextBatterId,
  }) async {
    if (_recordingBall || _bowlerSheetOpen) return;
    _recordingBall = true;
    DerivedInningsState? promptBowlerFor;
    try {
      var currentState = _matchState;
      if (currentState == null) return;
      var inn = currentState.activeInnings;
      if (inn.isComplete) {
        _showSnack(
          'Innings is complete. Start next innings or open Match Center.',
        );
        return;
      }
      if (_needsCombinedOpeners(currentState)) {
        final ready = await _openOpeningPlayersSheet(currentState);
        if (!ready || !mounted) return;
        currentState = _matchState;
        if (currentState == null) return;
        inn = currentState.activeInnings;
      }
      final state = currentState;
      if (inn.strikerId.isEmpty) {
        await _openSelectNextBatterSheet(state, forNonStriker: false);
        return;
      }
      if (!inn.isLastManStanding && inn.nonStrikerId.isEmpty) {
        await _openSelectNextBatterSheet(state, forNonStriker: true);
        return;
      }
      if (_needsNewBowler(inn)) {
        promptBowlerFor = inn;
        return;
      }

      if (mounted && _lastUndoneBall.value != null) {
        _undoRedoTimer?.cancel();
        _lastUndoneBall.value = null;
      }

      final event = BallEvent(
        id: _uuid.v4(),
        matchId: state.config.id,
        inningsNumber: inn.inningsNumber,
        sequenceNumber: _nextSequenceNumber,
        strikerId: inn.strikerId,
        nonStrikerId: inn.isLastManStanding ? inn.strikerId : inn.nonStrikerId,
        bowlerId: inn.currentBowlerId,
        runsOffBat: runsOffBat,
        extraType: extraType,
        extraRuns: extraRuns,
        isWicket: isWicket,
        wicketType: wicketType,
        dismissedBatterId: dismissedBatterId,
        fielderId: fielderId,
        nextBatterId: nextBatterId,
        synced: false,
        createdAt: DateTime.now(),
      );

      final prevLegal = inn.legalBalls;
      final prevStrikerId = inn.strikerId;
      final prevStrikerName = inn.striker;
      final prevBowlerName = inn.currentBowler;
      final prevStrikerRuns = inn.batters
              .where((b) => b.playerId == prevStrikerId)
              .firstOrNull
              ?.runs ??
          0;
      final prevPartnership = _currentPartnershipRuns(_events, inn.inningsNumber);

      final updatedEvents = List<BallEvent>.of(_events)..add(event);
      final forcedInningsSnapshot = _forcedInnings;
      final nextDerived = LocalEventStore.instance.deriveMatch(
        state.config,
        updatedEvents,
        forcedInnings: forcedInningsSnapshot,
      );

      // Seed memoized cache before setState so build() reuses nextDerived
      // without re-running CricketEngine.derive().
      _cachedDerived = nextDerived;
      _cachedConfig = _config;
      _cachedEvents = updatedEvents;
      _cachedDirectory = LocalEventStore.instance.directory;
      _cachedForcedInnings = forcedInningsSnapshot;
      _cachedManualStriker = null;
      _cachedManualNonStriker = null;
      _cachedManualBowler = null;

      // Frame-0 optimistic UI update + same-frame semantic haptic harmony
      if (isWicket) {
        HapticFeedback.heavyImpact();
      } else if (runsOffBat == 4 || runsOffBat == 6) {
        HapticFeedback.mediumImpact();
      } else {
        HapticFeedback.lightImpact();
      }

      setState(() {
        _scoreRollReverse = false;
        _events = updatedEvents;
        _manualStriker = null;
        _manualNonStriker = null;
        _manualBowler = null;
      });

      // Persist asynchronously in strict FIFO order, then trigger cloud sync
      unawaited(
        _enqueuePersist(() async {
          await LocalEventStore.instance.appendBallEvent(
            event,
            config: state.config,
            allEvents: updatedEvents,
            derived: forcedInningsSnapshot == null ? nextDerived : null,
          );
          if (mounted) _syncInBackground();
        }),
      );

      // Check if an over just completed and innings is still live
      _triggerBroadcastCue(
        event: event,
        prevStrikerId: prevStrikerId,
        prevStrikerName: prevStrikerName,
        prevBowlerName: prevBowlerName,
        prevStrikerRuns: prevStrikerRuns,
        prevPartnership: prevPartnership,
        updatedEvents: updatedEvents,
        nextInn: nextDerived.inningsByNumber(inn.inningsNumber),
      );
      if (!nextDerived.activeInnings.isComplete &&
          event.isLegalDelivery &&
          (prevLegal + 1) % 6 == 0) {
        promptBowlerFor = nextDerived.activeInnings;
      }
    } finally {
      _recordingBall = false;
    }

    if (promptBowlerFor != null && mounted) {
      await _promptNewBowler(promptBowlerFor);
    }
  }

  int _currentPartnershipRuns(List<BallEvent> events, int inningsNumber) {
    var runs = 0;
    for (var i = events.length - 1; i >= 0; i--) {
      final e = events[i];
      if (e.voided || e.inningsNumber != inningsNumber) continue;
      if (e.isWicket && e.wicketType != WicketType.retiredHurt) break;
      runs += e.totalRuns;
    }
    return runs;
  }

  void _triggerBroadcastCue({
    required BallEvent event,
    required String prevStrikerId,
    required String prevStrikerName,
    required String prevBowlerName,
    required int prevStrikerRuns,
    required int prevPartnership,
    required List<BallEvent> updatedEvents,
    required DerivedInningsState nextInn,
  }) {
    String? label;
    String? detail;
    _BroadcastCueTone tone = _BroadcastCueTone.boundary;
    var durationMs = 1450;

    if (event.isWicket && event.wicketType != WicketType.retiredHurt) {
      // Check bowler hat-trick (last 3 legal/non-penalty deliveries by this bowler are credited wickets)
      var consecutiveWkts = 0;
      if (event.wicketType?.creditedToBowler ?? false) {
        for (var i = updatedEvents.length - 1; i >= 0; i--) {
          final e = updatedEvents[i];
          if (e.voided ||
              e.inningsNumber != event.inningsNumber ||
              e.bowlerId != event.bowlerId ||
              e.extraType == ExtraType.penalty ||
              e.wicketType == WicketType.retiredHurt) {
            continue;
          }
          if (e.isWicket && (e.wicketType?.creditedToBowler ?? false)) {
            consecutiveWkts++;
            if (consecutiveWkts >= 3) break;
          } else {
            break;
          }
        }
      }
      final afterBowler = nextInn.bowlers
          .where((bw) => bw.playerId == event.bowlerId)
          .firstOrNull;
      final hitFiveFor = (event.wicketType?.creditedToBowler ?? false) &&
          afterBowler != null &&
          afterBowler.wickets == 5;

      if (consecutiveWkts >= 3) {
        label = 'HAT-TRICK';
        detail = prevBowlerName.isNotEmpty ? prevBowlerName : null;
        tone = _BroadcastCueTone.milestone;
        durationMs = 2000;
      } else if (hitFiveFor) {
        label = '5-WICKET HAUL';
        detail = prevBowlerName.isNotEmpty
            ? '$prevBowlerName · ${afterBowler.figuresText}'
            : afterBowler.figuresText;
        tone = _BroadcastCueTone.milestone;
        durationMs = 2000;
      } else {
        label = 'WICKET';
        detail = event.wicketType?.label;
        tone = _BroadcastCueTone.wicket;
      }
    } else if (event.runsOffBat > 0) {
      final afterBatter = nextInn.batters
          .where((b) => b.playerId == prevStrikerId)
          .firstOrNull;
      final afterRuns = afterBatter?.runs ?? (prevStrikerRuns + event.runsOffBat);
      final afterBalls = afterBatter?.balls ?? 0;
      final afterPartnership =
          _currentPartnershipRuns(updatedEvents, event.inningsNumber);

      if (prevStrikerRuns < 100 && afterRuns >= 100) {
        label = '100*';
        detail = prevStrikerName.isNotEmpty
            ? '$prevStrikerName · $afterRuns ($afterBalls)'
            : '$afterRuns ($afterBalls)';
        tone = _BroadcastCueTone.milestone;
        durationMs = 2000;
      } else if (prevStrikerRuns < 50 && afterRuns >= 50) {
        label = '50*';
        detail = prevStrikerName.isNotEmpty
            ? '$prevStrikerName · $afterRuns ($afterBalls)'
            : '$afterRuns ($afterBalls)';
        tone = _BroadcastCueTone.milestone;
        durationMs = 1900;
      } else if (prevPartnership < 100 && afterPartnership >= 100) {
        label = '100 PARTNERSHIP';
        detail = '$afterPartnership runs';
        tone = _BroadcastCueTone.milestone;
        durationMs = 1900;
      } else if (prevPartnership < 50 && afterPartnership >= 50) {
        label = '50 PARTNERSHIP';
        detail = '$afterPartnership runs';
        tone = _BroadcastCueTone.milestone;
        durationMs = 1800;
      } else if (event.runsOffBat == 6) {
        label = 'SIX';
        detail = prevStrikerName.isNotEmpty ? '+6 · $prevStrikerName' : '+6';
        tone = _BroadcastCueTone.boundary;
      } else if (event.runsOffBat == 4) {
        label = 'FOUR';
        detail = prevStrikerName.isNotEmpty ? '+4 · $prevStrikerName' : '+4';
        tone = _BroadcastCueTone.boundary;
      }
    }

    if (label == null || !mounted) return;
    if (tone == _BroadcastCueTone.milestone) {
      HapticFeedback.mediumImpact();
      Future<void>.delayed(const Duration(milliseconds: 85), () {
        if (mounted) HapticFeedback.heavyImpact();
      });
    }
    _eventCueTimer?.cancel();
    final seq = ++_eventCueSeq;
    _eventCue.value = (label: label, detail: detail, tone: tone, seq: seq);
    _eventCueTimer = Timer(Duration(milliseconds: durationMs), () {
      if (!mounted || _eventCue.value?.seq != seq) return;
      _eventCue.value = null;
    });
  }

  Future<void> _undoLastBall() async {
    final state = _matchState;
    if (state == null) return;
    final activeInnings = state.activeInnings.inningsNumber;
    int targetIdx = -1;
    for (var i = _events.length - 1; i >= 0; i--) {
      final e = _events[i];
      if (!e.voided && e.inningsNumber == activeInnings) {
        targetIdx = i;
        break;
      }
    }
    if (targetIdx < 0) {
      _showSnack('No balls to undo in this innings.');
      return;
    }

    final undone = _events[targetIdx];
    final updatedEvents = List<BallEvent>.of(_events);
    updatedEvents[targetIdx] = undone.copyWith(voided: true, synced: false);

    _eventCueTimer?.cancel();
    if (_eventCue.value != null) {
      _eventCue.value = null;
    }
    _undoRedoTimer?.cancel();
    final undoSeq = ++_undoRedoSeq;

    // Frame-0 optimistic undo + same-frame haptic
    HapticFeedback.selectionClick();
    setState(() {
      _scoreRollReverse = true;
      _events = updatedEvents;
      _manualStriker = null;
      _manualNonStriker = null;
      _manualBowler = null;
    });
    _lastUndoneBall.value = (ball: undone, seq: undoSeq);

    unawaited(
      _enqueuePersist(() async {
        await LocalEventStore.instance.voidBallById(undone.id);
        if (mounted) _syncInBackground();
      }),
    );

    _undoRedoTimer = Timer(const Duration(milliseconds: 3500), () {
      if (!mounted || _lastUndoneBall.value?.seq != undoSeq) return;
      _lastUndoneBall.value = null;
    });
  }

  Future<void> _redoLastUndoneBall() async {
    final undone = _lastUndoneBall.value?.ball;
    if (undone == null) return;
    final restored = undone.copyWith(voided: false, synced: false);
    final updatedEvents = List<BallEvent>.of(_events);
    final idx = updatedEvents.indexWhere((e) => e.id == undone.id);
    if (idx >= 0) {
      updatedEvents[idx] = restored;
    } else {
      updatedEvents.add(restored);
    }

    _undoRedoTimer?.cancel();
    _lastUndoneBall.value = null;

    // Frame-0 optimistic redo + same-frame haptic
    HapticFeedback.selectionClick();
    setState(() {
      _scoreRollReverse = false;
      _events = updatedEvents;
    });

    unawaited(
      _enqueuePersist(() async {
        await LocalEventStore.instance.updateBallEvent(restored);
        if (mounted) _syncInBackground();
      }),
    );
  }

  void _swapStrike() {
    final state = _matchState;
    if (state == null) return;
    final inn = state.activeInnings;
    if (inn.isLastManStanding) return;
    if (inn.needsNextBatter) {
      _openSelectNextBatterSheet(state);
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      _manualStriker = inn.nonStrikerId;
      _manualNonStriker = inn.strikerId;
    });
  }

  Future<void> _promptNewBowler(DerivedInningsState inn) async {
    if (_bowlerSheetOpen) return;
    _bowlerSheetOpen = true;
    try {
      final isOpeningBowler = inn.currentBowlerId.isEmpty;
      await showNextBowlerSheet(
        context,
        innings: inn,
        config: _config,
        playerNamesById: LocalEventStore.instance.directory.playerNamesById,
        title: isOpeningBowler
            ? 'Select opening bowler · ${inn.bowlingTeam}'
            : null,
        placeholderFallback: isOpeningBowler ? 'Bowler 1' : null,
        onConfirm: (picked) async {
          final res = await LocalEventStore.instance.addPlayerToMatchSide(
            widget.matchId,
            side: inn.bowlingSide,
            playerName: picked,
            addToOwnedSquad: !LocalEventStore.isPlaceholderPlayerName(picked),
          );
          var updatedCfg = res?.config;
          final pickedId = res?.playerId;
          if (pickedId != null &&
              isOpeningBowler &&
              (inn.inningsNumber == 1 || inn.inningsNumber == 2)) {
            final base = updatedCfg ?? _config;
            if (base != null) {
              updatedCfg = inn.inningsNumber == 1
                  ? base.copyWith(openingBowler1Id: pickedId)
                  : base.copyWith(openingBowler2Id: pickedId);
              await LocalEventStore.instance.saveMatch(updatedCfg);
            }
          }
          if (!mounted) return;
          setState(() {
            if (updatedCfg != null) _config = updatedCfg;
            _manualBowler = pickedId;
          });
        },
      );
    } finally {
      _bowlerSheetOpen = false;
    }
  }

  Future<void> _handleExtraTap(ExtraType type) async {
    await _openExtrasSheet(type);
  }

  Future<void> _openExtrasSheet(ExtraType type) async {
    if (_recordingBall || _bowlerSheetOpen) return;
    var state = _matchState;
    if (state != null) {
      if (_needsCombinedOpeners(state)) {
        final ready = await _openOpeningPlayersSheet(state);
        if (!ready || !mounted) return;
        state = _matchState;
      }
    }
    if (state != null) {
      final inn = state.activeInnings;
      if (inn.needsNextBatter) {
        await _openSelectNextBatterSheet(
          state,
          forNonStriker: inn.striker.isNotEmpty && inn.nonStriker.isEmpty,
        );
        return;
      }
      if (_needsNewBowler(inn)) {
        await _promptNewBowler(inn);
        return;
      }
    }
    HapticFeedback.selectionClick();
    final chosen = await showExtrasRunsSheet(context, type);
    if (chosen == null) return;
    if (type == ExtraType.wide) {
      await _recordBall(extraType: ExtraType.wide, extraRuns: 1 + chosen);
    } else if (type == ExtraType.noBall) {
      await _recordBall(
        runsOffBat: chosen,
        extraType: ExtraType.noBall,
        extraRuns: 1,
      );
    } else {
      await _recordBall(extraType: type, extraRuns: chosen);
    }
  }

  Future<void> _openWicketSheet({
    WicketType initialType = WicketType.caught,
  }) async {
    if (_recordingBall || _bowlerSheetOpen) return;
    var state = _matchState;
    if (state == null) return;
    if (_needsCombinedOpeners(state)) {
      final ready = await _openOpeningPlayersSheet(state);
      if (!ready || !mounted) return;
      state = _matchState;
      if (state == null) return;
    }
    final inn = state.activeInnings;
    if (inn.needsNextBatter) {
      await _openSelectNextBatterSheet(
        state,
        forNonStriker: inn.striker.isNotEmpty && inn.nonStriker.isEmpty,
      );
      return;
    }
    if (_needsNewBowler(inn)) {
      await _promptNewBowler(inn);
      return;
    }

    final result = await showRecordWicketSheet(
      context,
      state,
      initialType: initialType,
    );
    if (result == null) return;

    String? fielderId;
    final fielderName = result.finalFielder?.trim() ?? '';
    if (fielderName.isNotEmpty) {
      final res = await LocalEventStore.instance.addPlayerToMatchSide(
        widget.matchId,
        side: inn.bowlingSide,
        playerName: fielderName,
        addToOwnedSquad:
            result.customFielder.isNotEmpty &&
            !LocalEventStore.isPlaceholderPlayerName(fielderName),
      );
      fielderId = res?.playerId;
      if (res != null && mounted) {
        setState(() => _config = res.config);
      }
    }

    final dismissedBatterId =
        result.dismissedBatter == inn.nonStriker
            ? inn.nonStrikerId
            : inn.strikerId;

    final int extraRuns = switch (result.deliveryExtra) {
      ExtraType.wide => 1 + result.completedRuns,
      ExtraType.noBall => 1,
      _ => 0,
    };
    final int runsOffBat =
        result.deliveryExtra == ExtraType.wide ? 0 : result.completedRuns;

    await _recordBall(
      runsOffBat: runsOffBat,
      extraType: result.deliveryExtra,
      extraRuns: extraRuns,
      isWicket: true,
      wicketType: result.wicketType,
      dismissedBatterId: dismissedBatterId,
      fielderId: fielderId,
      nextBatterId: null,
    );
  }

  Future<void> _openReviseMatchSheet(DerivedMatchState state) async {
    if (state.config.isTestMatch) {
      _showSnack('Revised overs/target applies to limited-overs matches.');
      return;
    }
    final updated = await showReviseMatchSheet(context, state);
    if (updated == null) return;
    await LocalEventStore.instance.saveMatch(updated);
    if (!mounted) return;
    setState(() => _config = updated);
    _showSnack('Updated match to ${updated.oversLimit} overs.');
    try {
      await LocalEventStore.instance.ensureMatchSyncedToSupabase(updated.id);
    } catch (_) {}
  }

  Future<void> _endCurrentInnings(DerivedMatchState state) async {
    final ok = await confirmEndInningsDialog(context, state);
    if (!ok) return;
    final innNum = state.activeInningsNumber;
    final nextDeclared = {...state.config.declaredInnings, innNum}.toList();
    final updated = state.config.copyWith(declaredInnings: nextDeclared);
    await LocalEventStore.instance.saveMatch(updated);
    if (!mounted) return;
    setState(() => _config = updated);
    _showSnack('Innings $innNum ended.');
    try {
      await LocalEventStore.instance.ensureMatchSyncedToSupabase(updated.id);
    } catch (_) {}
  }

  Future<void> _abandonMatch(DerivedMatchState state) async {
    final ok = await confirmAbandonMatchDialog(context);
    if (!ok) return;
    final nextDeclared = {...state.config.declaredInnings, -1}.toList();
    final updated = state.config.copyWith(declaredInnings: nextDeclared);
    await LocalEventStore.instance.saveMatch(updated);
    if (!mounted) return;
    setState(() => _config = updated);
    _showSnack('Match marked as Abandoned (No result).');
    try {
      await LocalEventStore.instance.ensureMatchSyncedToSupabase(updated.id);
    } catch (_) {}
  }

  Future<bool> _togglePublicLive(DerivedMatchState state, bool goPublic) async {
    if (goPublic && !isSignedInAccount()) {
      final ok = await requireSignedInAccount(
        context,
        title: 'Sign in to broadcast live',
        subtitle:
            'Public matches sync live to the Crease Live tab under your account.',
      );
      if (!ok || !mounted) return state.config.isPublicLive;
    }
    final nextVis = goPublic
        ? BroadcastVisibility.public
        : BroadcastVisibility.unlisted;
    final updated = await LocalEventStore.instance.setMatchVisibility(
      state.config.id,
      nextVis,
    );
    if (!mounted) return goPublic;
    if (updated != null) {
      setState(() => _config = updated);
      _showSnack(
        goPublic
            ? 'Match is now public on the Live tab.'
            : 'Match switched to Unlisted (link only).',
      );
      return updated.isPublicLive;
    }
    return state.config.isPublicLive;
  }

  Future<void> _openMatchOptionsSheet(DerivedMatchState state) async {
    HapticFeedback.selectionClick();
    await showMatchOptionsSheet(
      context,
      isPublicLive: state.config.isPublicLive,
      onTogglePublicLive: (goPublic) => _togglePublicLive(state, goPublic),
      onFiveRuns: () => _recordBall(runsOffBat: 5),
      onPenaltyRuns: () =>
          _recordBall(extraType: ExtraType.penalty, extraRuns: 5),
      onRetiredHurt: () =>
          _openWicketSheet(initialType: WicketType.retiredHurt),
      onEndInnings: () => _endCurrentInnings(state),
      onReviseRules: () => _openReviseMatchSheet(state),
      onHandOver: () => showHandOverScoringSheet(context, state),
      onAbandonMatch: () => _abandonMatch(state),
    );
  }

  bool _needsCombinedOpeners(DerivedMatchState state) {
    final inn = state.activeInnings;
    final isOpeningInnings = !_events.any(
      (e) => !e.voided && e.inningsNumber == inn.inningsNumber,
    );
    if (!isOpeningInnings) return false;
    final missingOpeners = (inn.strikerId.isEmpty ? 1 : 0) +
        (!inn.isLastManStanding && inn.nonStrikerId.isEmpty ? 1 : 0) +
        (inn.currentBowlerId.isEmpty ? 1 : 0);
    return missingOpeners >= 2;
  }

  Future<bool> _openOpeningPlayersSheet(DerivedMatchState state) async {
    final inn = state.activeInnings;
    var applied = false;
    await showOpeningPlayersSheet(
      context,
      state,
      onConfirm: (picked) async {
        final store = LocalEventStore.instance;
        final strikerRes = await store.addPlayerToMatchSide(
          widget.matchId,
          side: inn.battingSide,
          playerName: picked.striker,
          addToOwnedSquad:
              !LocalEventStore.isPlaceholderPlayerName(picked.striker),
        );
        final strikerId = strikerRes?.playerId;
        var updatedCfg = strikerRes?.config ?? _config;

        String? nonStrikerId;
        if (picked.nonStriker != null && picked.nonStriker!.isNotEmpty) {
          final nsRes = await store.addPlayerToMatchSide(
            widget.matchId,
            side: inn.battingSide,
            playerName: picked.nonStriker!,
            addToOwnedSquad:
                !LocalEventStore.isPlaceholderPlayerName(picked.nonStriker!),
          );
          nonStrikerId = nsRes?.playerId;
          updatedCfg = nsRes?.config ?? updatedCfg;
        }

        final bowlerRes = await store.addPlayerToMatchSide(
          widget.matchId,
          side: inn.bowlingSide,
          playerName: picked.bowler,
          addToOwnedSquad:
              !LocalEventStore.isPlaceholderPlayerName(picked.bowler),
        );
        final bowlerId = bowlerRes?.playerId;
        updatedCfg = bowlerRes?.config ?? updatedCfg;

        if (strikerId == null ||
            strikerId.isEmpty ||
            bowlerId == null ||
            bowlerId.isEmpty) {
          throw StateError('Could not resolve opening players.');
        }

        if (updatedCfg != null &&
            (inn.inningsNumber == 1 || inn.inningsNumber == 2)) {
          updatedCfg = inn.inningsNumber == 1
              ? updatedCfg.copyWith(
                  openingStriker1Id: strikerId,
                  openingNonStriker1Id: nonStrikerId,
                  openingBowler1Id: bowlerId,
                )
              : updatedCfg.copyWith(
                  openingStriker2Id: strikerId,
                  openingNonStriker2Id: nonStrikerId,
                  openingBowler2Id: bowlerId,
                );
          await store.saveMatch(updatedCfg);
        }

        final updatedEvents = await store.getBallEvents(widget.matchId);
        if (!mounted) return;
        setState(() {
          if (updatedCfg != null) _config = updatedCfg;
          _events = updatedEvents;
          if (inn.inningsNumber >= 3) {
            _manualStriker = strikerId;
            _manualNonStriker = nonStrikerId;
            _manualBowler = bowlerId;
          } else {
            _manualStriker = null;
            _manualNonStriker = null;
            _manualBowler = null;
          }
        });
        applied = true;
        _syncInBackground();
      },
    );
    return applied;
  }

  Future<void> _openSelectNextBatterSheet(
    DerivedMatchState state, {
    bool forNonStriker = false,
  }) async {
    final inn = state.activeInnings;
    final activeInningsEvents = _events
        .where((e) => !e.voided && e.inningsNumber == inn.inningsNumber)
        .toList();
    BallEvent? lastWicket;
    for (final e in activeInningsEvents.reversed) {
      if (e.isWicket && (e.nextBatterId == null || e.nextBatterId!.isEmpty)) {
        lastWicket = e;
        break;
      }
    }
    final isOpeningSlot = lastWicket == null && activeInningsEvents.isEmpty;
    await showNextBatterSheet(
      context,
      state,
      title: isOpeningSlot
          ? (forNonStriker
              ? 'Select non-striker · ${inn.battingTeam}'
              : 'Select striker · ${inn.battingTeam}')
          : null,
      placeholderFallback:
          isOpeningSlot ? (forNonStriker ? 'Batter 2' : 'Batter 1') : null,
      onConfirm: (picked) async {
        final res = await LocalEventStore.instance.addPlayerToMatchSide(
          widget.matchId,
          side: inn.battingSide,
          playerName: picked,
          addToOwnedSquad: !LocalEventStore.isPlaceholderPlayerName(picked),
        );
        var updatedCfg = res?.config;
        final pickedId = res?.playerId;
        if (pickedId == null || pickedId.isEmpty) return;

        if (lastWicket != null) {
          await LocalEventStore.instance.updateBallEvent(
            lastWicket.copyWith(nextBatterId: pickedId),
          );
        } else if (isOpeningSlot &&
            (inn.inningsNumber == 1 || inn.inningsNumber == 2)) {
          final base = updatedCfg ?? _config;
          if (base != null) {
            if (inn.inningsNumber == 1) {
              updatedCfg = forNonStriker
                  ? base.copyWith(openingNonStriker1Id: pickedId)
                  : base.copyWith(openingStriker1Id: pickedId);
            } else {
              updatedCfg = forNonStriker
                  ? base.copyWith(openingNonStriker2Id: pickedId)
                  : base.copyWith(openingStriker2Id: pickedId);
            }
            await LocalEventStore.instance.saveMatch(updatedCfg);
          }
        }

        final updatedEvents =
            await LocalEventStore.instance.getBallEvents(widget.matchId);
        if (!mounted) return;
        setState(() {
          if (updatedCfg != null) _config = updatedCfg;
          _events = updatedEvents;
          if (isOpeningSlot && inn.inningsNumber >= 3) {
            if (forNonStriker) {
              _manualNonStriker = pickedId;
            } else {
              _manualStriker = pickedId;
            }
          }
        });
        _syncInBackground();
      },
    );
  }

  List<({String id, String name})> _fieldersForInnings(
    DerivedMatchState state,
    int inningsNumber,
  ) {
    final inn = state.inningsByNumber(inningsNumber);
    final bowlingSide =
        inn.battingSide == MatchSide.a ? MatchSide.b : MatchSide.a;
    final seen = <String>{};
    final out = <({String id, String name})>[];
    void add(String id) {
      if (id.isEmpty || !seen.add(id)) return;
      final name = state.resolvedPlayerNames[id]?.trim() ?? '';
      if (name.isEmpty) return;
      out.add((id: id, name: name));
    }

    for (final id in state.config.rosterIdsForSide(bowlingSide)) {
      add(id);
    }
    for (final bw in inn.bowlers) {
      add(bw.playerId);
    }
    return out;
  }

  Future<void> _openEditBallSheet(BallEvent ball) async {
    HapticFeedback.selectionClick();
    final state = _matchState;
    final names = state?.resolvedPlayerNames ??
        LocalEventStore.instance.directory.playerNamesById;
    final fielders = state != null
        ? _fieldersForInnings(state, ball.inningsNumber)
        : const <({String id, String name})>[];
    final result = await showEditBallSheet(
      context,
      ball,
      playerNamesById: names,
      fielders: fielders,
    );
    if (result == null) return;
    switch (result) {
      case EditBallDelete():
        await LocalEventStore.instance.voidBallById(ball.id);
      case EditBallSave():
        await LocalEventStore.instance.updateBallEvent(result.applyTo(ball));
    }
    final updated = await LocalEventStore.instance.getBallEvents(widget.matchId);
    if (!mounted) return;
    setState(() => _events = updated);
    _syncInBackground();
    _showSnack('Ball updated. Scorecard recalculated.');
  }

  Future<void> _startSuperOver(
    DerivedMatchState state, {
    int targetInnings = 3,
  }) async {
    final cfg = state.config;
    // ICC Super Over rule: team that batted 2nd in regulation bats 1st (inn 3);
    // team that batted 1st in regulation chases (inn 4).
    final batFirstSide =
        targetInnings == 3 ? cfg.battingSecondSide : cfg.battingFirstSide;
    final batSecondSide =
        targetInnings == 3 ? cfg.battingFirstSide : cfg.battingSecondSide;
    final batFirst = cfg.teamNameForSide(batFirstSide);
    final batSecond = cfg.teamNameForSide(batSecondSide);

    List<String> mergeTeamPlayers(MatchSide side) {
      final seen = <String>{};
      final out = <String>[];
      void add(String name) {
        final t = name.trim();
        if (t.isEmpty || LocalEventStore.isPlaceholderPlayerName(t)) return;
        if (seen.add(t.toLowerCase())) out.add(t);
      }
      for (final id in cfg.rosterIdsForSide(side)) {
        add(state.resolvedPlayerNames[id] ?? '');
      }
      for (final inn in state.allInnings) {
        if (inn.battingSide == side) {
          for (final b in inn.batters) {
            add(b.name);
          }
        }
        if (inn.bowlingSide == side) {
          for (final bw in inn.bowlers) {
            add(bw.name);
          }
        }
      }
      return out;
    }

    final batFirstRoster = mergeTeamPlayers(batFirstSide);
    final batSecondRoster = mergeTeamPlayers(batSecondSide);

    var striker =
        batFirstRoster.isNotEmpty ? batFirstRoster[0] : 'Batter 1';
    var nonStriker =
        batFirstRoster.length > 1 ? batFirstRoster[1] : 'Batter 2';
    var bowler =
        batSecondRoster.isNotEmpty ? batSecondRoster[0] : 'Bowler 1';

    Future<String?> pickPlayer({
      required BuildContext sheetCtx,
      required String title,
      required String current,
      required List<String> roster,
      String? excludeName,
    }) async {
      final candidates = roster
          .where(
            (p) =>
                excludeName == null ||
                p.toLowerCase() != excludeName.toLowerCase(),
          )
          .toList();
      if (candidates.isEmpty) {
        return _promptCustomSuperOverPlayer(sheetCtx, title, current);
      }
      const customSentinel = '__custom__';
      final picked = await showCreaseOptionPicker<String>(
        sheetCtx,
        title: title,
        selectedValue: candidates.contains(current) ? current : '',
        options: [
          for (final p in candidates) (value: p, label: p, subtitle: null),
          const (
            value: customSentinel,
            label: '+ Add player',
            subtitle: 'Someone not in this squad',
          ),
        ],
      );
      if (picked == null) return null;
      if (picked == customSentinel) {
        if (!sheetCtx.mounted) return null;
        return _promptCustomSuperOverPlayer(sheetCtx, title, '');
      }
      return picked;
    }

    final targetRuns =
        targetInnings == 4 && state.innings3 != null ? state.innings3!.totalRuns + 1 : null;

    final confirmed = await showCreaseSheet<bool>(
      context: context,
      wrapInGlass: false,
      builder: (ctx) {
        final c = ctx.crease;
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            Widget selectorRow({
              required String label,
              required String value,
              required VoidCallback onTap,
            }) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: Theme.of(ctx).textTheme.labelMedium?.copyWith(
                          color: c.inkSecondary,
                        ),
                  ),
                  const SizedBox(height: 6),
                  CreasePressable(
                    onTap: onTap,
                    borderRadius: BorderRadius.circular(CreaseRadius.control),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      decoration: BoxDecoration(
                        color: c.surfaceKey,
                        borderRadius:
                            BorderRadius.circular(CreaseRadius.control),
                        border: Border.all(color: c.hairline),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              value,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(ctx).textTheme.bodyLarge,
                            ),
                          ),
                          Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 20,
                            color: c.inkSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            }

            return Container(
              decoration: BoxDecoration(
                color: c.surfaceSheet,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(CreaseRadius.sheet),
                ),
                border: Border.all(color: c.hairline),
              ),
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                20 + MediaQuery.paddingOf(ctx).bottom,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CreaseSheetHeader(
                      title: targetInnings == 3
                          ? 'Super Over'
                          : 'Super Over Chase',
                      subtitle: targetInnings == 3
                          ? '1 over · 2 wickets all-out · $batFirst bats first'
                          : '$batFirst need ${targetRuns ?? 1} in 1 over · 2 wickets',
                    ),
                    const SizedBox(height: 14),
                    selectorRow(
                      label: '$batFirst — Striker',
                      value: striker,
                      onTap: () async {
                        final chosen = await pickPlayer(
                          sheetCtx: ctx,
                          title: '$batFirst — Striker',
                          current: striker,
                          roster: batFirstRoster,
                          excludeName: nonStriker,
                        );
                        if (chosen != null) {
                          setModalState(() => striker = chosen);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    selectorRow(
                      label: '$batFirst — Non-striker',
                      value: nonStriker,
                      onTap: () async {
                        final chosen = await pickPlayer(
                          sheetCtx: ctx,
                          title: '$batFirst — Non-striker',
                          current: nonStriker,
                          roster: batFirstRoster,
                          excludeName: striker,
                        );
                        if (chosen != null) {
                          setModalState(() => nonStriker = chosen);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    selectorRow(
                      label: '$batSecond — Bowler',
                      value: bowler,
                      onTap: () async {
                        final chosen = await pickPlayer(
                          sheetCtx: ctx,
                          title: '$batSecond — Bowler',
                          current: bowler,
                          roster: batSecondRoster,
                        );
                        if (chosen != null) {
                          setModalState(() => bowler = chosen);
                        }
                      },
                    ),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: c.pitchGreen,
                        foregroundColor: c.onPitchGreen,
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: () => Navigator.pop(ctx, true),
                      icon: const Icon(Icons.bolt_rounded, size: 19),
                      label: Text(
                        targetInnings == 3
                            ? 'Start Super Over'
                            : 'Start Super Over chase',
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (confirmed != true || !mounted) return;

    final sRes = await LocalEventStore.instance.addPlayerToMatchSide(
      widget.matchId,
      side: batFirstSide,
      playerName: striker,
      addToOwnedSquad: !LocalEventStore.isPlaceholderPlayerName(striker),
    );
    final nsRes = await LocalEventStore.instance.addPlayerToMatchSide(
      widget.matchId,
      side: batFirstSide,
      playerName: nonStriker,
      addToOwnedSquad: !LocalEventStore.isPlaceholderPlayerName(nonStriker),
    );
    final bwRes = await LocalEventStore.instance.addPlayerToMatchSide(
      widget.matchId,
      side: batSecondSide,
      playerName: bowler,
      addToOwnedSquad: !LocalEventStore.isPlaceholderPlayerName(bowler),
    );
    if (!mounted) return;
    setState(() {
      if (bwRes != null) _config = bwRes.config;
      _forcedInnings = targetInnings;
      _manualStriker = sRes?.playerId;
      _manualNonStriker = nsRes?.playerId;
      _manualBowler = bwRes?.playerId;
    });
  }

  Future<String?> _promptCustomSuperOverPlayer(
    BuildContext context,
    String title,
    String initial,
  ) async {
    final ctrl = TextEditingController(text: initial);
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 48,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            hintText: 'Player name',
            counterText: '',
          ),
          onSubmitted: (v) {
            final t = v.trim();
            if (t.isNotEmpty) Navigator.pop(ctx, t);
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final t = ctrl.text.trim();
              if (t.isNotEmpty) Navigator.pop(ctx, t);
            },
            child: const Text('Select'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    return res;
  }

  Future<void> _shareMatchSummary(DerivedMatchState state) async {
    await MatchSummaryPoster.shareMatch(state);
  }

  Future<void> _declareCurrentInnings(DerivedMatchState state) async {
    final ok = await confirmDeclareInningsDialog(context, state);
    if (!ok) return;
    final innNum = state.activeInnings.inningsNumber;
    final updatedDeclared = {...state.config.declaredInnings, innNum}.toList();
    final updated = state.config.copyWith(declaredInnings: updatedDeclared);
    await LocalEventStore.instance.saveMatch(updated);
    if (!mounted) return;
    setState(() => _config = updated);
    _syncInBackground();
  }

  Future<void> _enforceFollowOn(DerivedMatchState state) async {
    final updated = state.config.copyWith(followOnEnforced: true);
    await LocalEventStore.instance.saveMatch(updated);
    if (!mounted) return;
    setState(() {
      _config = updated;
      _forcedInnings = 3;
    });
    _syncInBackground();
  }

  void _showSnack(String message) {
    showCreaseToast(context, message);
  }

  bool get _isGuestAccount => !isSignedInAccount();

  Future<void> _openProfileToBackup() async {
    final done = await showCreaseAuthSheet(
      context,
      title: 'Back up your match',
      subtitle:
          'Sign in to save this scorecard, get a live share link, and keep your career stats.',
    );
    if (done != null && mounted) {
      showCreaseToast(context, done);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.crease;

    if (_loading) {
      return Scaffold(
        backgroundColor: c.ground,
        body: const SafeArea(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CreaseSkeletonBox(height: 44),
                SizedBox(height: 24),
                CreaseSkeletonBox(height: 92),
                SizedBox(height: 18),
                CreaseSkeletonBox(height: 160),
                Spacer(),
                CreaseSkeletonBox(height: 240),
              ],
            ),
          ),
        ),
      );
    }

    final state = _matchState;
    if (state == null) {
      return Scaffold(
        backgroundColor: c.ground,
        appBar: AppBar(title: const Text('Match not found')),
        body: const Center(child: Text('Could not load match.')),
      );
    }

    final inn = state.activeInnings;
    final strikerStats = inn.batterByName(inn.striker);
    final nonStrikerStats = inn.batterByName(inn.nonStriker);
    final bowlerStats = inn.bowlerByName(inn.currentBowler);

    final currentOver = inn.overs.isNotEmpty ? inn.overs.last : null;
    final previousOver =
        inn.overs.length >= 2 ? inn.overs[inn.overs.length - 2] : null;

    // Last wicket in current over (borrowed from Comp C for instant context)
    BallEvent? recentWicket;
    if (currentOver != null) {
      for (final b in currentOver.balls.reversed) {
        if (b.isWicket) {
          recentWicket = b;
          break;
        }
      }
    }

    return Scaffold(
      backgroundColor: c.ground,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // 1. Top App Bar
            TopMatchBar(
              title: state.config.title,
              formatLabel: state.config.formatLabel,
              isLive: state.status == MatchStatus.live &&
                  !MatchSummary.fromDerived(state).isStaleLive(state.config),
              isPaused:
                  MatchSummary.fromDerived(state).isStaleLive(state.config),
              isPublicLive: state.config.isPublicLive,
              onBack: () => Navigator.of(context).maybePop(),
              onOptions: () => _openMatchOptionsSheet(state),
              onScorecard: () async {
                await _persistChain;
                if (!context.mounted) return;
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ScorecardScreen(matchId: widget.matchId),
                  ),
                );
                _load();
              },
            ),

            // 1b. Offline / pending-sync status pill (signed-in accounts only)
            ValueListenableBuilder<({bool syncing, bool offline})>(
              valueListenable: _syncUi,
              builder: (_, syncState, _) => ScoringSyncPill(
                unsyncedCount: state.unsyncedCount,
                isSyncing: syncState.syncing,
                showOffline: !_isGuestAccount && syncState.offline,
                onRetry: () => _syncInBackground(showFeedback: true),
              ),
            ),

            // 1c. Free Hit indicator (limited-overs, after a no-ball)
            AnimatedSize(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 160),
              curve: Curves.easeOutCubic,
              child: inn.isFreeHit
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 2),
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: c.pitchGreen,
                            borderRadius:
                                BorderRadius.circular(CreaseRadius.pill),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.bolt_rounded,
                                size: 14,
                                color: c.onPitchGreen,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'FREE HIT · Run out only',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelMedium
                                    ?.copyWith(
                                      color: c.onPitchGreen,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.4,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),

            // 2. Scoreboard Area (scrollable safeguard for large font scales)
            Expanded(
              child: Stack(
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      return SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: constraints.maxHeight - 6,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                          // Monumental scoreboard + right-aligned chase stack
                          Padding(
                            padding: const EdgeInsets.only(top: 2, bottom: 0),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          CreaseTeamBadge(
                                            name: inn.battingTeam,
                                            teamId: _config?.teamIdForSide(
                                              inn.battingSide,
                                            ),
                                            size: 22,
                                            highlighted: true,
                                          ),
                                          const SizedBox(width: 8),
                                          Flexible(
                                            child: Text(
                                              inn.battingTeam,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleSmall
                                                  ?.copyWith(
                                                    color: c.pitchGreen,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                          ),
                                          if (!state.config.isTestMatch &&
                                              inn.inningsNumber >= 3) ...[
                                            const SizedBox(width: 6),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: c.pitchGreenSoft,
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                'SUPER OVER',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .labelMedium
                                                    ?.copyWith(
                                                      fontSize: 9.5,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      letterSpacing: 0.5,
                                                      color: c.pitchGreen,
                                                    ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Semantics(
                                        liveRegion: true,
                                        excludeSemantics: true,
                                        label:
                                            '${inn.battingTeam} ${inn.totalRuns} for ${inn.wickets} in ${inn.oversText} overs',
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment:
                                              AlignmentDirectional.centerStart,
                                          child: ClipRect(
                                          child: AnimatedSwitcher(
                                            duration: MediaQuery
                                                    .disableAnimationsOf(context)
                                                ? Duration.zero
                                                : const Duration(
                                                    milliseconds: 220,
                                                  ),
                                            switchInCurve: Curves.easeOutCubic,
                                            switchOutCurve: Curves.easeInCubic,
                                            transitionBuilder:
                                                (child, animation) {
                                              if (MediaQuery
                                                  .disableAnimationsOf(
                                                context,
                                              )) {
                                                return child;
                                              }
                                              final currentKey = ValueKey(
                                                '${inn.totalRuns}/${inn.wickets}',
                                              );
                                              final isIncoming =
                                                  child.key == currentKey;
                                              final dir = _scoreRollReverse
                                                  ? -1.0
                                                  : 1.0;
                                              final slide = Tween<Offset>(
                                                begin: isIncoming
                                                    ? Offset(0, 0.24 * dir)
                                                    : Offset(0, -0.24 * dir),
                                                end: Offset.zero,
                                              ).animate(animation);
                                              return FadeTransition(
                                                opacity: animation,
                                                child: SlideTransition(
                                                  position: slide,
                                                  child: child,
                                                ),
                                              );
                                            },
                                            child: ValueListenableBuilder<
                                                ({
                                                  String label,
                                                  String? detail,
                                                  _BroadcastCueTone tone,
                                                  int seq,
                                                })?>(
                                              key: ValueKey(
                                                '${inn.totalRuns}/${inn.wickets}',
                                              ),
                                              valueListenable: _eventCue,
                                              builder: (_, cue, _) {
                                                final targetRunsColor =
                                                    switch (cue?.tone) {
                                                  _BroadcastCueTone.boundary =>
                                                    c.pitchGreen,
                                                  _BroadcastCueTone.wicket =>
                                                    c.wicketRed,
                                                  _BroadcastCueTone.milestone =>
                                                    c.milestoneGold,
                                                  null => c.inkPrimary,
                                                };
                                                return TweenAnimationBuilder<
                                                    Color?>(
                                                  tween: ColorTween(
                                                    end: targetRunsColor,
                                                  ),
                                                  duration: MediaQuery
                                                          .disableAnimationsOf(
                                                    context,
                                                  )
                                                      ? Duration.zero
                                                      : const Duration(
                                                          milliseconds: 220,
                                                        ),
                                                  curve: Curves.easeOutCubic,
                                                  builder: (_, animColor, _) =>
                                                      Text.rich(
                                                    TextSpan(
                                                      children: [
                                                        TextSpan(
                                                          text:
                                                              '${inn.totalRuns}',
                                                          style:
                                                              creaseNumeralStyle(
                                                            fontSize: (inn
                                                                        .isFreeHit &&
                                                                    recentWicket !=
                                                                        null)
                                                                ? 52
                                                                : 60,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            letterSpacing: -1.6,
                                                            height: 0.98,
                                                            color: animColor ??
                                                                targetRunsColor,
                                                          ),
                                                        ),
                                                        TextSpan(
                                                          text:
                                                              '/${inn.wickets}',
                                                          style:
                                                              creaseNumeralStyle(
                                                            fontSize: (inn
                                                                        .isFreeHit &&
                                                                    recentWicket !=
                                                                        null)
                                                                ? 40
                                                                : 46,
                                                            fontWeight:
                                                                FontWeight.w500,
                                                            letterSpacing: -0.8,
                                                            height: 0.98,
                                                            color:
                                                                c.inkSecondary,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                );
                                              },
                                            ),
                                          ),
                                        ),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${inn.oversText}${inn.oversLimit > 0 ? ' / ${inn.oversLimit}' : ''} ov · Extras ${inn.wides + inn.noBalls + inn.byes + inn.legByes}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium
                                            ?.copyWith(fontSize: 13),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Flexible(
                                  flex: 2,
                                  child: Align(
                                    alignment: AlignmentDirectional.centerEnd,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment:
                                          AlignmentDirectional.centerEnd,
                                      child: ChaseOrRateStack(
                                        innings: inn,
                                        status: state.status,
                                        isTestMatch: state.config.isTestMatch,
                                        leadTrailText: state.leadTrailText,
                                        resultSummary: state.resultSummary,
                                        onShare: () =>
                                            _shareMatchSummary(state),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Live Crease Table (Batters + Bowler)
                          LiveCreaseCard(
                            strikerEmpty: inn.striker.isEmpty,
                            nonStrikerEmpty: inn.nonStriker.isEmpty,
                            isLastManStanding: inn.isLastManStanding,
                            maxOversPerBowler: state.config.maxOversPerBowler,
                            striker: strikerStats,
                            nonStriker: nonStrikerStats,
                            bowler: bowlerStats,
                            needsNewBowler: _needsNewBowler(inn),
                            isOpeningSelection:
                                inn.legalBalls == 0 && inn.wickets == 0,
                            onSwapStrike: _swapStrike,
                            onSelectNextBatter: () =>
                                _openSelectNextBatterSheet(
                              state,
                              forNonStriker: false,
                            ),
                            onSelectNonStriker: () =>
                                _openSelectNextBatterSheet(
                              state,
                              forNonStriker: true,
                            ),
                            onSelectNextBowler: () => _promptNewBowler(inn),
                          ),

                          // Horizontal over timeline
                          OverTimeline(
                            previousOver: previousOver,
                            currentOver: currentOver,
                            recentWicket: recentWicket,
                            hideEmptySlots:
                                state.status == MatchStatus.completed,
                            playerNamesById: state.resolvedPlayerNames,
                            onBallTap: _openEditBallSheet,
                          ),

                          if (state.config.isTestMatch &&
                              state.status == MatchStatus.live &&
                              inn.inningsNumber < 4)
                            Align(
                              alignment: Alignment.center,
                              child: TextButton(
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                ),
                                onPressed: () => _declareCurrentInnings(state),
                                child: Text(
                                  'Declare innings',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelMedium
                                      ?.copyWith(color: c.pitchGreen),
                                ),
                              ),
                            ),

                        ],
                      ),
                    ),
                  );
                },
              ),
                  Positioned(
                    top: 6,
                    left: 20,
                    right: 20,
                    child: ValueListenableBuilder<
                        ({
                          String label,
                          String? detail,
                          _BroadcastCueTone tone,
                          int seq,
                        })?>(
                      valueListenable: _eventCue,
                      builder: (ctx, cue, _) {
                        return ValueListenableBuilder<
                            ({BallEvent ball, int seq})?>(
                          valueListenable: _lastUndoneBall,
                          builder: (ctx, undone, _) {
                            final disableAnim =
                                MediaQuery.disableAnimationsOf(ctx);
                            final Widget overlayChild;
                            if (cue != null) {
                              overlayChild = IgnorePointer(
                                key: ValueKey('cue-${cue.seq}'),
                                child: Center(
                                  child: _BroadcastEventPill(
                                    label: cue.label,
                                    detail: cue.detail,
                                    tone: cue.tone,
                                  ),
                                ),
                              );
                            } else if (undone != null) {
                              overlayChild = Center(
                                key: ValueKey('undo-${undone.seq}'),
                                child: _UndoRedoPill(
                                  shortMark: undone.ball.shortMark,
                                  onRedo: _redoLastUndoneBall,
                                ),
                              );
                            } else {
                              overlayChild = const SizedBox.shrink(
                                key: ValueKey('overlay-empty'),
                              );
                            }
                            return AnimatedSwitcher(
                              duration: disableAnim
                                  ? Duration.zero
                                  : const Duration(milliseconds: 190),
                              switchInCurve: Curves.easeOutCubic,
                              switchOutCurve: Curves.easeInCubic,
                              transitionBuilder: (child, anim) {
                                if (disableAnim) return child;
                                return FadeTransition(
                                  opacity: anim,
                                  child: SlideTransition(
                                    position: Tween<Offset>(
                                      begin: const Offset(0, -0.25),
                                      end: Offset.zero,
                                    ).animate(anim),
                                    child: ScaleTransition(
                                      scale: Tween<double>(
                                        begin: 0.94,
                                        end: 1.0,
                                      ).animate(anim),
                                      child: child,
                                    ),
                                  ),
                                );
                              },
                              child: overlayChild,
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),

            // 3. Raised Scoring Pad / Innings Break / Match Complete / Handed Over
            AnimatedSize(
              alignment: Alignment.bottomCenter,
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              child: AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 240),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: _handedOverToOther
                  ? HandedOverSheet(
                      key: const ValueKey('handed-over'),
                      reclaiming: _reclaiming,
                      onReclaim: _reclaimScoring,
                    )
                  : state.status == MatchStatus.inningsBreak
                      ? InningsBreakSheet(
                          key: const ValueKey('innings-break'),
                          state: state,
                          onStartNextInnings: () {
                            if (!state.config.isTestMatch &&
                                state.activeInningsNumber == 3) {
                              _startSuperOver(state, targetInnings: 4);
                              return;
                            }
                            setState(
                              () => _forcedInnings =
                                  state.activeInningsNumber + 1,
                            );
                          },
                          onHandOver: () =>
                              showHandOverScoringSheet(context, state),
                          onEnforceFollowOn: state.canEnforceFollowOn
                              ? () => _enforceFollowOn(state)
                              : null,
                          onUndoLastBall: _undoLastBall,
                        )
                  : state.status == MatchStatus.completed
                      ? MatchCompleteSheet(
                          key: const ValueKey('match-complete'),
                          state: state,
                          onPlaySuperOver: !state.config.isTestMatch &&
                                  state.innings3 == null &&
                                  (state.resultSummary?.toLowerCase() ==
                                      'match tied')
                              ? () => _startSuperOver(state, targetInnings: 3)
                              : null,
                          onShare: () => _shareMatchSummary(state),
                          onViewScorecard: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    ScorecardScreen(matchId: widget.matchId),
                              ),
                            );
                            _load();
                          },
                          onUndoLastBall: _undoLastBall,
                          onDone: () => Navigator.of(context).maybePop(),
                          onPlayerTap: (name) {
                            String? tappedPid;
                            for (final e in state.resolvedPlayerNames.entries) {
                              if (e.value == name) {
                                tappedPid = e.key;
                                break;
                              }
                            }
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => PlayerProfileScreen(
                                  playerName: name,
                                  playerId: tappedPid,
                                ),
                              ),
                            );
                          },
                          onSignInToBackup:
                              _isGuestAccount ? _openProfileToBackup : null,
                        )
                      : GlassScoringSheet(
                          key: const ValueKey('keypad'),
                          onRunTap: (runs) => _recordBall(runsOffBat: runs),
                          onExtraTap: _handleExtraTap,
                          onExtraLongPress: _openExtrasSheet,
                          onWicketTap: () => _openWicketSheet(),
                          onRunOutTap: () => _openWicketSheet(
                            initialType: WicketType.runOut,
                          ),
                          onUndoTap: _undoLastBall,
                        ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _BroadcastCueTone { boundary, wicket, milestone }

class _BroadcastEventPill extends StatelessWidget {
  const _BroadcastEventPill({
    required this.label,
    required this.tone,
    this.detail,
  });

  final String label;
  final String? detail;
  final _BroadcastCueTone tone;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, Color badgeBg, Color badgeFg, IconData icon) =
        switch (tone) {
      _BroadcastCueTone.boundary => (
          const Color(0xFF0A261B),
          Colors.white,
          CreaseColors.pitchGreenDark,
          const Color(0xFF07120D),
          Icons.bolt_rounded,
        ),
      _BroadcastCueTone.wicket => (
          CreaseColors.wicketRed,
          Colors.white,
          CreaseColors.onWicketRedDark,
          Colors.white,
          Icons.sports_cricket_rounded,
        ),
      _BroadcastCueTone.milestone => (
          const Color(0xFF101417),
          CreaseColors.heroInkPrimaryDark,
          CreaseColors.milestoneGoldDark,
          CreaseColors.onMilestoneGoldDark,
          Icons.emoji_events_rounded,
        ),
    };

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 12, color: badgeFg),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: creaseNumeralStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: badgeFg,
                  ),
                ),
              ],
            ),
          ),
          if (detail != null && detail!.isNotEmpty) ...[
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                detail!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: fg.withValues(alpha: 0.94),
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _UndoRedoPill extends StatelessWidget {
  const _UndoRedoPill({
    required this.shortMark,
    required this.onRedo,
  });

  final String shortMark;
  final VoidCallback onRedo;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;

    return Semantics(
      button: true,
      label: 'Redo undone delivery $shortMark',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onRedo,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: Center(
            widthFactor: 1,
            child: Material(
              color: c.heroSurface,
              borderRadius: BorderRadius.circular(999),
              elevation: 0,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onRedo,
                borderRadius: BorderRadius.circular(999),
                child: Container(
                padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: c.heroHairline),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.22),
                      blurRadius: 14,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.undo_rounded,
                      size: 14,
                      color: c.heroInkSecondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Undid ($shortMark)',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: c.heroInkPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: c.heroAccentGreen,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'Redo',
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              color: c.onPitchGreen,
                              fontWeight: FontWeight.w800,
                              fontSize: 11.5,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
