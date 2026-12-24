import 'package:crease/domain/user_profile.dart';
import 'package:crease/features/home/dev/home_break_ui_sandbox.dart';
import 'package:crease/theme/crease_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Future<List<String>> probePreset(
    WidgetTester tester, {
    required HomeBreakPreset preset,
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
          home: HomeBreakUiSandbox(
            key: ValueKey('$preset-$size-$textScale-$brightness-$textDirection'),
            initialPreset: preset,
          ),
        ),
      );
      await tester.pump();
      // Scroll down to materialize all cards in the CustomScrollView
      final scrollable = find.byType(Scrollable);
      if (scrollable.evaluate().isNotEmpty) {
        await tester.drag(scrollable.first, const Offset(0, -600));
        await tester.pump();
      }
    } finally {
      FlutterError.onError = prevOnError;
      await tester.binding.setSurfaceSize(null);
    }
    return errors;
  }

  testWidgets('Probe HomeScreen across presets, widths, scale, dark, RTL', (
    tester,
  ) async {
    final configs = <({
      String label,
      HomeBreakPreset preset,
      Size size,
      double scale,
      Brightness brightness,
      TextDirection dir,
    })>[
      (
        label: 'demo @ 390px',
        preset: HomeBreakPreset.demo,
        size: const Size(390, 844),
        scale: 1.0,
        brightness: Brightness.light,
        dir: TextDirection.ltr,
      ),
      (
        label: 'worstCase @ 390px',
        preset: HomeBreakPreset.worstCase,
        size: const Size(390, 844),
        scale: 1.0,
        brightness: Brightness.light,
        dir: TextDirection.ltr,
      ),
      (
        label: 'worstCase @ 320px',
        preset: HomeBreakPreset.worstCase,
        size: const Size(320, 568),
        scale: 1.0,
        brightness: Brightness.light,
        dir: TextDirection.ltr,
      ),
      (
        label: 'worstCase @ 390px 200% scale',
        preset: HomeBreakPreset.worstCase,
        size: const Size(390, 844),
        scale: 2.0,
        brightness: Brightness.light,
        dir: TextDirection.ltr,
      ),
      (
        label: 'worstCase @ 320px 200% scale',
        preset: HomeBreakPreset.worstCase,
        size: const Size(320, 568),
        scale: 2.0,
        brightness: Brightness.light,
        dir: TextDirection.ltr,
      ),
      (
        label: 'worstCase @ 390px dark + RTL',
        preset: HomeBreakPreset.worstCase,
        size: const Size(390, 844),
        scale: 1.0,
        brightness: Brightness.dark,
        dir: TextDirection.rtl,
      ),
      (
        label: 'empty @ 320px',
        preset: HomeBreakPreset.empty,
        size: const Size(320, 568),
        scale: 1.0,
        brightness: Brightness.light,
        dir: TextDirection.ltr,
      ),
      (
        label: 'tournaments @ 320px 200% scale',
        preset: HomeBreakPreset.tournaments,
        size: const Size(320, 568),
        scale: 2.0,
        brightness: Brightness.light,
        dir: TextDirection.ltr,
      ),
    ];

    for (final c in configs) {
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

    // Verify grapheme-safe UserProfile.initials
    expect(const UserProfile(displayName: '🦊 Fox').initials, 'F');
    expect(
      const UserProfile(displayName: '🦊 Aleksandra Wiśniewska-Kowalczyk')
          .initials,
      'AW',
    );
    expect(
      const UserProfile(displayName: 'Christopher Alexander Montgomery III')
          .initials,
      'CM',
    );
    expect(const UserProfile(displayName: '🏏').initials, '🏏');
    expect(const UserProfile(displayName: '   ').initials, '');
  });
}
