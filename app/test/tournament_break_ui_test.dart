import 'package:crease/features/tournaments/dev/tournament_break_ui_sandbox.dart';
import 'package:crease/theme/crease_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Future<List<String>> probeTab(
    WidgetTester tester, {
    required TournamentBreakPreset preset,
    required int tabIndex,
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
          home: TournamentBreakUiSandbox(
            key: ValueKey(
              '$preset-$tabIndex-$size-$textScale-$brightness-$textDirection',
            ),
            initialPreset: preset,
            initialTab: tabIndex,
          ),
        ),
      );
      await tester.pump();
      // Scroll list to materialize lower cards (knockout banners, rounds, teams)
      final listFinder = find.byType(ListView);
      if (listFinder.evaluate().isNotEmpty) {
        await tester.drag(listFinder.first, const Offset(0, -500));
        await tester.pump();
      }
    } finally {
      FlutterError.onError = prevOnError;
      await tester.binding.setSurfaceSize(null);
    }
    return errors;
  }

  testWidgets(
    'Probe TournamentDetailScreen across all 3 tabs, presets, widths, scale, dark, RTL',
    (tester) async {
      const tabNames = ['Standings', 'Fixtures', 'Teams'];
      final configs = <({
        String label,
        TournamentBreakPreset preset,
        Size size,
        double scale,
        Brightness brightness,
        TextDirection dir,
      })>[
        (
          label: 'demo @ 390px',
          preset: TournamentBreakPreset.demo,
          size: const Size(390, 844),
          scale: 1.0,
          brightness: Brightness.light,
          dir: TextDirection.ltr,
        ),
        (
          label: 'worstCase @ 390px',
          preset: TournamentBreakPreset.worstCase,
          size: const Size(390, 844),
          scale: 1.0,
          brightness: Brightness.light,
          dir: TextDirection.ltr,
        ),
        (
          label: 'worstCase @ 320px',
          preset: TournamentBreakPreset.worstCase,
          size: const Size(320, 568),
          scale: 1.0,
          brightness: Brightness.light,
          dir: TextDirection.ltr,
        ),
        (
          label: 'worstCase @ 390px 200% scale',
          preset: TournamentBreakPreset.worstCase,
          size: const Size(390, 844),
          scale: 2.0,
          brightness: Brightness.light,
          dir: TextDirection.ltr,
        ),
        (
          label: 'worstCase @ 320px 200% scale',
          preset: TournamentBreakPreset.worstCase,
          size: const Size(320, 568),
          scale: 2.0,
          brightness: Brightness.light,
          dir: TextDirection.ltr,
        ),
        (
          label: 'worstCase @ 390px dark + RTL',
          preset: TournamentBreakPreset.worstCase,
          size: const Size(390, 844),
          scale: 1.0,
          brightness: Brightness.dark,
          dir: TextDirection.rtl,
        ),
        (
          label: 'empty @ 320px',
          preset: TournamentBreakPreset.empty,
          size: const Size(320, 568),
          scale: 1.0,
          brightness: Brightness.light,
          dir: TextDirection.ltr,
        ),
        (
          label: 'singleTeam @ 320px',
          preset: TournamentBreakPreset.singleTeam,
          size: const Size(320, 568),
          scale: 1.0,
          brightness: Brightness.light,
          dir: TextDirection.ltr,
        ),
      ];

      for (var t = 0; t < tabNames.length; t++) {
        for (final c in configs) {
          final errs = await probeTab(
            tester,
            preset: c.preset,
            tabIndex: t,
            size: c.size,
            textScale: c.scale,
            brightness: c.brightness,
            textDirection: c.dir,
          );
          expect(
            errs,
            isEmpty,
            reason:
                'Layout/rendering errors in [${tabNames[t]} | ${c.label}]:\n${errs.join('\n')}',
          );
        }
      }
    },
  );
}
