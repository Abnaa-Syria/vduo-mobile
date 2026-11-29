import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../core/theme/app_theme.dart';
import '../core/theme/vduo_tokens.dart';

/// The approved Vduo logo artwork.
class VduoLogo extends StatelessWidget {
  const VduoLogo({super.key, this.width = 120, this.height = 48});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    // The mark is white; light themes draw it in their text colour.
    final t = context.tokens;
    final light = t.brightness == Brightness.light;
    return Image.asset(
      'assets/brand/vduo-logo.png',
      width: width,
      height: height,
      fit: BoxFit.contain,
      semanticLabel: 'Vduo',
      color: light ? t.textPrimary : null,
      colorBlendMode: light ? BlendMode.srcIn : null,
    );
  }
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
                      ? SvgPicture.asset('assets/icons/close.svg', width: 24, height: 24, colorFilter: ColorFilter.mode(t.textPrimary, BlendMode.srcIn))
                      : SvgPicture.asset('assets/icons/chevron-left.svg', width: 24, height: 24, colorFilter: ColorFilter.mode(t.textPrimary, BlendMode.srcIn)),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(child: Text(title ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: VduoText.cardTitle.copyWith(color: t.textPrimary))),
              if (trailing != null) Text(trailing!, style: VduoText.caption.copyWith(color: t.textMuted)),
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
          padding: EdgeInsets.fromLTRB(16, 14, 16, bottom > 0 ? math.max(bottom + 6, 40) : 24),
          decoration: BoxDecoration(color: t.glassBar, border: Border(top: BorderSide(color: t.glassStroke))),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(height: 8), children[i]],
          ]),
        ),
      ),
    );
  }
}

enum BannerTone { error, success, info }

/// Inline message card (e.g. "Couldn't log you in").
class VduoBanner extends StatelessWidget {
  const VduoBanner({super.key, required this.title, this.message, this.tone = BannerTone.error});

  final String title;
  final String? message;
  final BannerTone tone;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final color = switch (tone) { BannerTone.error => VduoTokens.error, BannerTone.success => const Color(0xFF4CC49A), BannerTone.info => t.textSecondary };
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: t.surfaceRaised,
          borderRadius: BorderRadius.circular(t.radiusCard),
          border: Border.all(color: tone == BannerTone.info ? t.borderSubtle : tone == BannerTone.success ? color.withValues(alpha: 0.4) : color),
        ),
        child: Row(
          children: [
            SvgPicture.asset(
              'assets/icons/${switch (tone) { BannerTone.error => 'danger', BannerTone.success => 'tick-circle-bold', BannerTone.info => 'info-circle' }}.svg',
              width: 22,
              height: 22,
              colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: VduoText.label.copyWith(color: t.textPrimary)),
                  if (message != null) Text(message!, style: VduoText.caption.copyWith(color: t.textSecondary)),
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
                gradient: i == step ? t.ctaGradientFor(const Size(28, 6)) : null,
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
