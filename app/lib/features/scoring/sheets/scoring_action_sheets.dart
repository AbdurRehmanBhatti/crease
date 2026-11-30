import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/models.dart';
import '../../../theme/crease_theme.dart';
import '../../../widgets/crease_ui.dart';
import '../../../widgets/glass_surface.dart';
import '../widgets/scoring_keypad_sheet.dart';

class WicketSheetResult {
  const WicketSheetResult({
    required this.wicketType,
    required this.deliveryExtra,
    required this.completedRuns,
    required this.dismissedBatter,
    required this.selectedFielder,
    required this.customFielder,
  });

  final WicketType wicketType;
  final ExtraType deliveryExtra;
  final int completedRuns;
  final String dismissedBatter;
  final String? selectedFielder;
  final String customFielder;

  String? get finalFielder =>
      customFielder.isNotEmpty ? customFielder : selectedFielder;
}

Future<String?> showNextBowlerSheet(
  BuildContext context, {
  required DerivedInningsState innings,
  required MatchConfig? config,
  Map<String, String> playerNamesById = const {},
  String? title,
  String? placeholderFallback,
  Future<void> Function(String bowlerName)? onConfirm,
}) async {
  final controller = TextEditingController();
  final rosterSet = <String>{
    if (config != null)
      for (final id in config.rosterIdsForSide(innings.bowlingSide))
        config.resolvePlayerName(id, playerNamesById),
    ...innings.bowlers.map((b) => b.name),
  }
    ..removeWhere((n) => n.trim().isEmpty)
    ..remove(innings.currentBowler);
  final availableBowlers = rosterSet.toList();
  final maxOvers = config?.maxOversPerBowler;
  final eligibleBowlers = <String>[];
  final quotaReachedBowlers = <String>[];
  for (final name in availableBowlers) {
    final stats = innings.bowlerByName(name);
    if (maxOvers != null && stats.legalBalls >= maxOvers * 6) {
      quotaReachedBowlers.add(name);
    } else {
      eligibleBowlers.add(name);
    }
  }

  String bowlerChipLabel(String name) {
    final stats = innings.bowlerByName(name);
    if (stats.legalBalls == 0) return name;
    if (maxOvers != null) return '$name · ${stats.oversText}/$maxOvers';
    return '$name · ${stats.oversText}';
  }

  var saving = false;
  String? savingName;
  String? errorText;

  try {
    return await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final c = ctx.crease;
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            Future<void> submitPick(String name) async {
              final clean = name.trim();
              if (clean.isEmpty || saving) return;
              HapticFeedback.selectionClick();
              if (onConfirm == null) {
                Navigator.pop(ctx, clean);
                return;
              }
              FocusScope.of(ctx).unfocus();
              setModalState(() {
                saving = true;
                savingName = clean;
                errorText = null;
              });
              try {
                await onConfirm(clean);
                if (ctx.mounted) Navigator.pop(ctx, clean);
              } catch (_) {
                if (ctx.mounted) {
                  setModalState(() {
                    saving = false;
                    savingName = null;
                    errorText = 'Could not update bowler. Please try again.';
                  });
                }
              }
            }

            return PopScope(
              canPop: !saving,
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(ctx).viewInsets.bottom,
                ),
                child: GlassSurface(
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(24)),
                  fillColor: c.surfaceSheet,
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                  child: AbsorbPointer(
                    absorbing: saving,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          CreaseSheetHeader(
                            title: title ??
                                'Select next bowler · ${innings.bowlingTeam}',
                          ),
                          const SizedBox(height: 12),
                          if (eligibleBowlers.isNotEmpty) ...[
                            Text(
                              maxOvers != null
                                  ? 'Available bowlers (max $maxOvers ov each)'
                                  : 'Available bowlers',
                              style: Theme.of(ctx).textTheme.labelMedium,
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final name in eligibleBowlers)
                                  Opacity(
                                    opacity:
                                        saving && savingName != name ? 0.45 : 1,
                                    child: ActionChip(
                                      avatar: saving && savingName == name
                                          ? SizedBox(
                                              width: 14,
                                              height: 14,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: c.pitchGreen,
                                              ),
                                            )
                                          : null,
                                      label: Text(bowlerChipLabel(name)),
                                      backgroundColor:
                                          saving && savingName == name
                                              ? c.pitchGreenSoft
                                              : c.surfaceKey,
                                      side: BorderSide(
                                        color: c.pitchGreen,
                                        width: 1,
                                      ),
                                      labelStyle: TextStyle(
                                        color: c.inkPrimary,
                                        fontWeight: FontWeight.w500,
                                      ),
                                      onPressed: () => submitPick(name),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (quotaReachedBowlers.isNotEmpty &&
                              maxOvers != null) ...[
                            Text(
                              'Quota complete ($maxOvers ov max)',
                              style: Theme.of(ctx)
                                  .textTheme
                                  .labelMedium
                                  ?.copyWith(color: c.wicketRed),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final name in quotaReachedBowlers)
                                  Opacity(
                                    opacity:
                                        saving && savingName != name ? 0.45 : 1,
                                    child: ActionChip(
                                      avatar: saving && savingName == name
                                          ? SizedBox(
                                              width: 14,
                                              height: 14,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: c.wicketRed,
                                              ),
                                            )
                                          : null,
                                      label: Text(bowlerChipLabel(name)),
                                      backgroundColor: c.wicketRedSoft
                                          .withValues(alpha: 0.45),
                                      side: BorderSide(
                                        color:
                                            c.wicketRed.withValues(alpha: 0.45),
                                        width: 1,
                                      ),
                                      labelStyle: TextStyle(
                                        color: c.wicketRed,
                                        fontWeight: FontWeight.w500,
                                      ),
                                      onPressed: () async {
                                        final allow = await showDialog<bool>(
                                          context: ctx,
                                          builder: (dCtx) => AlertDialog(
                                            title: const Text(
                                              'Bowler quota reached',
                                            ),
                                            content: Text(
                                              '$name has already bowled $maxOvers of $maxOvers overs. Allow them to bowl another over anyway?',
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(dCtx, false),
                                                child: const Text('Cancel'),
                                              ),
                                              FilledButton(
                                                onPressed: () =>
                                                    Navigator.pop(dCtx, true),
                                                child:
                                                    const Text('Bowl anyway'),
                                              ),
                                            ],
                                          ),
                                        );
                                        if (allow == true && ctx.mounted) {
                                          await submitPick(name);
                                        }
                                      },
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                          ],
                          // Show who just bowled as muted/disabled so it's clear why they can't bowl back-to-back overs
                          if (innings.legalBalls > 0 &&
                              innings.currentBowler.isNotEmpty) ...[
                            Text(
                              'Bowled previous over',
                              style: Theme.of(ctx).textTheme.labelMedium,
                            ),
                            const SizedBox(height: 6),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Opacity(
                                opacity: 0.45,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: c.pillMutedBg,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: c.hairline),
                                  ),
                                  child: Text(
                                    '${innings.currentBowler} · ${innings.bowlerByName(innings.currentBowler).figuresText}',
                                    style: Theme.of(ctx).textTheme.labelMedium,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],
                          TextField(
                            controller: controller,
                            enabled: !saving,
                            textCapitalization: TextCapitalization.words,
                            decoration: InputDecoration(
                              hintText: '+ Add new bowler',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onSubmitted: (val) => submitPick(val),
                          ),
                          if (errorText != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              errorText!,
                              style: Theme.of(ctx)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: c.wicketRed,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          ValueListenableBuilder<TextEditingValue>(
                            valueListenable: controller,
                            builder: (_, val, _) {
                              final trimmed = val.text.trim();
                              final isSavingCustom =
                                  saving && savingName == trimmed;
                              return FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: c.pitchGreen,
                                  foregroundColor: c.onPitchGreen,
                                  disabledBackgroundColor: isSavingCustom
                                      ? c.pitchGreen
                                      : null,
                                  disabledForegroundColor: isSavingCustom
                                      ? c.onPitchGreen
                                      : null,
                                  minimumSize: const Size.fromHeight(48),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                onPressed: (trimmed.isEmpty || saving)
                                    ? null
                                    : () => submitPick(trimmed),
                                child: isSavingCustom
                                    ? Row(
                                        mainAxisSize: MainAxisSize.min,
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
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
                                          const Text('Applying bowler…'),
                                        ],
                                      )
                                    : const Text('Add & select bowler'),
                              );
                            },
                          ),
                          if (placeholderFallback != null) ...[
                            const SizedBox(height: 6),
                            TextButton(
                              onPressed: saving
                                  ? null
                                  : () => submitPick(placeholderFallback),
                              child: Text(
                                saving && savingName == placeholderFallback
                                    ? 'Applying…'
                                    : 'Skip & use "$placeholderFallback"',
                                style: TextStyle(color: c.inkSecondary),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  } finally {
    Future<void>.delayed(const Duration(milliseconds: 500), controller.dispose);
  }
}

Future<int?> showExtrasRunsSheet(BuildContext context, ExtraType type) {
  final isPenaltyExtra = type == ExtraType.wide || type == ExtraType.noBall;
  final options = switch (type) {
    ExtraType.noBall => [0, 1, 2, 3, 4, 6],
    ExtraType.wide => [0, 1, 2, 3, 4],
    _ => [1, 2, 3, 4],
  };

  return showModalBottomSheet<int>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final c = ctx.crease;
      return GlassSurface(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        fillColor: c.surfaceSheet,
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: c.hairline,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              isPenaltyExtra
                  ? '${type.displayLabel} (+1 penalty): additional runs?'
                  : '${type.displayLabel}: how many runs?',
              style: Theme.of(ctx).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            if (options.length <= 5)
              Row(
                children: [
                  for (final r in options)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: KeypadButton(
                          label: isPenaltyExtra ? '+$r' : '$r',
                          isAccent: r == 4 || r == 6,
                          onTap: () => Navigator.pop(ctx, r),
                        ),
                      ),
                    ),
                ],
              )
            else
              Column(
                children: [
                  Row(
                    children: [
                      for (final r in options.take(3))
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: KeypadButton(
                              label: '+$r',
                              onTap: () => Navigator.pop(ctx, r),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (final r in options.skip(3))
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: KeypadButton(
                              label: '+$r',
                              isAccent: r == 4 || r == 6,
                              onTap: () => Navigator.pop(ctx, r),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
          ],
        ),
      );
    },
  );
}

Future<WicketSheetResult?> showRecordWicketSheet(
  BuildContext context,
  DerivedMatchState state, {
  WicketType initialType = WicketType.caught,
}) async {
  final inn = state.activeInnings;
  WicketType selectedType =
      inn.isFreeHit && initialType != WicketType.retiredHurt
          ? WicketType.runOut
          : initialType;
  ExtraType deliveryExtra = ExtraType.none;
  int completedRuns = 0;
  String dismissed = inn.striker;
  String? selectedFielder;
  final customFielderCtrl = TextEditingController();

  final fieldingRoster = (<String>{
    for (final id in state.config.rosterIdsForSide(inn.bowlingSide))
      state.resolvedPlayerNames[id] ?? '',
    ...inn.bowlers.map((b) => b.name),
  }..removeWhere((n) => n.trim().isEmpty))
      .toList();

  try {
    return await showModalBottomSheet<WicketSheetResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final c = ctx.crease;
      return StatefulBuilder(
        builder: (ctx, setModalState) {
          final needsFielder = selectedType == WicketType.caught ||
              selectedType == WicketType.runOut ||
              selectedType == WicketType.stumped;
          final canPickBatter = !inn.isLastManStanding &&
              (selectedType == WicketType.runOut ||
                  selectedType == WicketType.retiredHurt);
          final canHaveExtra = selectedType == WicketType.stumped ||
              selectedType == WicketType.runOut ||
              selectedType == WicketType.hitWicket;
          return Padding(
            padding:
                EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: GlassSurface(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
              fillColor: c.surfaceSheet,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CreaseSheetHeader(
                      title: selectedType == WicketType.retiredHurt
                          ? 'Retire batter (hurt)'
                          : 'Record wicket',
                    ),
                    if (inn.isFreeHit &&
                        selectedType != WicketType.retiredHurt) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: c.pitchGreenSoft,
                          borderRadius:
                              BorderRadius.circular(CreaseRadius.control - 2),
                          border: Border.all(
                            color: c.pitchGreen.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.bolt_rounded,
                              size: 16,
                              color: c.pitchGreen,
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                'Free hit delivery · Only Run out counts as out',
                                style: Theme.of(ctx)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: c.pitchGreen,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    StatefulBuilder(
                      builder: (ctx, setTypeState) {
                        const primaryTypes = [
                          WicketType.caught,
                          WicketType.bowled,
                          WicketType.lbw,
                          WicketType.runOut,
                        ];
                        final isRareSelected =
                            !primaryTypes.contains(selectedType);
                        return _WicketTypePicker(
                          selectedType: selectedType,
                          initiallyExpanded: isRareSelected,
                          onSelect: (wt) => setModalState(() {
                            selectedType = wt;
                            if (wt != WicketType.stumped &&
                                wt != WicketType.runOut &&
                                wt != WicketType.hitWicket) {
                              deliveryExtra = ExtraType.none;
                            }
                            if (wt != WicketType.runOut) {
                              completedRuns = 0;
                            }
                          }),
                        );
                      },
                    ),
                    if (canPickBatter) ...[
                      const SizedBox(height: 14),
                      CreaseSegmentedControl<String>(
                        items: [
                          (value: inn.striker, label: inn.striker, icon: null),
                          (
                            value: inn.nonStriker,
                            label: inn.nonStriker,
                            icon: null,
                          ),
                        ],
                        selected: dismissed,
                        onChanged: (v) => setModalState(() => dismissed = v),
                      ),
                    ],
                    if (canHaveExtra) ...[
                      const SizedBox(height: 14),
                      Text(
                        'Delivery type',
                        style: Theme.of(ctx).textTheme.labelMedium,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final ex in [
                            ExtraType.none,
                            ExtraType.wide,
                            ExtraType.noBall,
                          ])
                            ChoiceChip(
                              label: Text(
                                ex == ExtraType.none
                                    ? 'Fair ball'
                                    : '${ex.displayLabel} (+1)',
                              ),
                              selected: deliveryExtra == ex,
                              selectedColor: c.pitchGreen,
                              checkmarkColor: c.onPitchGreen,
                              labelStyle: TextStyle(
                                color: deliveryExtra == ex
                                    ? c.onPitchGreen
                                    : c.inkPrimary,
                                fontWeight: deliveryExtra == ex
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                              ),
                              side: BorderSide(
                                color: deliveryExtra == ex
                                    ? c.pitchGreen
                                    : c.hairline,
                              ),
                              onSelected: (_) =>
                                  setModalState(() => deliveryExtra = ex),
                            ),
                        ],
                      ),
                    ],
                    if (selectedType == WicketType.runOut) ...[
                      const SizedBox(height: 12),
                      Text(
                        'Runs completed before run out',
                        style: Theme.of(ctx).textTheme.labelMedium,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final r in [0, 1, 2, 3])
                            ChoiceChip(
                              label: Text('$r'),
                              selected: completedRuns == r,
                              selectedColor: c.pitchGreen,
                              checkmarkColor: c.onPitchGreen,
                              labelStyle: TextStyle(
                                color: completedRuns == r
                                    ? c.onPitchGreen
                                    : c.inkPrimary,
                              ),
                              side: BorderSide(
                                color: completedRuns == r
                                    ? c.pitchGreen
                                    : c.hairline,
                              ),
                              onSelected: (_) =>
                                  setModalState(() => completedRuns = r),
                            ),
                        ],
                      ),
                    ],
                    if (needsFielder) ...[
                      const SizedBox(height: 14),
                      Text(
                        'Fielder · ${inn.bowlingTeam} (optional)',
                        style: Theme.of(ctx).textTheme.labelMedium,
                      ),
                      if (fieldingRoster.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final player in fieldingRoster)
                              ChoiceChip(
                                label: Text(player),
                                selected: selectedFielder == player,
                                selectedColor: c.pitchGreen,
                                checkmarkColor: c.onPitchGreen,
                                labelStyle: TextStyle(
                                  color: selectedFielder == player
                                      ? c.onPitchGreen
                                      : c.inkPrimary,
                                  fontWeight: selectedFielder == player
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                ),
                                side: BorderSide(
                                  color: selectedFielder == player
                                      ? c.pitchGreen
                                      : c.hairline,
                                ),
                                onSelected: (sel) => setModalState(() {
                                  selectedFielder = sel ? player : null;
                                  if (sel) customFielderCtrl.clear();
                                }),
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 10),
                      TextField(
                        controller: customFielderCtrl,
                        textCapitalization: TextCapitalization.words,
                        onChanged: (val) {
                          if (val.trim().isNotEmpty &&
                              selectedFielder != null) {
                            setModalState(() => selectedFielder = null);
                          }
                        },
                        decoration: InputDecoration(
                          hintText: '+ Add new fielder (optional)',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: selectedType == WicketType.retiredHurt
                            ? c.pitchGreen
                            : c.wicketRed,
                        foregroundColor: selectedType == WicketType.retiredHurt
                            ? c.onPitchGreen
                            : c.onWicketRed,
                        minimumSize: const Size.fromHeight(52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: () => Navigator.pop(
                        ctx,
                        WicketSheetResult(
                          wicketType: selectedType,
                          deliveryExtra: deliveryExtra,
                          completedRuns: completedRuns,
                          dismissedBatter: dismissed,
                          selectedFielder: selectedFielder,
                          customFielder: customFielderCtrl.text.trim(),
                        ),
                      ),
                      child: const Text('Confirm wicket'),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
  } finally {
    Future<void>.delayed(
      const Duration(milliseconds: 500),
      customFielderCtrl.dispose,
    );
  }
}

Future<String?> showNextBatterSheet(
  BuildContext context,
  DerivedMatchState state, {
  String? title,
  String? placeholderFallback,
  Future<void> Function(String batterName)? onConfirm,
}) async {
  final inn = state.activeInnings;
  final roster = <String>{
    for (final id in state.config.rosterIdsForSide(inn.battingSide))
      state.resolvedPlayerNames[id] ?? '',
    ...inn.batters.map((b) => b.name),
  }..removeWhere((n) => n.trim().isEmpty);
  final rosterList = roster.toList();

  final batterMap = {for (final b in inn.batters) b.name: b};
  final unavailable = <String>{
    for (final b in inn.batters)
      if (b.isOut) b.name,
    if (inn.striker.isNotEmpty) inn.striker,
    if (inn.nonStriker.isNotEmpty) inn.nonStriker,
  };

  final availablePlayers =
      rosterList.where((p) => !unavailable.contains(p)).toList();
  final disabledPlayers =
      rosterList.where((p) => unavailable.contains(p)).toList();

  final newBatterCtrl = TextEditingController();
  var saving = false;
  String? savingName;
  String? errorText;

  try {
    return await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final c = ctx.crease;
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            Future<void> submitPick(String name) async {
              final clean = name.trim();
              if (clean.isEmpty || saving) return;
              HapticFeedback.selectionClick();
              if (onConfirm == null) {
                Navigator.pop(ctx, clean);
                return;
              }
              FocusScope.of(ctx).unfocus();
              setModalState(() {
                saving = true;
                savingName = clean;
                errorText = null;
              });
              try {
                await onConfirm(clean);
                if (ctx.mounted) Navigator.pop(ctx, clean);
              } catch (_) {
                if (ctx.mounted) {
                  setModalState(() {
                    saving = false;
                    savingName = null;
                    errorText = 'Could not update batter. Please try again.';
                  });
                }
              }
            }

            return PopScope(
              canPop: !saving,
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(ctx).viewInsets.bottom,
                ),
                child: GlassSurface(
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(24)),
                  fillColor: c.surfaceSheet,
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                  child: AbsorbPointer(
                    absorbing: saving,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: Container(
                              width: 40,
                              height: 4,
                              decoration: BoxDecoration(
                                color: c.hairline,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            title ?? 'Select next batter · ${inn.battingTeam}',
                            style: Theme.of(ctx).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 12),
                          if (availablePlayers.isNotEmpty) ...[
                            Text(
                              'Available squad',
                              style: Theme.of(ctx).textTheme.labelMedium,
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final player in availablePlayers)
                                  Opacity(
                                    opacity: saving && savingName != player
                                        ? 0.45
                                        : 1,
                                    child: ActionChip(
                                      avatar: saving && savingName == player
                                          ? SizedBox(
                                              width: 14,
                                              height: 14,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: c.pitchGreen,
                                              ),
                                            )
                                          : null,
                                      label: Text(player),
                                      backgroundColor:
                                          saving && savingName == player
                                              ? c.pitchGreenSoft
                                              : c.surfaceKey,
                                      side: BorderSide(
                                        color: c.pitchGreen,
                                        width: 1,
                                      ),
                                      labelStyle: TextStyle(
                                        color: c.inkPrimary,
                                        fontWeight: FontWeight.w500,
                                      ),
                                      onPressed: () => submitPick(player),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 14),
                          ],
                          if (disabledPlayers.isNotEmpty) ...[
                            Text(
                              'Already batted',
                              style: Theme.of(ctx).textTheme.labelMedium,
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final player in disabledPlayers)
                                  Opacity(
                                    opacity: 0.45,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: c.pillMutedBg,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: c.hairline),
                                      ),
                                      child: Text(
                                        () {
                                          final stats = batterMap[player];
                                          if (stats == null) return player;
                                          if (!stats.isOut) {
                                            return '$player · At crease';
                                          }
                                          return '$player · Out ${stats.runs} (${stats.balls})';
                                        }(),
                                        style: Theme.of(ctx)
                                            .textTheme
                                            .labelMedium,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 14),
                          ],
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: newBatterCtrl,
                                  enabled: !saving,
                                  textCapitalization: TextCapitalization.words,
                                  decoration: InputDecoration(
                                    hintText: '+ Add new batter',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  onSubmitted: (val) => submitPick(val),
                                ),
                              ),
                              const SizedBox(width: 10),
                              ValueListenableBuilder<TextEditingValue>(
                                valueListenable: newBatterCtrl,
                                builder: (_, val, _) {
                                  final trimmed = val.text.trim();
                                  final isSavingCustom =
                                      saving && savingName == trimmed;
                                  return FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: c.pitchGreen,
                                      foregroundColor: c.onPitchGreen,
                                      disabledBackgroundColor: isSavingCustom
                                          ? c.pitchGreen
                                          : null,
                                      disabledForegroundColor: isSavingCustom
                                          ? c.onPitchGreen
                                          : null,
                                      minimumSize: const Size(72, 52),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    onPressed: (trimmed.isEmpty || saving)
                                        ? null
                                        : () => submitPick(trimmed),
                                    child: isSavingCustom
                                        ? SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: c.onPitchGreen,
                                            ),
                                          )
                                        : const Text('Add'),
                                  );
                                },
                              ),
                            ],
                          ),
                          if (errorText != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              errorText!,
                              style: Theme.of(ctx)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: c.wicketRed,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ],
                          if (placeholderFallback != null) ...[
                            const SizedBox(height: 6),
                            TextButton(
                              onPressed: saving
                                  ? null
                                  : () => submitPick(placeholderFallback),
                              child: Text(
                                saving && savingName == placeholderFallback
                                    ? 'Applying…'
                                    : 'Skip & use "$placeholderFallback"',
                                style: TextStyle(color: c.inkSecondary),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  } finally {
    Future<void>.delayed(
      const Duration(milliseconds: 500),
      newBatterCtrl.dispose,
    );
  }
}

Future<String?> showEditBallSheet(
  BuildContext context,
  BallEvent ball, {
  Map<String, String> playerNamesById = const {},
}) {
  final strikerName = playerNamesById[ball.strikerId] ?? 'Batter';
  final bowlerName = playerNamesById[ball.bowlerId] ?? 'Bowler';
  final summary = ball.dismissalSummary(playerNamesById);
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final c = ctx.crease;
      return GlassSurface(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        fillColor: c.surfaceSheet,
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: c.hairline,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Edit ball · $strikerName off $bowlerName',
              style: Theme.of(ctx).textTheme.titleMedium,
            ),
            if (summary != null) ...[
              const SizedBox(height: 4),
              Text(
                summary,
                style: Theme.of(ctx)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: c.wicketRed),
              ),
            ],
            const SizedBox(height: 14),
            Text(
              'Change runs off bat:',
              style: Theme.of(ctx).textTheme.labelMedium,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final r in [0, 1, 2, 3, 4, 6])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: KeypadButton(
                        label: '$r',
                        isAccent: r == 4 || r == 6,
                        onTap: () => Navigator.pop(ctx, 'runs:$r'),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: c.wicketRed,
                side: BorderSide(color: c.wicketRed),
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: ctx,
                  builder: (dCtx) => AlertDialog(
                    title: const Text('Remove this ball?'),
                    content: Text(
                      'Void delivery "${ball.shortMark}" and recalculate the scorecard?',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dCtx, false),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: c.wicketRed,
                          foregroundColor: c.onWicketRed,
                        ),
                        onPressed: () => Navigator.pop(dCtx, true),
                        child: const Text('Remove'),
                      ),
                    ],
                  ),
                );
                if (ok == true && ctx.mounted) {
                  Navigator.pop(ctx, 'delete');
                }
              },
              icon: const Icon(Icons.delete_outline_rounded, size: 20),
              label: const Text('Remove this ball from log'),
            ),
          ],
        ),
      );
    },
  );
}

class _WicketTypePicker extends StatefulWidget {
  const _WicketTypePicker({
    required this.selectedType,
    required this.initiallyExpanded,
    required this.onSelect,
  });

  final WicketType selectedType;
  final bool initiallyExpanded;
  final ValueChanged<WicketType> onSelect;

  @override
  State<_WicketTypePicker> createState() => _WicketTypePickerState();
}

class _WicketTypePickerState extends State<_WicketTypePicker> {
  static const _primaryTypes = [
    WicketType.caught,
    WicketType.bowled,
    WicketType.lbw,
    WicketType.runOut,
  ];

  late bool _showMore = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final visibleTypes = _showMore ? WicketType.values : _primaryTypes;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final wt in visibleTypes)
          ChoiceChip(
            label: Text(wt.label),
            selected: widget.selectedType == wt,
            selectedColor:
                wt == WicketType.retiredHurt ? c.pitchGreen : c.wicketRed,
            checkmarkColor:
                wt == WicketType.retiredHurt ? c.onPitchGreen : c.onWicketRed,
            labelStyle: TextStyle(
              color: widget.selectedType == wt
                  ? (wt == WicketType.retiredHurt
                      ? c.onPitchGreen
                      : c.onWicketRed)
                  : c.inkPrimary,
              fontWeight:
                  widget.selectedType == wt ? FontWeight.w600 : FontWeight.w500,
            ),
            side: BorderSide(
              color: widget.selectedType == wt
                  ? (wt == WicketType.retiredHurt ? c.pitchGreen : c.wicketRed)
                  : c.hairline,
            ),
            onSelected: (_) => widget.onSelect(wt),
          ),
        ActionChip(
          label: Text(_showMore ? 'Less ▴' : 'More ▾'),
          labelStyle: TextStyle(
            color: c.inkSecondary,
            fontWeight: FontWeight.w600,
            fontSize: 12.5,
          ),
          side: BorderSide(color: c.hairline),
          onPressed: () => setState(() => _showMore = !_showMore),
        ),
      ],
    );
  }
}
