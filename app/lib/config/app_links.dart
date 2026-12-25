import 'security_guards.dart';

/// Public live web scorecard base URL (GitHub Pages from /docs) and
/// deep-link parsing helpers for both HTTPS App Links and `crease://` links.
class CreaseLinks {
  CreaseLinks._();

  static const String liveScorecardBaseUrl =
      'https://abdurrehmanbhatti.github.io/crease/';

  static String liveMatchUrl(String matchId) =>
      '$liveScorecardBaseUrl?match=${Uri.encodeQueryComponent(matchId)}';

  static String appMatchUri(String matchId) =>
      'crease://match/${Uri.encodeComponent(matchId)}';

  static String tournamentUrl(String tournamentId) =>
      '$liveScorecardBaseUrl?tournament=${Uri.encodeQueryComponent(tournamentId)}';

  static String appTournamentUri(String tournamentId) =>
      'crease://tournament/${Uri.encodeComponent(tournamentId)}';

  static String teamInviteUrl(String code) =>
      '$liveScorecardBaseUrl?team-code=${Uri.encodeQueryComponent(code)}';

  static String scorerHandoverUrl(String code) =>
      '$liveScorecardBaseUrl?scorer-code=${Uri.encodeQueryComponent(code)}';

  /// Extracts a canonical UUID match ID from either:
  /// - `https://abdurrehmanbhatti.github.io/crease/?match=<uuid>`
  /// - `crease://match/<uuid>` or `crease://match?match=<uuid>`
  static String? parseMatchId(Uri uri) {
    final queryId = uri.queryParameters['match']?.trim();
    if (CreaseSecurity.isValidUuid(queryId)) {
      return queryId;
    }
    if (uri.scheme == 'crease' && uri.host == 'match') {
      final segs = uri.pathSegments.where((s) => s.trim().isNotEmpty).toList();
      if (segs.isNotEmpty) {
        final decoded = Uri.decodeComponent(segs.first).trim();
        if (CreaseSecurity.isValidUuid(decoded)) {
          return decoded;
        }
      }
    }
    return null;
  }

  /// Extracts a canonical UUID tournament ID from either:
  /// - `https://abdurrehmanbhatti.github.io/crease/?tournament=<uuid>`
  /// - `crease://tournament/<uuid>` or `crease://tournament?tournament=<uuid>`
  static String? parseTournamentId(Uri uri) {
    final queryId = uri.queryParameters['tournament']?.trim();
    if (CreaseSecurity.isValidUuid(queryId)) {
      return queryId;
    }
    if (uri.scheme == 'crease' && uri.host == 'tournament') {
      final segs = uri.pathSegments.where((s) => s.trim().isNotEmpty).toList();
      if (segs.isNotEmpty) {
        final decoded = Uri.decodeComponent(segs.first).trim();
        if (CreaseSecurity.isValidUuid(decoded)) {
          return decoded;
        }
      }
    }
    return null;
  }

  /// Extracts a 6-digit team invite code from either:
  /// - `https://abdurrehmanbhatti.github.io/crease/?team-code=<6-digits>`
  /// - `crease://join-team/<6-digits>`
  static String? parseTeamInviteCode(Uri uri) {
    final q = uri.queryParameters['team-code']?.trim();
    if (q != null && q.isNotEmpty) {
      final digits = q.replaceAll(RegExp(r'[^0-9]'), '');
      return digits.isEmpty ? null : digits;
    }
    if (uri.scheme == 'crease' && uri.host == 'join-team') {
      final segs = uri.pathSegments.where((s) => s.trim().isNotEmpty).toList();
      if (segs.isNotEmpty) {
        final digits =
            Uri.decodeComponent(segs.first).replaceAll(RegExp(r'[^0-9]'), '');
        return digits.isEmpty ? null : digits;
      }
    }
    return null;
  }

  /// Extracts a 6-digit scorer handover code from either:
  /// - `https://abdurrehmanbhatti.github.io/crease/?scorer-code=<6-digits>`
  /// - `crease://join-scorer/<6-digits>`
  static String? parseScorerHandoverCode(Uri uri) {
    final q = uri.queryParameters['scorer-code']?.trim();
    if (q != null && q.isNotEmpty) {
      final digits = q.replaceAll(RegExp(r'[^0-9]'), '');
      return digits.isEmpty ? null : digits;
    }
    if (uri.scheme == 'crease' && uri.host == 'join-scorer') {
      final segs = uri.pathSegments.where((s) => s.trim().isNotEmpty).toList();
      if (segs.isNotEmpty) {
        final digits =
            Uri.decodeComponent(segs.first).replaceAll(RegExp(r'[^0-9]'), '');
        return digits.isEmpty ? null : digits;
      }
    }
    return null;
  }
}
