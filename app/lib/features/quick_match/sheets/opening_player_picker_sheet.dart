import 'package:flutter/material.dart';

import '../../../data/local_event_store.dart';
import '../../../theme/crease_theme.dart';
import '../../../widgets/crease_ui.dart';
import '../../../widgets/glass_surface.dart';

/// Searchable opening batter/bowler picker bottom sheet used in `NewMatchScreen`.
/// Returns the selected/typed player name, or `null` if cancelled.
Future<String?> showOpeningPlayerPickerSheet(
  BuildContext context, {
  required String title,
  required String? teamName,
  required List<String> roster,
  required String currentPlayer,
  String? excludePlayer,
}) async {
  final current = currentPlayer.trim();
  final excludeLower = excludePlayer?.trim().toLowerCase();
  final searchCtrl = TextEditingController();
  final squad = roster
      .where(
        (p) => p.trim().isNotEmpty && !LocalEventStore.isPlaceholderPlayerName(p),
      )
      .toList();

  final picked = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final c = ctx.crease;
      final maxSheetHeight = MediaQuery.sizeOf(ctx).height * 0.65;
      return StatefulBuilder(
        builder: (ctx, setModalState) {
          final q = searchCtrl.text.trim();
          final qLower = q.toLowerCase();
          final filtered = squad
              .where((p) => q.isEmpty || p.toLowerCase().contains(qLower))
              .toList();
          final exactInSquad =
              q.isNotEmpty && squad.any((p) => p.toLowerCase() == qLower);
          final matchesExcluded =
              q.isNotEmpty && excludeLower != null && qLower == excludeLower;
          final showCustom = q.isNotEmpty && !exactInSquad && !matchesExcluded;

          void submitQuery() {
            if (q.isEmpty || matchesExcluded) return;
            final exact =
                squad.where((p) => p.toLowerCase() == qLower).firstOrNull;
            Navigator.pop(ctx, exact ?? q);
          }

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxSheetHeight),
              child: GlassSurface(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(CreaseRadius.sheet),
                ),
                fillColor: c.surfaceSheet,
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      CreaseSheetHeader(
                        title: title,
                        subtitle: teamName != null && teamName.isNotEmpty
                            ? teamName
                            : 'Pick from squad or type a player name',
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: searchCtrl,
                        autofocus: squad.isEmpty,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.done,
                        onChanged: (_) => setModalState(() {}),
                        onSubmitted: (_) => submitQuery(),
                        decoration: InputDecoration(
                          hintText: squad.isEmpty
                              ? 'Type player name'
                              : 'Search squad or type a name',
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            size: 19,
                          ),
                          suffixIcon: searchCtrl.text.isEmpty
                              ? null
                              : IconButton(
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                  ),
                                  onPressed: () {
                                    searchCtrl.clear();
                                    setModalState(() {});
                                  },
                                ),
                        ),
                      ),
                      if (matchesExcluded) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Already selected for the other crease end.',
                          style: Theme.of(ctx)
                              .textTheme
                              .labelMedium
                              ?.copyWith(color: c.inkSecondary),
                        ),
                      ],
                      if (showCustom || filtered.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Flexible(
                          child: Container(
                            decoration: BoxDecoration(
                              color: c.surfaceKey,
                              borderRadius: BorderRadius.circular(
                                CreaseRadius.control,
                              ),
                              border: Border.all(color: c.hairline),
                            ),
                            child: ListView.separated(
                              shrinkWrap: true,
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              itemCount:
                                  (showCustom ? 1 : 0) + filtered.length,
                              separatorBuilder: (_, _) => Divider(
                                height: 1,
                                indent: 14,
                                endIndent: 14,
                                color: c.hairline,
                              ),
                              itemBuilder: (ctx, i) {
                                if (showCustom && i == 0) {
                                  return ListTile(
                                    dense: true,
                                    leading: Container(
                                      width: 28,
                                      height: 28,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: c.pitchGreen
                                            .withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Icon(
                                        Icons.person_add_alt_1_rounded,
                                        size: 15,
                                        color: c.pitchGreen,
                                      ),
                                    ),
                                    title: Text(
                                      'Use "$q"',
                                      style: TextStyle(
                                        color: c.pitchGreen,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    onTap: () => Navigator.pop(ctx, q),
                                  );
                                }
                                final name = filtered[i - (showCustom ? 1 : 0)];
                                final isExcluded = excludeLower != null &&
                                    name.toLowerCase() == excludeLower;
                                final isSelected =
                                    name.toLowerCase() == current.toLowerCase();
                                return ListTile(
                                  dense: true,
                                  enabled: !isExcluded,
                                  title: Text(
                                    name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontWeight: isSelected
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                    ),
                                  ),
                                  subtitle: isExcluded
                                      ? const Text('Already on crease')
                                      : null,
                                  trailing: isSelected
                                      ? Icon(
                                          Icons.check_rounded,
                                          size: 18,
                                          color: c.pitchGreen,
                                        )
                                      : null,
                                  onTap: isExcluded
                                      ? null
                                      : () => Navigator.pop(ctx, name),
                                );
                              },
                            ),
                          ),
                        ),
                      ] else if (squad.isEmpty && q.isEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          'No saved squad yet — type a name above and tap done.',
                          style: Theme.of(ctx)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: c.inkSecondary),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      );
    },
  );

  Future<void>.delayed(const Duration(milliseconds: 500), searchCtrl.dispose);
  return picked;
}
