part of 'local_event_store.dart';

extension LocalEventStorePlayerStats on LocalEventStore {
  static const int _statsInChunkSize = 400;
  static const int _statsIsolateThreshold = 5;

  Future<void> _writePlayerStatsForMatchesBatch(
    DatabaseExecutor db,
    List<String> matchIds,
    List<PlayerMatchStatRecord> rows,
  ) async {
    if (matchIds.isEmpty) return;

    for (var i = 0; i < matchIds.length; i += _statsInChunkSize) {
      final chunk = matchIds.sublist(
        i,
        (i + _statsInChunkSize).clamp(0, matchIds.length),
      );
      final placeholders = List.filled(chunk.length, '?').join(', ');
      await db.delete(
        'player_match_stats',
        where: 'match_id IN ($placeholders)',
        whereArgs: chunk,
      );
      await db.update(
        'match_summaries',
        {'stats_version': 1},
        where: 'match_id IN ($placeholders)',
        whereArgs: chunk,
      );
    }

    if (rows.isEmpty) return;
    final batch = db.batch();
    for (final row in rows) {
      batch.insert(
        'player_match_stats',
        row.toSqlMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// Ensures every non-scheduled match in `matches` has projected rows in
  /// `player_match_stats` (`match_summaries.stats_version = 1`). Runs a single
  /// indexed check on steady state and returns immediately if nothing is pending.
  Future<void> ensurePlayerMatchStatsBackfilled() {
    final active = _statsBackfillInFlight;
    if (active != null) return active;

    final future = _runPlayerStatsBackfill();
    _statsBackfillInFlight = future.whenComplete(() {
      if (identical(_statsBackfillInFlight, future)) {
        _statsBackfillInFlight = null;
      }
    });
    return _statsBackfillInFlight!;
  }

  Future<void> _runPlayerStatsBackfill() async {
    await ensureMatchSummariesBackfilled();
    final db = await database;
    final pendingRows = await db.rawQuery('''
      SELECT m.*
      FROM matches m
      INNER JOIN match_summaries s ON s.match_id = m.id
      WHERE s.stats_version = 0
        AND s.status != 'scheduled'
        AND m.balls_hydrated = 1
    ''');
    if (pendingRows.isEmpty) return;

    final configs = pendingRows.map(MatchConfig.fromMap).toList();
    final matchIds = configs.map((c) => c.id).toList();
    final eventsByMatchId = await _getBallEventsGroupedByMatchIds(db, matchIds);
    final playerNames = Map<String, String>.from(directory.playerNamesById);
    final teamNames = Map<String, String>.from(directory.teamNamesById);

    final statsRows = configs.length > _statsIsolateThreshold
        ? await Isolate.run(
            () => computePlayerStatsRowsBatch(
              configs: configs,
              eventsByMatchId: eventsByMatchId,
              playerNamesById: playerNames,
              teamNamesById: teamNames,
            ),
          )
        : computePlayerStatsRowsBatch(
            configs: configs,
            eventsByMatchId: eventsByMatchId,
            playerNamesById: playerNames,
            teamNamesById: teamNames,
          );

    await _writePlayerStatsForMatchesBatch(db, matchIds, statsRows);
  }

  /// Fast indexed query on `player_match_stats` — aggregates career/team/tournament
  /// stats across thousands of matches with zero `ball_events` reads.
  Future<List<PlayerCareerStats>> getCareerStats({
    String? tournamentId,
    String? teamId,
    String? teamName,
    bool excludeDemo = false,
    bool excludePlaceholders = true,
  }) async {
    await ensurePlayerMatchStatsBackfilled();
    final db = await database;

    final whereParts = <String>[];
    final whereArgs = <Object?>[];
    if (excludeDemo) {
      whereParts.add('is_demo = 0');
    }
    if (tournamentId != null && tournamentId.isNotEmpty) {
      whereParts.add('tournament_id = ?');
      whereArgs.add(tournamentId);
    }

    final cleanTeamId = teamId?.trim();
    final hasTeamId = cleanTeamId != null && cleanTeamId.isNotEmpty;
    final cleanTeamName = teamName?.trim().toLowerCase();
    final hasTeamName = cleanTeamName != null && cleanTeamName.isNotEmpty;

    if (hasTeamId && hasTeamName) {
      whereParts.add('(team_id = ? OR (team_id IS NULL AND LOWER(team_name) = ?))');
      whereArgs.add(cleanTeamId);
      whereArgs.add(cleanTeamName);
    } else if (hasTeamId) {
      whereParts.add('team_id = ?');
      whereArgs.add(cleanTeamId);
    } else if (hasTeamName) {
      whereParts.add('LOWER(team_name) = ?');
      whereArgs.add(cleanTeamName);
    }

    final rows = await db.query(
      'player_match_stats',
      where: whereParts.isEmpty ? null : whereParts.join(' AND '),
      whereArgs: whereArgs.isEmpty ? null : whereArgs,
    );

    final records = rows.map(PlayerMatchStatRecord.fromSqlMap).toList();
    final dir = directory;
    return aggregatePlayerMatchStats(
      records,
      tournamentId: tournamentId,
      teamId: teamId,
      teamName: teamName,
      excludeDemo: excludeDemo,
      excludePlaceholders: excludePlaceholders,
      playerNamesById: dir.playerNamesById,
      playerUserIdsById: dir.playerUserIdsById,
      teamNamesById: dir.teamNamesById,
    );
  }

  /// Fast counts of non-demo matches (`total` and `nonScheduled`) so Profile
  /// and Search never read `ball_events` just for `_matchCount` or demo fallback.
  Future<({int total, int nonScheduled})> getRealMatchCounts() async {
    await ensureMatchSummariesBackfilled();
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT
        COUNT(*) AS total_cnt,
        COALESCE(SUM(CASE WHEN s.status != 'scheduled' THEN 1 ELSE 0 END), 0) AS active_cnt
      FROM matches m
      INNER JOIN match_summaries s ON s.match_id = m.id
      WHERE m.is_demo = 0
    ''');
    if (rows.isEmpty) return (total: 0, nonScheduled: 0);
    return (
      total: (rows.first['total_cnt'] as num? ?? 0).toInt(),
      nonScheduled: (rows.first['active_cnt'] as num? ?? 0).toInt(),
    );
  }
}
