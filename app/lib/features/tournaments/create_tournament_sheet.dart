import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../../data/local_event_store.dart';
import '../../domain/models.dart';
import '../../domain/tournament_engine.dart';
import '../../theme/crease_theme.dart';
import '../../widgets/crease_ui.dart';
import '../../widgets/match_rules_section.dart';
import '../live/widgets/live_broadcast_toggle.dart';

/// Opens the full-screen New Tournament creator.
Future<Tournament?> showCreateTournamentSheet(BuildContext context) {
  return Navigator.of(context).push<Tournament>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => const CreateTournamentScreen(),
    ),
  );
}

class CreateTournamentScreen extends StatefulWidget {
  const CreateTournamentScreen({super.key});

  @override
  State<CreateTournamentScreen> createState() => _CreateTournamentScreenState();
}

class _CreateTournamentScreenState extends State<CreateTournamentScreen> {
  static const _uuid = Uuid();
  final _nameCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _customOversCtrl = TextEditingController(text: '30');
  DateTime? _startDate;
  DateTime? _endDate;
  Set<String> _existingTournamentNames = {};
  String? _nameError;
  int _overs = 10;
  int _playersPerSide = 11;
  bool _lastManStands = false;
  int? _maxOversPerBowler;
  bool _isCustomOvers = false;
  bool _isTestMatch = false;
  TournamentStructure _structure = TournamentStructure.leagueKnockout;
  int _roundsPerPair = 1;
  int _knockoutQualifiers = 4;
  bool _isPublicLive = false;
  bool _creating = false;
  String? _submitError;

  @override
  void initState() {
    super.initState();
    _loadExistingNames();
  }

  Future<void> _loadExistingNames() async {
    final tournaments = await LocalEventStore.instance.listTournaments();
    if (!mounted) return;
    setState(() {
      _existingTournamentNames =
          tournaments.map((t) => t.name.trim().toLowerCase()).toSet();
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _locationCtrl.dispose();
    _customOversCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool isStart}) async {
    final now = DateTime.now();
    final initial = isStart
        ? (_startDate ?? now)
        : (_endDate ?? _startDate ?? now);
    final firstDate = isStart
        ? DateTime(now.year - 2)
        : (_startDate ?? DateTime(now.year - 2));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(firstDate) ? firstDate : initial,
      firstDate: firstDate,
      lastDate: DateTime(now.year + 5),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _startDate = picked;
        if (_endDate != null && _endDate!.isBefore(picked)) {
          _endDate = picked;
        }
      } else {
        _endDate = picked;
      }
    });
  }

  int get _resolvedOvers {
    if (_isTestMatch) return 0;
    if (!_isCustomOvers) return _overs;
    final parsed = int.tryParse(_customOversCtrl.text.trim()) ?? 20;
    return parsed.clamp(1, 450);
  }

  String _formatForOvers(int overs) => switch (overs) {
        0 => 'TEST',
        20 => 'T20',
        10 => 'T10',
        50 => 'ODI',
        _ => '${overs}OV',
      };

  String _summaryText() {
    if (_structure == TournamentStructure.open) {
      return 'Flexible schedule with live Points Table & NRR';
    }
    if (_structure == TournamentStructure.knockout) {
      return 'Single-elimination bracket with auto-byes';
    }
    final koText = switch (_knockoutQualifiers) {
      4 => ' + Semis & Final',
      2 => ' + Final',
      _ => ' (league only)',
    };
    return '$_roundsPerPair× round-robin$koText';
  }

  Future<void> _create() async {
    if (_creating) return;
    final name = _nameCtrl.text.trim().isEmpty
        ? 'Sunday Cup'
        : _nameCtrl.text.trim();
    if (_existingTournamentNames.contains(name.toLowerCase())) {
      setState(() {
        _nameError =
            'You already have "$name" — try adding a year or season.';
      });
      return;
    }

    FocusScope.of(context).unfocus();
    HapticFeedback.lightImpact();
    setState(() {
      _creating = true;
      _submitError = null;
    });

    final oversLimit = _resolvedOvers;
    final loc = _locationCtrl.text.trim();
    final tournament = Tournament(
      id: _uuid.v4(),
      name: name,
      location: loc.isEmpty ? null : loc,
      startDate: _startDate,
      endDate: _endDate,
      oversLimit: oversLimit,
      playersPerSide: _playersPerSide,
      lastManStands: _lastManStands,
      maxOversPerBowler: _isTestMatch ? null : _maxOversPerBowler,
      formatLabel: _formatForOvers(oversLimit),
      entries: const [],
      structure: _structure,
      roundsPerPair: _roundsPerPair,
      knockoutQualifiers:
          _structure == TournamentStructure.leagueKnockout
              ? _knockoutQualifiers
              : 0,
      visibility: _isPublicLive
          ? BroadcastVisibility.public
          : BroadcastVisibility.unlisted,
      createdAt: DateTime.now(),
    );

    try {
      await LocalEventStore.instance.saveTournament(tournament);
      await LocalEventStore.instance
          .syncTournamentToSupabase(tournament.id)
          .timeout(const Duration(seconds: 6), onTimeout: () {});
      if (!mounted) return;
      Navigator.pop(context, tournament);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _creating = false;
        _submitError = 'Could not create tournament. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final canCreate = _nameCtrl.text.trim().isNotEmpty;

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
          side: BorderSide(color: selected ? c.pitchGreen : c.hairline),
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

    return PopScope(
      canPop: !_creating,
      child: Scaffold(
        backgroundColor: c.ground,
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.close_rounded),
            onPressed: _creating ? null : () => Navigator.of(context).pop(),
          ),
          title: const Text('New tournament'),
          centerTitle: false,
        ),
        body: AbsorbPointer(
          absorbing: _creating,
          child: AnimatedOpacity(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 160),
            opacity: _creating ? 0.55 : 1.0,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(0, 10, 0, 28),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _nameCtrl,
                        autofocus: true,
                        maxLength: 60,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: c.surfaceGlass,
                          labelText: 'Tournament name',
                          hintText: 'e.g. Ramadan Night Cup 2026',
                          counterText: '',
                          errorText: _nameError,
                        ),
                        onChanged: (_) => setState(() => _nameError = null),
                        onSubmitted: (_) {
                          if (canCreate) _create();
                        },
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Tournament format',
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                      const SizedBox(height: 8),
                      CreaseSegmentedControl<TournamentStructure>(
                        selected: _structure,
                        onChanged: (v) => setState(() => _structure = v),
                        items: const [
                          (
                            value: TournamentStructure.leagueKnockout,
                            label: 'League + KO',
                            icon: null,
                          ),
                          (
                            value: TournamentStructure.knockout,
                            label: 'Knockout',
                            icon: null,
                          ),
                          (
                            value: TournamentStructure.open,
                            label: 'Open',
                            icon: null,
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Format / overs per match',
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
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: c.surfaceGlass,
                            labelText: 'Custom overs per innings',
                            hintText: 'e.g. 15, 25, 40',
                          ),
                        ),
                      ],
                      if (_structure == TournamentStructure.leagueKnockout) ...[
                        const SizedBox(height: 18),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'League rounds',
                                    style:
                                        Theme.of(context).textTheme.labelMedium,
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      for (final entry in const [
                                        (1, '1×'),
                                        (2, '2×'),
                                      ])
                                        ChoiceChip(
                                          label: Text(entry.$2),
                                          selected: _roundsPerPair == entry.$1,
                                          showCheckmark: false,
                                          selectedColor: c.pitchGreen,
                                          backgroundColor: c.surfaceGlass,
                                          labelStyle: TextStyle(
                                            color: _roundsPerPair == entry.$1
                                                ? c.onPitchGreen
                                                : c.inkPrimary,
                                            fontWeight:
                                                _roundsPerPair == entry.$1
                                                    ? FontWeight.w700
                                                    : FontWeight.w500,
                                          ),
                                          side: BorderSide(
                                            color: _roundsPerPair == entry.$1
                                                ? c.pitchGreen
                                                : c.hairline,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              CreaseRadius.control,
                                            ),
                                          ),
                                          onSelected: (_) => setState(
                                            () => _roundsPerPair = entry.$1,
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Knockout stage',
                                    style:
                                        Theme.of(context).textTheme.labelMedium,
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      _koChip(context, value: 4, label: 'Top 4'),
                                      _koChip(context, value: 2, label: 'Final'),
                                      _koChip(context, value: 0, label: 'None'),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 18),
                      TextField(
                        controller: _locationCtrl,
                        maxLength: 80,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: c.surfaceGlass,
                          labelText: 'Venue or city (optional)',
                          hintText: 'e.g. Model Town Ground, Lahore',
                          counterText: '',
                          prefixIcon:
                              const Icon(Icons.location_on_outlined, size: 19),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _DatePill(
                              label: 'Start date',
                              value: _startDate != null
                                  ? Tournament.formatShortDate(_startDate!)
                                  : null,
                              onTap: () => _pickDate(isStart: true),
                              onClear: _startDate == null
                                  ? null
                                  : () => setState(() => _startDate = null),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _DatePill(
                              label: 'End date',
                              value: _endDate != null
                                  ? Tournament.formatShortDate(_endDate!)
                                  : null,
                              onTap: () => _pickDate(isStart: false),
                              onClear: _endDate == null
                                  ? null
                                  : () => setState(() => _endDate = null),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      MatchRulesSection(
                        title: 'Tournament rules',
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
                        isTournament: true,
                        fillColor: c.surfaceGlass,
                        onChanged: (v) => setState(() => _isPublicLive = v),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: c.surfaceSheet,
            border: Border(top: BorderSide(color: c.hairlineSubtle)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_submitError != null) ...[
                    Text(
                      _submitError!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: c.wicketRed,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Row(
                    children: [
                      Icon(
                        Icons.calendar_today_outlined,
                        size: 14,
                        color: c.pitchGreen,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _summaryText(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: c.inkSecondary,
                                    fontWeight: FontWeight.w500,
                                  ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _creating ? c.pitchGreen : null,
                      foregroundColor: _creating ? c.onPitchGreen : null,
                      disabledBackgroundColor:
                          _creating ? c.pitchGreen : c.surfaceKey,
                      disabledForegroundColor:
                          _creating ? c.onPitchGreen : c.inkSecondary,
                      minimumSize: const Size.fromHeight(52),
                    ),
                    onPressed: (canCreate && !_creating) ? _create : null,
                    child: _creating
                        ? Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: c.onPitchGreen,
                                ),
                              ),
                              const SizedBox(width: 10),
                              const Text('Creating tournament…'),
                            ],
                          )
                        : const Text('Create tournament'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _koChip(
    BuildContext context, {
    required int value,
    required String label,
  }) {
    final c = context.crease;
    final selected = _knockoutQualifiers == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: c.pitchGreen,
      backgroundColor: c.surfaceGlass,
      labelStyle: TextStyle(
        color: selected ? c.onPitchGreen : c.inkPrimary,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
      side: BorderSide(color: selected ? c.pitchGreen : c.hairline),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CreaseRadius.control),
      ),
      onSelected: (_) => setState(() => _knockoutQualifiers = value),
    );
  }
}

class _DatePill extends StatelessWidget {
  const _DatePill({
    required this.label,
    required this.value,
    required this.onTap,
    this.onClear,
  });

  final String label;
  final String? value;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final hasValue = value != null;
    return Material(
      color: c.surfaceGlass,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CreaseRadius.control),
        side: BorderSide(
          color: hasValue ? c.pitchGreen.withValues(alpha: 0.45) : c.hairline,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
          children: [
            Icon(
              Icons.calendar_today_outlined,
              size: 15,
              color: hasValue ? c.pitchGreen : c.inkSecondary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                value ?? label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: hasValue ? c.inkPrimary : c.inkSecondary,
                      fontWeight:
                          hasValue ? FontWeight.w600 : FontWeight.w400,
                    ),
              ),
            ),
            if (onClear != null)
              IconButton(
                tooltip: 'Clear date',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                onPressed: onClear,
                icon: Icon(
                  Icons.close_rounded,
                  size: 16,
                  color: c.inkSecondary,
                ),
              ),
          ],
          ),
        ),
      ),
    );
  }
}
