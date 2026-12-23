import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Strict corner-radius scale locked across Crease so surfaces feel coherent.
class CreaseRadius {
  CreaseRadius._();

  static const double badge = 8;
  static const double control = 12;
  static const double card = 16;
  static const double sheet = 24;
  static const double pill = 999;
}

/// Architectural outdoor-legible palette for Crease.
/// Light mode uses crisp cool-stone canvas + pure white surfaces for bright
/// daylight contrast; dark mode uses true obsidian surfaces for night matches.
class CreaseColors {
  CreaseColors._();

  // Light palette (high-contrast daylight scheme)
  static const Color groundLight = Color(0xFFF4F6F7);
  static const Color sageWashTop = Color(0xFFF4F6F7);
  static const Color surfaceGlassLight = Color(0xFFFFFFFF);
  static const Color surfaceSheetLight = Color(0xFFFFFFFF);
  static const Color surfaceKeyLight = Color(0xFFF6F8F9);
  static const Color inkPrimaryLight = Color(0xFF101315);
  static const Color inkSecondaryLight = Color(0xFF5D666E);
  static const Color hairlineLight = Color(0xFFE2E6E9);
  static const Color hairlineSubtleLight = Color(0xFFECEFF2);
  static const Color pillMutedBgLight = Color(0xFFEBEEF0);

  // Dark palette (crisp night-match obsidian scheme with distinct OLED tiers)
  static const Color groundDark = Color(0xFF0B0D0F);
  static const Color sageWashTopDark = Color(0xFF0B0D0F);
  static const Color surfaceGlassDark = Color(0xFF15191D);
  static const Color surfaceSheetDark = Color(0xFF15191D);
  static const Color surfaceKeyDark = Color(0xFF1E2328);
  static const Color inkPrimaryDark = Color(0xFFF4F6F8);
  static const Color inkSecondaryDark = Color(0xFF939DA6);
  static const Color hairlineDark = Color(0xFF282F36);
  static const Color hairlineSubtleDark = Color(0xFF1E242A);
  static const Color pillMutedBgDark = Color(0xFF20262C);

  // Semantic accents (strictly reserved)
  static const Color pitchGreen = Color(0xFF0B7A4B);
  static const Color pitchGreenDark = Color(0xFF19A96B);
  static const Color onPitchGreenLight = Color(0xFFFFFFFF);
  static const Color onPitchGreenDark = Color(0xFF07120D);
  static const Color pitchGreenSoftLight = Color(0xFFE6F4ED);
  static const Color pitchGreenSoftDark = Color(0xFF132D22);

  static const Color wicketRed = Color(0xFFC22B3B);
  static const Color wicketRedDark = Color(0xFFEC5463);
  static const Color onWicketRedLight = Color(0xFFFFFFFF);
  static const Color onWicketRedDark = Color(0xFF1A0709);
  static const Color wicketRedSoftLight = Color(0xFFFDF0F1);
  static const Color wicketRedSoftDark = Color(0xFF34181C);

  // Secondary chart ink (harmonized steel slate for multi-innings comparison)
  static const Color chartSecondaryLight = Color(0xFF3A5A78);
  static const Color chartSecondaryDark = Color(0xFF6B9AC4);

  // Tier 1: Broadcast Hero Surface
  // Light mode uses a crisp daylight pitch-mint tint with emerald border;
  // dark mode uses an elevated obsidian broadcast anchor.
  static const Color heroSurfaceLight = Color(0xFFF1F8F4);
  static const Color heroSurfaceDark = Color(0xFF1D252C);
  static const Color heroSurfaceElevatedLight = Color(0xFFE3F1E9);
  static const Color heroSurfaceElevatedDark = Color(0xFF27323B);
  static const Color heroInkPrimaryLight = Color(0xFF0D1612);
  static const Color heroInkPrimaryDark = Color(0xFFF6F8FA);
  static const Color heroInkSecondaryLight = Color(0xFF4B5E55);
  static const Color heroInkSecondaryDark = Color(0xFFA6B1BB);
  static const Color heroHairlineLight = Color(0xFFC5E2D3);
  static const Color heroHairlineDark = Color(0xFF33414C);
  static const Color heroAccentGreenLight = Color(0xFF0B7A4B);
  static const Color heroAccentGreenDark = Color(0xFF20C27C);

  // Tier 3: Recessed Metric Tray
  static const Color surfaceRecessedLight = Color(0xFFEDF1F3);
  static const Color surfaceRecessedDark = Color(0xFF111518);

  // Semantic Milestone Gold (strictly reserved for MVP, 50/100 milestones & champions)
  static const Color milestoneGoldLight = Color(0xFF8A5D0A);
  static const Color milestoneGoldDark = Color(0xFFE5BA5C);
  static const Color milestoneGoldSoftLight = Color(0xFFF9F2E2);
  static const Color milestoneGoldSoftDark = Color(0xFF2E2616);
  static const Color onMilestoneGoldLight = Color(0xFFFFFFFF);
  static const Color onMilestoneGoldDark = Color(0xFF1A1405);
}

class CreaseThemeExtension extends ThemeExtension<CreaseThemeExtension> {
  const CreaseThemeExtension({
    required this.ground,
    required this.sageWashTop,
    required this.surfaceGlass,
    required this.surfaceSheet,
    required this.surfaceKey,
    required this.surfaceRecessed,
    required this.heroSurface,
    required this.heroSurfaceElevated,
    required this.heroInkPrimary,
    required this.heroInkSecondary,
    required this.heroHairline,
    required this.heroAccentGreen,
    required this.inkPrimary,
    required this.inkSecondary,
    required this.hairline,
    required this.hairlineSubtle,
    required this.pillMutedBg,
    required this.pitchGreen,
    required this.onPitchGreen,
    required this.pitchGreenSoft,
    required this.wicketRed,
    required this.onWicketRed,
    required this.wicketRedSoft,
    required this.milestoneGold,
    required this.milestoneGoldSoft,
    required this.onMilestoneGold,
    required this.chartSecondary,
  });

  final Color ground;
  final Color sageWashTop;
  final Color surfaceGlass;
  final Color surfaceSheet;
  final Color surfaceKey;
  final Color surfaceRecessed;
  final Color heroSurface;
  final Color heroSurfaceElevated;
  final Color heroInkPrimary;
  final Color heroInkSecondary;
  final Color heroHairline;
  final Color heroAccentGreen;
  final Color inkPrimary;
  final Color inkSecondary;
  final Color hairline;
  final Color hairlineSubtle;
  final Color pillMutedBg;
  final Color pitchGreen;
  final Color onPitchGreen;
  final Color pitchGreenSoft;
  final Color wicketRed;
  final Color onWicketRed;
  final Color wicketRedSoft;
  final Color milestoneGold;
  final Color milestoneGoldSoft;
  final Color onMilestoneGold;
  final Color chartSecondary;

  static const CreaseThemeExtension light = CreaseThemeExtension(
    ground: CreaseColors.groundLight,
    sageWashTop: CreaseColors.sageWashTop,
    surfaceGlass: CreaseColors.surfaceGlassLight,
    surfaceSheet: CreaseColors.surfaceSheetLight,
    surfaceKey: CreaseColors.surfaceKeyLight,
    surfaceRecessed: CreaseColors.surfaceRecessedLight,
    heroSurface: CreaseColors.heroSurfaceLight,
    heroSurfaceElevated: CreaseColors.heroSurfaceElevatedLight,
    heroInkPrimary: CreaseColors.heroInkPrimaryLight,
    heroInkSecondary: CreaseColors.heroInkSecondaryLight,
    heroHairline: CreaseColors.heroHairlineLight,
    heroAccentGreen: CreaseColors.heroAccentGreenLight,
    inkPrimary: CreaseColors.inkPrimaryLight,
    inkSecondary: CreaseColors.inkSecondaryLight,
    hairline: CreaseColors.hairlineLight,
    hairlineSubtle: CreaseColors.hairlineSubtleLight,
    pillMutedBg: CreaseColors.pillMutedBgLight,
    pitchGreen: CreaseColors.pitchGreen,
    onPitchGreen: CreaseColors.onPitchGreenLight,
    pitchGreenSoft: CreaseColors.pitchGreenSoftLight,
    wicketRed: CreaseColors.wicketRed,
    onWicketRed: CreaseColors.onWicketRedLight,
    wicketRedSoft: CreaseColors.wicketRedSoftLight,
    milestoneGold: CreaseColors.milestoneGoldLight,
    milestoneGoldSoft: CreaseColors.milestoneGoldSoftLight,
    onMilestoneGold: CreaseColors.onMilestoneGoldLight,
    chartSecondary: CreaseColors.chartSecondaryLight,
  );

  static const CreaseThemeExtension dark = CreaseThemeExtension(
    ground: CreaseColors.groundDark,
    sageWashTop: CreaseColors.sageWashTopDark,
    surfaceGlass: CreaseColors.surfaceGlassDark,
    surfaceSheet: CreaseColors.surfaceSheetDark,
    surfaceKey: CreaseColors.surfaceKeyDark,
    surfaceRecessed: CreaseColors.surfaceRecessedDark,
    heroSurface: CreaseColors.heroSurfaceDark,
    heroSurfaceElevated: CreaseColors.heroSurfaceElevatedDark,
    heroInkPrimary: CreaseColors.heroInkPrimaryDark,
    heroInkSecondary: CreaseColors.heroInkSecondaryDark,
    heroHairline: CreaseColors.heroHairlineDark,
    heroAccentGreen: CreaseColors.heroAccentGreenDark,
    inkPrimary: CreaseColors.inkPrimaryDark,
    inkSecondary: CreaseColors.inkSecondaryDark,
    hairline: CreaseColors.hairlineDark,
    hairlineSubtle: CreaseColors.hairlineSubtleDark,
    pillMutedBg: CreaseColors.pillMutedBgDark,
    pitchGreen: CreaseColors.pitchGreenDark,
    onPitchGreen: CreaseColors.onPitchGreenDark,
    pitchGreenSoft: CreaseColors.pitchGreenSoftDark,
    wicketRed: CreaseColors.wicketRedDark,
    onWicketRed: CreaseColors.onWicketRedDark,
    wicketRedSoft: CreaseColors.wicketRedSoftDark,
    milestoneGold: CreaseColors.milestoneGoldDark,
    milestoneGoldSoft: CreaseColors.milestoneGoldSoftDark,
    onMilestoneGold: CreaseColors.onMilestoneGoldDark,
    chartSecondary: CreaseColors.chartSecondaryDark,
  );

  @override
  CreaseThemeExtension copyWith({
    Color? ground,
    Color? sageWashTop,
    Color? surfaceGlass,
    Color? surfaceSheet,
    Color? surfaceKey,
    Color? surfaceRecessed,
    Color? heroSurface,
    Color? heroSurfaceElevated,
    Color? heroInkPrimary,
    Color? heroInkSecondary,
    Color? heroHairline,
    Color? heroAccentGreen,
    Color? inkPrimary,
    Color? inkSecondary,
    Color? hairline,
    Color? hairlineSubtle,
    Color? pillMutedBg,
    Color? pitchGreen,
    Color? onPitchGreen,
    Color? pitchGreenSoft,
    Color? wicketRed,
    Color? onWicketRed,
    Color? wicketRedSoft,
    Color? milestoneGold,
    Color? milestoneGoldSoft,
    Color? onMilestoneGold,
    Color? chartSecondary,
  }) {
    return CreaseThemeExtension(
      ground: ground ?? this.ground,
      sageWashTop: sageWashTop ?? this.sageWashTop,
      surfaceGlass: surfaceGlass ?? this.surfaceGlass,
      surfaceSheet: surfaceSheet ?? this.surfaceSheet,
      surfaceKey: surfaceKey ?? this.surfaceKey,
      surfaceRecessed: surfaceRecessed ?? this.surfaceRecessed,
      heroSurface: heroSurface ?? this.heroSurface,
      heroSurfaceElevated: heroSurfaceElevated ?? this.heroSurfaceElevated,
      heroInkPrimary: heroInkPrimary ?? this.heroInkPrimary,
      heroInkSecondary: heroInkSecondary ?? this.heroInkSecondary,
      heroHairline: heroHairline ?? this.heroHairline,
      heroAccentGreen: heroAccentGreen ?? this.heroAccentGreen,
      inkPrimary: inkPrimary ?? this.inkPrimary,
      inkSecondary: inkSecondary ?? this.inkSecondary,
      hairline: hairline ?? this.hairline,
      hairlineSubtle: hairlineSubtle ?? this.hairlineSubtle,
      pillMutedBg: pillMutedBg ?? this.pillMutedBg,
      pitchGreen: pitchGreen ?? this.pitchGreen,
      onPitchGreen: onPitchGreen ?? this.onPitchGreen,
      pitchGreenSoft: pitchGreenSoft ?? this.pitchGreenSoft,
      wicketRed: wicketRed ?? this.wicketRed,
      onWicketRed: onWicketRed ?? this.onWicketRed,
      wicketRedSoft: wicketRedSoft ?? this.wicketRedSoft,
      milestoneGold: milestoneGold ?? this.milestoneGold,
      milestoneGoldSoft: milestoneGoldSoft ?? this.milestoneGoldSoft,
      onMilestoneGold: onMilestoneGold ?? this.onMilestoneGold,
      chartSecondary: chartSecondary ?? this.chartSecondary,
    );
  }

  @override
  CreaseThemeExtension lerp(ThemeExtension<CreaseThemeExtension>? other, double t) {
    if (other is! CreaseThemeExtension) return this;
    return CreaseThemeExtension(
      ground: Color.lerp(ground, other.ground, t)!,
      sageWashTop: Color.lerp(sageWashTop, other.sageWashTop, t)!,
      surfaceGlass: Color.lerp(surfaceGlass, other.surfaceGlass, t)!,
      surfaceSheet: Color.lerp(surfaceSheet, other.surfaceSheet, t)!,
      surfaceKey: Color.lerp(surfaceKey, other.surfaceKey, t)!,
      surfaceRecessed: Color.lerp(surfaceRecessed, other.surfaceRecessed, t)!,
      heroSurface: Color.lerp(heroSurface, other.heroSurface, t)!,
      heroSurfaceElevated:
          Color.lerp(heroSurfaceElevated, other.heroSurfaceElevated, t)!,
      heroInkPrimary: Color.lerp(heroInkPrimary, other.heroInkPrimary, t)!,
      heroInkSecondary:
          Color.lerp(heroInkSecondary, other.heroInkSecondary, t)!,
      heroHairline: Color.lerp(heroHairline, other.heroHairline, t)!,
      heroAccentGreen: Color.lerp(heroAccentGreen, other.heroAccentGreen, t)!,
      inkPrimary: Color.lerp(inkPrimary, other.inkPrimary, t)!,
      inkSecondary: Color.lerp(inkSecondary, other.inkSecondary, t)!,
      hairline: Color.lerp(hairline, other.hairline, t)!,
      hairlineSubtle: Color.lerp(hairlineSubtle, other.hairlineSubtle, t)!,
      pillMutedBg: Color.lerp(pillMutedBg, other.pillMutedBg, t)!,
      pitchGreen: Color.lerp(pitchGreen, other.pitchGreen, t)!,
      onPitchGreen: Color.lerp(onPitchGreen, other.onPitchGreen, t)!,
      pitchGreenSoft: Color.lerp(pitchGreenSoft, other.pitchGreenSoft, t)!,
      wicketRed: Color.lerp(wicketRed, other.wicketRed, t)!,
      onWicketRed: Color.lerp(onWicketRed, other.onWicketRed, t)!,
      wicketRedSoft: Color.lerp(wicketRedSoft, other.wicketRedSoft, t)!,
      milestoneGold: Color.lerp(milestoneGold, other.milestoneGold, t)!,
      milestoneGoldSoft:
          Color.lerp(milestoneGoldSoft, other.milestoneGoldSoft, t)!,
      onMilestoneGold: Color.lerp(onMilestoneGold, other.onMilestoneGold, t)!,
      chartSecondary: Color.lerp(chartSecondary, other.chartSecondary, t)!,
    );
  }
}

extension CreaseThemeContext on BuildContext {
  CreaseThemeExtension get crease =>
      Theme.of(this).extension<CreaseThemeExtension>() ??
      CreaseThemeExtension.light;
}

/// Shared athletic numeric style using Barlow + tabular figures for scores,
/// keypad digits, overs, and match figures, with automatic size-specific
/// optical tracking and leading when not explicitly overridden.
TextStyle creaseNumeralStyle({
  required double fontSize,
  FontWeight fontWeight = FontWeight.w700,
  Color? color,
  double? letterSpacing,
  double? height,
}) {
  final opticalTracking = letterSpacing ??
      (fontSize >= 36
          ? -1.2
          : fontSize >= 24
              ? -0.5
              : fontSize >= 18
                  ? -0.25
                  : fontSize <= 12
                      ? 0.1
                      : 0.0);
  final opticalHeight = height ??
      (fontSize >= 36
          ? 1.0
          : fontSize >= 22
              ? 1.12
              : null);
  return GoogleFonts.barlow(
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
    letterSpacing: opticalTracking,
    height: opticalHeight,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}

class CreaseTheme {
  CreaseTheme._();

  static TextTheme _buildTextTheme(Color primary, Color secondary) {
    final base = GoogleFonts.plusJakartaSansTextTheme().apply(
      bodyColor: primary,
      displayColor: primary,
    );
    return base.copyWith(
      displayLarge: GoogleFonts.barlow(
        fontSize: 64,
        fontWeight: FontWeight.w700,
        letterSpacing: -1.8,
        height: 0.96,
        color: primary,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      displayMedium: GoogleFonts.barlow(
        fontSize: 40,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.8,
        height: 1.04,
        color: primary,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      displaySmall: GoogleFonts.barlow(
        fontSize: 30,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        height: 1.08,
        color: primary,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      headlineLarge: GoogleFonts.plusJakartaSans(
        fontSize: 26,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        height: 1.14,
        color: primary,
      ),
      headlineMedium: GoogleFonts.plusJakartaSans(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        height: 1.18,
        color: primary,
      ),
      headlineSmall: GoogleFonts.barlow(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        height: 1.16,
        color: primary,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      titleLarge: GoogleFonts.plusJakartaSans(
        fontSize: 19,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        height: 1.22,
        color: primary,
      ),
      titleMedium: GoogleFonts.plusJakartaSans(
        fontSize: 15.5,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.15,
        height: 1.28,
        color: primary,
      ),
      titleSmall: GoogleFonts.plusJakartaSans(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.0,
        height: 1.32,
        color: primary,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      bodyLarge: GoogleFonts.plusJakartaSans(
        fontSize: 15,
        fontWeight: FontWeight.w500,
        height: 1.42,
        color: primary,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      bodyMedium: GoogleFonts.plusJakartaSans(
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
        height: 1.42,
        color: secondary,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      bodySmall: GoogleFonts.plusJakartaSans(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.1,
        height: 1.44,
        color: secondary,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      labelLarge: GoogleFonts.plusJakartaSans(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.0,
        height: 1.25,
        color: primary,
      ),
      labelMedium: GoogleFonts.plusJakartaSans(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
        height: 1.3,
        color: secondary,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      labelSmall: GoogleFonts.plusJakartaSans(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.15,
        height: 1.3,
        color: secondary,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }

  static InputDecorationTheme _inputTheme(CreaseThemeExtension ext) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(CreaseRadius.control),
      borderSide: BorderSide(color: ext.hairline, width: 1),
    );
    return InputDecorationTheme(
      filled: true,
      fillColor: ext.surfaceKey,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: border,
      enabledBorder: border,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(CreaseRadius.control),
        borderSide: BorderSide(color: ext.pitchGreen, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(CreaseRadius.control),
        borderSide: BorderSide(color: ext.wicketRed, width: 1.2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(CreaseRadius.control),
        borderSide: BorderSide(color: ext.wicketRed, width: 1.5),
      ),
      labelStyle: GoogleFonts.plusJakartaSans(
        color: ext.inkSecondary,
        fontSize: 13.5,
        fontWeight: FontWeight.w500,
      ),
      hintStyle: GoogleFonts.plusJakartaSans(
        color: ext.inkSecondary,
        fontSize: 14,
      ),
    );
  }

  static ThemeData _buildTheme({
    required Brightness brightness,
    required ColorScheme scheme,
    required CreaseThemeExtension ext,
  }) {
    final isDark = brightness == Brightness.dark;
    final textTheme = _buildTextTheme(ext.inkPrimary, ext.inkSecondary);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: ext.ground,
      textTheme: textTheme,
      extensions: [ext],
      splashFactory: InkSparkle.splashFactory,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
        foregroundColor: ext.inkPrimary,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
          statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness:
              isDark ? Brightness.light : Brightness.dark,
        ),
      ),
      inputDecorationTheme: _inputTheme(ext),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: ext.pitchGreen,
          foregroundColor: ext.onPitchGreen,
          elevation: 0,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          textStyle: GoogleFonts.plusJakartaSans(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(CreaseRadius.control),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ext.inkPrimary,
          side: BorderSide(color: ext.hairline, width: 1),
          backgroundColor: ext.surfaceGlass,
          minimumSize: const Size(0, 46),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          textStyle: GoogleFonts.plusJakartaSans(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(CreaseRadius.control),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: ext.pitchGreen,
          textStyle: GoogleFonts.plusJakartaSans(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(CreaseRadius.badge),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: ext.surfaceKey,
        selectedColor: ext.pitchGreen,
        disabledColor: ext.pillMutedBg,
        side: BorderSide(color: ext.hairline, width: 1),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CreaseRadius.badge + 2),
        ),
        labelStyle: GoogleFonts.plusJakartaSans(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: ext.inkPrimary,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        showCheckmark: false,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: ext.surfaceSheet,
        surfaceTintColor: Colors.transparent,
        barrierColor: Colors.black.withValues(alpha: isDark ? 0.68 : 0.38),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: ext.hairline, width: 1),
        ),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: ext.surfaceSheet,
        surfaceTintColor: Colors.transparent,
        elevation: 3,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CreaseRadius.control + 2),
          side: BorderSide(color: ext.hairline, width: 1),
        ),
        textStyle: textTheme.bodyLarge,
      ),
      dividerTheme: DividerThemeData(
        color: ext.hairlineSubtle,
        thickness: 1,
        space: 1,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: Colors.black.withValues(alpha: isDark ? 0.68 : 0.38),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: 6,
        backgroundColor: isDark
            ? CreaseColors.heroSurfaceDark
            : CreaseColors.inkPrimaryLight,
        actionTextColor: CreaseColors.heroAccentGreenDark,
        insetPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        contentTextStyle: GoogleFonts.plusJakartaSans(
          color: CreaseColors.heroInkPrimaryDark,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
        shape: StadiumBorder(
          side: BorderSide(
            color: Colors.white.withValues(alpha: isDark ? 0.12 : 0.08),
          ),
        ),
      ),
    );
  }

  static ThemeData light() {
    const scheme = ColorScheme.light(
      primary: CreaseColors.pitchGreen,
      onPrimary: Colors.white,
      secondary: CreaseColors.pitchGreen,
      onSecondary: Colors.white,
      error: CreaseColors.wicketRed,
      onError: Colors.white,
      surface: CreaseColors.groundLight,
      onSurface: CreaseColors.inkPrimaryLight,
      outline: CreaseColors.hairlineLight,
    );
    return _buildTheme(
      brightness: Brightness.light,
      scheme: scheme,
      ext: CreaseThemeExtension.light,
    );
  }

  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: CreaseColors.pitchGreenDark,
      onPrimary: CreaseColors.onPitchGreenDark,
      secondary: CreaseColors.pitchGreenDark,
      onSecondary: CreaseColors.onPitchGreenDark,
      error: CreaseColors.wicketRedDark,
      onError: CreaseColors.onWicketRedDark,
      surface: CreaseColors.groundDark,
      onSurface: CreaseColors.inkPrimaryDark,
      outline: CreaseColors.hairlineDark,
    );
    return _buildTheme(
      brightness: Brightness.dark,
      scheme: scheme,
      ext: CreaseThemeExtension.dark,
    );
  }

  /// High-contrast daylight theme honoring Android/iOS "High contrast" settings.
  static ThemeData highContrastLight() {
    final ext = CreaseThemeExtension.light.copyWith(
      inkPrimary: const Color(0xFF000000),
      inkSecondary: const Color(0xFF333B42),
      hairline: const Color(0xFF7B858E),
      hairlineSubtle: const Color(0xFF9EA7B0),
      heroHairline: const Color(0xFF0B7A4B),
    );
    const scheme = ColorScheme.highContrastLight(
      primary: CreaseColors.pitchGreen,
      onPrimary: Colors.white,
      secondary: CreaseColors.pitchGreen,
      onSecondary: Colors.white,
      error: CreaseColors.wicketRed,
      onError: Colors.white,
      surface: CreaseColors.groundLight,
      onSurface: Color(0xFF000000),
      outline: Color(0xFF7B858E),
    );
    return _buildTheme(
      brightness: Brightness.light,
      scheme: scheme,
      ext: ext,
    );
  }

  /// High-contrast night theme honoring Android/iOS "High contrast" settings.
  static ThemeData highContrastDark() {
    final ext = CreaseThemeExtension.dark.copyWith(
      ground: const Color(0xFF000000),
      inkPrimary: const Color(0xFFFFFFFF),
      inkSecondary: const Color(0xFFC8D1D9),
      hairline: const Color(0xFF6B7682),
      hairlineSubtle: const Color(0xFF4B5560),
      heroHairline: const Color(0xFF20C27C),
    );
    const scheme = ColorScheme.highContrastDark(
      primary: CreaseColors.pitchGreenDark,
      onPrimary: CreaseColors.onPitchGreenDark,
      secondary: CreaseColors.pitchGreenDark,
      onSecondary: CreaseColors.onPitchGreenDark,
      error: CreaseColors.wicketRedDark,
      onError: CreaseColors.onWicketRedDark,
      surface: Color(0xFF000000),
      onSurface: Color(0xFFFFFFFF),
      outline: Color(0xFF6B7682),
    );
    return _buildTheme(
      brightness: Brightness.dark,
      scheme: scheme,
      ext: ext,
    );
  }
}
