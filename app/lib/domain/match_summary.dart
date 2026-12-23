import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'cricket_engine.dart';
import 'models.dart';

/// Canonical timestamp used to sort and paginate scheduled and completed matches
/// consistently between SQLite (`match_summaries.sort_ts`) and UI grouping.
int sortTimestampMsForConfig(MatchConfig config) =>
    (config.scheduledAt ?? config.createdAt).millisecondsSinceEpoch;

/// Lightweight CQRS read-model snapshot for a single match stored locally in
/// SQLite `match_summaries` so Home, Upcoming, and Completed lists render in
/// O(1) per row without decoding or replaying `ball_events`.
@immutable
class MatchSummary {
  const MatchSummary({
    required this.status,
    required this.activeInningsNumber,
    required this.activeBattingSide,
    required this.inn1BattingSide,
    required this.inn1ScoreText,
    required this.inn1OversText,
    required this.inn2Started,
    this.inn2BattingSide,
    this.inn2ScoreText,
    this.inn2OversText,
    this.winnerSide,
    this.resultSummary,
    this.statusLine,
    this.unsyncedCount = 0,
    this.lastActivityAt,
  });

  final MatchStatus status;
  final int activeInningsNumber;
  final MatchSide activeBattingSide;
  final MatchSide inn1BattingSide;
  final String inn1ScoreText;
  final String inn1OversText;
  final bool inn2Started;
  final MatchSide? inn2BattingSide;
  final String? inn2ScoreText;
  final String? inn2OversText;
  final MatchSide? winnerSide;
  final String? resultSummary;
  final String? statusLine;
  final int unsyncedCount;
  final DateTime? lastActivityAt;

  /// Matches Crease's 4h (limited-overs) / 24h (Test) anti-zombie freshness
  /// window so abandoned local matches render as paused instead of `LIVE`.
  bool isStaleLive(MatchConfig config, {DateTime? now}) {
    if (status != MatchStatus.live) return false;
    final ref = lastActivityAt ?? config.createdAt;
    final idle = (now ?? DateTime.now()).difference(ref);
    final threshold =
        config.isTestMatch ? const Duration(hours: 24) : const Duration(hours: 4);
    return idle >= threshold;
  }

  MatchSide get inn1BowlingSide =>
      inn1BattingSide == MatchSide.a ? MatchSide.b : MatchSide.a;

  MatchSide get effectiveInn2BattingSide => inn2BattingSide ?? inn1BowlingSide;

  /// Builds a [MatchSummary] deterministically from a derived [DerivedMatchState].
  factory MatchSummary.fromDerived(DerivedMatchState derived) {
    final inn1 = derived.innings1;
    final inn2 = derived.innings2;
    final inn2Started = inn2 != null &&
        (inn2.legalBalls > 0 ||
            inn2.isDeclared ||
            derived.activeInningsNumber >= 2);

    String? statusLine;
    if (derived.leadTrailText != null) {
      statusLine = derived.leadTrailText;
    } else if (derived.activeInnings.runsNeeded != null &&
        derived.status == MatchStatus.live) {
      final rem = derived.activeInnings.ballsRemaining;
      statusLine =
          '${derived.activeInnings.battingTeam} need ${derived.activeInnings.runsNeeded} from $rem ball${rem == 1 ? '' : 's'}';
    } else if (derived.status == MatchStatus.inningsBreak) {
      statusLine = 'Innings break';
    }

    DateTime? latestBallAt;
    for (final inn in derived.allInnings) {
      for (final over in inn.overs) {
        if (over.balls.isEmpty) continue;
        final ts = over.balls.last.createdAt;
        if (latestBallAt == null || ts.isAfter(latestBallAt)) {
          latestBallAt = ts;
        }
      }
    }

    return MatchSummary(
      status: derived.status,
      activeInningsNumber: derived.activeInningsNumber,
      activeBattingSide: derived.activeInnings.battingSide,
      inn1BattingSide: inn1.battingSide,
      inn1ScoreText: inn1.scoreText,
      inn1OversText: inn1.oversText,
      inn2Started: inn2Started,
      inn2BattingSide: inn2?.battingSide,
      inn2ScoreText: inn2?.scoreText,
      inn2OversText: inn2?.oversText,
      winnerSide: derived.winnerSide,
      resultSummary: derived.resultSummary,
      statusLine: statusLine,
      unsyncedCount: derived.unsyncedCount,
      lastActivityAt: latestBallAt ?? derived.config.createdAt,
    );
  }

  /// Derives a lightweight [MatchSummary] without reading `ball_events`, e.g.
  /// immediately after creating a scheduled match.
  factory MatchSummary.fromConfigOnly(
    MatchConfig config, {
    Map<String, String> teamNamesById = const {},
    int unsyncedCount = 0,
  }) {
    final derived = CricketEngine.derive(
      config,
      const [],
      teamNamesById: teamNamesById,
    );
    return MatchSummary.fromDerived(derived).copyWith(
      unsyncedCount: unsyncedCount,
    );
  }

  MatchSummary copyWith({
    int? unsyncedCount,
  }) =>
      MatchSummary(
        status: status,
        activeInningsNumber: activeInningsNumber,
        activeBattingSide: activeBattingSide,
        inn1BattingSide: inn1BattingSide,
        inn1ScoreText: inn1ScoreText,
        inn1OversText: inn1OversText,
        inn2Started: inn2Started,
        inn2BattingSide: inn2BattingSide,
        inn2ScoreText: inn2ScoreText,
        inn2OversText: inn2OversText,
        winnerSide: winnerSide,
        resultSummary: resultSummary,
        statusLine: statusLine,
        unsyncedCount: unsyncedCount ?? this.unsyncedCount,
        lastActivityAt: lastActivityAt,
      );

  Map<String, Object?> toMap() => {
        'status': status.name,
        'active_innings': activeInningsNumber,
        'active_batting_side': activeBattingSide.name,
        'inn1_batting_side': inn1BattingSide.name,
        'inn1_score': inn1ScoreText,
        'inn1_overs': inn1OversText,
        'inn2_started': inn2Started,
        'inn2_batting_side': inn2BattingSide?.name,
        'inn2_score': inn2ScoreText,
        'inn2_overs': inn2OversText,
        'winner_side': winnerSide?.name,
        'result_summary': resultSummary,
        'status_line': statusLine,
        'unsynced_count': unsyncedCount,
        if (lastActivityAt != null)
          'last_activity_at': lastActivityAt!.millisecondsSinceEpoch,
      };

  String toJsonString() => jsonEncode(toMap());

  static MatchSummary fromMap(Map<String, Object?> map) {
    final statusName = map['status'] as String? ?? 'live';
    final status = MatchStatus.values.firstWhere(
      (s) => s.name == statusName,
      orElse: () => MatchStatus.live,
    );
    return MatchSummary(
      status: status,
      activeInningsNumber: (map['active_innings'] as num?)?.toInt() ?? 1,
      activeBattingSide:
          MatchSide.fromName(map['active_batting_side'] as String?),
      inn1BattingSide:
          MatchSide.fromName(map['inn1_batting_side'] as String?),
      inn1ScoreText: map['inn1_score'] as String? ?? '0/0',
      inn1OversText: map['inn1_overs'] as String? ?? '0.0',
      inn2Started: map['inn2_started'] == true || map['inn2_started'] == 1,
      inn2BattingSide:
          MatchSide.fromNullableName(map['inn2_batting_side'] as String?),
      inn2ScoreText: map['inn2_score'] as String?,
      inn2OversText: map['inn2_overs'] as String?,
      winnerSide: MatchSide.fromNullableName(map['winner_side'] as String?),
      resultSummary: map['result_summary'] as String?,
      statusLine: map['status_line'] as String?,
      unsyncedCount: (map['unsynced_count'] as num?)?.toInt() ?? 0,
      lastActivityAt: map['last_activity_at'] is num
          ? DateTime.fromMillisecondsSinceEpoch(
              (map['last_activity_at'] as num).toInt(),
            )
          : null,
    );
  }

  static MatchSummary fromJsonString(String raw) {
    final decoded = jsonDecode(raw) as Map<String, Object?>;
    return fromMap(decoded);
  }

  /// Projects a server `public.match_live_summary` row into a local
  /// [MatchSummary] without needing remote `ball_events`.
  static MatchSummary fromRemoteLiveSummaryMap(
    MatchConfig config,
    Map<String, Object?> map,
  ) {
    final statusStr = (map['status'] as String? ?? 'live').trim();
    final isCompleted = statusStr == 'completed' || statusStr == 'abandoned';
    final status = switch (statusStr) {
      'scheduled' => MatchStatus.scheduled,
      'inningsBreak' => MatchStatus.inningsBreak,
      'completed' || 'abandoned' => MatchStatus.completed,
      _ => MatchStatus.live,
    };

    final inn1Side = MatchSide.fromName(map['inn1_batting_side'] as String?);
    final inn1Runs = (map['inn1_runs'] as num?)?.toInt() ?? 0;
    final inn1Wkts = (map['inn1_wickets'] as num?)?.toInt() ?? 0;
    final inn1Overs = (map['inn1_overs'] as String?) ?? '0.0';

    final inn2Started =
        map['inn2_started'] == true || map['inn2_started'] == 1;
    final rawInn2Side = map['inn2_batting_side'] as String?;
    final inn2Runs = (map['inn2_runs'] as num?)?.toInt() ?? 0;
    final inn2Wkts = (map['inn2_wickets'] as num?)?.toInt() ?? 0;
    final inn2Overs = (map['inn2_overs'] as String?) ?? '0.0';

    final rawLine = (map['status_line'] as String?)?.trim();
    final line = (rawLine != null && rawLine.isNotEmpty) ? rawLine : null;

    var winnerSide =
        MatchSide.fromNullableName(map['winner_side'] as String?);
    if (winnerSide == null && isCompleted && line != null) {
      final lowerLine = line.toLowerCase();
      final aLower = config.teamA.trim().toLowerCase();
      final bLower = config.teamB.trim().toLowerCase();
      if (aLower.isNotEmpty && lowerLine.startsWith('$aLower won')) {
        winnerSide = MatchSide.a;
      } else if (bLower.isNotEmpty && lowerLine.startsWith('$bLower won')) {
        winnerSide = MatchSide.b;
      }
    }

    return MatchSummary(
      status: status,
      activeInningsNumber: (map['active_innings'] as num?)?.toInt() ?? 1,
      activeBattingSide: MatchSide.fromName(map['batting_side'] as String?),
      inn1BattingSide: inn1Side,
      inn1ScoreText: '$inn1Runs/$inn1Wkts',
      inn1OversText: inn1Overs,
      inn2Started: inn2Started,
      inn2BattingSide: rawInn2Side != null
          ? MatchSide.fromName(rawInn2Side)
          : (inn1Side == MatchSide.a ? MatchSide.b : MatchSide.a),
      inn2ScoreText: inn2Started ? '$inn2Runs/$inn2Wkts' : null,
      inn2OversText: inn2Started ? inn2Overs : null,
      winnerSide: winnerSide,
      resultSummary: isCompleted ? line : null,
      statusLine: isCompleted ? null : line,
      unsyncedCount: 0,
    );
  }
}

/// Combined [MatchConfig] + cached [MatchSummary] entry rendered by Home cards
/// and month-grouped archives without carrying ball-by-ball payloads.
@immutable
class MatchSummaryEntry {
  const MatchSummaryEntry({
    required this.config,
    required this.summary,
  });

  final MatchConfig config;
  final MatchSummary summary;

  factory MatchSummaryEntry.fromDerived(DerivedMatchState derived) =>
      MatchSummaryEntry(
        config: derived.config,
        summary: MatchSummary.fromDerived(derived),
      );

  int get sortTimestampMs => sortTimestampMsForConfig(config);

  MatchSummaryCursor get cursor => MatchSummaryCursor(
        sortTs: sortTimestampMs,
        matchId: config.id,
      );

  /// Returns display name for [side], preferring any updated [teamNamesById].
  String teamNameForSide(
    MatchSide side, {
    Map<String, String> teamNamesById = const {},
  }) {
    final tid = config.teamIdForSide(side);
    if (tid != null && tid.isNotEmpty) {
      final resolved = teamNamesById[tid]?.trim();
      if (resolved != null && resolved.isNotEmpty) return resolved;
    }
    return config.teamNameForSide(side);
  }
}

/// Keyset pagination cursor (`(sort_ts, match_id)`) for indexed `O(log N)` pages.
@immutable
class MatchSummaryCursor {
  const MatchSummaryCursor({
    required this.sortTs,
    required this.matchId,
  });

  final int sortTs;
  final String matchId;

  @override
  bool operator ==(Object other) =>
      other is MatchSummaryCursor &&
      other.sortTs == sortTs &&
      other.matchId == matchId;

  @override
  int get hashCode => Object.hash(sortTs, matchId);
}

/// Aggregate match counts per Home bucket computed directly in SQLite.
@immutable
class MatchStatusCounts {
  const MatchStatusCounts({
    this.liveCount = 0,
    this.upcomingCount = 0,
    this.completedCount = 0,
  });

  final int liveCount;
  final int upcomingCount;
  final int completedCount;

  int get total => liveCount + upcomingCount + completedCount;
}

/// Serialized row payload ready for batch `INSERT OR REPLACE` into
/// SQLite `match_summaries`.
@immutable
class MatchSummaryRow {
  const MatchSummaryRow({
    required this.matchId,
    required this.status,
    required this.sortTs,
    required this.createdAt,
    required this.tournamentId,
    required this.teamAId,
    required this.teamBId,
    required this.summaryJson,
    required this.updatedAt,
  });

  final String matchId;
  final String status;
  final int sortTs;
  final int createdAt;
  final String? tournamentId;
  final String? teamAId;
  final String? teamBId;
  final String summaryJson;
  final int updatedAt;

  Map<String, Object?> toSqlMap() => {
        'match_id': matchId,
        'status': status,
        'sort_ts': sortTs,
        'created_at': createdAt,
        'tournament_id': tournamentId,
        'team_a_id': teamAId,
        'team_b_id': teamBId,
        'summary_json': summaryJson,
        'updated_at': updatedAt,
      };
}

/// Computes a single [MatchSummaryRow] for storage in `match_summaries`.
MatchSummaryRow computeMatchSummaryRow({
  required MatchConfig config,
  required List<BallEvent> events,
  Map<String, String> playerNamesById = const {},
  Map<String, String> teamNamesById = const {},
  int? updatedAtMs,
}) {
  final derived = CricketEngine.derive(
    config,
    events,
    playerNamesById: playerNamesById,
    teamNamesById: teamNamesById,
  );
  final summary = MatchSummary.fromDerived(derived);
  return MatchSummaryRow(
    matchId: config.id,
    status: summary.status.name,
    sortTs: sortTimestampMsForConfig(config),
    createdAt: config.createdAt.millisecondsSinceEpoch,
    tournamentId: config.tournamentId,
    teamAId: config.teamAId,
    teamBId: config.teamBId,
    summaryJson: summary.toJsonString(),
    updatedAt: updatedAtMs ?? DateTime.now().millisecondsSinceEpoch,
  );
}

/// Pure, Isolate-safe batch builder for `match_summaries` rows.
List<MatchSummaryRow> computeMatchSummaryRowsBatch({
  required List<MatchConfig> configs,
  required Map<String, List<BallEvent>> eventsByMatchId,
  required Map<String, String> teamNamesById,
  required int updatedAtMs,
}) {
  return [
    for (final cfg in configs)
      computeMatchSummaryRow(
        config: cfg,
        events: eventsByMatchId[cfg.id] ?? const [],
        teamNamesById: teamNamesById,
        updatedAtMs: updatedAtMs,
      ),
  ];
}

/// Pure, Isolate-safe batch builder for full [DerivedMatchState] lists (used
/// when hydrating Profile / Teams / Tournaments from batched SQL reads).
List<DerivedMatchState> deriveMatchesBatch({
  required List<MatchConfig> configs,
  required Map<String, List<BallEvent>> eventsByMatchId,
  required Map<String, String> playerNamesById,
  required Map<String, String> teamNamesById,
}) {
  return [
    for (final cfg in configs)
      CricketEngine.derive(
        cfg,
        eventsByMatchId[cfg.id] ?? const [],
        playerNamesById: playerNamesById,
        teamNamesById: teamNamesById,
      ),
  ];
}
