import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../core/theme/app_theme.dart';
import '../core/theme/valor_tokens.dart';

/// The approved VALOR logo artwork.
class ValorLogo extends StatelessWidget {
  const ValorLogo({super.key, this.width = 120, this.height = 48});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) =>
      Image.asset('assets/brand/valor-logo.png', width: width, height: height, fit: BoxFit.contain, semanticLabel: 'VALOR');
}

/// Figma "Flow Top Bar": glass header with a 44×44 back button, under the status bar.
class FlowTopBar extends StatelessWidget {
  const FlowTopBar({super.key, this.title, this.trailing, this.onBack, this.filled = false, this.closeIcon = false});

  /// "×" instead of "‹" on exit screens (Figma: swap Back's icon to icon/close).
  final bool closeIcon;
  final String? title;

  /// Small muted note on the right (e.g. "Anonymous 1v1").
  final String? trailing;
  final VoidCallback? onBack;

  /// Glass fill behind the bar, for screens whose content scrolls underneath.
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final top = MediaQuery.paddingOf(context).top;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          height: top + 56,
          padding: EdgeInsets.only(top: top, left: 6, right: 16),
          decoration: BoxDecoration(color: filled ? t.glassBar : null, border: Border(bottom: BorderSide(color: t.glassStroke))),
          child: Row(
            children: [
              SizedBox(
                width: 44,
                height: 44,
                child: IconButton(
                  tooltip: closeIcon ? 'Close' : 'Back',
                  onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                  icon: closeIcon
                      ? Icon(Icons.close_rounded, size: 24, color: t.textPrimary)
                      : SvgPicture.asset('assets/icons/chevron-left.svg', width: 24, height: 24, colorFilter: ColorFilter.mode(t.textPrimary, BlendMode.srcIn)),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(child: Text(title ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: ValorText.cardTitle.copyWith(color: t.textPrimary))),
              if (trailing != null) Text(trailing!, style: ValorText.caption.copyWith(color: t.textMuted)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Figma "Action Bar": fixed glass area at the bottom of a flow for the step's main action.
class ActionBar extends StatelessWidget {
  const ActionBar({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: EdgeInsets.fromLTRB(16, 14, 16, bottom > 0 ? bottom + 8 : 24),
          decoration: BoxDecoration(color: t.glassBar, border: Border(top: BorderSide(color: t.glassStroke))),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(height: 8), children[i]],
          ]),
        ),
      ),
    );
  }
}

enum BannerTone { error, success }

/// Inline message card (e.g. "Couldn't log you in").
class ValorBanner extends StatelessWidget {
  const ValorBanner({super.key, required this.title, this.message, this.tone = BannerTone.error});

  final String title;
  final String? message;
  final BannerTone tone;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final color = tone == BannerTone.error ? ValorTokens.error : t.successText;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: t.surfaceRaised,
          borderRadius: BorderRadius.circular(t.radiusCard),
          border: Border.all(color: color),
        ),
        child: Row(
          children: [
            tone == BannerTone.error
                ? SvgPicture.asset('assets/icons/danger.svg', width: 22, height: 22, colorFilter: ColorFilter.mode(color, BlendMode.srcIn))
                : Icon(Icons.check_circle_outline_rounded, size: 22, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: ValorText.label.copyWith(color: t.textPrimary)),
                  if (message != null) Text(message!, style: ValorText.caption.copyWith(color: t.textSecondary)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Figma "Onboarding Progress": a glowing capsule for the current step, dots for the rest.
class OnboardingProgress extends StatelessWidget {
  const OnboardingProgress({super.key, required this.step, this.count = 3});

  final int step;
  final int count;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      label: 'Step ${step + 1} of $count',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
              width: i == step ? 28 : 6,
              height: 6,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(3),
                gradient: i == step ? t.ctaGradient : null,
                color: i == step ? null : (i < step ? t.accentSecondary.withValues(alpha: 0.55) : t.borderSubtle),
                boxShadow: i == step ? [BoxShadow(color: t.accent.withValues(alpha: 0.7), blurRadius: 10)] : null,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The soft violet light at the top of the auth screens (two "Ambient" ellipses in Figma).
class AmbientBackground extends StatelessWidget {
  const AmbientBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: context.tokens.bg,
      child: Stack(
        children: [
          Positioned(left: -60, top: -140, width: 520, height: 380, child: SvgPicture.asset('assets/images/ambient-top-left.svg', fit: BoxFit.fill, colorFilter: context.tokens.ambientFilter('ambient-top-left'))),
          Positioned(left: 170, top: -60, width: 360, height: 320, child: SvgPicture.asset('assets/images/ambient-top-right.svg', fit: BoxFit.fill, colorFilter: context.tokens.ambientFilter('ambient-top-right'))),
          Positioned.fill(child: child),
        ],
      ),
    );
  }
}
