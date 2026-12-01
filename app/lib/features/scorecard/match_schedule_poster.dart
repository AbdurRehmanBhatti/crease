import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../config/app_links.dart';
import '../../data/local_event_store.dart';
import '../../domain/models.dart';
import '../../domain/tournament_engine.dart';

/// Generates a WhatsApp-ready editorial "Match Schedule" poster PNG (1080×1350)
/// with both teams' club logos, kickoff time, venue, match code, and live link.
class MatchSchedulePoster {
  MatchSchedulePoster._();

  static String buildShareCaption(
    MatchConfig config, {
    required bool includeLiveLink,
    String? tournamentName,
  }) {
    final parts = <String>[
      '${config.teamA} vs ${config.teamB}',
      if (tournamentName != null && tournamentName.trim().isNotEmpty)
        tournamentName.trim(),
      if (config.scheduledAt != null)
        MatchConfig.formatScheduledFull(config.scheduledAt!),
      if (config.venue != null && config.venue!.trim().isNotEmpty)
        'Venue: ${config.venue!.trim()}',
    ];
    final header = parts.join(' · ');
    if (includeLiveLink) {
      return '$header\nFollow live score on Crease:\n${CreaseLinks.liveMatchUrl(config.id)}';
    }
    return '$header\nScored with Crease';
  }

  static Future<void> shareSchedule(
    MatchConfig config, {
    String? teamALogoUrl,
    String? teamBLogoUrl,
    String? tournamentName,
  }) async {
    final store = LocalEventStore.instance;
    final signedIn = store.isSignedInAccount;
    if (signedIn && !config.isDemo) {
      try {
        await store.ensureMatchSyncedToSupabase(config.id);
      } catch (_) {}
    }

    // Resolve club logo URLs from local directory if not passed explicitly
    final dir = store.directory;
    String? resolvedLogoA = teamALogoUrl;
    String? resolvedLogoB = teamBLogoUrl;
    if ((resolvedLogoA == null || resolvedLogoA.isEmpty) &&
        config.teamAId != null) {
      resolvedLogoA = dir.teamLogosById[config.teamAId!];
    }
    if ((resolvedLogoB == null || resolvedLogoB.isEmpty) &&
        config.teamBId != null) {
      resolvedLogoB = dir.teamLogosById[config.teamBId!];
    }

    String? resolvedTournament = tournamentName;
    if ((resolvedTournament == null || resolvedTournament.isEmpty) &&
        config.tournamentId != null &&
        config.tournamentId!.isNotEmpty) {
      try {
        final t = await store.getTournament(config.tournamentId!);
        resolvedTournament = t?.name;
      } catch (_) {}
    }

    final caption = buildShareCaption(
      config,
      includeLiveLink: signedIn && !config.isDemo,
      tournamentName: resolvedTournament,
    );

    try {
      final file = await renderPosterPng(
        config,
        teamALogoUrl: resolvedLogoA,
        teamBLogoUrl: resolvedLogoB,
        tournamentName: resolvedTournament,
        includeLiveLink: signedIn && !config.isDemo,
      );
      await Share.shareXFiles([XFile(file.path)], text: caption);
    } catch (_) {
      await Share.share(caption);
    }
  }

  static Future<File> renderPosterPng(
    MatchConfig config, {
    String? teamALogoUrl,
    String? teamBLogoUrl,
    String? tournamentName,
    required bool includeLiveLink,
  }) async {
    final logos = await Future.wait<ui.Image?>([
      _fetchLogoImage(teamALogoUrl),
      _fetchLogoImage(teamBLogoUrl),
    ]);
    final logoA = logos[0];
    final logoB = logos[1];

    const double width = 1080;
    const double height = 1350;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, width, height));

    try {
      // 1. Deep obsidian architectural base with subtle pitch-green ambient glow
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, width, height),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF0B1014),
              Color(0xFF10171D),
              Color(0xFF0A1412),
            ],
            stops: [0.0, 0.55, 1.0],
          ).createShader(const Rect.fromLTWH(0, 0, width, height)),
      );

      // Subtle architectural diagonal light beam
      canvas.drawCircle(
        const Offset(240, 260),
        420,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFF0B7A4B).withValues(alpha: 0.20),
              Colors.transparent,
            ],
          ).createShader(
            Rect.fromCircle(center: const Offset(240, 260), radius: 420),
          ),
      );
      canvas.drawCircle(
        const Offset(940, 1140),
        380,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFF19A96B).withValues(alpha: 0.14),
              Colors.transparent,
            ],
          ).createShader(
            Rect.fromCircle(center: const Offset(940, 1140), radius: 380),
          ),
      );

      // Subtle architectural frame inset
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(34, 34, width - 68, height - 68),
          const Radius.circular(28),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0xFF232D34),
      );

      // 2. Top Brand Row (Crease emblem + wordmark + format/stage badge)
      const emblemRect = Rect.fromLTWH(76, 78, 56, 56);
      canvas.drawRRect(
        RRect.fromRectAndRadius(emblemRect, const Radius.circular(14)),
        Paint()..color = const Color(0xFF0B7A4B),
      );
      final emblemStroke = Paint()
        ..color = Colors.white
        ..strokeWidth = 4.6
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        const Offset(87, 117),
        const Offset(121, 117),
        emblemStroke,
      );
      for (final x in const [95.0, 104.0, 113.0]) {
        canvas.drawLine(Offset(x, 92), Offset(x, 109), emblemStroke);
      }

      _drawText(
        canvas,
        'CREASE',
        const Offset(148, 86),
        fontSize: 30,
        weight: FontWeight.w700,
        color: Colors.white,
        letterSpacing: 4.5,
      );

      final stageLabel = _stageBadgeText(config, tournamentName);
      final badgePainter = TextPainter(
        text: TextSpan(
          text: stageLabel.toUpperCase(),
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            color: Color(0xFF6EE7B7),
            letterSpacing: 1.4,
          ),
        ),
        maxLines: 1,
        ellipsis: '…',
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 420);

      final badgeW = badgePainter.width + 36;
      final badgeRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(width - 76 - badgeW, 84, badgeW, 44),
        const Radius.circular(12),
      );
      canvas.drawRRect(
        badgeRect,
        Paint()..color = const Color(0xFF102A20),
      );
      canvas.drawRRect(
        badgeRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0xFF19A96B).withValues(alpha: 0.45),
      );
      badgePainter.paint(
        canvas,
        Offset(badgeRect.left + 18, badgeRect.top + 10),
      );

      // Hairline divider under top bar
      canvas.drawLine(
        const Offset(76, 166),
        const Offset(width - 76, 166),
        Paint()
          ..color = const Color(0xFF202930)
          ..strokeWidth = 1.5,
      );

      // 3. Team Logos side-by-side (clean spacing; single VS lives on headline)
      const double logoRadius = 86;
      const Offset logoACenter = Offset(168, 316);
      const Offset logoBCenter = Offset(374, 316);
      _drawTeamCircle(
        canvas,
        center: logoACenter,
        radius: logoRadius,
        teamName: config.teamA,
        image: logoA,
        accent: const Color(0xFF0B7A4B),
      );
      _drawTeamCircle(
        canvas,
        center: logoBCenter,
        radius: logoRadius,
        teamName: config.teamB,
        image: logoB,
        accent: const Color(0xFF3A5A78),
      );

      // 4. Short match code + stacked bold matchup typography
      _drawText(
        canvas,
        '# ${config.shortCode}',
        const Offset(78, 456),
        fontSize: 24,
        weight: FontWeight.w600,
        color: const Color(0xFF8E9BA6),
        letterSpacing: 1.4,
      );

      _drawText(
        canvas,
        config.teamA.toUpperCase(),
        const Offset(76, 504),
        fontSize: 58,
        weight: FontWeight.w800,
        color: Colors.white,
        letterSpacing: -1.0,
        maxWidth: 780,
      );

      // VS badge inline with Team B
      const vsCenter = Offset(112, 622);
      canvas.drawCircle(
        vsCenter,
        34,
        Paint()..color = const Color(0xFF19A96B),
      );
      _drawText(
        canvas,
        'VS',
        const Offset(112, 606),
        fontSize: 25,
        weight: FontWeight.w800,
        color: const Color(0xFF08140F),
        align: TextAlign.center,
        letterSpacing: 0.6,
      );

      _drawText(
        canvas,
        config.teamB.toUpperCase(),
        const Offset(164, 588),
        fontSize: 58,
        weight: FontWeight.w800,
        color: Colors.white,
        letterSpacing: -1.0,
        maxWidth: 690,
      );

      // Subtitle
      _drawText(
        canvas,
        includeLiveLink
            ? 'Follow live ball-by-ball score on Crease'
            : 'Match fixture · Scored on Crease',
        const Offset(78, 694),
        fontSize: 26,
        weight: FontWeight.w500,
        color: const Color(0xFFA7B3BD),
        maxWidth: 740,
      );

      // 5. Schedule Details Card
      final detailsRect = RRect.fromRectAndRadius(
        const Rect.fromLTWH(76, 774, 760, 326),
        const Radius.circular(24),
      );
      canvas.drawRRect(
        detailsRect,
        Paint()..color = const Color(0xFF141B20),
      );
      canvas.drawRRect(
        detailsRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0xFF253038),
      );

      final dateLine = config.scheduledAt != null
          ? MatchConfig.formatScheduledFull(config.scheduledAt!)
          : 'Schedule TBA';
      _drawText(
        canvas,
        'KICKOFF',
        const Offset(112, 804),
        fontSize: 17,
        weight: FontWeight.w700,
        color: const Color(0xFF6EE7B7),
        letterSpacing: 2.0,
      );
      _drawText(
        canvas,
        dateLine,
        const Offset(112, 832),
        fontSize: 32,
        weight: FontWeight.w700,
        color: Colors.white,
        maxWidth: 688,
      );

      canvas.drawLine(
        const Offset(112, 886),
        const Offset(800, 886),
        Paint()
          ..color = const Color(0xFF202A31)
          ..strokeWidth = 1,
      );

      // Format & Rules row
      final formatLine = config.isTestMatch
          ? 'Test Match · ${config.playersPerSide}-a-side'
          : '${config.oversLimit} Overs · ${config.formatLabel} · ${config.playersPerSide}-a-side';
      _drawText(
        canvas,
        'FORMAT',
        const Offset(112, 902),
        fontSize: 17,
        weight: FontWeight.w700,
        color: const Color(0xFF8E9BA6),
        letterSpacing: 2.0,
      );
      _drawText(
        canvas,
        formatLine,
        const Offset(112, 930),
        fontSize: 25,
        weight: FontWeight.w600,
        color: const Color(0xFFE2E8EC),
        maxWidth: 688,
      );

      canvas.drawLine(
        const Offset(112, 978),
        const Offset(800, 978),
        Paint()
          ..color = const Color(0xFF202A31)
          ..strokeWidth = 1,
      );

      // Venue row (or Tournament fallback)
      final cleanVenue = config.venue?.trim();
      final venueLabel = (cleanVenue != null && cleanVenue.isNotEmpty)
          ? cleanVenue
          : (tournamentName != null && tournamentName.trim().isNotEmpty
              ? tournamentName.trim()
              : 'Venue TBA');
      _drawText(
        canvas,
        'VENUE',
        const Offset(112, 994),
        fontSize: 17,
        weight: FontWeight.w700,
        color: const Color(0xFF8E9BA6),
        letterSpacing: 2.0,
      );
      _drawText(
        canvas,
        venueLabel,
        const Offset(112, 1022),
        fontSize: 26,
        weight: FontWeight.w600,
        color: Colors.white,
        maxWidth: 688,
      );

      // 6. Vertical "MATCH SCHEDULE" editorial typographic accent on right margin
      // Aligned cleanly with the bottom of the details card (above footer divider).
      canvas.save();
      canvas.translate(920, 1100);
      canvas.rotate(-math.pi / 2);
      _drawText(
        canvas,
        'MATCH',
        const Offset(0, -18),
        fontSize: 42,
        weight: FontWeight.w800,
        color: const Color(0xFF19A96B).withValues(alpha: 0.42),
        letterSpacing: 14,
      );
      _drawText(
        canvas,
        'SCHEDULE',
        const Offset(0, 38),
        fontSize: 42,
        weight: FontWeight.w800,
        color: const Color(0xFF6B7A85).withValues(alpha: 0.36),
        letterSpacing: 12,
      );
      canvas.restore();

      // 7. Bottom Footer Bar
      canvas.drawLine(
        const Offset(76, 1168),
        const Offset(width - 76, 1168),
        Paint()
          ..color = const Color(0xFF202930)
          ..strokeWidth = 1.5,
      );

      final footerTitle =
          (tournamentName != null && tournamentName.trim().isNotEmpty)
              ? tournamentName.trim()
              : 'Crease · Live Cricket Scoring';
      _drawText(
        canvas,
        footerTitle,
        const Offset(76, 1198),
        fontSize: 24,
        weight: FontWeight.w600,
        color: const Color(0xFF6EE7B7),
        maxWidth: 680,
      );

      _drawText(
        canvas,
        includeLiveLink
            ? 'Live scorecard link included in message'
            : 'Scored with Crease',
        const Offset(76, 1236),
        fontSize: 20,
        weight: FontWeight.w500,
        color: const Color(0xFF8E9BA6),
        maxWidth: 620,
      );

      final picture = recorder.endRecording();
      final image = await picture.toImage(width.toInt(), height.toInt());
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();

      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/crease_schedule_${config.id.substring(0, math.min(8, config.id.length))}.png',
      );
      await file.writeAsBytes(byteData!.buffer.asUint8List(), flush: true);
      return file;
    } finally {
      logoA?.dispose();
      logoB?.dispose();
    }
  }

  static String _stageBadgeText(MatchConfig config, String? tournamentName) {
    if (config.tournamentStage != null && config.tournamentStage!.isNotEmpty) {
      final stage = MatchStage.fromName(config.tournamentStage);
      if (stage != MatchStage.league) return stage.label;
      if (tournamentName != null && tournamentName.trim().isNotEmpty) {
        return tournamentName.trim();
      }
      return 'Tournament';
    }
    return config.isTestMatch ? 'Test Match' : '${config.formatLabel} · Open Match';
  }

  static Future<ui.Image?> _fetchLogoImage(String? url) async {
    final clean = url?.trim();
    if (clean == null || clean.isEmpty) return null;
    final uri = Uri.tryParse(clean);
    if (uri == null || !uri.hasScheme) return null;

    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
      final req = await client.getUrl(uri).timeout(const Duration(seconds: 3));
      final res = await req.close().timeout(const Duration(seconds: 3));
      if (res.statusCode != 200) return null;
      final bytes = await consolidateHttpClientResponseBytes(res)
          .timeout(const Duration(seconds: 3));
      if (bytes.isEmpty) return null;
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 256,
        targetHeight: 256,
      );
      final frame = await codec.getNextFrame();
      codec.dispose();
      return frame.image;
    } catch (_) {
      return null;
    } finally {
      client?.close(force: true);
    }
  }

  static void _drawTeamCircle(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required String teamName,
    required ui.Image? image,
    required Color accent,
  }) {
    final rect = Rect.fromCircle(center: center, radius: radius);
    // Outer ring
    canvas.drawCircle(
      center,
      radius + 5,
      Paint()..color = const Color(0xFF1F2A32),
    );
    canvas.drawCircle(
      center,
      radius + 5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = accent.withValues(alpha: 0.65),
    );

    if (image != null) {
      canvas.save();
      canvas.clipPath(Path()..addOval(rect));
      canvas.drawCircle(center, radius, Paint()..color = const Color(0xFF151C21));
      paintImage(
        canvas: canvas,
        rect: rect,
        image: image,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.high,
      );
      canvas.restore();
      return;
    }

    // Crisp monogram fallback when no club logo is uploaded or offline
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent.withValues(alpha: 0.92),
            accent.withValues(alpha: 0.55),
          ],
        ).createShader(rect),
    );

    final initials = _teamInitials(teamName);
    _drawText(
      canvas,
      initials,
      Offset(center.dx, center.dy - 34),
      fontSize: 54,
      weight: FontWeight.w800,
      color: Colors.white,
      align: TextAlign.center,
      letterSpacing: 1.5,
      maxWidth: radius * 1.8,
    );
  }

  static String _teamInitials(String name) {
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return 'CR';
    if (words.length == 1) {
      final w = words.first;
      return w.substring(0, math.min(2, w.length)).toUpperCase();
    }
    return '${words[0][0]}${words[1][0]}'.toUpperCase();
  }

  static void _drawText(
    Canvas canvas,
    String text,
    Offset offset, {
    required double fontSize,
    required FontWeight weight,
    required Color color,
    TextAlign align = TextAlign.left,
    double? letterSpacing,
    double maxWidth = 860,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: weight,
          color: color,
          letterSpacing: letterSpacing,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      maxLines: 1,
      ellipsis: '…',
      textAlign: align,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxWidth);

    final dx = switch (align) {
      TextAlign.right => offset.dx - tp.width,
      TextAlign.center => offset.dx - tp.width / 2,
      _ => offset.dx,
    };
    tp.paint(canvas, Offset(dx, offset.dy));
  }
}
