part of 'local_event_store.dart';

extension LocalEventStoreMatchSummaries on LocalEventStore {
  static const int _sqlInChunkSize = 400;
  static const int _isolateSummaryThreshold = 5;
  static const int _isolateDeriveThreshold = 25;

  MatchSummaryEntry _entryFromJoinedRow(
    Map<String, Object?> row,
    Map<String, String> teamNamesById,
  ) {
    final rawCfg = MatchConfig.fromMap(row);
    final resolvedA = (rawCfg.teamAId != null &&
            (teamNamesById[rawCfg.teamAId!]?.trim().isNotEmpty ?? false))
        ? teamNamesById[rawCfg.teamAId!]!.trim()
        : rawCfg.teamA;
    final resolvedB = (rawCfg.teamBId != null &&
            (teamNamesById[rawCfg.teamBId!]?.trim().isNotEmpty ?? false))
        ? teamNamesById[rawCfg.teamBId!]!.trim()
        : rawCfg.teamB;
    final cfg = (resolvedA == rawCfg.teamA && resolvedB == rawCfg.teamB)
        ? rawCfg
        : rawCfg.copyWith(teamA: resolvedA, teamB: resolvedB);
    final summary = MatchSummary.fromJsonString(row['summary_json']! as String);
    return MatchSummaryEntry(config: cfg, summary: summary);
  }

  Future<Map<String, List<BallEvent>>> _getBallEventsGroupedByMatchIds(
    Database db,
    List<String> matchIds,
  ) async {
    final grouped = <String, List<BallEvent>>{};
    for (var i = 0; i < matchIds.length; i += _sqlInChunkSize) {
      final chunk = matchIds.sublist(
        i,
        (i + _sqlInChunkSize).clamp(0, matchIds.length),
      );
      final placeholders = List.filled(chunk.length, '?').join(', ');
      final rows = await db.query(
        'ball_events',
        where: 'match_id IN ($placeholders)',
        whereArgs: chunk,
        orderBy: 'match_id ASC, innings_number ASC, sequence_number ASC',
      );
      for (final row in rows) {
        final ev = BallEvent.fromMap(row);
        grouped.putIfAbsent(ev.matchId, () => <BallEvent>[]).add(ev);
      }
    }
    return grouped;
  }

  Future<void> _writeSummaryRowsBatch(
    Database db,
    List<MatchSummaryRow> rows, {
    int statsVersion = 0,
  }) async {
    if (rows.isEmpty) return;
    final batch = db.batch();
    for (final row in rows) {
      batch.insert(
        'match_summaries',
        {
          ...row.toSqlMap(),
          'stats_version': statsVersion,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// Ensures every local row in `matches` has an up-to-date `match_summaries`
  /// CQRS projection. On clean runs this executes one fast anti-join check and
  /// returns immediately; on upgrade from SQLite <= v20 it backfills both
  /// `match_summaries` and `player_match_stats` in batches using an Isolate.
  Future<void> ensureMatchSummariesBackfilled() {
    final active = _backfillInFlight;
    if (active != null) return active;

    final future = _runBackfill();
    _backfillInFlight = future.whenComplete(() {
      if (identical(_backfillInFlight, future)) {
        _backfillInFlight = null;
      }
    });
    return _backfillInFlight!;
  }

  Future<void> _runBackfill() async {
    final db = await database;
    final missingRows = await db.rawQuery('''
      SELECT m.*
      FROM matches m
      LEFT JOIN match_summaries s ON s.match_id = m.id
      WHERE s.match_id IS NULL
    ''');
    if (missingRows.isEmpty) return;

    final missingConfigs = missingRows.map(MatchConfig.fromMap).toList();
    final ids = missingConfigs.map((c) => c.id).toList();
    final eventsByMatchId = await _getBallEventsGroupedByMatchIds(db, ids);
    final playerNames = Map<String, String>.from(directory.playerNamesById);
    final teamNamesById = Map<String, String>.from(directory.teamNamesById);
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    final result = missingConfigs.length > _isolateSummaryThreshold
        ? await Isolate.run(
            () => computeSummariesAndPlayerStatsBatch(
              configs: missingConfigs,
              eventsByMatchId: eventsByMatchId,
              playerNamesById: playerNames,
              teamNamesById: teamNamesById,
              updatedAtMs: nowMs,
            ),
          )
        : computeSummariesAndPlayerStatsBatch(
            configs: missingConfigs,
            eventsByMatchId: eventsByMatchId,
            playerNamesById: playerNames,
            teamNamesById: teamNamesById,
            updatedAtMs: nowMs,
          );

    await _writeSummaryRowsBatch(db, result.summaries, statsVersion: 1);
    await _writePlayerStatsForMatchesBatch(db, ids, result.playerStats);
  }

  /// Write-through update of a single match's CQRS summary + player stat rows
  /// and invalidation of the in-memory derived cache.
  Future<void> refreshMatchSummary(
    String matchId, {
    MatchConfig? config,
    List<BallEvent>? events,
    DerivedMatchState? derived,
  }) async {
    _invalidateDerivedCache();
    final db = await database;
    final cfg = config ?? derived?.config ?? await getMatch(matchId);
    if (cfg == null) {
      await deleteMatchSummaryRows([matchId]);
      return;
    }
    final state = derived ??
        CricketEngine.derive(
          cfg,
          events ?? await getBallEvents(matchId),
          playerNamesById: directory.playerNamesById,
          teamNamesById: directory.teamNamesById,
        );
    final summary = MatchSummary.fromDerived(state);
    final row = MatchSummaryRow(
      matchId: cfg.id,
      status: summary.status.name,
      sortTs: sortTimestampMsForConfig(cfg),
      createdAt: cfg.createdAt.millisecondsSinceEpoch,
      tournamentId: cfg.tournamentId,
      teamAId: cfg.teamAId,
      teamBId: cfg.teamBId,
      summaryJson: summary.toJsonString(),
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    final statRows = extractPlayerMatchStatRecords(state);
    await db.transaction((txn) async {
      await txn.insert(
        'match_summaries',
        {
          ...row.toSqlMap(),
          'stats_version': 1,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await _writePlayerStatsForMatchesBatch(txn, [cfg.id], statRows);
    });
  }

  /// Batch write-through update for multiple match IDs (e.g. batch ball writes).
  Future<void> refreshMatchSummariesBatch(Iterable<String> matchIds) async {
    _invalidateDerivedCache();
    final uniqueIds =
        matchIds.where((id) => id.trim().isNotEmpty).toSet().toList();
    if (uniqueIds.isEmpty) return;

    final db = await database;
    final configs = <MatchConfig>[];
    final missingIds = <String>[];

    for (var i = 0; i < uniqueIds.length; i += _sqlInChunkSize) {
      final chunk = uniqueIds.sublist(
        i,
        (i + _sqlInChunkSize).clamp(0, uniqueIds.length),
      );
      final placeholders = List.filled(chunk.length, '?').join(', ');
      final rows = await db.query(
        'matches',
        where: 'id IN ($placeholders)',
        whereArgs: chunk,
      );
      final foundIds = <String>{};
      for (final r in rows) {
        final cfg = MatchConfig.fromMap(r);
        configs.add(cfg);
        foundIds.add(cfg.id);
      }
      for (final id in chunk) {
        if (!foundIds.contains(id)) missingIds.add(id);
      }
    }

    if (missingIds.isNotEmpty) {
      await deleteMatchSummaryRows(missingIds);
    }
    if (configs.isEmpty) return;

    final foundMatchIds = configs.map((c) => c.id).toList();
    final eventsByMatchId = await _getBallEventsGroupedByMatchIds(
      db,
      foundMatchIds,
    );
    final playerNames = Map<String, String>.from(directory.playerNamesById);
    final teamNamesById = Map<String, String>.from(directory.teamNamesById);
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final result = configs.length > _isolateSummaryThreshold
        ? await Isolate.run(
            () => computeSummariesAndPlayerStatsBatch(
              configs: configs,
              eventsByMatchId: eventsByMatchId,
              playerNamesById: playerNames,
              teamNamesById: teamNamesById,
              updatedAtMs: nowMs,
            ),
          )
        : computeSummariesAndPlayerStatsBatch(
            configs: configs,
            eventsByMatchId: eventsByMatchId,
            playerNamesById: playerNames,
            teamNamesById: teamNamesById,
            updatedAtMs: nowMs,
          );
    await _writeSummaryRowsBatch(db, result.summaries, statsVersion: 1);
    await _writePlayerStatsForMatchesBatch(
      db,
      foundMatchIds,
      result.playerStats,
    );
  }

  Future<void> refreshMatchSummariesForTeam(String teamId) async {
    _invalidateDerivedCache();
    if (teamId.trim().isEmpty) return;
    final db = await database;
    final rows = await db.query(
      'matches',
      columns: ['id'],
      where: 'team_a_id = ? OR team_b_id = ?',
      whereArgs: [teamId, teamId],
    );
    if (rows.isEmpty) return;
    await refreshMatchSummariesBatch(
      rows.map((r) => r['id']! as String),
    );
  }

  /// Marks `unsynced_count = 0` inside `match_summaries` after cloud sync
  /// succeeds without needing to re-read `ball_events`.
  Future<void> markMatchSummarySynced(String matchId) async {
    _invalidateDerivedCache();
    final db = await database;
    final rows = await db.query(
      'match_summaries',
      columns: ['summary_json'],
      where: 'match_id = ?',
      whereArgs: [matchId],
      limit: 1,
    );
    if (rows.isEmpty) {
      await refreshMatchSummary(matchId);
      return;
    }
    final summary = MatchSummary.fromJsonString(
      rows.first['summary_json']! as String,
    );
    if (summary.unsyncedCount == 0) return;
    await db.update(
      'match_summaries',
      {
        'summary_json': summary.copyWith(unsyncedCount: 0).toJsonString(),
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'match_id = ?',
      whereArgs: [matchId],
    );
  }

  Future<void> deleteMatchSummaryRows(Iterable<String> matchIds) async {
    _invalidateDerivedCache();
    final ids = matchIds.where((id) => id.trim().isNotEmpty).toSet().toList();
    if (ids.isEmpty) return;
    final db = await database;
    for (var i = 0; i < ids.length; i += _sqlInChunkSize) {
      final chunk = ids.sublist(i, (i + _sqlInChunkSize).clamp(0, ids.length));
      final placeholders = List.filled(chunk.length, '?').join(', ');
      await db.delete(
        'player_match_stats',
        where: 'match_id IN ($placeholders)',
        whereArgs: chunk,
      );
      await db.delete(
        'match_summaries',
        where: 'match_id IN ($placeholders)',
        whereArgs: chunk,
      );
    }
  }

  /// Fast aggregate bucket counts via indexed `match_summaries.status`.
  Future<MatchStatusCounts> getMatchStatusCounts() async {
    await ensureMatchSummariesBackfilled();
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT status, COUNT(*) AS cnt
      FROM match_summaries
      GROUP BY status
    ''');
    var live = 0;
    var upcoming = 0;
    var completed = 0;
    for (final row in rows) {
      final status = row['status'] as String? ?? '';
      final cnt = (row['cnt'] as num?)?.toInt() ?? 0;
      if (status == MatchStatus.live.name ||
          status == MatchStatus.inningsBreak.name) {
        live += cnt;
      } else if (status == MatchStatus.scheduled.name) {
        upcoming += cnt;
      } else if (status == MatchStatus.completed.name) {
        completed += cnt;
      }
    }
    return MatchStatusCounts(
      liveCount: live,
      upcomingCount: upcoming,
      completedCount: completed,
    );
  }

  /// Loads only the Home `All` viewport slice directly from SQLite:
  /// all live matches + next [upcomingLimit] upcoming + latest [completedLimit]
  /// completed matches, with zero ball-event reads.
  Future<
      ({
        List<MatchSummaryEntry> live,
        List<MatchSummaryEntry> upcoming,
        List<MatchSummaryEntry> completed,
        bool hasMoreUpcoming,
        bool hasMoreCompleted,
      })> loadHomeSummaryAllSlice({
    int upcomingLimit = 4,
    int completedLimit = 10,
  }) async {
    await ensureMatchSummariesBackfilled();
    final db = await database;
    final teamNames = directory.teamNamesById;

    final liveRows = await db.rawQuery('''
      SELECT m.*, s.summary_json
      FROM matches m
      INNER JOIN match_summaries s ON s.match_id = m.id
      WHERE s.status IN ('live', 'inningsBreak')
      ORDER BY s.created_at DESC
    ''');

    final upcomingRows = await db.rawQuery(
      '''
      SELECT m.*, s.summary_json
      FROM matches m
      INNER JOIN match_summaries s ON s.match_id = m.id
      WHERE s.status = 'scheduled'
      ORDER BY s.sort_ts ASC, s.match_id ASC
      LIMIT ?
    ''',
      [upcomingLimit + 1],
    );

    final completedRows = await db.rawQuery(
      '''
      SELECT m.*, s.summary_json
      FROM matches m
      INNER JOIN match_summaries s ON s.match_id = m.id
      WHERE s.status = 'completed'
      ORDER BY s.sort_ts DESC, s.match_id DESC
      LIMIT ?
    ''',
      [completedLimit + 1],
    );

    final hasMoreUpcoming = upcomingRows.length > upcomingLimit;
    final hasMoreCompleted = completedRows.length > completedLimit;

    return (
      live: [
        for (final r in liveRows) _entryFromJoinedRow(r, teamNames),
      ],
      upcoming: [
        for (final r in upcomingRows.take(upcomingLimit))
          _entryFromJoinedRow(r, teamNames),
      ],
      completed: [
        for (final r in completedRows.take(completedLimit))
          _entryFromJoinedRow(r, teamNames),
      ],
      hasMoreUpcoming: hasMoreUpcoming,
      hasMoreCompleted: hasMoreCompleted,
    );
  }

  Future<List<MatchSummaryEntry>> loadLiveSummaries() async {
    await ensureMatchSummariesBackfilled();
    final db = await database;
    final teamNames = directory.teamNamesById;
    final rows = await db.rawQuery('''
      SELECT m.*, s.summary_json
      FROM matches m
      INNER JOIN match_summaries s ON s.match_id = m.id
      WHERE s.status IN ('live', 'inningsBreak')
      ORDER BY s.created_at DESC
    ''');
    return [for (final r in rows) _entryFromJoinedRow(r, teamNames)];
  }

  Future<List<MatchSummaryEntry>> loadUpcomingSummaries() async {
    await ensureMatchSummariesBackfilled();
    final db = await database;
    final teamNames = directory.teamNamesById;
    final rows = await db.rawQuery('''
      SELECT m.*, s.summary_json
      FROM matches m
      INNER JOIN match_summaries s ON s.match_id = m.id
      WHERE s.status = 'scheduled'
      ORDER BY s.sort_ts ASC, s.match_id ASC
    ''');
    return [for (final r in rows) _entryFromJoinedRow(r, teamNames)];
  }

  /// Keyset-paginated completed archive query ordered newest-first by
  /// `(sort_ts DESC, match_id DESC)`.
  Future<
      ({
        List<MatchSummaryEntry> items,
        bool hasMore,
        MatchSummaryCursor? nextCursor,
      })> loadCompletedSummariesPage({
    int limit = 20,
    MatchSummaryCursor? cursor,
  }) async {
    await ensureMatchSummariesBackfilled();
    final db = await database;
    final teamNames = directory.teamNamesById;

    final List<Map<String, Object?>> rows;
    if (cursor == null) {
      rows = await db.rawQuery(
        '''
        SELECT m.*, s.summary_json
        FROM matches m
        INNER JOIN match_summaries s ON s.match_id = m.id
        WHERE s.status = 'completed'
        ORDER BY s.sort_ts DESC, s.match_id DESC
        LIMIT ?
      ''',
        [limit + 1],
      );
    } else {
      rows = await db.rawQuery(
        '''
        SELECT m.*, s.summary_json
        FROM matches m
        INNER JOIN match_summaries s ON s.match_id = m.id
        WHERE s.status = 'completed'
          AND (s.sort_ts < ? OR (s.sort_ts = ? AND s.match_id < ?))
        ORDER BY s.sort_ts DESC, s.match_id DESC
        LIMIT ?
      ''',
        [cursor.sortTs, cursor.sortTs, cursor.matchId, limit + 1],
      );
    }

    final hasMore = rows.length > limit;
    final pageItems = [
      for (final r in rows.take(limit)) _entryFromJoinedRow(r, teamNames),
    ];
    return (
      items: pageItems,
      hasMore: hasMore,
      nextCursor: pageItems.isNotEmpty ? pageItems.last.cursor : null,
    );
  }

  Future<MatchSummaryEntry?> getMatchSummaryEntry(String matchId) async {
    await ensureMatchSummariesBackfilled();
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT m.*, s.summary_json
      FROM matches m
      INNER JOIN match_summaries s ON s.match_id = m.id
      WHERE m.id = ?
      LIMIT 1
    ''',
      [matchId],
    );
    if (rows.isEmpty) return null;
    return _entryFromJoinedRow(rows.first, directory.teamNamesById);
  }

  /// Recent match configs without reading `ball_events`, used to populate
  /// Quick Match ad-hoc team autocomplete immediately on Home.
  Future<List<MatchConfig>> listRecentMatchConfigs({int limit = 30}) async {
    final db = await database;
    final rows = await db.query(
      'matches',
      orderBy: 'created_at DESC',
      limit: limit,
    );
    return rows.map(MatchConfig.fromMap).toList();
  }

  /// Batch-loads all `matches` and `ball_events` in two SQLite queries (instead
  /// of N+1 loops) and caches the derived results in memory until the next
  /// match/ball/directory write.
  Future<List<DerivedMatchState>> getAllDerivedMatchesBatched({
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _derivedMatchesCache != null) {
      return _derivedMatchesCache!;
    }
    final db = await database;
    final matchRows = await db.query('matches', orderBy: 'created_at DESC');
    if (matchRows.isEmpty) {
      _derivedMatchesCache = const [];
      return const [];
    }
    final configs = matchRows.map(MatchConfig.fromMap).toList();
    final eventRows = await db.query(
      'ball_events',
      orderBy: 'match_id ASC, innings_number ASC, sequence_number ASC',
    );
    final eventsByMatchId = <String, List<BallEvent>>{};
    for (final row in eventRows) {
      final ev = BallEvent.fromMap(row);
      eventsByMatchId.putIfAbsent(ev.matchId, () => <BallEvent>[]).add(ev);
    }

    final dir = directory;
    final playerNames = Map<String, String>.from(dir.playerNamesById);
    final teamNames = Map<String, String>.from(dir.teamNamesById);

    final derived = configs.length >= _isolateDeriveThreshold
        ? await Isolate.run(
            () => deriveMatchesBatch(
              configs: configs,
              eventsByMatchId: eventsByMatchId,
              playerNamesById: playerNames,
              teamNamesById: teamNames,
            ),
          )
        : deriveMatchesBatch(
            configs: configs,
            eventsByMatchId: eventsByMatchId,
            playerNamesById: playerNames,
            teamNamesById: teamNames,
          );
    _derivedMatchesCache = derived;
    return derived;
  }

  /// Loads all lightweight match summary entries (`matches JOIN match_summaries`)
  /// with zero `ball_events` reads — used by `TeamsTabView` and `SearchScreen`.
  Future<List<MatchSummaryEntry>> loadAllSummariesLightweight() async {
    await ensureMatchSummariesBackfilled();
    final db = await database;
    final teamNames = directory.teamNamesById;
    final rows = await db.rawQuery('''
      SELECT m.*, s.summary_json
      FROM matches m
      INNER JOIN match_summaries s ON s.match_id = m.id
      ORDER BY s.created_at DESC
    ''');
    return [for (final r in rows) _entryFromJoinedRow(r, teamNames)];
  }

  /// Hydrates only matches tied to tournaments (`WHERE tournament_id IS NOT NULL`)
  /// in two SQL queries so `Tournaments` tab never scans casual quick matches.
  Future<List<DerivedMatchState>> getTournamentDerivedMatchesBatched() async {
    final cached = _derivedMatchesCache;
    if (cached != null) {
      return cached.where((m) => m.config.tournamentId != null).toList();
    }
    final db = await database;
    final matchRows = await db.query(
      'matches',
      where: 'tournament_id IS NOT NULL',
      orderBy: 'created_at DESC',
    );
    if (matchRows.isEmpty) return const [];
    final configs = matchRows.map(MatchConfig.fromMap).toList();
    final ids = configs.map((c) => c.id).toList();
    final eventsByMatchId = await _getBallEventsGroupedByMatchIds(db, ids);
    final dir = directory;
    final playerNames = Map<String, String>.from(dir.playerNamesById);
    final teamNames = Map<String, String>.from(dir.teamNamesById);

    return configs.length >= _isolateDeriveThreshold
        ? Isolate.run(
            () => deriveMatchesBatch(
              configs: configs,
              eventsByMatchId: eventsByMatchId,
              playerNamesById: playerNames,
              teamNamesById: teamNames,
            ),
          )
        : deriveMatchesBatch(
            configs: configs,
            eventsByMatchId: eventsByMatchId,
            playerNamesById: playerNames,
            teamNamesById: teamNames,
          );
  }
}
