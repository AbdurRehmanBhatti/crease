import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../../data/local_event_store.dart';
import '../../domain/models.dart';
import '../../domain/team_profile.dart';
import '../../theme/crease_theme.dart';
import '../../widgets/crease_ui.dart';
import '../../widgets/match_rules_section.dart';
import '../auth/auth_sheet.dart';
import '../live/widgets/live_broadcast_toggle.dart';
import '../scorecard/pre_match_view.dart';
import 'sheets/match_team_picker_sheet.dart';
import 'sheets/opening_player_picker_sheet.dart';
import 'widgets/new_match_widgets.dart';

/// Opens the full-screen New Match / Schedule Match creator.
Future<MatchConfig?> showQuickMatchSheet(
  BuildContext context, {
  Map<String, List<String>>? initialKnownTeams,
  String? defaultMyTeamName,
  bool initialScheduleMode = false,
}) {
  return Navigator.of(context).push<MatchConfig>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => NewMatchScreen(
        initialKnownTeams: initialKnownTeams,
        defaultMyTeamName: defaultMyTeamName,
        initialScheduleMode: initialScheduleMode,
      ),
    ),
  );
}

class NewMatchScreen extends StatefulWidget {
  const NewMatchScreen({
    super.key,
    this.initialKnownTeams,
    this.defaultMyTeamName,
    this.initialScheduleMode = false,
  });

  final Map<String, List<String>>? initialKnownTeams;
  final String? defaultMyTeamName;
  final bool initialScheduleMode;

  @override
  State<NewMatchScreen> createState() => _NewMatchScreenState();
}

class _NewMatchScreenState extends State<NewMatchScreen> {
  static const _uuid = Uuid();
  final _strikerCtrl = TextEditingController();
  final _nonStrikerCtrl = TextEditingController();
  final _bowlerCtrl = TextEditingController();
  final _customOversCtrl = TextEditingController(text: '30');
  final _venueCtrl = TextEditingController();

  String? _teamA;
  String? _teamB;
  String? _teamAId;
  String? _teamBId;
  String? _teamALocation;
  String? _teamBLocation;
  List<String> _teamARoster = const [];
  List<String> _teamBRoster = const [];
  List<PlayerProfile> _teamASquad = const [];
  List<PlayerProfile> _teamBSquad = const [];
  Map<String, List<String>> _knownTeams = {};
  Set<String> _savedTeamIds = {};
  Map<String, String> _savedTeamIdByLowerName = {};
  Map<String, String> _savedTeamLocationByLowerName = {};
  int _overs = 6;
  int _playersPerSide = 11;
  bool _lastManStands = false;
  int? _maxOversPerBowler;
  MatchSide? _tossWinnerSide;
  bool _isCustomOvers = false;
  bool _isTestMatch = false;
  bool _showPlayers = false;
  bool _isPublicLive = false;
  bool _isScheduleMode = false;
  double _swapIconTurns = 0;
  DateTime _scheduledAt = defaultMatchScheduleDateTime();

  @override
  void initState() {
    super.initState();
    _isScheduleMode = widget.initialScheduleMode;
    if (widget.initialKnownTeams != null) {
      _knownTeams = {
        for (final e in widget.initialKnownTeams!.entries)
          e.key: List<String>.from(e.value),
      };
    }
    final myTeam = widget.defaultMyTeamName?.trim();
    if (myTeam != null && myTeam.isNotEmpty) {
      _teamA = myTeam;
      final roster = _knownTeams[myTeam] ?? const [];
      _teamARoster = List<String>.from(roster);
    }
    _loadKnownTeams();
  }

  Future<void> _loadKnownTeams() async {
    final results = await Future.wait([
      LocalEventStore.instance.listKnownTeamRosters(),
      LocalEventStore.instance.listTeams(),
    ]);
    final teams = results[0] as Map<String, List<String>>;
    final savedTeams = results[1] as List<TeamProfile>;
    if (!mounted) return;
    final savedIds = <String>{};
    final idByLower = <String, String>{};
    final locByLower = <String, String>{};
    for (final t in savedTeams) {
      final name = t.name.trim();
      final loc = t.location?.trim();
      savedIds.add(t.id);
      if (name.isNotEmpty) {
        idByLower.putIfAbsent(name.toLowerCase(), () => t.id);
        if (loc != null && loc.isNotEmpty) {
          locByLower.putIfAbsent(name.toLowerCase(), () => loc);
        }
      }
    }
    setState(() {
      _knownTeams = teams;
      _savedTeamIds = savedIds;
      _savedTeamIdByLowerName = idByLower;
      _savedTeamLocationByLowerName = locByLower;
      if (_teamA != null) {
        final key = _teamA!.trim().toLowerCase();
        _teamAId ??= idByLower[key];
        _teamALocation ??= locByLower[key];
        if (_teamARoster.isEmpty) {
          _teamARoster = List<String>.from(_knownTeams[_teamA!] ?? const []);
        }
      }
    });
  }

  void _swapTeams() {
    if (_teamA == null && _teamB == null) return;
    setState(() {
      final prevA = _teamA;
      final prevAId = _teamAId;
      final prevALoc = _teamALocation;
      final prevARoster = _teamARoster;
      final prevASquad = _teamASquad;
      _teamA = _teamB;
      _teamAId = _teamBId;
      _teamALocation = _teamBLocation;
      _teamARoster = _teamBRoster;
      _teamASquad = _teamBSquad;
      _teamB = prevA;
      _teamBId = prevAId;
      _teamBLocation = prevALoc;
      _teamBRoster = prevARoster;
      _teamBSquad = prevASquad;
      if (_tossWinnerSide != null) {
        _tossWinnerSide =
            _tossWinnerSide == MatchSide.a ? MatchSide.b : MatchSide.a;
      }
      _strikerCtrl.clear();
      _nonStrikerCtrl.clear();
      _bowlerCtrl.clear();
    });
  }

  Future<void> _openTeamPicker({required bool isBatting}) async {
    final picked = await showMatchTeamPickerSheet(
      context,
      isBatting: isBatting,
      isScheduleMode: _isScheduleMode,
      otherSideName: isBatting ? _teamB : _teamA,
      otherSideId: isBatting ? _teamBId : _teamAId,
      knownTeams: _knownTeams,
      savedTeamIds: _savedTeamIds,
      savedTeamIdByLowerName: _savedTeamIdByLowerName,
      savedTeamLocationByLowerName: _savedTeamLocationByLowerName,
    );
    if (picked == null || !mounted) return;
    final roster = List<String>.from(picked.players);
    final finalPickedName = picked.name.trim();

    setState(() {
      if (isBatting) {
        _teamA = finalPickedName;
        _teamAId = picked.id;
        _teamALocation = picked.location;
        _teamARoster = roster;
        _teamASquad = picked.squad;
        _strikerCtrl.clear();
        _nonStrikerCtrl.clear();
      } else {
        _teamB = finalPickedName;
        _teamBId = picked.id;
        _teamBLocation = picked.location;
        _teamBRoster = roster;
        _teamBSquad = picked.squad;
        _bowlerCtrl.clear();
      }
    });
  }

  Future<void> _openOpeningPlayerPicker({
    required String title,
    required String? teamName,
    required List<String> roster,
    required TextEditingController controller,
    String? excludePlayer,
    required bool isBattingSide,
  }) async {
    final picked = await showOpeningPlayerPickerSheet(
      context,
      title: title,
      teamName: teamName,
      roster: roster,
      currentPlayer: controller.text,
      excludePlayer: excludePlayer,
    );
    if (picked == null || picked.trim().isEmpty || !mounted) return;
    final clean = picked.trim();
    setState(() {
      controller.text = clean;
      final targetRoster = isBattingSide ? _teamARoster : _teamBRoster;
      if (!targetRoster.any((p) => p.toLowerCase() == clean.toLowerCase())) {
        final updated = [...targetRoster, clean];
        if (isBattingSide) {
          _teamARoster = updated;
        } else {
          _teamBRoster = updated;
        }
      }
    });
  }

  @override
  void dispose() {
    _strikerCtrl.dispose();
    _nonStrikerCtrl.dispose();
    _bowlerCtrl.dispose();
    _customOversCtrl.dispose();
    _venueCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickScheduleDate() async {
    final now = DateTime.now();
    final initial = _scheduledAt.isBefore(now.subtract(const Duration(days: 1)))
        ? now
        : _scheduledAt;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365 * 2)),
    );
    if (date == null || !mounted) return;
    setState(() {
      _scheduledAt = DateTime(
        date.year,
        date.month,
        date.day,
        _scheduledAt.hour,
        _scheduledAt.minute,
      );
    });
  }

  Future<void> _pickScheduleTime() async {
    final tod = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_scheduledAt),
    );
    if (tod == null || !mounted) return;
    setState(() {
      _scheduledAt = DateTime(
        _scheduledAt.year,
        _scheduledAt.month,
        _scheduledAt.day,
        tod.hour,
        tod.minute,
      );
    });
  }

  String get _openingPlayersPreview {
    final s = _strikerCtrl.text.trim();
    final ns = _nonStrikerCtrl.text.trim();
    final bw = _bowlerCtrl.text.trim();
    final batters = [if (s.isNotEmpty) s, if (ns.isNotEmpty) ns].join(', ');
    if (batters.isEmpty && bw.isEmpty) {
      return 'Pick from squad, or set on the scoring pad';
    }
    if (batters.isNotEmpty && bw.isNotEmpty) return '$batters · $bw';
    return batters.isNotEmpty ? batters : bw;
  }

  int get _resolvedOvers {
    if (!_isCustomOvers) return _overs;
    final parsed = int.tryParse(_customOversCtrl.text.trim()) ?? 20;
    return parsed.clamp(1, 450);
  }

  String _formatForOvers(int overs) => switch (overs) {
        20 => 'T20',
        10 => 'T10',
        50 => 'ODI',
        _ => '${overs}OV',
      };

  void _start() {
    final teamA = _teamA?.trim() ?? '';
    final teamB = _teamB?.trim() ?? '';
    if (teamA.isEmpty || teamB.isEmpty) return;
    final oversLimit = _isTestMatch ? 0 : _resolvedOvers;

    final striker = _strikerCtrl.text.trim();
    final nonStriker = _nonStrikerCtrl.text.trim();
    final bowler = _bowlerCtrl.text.trim();

    final dir = LocalEventStore.instance.directory;
    final adHoc = <String, String>{};

    String? resolveIdForSide(
      String name,
      String? teamId,
      List<PlayerProfile> remoteSquad,
    ) {
      final clean = name.trim();
      if (clean.isEmpty) return null;
      final cleanLower = clean.toLowerCase();
      if (teamId != null && teamId.isNotEmpty) {
        final match = dir
            .activePlayersForTeam(teamId)
            .where((p) => p.displayName.trim().toLowerCase() == cleanLower)
            .firstOrNull;
        if (match != null) return match.id;
      }
      final remoteMatch = remoteSquad
          .where((p) => p.displayName.trim().toLowerCase() == cleanLower)
          .firstOrNull;
      if (remoteMatch != null) {
        adHoc[remoteMatch.id] = remoteMatch.displayName.trim();
        return remoteMatch.id;
      }
      for (final e in adHoc.entries) {
        if (e.value.trim().toLowerCase() == cleanLower) return e.key;
      }
      final newId = _uuid.v4();
      adHoc[newId] = clean;
      return newId;
    }

    List<String> resolveSquadIds(
      String? teamId,
      List<PlayerProfile> remoteSquad,
    ) {
      if (teamId != null && teamId.isNotEmpty) {
        final localIds =
            dir.activePlayersForTeam(teamId).map((p) => p.id).toList();
        if (localIds.isNotEmpty) return localIds;
      }
      if (remoteSquad.isNotEmpty) {
        for (final p in remoteSquad) {
          final clean = p.displayName.trim();
          if (clean.isNotEmpty) {
            adHoc.putIfAbsent(p.id, () => clean);
          }
        }
        return remoteSquad.map((p) => p.id).toList();
      }
      return <String>[];
    }

    final squadAIds = resolveSquadIds(_teamAId, _teamASquad);
    final squadBIds = resolveSquadIds(_teamBId, _teamBSquad);

    final striker1Id = resolveIdForSide(striker, _teamAId, _teamASquad);
    final nonStriker1Id = resolveIdForSide(nonStriker, _teamAId, _teamASquad);
    final bowler1Id = resolveIdForSide(bowler, _teamBId, _teamBSquad);

    final rosterAIds = <String>[
      ...squadAIds,
      if (striker1Id != null && !squadAIds.contains(striker1Id)) striker1Id,
      if (nonStriker1Id != null && !squadAIds.contains(nonStriker1Id))
        nonStriker1Id,
    ];
    final rosterBIds = <String>[
      ...squadBIds,
      if (bowler1Id != null && !squadBIds.contains(bowler1Id)) bowler1Id,
    ];

    final explicitVenue = _venueCtrl.text.trim();
    final resolvedVenue = explicitVenue.isNotEmpty
        ? explicitVenue
        : ((_teamALocation != null && _teamALocation!.trim().isNotEmpty)
            ? _teamALocation!.trim()
            : ((_teamBLocation != null && _teamBLocation!.trim().isNotEmpty)
                ? _teamBLocation!.trim()
                : null));

    final config = MatchConfig(
      id: _uuid.v4(),
      teamA: teamA,
      teamB: teamB,
      teamAId: _teamAId,
      teamBId: _teamBId,
      battingFirstSide: MatchSide.a,
      tossWinnerSide: _isScheduleMode ? null : _tossWinnerSide,
      tossDecision: (_isScheduleMode || _tossWinnerSide == null)
          ? null
          : (_tossWinnerSide == MatchSide.a
              ? TossDecision.bat
              : TossDecision.bowl),
      oversLimit: oversLimit,
      playersPerSide: _playersPerSide,
      lastManStands: _lastManStands,
      maxOversPerBowler: _isTestMatch ? null : _maxOversPerBowler,
      formatLabel: _isTestMatch ? 'TEST' : _formatForOvers(oversLimit),
      openingStriker1Id: _isScheduleMode ? null : striker1Id,
      openingNonStriker1Id: _isScheduleMode ? null : nonStriker1Id,
      openingBowler1Id: _isScheduleMode ? null : bowler1Id,
      teamAPlayerIds: rosterAIds,
      teamBPlayerIds: rosterBIds,
      adHocPlayers: adHoc,
      isTestMatch: _isTestMatch,
      visibility: _isPublicLive
          ? BroadcastVisibility.public
          : BroadcastVisibility.unlisted,
      venue: resolvedVenue,
      scheduledAt: _isScheduleMode ? _scheduledAt : null,
      createdAt: DateTime.now(),
    );
    Navigator.pop(context, config);
  }

  Future<void> _togglePublicLive(bool goPublic) async {
    if (goPublic && !isSignedInAccount()) {
      final ok = await requireSignedInAccount(
        context,
        title: 'Sign in to broadcast live',
        subtitle:
            'Public matches sync live to the Crease Live tab under your account.',
      );
      if (!ok || !mounted) return;
    }
    setState(() => _isPublicLive = goPublic);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final canStart = _teamA != null && _teamB != null;

    Widget formatChip({
      required String label,
      required bool selected,
      required VoidCallback onTap,
    }) {
      return Builder(
        builder: (chipCtx) => ChoiceChip(
          label: Text(label),
          selected: selected,
          showCheckmark: false,
          selectedColor: c.pitchGreen,
          backgroundColor: c.surfaceGlass,
          labelStyle: TextStyle(
            color: selected ? c.onPitchGreen : c.inkPrimary,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
          side: BorderSide(
            color: selected ? c.pitchGreen : c.hairline,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(CreaseRadius.control),
          ),
          onSelected: (_) {
            onTap();
            Scrollable.ensureVisible(
              chipCtx,
              duration: MediaQuery.disableAnimationsOf(chipCtx)
                  ? Duration.zero
                  : const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              alignment: 0.5,
            );
          },
        ),
      );
    }

    return Scaffold(
      backgroundColor: c.ground,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Close',
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(_isScheduleMode ? 'Schedule match' : 'New match'),
        centerTitle: false,
      ),
      body: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(0, 8, 0, 28),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CreaseSegmentedControl<bool>(
                  selected: _isScheduleMode,
                  onChanged: (v) {
                    setState(() {
                      _isScheduleMode = v;
                      if (v && _venueCtrl.text.trim().isEmpty) {
                        final defaultLoc = _teamALocation?.trim() ??
                            _teamBLocation?.trim() ??
                            '';
                        if (defaultLoc.isNotEmpty) {
                          _venueCtrl.text = defaultLoc;
                        }
                      }
                    });
                  },
                  items: const [
                    (
                      value: false,
                      label: 'Play now',
                      icon: Icons.play_arrow_rounded,
                    ),
                    (
                      value: true,
                      label: 'Schedule',
                      icon: Icons.event_rounded,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: TeamSelectorTile(
                          label: _isScheduleMode ? 'Team A' : 'Batting first',
                          teamName: _teamA,
                          teamId: _teamAId,
                          subtitle: (_teamA != null &&
                                  _teamB != null &&
                                  _teamA!.trim().toLowerCase() ==
                                      _teamB!.trim().toLowerCase())
                              ? _teamALocation
                              : null,
                          onTap: () => _openTeamPicker(isBatting: true),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Center(
                          child: IconButton(
                            tooltip: 'Swap teams',
                            visualDensity: VisualDensity.compact,
                            onPressed: (_teamA != null || _teamB != null)
                                ? () {
                                    HapticFeedback.selectionClick();
                                    setState(() => _swapIconTurns += 0.5);
                                    _swapTeams();
                                  }
                                : null,
                            icon: AnimatedRotation(
                              turns: _swapIconTurns,
                              duration: MediaQuery.disableAnimationsOf(context)
                                  ? Duration.zero
                                  : const Duration(milliseconds: 220),
                              curve: Curves.easeOutCubic,
                              child: Icon(
                                Icons.swap_horiz_rounded,
                                size: 20,
                                color: (_teamA != null || _teamB != null)
                                    ? c.inkPrimary
                                    : c.inkSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: TeamSelectorTile(
                          label: _isScheduleMode ? 'Team B' : 'Bowling first',
                          teamName: _teamB,
                          teamId: _teamBId,
                          subtitle: (_teamA != null &&
                                  _teamB != null &&
                                  _teamA!.trim().toLowerCase() ==
                                      _teamB!.trim().toLowerCase())
                              ? _teamBLocation
                              : null,
                          onTap: () => _openTeamPicker(isBatting: false),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_isScheduleMode) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: QuickScheduleTile(
                          label: 'Match date',
                          value: MatchConfig.formatScheduledFull(_scheduledAt)
                              .split(' · ')
                              .first,
                          icon: Icons.calendar_today_rounded,
                          onTap: _pickScheduleDate,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: QuickScheduleTile(
                          label: 'Start time',
                          value: MatchConfig.formatTime12h(_scheduledAt),
                          icon: Icons.schedule_rounded,
                          onTap: _pickScheduleTime,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _venueCtrl,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: c.surfaceGlass,
                      labelText: 'Venue / Ground (optional)',
                      hintText: 'e.g. Bahria Town Phase 7',
                      prefixIcon:
                          const Icon(Icons.location_on_outlined, size: 20),
                    ),
                  ),
                ] else if (canStart) ...[
                  const SizedBox(height: 12),
                  QuickTossRow(
                    teamA: _teamA!,
                    teamB: _teamB!,
                    tossWinnerSide: _tossWinnerSide,
                    onSelect: (side) => setState(() {
                      _tossWinnerSide = _tossWinnerSide == side ? null : side;
                    }),
                  ),
                ],
                const SizedBox(height: 20),
                Text(
                  'Format / overs',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                for (final entry in const [
                  (5, '5'),
                  (6, '6'),
                  (8, '8'),
                  (10, 'T10'),
                  (20, 'T20'),
                  (50, 'ODI (50)'),
                ]) ...[
                  formatChip(
                    label: entry.$2,
                    selected: !_isTestMatch &&
                        !_isCustomOvers &&
                        _overs == entry.$1,
                    onTap: () => setState(() {
                      _isTestMatch = false;
                      _isCustomOvers = false;
                      _overs = entry.$1;
                    }),
                  ),
                  const SizedBox(width: 8),
                ],
                formatChip(
                  label: 'Test (4 inn)',
                  selected: _isTestMatch,
                  onTap: () => setState(() {
                    _isTestMatch = true;
                    _isCustomOvers = false;
                  }),
                ),
                const SizedBox(width: 8),
                formatChip(
                  label: 'Custom',
                  selected: !_isTestMatch && _isCustomOvers,
                  onTap: () => setState(() {
                    _isTestMatch = false;
                    _isCustomOvers = true;
                  }),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!_isTestMatch && _isCustomOvers) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _customOversCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(3),
                    ],
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: c.surfaceGlass,
                      labelText: 'Custom overs per innings',
                      errorText: () {
                        final raw = _customOversCtrl.text.trim();
                        if (raw.isEmpty) return 'Enter overs (1–450)';
                        final parsed = int.tryParse(raw);
                        if (parsed == null || parsed < 1 || parsed > 450) {
                          return 'Must be between 1 and 450 overs';
                        }
                        return null;
                      }(),
                      hintText: 'e.g. 15, 25, 40',
                    ),
                  ),
                ],
                if (!_isScheduleMode) ...[
                  const SizedBox(height: 16),
                  Container(
                    decoration: BoxDecoration(
                      color: c.surfaceGlass,
                      borderRadius: BorderRadius.circular(CreaseRadius.control),
                      border: Border.all(color: c.hairline),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        CreasePressable(
                          onTap: () =>
                              setState(() => _showPlayers = !_showPlayers),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            'Opening players',
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleSmall
                                                ?.copyWith(
                                                  color: c.inkPrimary,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            'Optional',
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelSmall
                                                ?.copyWith(
                                                  color: c.inkSecondary,
                                                ),
                                          ),
                                        ],
                                      ),
                                      if (!_showPlayers) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          _openingPlayersPreview,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(color: c.inkSecondary),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                Icon(
                                  _showPlayers
                                      ? Icons.keyboard_arrow_up_rounded
                                      : Icons.keyboard_arrow_down_rounded,
                                  size: 20,
                                  color: c.inkSecondary,
                                ),
                              ],
                            ),
                          ),
                        ),
                        AnimatedSize(
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 180),
                          curve: Curves.easeOutCubic,
                          alignment: Alignment.topCenter,
                          child: _showPlayers
                              ? Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Divider(height: 1, color: c.hairline),
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        12,
                                        10,
                                        12,
                                        12,
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: PlayerSelectorField(
                                                  label: 'Striker',
                                                  playerName:
                                                      _strikerCtrl.text.trim(),
                                                  placeholder: 'Select batter',
                                                  onTap: () =>
                                                      _openOpeningPlayerPicker(
                                                    title: 'Select striker',
                                                    teamName: _teamA,
                                                    roster: _teamARoster,
                                                    controller: _strikerCtrl,
                                                    excludePlayer:
                                                        _nonStrikerCtrl.text,
                                                    isBattingSide: true,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: PlayerSelectorField(
                                                  label: 'Non-striker',
                                                  playerName: _nonStrikerCtrl
                                                      .text
                                                      .trim(),
                                                  placeholder: 'Select batter',
                                                  onTap: () =>
                                                      _openOpeningPlayerPicker(
                                                    title: 'Select non-striker',
                                                    teamName: _teamA,
                                                    roster: _teamARoster,
                                                    controller: _nonStrikerCtrl,
                                                    excludePlayer:
                                                        _strikerCtrl.text,
                                                    isBattingSide: true,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 10),
                                          PlayerSelectorField(
                                            label: 'Opening bowler',
                                            playerName: _bowlerCtrl.text.trim(),
                                            placeholder: 'Select bowler',
                                            onTap: () =>
                                                _openOpeningPlayerPicker(
                                              title: 'Select opening bowler',
                                              teamName: _teamB,
                                              roster: _teamBRoster,
                                              controller: _bowlerCtrl,
                                              isBattingSide: false,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                MatchRulesSection(
                  playersPerSide: _playersPerSide,
                  lastManStands: _lastManStands,
                  maxOversPerBowler: _maxOversPerBowler,
                  oversLimit: _isTestMatch ? 0 : _resolvedOvers,
                  isTestMatch: _isTestMatch,
                  fillColor: c.surfaceGlass,
                  onPlayersPerSideChanged: (v) =>
                      setState(() => _playersPerSide = v),
                  onLastManStandsChanged: (v) =>
                      setState(() => _lastManStands = v),
                  onMaxOversPerBowlerChanged: (v) =>
                      setState(() => _maxOversPerBowler = v),
                ),
                const SizedBox(height: 12),
                LiveBroadcastToggleTile(
                  isPublic: _isPublicLive,
                  isScheduled: _isScheduleMode,
                  fillColor: c.surfaceGlass,
                  onChanged: _togglePublicLive,
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: c.surfaceSheet,
          border: Border(top: BorderSide(color: c.hairline)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (canStart) ...[
                  Text(
                    '${_isTestMatch ? 'Test match' : '$_resolvedOvers overs'} · $_playersPerSide players · ${_teamA!.trim()} vs ${_teamB!.trim()}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: c.inkSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                  ),
                  const SizedBox(height: 8),
                ],
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: canStart ? _start : null,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        !canStart
                            ? 'Select both teams to continue'
                            : (_isScheduleMode
                                ? 'Schedule match'
                                : 'Start scoring'),
                      ),
                      if (canStart) ...[
                        const SizedBox(width: 6),
                        const Icon(Icons.arrow_forward_rounded, size: 18),
                      ],
                    ],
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
