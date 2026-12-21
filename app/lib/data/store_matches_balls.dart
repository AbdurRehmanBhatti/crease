part of 'local_event_store.dart';

extension LocalEventStoreMatchesBalls on LocalEventStore {
  // ── Matches & Ball Events CRUD ────────────────────────────────────────────

  Future<List<MatchConfig>> listMatches() async {
    final db = await database;
    final rows = await db.query('matches', orderBy: 'created_at DESC');
    return rows.map(MatchConfig.fromMap).toList();
  }

  Future<List<MatchConfig>> listMatchesForTournament(
    String tournamentId,
  ) async {
    final db = await database;
    final rows = await db.query(
      'matches',
      where: 'tournament_id = ?',
      whereArgs: [tournamentId],
      orderBy: 'created_at ASC',
    );
    return rows.map(MatchConfig.fromMap).toList();
  }

  Future<MatchConfig?> getMatch(String matchId) async {
    final db = await database;
    final rows = await db.query(
      'matches',
      where: 'id = ?',
      whereArgs: [matchId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return MatchConfig.fromMap(rows.first);
  }

  Future<void> saveMatch(MatchConfig config) async {
    final db = await database;
    final prev = await db.query(
      'matches',
      columns: ['balls_hydrated'],
      where: 'id = ?',
      whereArgs: [config.id],
      limit: 1,
    );
    final map = Map<String, Object?>.from(config.toMap());
    map['synced'] = 0;
    map['balls_hydrated'] =
        prev.isNotEmpty ? (prev.first['balls_hydrated'] ?? 1) : 1;
    await db.insert(
      'matches',
      map,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await refreshMatchSummary(config.id, config: config);
  }

  /// Adds a new player mid-match.
  /// - If [addToOwnedSquad] is true and the team is owned locally, creates a
  ///   real `players` row and attaches its UUID to the match roster.
  /// - Otherwise (e.g. opposition sub or quick ad-hoc match), adds a UUID to
  ///   `match.adHocPlayers` without mutating any club's `public.players`.
  Future<({MatchConfig config, String playerId})?> addPlayerToMatchSide(
    String matchId, {
    required MatchSide side,
    required String playerName,
    bool addToOwnedSquad = false,
  }) async {
    final clean = playerName.trim();
    if (clean.isEmpty) return null;
    final existing = await getMatch(matchId);
    if (existing == null) return null;

    final teamId = existing.teamIdForSide(side);
    String? resolvedId;

    if (teamId != null && teamId.isNotEmpty) {
      final team = await getTeam(teamId);
      final existingPlayer = team?.playerByName(clean);
      if (existingPlayer != null) {
        resolvedId = existingPlayer.id;
      } else if (addToOwnedSquad && team != null && team.isOwner) {
        final created = await addPlayerToClub(
          teamId: team.id,
          displayName: clean,
        );
        resolvedId = created.id;
      }
    }

    MatchConfig updated;
    if (resolvedId != null) {
      final nextA = side == MatchSide.a &&
              !existing.teamAPlayerIds.contains(resolvedId)
          ? [...existing.teamAPlayerIds, resolvedId]
          : existing.teamAPlayerIds;
      final nextB = side == MatchSide.b &&
              !existing.teamBPlayerIds.contains(resolvedId)
          ? [...existing.teamBPlayerIds, resolvedId]
          : existing.teamBPlayerIds;
      updated = existing.copyWith(
        teamAPlayerIds: nextA,
        teamBPlayerIds: nextB,
      );
    } else {
      final res = existing.ensureAdHocPlayer(
        clean,
        LocalEventStore._uuid.v4,
        addToSide: side,
      );
      updated = res.config;
      resolvedId = res.playerId;
    }

    await saveMatch(updated);
    return (config: updated, playerId: resolvedId);
  }

  /// Removes a player from a match's lineup (`teamAPlayerIds` / `teamBPlayerIds`)
  /// without ever modifying or deleting any club's official `players` table.
  Future<MatchConfig?> removePlayerFromMatchSide(
    String matchId, {
    required MatchSide side,
    required String playerId,
  }) async {
    final existing = await getMatch(matchId);
    if (existing == null) return null;
    final nextA = side == MatchSide.a
        ? existing.teamAPlayerIds.where((id) => id != playerId).toList()
        : existing.teamAPlayerIds;
    final nextB = side == MatchSide.b
        ? existing.teamBPlayerIds.where((id) => id != playerId).toList()
        : existing.teamBPlayerIds;
    final stillReferenced = nextA.contains(playerId) || nextB.contains(playerId);
    final nextAdHoc = (!stillReferenced && existing.adHocPlayers.containsKey(playerId))
        ? (Map<String, String>.from(existing.adHocPlayers)..remove(playerId))
        : existing.adHocPlayers;
    final updated = existing.copyWith(
      teamAPlayerIds: nextA,
      teamBPlayerIds: nextB,
      adHocPlayers: nextAdHoc,
    );
    await saveMatch(updated);
    return updated;
  }

  /// Replaces the pre-match player IDs for [side] locally (if stored on this
  /// device) and pushes the change via the side-scoped `update_scheduled_match_squad`
  /// RPC so Team A's owner/scheduler and Team B's owner can each manage only
  /// their own lineup.
  Future<bool> setScheduledMatchSideSquad(
    String matchId, {
    required MatchSide side,
    required List<String> playerIds,
  }) async {
    final existing = await getMatch(matchId);
    if (existing != null) {
      final nextA = side == MatchSide.a ? playerIds : existing.teamAPlayerIds;
      final nextB = side == MatchSide.b ? playerIds : existing.teamBPlayerIds;
      final updated = existing.copyWith(
        teamAPlayerIds: nextA,
        teamBPlayerIds: nextB,
      );
      await saveMatch(updated);
      if (existing.isDemo) return true;
    }

    if (!isSignedInAccount) return existing != null;

    try {
      await Supabase.instance.client.rpc(
        'update_scheduled_match_squad',
        params: {
          'p_match_id': matchId,
          'p_side': side == MatchSide.a ? 'a' : 'b',
          'p_player_ids': playerIds,
        },
      );
      return true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('update_scheduled_match_squad failed: $e');
      }
      return existing != null;
    }
  }

  /// Updates the scheduled kickoff date/time and optional venue of a match,
  /// saving locally first and syncing best-effort to Supabase when signed in.
  Future<MatchConfig?> updateMatchSchedule(
    String matchId, {
    required DateTime scheduledAt,
    String? venue,
    bool clearVenue = false,
  }) async {
    final existing = await getMatch(matchId);
    if (existing == null) return null;
    final cleanVenue = venue?.trim();
    final updated = existing.copyWith(
      scheduledAt: scheduledAt,
      venue: (cleanVenue != null && cleanVenue.isNotEmpty) ? cleanVenue : null,
      clearVenue: clearVenue || (venue != null && (cleanVenue == null || cleanVenue.isEmpty)),
    );
    await saveMatch(updated);
    if (isSignedInAccount && !updated.isDemo) {
      try {
        await ensureMatchSyncedToSupabase(matchId);
      } catch (e) {
        if (kDebugMode) debugPrint('updateMatchSchedule cloud sync skipped: $e');
      }
    }
    return updated;
  }

  /// Transitions a scheduled match (`scheduledAt != null && startedAt == null`)
  /// into an active live match on the exact same `matchId`, recording toss,
  /// batting order, optional opening players, and `startedAt = now`.
  Future<MatchConfig?> startScheduledMatch(
    String matchId, {
    required MatchSide battingFirstSide,
    MatchSide? tossWinnerSide,
    TossDecision? tossDecision,
    String? openingStriker1Id,
    String? openingNonStriker1Id,
    String? openingBowler1Id,
    Map<String, String>? extraAdHocPlayers,
    List<String>? teamAPlayerIds,
    List<String>? teamBPlayerIds,
  }) async {
    final existing = await getMatch(matchId);
    if (existing == null) return null;
    final updated = existing.copyWith(
      battingFirstSide: battingFirstSide,
      tossWinnerSide: tossWinnerSide,
      tossDecision: tossDecision,
      clearToss: tossWinnerSide == null || tossDecision == null,
      openingStriker1Id: openingStriker1Id ?? existing.openingStriker1Id,
      openingNonStriker1Id:
          openingNonStriker1Id ?? existing.openingNonStriker1Id,
      openingBowler1Id: openingBowler1Id ?? existing.openingBowler1Id,
      adHocPlayers: extraAdHocPlayers != null
          ? {...existing.adHocPlayers, ...extraAdHocPlayers}
          : existing.adHocPlayers,
      teamAPlayerIds: teamAPlayerIds ?? existing.teamAPlayerIds,
      teamBPlayerIds: teamBPlayerIds ?? existing.teamBPlayerIds,
      startedAt: DateTime.now(),
    );
    await saveMatch(updated);
    if (isSignedInAccount && !updated.isDemo) {
      try {
        await ensureMatchSyncedToSupabase(matchId);
      } catch (e) {
        if (kDebugMode) debugPrint('startScheduledMatch cloud sync skipped: $e');
      }
    }
    return updated;
  }

  Future<void> deleteMatch(String matchId) async {
    final db = await database;
    await deleteMatchSummaryRows([matchId]);
    await db.delete('ball_events', where: 'match_id = ?', whereArgs: [matchId]);
    await db.delete('matches', where: 'id = ?', whereArgs: [matchId]);
    try {
      if (isSignedInAccount) {
        await Supabase.instance.client
            .from('matches')
            .delete()
            .eq('id', matchId);
      }
    } catch (_) {}
  }

  Future<List<BallEvent>> getBallEvents(String matchId) async {
    final db = await database;
    final rows = await db.query(
      'ball_events',
      where: 'match_id = ?',
      whereArgs: [matchId],
      orderBy: 'innings_number ASC, sequence_number ASC',
    );
    return rows.map(BallEvent.fromMap).toList();
  }

  Future<void> appendBallEvent(
    BallEvent event, {
    MatchConfig? config,
    List<BallEvent>? allEvents,
    DerivedMatchState? derived,
  }) async {
    final db = await database;
    await db.insert(
      'ball_events',
      event.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await refreshMatchSummary(
      event.matchId,
      config: config,
      events: allEvents,
      derived: derived,
    );
  }

  Future<void> appendBallEventsBatch(List<BallEvent> events) async {
    if (events.isEmpty) return;
    final db = await database;
    final batch = db.batch();
    for (final e in events) {
      batch.insert(
        'ball_events',
        e.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
    await refreshMatchSummariesBatch(events.map((e) => e.matchId));
  }

  Future<void> updateBallEvent(BallEvent event) async {
    final db = await database;
    await db.update(
      'ball_events',
      event.copyWith(synced: false).toMap(),
      where: 'id = ?',
      whereArgs: [event.id],
    );
    await refreshMatchSummary(event.matchId);
  }

  Future<BallEvent?> undoLastBall(String matchId, int inningsNumber) async {
    final db = await database;
    final rows = await db.query(
      'ball_events',
      where: 'match_id = ? AND innings_number = ? AND voided = 0',
      whereArgs: [matchId, inningsNumber],
      orderBy: 'sequence_number DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final last = BallEvent.fromMap(rows.first);
    await db.update(
      'ball_events',
      {'voided': 1, 'synced': 0},
      where: 'id = ?',
      whereArgs: [last.id],
    );
    await refreshMatchSummary(matchId);
    return last;
  }

  Future<void> voidBallById(String ballId) async {
    final db = await database;
    final matchRows = await db.query(
      'ball_events',
      columns: ['match_id'],
      where: 'id = ?',
      whereArgs: [ballId],
      limit: 1,
    );
    await db.update(
      'ball_events',
      {'voided': 1, 'synced': 0},
      where: 'id = ?',
      whereArgs: [ballId],
    );
    final mid =
        matchRows.isNotEmpty ? matchRows.first['match_id'] as String? : null;
    if (mid != null && mid.isNotEmpty) {
      await refreshMatchSummary(mid);
    } else {
      _invalidateDerivedCache();
    }
  }

  // ── Remote Match Bundle (Single Round-Trip RPC) & Sync ────────────────────

  Future<
      ({
        MatchConfig config,
        List<BallEvent> events,
        Map<String, String> playerNamesById,
        Map<String, String> teamNamesById,
        Map<String, String> teamLogosById,
        Map<String, ({String role, String? designation})> playerMetaById,
      })?> fetchRemoteMatch(String matchId) async {
    try {
      final raw = await Supabase.instance.client.rpc(
        'get_live_match_bundle',
        params: {'p_match_id': matchId},
      );
      if (raw == null || raw is! Map) return null;
      final bundle = Map<String, dynamic>.from(raw);
      final matchRaw = bundle['match'];
      if (matchRaw is! Map) return null;

      final config = MatchConfig.fromMap(Map<String, Object?>.from(matchRaw));
      final rawTeams = (bundle['teams'] as List?) ?? const [];
      final teamNames = <String, String>{};
      final teamLogos = <String, String>{};
      for (final t in rawTeams) {
        if (t is Map) {
          final id = (t['id'] as String?) ?? '';
          final name = (t['name'] as String?) ?? '';
          final logo = (t['logo_url'] as String?)?.trim() ?? '';
          if (id.isNotEmpty && name.isNotEmpty) teamNames[id] = name;
          if (id.isNotEmpty && logo.isNotEmpty) teamLogos[id] = logo;
        }
      }

      final rawPlayers = (bundle['players'] as List?) ?? const [];
      final playerNames = <String, String>{...config.adHocPlayers};
      final playerMeta = <String, ({String role, String? designation})>{};
      for (final p in rawPlayers) {
        if (p is Map) {
          final id = (p['id'] as String?) ?? '';
          final name = (p['display_name'] as String?) ?? '';
          final role = (p['role'] as String?)?.trim() ?? '';
          final designation = (p['designation'] as String?)?.trim();
          if (id.isNotEmpty && name.isNotEmpty) playerNames[id] = name;
          if (id.isNotEmpty) {
            playerMeta[id] = (
              role: role,
              designation:
                  (designation != null && designation.isNotEmpty)
                      ? designation
                      : null,
            );
          }
        }
      }

      final rawEvents = (bundle['events'] as List?) ?? const [];
      final events = rawEvents
          .whereType<Map>()
          .map(
            (r) => BallEvent.fromMap(Map<String, Object?>.from(r))
                .copyWith(synced: true),
          )
          .toList();

      return (
        config: config,
        events: events,
        playerNamesById: playerNames,
        teamNamesById: teamNames,
        teamLogosById: teamLogos,
        playerMetaById: playerMeta,
      );
    } catch (e) {
      if (kDebugMode) debugPrint('fetchRemoteMatch error: $e');
      return null;
    }
  }

  /// Merges a remote `matches` row into a [MatchConfig], preserving local
  /// optional columns if an older server payload omits those keys.
  static MatchConfig mergeRemoteMatchConfig(
    Map<String, Object?> matchRawMap, {
    MatchConfig? existingLocal,
  }) {
    var config = MatchConfig.fromMap(matchRawMap);
    if (existingLocal != null) {
      if (!matchRawMap.containsKey('visibility')) {
        config = config.copyWith(visibility: existingLocal.visibility);
      }
      if (!matchRawMap.containsKey('venue') && existingLocal.venue != null) {
        config = config.copyWith(venue: existingLocal.venue);
      }
      if (!matchRawMap.containsKey('toss_winner_side') &&
          existingLocal.tossWinnerSide != null) {
        config = config.copyWith(
          tossWinnerSide: existingLocal.tossWinnerSide,
          tossDecision: existingLocal.tossDecision,
        );
      }
      if (!matchRawMap.containsKey('scheduled_at') &&
          existingLocal.scheduledAt != null) {
        config = config.copyWith(scheduledAt: existingLocal.scheduledAt);
      }
      if (!matchRawMap.containsKey('started_at') &&
          existingLocal.startedAt != null) {
        config = config.copyWith(startedAt: existingLocal.startedAt);
      }
    }
    return config;
  }

  Future<bool> pullRemoteMatchToLocal(
    String matchId, {
    bool deferRefresh = false,
  }) async {
    try {
      final raw = await Supabase.instance.client.rpc(
        'get_live_match_bundle',
        params: {'p_match_id': matchId},
      );
      if (raw == null || raw is! Map) return false;
      final bundle = Map<String, dynamic>.from(raw);
      final matchRaw = bundle['match'];
      if (matchRaw is! Map) return false;

      final db = await database;
      final existingLocal = await getMatch(matchId);
      final config = mergeRemoteMatchConfig(
        Map<String, Object?>.from(matchRaw),
        existingLocal: existingLocal,
      );
      final matchMap = Map<String, Object?>.from(config.toMap());
      matchMap['synced'] = 1;
      matchMap['balls_hydrated'] = 1;

      // Pre-query distinct local team IDs once instead of N+1 SELECTs inside
      // the players loop.
      final rawPlayers = (bundle['players'] as List?) ?? const [];
      final parsedPlayers = <PlayerProfile>[];
      final candidateTeamIds = <String>{};
      for (final p in rawPlayers) {
        if (p is Map) {
          final prof = PlayerProfile.fromMap(Map<String, Object?>.from(p))
              .copyWith(synced: true);
          parsedPlayers.add(prof);
          if (prof.teamId.isNotEmpty) candidateTeamIds.add(prof.teamId);
        }
      }
      final existingTeamIds = <String>{};
      if (candidateTeamIds.isNotEmpty) {
        final ids = candidateTeamIds.toList();
        final placeholders = List.filled(ids.length, '?').join(', ');
        final teamRows = await db.query(
          'teams',
          columns: ['id'],
          where: 'id IN ($placeholders)',
          whereArgs: ids,
        );
        for (final r in teamRows) {
          final id = r['id']?.toString();
          if (id != null) existingTeamIds.add(id);
        }
      }

      final rawEvents = (bundle['events'] as List?) ?? const [];
      final parsedEvents = <BallEvent>[
        for (final r in rawEvents)
          if (r is Map)
            BallEvent.fromMap(Map<String, Object?>.from(r))
                .copyWith(synced: true),
      ];

      await db.transaction((txn) async {
        await txn.insert(
          'matches',
          matchMap,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        final batch = txn.batch();
        for (final prof in parsedPlayers) {
          if (existingTeamIds.contains(prof.teamId)) {
            batch.insert(
              'players',
              prof.toMap(),
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        }
        for (final ev in parsedEvents) {
          batch.insert(
            'ball_events',
            ev.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        await batch.commit(noResult: true);
      });

      if (!deferRefresh) {
        await refreshDirectory();
        await refreshMatchSummary(
          matchId,
          config: config,
          events: parsedEvents,
        );
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> ensureMatchSyncedToSupabase(
    String matchId, {
    MatchConfig? match,
    bool syncLiveSummary = true,
    bool force = false,
  }) async {
    final uid = signedInUserId;
    if (uid == null) return false;
    final db = await database;
    if (!force) {
      final rows = await db.query(
        'matches',
        columns: ['synced', 'is_demo'],
        where: 'id = ?',
        whereArgs: [matchId],
        limit: 1,
      );
      if (rows.isEmpty) return false;
      if ((rows.first['is_demo'] as num? ?? 0) != 0) return false;
      if ((rows.first['synced'] as num? ?? 0) == 1) return false;
    }
    final resolvedMatch = match ?? await getMatch(matchId);
    if (resolvedMatch == null || resolvedMatch.isDemo) return false;

    final client = Supabase.instance.client;
    if (resolvedMatch.tournamentId != null &&
        resolvedMatch.tournamentId!.isNotEmpty) {
      await syncTournamentToSupabase(resolvedMatch.tournamentId!);
    }
    if (resolvedMatch.teamAId != null && resolvedMatch.teamAId!.isNotEmpty) {
      await syncTeamToSupabase(resolvedMatch.teamAId!);
    }
    if (resolvedMatch.teamBId != null && resolvedMatch.teamBId!.isNotEmpty) {
      await syncTeamToSupabase(resolvedMatch.teamBId!);
    }

    final existingMatch = await client
        .from('matches')
        .select('id, owner_id')
        .eq('id', resolvedMatch.id)
        .maybeSingle();

    final sharedFields = <String, Object?>{
      'team_a_id': resolvedMatch.teamAId,
      'team_b_id': resolvedMatch.teamBId,
      'team_a': resolvedMatch.teamA,
      'team_b': resolvedMatch.teamB,
      'batting_first_side': resolvedMatch.battingFirstSide.name,
      'toss_winner_side': resolvedMatch.tossWinnerSide?.name,
      'toss_decision': resolvedMatch.tossDecision?.name,
      'overs_limit': resolvedMatch.oversLimit,
      'players_per_side': resolvedMatch.playersPerSide,
      'last_man_stands': resolvedMatch.lastManStands,
      'max_overs_per_bowler': resolvedMatch.maxOversPerBowler,
      'format_label': resolvedMatch.formatLabel,
      'opening_striker_1_id': resolvedMatch.openingStriker1Id,
      'opening_non_striker_1_id': resolvedMatch.openingNonStriker1Id,
      'opening_bowler_1_id': resolvedMatch.openingBowler1Id,
      'opening_striker_2_id': resolvedMatch.openingStriker2Id,
      'opening_non_striker_2_id': resolvedMatch.openingNonStriker2Id,
      'opening_bowler_2_id': resolvedMatch.openingBowler2Id,
      'team_a_player_ids': resolvedMatch.teamAPlayerIds,
      'team_b_player_ids': resolvedMatch.teamBPlayerIds,
      'ad_hoc_players': resolvedMatch.adHocPlayers,
      'tournament_stage': resolvedMatch.tournamentStage,
      'fixture_index': resolvedMatch.fixtureIndex,
      'is_test_match': resolvedMatch.isTestMatch,
      'declared_innings': resolvedMatch.declaredInnings,
      'follow_on_enforced': resolvedMatch.followOnEnforced,
      'first_innings_target_override': resolvedMatch.firstInningsTargetOverride,
      'visibility': resolvedMatch.visibility.name,
      'venue': resolvedMatch.venue,
      'scheduled_at': resolvedMatch.scheduledAt?.millisecondsSinceEpoch,
      'started_at': resolvedMatch.startedAt?.millisecondsSinceEpoch,
    };

    if (existingMatch == null) {
      await client.from('matches').insert({
        'id': resolvedMatch.id,
        'owner_id': uid,
        'tournament_id': resolvedMatch.tournamentId,
        'is_demo': resolvedMatch.isDemo,
        'created_at': resolvedMatch.createdAt.millisecondsSinceEpoch,
        ...sharedFields,
      });
    } else {
      final isOwner = existingMatch['owner_id'] == uid;
      await client.from('matches').update({
        ...sharedFields,
        if (isOwner) 'tournament_id': resolvedMatch.tournamentId,
        if (isOwner) 'is_demo': resolvedMatch.isDemo,
      }).eq('id', resolvedMatch.id);
    }

    await db.update(
      'matches',
      {'synced': 1},
      where: 'id = ?',
      whereArgs: [matchId],
    );
    if (syncLiveSummary) {
      await syncMatchLiveSummary(matchId, config: resolvedMatch);
    }
    return true;
  }

  Future<int> syncPendingToSupabase(String matchId) async {
    try {
      final uid = signedInUserId;
      if (uid == null) return 0;
      final match = await getMatch(matchId);
      if (match == null || match.isDemo) return 0;

      final matchWasSyncedNow = await ensureMatchSyncedToSupabase(
        matchId,
        match: match,
        syncLiveSummary: false,
      );

      final db = await database;
      final unsyncedRows = await db.query(
        'ball_events',
        where: 'match_id = ? AND synced = 0',
        whereArgs: [matchId],
        orderBy: 'innings_number ASC, sequence_number ASC',
      );
      if (unsyncedRows.isEmpty) {
        if (matchWasSyncedNow) {
          await syncMatchLiveSummary(matchId, config: match);
        }
        return 0;
      }

      final events = unsyncedRows.map(BallEvent.fromMap).toList();
      final client = Supabase.instance.client;
      final existingRows = await client
          .from('ball_events')
          .select('id')
          .inFilter('id', [for (final e in events) e.id]);
      final existingIds = <String>{
        for (final r in (existingRows as List)) (r as Map)['id'].toString(),
      };

      final toInsert = <Map<String, Object?>>[];
      final toUpdate = <BallEvent>[];
      for (final e in events) {
        if (existingIds.contains(e.id)) {
          toUpdate.add(e);
        } else {
          toInsert.add({
            'id': e.id,
            'match_id': e.matchId,
            'owner_id': uid,
            'innings_number': e.inningsNumber,
            'sequence_number': e.sequenceNumber,
            'striker_id': e.strikerId,
            'non_striker_id': e.nonStrikerId,
            'bowler_id': e.bowlerId,
            'runs_off_bat': e.runsOffBat,
            'extra_type': e.extraType.name,
            'extra_runs': e.extraRuns,
            'is_wicket': e.isWicket,
            'wicket_type': e.wicketType?.name,
            'dismissed_batter_id': e.dismissedBatterId,
            'fielder_id': e.fielderId,
            'next_batter_id': e.nextBatterId,
            'voided': e.voided,
            'created_at': e.createdAt.millisecondsSinceEpoch,
          });
        }
      }

      if (toInsert.isNotEmpty) {
        await client.from('ball_events').insert(toInsert);
      }
      for (final e in toUpdate) {
        await client.from('ball_events').update({
          'innings_number': e.inningsNumber,
          'sequence_number': e.sequenceNumber,
          'striker_id': e.strikerId,
          'non_striker_id': e.nonStrikerId,
          'bowler_id': e.bowlerId,
          'runs_off_bat': e.runsOffBat,
          'extra_type': e.extraType.name,
          'extra_runs': e.extraRuns,
          'is_wicket': e.isWicket,
          'wicket_type': e.wicketType?.name,
          'dismissed_batter_id': e.dismissedBatterId,
          'fielder_id': e.fielderId,
          'next_batter_id': e.nextBatterId,
          'voided': e.voided,
        }).eq('id', e.id);
      }

      final batch = db.batch();
      for (final e in events) {
        batch.update(
          'ball_events',
          {'synced': 1},
          where: 'id = ?',
          whereArgs: [e.id],
        );
      }
      await batch.commit(noResult: true);
      await markMatchSummarySynced(matchId);

      // Derive once and reuse across live summary + cloud player stats push.
      final allEvents = await getBallEvents(matchId);
      final derived = deriveMatch(match, allEvents);
      await syncMatchLiveSummary(
        matchId,
        config: match,
        events: allEvents,
        derived: derived,
      );
      await syncMatchPlayerStatsIfReady(
        matchId,
        config: match,
        events: allEvents,
        derived: derived,
      );
      return events.length;
    } catch (e) {
      if (kDebugMode) debugPrint('syncPendingToSupabase skipped: $e');
      return 0;
    }
  }

  // ── Scorer Handover ───────────────────────────────────────────────────────

  Future<String> createScorerHandoverCode(String matchId) async {
    requireSignedInUserId();
    await ensureMatchSyncedToSupabase(matchId);
    final result = await Supabase.instance.client.rpc(
      'create_scorer_handover_code',
      params: {'p_match_id': matchId},
    );
    return result.toString();
  }

  Future<String> claimScorerBaton(String joinCode) async {
    requireSignedInUserId();
    final raw = await Supabase.instance.client.rpc(
      'claim_scorer_baton',
      params: {'p_join_code': joinCode.trim()},
    );
    final map = Map<String, dynamic>.from(raw as Map);
    if (map['ok'] != true) {
      throw CreaseRpcException(
        (map['error'] as String?) ?? 'invalid_code',
        retryAfterSeconds: (map['retry_after_seconds'] as num?)?.toInt(),
      );
    }
    final matchId = map['match_id'] as String;
    await pullRemoteMatchToLocal(matchId);
    return matchId;
  }

  Future<void> reclaimScorerBaton(String matchId) async {
    requireSignedInUserId();
    await Supabase.instance.client.rpc(
      'reclaim_scorer_baton',
      params: {'p_match_id': matchId},
    );
    await pullRemoteMatchToLocal(matchId);
  }

  Future<String?> fetchActiveScorerId(String matchId) async {
    try {
      final row = await Supabase.instance.client
          .from('matches')
          .select('active_scorer_id')
          .eq('id', matchId)
          .maybeSingle();
      return row?['active_scorer_id'] as String?;
    } catch (_) {
      return null;
    }
  }

  Future<int> pullMatchesForTeam(String teamId, {String? teamName}) async {
    if (!CreaseSecurity.isValidUuid(teamId)) return 0;
    try {
      final client = Supabase.instance.client;
      final rows = await client
          .from('matches')
          .select('id')
          .or('team_a_id.eq.$teamId,team_b_id.eq.$teamId')
          .order('created_at', ascending: false)
          .limit(30);
      final matchIds = <String>[
        for (final raw in (rows as List))
          if ((raw as Map)['id'] is String) raw['id'] as String,
      ];
      final pulledIds = <String>[];
      for (var i = 0; i < matchIds.length; i += 4) {
        final chunk = matchIds.sublist(
          i,
          (i + 4).clamp(0, matchIds.length),
        );
        final results = await Future.wait(
          chunk.map((mid) => pullRemoteMatchToLocal(mid, deferRefresh: true)),
        );
        for (var j = 0; j < chunk.length; j++) {
          if (results[j]) pulledIds.add(chunk[j]);
        }
      }
      if (pulledIds.isNotEmpty) {
        await refreshDirectory();
        await refreshMatchSummariesBatch(pulledIds);
      }
      return pulledIds.length;
    } catch (_) {
      return 0;
    }
  }

  Future<int> pullLatestForMyTeams() async {
    if (!isSignedInAccount) return 0;
    await pullRostersForLocalTeams();
    final delta = await pullMatchesDeltaFromSupabase();
    if (delta.ok) return delta.updatedMatches;

    final teams = await listTeams();
    var total = 0;
    for (final t in teams.where((t) => t.isMyTeam)) {
      total += await pullMatchesForTeam(t.id, teamName: t.name);
    }
    return total;
  }
}
