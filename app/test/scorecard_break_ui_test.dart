import 'package:crease/features/scorecard/dev/scorecard_break_ui_sandbox.dart';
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
    required ScorecardBreakPreset preset,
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
          home: ScorecardBreakUiSandbox(
            key: ValueKey('$preset-$tabIndex-$size-$textScale-$brightness-$textDirection'),
            initialPreset: preset,
            initialTab: tabIndex,
          ),
        ),
      );
      await tester.pump();
    } finally {
      FlutterError.onError = prevOnError;
      await tester.binding.setSurfaceSize(null);
    }
    return errors;
  }

  testWidgets('Probe ScorecardScreen across all 4 tabs, presets, widths, scale, dark, RTL', (
    tester,
  ) async {
    const tabNames = ['Overview', 'Scorecard', 'Charts', 'Overs'];
    final configs = <({
      String label,
      ScorecardBreakPreset preset,
      Size size,
      double scale,
      Brightness brightness,
      TextDirection dir,
    })>[
      (
        label: 'demo @ 390px',
        preset: ScorecardBreakPreset.demo,
        size: const Size(390, 844),
        scale: 1.0,
        brightness: Brightness.light,
        dir: TextDirection.ltr,
      ),
      (
        label: 'worstCase @ 390px',
        preset: ScorecardBreakPreset.worstCase,
        size: const Size(390, 844),
        scale: 1.0,
        brightness: Brightness.light,
        dir: TextDirection.ltr,
      ),
      (
        label: 'worstCase @ 320px',
        preset: ScorecardBreakPreset.worstCase,
        size: const Size(320, 568),
        scale: 1.0,
        brightness: Brightness.light,
        dir: TextDirection.ltr,
      ),
      (
        label: 'worstCase @ 390px 200% scale',
        preset: ScorecardBreakPreset.worstCase,
        size: const Size(390, 844),
        scale: 2.0,
        brightness: Brightness.light,
        dir: TextDirection.ltr,
      ),
      (
        label: 'worstCase @ 320px 200% scale',
        preset: ScorecardBreakPreset.worstCase,
        size: const Size(320, 568),
        scale: 2.0,
        brightness: Brightness.light,
        dir: TextDirection.ltr,
      ),
      (
        label: 'worstCase @ 390px dark + RTL',
        preset: ScorecardBreakPreset.worstCase,
        size: const Size(390, 844),
        scale: 1.0,
        brightness: Brightness.dark,
        dir: TextDirection.rtl,
      ),
      (
        label: 'empty @ 320px',
        preset: ScorecardBreakPreset.empty,
        size: const Size(320, 568),
        scale: 1.0,
        brightness: Brightness.light,
        dir: TextDirection.ltr,
      ),
      (
        label: 'completed @ 320px 200% scale',
        preset: ScorecardBreakPreset.completed,
        size: const Size(320, 568),
        scale: 2.0,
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
  });
}
