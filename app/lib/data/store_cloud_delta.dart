part of 'local_event_store.dart';

extension LocalEventStoreCloudDelta on LocalEventStore {
  static String _deltaCursorKey(String uid) => 'last_delta_sync_ms:$uid';

  /// Returns `true` if `match_id` is absent locally or already has its full
  /// `ball_events` hydrated in SQLite (`balls_hydrated = 1`).
  Future<bool> isMatchBallsHydrated(String matchId) async {
    final db = await database;
    final rows = await db.query(
      'matches',
      columns: ['balls_hydrated'],
      where: 'id = ?',
      whereArgs: [matchId],
      limit: 1,
    );
    if (rows.isEmpty) return false;
    return (rows.first['balls_hydrated'] as num? ?? 1).toInt() == 1;
  }

  /// Lazily downloads `ball_events` from Supabase ONLY when a cloud-pulled match
  /// (`balls_hydrated = 0`) is actually opened for Scorecard or Scoring.
  Future<bool> ensureMatchBallsHydrated(String matchId) async {
    final db = await database;
    final rows = await db.query(
      'matches',
      columns: ['balls_hydrated'],
      where: 'id = ?',
      whereArgs: [matchId],
      limit: 1,
    );
    if (rows.isEmpty) return false;
    if ((rows.first['balls_hydrated'] as num? ?? 1).toInt() == 1) {
      return true;
    }
    return pullRemoteMatchToLocal(matchId);
  }

  /// Hydrates any `balls_hydrated = 0` fixtures belonging to [tournamentId]
  /// when the user opens that specific tournament's detail screen.
  Future<void> hydratePendingTournamentMatches(String tournamentId) async {
    final db = await database;
    final rows = await db.query(
      'matches',
      columns: ['id'],
      where: 'tournament_id = ? AND balls_hydrated = 0',
      whereArgs: [tournamentId],
    );
    for (final row in rows) {
      final mid = row['id'] as String?;
      if (mid != null && mid.isNotEmpty) {
        await pullRemoteMatchToLocal(mid);
      }
    }
  }

  /// Free-Tier-optimized cloud CQRS stats sync:
  /// - Never writes during `live` ball taps or on `scheduled` / `demo` matches.
  /// - Pushes `public.player_match_stats` only on `inningsBreak` / `completed`
  ///   when the active ball count changed since the last synced stats push.
  Future<void> syncMatchPlayerStatsIfReady(
    String matchId, {
    MatchConfig? config,
    List<BallEvent>? events,
    DerivedMatchState? derived,
  }) async {
    try {
      if (!isSignedInAccount) return;
      final cfg = config ?? await getMatch(matchId);
      if (cfg == null || cfg.isDemo) return;

      final evs = events ?? await getBallEvents(matchId);
      final state = derived ?? deriveMatch(cfg, evs);
      if (state.status != MatchStatus.completed &&
          state.status != MatchStatus.inningsBreak) {
        return;
      }

      final activeBalls = evs.where((e) => !e.voided).length;
      final db = await database;
      final sumRows = await db.query(
        'match_summaries',
        columns: ['cloud_stats_synced_balls'],
        where: 'match_id = ?',
        whereArgs: [matchId],
        limit: 1,
      );
      final prevSyncedBalls = sumRows.isNotEmpty
          ? (sumRows.first['cloud_stats_synced_balls'] as num? ?? -1).toInt()
          : -1;
      if (prevSyncedBalls == activeBalls) return;

      final records = extractPlayerMatchStatRecords(state)
          .where((r) => CreaseSecurity.isValidUuid(r.playerId))
          .toList();
      final client = Supabase.instance.client;
      if (records.isNotEmpty) {
        final nowMs = DateTime.now().millisecondsSinceEpoch;
        await client.from('player_match_stats').upsert(
          [for (final r in records) r.toCloudMap(updatedAtMs: nowMs)],
          onConflict: 'match_id,player_id,side',
        );
      }

      await db.update(
        'match_summaries',
        {'cloud_stats_synced_balls': activeBalls},
        where: 'match_id = ?',
        whereArgs: [matchId],
      );
    } catch (e) {
      if (kDebugMode) debugPrint('syncMatchPlayerStatsIfReady skipped: $e');
    }
  }

  /// Cursor-based 1-round-trip delta pull (`pull_user_matches_delta`):
  /// pulls ONLY changed `matches` + `match_live_summary` + `player_match_stats`
  /// since the stored `last_delta_sync_ms:<uid>` cursor — transferring zero
  /// `ball_events` to keep egress minimal on Supabase Free Tier.
  Future<({bool ok, int updatedMatches})> pullMatchesDeltaFromSupabase({
    bool forceFull = false,
  }) async {
    final uid = signedInUserId;
    if (uid == null) return (ok: false, updatedMatches: 0);

    try {
      final db = await database;
      final cursorKey = _deltaCursorKey(uid);
      var sinceMs = 0;
      if (!forceFull) {
        final curRows = await db.query(
          'app_settings',
          columns: ['value'],
          where: 'key = ?',
          whereArgs: [cursorKey],
          limit: 1,
        );
        if (curRows.isNotEmpty) {
          sinceMs = int.tryParse(curRows.first['value'] as String? ?? '') ?? 0;
        }
      }

      final teams = await listTeams();
      final teamIds = [
        for (final t in teams)
          if (CreaseSecurity.isValidUuid(t.id)) t.id,
      ];

      final raw = await Supabase.instance.client.rpc(
        'pull_user_matches_delta',
        params: {
          'p_since_ms': sinceMs,
          'p_team_ids': teamIds,
          'p_limit': 150,
        },
      );
      if (raw == null || raw is! Map) {
        return (ok: false, updatedMatches: 0);
      }
      final payload = Map<String, dynamic>.from(raw);
      final rawMatches = (payload['matches'] as List?) ?? const [];
      final rawSummaries = (payload['summaries'] as List?) ?? const [];
      final rawStats = (payload['player_stats'] as List?) ?? const [];
      final serverNowMs =
          (payload['server_now_ms'] as num?)?.toInt() ?? sinceMs;

      if (rawMatches.isEmpty) {
        if (serverNowMs > sinceMs) {
          await db.insert(
            'app_settings',
            {'key': cursorKey, 'value': '$serverNowMs'},
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        return (ok: true, updatedMatches: 0);
      }

      final summaryByMatchId = <String, Map<String, Object?>>{};
      for (final item in rawSummaries) {
        if (item is Map) {
          final m = Map<String, Object?>.from(item);
          final mid = m['match_id']?.toString();
          if (mid != null && mid.isNotEmpty) {
            summaryByMatchId[mid] = m;
          }
        }
      }

      final statsByMatchId = <String, List<PlayerMatchStatRecord>>{};
      for (final item in rawStats) {
        if (item is Map) {
          final rec = PlayerMatchStatRecord.fromCloudMap(
            Map<String, Object?>.from(item),
          );
          statsByMatchId
              .putIfAbsent(rec.matchId, () => <PlayerMatchStatRecord>[])
              .add(rec);
        }
      }

      var updated = 0;
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final teamNames = Map<String, String>.from(directory.teamNamesById);

      for (final item in rawMatches) {
        if (item is! Map) continue;
        final matchRaw = Map<String, Object?>.from(item);
        final mid = matchRaw['id']?.toString() ?? '';
        if (mid.isEmpty) continue;

        final existingLocal = await getMatch(mid);
        final unsyncedBalls = await db.query(
          'ball_events',
          columns: ['id'],
          where: 'match_id = ? AND synced = 0',
          whereArgs: [mid],
          limit: 1,
        );
        if (unsyncedBalls.isNotEmpty) {
          // Local scorer has unsynced edits — do not overwrite with cloud state.
          continue;
        }

        final config = LocalEventStoreMatchesBalls.mergeRemoteMatchConfig(
          matchRaw,
          existingLocal: existingLocal,
        );

        final remoteSummaryMap = summaryByMatchId[mid];
        final remoteBallsCount =
            (remoteSummaryMap?['balls_count'] as num?)?.toInt();

        var keepHydrated = false;
        if (existingLocal != null) {
          final localMeta = await db.query(
            'matches',
            columns: ['balls_hydrated'],
            where: 'id = ?',
            whereArgs: [mid],
            limit: 1,
          );
          final wasHydrated =
              (localMeta.firstOrNull?['balls_hydrated'] as num? ?? 0).toInt() ==
                  1;
          if (wasHydrated) {
            if (remoteBallsCount == null || remoteBallsCount == 0) {
              keepHydrated = true;
            } else {
              final cntRows = await db.rawQuery(
                'SELECT COUNT(*) AS cnt FROM ball_events WHERE match_id = ? AND voided = 0',
                [mid],
              );
              final localActiveBalls =
                  (cntRows.first['cnt'] as num? ?? 0).toInt();
              keepHydrated = localActiveBalls == remoteBallsCount;
            }
          }
        }

        final matchSql = Map<String, Object?>.from(config.toMap());
        matchSql['synced'] = 1;
        matchSql['balls_hydrated'] = keepHydrated ? 1 : 0;

        final MatchSummary summary = remoteSummaryMap != null
            ? MatchSummary.fromRemoteLiveSummaryMap(config, remoteSummaryMap)
            : MatchSummary.fromConfigOnly(
                config,
                teamNamesById: teamNames,
              );

        final remoteStats = statsByMatchId[mid];
        final hasRemoteStats = remoteStats != null && remoteStats.isNotEmpty;
        final isScheduled = summary.status == MatchStatus.scheduled;
        final statsVersion = (hasRemoteStats || isScheduled) ? 1 : 0;
        final syncedBallsCount = hasRemoteStats &&
                (summary.status == MatchStatus.completed ||
                    summary.status == MatchStatus.inningsBreak)
            ? (remoteBallsCount ?? -1)
            : -1;

        await db.transaction((txn) async {
          await txn.insert(
            'matches',
            matchSql,
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          await txn.insert(
            'match_summaries',
            {
              'match_id': config.id,
              'status': summary.status.name,
              'sort_ts': sortTimestampMsForConfig(config),
              'created_at': config.createdAt.millisecondsSinceEpoch,
              'tournament_id': config.tournamentId,
              'team_a_id': config.teamAId,
              'team_b_id': config.teamBId,
              'summary_json': summary.toJsonString(),
              'stats_version': statsVersion,
              'cloud_stats_synced_balls': syncedBallsCount,
              'updated_at': nowMs,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          if (hasRemoteStats) {
            await txn.delete(
              'player_match_stats',
              where: 'match_id = ?',
              whereArgs: [mid],
            );
            final batch = txn.batch();
            for (final rec in remoteStats) {
              batch.insert(
                'player_match_stats',
                rec.toSqlMap(),
                conflictAlgorithm: ConflictAlgorithm.replace,
              );
            }
            await batch.commit(noResult: true);
          }
        });
        updated++;
      }

      if (serverNowMs > sinceMs) {
        await db.insert(
          'app_settings',
          {'key': cursorKey, 'value': '$serverNowMs'},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      if (updated > 0) {
        _invalidateDerivedCache();
        await refreshDirectory();
      }
      return (ok: true, updatedMatches: updated);
    } catch (e) {
      if (kDebugMode) debugPrint('pullMatchesDeltaFromSupabase skipped: $e');
      return (ok: false, updatedMatches: 0);
    }
  }
}
