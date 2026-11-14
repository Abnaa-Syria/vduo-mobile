import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../core/theme/app_theme.dart';
import '../core/theme/valor_tokens.dart';

enum ValorButtonVariant { primary, secondary, ghost, tint }

/// Figma "Button": height 48, radius 12. Primary = the single focal CTA (Gradient/CTA),
/// Secondary = supporting actions, Ghost = low emphasis.
class ValorButton extends StatelessWidget {
  const ValorButton({super.key, required this.label, required this.onPressed, this.variant = ValorButtonVariant.primary, this.loading = false, this.expand = true, this.foreground, this.icon});

  /// Optional Vuesax icon (`assets/icons/NAME.svg`) before the label, 20px, gap 8.
  final String? icon;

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
      // Figma: a disabled primary keeps its gradient at 38% opacity.
      ValorButtonVariant.primary => (BoxDecoration(gradient: t.ctaGradient, borderRadius: radius), t.onAccent),
      ValorButtonVariant.secondary => (
        enabled || loading
            ? BoxDecoration(
                color: t.surfaceRaised,
                borderRadius: radius,
                border: Border.all(color: t.borderSubtle),
              )
            : BoxDecoration(
                color: t.disabledSurface,
                borderRadius: radius,
                border: Border.all(color: t.borderSubtle),
              ),
        enabled || loading ? t.textPrimary : t.textMuted,
      ),
      ValorButtonVariant.tint => (
        BoxDecoration(
          color: t.accentTint,
          borderRadius: radius,
          border: Border.all(color: t.accentStroke),
        ),
        enabled || loading ? t.textPrimary : t.textMuted,
      ),
      ValorButtonVariant.ghost => (BoxDecoration(borderRadius: radius), foreground ?? t.accentText),
    };

    Widget box(BoxDecoration d) => Container(
      height: 48,
      width: expand ? double.infinity : null,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: d,
      alignment: Alignment.center,
      child: loading
          ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: textColor))
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[SvgPicture.asset('assets/icons/$icon.svg', width: 20, height: 20, colorFilter: ColorFilter.mode(textColor, BlendMode.srcIn)), const SizedBox(width: 8)],
                Flexible(
                  child: Text(
                    label,
                    style: ValorText.label.copyWith(color: textColor),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
    );
    // The CTA gradient depends on the button's real size (Figma object-space gradient).
    final child = decoration.gradient == null || !expand
        ? box(decoration)
        : LayoutBuilder(builder: (_, c) => box(decoration.copyWith(gradient: t.ctaGradientFor(Size(c.maxWidth.isFinite ? c.maxWidth : 358, 48)))));

    final dimmed = variant == ValorButtonVariant.primary && !enabled && !loading;
    return Opacity(
      opacity: dimmed ? 0.38 : 1,
      child: Semantics(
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
      ),
    );
  }
}
