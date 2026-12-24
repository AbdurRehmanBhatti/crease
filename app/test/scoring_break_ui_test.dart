import 'package:crease/features/scoring/dev/scoring_break_ui_sandbox.dart';
import 'package:crease/theme/crease_theme.dart';
import 'package:crease/widgets/crease_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });
  Future<List<String>> probePreset(
    WidgetTester tester, {
    required ScoringBreakPreset preset,
    required Size size,
    double textScale = 1.0,
    Brightness brightness = Brightness.light,
    TextDirection textDirection = TextDirection.ltr,
  }) async {
    final errors = <String>[];
    final prevOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      errors.add(details.toString());
    };

    try {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        MaterialApp(
          theme: brightness == Brightness.dark
              ? CreaseTheme.dark()
              : CreaseTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
              disableAnimations: true,
            ),
            child: Directionality(
              textDirection: textDirection,
              child: child!,
            ),
          ),
          home: ScoringBreakUiSandbox(initialPreset: preset),
        ),
      );
      await tester.pump();
    } finally {
      FlutterError.onError = prevOnError;
      await tester.binding.setSurfaceSize(null);
    }
    return errors;
  }

  testWidgets('Probe Scoring Screen across presets, widths, scale, dark, RTL', (
    tester,
  ) async {
    final matrix = <({
      String label,
      ScoringBreakPreset preset,
      Size size,
      double scale,
      Brightness brightness,
      TextDirection dir,
    })>[
      (
        label: 'demo @ 390px',
        preset: ScoringBreakPreset.demo,
        size: const Size(390, 844),
        scale: 1.0,
        brightness: Brightness.light,
        dir: TextDirection.ltr,
      ),
      (
        label: 'worstCase @ 390px',
        preset: ScoringBreakPreset.worstCase,
        size: const Size(390, 844),
        scale: 1.0,
        brightness: Brightness.light,
        dir: TextDirection.ltr,
      ),
      (
        label: 'worstCase @ 320px',
        preset: ScoringBreakPreset.worstCase,
        size: const Size(320, 568),
        scale: 1.0,
        brightness: Brightness.light,
        dir: TextDirection.ltr,
      ),
      (
        label: 'worstCase @ 390px 200% scale',
        preset: ScoringBreakPreset.worstCase,
        size: const Size(390, 844),
        scale: 2.0,
        brightness: Brightness.light,
        dir: TextDirection.ltr,
      ),
      (
        label: 'worstCase @ 390px dark + RTL',
        preset: ScoringBreakPreset.worstCase,
        size: const Size(390, 844),
        scale: 1.0,
        brightness: Brightness.dark,
        dir: TextDirection.rtl,
      ),
      (
        label: 'empty @ 320px',
        preset: ScoringBreakPreset.empty,
        size: const Size(320, 568),
        scale: 1.0,
        brightness: Brightness.light,
        dir: TextDirection.ltr,
      ),
      (
        label: 'inningsBreak @ 320px',
        preset: ScoringBreakPreset.inningsBreak,
        size: const Size(320, 568),
        scale: 1.0,
        brightness: Brightness.light,
        dir: TextDirection.ltr,
      ),
      (
        label: 'inningsBreak @ 390px 200% scale',
        preset: ScoringBreakPreset.inningsBreak,
        size: const Size(390, 844),
        scale: 2.0,
        brightness: Brightness.light,
        dir: TextDirection.ltr,
      ),
      (
        label: 'completed @ 320px',
        preset: ScoringBreakPreset.completed,
        size: const Size(320, 568),
        scale: 1.0,
        brightness: Brightness.light,
        dir: TextDirection.ltr,
      ),
      (
        label: 'completed @ 390px 200% scale',
        preset: ScoringBreakPreset.completed,
        size: const Size(390, 844),
        scale: 2.0,
        brightness: Brightness.light,
        dir: TextDirection.ltr,
      ),
      (
        label: 'worstCase @ 320px 200% scale',
        preset: ScoringBreakPreset.worstCase,
        size: const Size(320, 568),
        scale: 2.0,
        brightness: Brightness.light,
        dir: TextDirection.ltr,
      ),
      (
        label: 'completed @ 320px 200% scale',
        preset: ScoringBreakPreset.completed,
        size: const Size(320, 568),
        scale: 2.0,
        brightness: Brightness.light,
        dir: TextDirection.ltr,
      ),
    ];

    for (final c in matrix) {
      final errs = await probePreset(
        tester,
        preset: c.preset,
        size: c.size,
        textScale: c.scale,
        brightness: c.brightness,
        textDirection: c.dir,
      );
      expect(
        errs,
        isEmpty,
        reason: 'Layout/rendering errors in [${c.label}]:\n${errs.join('\n')}',
      );
    }

    // Verify grapheme-safe initials (emoji-first, emoji-only, suffixes)
    expect(CreaseTeamBadge.safeMonogram('🏏 Lahore'), 'LA');
    expect(CreaseTeamBadge.safeMonogram('🦊 Fox'), 'FO');
    expect(CreaseTeamBadge.safeMonogram('🏏'), '🏏');
    expect(
      CreaseTeamBadge.safeMonogram('Christopher Alexander Montgomery III'),
      'CA',
    );
    expect(CreaseTeamBadge.safeMonogram('J'), 'J');
    expect(CreaseTeamBadge.safeMonogram('   '), '?');

    await tester.pumpWidget(
      MaterialApp(
        theme: CreaseTheme.light(),
        home: const Scaffold(
          body: Row(
            children: [
              CreaseTeamBadge(name: '🏏 Lahore', size: 32),
              CreasePlayerAvatar(name: '🦊 Fox', size: 32),
              CreaseTeamBadge(name: '🏏', size: 32),
            ],
          ),
        ),
      ),
    );
    expect(find.text('LA'), findsOneWidget);
    expect(find.text('FO'), findsOneWidget);
    expect(find.text('🏏'), findsOneWidget);
  });
}
