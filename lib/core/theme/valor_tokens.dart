import 'package:flutter/material.dart';

/// The VALOR theme tokens (Figma "VALOR Theme" collection, 58 tokens).
/// The default values are "VALOR Night". Purchased themes from the server
/// replace them at runtime with [ValorTokens.fromJson].
@immutable
class ValorTokens extends ThemeExtension<ValorTokens> {
  const ValorTokens({
    required this.brightness,
    required this.bg,
    required this.bgDeep,
    required this.surface,
    required this.surfaceRaised,
    required this.surfaceAccent,
    required this.borderSubtle,
    required this.borderControl,
    required this.accent,
    required this.accentSecondary,
    required this.accentText,
    required this.onAccent,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.disabledSurface,
    required this.disabledText,
    required this.navInactive,
    required this.glassFill,
    required this.glassStroke,
    required this.glassStrokeStrong,
    required this.glassBar,
    required this.ctaStart,
    required this.ctaMid,
    required this.ctaEnd,
    required this.scrimStrong,
    required this.scrimMid,
    required this.accentTint,
    required this.accentTintSoft,
    required this.accentStroke,
    required this.successText,
    required this.goldText,
    required this.onMedia,
    required this.onMediaSecondary,
    required this.onMediaAccent,
    required this.radiusCard,
    required this.radiusControl,
    this.cardTop = const Color(0xFF1E1830),
    this.cardBottom = const Color(0xFF110F1A),
    this.cardAccentTop = const Color(0xFF251B40),
    this.cardMagentaTop = const Color(0xFF33182E),
    this.badgeTop = const Color(0xFF221A38),
    this.badgeBottom = const Color(0xFF14111E),
    this.hero1 = const Color(0xFF3A1D63),
    this.hero2 = const Color(0xFF1D1536),
    this.hero3 = const Color(0xFF0D0B17),
    this.signature1 = const Color(0xFF341A5C),
    this.signature2 = const Color(0xFF1B1433),
    this.signature3 = const Color(0xFF0E0B19),
    this.rimStart = const Color(0x24FFFFFF),
    this.accentStrokeSoft = const Color(0x40B38BFF),
    this.accentTintStrong = const Color(0x3D7C3AED),
    this.cardAccentTop2 = const Color(0xFF271B45),
    this.inset = const Color(0x73090811),
  });

  final Brightness brightness;
  final Color bg;
  final Color bgDeep;
  final Color surface;
  final Color surfaceRaised;
  final Color surfaceAccent;
  final Color borderSubtle;
  final Color borderControl;
  final Color accent;
  final Color accentSecondary;
  final Color accentText;
  final Color onAccent;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color disabledSurface;
  final Color disabledText;
  final Color navInactive;
  final Color glassFill;
  final Color glassStroke;
  final Color glassStrokeStrong;
  final Color glassBar;
  final Color ctaStart;
  final Color ctaMid;
  final Color ctaEnd;
  final Color scrimStrong;
  final Color scrimMid;
  final Color accentTint;
  final Color accentTintSoft;
  final Color accentStroke;
  final Color successText;
  final Color goldText;
  final Color onMedia;
  final Color onMediaSecondary;
  final Color onMediaAccent;
  final double radiusCard;
  final double radiusControl;

  // Gradient stops for cards, badges, hero and signature surfaces.
  final Color cardTop;
  final Color cardBottom;
  final Color cardAccentTop;
  final Color cardMagentaTop;
  final Color badgeTop;
  final Color badgeBottom;
  final Color hero1;
  final Color hero2;
  final Color hero3;
  final Color signature1;
  final Color signature2;
  final Color signature3;
  final Color rimStart;
  final Color accentStrokeSoft;
  final Color accentTintStrong;
  final Color cardAccentTop2;
  final Color inset;

  /// State colors are fixed across themes (VALOR State collection).
  static const error = Color(0xFFF07A93);

  /// "Gradient/CTA" for a box of [size]: Figma's corner-to-corner gradient in object space, so on a
  /// wide button it runs almost top-to-bottom (light top, dark bottom), exactly as in the design.
  LinearGradient ctaGradientFor(Size size) {
    final w = size.width, h = size.height;
    final d2 = w * w + h * h;
    if (d2 == 0) return ctaGradient;
    final begin = Alignment(-2 * h * h / d2, -2 * w * w / d2);
    return LinearGradient(begin: begin, end: Alignment(-begin.x, -begin.y), colors: [ctaStart, ctaMid, ctaEnd]);
  }

  /// "Gradient/CTA" — the primary button fill (square boxes; use [ctaGradientFor] when the size is known).
  LinearGradient get ctaGradient => LinearGradient(
        begin: const Alignment(-0.13, -1),
        end: const Alignment(0.13, 1),
        colors: [ctaStart, ctaMid, ctaEnd],
      );

  static const night = ValorTokens(
    brightness: Brightness.dark,
    bg: Color(0xFF090811),
    bgDeep: Color(0xFF070611),
    surface: Color(0xFF15111F),
    surfaceRaised: Color(0xFF20182E),
    surfaceAccent: Color(0xFF291A40),
    borderSubtle: Color(0xFF352A45),
    borderControl: Color(0xFF685E74),
    accent: Color(0xFF7C3AED),
    accentSecondary: Color(0xFFB38BFF),
    accentText: Color(0xFFB38BFF),
    onAccent: Color(0xFFF7F3FF),
    textPrimary: Color(0xFFF7F3FF),
    textSecondary: Color(0xFFC3BBD0),
    textMuted: Color(0xFFA39AAC),
    disabledSurface: Color(0xFF2A2236),
    disabledText: Color(0xFF8C8398),
    navInactive: Color(0xFFA39AAC),
    glassFill: Color(0x14F7F3FF),
    glassStroke: Color(0x1FF7F3FF),
    glassStrokeStrong: Color(0x29F7F3FF),
    glassBar: Color(0x99090811),
    ctaStart: Color(0xFF874DE3),
    ctaMid: Color(0xFF7840E8),
    ctaEnd: Color(0xFF4F278A),
    scrimStrong: Color(0xEB090811),
    scrimMid: Color(0x99090811),
    accentTint: Color(0x337C3AED),
    accentTintSoft: Color(0x1F7C3AED),
    accentStroke: Color(0x4DB38BFF),
    successText: Color(0xFF7FE0BC),
    goldText: Color(0xFFE8CD92),
    onMedia: Color(0xFFF7F3FF),
    onMediaSecondary: Color(0xFFC3BBD0),
    onMediaAccent: Color(0xFFB38BFF),
    radiusCard: 16,
    radiusControl: 12,
  );

  /// Builds tokens from a server theme (`metadata.tokens`, colors as `#RRGGBB[AA]`).
  /// Missing or invalid values fall back to VALOR Night.
  factory ValorTokens.fromJson(Map<String, dynamic> tokens, {String appearance = 'dark'}) {
    const d = night;
    Color c(String key, Color fallback) {
      final value = tokens[key];
      if (value is! String || !value.startsWith('#')) return fallback;
      final hex = value.substring(1);
      if (hex.length == 6) return Color(int.parse('FF$hex', radix: 16));
      if (hex.length == 8) return Color(int.parse('${hex.substring(6)}${hex.substring(0, 6)}', radix: 16));
      return fallback;
    }

    double n(String key, double fallback) => (tokens[key] is num) ? (tokens[key] as num).toDouble() : fallback;

    return ValorTokens(
      brightness: appearance == 'light' ? Brightness.light : Brightness.dark,
      bg: c('bg', d.bg),
      bgDeep: c('bg-deep', d.bgDeep),
      surface: c('surface', d.surface),
      surfaceRaised: c('surface-raised', d.surfaceRaised),
      surfaceAccent: c('surface-accent', d.surfaceAccent),
      borderSubtle: c('border-subtle', d.borderSubtle),
      borderControl: c('border-control', d.borderControl),
      accent: c('accent', d.accent),
      accentSecondary: c('accent-secondary', d.accentSecondary),
      accentText: c('accent-text', d.accentText),
      onAccent: c('on-accent', d.onAccent),
      textPrimary: c('text-primary', d.textPrimary),
      textSecondary: c('text-secondary', d.textSecondary),
      textMuted: c('text-muted', d.textMuted),
      disabledSurface: c('disabled-surface', d.disabledSurface),
      disabledText: c('disabled-text', d.disabledText),
      navInactive: c('nav-inactive', d.navInactive),
      glassFill: c('glass-fill', d.glassFill),
      glassStroke: c('glass-stroke', d.glassStroke),
      glassStrokeStrong: c('glass-stroke-strong', d.glassStrokeStrong),
      glassBar: c('glass-bar', d.glassBar),
      ctaStart: c('cta-start', d.ctaStart),
      ctaMid: c('cta-mid', d.ctaMid),
      ctaEnd: c('cta-end', d.ctaEnd),
      scrimStrong: c('scrim-strong', d.scrimStrong),
      scrimMid: c('scrim-mid', d.scrimMid),
      accentTint: c('accent-tint', d.accentTint),
      accentTintSoft: c('accent-tint-soft', d.accentTintSoft),
      accentStroke: c('accent-stroke', d.accentStroke),
      successText: c('success-text', d.successText),
      goldText: c('gold-text', d.goldText),
      onMedia: c('on-media', d.onMedia),
      onMediaSecondary: c('on-media-secondary', d.onMediaSecondary),
      onMediaAccent: c('on-media-accent', d.onMediaAccent),
      radiusCard: n('radius-card', d.radiusCard),
      radiusControl: n('radius-control', d.radiusControl),
      cardTop: c('card-top', d.cardTop),
      cardBottom: c('card-bottom', d.cardBottom),
      cardAccentTop: c('card-accent-top', d.cardAccentTop),
      cardMagentaTop: c('card-magenta-top', d.cardMagentaTop),
      badgeTop: c('badge-top', d.badgeTop),
      badgeBottom: c('badge-bottom', d.badgeBottom),
      hero1: c('hero-1', d.hero1),
      hero2: c('hero-2', d.hero2),
      hero3: c('hero-3', d.hero3),
      signature1: c('signature-1', d.signature1),
      signature2: c('signature-2', d.signature2),
      signature3: c('signature-3', d.signature3),
      rimStart: c('rim-start', d.rimStart),
      accentStrokeSoft: c('accent-stroke-soft', d.accentStrokeSoft),
      accentTintStrong: c('accent-tint-strong', d.accentTintStrong),
      cardAccentTop2: c('card-accent-top-2', d.cardAccentTop2),
      inset: c('inset', d.inset),
    );
  }

  /// The ambient light SVGs are drawn in VALOR Night's violet/magenta; other themes tint them.
  ColorFilter? ambientFilter(String name) {
    if (accent == night.accent && accentSecondary == night.accentSecondary) return null;
    final c = name.contains('magenta') || name.contains('right') ? accentSecondary : accent;
    return ColorFilter.mode(c, BlendMode.srcIn);
  }

  @override
  ValorTokens copyWith() => this;

  @override
  ValorTokens lerp(ValorTokens? other, double t) => t < 0.5 ? this : (other ?? this);
}

extension ValorTokensContext on BuildContext {
  ValorTokens get tokens => Theme.of(this).extension<ValorTokens>() ?? ValorTokens.night;
}
