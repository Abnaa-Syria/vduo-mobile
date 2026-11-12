import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/theme/valor_tokens.dart';

enum ValorButtonVariant { primary, secondary, ghost }

/// Figma "Button": height 48, radius 12. Primary = the single focal CTA (Gradient/CTA),
/// Secondary = supporting actions, Ghost = low emphasis.
class ValorButton extends StatelessWidget {
  const ValorButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = ValorButtonVariant.primary,
    this.loading = false,
    this.expand = true,
    this.foreground,
  });

  final String label;
  final VoidCallback? onPressed;
  final ValorButtonVariant variant;
  final bool loading;
  final bool expand;

  /// Ghost text color override (e.g. "Skip" on media uses on-media-accent).
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final enabled = onPressed != null && !loading;
    final radius = BorderRadius.circular(t.radiusControl);

    final (BoxDecoration decoration, Color textColor) = switch (variant) {
      ValorButtonVariant.primary => (
          enabled || loading
              ? BoxDecoration(gradient: t.ctaGradient, borderRadius: radius)
              : BoxDecoration(color: t.disabledSurface, borderRadius: radius),
          enabled || loading ? t.onAccent : t.disabledText,
        ),
      ValorButtonVariant.secondary => (
          BoxDecoration(color: t.surfaceRaised, borderRadius: radius, border: Border.all(color: t.borderSubtle)),
          enabled ? t.textPrimary : t.disabledText,
        ),
      ValorButtonVariant.ghost => (BoxDecoration(borderRadius: radius), foreground ?? t.accentText),
    };

    final child = Container(
      height: 48,
      width: expand ? double.infinity : null,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: decoration,
      alignment: Alignment.center,
      child: loading
          ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: textColor))
          : Text(label, style: ValorText.label.copyWith(color: textColor), maxLines: 1, overflow: TextOverflow.ellipsis),
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: enabled ? onPressed : null,
          borderRadius: radius,
          child: Ink(child: child),
        ),
      ),
    );
  }
}
