import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'valor_tokens.dart';

/// Text styles from the Figma "VALOR Type" styles.
class ValorText {
  ValorText._();

  static TextStyle _space(double size, FontWeight weight, double height, {double spacing = 0}) =>
      GoogleFonts.spaceGrotesk(fontSize: size, fontWeight: weight, height: height / size, letterSpacing: spacing);
  static TextStyle _inter(double size, FontWeight weight, double height) =>
      GoogleFonts.inter(fontSize: size, fontWeight: weight, height: height / size);

  /// Display/Hero — 32 / 38 Space Grotesk Bold
  static TextStyle get hero => _space(32, FontWeight.w700, 38);

  /// Display/Screen Title — 26 / 32 Space Grotesk Bold
  static TextStyle get screenTitle => _space(26, FontWeight.w700, 32);

  /// Display/Card Title — 17 / 24 Space Grotesk Medium
  static TextStyle get cardTitle => _space(17, FontWeight.w500, 24, spacing: -0.1);

  /// Display/Section Title — 20 / 26 Space Grotesk Bold
  static TextStyle get sectionTitle => _space(20, FontWeight.w700, 26);

  /// Display/Timer — 30 / 34 Space Grotesk Bold (tabular figures so digits don't jump)
  static TextStyle get timer => _space(30, FontWeight.w700, 34).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

  /// Display/VS — 18 / 22 Space Grotesk Bold
  static TextStyle get vs => _space(18, FontWeight.w700, 22, spacing: 0.5);

  /// UI/Overline — 11 / 16 Inter Semi Bold, uppercase
  static TextStyle get overline => _inter(11, FontWeight.w600, 16).copyWith(letterSpacing: 0.6);

  /// UI/Body — 16 / 24 Inter Regular
  static TextStyle get body => _inter(16, FontWeight.w400, 24);

  /// UI/Label — 14 / 20 Inter Semi Bold
  static TextStyle get label => _inter(14, FontWeight.w600, 20);

  /// UI/Secondary — 14 / 20 Inter Medium
  static TextStyle get secondary => _inter(14, FontWeight.w500, 20);

  /// UI/Caption — 12 / 16 Inter Medium
  static TextStyle get caption => _inter(12, FontWeight.w500, 16);
}

ThemeData buildValorTheme(ValorTokens t) {
  final dark = t.brightness == Brightness.dark;
  final scheme = ColorScheme(
    brightness: t.brightness,
    primary: t.accent,
    onPrimary: t.onAccent,
    secondary: t.accentSecondary,
    onSecondary: t.onAccent,
    error: ValorTokens.error,
    onError: t.onAccent,
    surface: t.surface,
    onSurface: t.textPrimary,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: t.brightness);
  return base.copyWith(
    scaffoldBackgroundColor: t.bg,
    extensions: [t],
    textTheme: base.textTheme.apply(fontFamily: GoogleFonts.inter().fontFamily, bodyColor: t.textPrimary, displayColor: t.textPrimary),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: t.accentSecondary,
      selectionColor: t.accentTint,
      selectionHandleColor: t.accentSecondary,
    ),
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      systemOverlayStyle: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: t.surfaceRaised,
      contentTextStyle: ValorText.secondary.copyWith(color: t.textPrimary),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(t.radiusControl)),
    ),
  );
}
