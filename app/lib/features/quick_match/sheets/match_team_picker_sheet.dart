import 'dart:async';

import 'package:flutter/material.dart';

import '../../../data/local_event_store.dart';
import '../../../domain/team_profile.dart';
import '../../../theme/crease_theme.dart';
import '../../../widgets/crease_ui.dart';
import '../../../widgets/glass_surface.dart';

typedef MatchTeamPickResult = ({
  String? id,
  String name,
  String? location,
  List<String> players,
  List<PlayerProfile> squad,
});

/// Searchable team picker bottom sheet for New Match / Schedule Match:
/// supports saved local clubs, remote opponent lookup by Team Profile ID
/// (e.g. `BX-4K9M`), and ad-hoc team creation.
Future<MatchTeamPickResult?> showMatchTeamPickerSheet(
  BuildContext context, {
  required bool isBatting,
  required bool isScheduleMode,
  required String? otherSideName,
  required String? otherSideId,
  required Map<String, List<String>> knownTeams,
  required Set<String> savedTeamIds,
  required Map<String, String> savedTeamIdByLowerName,
  required Map<String, String> savedTeamLocationByLowerName,
}) async {
  final otherSide = (otherSideName ?? '').trim().toLowerCase();
  final searchCtrl = TextEditingController();
  var remoteMatches = <({
    String id,
    String name,
    String? location,
    String profileCode,
    List<String> players,
    List<PlayerProfile> squad,
  })>[];
  var searchingRemote = false;
  Timer? debounce;
  var searchSeq = 0;

  final picked = await showModalBottomSheet<MatchTeamPickResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final c = ctx.crease;
      final maxSheetHeight = MediaQuery.sizeOf(ctx).height * 0.72;
      return StatefulBuilder(
        builder: (ctx, setModalState) {
          final q = searchCtrl.text.trim();
          final qLower = q.toLowerCase();
          final qNormalized =
              q.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toLowerCase();
          final localEntries = knownTeams.entries
              .where(
                (e) => q.isEmpty || e.key.toLowerCase().contains(qLower),
              )
              .toList()
            ..sort(
              (a, b) => a.key.toLowerCase().compareTo(b.key.toLowerCase()),
            );
          final localLower =
              knownTeams.keys.map((k) => k.toLowerCase()).toSet();
          final remoteEntries = qNormalized.length < 4
              ? const <({
                  String id,
                  String name,
                  String? location,
                  String profileCode,
                  List<String> players,
                  List<PlayerProfile> squad,
                })>[]
              : remoteMatches;

          final matchesOpposition =
              q.isNotEmpty && otherSide.isNotEmpty && qLower == otherSide;
          final exactLocalMatch = q.isNotEmpty && localLower.contains(qLower);
          final exactRemoteMatch = q.isNotEmpty &&
              remoteEntries.any(
                (r) =>
                    r.name.toLowerCase() == qLower ||
                    r.profileCode
                            .replaceAll(RegExp(r'[^A-Za-z0-9]'), '')
                            .toLowerCase() ==
                        qNormalized,
              );
          final showCreateTop = q.isNotEmpty &&
              !matchesOpposition &&
              !exactLocalMatch &&
              !exactRemoteMatch;
          final totalRows = (showCreateTop ? 1 : 0) +
              localEntries.length +
              remoteEntries.length;

          void scheduleSearch(String text) {
            debounce?.cancel();
            final trimmed = text.trim();
            final norm = trimmed.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
            if (norm.length < 4) {
              if (remoteMatches.isNotEmpty || searchingRemote) {
                setModalState(() {
                  remoteMatches = const [];
                  searchingRemote = false;
                });
              }
              return;
            }
            final seq = ++searchSeq;
            setModalState(() => searchingRemote = true);
            debounce = Timer(const Duration(milliseconds: 280), () async {
              final hit = await LocalEventStore.instance
                  .lookupTeamByProfileCode(trimmed);
              if (!ctx.mounted || seq != searchSeq) return;
              setModalState(() {
                remoteMatches = (hit != null && !savedTeamIds.contains(hit.id))
                    ? [
                        (
                          id: hit.id,
                          name: hit.name,
                          location: hit.location,
                          profileCode: hit.profileCode,
                          players:
                              hit.squad.map((p) => p.displayName).toList(),
                          squad: hit.squad,
                        ),
                      ]
                    : const [];
                searchingRemote = false;
              });
            });
          }

          void selectFromSubmit() {
            if (q.isEmpty) return;
            final localHit = localEntries
                .where((e) => e.key.toLowerCase() == qLower)
                .firstOrNull;
            if (localHit != null) {
              final hitId = savedTeamIdByLowerName[localHit.key.toLowerCase()];
              final sameTeam = (hitId != null && otherSideId != null)
                  ? hitId == otherSideId
                  : localHit.key.toLowerCase() == otherSide;
              if (!sameTeam) {
                Navigator.pop(
                  ctx,
                  (
                    id: hitId,
                    name: localHit.key,
                    location:
                        savedTeamLocationByLowerName[localHit.key.toLowerCase()],
                    players: localHit.value,
                    squad: const <PlayerProfile>[],
                  ),
                );
                return;
              }
            }
            final remoteHit =
                remoteEntries.where((r) => r.id != otherSideId).firstOrNull;
            if (remoteHit != null) {
              Navigator.pop(
                ctx,
                (
                  id: remoteHit.id,
                  name: remoteHit.name,
                  location: remoteHit.location,
                  players: remoteHit.players,
                  squad: remoteHit.squad,
                ),
              );
              return;
            }
            if (matchesOpposition) return;
            Navigator.pop(
              ctx,
              (
                id: null,
                name: q,
                location: null,
                players: const <String>[],
                squad: const <PlayerProfile>[],
              ),
            );
          }

          final sheetTitle = isScheduleMode
              ? (isBatting ? 'Select Team A' : 'Select Team B')
              : (isBatting ? 'Select batting team' : 'Select bowling team');

          return ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxSheetHeight),
            child: GlassSurface(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(CreaseRadius.sheet),
              ),
              fillColor: c.surfaceSheet,
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                16 + MediaQuery.viewInsetsOf(ctx).bottom,
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CreaseSheetHeader(
                      title: sheetTitle,
                      subtitle:
                          'Pick a saved team, enter an opponent\'s Team ID (e.g. BX-4K9M), or type a new name.',
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: searchCtrl,
                      autofocus: true,
                      textCapitalization: TextCapitalization.words,
                      onChanged: (v) {
                        setModalState(() {});
                        scheduleSearch(v);
                      },
                      onSubmitted: (_) => selectFromSubmit(),
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        hintText: 'Team name or Team ID (e.g. BX-4K9M)',
                        suffixIcon: searchingRemote
                            ? const Padding(
                                padding: EdgeInsets.all(12),
                                child: SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              )
                            : q.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: 'Clear search',
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                    ),
                                    onPressed: () {
                                      searchCtrl.clear();
                                      scheduleSearch('');
                                      setModalState(() {});
                                    },
                                  ),
                      ),
                    ),
                    if (totalRows == 0) ...[
                      const SizedBox(height: 14),
                      Text(
                        matchesOpposition
                            ? '"$q" is already selected as the opposition.'
                            : q.length < 2
                                ? 'Type a team name to search Crease or start with a new team.'
                                : searchingRemote
                                    ? 'Searching Crease…'
                                    : 'No saved teams match "$q".',
                        textAlign: TextAlign.center,
                        style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                              color: matchesOpposition ? c.wicketRed : null,
                            ),
                      ),
                    ] else ...[
                      const SizedBox(height: 10),
                      Flexible(
                        child: Container(
                          decoration: BoxDecoration(
                            color: c.surfaceKey,
                            borderRadius:
                                BorderRadius.circular(CreaseRadius.control),
                            border: Border.all(color: c.hairlineSubtle),
                          ),
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: totalRows,
                            separatorBuilder: (_, _) =>
                                Divider(height: 1, color: c.hairlineSubtle),
                            itemBuilder: (ctx, i) {
                              var cursor = i;
                              if (showCreateTop) {
                                if (cursor == 0) {
                                  return ListTile(
                                    dense: true,
                                    leading: Container(
                                      width: 30,
                                      height: 30,
                                      decoration: BoxDecoration(
                                        color: c.pitchGreenSoft,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Icon(
                                        Icons.add_rounded,
                                        size: 18,
                                        color: c.pitchGreen,
                                      ),
                                    ),
                                    title: Text(
                                      'Use "$q" as new team',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(ctx)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(color: c.pitchGreen),
                                    ),
                                    onTap: () => Navigator.pop(
                                      ctx,
                                      (
                                        id: null,
                                        name: q,
                                        location: null,
                                        players: const <String>[],
                                        squad: const <PlayerProfile>[],
                                      ),
                                    ),
                                  );
                                }
                                cursor--;
                              }
                              final isLocal = cursor < localEntries.length;
                              final remoteItem = isLocal
                                  ? null
                                  : remoteEntries[cursor - localEntries.length];
                              final name = isLocal
                                  ? localEntries[cursor].key
                                  : remoteItem!.name;
                              final players = isLocal
                                  ? localEntries[cursor].value
                                  : remoteItem!.players;
                              final rowId = isLocal
                                  ? savedTeamIdByLowerName[name.toLowerCase()]
                                  : remoteItem!.id;
                              final rowLocation = isLocal
                                  ? savedTeamLocationByLowerName[
                                      name.toLowerCase()]
                                  : remoteItem!.location;
                              final disabled =
                                  (rowId != null && otherSideId != null)
                                      ? rowId == otherSideId
                                      : (isLocal &&
                                          name.toLowerCase() == otherSide);
                              final count = players.length;
                              final sub = disabled
                                  ? 'Already selected as opposition'
                                  : isLocal
                                      ? [
                                          if (rowLocation != null &&
                                              rowLocation.isNotEmpty)
                                            rowLocation,
                                          if (count > 0)
                                            '$count saved player${count == 1 ? '' : 's'}'
                                          else
                                            'Your saved team',
                                        ].join(' · ')
                                      : [
                                          remoteItem!.profileCode,
                                          if (rowLocation != null &&
                                              rowLocation.isNotEmpty)
                                            rowLocation,
                                          if (count > 0)
                                            '$count player${count == 1 ? '' : 's'}',
                                        ].join(' · ');
                              return ListTile(
                                dense: true,
                                enabled: !disabled,
                                leading: CreaseTeamBadge(
                                  name: name,
                                  teamId: rowId,
                                  size: 30,
                                ),
                                title: Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(sub),
                                trailing: disabled
                                    ? null
                                    : Icon(
                                        Icons.chevron_right_rounded,
                                        color: c.inkSecondary,
                                      ),
                                onTap: disabled
                                    ? null
                                    : () => Navigator.pop(
                                          ctx,
                                          (
                                            id: rowId,
                                            name: name,
                                            location: rowLocation,
                                            players: players,
                                            squad: isLocal
                                                ? const <PlayerProfile>[]
                                                : remoteItem!.squad,
                                          ),
                                        ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );

  debounce?.cancel();
  Future<void>.delayed(const Duration(milliseconds: 500), searchCtrl.dispose);
  return picked;
}
