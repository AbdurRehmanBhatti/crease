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

/// Generates an editorial sports Match Summary Poster PNG (WhatsApp-ready)
/// and shares it together with the live web scorecard URL.
class MatchSummaryPoster {
  MatchSummaryPoster._();

  static String buildShareCaption(
    DerivedMatchState state, {
    required bool includeLiveLink,
  }) {
    if (includeLiveLink) {
      return '${state.config.teamA} vs ${state.config.teamB} · Live Score & Stats on Crease\n'
          '${CreaseLinks.liveMatchUrl(state.config.id)}';
    }
    final summary = state.resultSummary?.trim() ?? '';
    return summary.isNotEmpty
        ? '${state.config.teamA} vs ${state.config.teamB} · $summary · Scored with Crease'
        : '${state.config.teamA} vs ${state.config.teamB} · Scored with Crease';
  }

  static Future<void> shareMatch(DerivedMatchState state) async {
    final signedIn = LocalEventStore.instance.isSignedInAccount;
    if (signedIn) {
      try {
        await LocalEventStore.instance
            .ensureMatchSyncedToSupabase(state.config.id);
      } catch (_) {}
    }

    final caption = buildShareCaption(state, includeLiveLink: signedIn);

    try {
      final file = await _renderPosterPng(state, includeLiveLink: signedIn);
      await Share.shareXFiles([XFile(file.path)], text: caption);
    } catch (_) {
      await Share.share(caption);
    }
  }

  static int _cardRowCount(DerivedInningsState inn) =>
      math.max(inn.batters.length, inn.bowlers.length).clamp(1, 3);

  static double _cardHeightFor(DerivedInningsState inn) =>
      76 + 38 + (_cardRowCount(inn) * 54) + 20;

  static Future<File> _renderPosterPng(
    DerivedMatchState state, {
    required bool includeLiveLink,
  }) async {
    const double width = 1080;
    final inningsToShow = state.allInnings
        .where(
          (i) =>
              i.legalBalls > 0 ||
              i.isDeclared ||
              i.inningsNumber == state.activeInningsNumber,
        )
        .toList();
    final shown = inningsToShow.length > 2
        ? inningsToShow.sublist(inningsToShow.length - 2)
        : inningsToShow;

    final dir = LocalEventStore.instance.directory;
    final logoUrlA = state.config.teamAId != null
        ? dir.teamLogosById[state.config.teamAId!]
        : null;
    final logoUrlB = state.config.teamBId != null
        ? dir.teamLogosById[state.config.teamBId!]
        : null;
    final fetchedLogos = await Future.wait<ui.Image?>([
      _fetchLogoImage(logoUrlA),
      _fetchLogoImage(logoUrlB),
    ]);
    final logoA = fetchedLogos[0];
    final logoB = fetchedLogos[1];

    final tossLine = state.config.tossSummary;
    final double headerHeight = tossLine != null ? 196 : 168;
    final double cardsTotalHeight = shown.fold<double>(
      0,
      (sum, inn) => sum + _cardHeightFor(inn) + 22,
    );
    final double height = headerHeight + 36 + cardsTotalHeight + 156;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, width, height));

    try {
      // Crisp architectural cool-stone ground
      canvas.drawRect(
        Rect.fromLTWH(0, 0, width, height),
        Paint()..color = const Color(0xFFF4F6F7),
      );

      // Obsidian editorial top header band
      canvas.drawRect(
        Rect.fromLTWH(0, 0, width, headerHeight),
        Paint()..color = const Color(0xFF101315),
      );

      // Minimalist Crease emblem top-left
      const emblemRect = Rect.fromLTWH(52, 46, 54, 54);
      canvas.drawRRect(
        RRect.fromRectAndRadius(emblemRect, const Radius.circular(14)),
        Paint()..color = const Color(0xFF0B7A4B),
      );
      final emblemStroke = Paint()
        ..color = Colors.white
        ..strokeWidth = 4.6
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        const Offset(63, 83),
        const Offset(95, 83),
        emblemStroke,
      );
      for (final x in const [71.0, 79.0, 87.0]) {
        canvas.drawLine(Offset(x, 59), Offset(x, 75), emblemStroke);
      }

      _drawText(
        canvas,
        'Crease',
        const Offset(122, 42),
        fontSize: 36,
        weight: FontWeight.w700,
        color: Colors.white,
        letterSpacing: -0.8,
      );
      _drawText(
        canvas,
        '${state.config.teamA} v ${state.config.teamB}',
        const Offset(122, 86),
        fontSize: 22,
        weight: FontWeight.w500,
        color: const Color(0xFF9AA4AD),
        maxWidth: 560,
      );
      if (tossLine != null) {
        _drawText(
          canvas,
          tossLine,
          const Offset(122, 122),
          fontSize: 18,
          weight: FontWeight.w500,
          color: const Color(0xFF6EE7B7),
          maxWidth: 880,
        );
      }

      // Status + Format pill top-right (matching Schedule Poster craft)
      final isLive = state.status == MatchStatus.live;
      final statusPrefix = switch (state.status) {
        MatchStatus.live => 'LIVE',
        MatchStatus.inningsBreak => 'BREAK',
        MatchStatus.completed => 'FINAL',
        MatchStatus.scheduled => 'UPCOMING',
      };
      final badgeText = '$statusPrefix · ${state.config.formatLabel}';
      final badgePainter = TextPainter(
        text: TextSpan(
          text: badgeText,
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            color: Color(0xFF6EE7B7),
            letterSpacing: 1.1,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        maxLines: 1,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 340);

      final dotSpace = isLive ? 20.0 : 0.0;
      final badgeW = badgePainter.width + 36 + dotSpace;
      final badgeRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(width - 52 - badgeW, 52, badgeW, 44),
        const Radius.circular(12),
      );
      canvas.drawRRect(badgeRect, Paint()..color = const Color(0xFF102A20));
      canvas.drawRRect(
        badgeRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0xFF19A96B).withValues(alpha: 0.45),
      );
      if (isLive) {
        canvas.drawCircle(
          Offset(badgeRect.left + 22, badgeRect.top + 22),
          5,
          Paint()..color = const Color(0xFF19A96B),
        );
      }
      badgePainter.paint(
        canvas,
        Offset(badgeRect.left + 18 + dotSpace, badgeRect.top + 10),
      );

      // Innings cards (dynamically sized to row count)
      double y = headerHeight + 34;
      for (final inn in shown) {
        final h = _cardHeightFor(inn);
        final innLogo = inn.battingSide == MatchSide.a ? logoA : logoB;
        final innAccent = inn.battingSide == MatchSide.a
            ? const Color(0xFF0B7A4B)
            : const Color(0xFF3A5A78);
        _drawInningsCard(
          canvas,
          inn,
          Rect.fromLTWH(48, y, width - 96, h),
          logo: innLogo,
          accent: innAccent,
        );
        y += h + 22;
      }

      // Bottom Result / Status Banner
      final bannerText = state.resultSummary ??
          state.leadTrailText ??
          (state.activeInnings.runsNeeded != null
              ? '${state.activeInnings.battingTeam} need ${state.activeInnings.runsNeeded} from ${state.activeInnings.ballsRemaining} balls'
              : '${state.activeInnings.battingTeam} ${state.activeInnings.scoreText} (${state.activeInnings.oversText} ov)');

      final isCompleted = state.status == MatchStatus.completed;
      final bannerRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(48, y + 4, width - 96, 74),
        const Radius.circular(16),
      );
      if (isCompleted) {
        canvas.drawRRect(bannerRect, Paint()..color = const Color(0xFF0B7A4B));
      } else {
        canvas.drawRRect(bannerRect, Paint()..color = const Color(0xFFE6F4ED));
        canvas.drawRRect(
          bannerRect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = const Color(0xFF0B7A4B).withValues(alpha: 0.35),
        );
      }
      _drawText(
        canvas,
        bannerText,
        Offset(width / 2, y + 25),
        fontSize: 25,
        weight: FontWeight.w700,
        color: isCompleted ? Colors.white : const Color(0xFF0B7A4B),
        align: TextAlign.center,
        maxWidth: width - 140,
      );

      // Clean footer
      _drawText(
        canvas,
        includeLiveLink
            ? 'Live scorecard · abdurrehmanbhatti.github.io/crease'
            : 'Scored with Crease',
        Offset(width / 2, height - 46),
        fontSize: 18,
        weight: FontWeight.w500,
        color: const Color(0xFF5D666E),
        align: TextAlign.center,
      );

      final picture = recorder.endRecording();
      final image = await picture.toImage(width.toInt(), height.toInt());
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final bytes = byteData!.buffer.asUint8List();

      final tempDir = await getTemporaryDirectory();
      final safeId = state.config.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final file = File('${tempDir.path}/crease_summary_$safeId.png');
      await file.writeAsBytes(bytes, flush: true);
      return file;
    } finally {
      logoA?.dispose();
      logoB?.dispose();
    }
  }

  static void _drawInningsCard(
    Canvas canvas,
    DerivedInningsState inn,
    Rect rect, {
    required ui.Image? logo,
    required Color accent,
  }) {
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(18));

    // Crisp white surface + hairline border
    canvas.drawRRect(rrect, Paint()..color = Colors.white);
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = const Color(0xFFE2E6E9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // Team circular crest + Team Name | Overs | Score
    _drawMiniCrest(
      canvas,
      center: Offset(rect.left + 46, rect.top + 38),
      radius: 20,
      teamName: inn.battingTeam,
      image: logo,
      accent: accent,
    );
    _drawText(
      canvas,
      inn.battingTeam,
      Offset(rect.left + 78, rect.top + 22),
      fontSize: 27,
      weight: FontWeight.w700,
      color: const Color(0xFF101315),
      maxWidth: 420,
    );
    _drawText(
      canvas,
      '${inn.oversText} ov',
      Offset(rect.right - 196, rect.top + 28),
      fontSize: 21,
      weight: FontWeight.w500,
      color: const Color(0xFF5D666E),
      align: TextAlign.right,
    );
    _drawText(
      canvas,
      inn.scoreText,
      Offset(rect.right - 28, rect.top + 18),
      fontSize: 36,
      weight: FontWeight.w700,
      color: const Color(0xFF0B7A4B),
      align: TextAlign.right,
    );

    // Divider
    final divY = rect.top + 76;
    canvas.drawLine(
      Offset(rect.left + 28, divY),
      Offset(rect.right - 28, divY),
      Paint()
        ..color = const Color(0xFFECEFF2)
        ..strokeWidth = 1.5,
    );

    final midX = rect.left + rect.width / 2;
    canvas.drawLine(
      Offset(midX, divY + 14),
      Offset(midX, rect.bottom - 20),
      Paint()
        ..color = const Color(0xFFECEFF2)
        ..strokeWidth = 1.5,
    );

    // Subtle column micro-labels
    _drawText(
      canvas,
      'BATTING',
      Offset(rect.left + 28, divY + 14),
      fontSize: 13,
      weight: FontWeight.w700,
      color: const Color(0xFF8A949E),
      letterSpacing: 1.6,
    );
    _drawText(
      canvas,
      'BOWLING',
      Offset(midX + 24, divY + 14),
      fontSize: 13,
      weight: FontWeight.w700,
      color: const Color(0xFF8A949E),
      letterSpacing: 1.6,
    );

    // Top Batters (left column) & Top Bowlers (right column)
    final topBat = List<BatterLine>.from(inn.batters)
      ..sort((a, b) => b.runs.compareTo(a.runs));
    final topBowl = List<BowlerLine>.from(inn.bowlers)
      ..sort((a, b) {
        final w = b.wickets.compareTo(a.wickets);
        return w != 0 ? w : a.runsConceded.compareTo(b.runsConceded);
      });

    final rows = _cardRowCount(inn);
    for (var i = 0; i < rows; i++) {
      final rowY = divY + 42 + (i * 54);
      if (i < topBat.length) {
        final b = topBat[i];
        _drawText(
          canvas,
          b.isOut ? b.name : '${b.name}*',
          Offset(rect.left + 28, rowY),
          fontSize: 22,
          weight: FontWeight.w600,
          color: const Color(0xFF101315),
          maxWidth: 270,
        );
        _drawText(
          canvas,
          '${b.runs} (${b.balls})',
          Offset(midX - 24, rowY),
          fontSize: 22,
          weight: FontWeight.w700,
          color: const Color(0xFF101315),
          align: TextAlign.right,
        );
      }

      if (i < topBowl.length) {
        final bw = topBowl[i];
        _drawText(
          canvas,
          bw.name,
          Offset(midX + 24, rowY),
          fontSize: 22,
          weight: FontWeight.w600,
          color: const Color(0xFF101315),
          maxWidth: 270,
        );
        _drawText(
          canvas,
          '${bw.wickets}-${bw.runsConceded} (${bw.oversText})',
          Offset(rect.right - 28, rowY),
          fontSize: 22,
          weight: FontWeight.w700,
          color: const Color(0xFF101315),
          align: TextAlign.right,
        );
      }
    }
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
        targetWidth: 128,
        targetHeight: 128,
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

  static void _drawMiniCrest(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required String teamName,
    required ui.Image? image,
    required Color accent,
  }) {
    final rect = Rect.fromCircle(center: center, radius: radius);
    if (image != null) {
      canvas.save();
      canvas.clipPath(Path()..addOval(rect));
      canvas.drawCircle(center, radius, Paint()..color = const Color(0xFFF4F6F7));
      paintImage(
        canvas: canvas,
        rect: rect,
        image: image,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.high,
      );
      canvas.restore();
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0xFFE2E6E9),
      );
      return;
    }

    canvas.drawCircle(
      center,
      radius,
      Paint()..color = accent.withValues(alpha: 0.14),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = accent.withValues(alpha: 0.35),
    );
    final words = teamName
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    final initials = words.isEmpty
        ? 'CR'
        : words.length == 1
            ? words.first
                .substring(0, math.min(2, words.first.length))
                .toUpperCase()
            : '${words[0][0]}${words[1][0]}'.toUpperCase();
    _drawText(
      canvas,
      initials,
      Offset(center.dx, center.dy - 10),
      fontSize: 15,
      weight: FontWeight.w800,
      color: accent,
      align: TextAlign.center,
      maxWidth: radius * 1.8,
    );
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
    double maxWidth = 800,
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
