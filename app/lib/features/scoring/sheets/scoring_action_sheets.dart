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
                            maxLength: 48,
                            textCapitalization: TextCapitalization.words,
                            decoration: InputDecoration(
                              hintText: '+ Add new bowler',
                              counterText: '',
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
                            } else if (wt != WicketType.runOut &&
                                deliveryExtra == ExtraType.noBall) {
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
                            if (selectedType == WicketType.runOut)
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
                        maxLength: 48,
                        textCapitalization: TextCapitalization.words,
                        onChanged: (val) {
                          if (val.trim().isNotEmpty &&
                              selectedFielder != null) {
                            setModalState(() => selectedFielder = null);
                          }
                        },
                        decoration: InputDecoration(
                          hintText: '+ Add new fielder (optional)',
                          counterText: '',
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
                                  maxLength: 48,
                                  textCapitalization: TextCapitalization.words,
                                  decoration: InputDecoration(
                                    hintText: '+ Add new batter',
                                    counterText: '',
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

sealed class EditBallResult {
  const EditBallResult();
}

class EditBallDelete extends EditBallResult {
  const EditBallDelete();
}

class EditBallSave extends EditBallResult {
  const EditBallSave({
    required this.runsOffBat,
    required this.extraType,
    required this.extraRuns,
    required this.isWicket,
    this.wicketType,
    this.dismissedBatterId,
    this.fielderId,
  });

  final int runsOffBat;
  final ExtraType extraType;
  final int extraRuns;
  final bool isWicket;
  final WicketType? wicketType;
  final String? dismissedBatterId;
  final String? fielderId;

  BallEvent applyTo(BallEvent ball) {
    if (!isWicket) {
      return ball.copyWith(
        runsOffBat: runsOffBat,
        extraType: extraType,
        extraRuns: extraRuns,
        isWicket: false,
        clearWicket: true,
      );
    }
    return ball.copyWith(
      runsOffBat: runsOffBat,
      extraType: extraType,
      extraRuns: extraRuns,
      isWicket: true,
      wicketType: wicketType,
      dismissedBatterId: dismissedBatterId ?? ball.strikerId,
      fielderId: fielderId,
      clearFielder: fielderId == null || fielderId!.isEmpty,
    );
  }
}

enum _EditBallMode { runs, extras, wicket }

/// Full any-ball editor supporting fair-delivery runs (1-tap), extras
/// (Wide / No ball / Bye / Leg bye), wickets (dismissal type, batter out,
/// run-out extra/runs, fielder), or voiding the delivery from the event log.
Future<EditBallResult?> showEditBallSheet(
  BuildContext context,
  BallEvent ball, {
  Map<String, String> playerNamesById = const {},
  List<({String id, String name})> fielders = const [],
}) {
  final strikerName = playerNamesById[ball.strikerId] ?? 'Batter';
  final nonStrikerName = playerNamesById[ball.nonStrikerId] ?? 'Non-striker';
  final bowlerName = playerNamesById[ball.bowlerId] ?? 'Bowler';
  final summary = ball.dismissalSummary(playerNamesById);

  var mode = ball.isWicket
      ? _EditBallMode.wicket
      : (ball.extraType != ExtraType.none
          ? _EditBallMode.extras
          : _EditBallMode.runs);

  // Extras state
  var extraType =
      ball.extraType != ExtraType.none && ball.extraType != ExtraType.penalty
          ? ball.extraType
          : ExtraType.wide;
  var extraAdditionalRuns = switch (extraType) {
    ExtraType.wide => (ball.extraRuns - 1).clamp(0, 4),
    ExtraType.noBall => ball.runsOffBat.clamp(0, 6),
    ExtraType.bye || ExtraType.legBye => ball.extraRuns.clamp(1, 4),
    _ => 0,
  };

  // Wicket state
  var wicketType = ball.wicketType ?? WicketType.caught;
  var dismissedId = ball.dismissedBatterId ?? ball.strikerId;
  String? selectedFielderId = ball.fielderId;
  var runOutRuns = ball.isWicket ? ball.runsOffBat.clamp(0, 3) : 0;
  var runOutExtra = ball.isWicket &&
          (ball.extraType == ExtraType.wide ||
              ball.extraType == ExtraType.noBall)
      ? ball.extraType
      : ExtraType.none;

  return showModalBottomSheet<EditBallResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final c = ctx.crease;
      return StatefulBuilder(
        builder: (ctx, setModalState) {
          final needsFielder = wicketType == WicketType.caught ||
              wicketType == WicketType.runOut ||
              wicketType == WicketType.stumped;
          final isRunOut = wicketType == WicketType.runOut;

          List<int> extraRunOptions() => switch (extraType) {
                ExtraType.wide => const [0, 1, 2, 3, 4],
                ExtraType.noBall => const [0, 1, 2, 3, 4, 6],
                ExtraType.bye || ExtraType.legBye => const [1, 2, 3, 4],
                _ => const [0, 1, 2, 3, 4],
              };

          return GlassSurface(
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(24)),
            fillColor: c.surfaceSheet,
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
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
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Edit ball · $strikerName off $bowlerName',
                          style: Theme.of(ctx).textTheme.titleMedium,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: ball.isWicket
                              ? c.wicketRedSoft
                              : c.pillMutedBg,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          ball.shortMark,
                          style: creaseNumeralStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color:
                                ball.isWicket ? c.wicketRed : c.inkPrimary,
                          ),
                        ),
                      ),
                    ],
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
                  CreaseSegmentedControl<_EditBallMode>(
                    selected: mode,
                    onChanged: (next) => setModalState(() => mode = next),
                    items: const [
                      (value: _EditBallMode.runs, label: 'Runs', icon: null),
                      (
                        value: _EditBallMode.extras,
                        label: 'Extras',
                        icon: null,
                      ),
                      (
                        value: _EditBallMode.wicket,
                        label: 'Wicket',
                        icon: null,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // MODE 1: Fair delivery runs (1-tap fast path)
                  if (mode == _EditBallMode.runs) ...[
                    Text(
                      'Tap runs off bat (fair delivery):',
                      style: Theme.of(ctx).textTheme.labelMedium,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        for (final r in [0, 1, 2, 3, 4, 6])
                          Expanded(
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 3),
                              child: KeypadButton(
                                label: '$r',
                                isAccent: r == 4 || r == 6,
                                onTap: () => Navigator.pop(
                                  ctx,
                                  EditBallSave(
                                    runsOffBat: r,
                                    extraType: ExtraType.none,
                                    extraRuns: 0,
                                    isWicket: false,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],

                  // MODE 2: Extras (Wide / No ball / Bye / Leg bye)
                  if (mode == _EditBallMode.extras) ...[
                    Text(
                      'Extra type',
                      style: Theme.of(ctx).textTheme.labelMedium,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final t in const [
                          ExtraType.wide,
                          ExtraType.noBall,
                          ExtraType.bye,
                          ExtraType.legBye,
                        ])
                          ChoiceChip(
                            label: Text(t.displayLabel),
                            selected: extraType == t,
                            selectedColor: c.pitchGreen,
                            labelStyle: TextStyle(
                              color: extraType == t
                                  ? c.onPitchGreen
                                  : c.inkPrimary,
                              fontWeight: extraType == t
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                            side: BorderSide(
                              color:
                                  extraType == t ? c.pitchGreen : c.hairline,
                            ),
                            onSelected: (_) => setModalState(() {
                              extraType = t;
                              final opts = extraRunOptions();
                              if (!opts.contains(extraAdditionalRuns)) {
                                extraAdditionalRuns = opts.first;
                              }
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      extraType == ExtraType.wide
                          ? 'Additional runs (+1 wide penalty added)'
                          : extraType == ExtraType.noBall
                              ? 'Runs off bat (+1 no-ball penalty added)'
                              : '${extraType.displayLabel} runs',
                      style: Theme.of(ctx).textTheme.labelMedium,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final r in extraRunOptions())
                          ChoiceChip(
                            label: Text(
                              (extraType == ExtraType.wide ||
                                      extraType == ExtraType.noBall)
                                  ? '+$r'
                                  : '$r',
                            ),
                            selected: extraAdditionalRuns == r,
                            selectedColor: c.pitchGreen,
                            labelStyle: TextStyle(
                              color: extraAdditionalRuns == r
                                  ? c.onPitchGreen
                                  : c.inkPrimary,
                              fontWeight: extraAdditionalRuns == r
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                            side: BorderSide(
                              color: extraAdditionalRuns == r
                                  ? c.pitchGreen
                                  : c.hairline,
                            ),
                            onSelected: (_) => setModalState(
                              () => extraAdditionalRuns = r,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: () {
                        final int runsOffBat;
                        final int extraRuns;
                        if (extraType == ExtraType.wide) {
                          runsOffBat = 0;
                          extraRuns = 1 + extraAdditionalRuns;
                        } else if (extraType == ExtraType.noBall) {
                          runsOffBat = extraAdditionalRuns;
                          extraRuns = 1;
                        } else {
                          runsOffBat = 0;
                          extraRuns = extraAdditionalRuns;
                        }
                        Navigator.pop(
                          ctx,
                          EditBallSave(
                            runsOffBat: runsOffBat,
                            extraType: extraType,
                            extraRuns: extraRuns,
                            isWicket: false,
                          ),
                        );
                      },
                      child: Text(
                        'Save ${extraType.displayLabel.toLowerCase()}',
                      ),
                    ),
                  ],

                  // MODE 3: Wicket (type, batter out, run-out details, fielder)
                  if (mode == _EditBallMode.wicket) ...[
                    Text(
                      'Dismissal type',
                      style: Theme.of(ctx).textTheme.labelMedium,
                    ),
                    const SizedBox(height: 8),
                    _WicketTypePicker(
                      selectedType: wicketType,
                      initiallyExpanded: wicketType == WicketType.stumped ||
                          wicketType == WicketType.hitWicket ||
                          wicketType == WicketType.retiredHurt ||
                          wicketType == WicketType.retired,
                      onSelect: (w) => setModalState(() {
                        wicketType = w;
                        if (w != WicketType.runOut) {
                          dismissedId = ball.strikerId;
                          runOutRuns = 0;
                          runOutExtra = ExtraType.none;
                        }
                        if (w != WicketType.caught &&
                            w != WicketType.runOut &&
                            w != WicketType.stumped) {
                          selectedFielderId = null;
                        }
                      }),
                    ),
                    if (isRunOut &&
                        ball.nonStrikerId.isNotEmpty &&
                        ball.nonStrikerId != ball.strikerId) ...[
                      const SizedBox(height: 12),
                      Text(
                        'Batter out',
                        style: Theme.of(ctx).textTheme.labelMedium,
                      ),
                      const SizedBox(height: 6),
                      CreaseSegmentedControl<String>(
                        selected: dismissedId == ball.nonStrikerId
                            ? ball.nonStrikerId
                            : ball.strikerId,
                        onChanged: (id) =>
                            setModalState(() => dismissedId = id),
                        items: [
                          (
                            value: ball.strikerId,
                            label: strikerName,
                            icon: null,
                          ),
                          (
                            value: ball.nonStrikerId,
                            label: nonStrikerName,
                            icon: null,
                          ),
                        ],
                      ),
                    ],
                    if (isRunOut) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Text(
                            'Runs completed:',
                            style: Theme.of(ctx).textTheme.labelMedium,
                          ),
                          const SizedBox(width: 8),
                          for (final r in const [0, 1, 2, 3])
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text('$r'),
                                selected: runOutRuns == r,
                                selectedColor: c.pitchGreen,
                                labelStyle: TextStyle(
                                  color: runOutRuns == r
                                      ? c.onPitchGreen
                                      : c.inkPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                                side: BorderSide(
                                  color: runOutRuns == r
                                      ? c.pitchGreen
                                      : c.hairline,
                                ),
                                onSelected: (_) =>
                                    setModalState(() => runOutRuns = r),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final ex in const [
                            (ExtraType.none, 'Fair ball'),
                            (ExtraType.wide, 'Wide'),
                            (ExtraType.noBall, 'No ball'),
                          ])
                            ChoiceChip(
                              label: Text(ex.$2),
                              selected: runOutExtra == ex.$1,
                              selectedColor: c.pitchGreen,
                              labelStyle: TextStyle(
                                color: runOutExtra == ex.$1
                                    ? c.onPitchGreen
                                    : c.inkPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                              side: BorderSide(
                                color: runOutExtra == ex.$1
                                    ? c.pitchGreen
                                    : c.hairline,
                              ),
                              onSelected: (_) =>
                                  setModalState(() => runOutExtra = ex.$1),
                            ),
                        ],
                      ),
                    ],
                    if (needsFielder && fielders.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        wicketType == WicketType.stumped
                            ? 'Wicket-keeper (optional)'
                            : 'Fielder (optional)',
                        style: Theme.of(ctx).textTheme.labelMedium,
                      ),
                      const SizedBox(height: 6),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: const Text('None'),
                                selected: selectedFielderId == null,
                                selectedColor: c.pitchGreen,
                                labelStyle: TextStyle(
                                  color: selectedFielderId == null
                                      ? c.onPitchGreen
                                      : c.inkPrimary,
                                ),
                                side: BorderSide(
                                  color: selectedFielderId == null
                                      ? c.pitchGreen
                                      : c.hairline,
                                ),
                                onSelected: (_) => setModalState(
                                  () => selectedFielderId = null,
                                ),
                              ),
                            ),
                            for (final f in fielders)
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ChoiceChip(
                                  label: Text(f.name),
                                  selected: selectedFielderId == f.id,
                                  selectedColor: c.pitchGreen,
                                  labelStyle: TextStyle(
                                    color: selectedFielderId == f.id
                                        ? c.onPitchGreen
                                        : c.inkPrimary,
                                  ),
                                  side: BorderSide(
                                    color: selectedFielderId == f.id
                                        ? c.pitchGreen
                                        : c.hairline,
                                  ),
                                  onSelected: (_) => setModalState(
                                    () => selectedFielderId = f.id,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: c.wicketRed,
                        foregroundColor: c.onWicketRed,
                      ),
                      onPressed: () {
                        final exType = isRunOut ? runOutExtra : ExtraType.none;
                        final exRuns = exType == ExtraType.wide
                            ? 1 + runOutRuns
                            : (exType == ExtraType.noBall ? 1 : 0);
                        final batRuns = isRunOut && exType != ExtraType.wide
                            ? runOutRuns
                            : 0;
                        Navigator.pop(
                          ctx,
                          EditBallSave(
                            runsOffBat: batRuns,
                            extraType: exType,
                            extraRuns: exRuns,
                            isWicket: true,
                            wicketType: wicketType,
                            dismissedBatterId:
                                isRunOut ? dismissedId : ball.strikerId,
                            fielderId: needsFielder ? selectedFielderId : null,
                          ),
                        );
                      },
                      child: const Text('Save wicket'),
                    ),
                  ],

                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: c.wicketRed,
                      side: BorderSide(color: c.wicketRed),
                      minimumSize: const Size.fromHeight(46),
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
                        Navigator.pop(ctx, const EditBallDelete());
                      }
                    },
                    icon: const Icon(Icons.delete_outline_rounded, size: 20),
                    label: const Text('Remove this ball from log'),
                  ),
                ],
              ),
            ),
          );
        },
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
