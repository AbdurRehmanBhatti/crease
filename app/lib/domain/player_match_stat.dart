import 'package:flutter/foundation.dart';

import 'cricket_engine.dart';
import 'match_summary.dart';
import 'models.dart';
import 'stats_engine.dart';

/// Per-match, per-player materialized CQRS stat row persisted in SQLite
/// `player_match_stats`. Allows career and team leaderboards to aggregate across
/// thousands of matches without reading or replaying `ball_events`.
@immutable
class PlayerMatchStatRecord {
  const PlayerMatchStatRecord({
    required this.matchId,
    required this.playerId,
    required this.playerName,
    required this.side,
    this.teamId,
    required this.teamName,
    this.opponentTeamId,
    required this.opponentName,
    this.tournamentId,
    required this.formatLabel,
    this.isDemo = false,
    required this.matchCreatedAtMs,
    this.inningsBatted = 0,
    this.runs = 0,
    this.ballsFaced = 0,
    this.fours = 0,
    this.sixes = 0,
    this.notOuts = 0,
    this.highestScore = 0,
    this.highestNotOut = false,
    this.thirties = 0,
    this.fifties = 0,
    this.hundreds = 0,
    this.ducks = 0,
    this.inningsBowled = 0,
    this.legalBallsBowled = 0,
    this.maidens = 0,
    this.runsConceded = 0,
    this.wickets = 0,
    this.bestBowlingWickets = 0,
    this.bestBowlingRuns = -1,
    this.fieldingDismissals = 0,
    this.catches = 0,
    this.stumpings = 0,
    this.runOuts = 0,
  });

  final String matchId;
  final String playerId;
  final String playerName;
  final MatchSide side;
  final String? teamId;
  final String teamName;
  final String? opponentTeamId;
  final String opponentName;
  final String? tournamentId;
  final String formatLabel;
  final bool isDemo;
  final int matchCreatedAtMs;
  final int inningsBatted;
  final int runs;
  final int ballsFaced;
  final int fours;
  final int sixes;
  final int notOuts;
  final int highestScore;
  final bool highestNotOut;
  final int thirties;
  final int fifties;
  final int hundreds;
  final int ducks;
  final int inningsBowled;
  final int legalBallsBowled;
  final int maidens;
  final int runsConceded;
  final int wickets;
  final int bestBowlingWickets;
  final int bestBowlingRuns;
  final int fieldingDismissals;
  final int catches;
  final int stumpings;
  final int runOuts;

  Map<String, Object?> toSqlMap() => {
        'match_id': matchId,
        'player_id': playerId,
        'player_name': playerName,
        'side': side.name,
        'team_id': teamId,
        'team_name': teamName,
        'opponent_team_id': opponentTeamId,
        'opponent_name': opponentName,
        'tournament_id': tournamentId,
        'format_label': formatLabel,
        'is_demo': isDemo ? 1 : 0,
        'match_created_at': matchCreatedAtMs,
        'innings_batted': inningsBatted,
        'runs': runs,
        'balls_faced': ballsFaced,
        'fours': fours,
        'sixes': sixes,
        'not_outs': notOuts,
        'highest_score': highestScore,
        'highest_not_out': highestNotOut ? 1 : 0,
        'thirties': thirties,
        'fifties': fifties,
        'hundreds': hundreds,
        'ducks': ducks,
        'innings_bowled': inningsBowled,
        'legal_balls_bowled': legalBallsBowled,
        'maidens': maidens,
        'runs_conceded': runsConceded,
        'wickets': wickets,
        'best_bowling_wickets': bestBowlingWickets,
        'best_bowling_runs': bestBowlingRuns,
        'fielding_dismissals': fieldingDismissals,
        'catches': catches,
        'stumpings': stumpings,
        'run_outs': runOuts,
      };

  factory PlayerMatchStatRecord.fromSqlMap(Map<String, Object?> map) {
    return PlayerMatchStatRecord(
      matchId: map['match_id']! as String,
      playerId: map['player_id']! as String,
      playerName: (map['player_name'] as String?) ?? '',
      side: MatchSide.fromName(map['side'] as String?),
      teamId: map['team_id'] as String?,
      teamName: (map['team_name'] as String?) ?? '',
      opponentTeamId: map['opponent_team_id'] as String?,
      opponentName: (map['opponent_name'] as String?) ?? '',
      tournamentId: map['tournament_id'] as String?,
      formatLabel: (map['format_label'] as String?) ?? '',
      isDemo: (map['is_demo'] as num? ?? 0) != 0,
      matchCreatedAtMs: (map['match_created_at']! as num).toInt(),
      inningsBatted: (map['innings_batted'] as num? ?? 0).toInt(),
      runs: (map['runs'] as num? ?? 0).toInt(),
      ballsFaced: (map['balls_faced'] as num? ?? 0).toInt(),
      fours: (map['fours'] as num? ?? 0).toInt(),
      sixes: (map['sixes'] as num? ?? 0).toInt(),
      notOuts: (map['not_outs'] as num? ?? 0).toInt(),
      highestScore: (map['highest_score'] as num? ?? 0).toInt(),
      highestNotOut: (map['highest_not_out'] as num? ?? 0) != 0,
      thirties: (map['thirties'] as num? ?? 0).toInt(),
      fifties: (map['fifties'] as num? ?? 0).toInt(),
      hundreds: (map['hundreds'] as num? ?? 0).toInt(),
      ducks: (map['ducks'] as num? ?? 0).toInt(),
      inningsBowled: (map['innings_bowled'] as num? ?? 0).toInt(),
      legalBallsBowled: (map['legal_balls_bowled'] as num? ?? 0).toInt(),
      maidens: (map['maidens'] as num? ?? 0).toInt(),
      runsConceded: (map['runs_conceded'] as num? ?? 0).toInt(),
      wickets: (map['wickets'] as num? ?? 0).toInt(),
      bestBowlingWickets: (map['best_bowling_wickets'] as num? ?? 0).toInt(),
      bestBowlingRuns: (map['best_bowling_runs'] as num? ?? -1).toInt(),
      fieldingDismissals: (map['fielding_dismissals'] as num? ?? 0).toInt(),
      catches: (map['catches'] as num? ?? 0).toInt(),
      stumpings: (map['stumpings'] as num? ?? 0).toInt(),
      runOuts: (map['run_outs'] as num? ?? 0).toInt(),
    );
  }

  /// Payload for Supabase `public.player_match_stats` (native booleans).
  Map<String, Object?> toCloudMap({int? updatedAtMs}) => {
        'match_id': matchId,
        'player_id': playerId,
        'player_name': playerName,
        'side': side.name,
        'team_id': teamId,
        'team_name': teamName,
        'opponent_team_id': opponentTeamId,
        'opponent_name': opponentName,
        'tournament_id': tournamentId,
        'format_label': formatLabel,
        'is_demo': isDemo,
        'match_created_at': matchCreatedAtMs,
        'innings_batted': inningsBatted,
        'runs': runs,
        'balls_faced': ballsFaced,
        'fours': fours,
        'sixes': sixes,
        'not_outs': notOuts,
        'highest_score': highestScore,
        'highest_not_out': highestNotOut,
        'thirties': thirties,
        'fifties': fifties,
        'hundreds': hundreds,
        'ducks': ducks,
        'innings_bowled': inningsBowled,
        'legal_balls_bowled': legalBallsBowled,
        'maidens': maidens,
        'runs_conceded': runsConceded,
        'wickets': wickets,
        'best_bowling_wickets': bestBowlingWickets,
        'best_bowling_runs': bestBowlingRuns,
        'fielding_dismissals': fieldingDismissals,
        'catches': catches,
        'stumpings': stumpings,
        'run_outs': runOuts,
        'updated_at': updatedAtMs ?? DateTime.now().millisecondsSinceEpoch,
      };

  static bool _decodeBool(Object? raw) {
    if (raw is bool) return raw;
    if (raw is num) return raw != 0;
    return false;
  }

  factory PlayerMatchStatRecord.fromCloudMap(Map<String, Object?> map) {
    return PlayerMatchStatRecord(
      matchId: map['match_id'].toString(),
      playerId: map['player_id'].toString(),
      playerName: (map['player_name'] as String?) ?? '',
      side: MatchSide.fromName(map['side'] as String?),
      teamId: map['team_id']?.toString(),
      teamName: (map['team_name'] as String?) ?? '',
      opponentTeamId: map['opponent_team_id']?.toString(),
      opponentName: (map['opponent_name'] as String?) ?? '',
      tournamentId: map['tournament_id']?.toString(),
      formatLabel: (map['format_label'] as String?) ?? '',
      isDemo: _decodeBool(map['is_demo']),
      matchCreatedAtMs: (map['match_created_at']! as num).toInt(),
      inningsBatted: (map['innings_batted'] as num? ?? 0).toInt(),
      runs: (map['runs'] as num? ?? 0).toInt(),
      ballsFaced: (map['balls_faced'] as num? ?? 0).toInt(),
      fours: (map['fours'] as num? ?? 0).toInt(),
      sixes: (map['sixes'] as num? ?? 0).toInt(),
      notOuts: (map['not_outs'] as num? ?? 0).toInt(),
      highestScore: (map['highest_score'] as num? ?? 0).toInt(),
      highestNotOut: _decodeBool(map['highest_not_out']),
      thirties: (map['thirties'] as num? ?? 0).toInt(),
      fifties: (map['fifties'] as num? ?? 0).toInt(),
      hundreds: (map['hundreds'] as num? ?? 0).toInt(),
      ducks: (map['ducks'] as num? ?? 0).toInt(),
      inningsBowled: (map['innings_bowled'] as num? ?? 0).toInt(),
      legalBallsBowled: (map['legal_balls_bowled'] as num? ?? 0).toInt(),
      maidens: (map['maidens'] as num? ?? 0).toInt(),
      runsConceded: (map['runs_conceded'] as num? ?? 0).toInt(),
      wickets: (map['wickets'] as num? ?? 0).toInt(),
      bestBowlingWickets: (map['best_bowling_wickets'] as num? ?? 0).toInt(),
      bestBowlingRuns: (map['best_bowling_runs'] as num? ?? -1).toInt(),
      fieldingDismissals: (map['fielding_dismissals'] as num? ?? 0).toInt(),
      catches: (map['catches'] as num? ?? 0).toInt(),
      stumpings: (map['stumpings'] as num? ?? 0).toInt(),
      runOuts: (map['run_outs'] as num? ?? 0).toInt(),
    );
  }
}

class _MutableMatchPlayerStat {
  _MutableMatchPlayerStat({
    required this.playerId,
    required this.playerName,
    required this.side,
    required this.teamId,
    required this.teamName,
    required this.opponentTeamId,
    required this.opponentName,
  });

  final String playerId;
  String playerName;
  final MatchSide side;
  final String? teamId;
  final String teamName;
  final String? opponentTeamId;
  final String opponentName;

  int inningsBatted = 0;
  int runs = 0;
  int ballsFaced = 0;
  int fours = 0;
  int sixes = 0;
  int notOuts = 0;
  int highestScore = 0;
  bool highestNotOut = false;
  int thirties = 0;
  int fifties = 0;
  int hundreds = 0;
  int ducks = 0;
  int inningsBowled = 0;
  int legalBallsBowled = 0;
  int maidens = 0;
  int runsConceded = 0;
  int wickets = 0;
  int bestBowlingWickets = 0;
  int bestBowlingRuns = -1;
  int fieldingDismissals = 0;
  int catches = 0;
  int stumpings = 0;
  int runOuts = 0;
}

/// Extracts lossless per-(match, player, side) stat rows from a derived match,
/// matching [StatsEngine.derive] innings eligibility rules verbatim.
List<PlayerMatchStatRecord> extractPlayerMatchStatRecords(
  DerivedMatchState match,
) {
  if (match.status == MatchStatus.scheduled) return const [];

  final cfg = match.config;
  final byKey = <(String, MatchSide), _MutableMatchPlayerStat>{};

  _MutableMatchPlayerStat ensure(
    String playerId,
    String fallbackName,
    MatchSide side,
  ) {
    final name = match.resolvedPlayerNames[playerId] ?? fallbackName;
    final oppSide = side == MatchSide.a ? MatchSide.b : MatchSide.a;
    final existing = byKey[(playerId, side)];
    if (existing != null) {
      if (name.isNotEmpty) existing.playerName = name;
      return existing;
    }
    final created = _MutableMatchPlayerStat(
      playerId: playerId,
      playerName: name,
      side: side,
      teamId: cfg.teamIdForSide(side),
      teamName: cfg.teamNameForSide(side),
      opponentTeamId: cfg.teamIdForSide(oppSide),
      opponentName: cfg.teamNameForSide(oppSide),
    );
    byKey[(playerId, side)] = created;
    return created;
  }

  for (final inn in match.allInnings) {
    if (!cfg.isTestMatch && inn.inningsNumber >= 3) continue;

    for (final b in inn.batters) {
      if (b.balls == 0 && !b.isOut && b.runs == 0) continue;
      if (b.playerId.isEmpty) continue;
      final p = ensure(b.playerId, b.name, inn.battingSide);
      p.inningsBatted += 1;
      p.runs += b.runs;
      p.ballsFaced += b.balls;
      p.fours += b.fours;
      p.sixes += b.sixes;
      if (!b.isOut) p.notOuts += 1;
      if (b.isOut && b.runs == 0) p.ducks += 1;
      if (b.runs >= 100) {
        p.hundreds += 1;
      } else if (b.runs >= 50) {
        p.fifties += 1;
      } else if (b.runs >= 30) {
        p.thirties += 1;
      }
      if (b.runs > p.highestScore ||
          (b.runs == p.highestScore && !b.isOut && !p.highestNotOut)) {
        p.highestScore = b.runs;
        p.highestNotOut = !b.isOut;
      }
    }

    for (final bw in inn.bowlers) {
      if (bw.legalBalls == 0 && bw.runsConceded == 0 && bw.wickets == 0) {
        continue;
      }
      if (bw.playerId.isEmpty) continue;
      final p = ensure(bw.playerId, bw.name, inn.bowlingSide);
      p.inningsBowled += 1;
      p.legalBallsBowled += bw.legalBalls;
      p.maidens += bw.maidens;
      p.runsConceded += bw.runsConceded;
      p.wickets += bw.wickets;
      if (bw.wickets > p.bestBowlingWickets ||
          (bw.wickets == p.bestBowlingWickets &&
              (p.bestBowlingRuns == -1 ||
                  bw.runsConceded < p.bestBowlingRuns))) {
        p.bestBowlingWickets = bw.wickets;
        p.bestBowlingRuns = bw.runsConceded;
      }
    }

    for (final ov in inn.overs) {
      for (final ball in ov.balls) {
        final fId = ball.fielderId;
        if (ball.isWicket && fId != null && fId.isNotEmpty) {
          final fp = ensure(fId, 'Player', inn.bowlingSide);
          fp.fieldingDismissals += 1;
          if (ball.wicketType == WicketType.caught) {
            fp.catches += 1;
          } else if (ball.wicketType == WicketType.stumped) {
            fp.stumpings += 1;
          } else if (ball.wicketType == WicketType.runOut) {
            fp.runOuts += 1;
          }
        }
      }
    }
  }

  return [
    for (final s in byKey.values)
      PlayerMatchStatRecord(
        matchId: cfg.id,
        playerId: s.playerId,
        playerName: s.playerName,
        side: s.side,
        teamId: s.teamId,
        teamName: s.teamName,
        opponentTeamId: s.opponentTeamId,
        opponentName: s.opponentName,
        tournamentId: cfg.tournamentId,
        formatLabel: cfg.formatLabel,
        isDemo: cfg.isDemo,
        matchCreatedAtMs: cfg.createdAt.millisecondsSinceEpoch,
        inningsBatted: s.inningsBatted,
        runs: s.runs,
        ballsFaced: s.ballsFaced,
        fours: s.fours,
        sixes: s.sixes,
        notOuts: s.notOuts,
        highestScore: s.highestScore,
        highestNotOut: s.highestNotOut,
        thirties: s.thirties,
        fifties: s.fifties,
        hundreds: s.hundreds,
        ducks: s.ducks,
        inningsBowled: s.inningsBowled,
        legalBallsBowled: s.legalBallsBowled,
        maidens: s.maidens,
        runsConceded: s.runsConceded,
        wickets: s.wickets,
        bestBowlingWickets: s.bestBowlingWickets,
        bestBowlingRuns: s.bestBowlingRuns,
        fieldingDismissals: s.fieldingDismissals,
        catches: s.catches,
        stumpings: s.stumpings,
        runOuts: s.runOuts,
      ),
  ];
}

class _CareerAccumulator {
  _CareerAccumulator({
    required this.playerId,
    this.userId,
    required this.name,
  });

  final String playerId;
  final String? userId;
  String name;
  String? teamName;
  final Set<String> matchIds = <String>{};
  int inningsBatted = 0;
  int runs = 0;
  int ballsFaced = 0;
  int fours = 0;
  int sixes = 0;
  int notOuts = 0;
  int highestScore = 0;
  bool highestNotOut = false;
  int thirties = 0;
  int fifties = 0;
  int hundreds = 0;
  int ducks = 0;
  int inningsBowled = 0;
  int legalBallsBowled = 0;
  int maidens = 0;
  int runsConceded = 0;
  int wickets = 0;
  int bestBowlingWickets = 0;
  int bestBowlingRuns = -1;
  int fieldingDismissals = 0;
  int catches = 0;
  int stumpings = 0;
  int runOuts = 0;

  PlayerCareerStats toStats() => PlayerCareerStats(
        playerId: playerId,
        userId: userId,
        name: name,
        teamName: teamName,
        matchesPlayed: matchIds.length,
        inningsBatted: inningsBatted,
        runs: runs,
        ballsFaced: ballsFaced,
        fours: fours,
        sixes: sixes,
        notOuts: notOuts,
        highestScore: highestScore,
        highestNotOut: highestNotOut,
        thirties: thirties,
        fifties: fifties,
        hundreds: hundreds,
        ducks: ducks,
        inningsBowled: inningsBowled,
        legalBallsBowled: legalBallsBowled,
        maidens: maidens,
        runsConceded: runsConceded,
        wickets: wickets,
        bestBowlingWickets: bestBowlingWickets,
        bestBowlingRuns: bestBowlingRuns < 0 ? 0 : bestBowlingRuns,
        fieldingDismissals: fieldingDismissals,
        catches: catches,
        stumpings: stumpings,
        runOuts: runOuts,
      );
}

/// Aggregates materialized [PlayerMatchStatRecord] rows into career stats,
/// resolving live team/player display names and merging claimed accounts by
/// `userId` while deduplicating `matchesPlayed` by `matchId`.
List<PlayerCareerStats> aggregatePlayerMatchStats(
  List<PlayerMatchStatRecord> records, {
  String? tournamentId,
  String? teamId,
  String? teamName,
  bool excludeDemo = false,
  bool excludePlaceholders = true,
  Map<String, String> playerNamesById = const {},
  Map<String, String> playerUserIdsById = const {},
  Map<String, String> teamNamesById = const {},
}) {
  final cleanTeamId = teamId?.trim();
  final hasTeamId = cleanTeamId != null && cleanTeamId.isNotEmpty;
  final cleanTeamNameLower = teamName?.trim().toLowerCase();
  final hasTeamName =
      cleanTeamNameLower != null && cleanTeamNameLower.isNotEmpty;

  final map = <String, _CareerAccumulator>{};

  for (final r in records) {
    if (excludeDemo && r.isDemo) continue;
    if (tournamentId != null && r.tournamentId != tournamentId) continue;

    final resolvedTeam = (r.teamId != null &&
            (teamNamesById[r.teamId!]?.trim().isNotEmpty ?? false))
        ? teamNamesById[r.teamId!]!.trim()
        : r.teamName;

    if (hasTeamId || hasTeamName) {
      final idMatches = hasTeamId && r.teamId == cleanTeamId;
      final nameMatches =
          hasTeamName && resolvedTeam.trim().toLowerCase() == cleanTeamNameLower;
      if (!idMatches && !(r.teamId == null && nameMatches)) {
        // Also allow matching by resolved team name when a legacy row has teamId
        // mismatching name-only calls.
        if (hasTeamId || !nameMatches) continue;
      }
    }

    final resolvedName = playerNamesById[r.playerId] ?? r.playerName;
    if (excludePlaceholders && isPlaceholderPlayerName(resolvedName)) {
      continue;
    }

    final uid = playerUserIdsById[r.playerId];
    final key =
        (uid != null && uid.isNotEmpty) ? 'u:$uid' : 'p:${r.playerId}';

    final acc = map.putIfAbsent(
      key,
      () => _CareerAccumulator(
        playerId: r.playerId,
        userId: uid,
        name: resolvedName,
      ),
    );
    if (resolvedName.isNotEmpty) acc.name = resolvedName;
    if (resolvedTeam.isNotEmpty) acc.teamName = resolvedTeam;
    acc.matchIds.add(r.matchId);

    acc.inningsBatted += r.inningsBatted;
    acc.runs += r.runs;
    acc.ballsFaced += r.ballsFaced;
    acc.fours += r.fours;
    acc.sixes += r.sixes;
    acc.notOuts += r.notOuts;
    acc.thirties += r.thirties;
    acc.fifties += r.fifties;
    acc.hundreds += r.hundreds;
    acc.ducks += r.ducks;
    if (r.inningsBatted > 0 &&
        (r.highestScore > acc.highestScore ||
            (r.highestScore == acc.highestScore &&
                r.highestNotOut &&
                !acc.highestNotOut))) {
      acc.highestScore = r.highestScore;
      acc.highestNotOut = r.highestNotOut;
    }

    acc.inningsBowled += r.inningsBowled;
    acc.legalBallsBowled += r.legalBallsBowled;
    acc.maidens += r.maidens;
    acc.runsConceded += r.runsConceded;
    acc.wickets += r.wickets;
    if (r.inningsBowled > 0 &&
        (r.bestBowlingWickets > acc.bestBowlingWickets ||
            (r.bestBowlingWickets == acc.bestBowlingWickets &&
                (acc.bestBowlingRuns == -1 ||
                    r.bestBowlingRuns < acc.bestBowlingRuns)))) {
      acc.bestBowlingWickets = r.bestBowlingWickets;
      acc.bestBowlingRuns = r.bestBowlingRuns;
    }

    acc.fieldingDismissals += r.fieldingDismissals;
    acc.catches += r.catches;
    acc.stumpings += r.stumpings;
    acc.runOuts += r.runOuts;
  }

  return map.values.map((a) => a.toStats()).toList();
}

/// Pure, Isolate-safe combined CQRS builder projecting both `match_summaries`
/// and `player_match_stats` in a single `CricketEngine.derive` pass per match.
({
  List<MatchSummaryRow> summaries,
  List<PlayerMatchStatRecord> playerStats,
}) computeSummariesAndPlayerStatsBatch({
  required List<MatchConfig> configs,
  required Map<String, List<BallEvent>> eventsByMatchId,
  required Map<String, String> playerNamesById,
  required Map<String, String> teamNamesById,
  required int updatedAtMs,
}) {
  final summaries = <MatchSummaryRow>[];
  final stats = <PlayerMatchStatRecord>[];

  for (final cfg in configs) {
    final evs = eventsByMatchId[cfg.id] ?? const [];
    final derived = CricketEngine.derive(
      cfg,
      evs,
      playerNamesById: playerNamesById,
      teamNamesById: teamNamesById,
    );
    final summary = MatchSummary.fromDerived(derived);
    summaries.add(
      MatchSummaryRow(
        matchId: cfg.id,
        status: summary.status.name,
        sortTs: sortTimestampMsForConfig(cfg),
        createdAt: cfg.createdAt.millisecondsSinceEpoch,
        tournamentId: cfg.tournamentId,
        teamAId: cfg.teamAId,
        teamBId: cfg.teamBId,
        summaryJson: summary.toJsonString(),
        updatedAt: updatedAtMs,
      ),
    );
    stats.addAll(extractPlayerMatchStatRecords(derived));
  }

  return (summaries: summaries, playerStats: stats);
}

/// Pure, Isolate-safe builder projecting only `player_match_stats` rows for
/// existing matches (used on `v21 -> v22` lazy upgrade backfill).
List<PlayerMatchStatRecord> computePlayerStatsRowsBatch({
  required List<MatchConfig> configs,
  required Map<String, List<BallEvent>> eventsByMatchId,
  required Map<String, String> playerNamesById,
  required Map<String, String> teamNamesById,
}) {
  final stats = <PlayerMatchStatRecord>[];
  for (final cfg in configs) {
    final evs = eventsByMatchId[cfg.id] ?? const [];
    final derived = CricketEngine.derive(
      cfg,
      evs,
      playerNamesById: playerNamesById,
      teamNamesById: teamNamesById,
    );
    stats.addAll(extractPlayerMatchStatRecords(derived));
  }
  return stats;
}
