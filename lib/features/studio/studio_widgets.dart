import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/theme/vduo_tokens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../ui/vduo_sheets.dart';
import '../../ui/vduo_widgets.dart';
import '../auth/auth_controller.dart';

enum CosmeticState { active, free, owned, premium, pricePending }

/// Figma "Item status badge": pill 999, l7 r10 v4, gap 4, 11/16 w600, icon 14.
/// Active · Free · Owned · Premium · Price pending (premium without a price yet).
class CosmeticBadge extends StatelessWidget {
  const CosmeticBadge({super.key, required this.item});
  final Cosmetic item;

  static CosmeticState stateOf(Cosmetic item) => item.active
      ? CosmeticState.active
      : item.isFree
          ? CosmeticState.free
          : item.owned
              ? CosmeticState.owned
              : (item.priceSar == null || !item.purchasable)
                  ? CosmeticState.pricePending
                  : CosmeticState.premium;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    const free = Color(0xFF4CC49A);
    const gold = Color(0xFFDDBB76);
    final (String? icon, String label, Color fg, Color? bg, Color? border) = switch (stateOf(item)) {
      CosmeticState.active => ('tick-circle-bold', 'Active', Colors.white, t.accent, null),
      CosmeticState.free => (null, 'Free', t.successText, free.withValues(alpha: 0.14), free.withValues(alpha: 0.4)),
      CosmeticState.owned => ('verify-bold', 'Owned', const Color(0xFFE7E1F2), t.glassFill, t.glassStrokeStrong),
      CosmeticState.premium => ('crown-bold', 'Premium', t.goldText, gold.withValues(alpha: 0.14), gold.withValues(alpha: 0.35)),
      CosmeticState.pricePending => ('clock', 'Coming soon', t.textSecondary, null, null),
    };
    final pending = stateOf(item) == CosmeticState.pricePending;
    final text = Text(label, style: VduoText.caption.copyWith(color: fg, fontSize: 11, height: 16 / 11, fontWeight: FontWeight.w600));
    final content = Padding(
      padding: EdgeInsets.fromLTRB(icon == null ? 10 : 7, 4, 10, 4),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[VIcon(icon, size: 14, color: fg), const SizedBox(width: 4)],
        text,
      ]),
    );
    // Scales down in narrow tiles instead of overflowing the card.
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: pending
          ? CustomPaint(painter: _DashedPill(t.borderControl), child: content)
          : DecoratedBox(
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999), border: border == null ? null : Border.all(color: border)),
              child: content,
            ),
    );
  }
}

class _DashedPill extends CustomPainter {
  _DashedPill(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.height / 2)).deflate(0.5);
    final path = Path()..addRRect(r);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 6) {
        canvas.drawPath(m.extractPath(d, math.min(d + 3, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedPill old) => old.color != color;
}

/// Figma toggle: 52×44 tap area, 48×28 track.
class VduoToggle extends StatelessWidget {
  const VduoToggle({super.key, required this.value, this.onChanged});
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final enabled = onChanged != null;
    return Semantics(
      toggled: value,
      enabled: enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? () => onChanged!(!value) : null,
        child: SizedBox(
          width: 52,
          height: 44,
          child: Center(
            child: Opacity(
              opacity: enabled ? 1 : 0.45,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 48,
                height: 28,
                padding: const EdgeInsets.all(3),
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                decoration: BoxDecoration(
                  color: value ? t.accent : t.surfaceRaised,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: value ? t.accent : t.borderControl),
                ),
                child: Container(width: 22, height: 22, decoration: BoxDecoration(shape: BoxShape.circle, color: value ? Colors.white : t.textSecondary)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Figma pinned page chrome (24, 25, 29, 29a, 30, 31a, 32, 33): content scrolls under a fixed
/// 64px status scrim and a fixed 44px back button at (6, top+6).
class PinnedBackPage extends StatelessWidget {
  const PinnedBackPage({super.key, required this.children, this.bottom, this.ambient = true, this.topPadding, this.onRefresh, this.onMedia = false});

  final List<Widget> children;
  final Widget? bottom;
  final bool ambient;

  /// Defaults to status bar + 52 (title under the back button). 0 = content starts at the very top.
  final double? topPadding;
  final Future<void> Function()? onRefresh;

  /// Back glyph in on-media white (over stage art).
  final bool onMedia;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final pad = MediaQuery.paddingOf(context);
    Widget list = ListView(
      padding: EdgeInsets.only(top: topPadding ?? pad.top + 52, bottom: bottom == null ? pad.bottom + 32 : 24),
      children: children,
    );
    if (onRefresh != null) {
      list = RefreshIndicator(color: t.accentSecondary, backgroundColor: t.surfaceRaised, onRefresh: onRefresh!, child: list);
    }
    return Scaffold(
      backgroundColor: t.bg,
      body: Stack(children: [
        if (ambient) ...[
          Positioned(left: -60, top: -80, width: 520, height: 380, child: IgnorePointer(child: SvgPicture.asset('assets/images/ambient-top-left.svg', fit: BoxFit.fill, colorFilter: t.ambientFilter('ambient-top-left')))),
          Positioned(right: -120, top: -20, width: 360, height: 320, child: IgnorePointer(child: SvgPicture.asset('assets/images/ambient-magenta.svg', fit: BoxFit.fill, colorFilter: t.ambientFilter('ambient-magenta')))),
        ],
        Positioned.fill(child: list),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          // Covers the status bar and the floating back button, fading out before the page title.
          height: pad.top + 60,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, 0.55, 1], colors: [t.scrimStrong, t.scrimMid, t.scrimMid.withValues(alpha: 0)]),
              ),
            ),
          ),
        ),
        Positioned(
          left: 6,
          top: pad.top + 6,
          width: 44,
          height: 44,
          child: IconButton(
            tooltip: 'Back',
            padding: EdgeInsets.zero,
            onPressed: () => Navigator.of(context).maybePop(),
            icon: VIcon('chevron-left', size: 24, color: onMedia ? t.onMedia : t.textPrimary),
          ),
        ),
      ]),
      bottomNavigationBar: bottom,
    );
  }
}

/// Studio page title: Screen Title 26 + Secondary 14, gap 8 (PageTitle with [titleStyle]).
class StudioTitle extends StatelessWidget {
  const StudioTitle(this.title, {super.key, this.subtitle, this.hero = false});
  final String title;
  final String? subtitle;
  final bool hero;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: PageTitle(title: title, subtitle: subtitle, titleStyle: hero ? VduoText.hero : VduoText.screenTitle),
      );
}

/// Figma item / gift summary card (26, 34): 132 tall, 28/28/28 + bl12, card gradient + rim,
/// a light at (−41,−41) and the art (108) at (7,11); text at x131.
class SummaryCard extends StatelessWidget {
  const SummaryCard({super.key, required this.art, required this.title, required this.caption, this.footer, this.light});
  final Widget art;
  final String title;
  final String caption;
  final Widget? footer;
  final Color? light;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final br = ContentCard.corners(Corner.bottomLeft);
    final glow = light ?? t.accent;
    return Container(
      height: 132,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: br,
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [t.cardTop, t.cardBottom]),
        border: Border.all(color: t.rimStart),
      ),
      child: Stack(children: [
        Positioned(
          left: -41,
          top: -41,
          width: 200,
          height: 160,
          child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(colors: [glow.withValues(alpha: 0.35), glow.withValues(alpha: 0)])))),
        ),
        Positioned(left: 7, top: 11, width: 108, height: 108, child: Center(child: art)),
        Positioned(
          left: 131,
          right: 16,
          top: 0,
          bottom: 0,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: VduoText.screenTitle.copyWith(color: t.textPrimary)),
            const SizedBox(height: 2),
            Text(caption, maxLines: 1, overflow: TextOverflow.ellipsis, style: VduoText.caption.copyWith(color: t.textMuted)),
            if (footer != null) ...[const SizedBox(height: 8), footer!],
          ]),
        ),
      ]),
    );
  }
}

/// Avatar 20 + label ("To Kairo", "For Nyx_07").
class AvatarLine extends StatelessWidget {
  const AvatarLine({super.key, required this.label, this.avatar, this.leading});
  final String label;
  final String? avatar;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(children: [
      leading ?? VduoAvatar(url: avatar, name: label, size: 20),
      const SizedBox(width: 6),
      Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: VduoText.label.copyWith(color: t.textPrimary))),
    ]);
  }
}

/// Success-screen light (420×380) + burst (300) behind the hero art, tinted to [color].
/// Drawn in code until the Figma Burst / Light art is exported.
class SuccessBurst extends StatelessWidget {
  const SuccessBurst({super.key, required this.child, this.color, this.height = 300});
  final Widget child;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.tokens.accent;
    return SizedBox(
      height: height,
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
        Positioned(
          left: -31,
          right: -31,
          top: -88,
          height: 380,
          child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(colors: [c.withValues(alpha: 0.42), c.withValues(alpha: 0.12), c.withValues(alpha: 0)], stops: const [0, 0.5, 1])))),
        ),
        IgnorePointer(child: SizedBox(width: 300, height: 300, child: CustomPaint(painter: _BurstPainter(c)))),
        child,
      ]),
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final paint = Paint()
      ..shader = RadialGradient(colors: [color.withValues(alpha: 0.38), color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: c, radius: r));
    const rays = 16;
    for (var i = 0; i < rays; i++) {
      final a = i * 2 * math.pi / rays;
      const w = math.pi / rays * 0.55;
      final p = Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + r * math.cos(a - w), c.dy + r * math.sin(a - w))
        ..lineTo(c.dx + r * math.cos(a + w), c.dy + r * math.sin(a + w))
        ..close();
      canvas.drawPath(p, paint);
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.color != color;
}

/// Pops back to the Customization Studio (or opens it when the flow didn't start there).
void backToStudio(BuildContext context) {
  final router = GoRouter.of(context);
  var found = false;
  Navigator.of(context).popUntil((r) {
    if (r.settings.name == '/studio') found = true;
    return found || r.isFirst;
  });
  if (!found) router.push('/studio');
}

/// Theme-coloured tokens for a THEME cosmetic.
VduoTokens themeTokensOf(Cosmetic it) => VduoTokens.fromJson(it.themeTokens, appearance: it.appearance);

/// The 3-phone theme fan (Battle −8°, Home centre, Profile +8°) used by 29, 32 and 35a.
class ThemeFan extends StatelessWidget {
  const ThemeFan({super.key, required this.tokens, this.side = 103.2, this.centre = 120, this.width = 358, this.sideTop = 41, this.centreTop = 20});
  final VduoTokens tokens;
  final double side;
  final double centre;
  final double width;
  final double sideTop;
  final double centreTop;

  @override
  Widget build(BuildContext context) {
    final mid = width / 2;
    return Stack(clipBehavior: Clip.none, children: [
      Positioned(
        left: mid - centre / 2 - side * 0.9,
        top: sideTop + 7,
        child: Transform.rotate(angle: -0.1396, child: ThemeMockup(tokens: tokens, screen: 'battle', width: side)),
      ),
      Positioned(
        left: mid + centre / 2 - side * 0.1,
        top: sideTop - 7,
        child: Transform.rotate(angle: 0.1396, child: ThemeMockup(tokens: tokens, screen: 'profile', width: side)),
      ),
      Positioned(
        left: mid - centre / 2,
        top: centreTop,
        child: DecoratedBox(
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(14 * centre / 110), boxShadow: const [BoxShadow(color: Color(0x8C000000), blurRadius: 24, offset: Offset(0, 10))]),
          child: ThemeMockup(tokens: tokens, width: centre),
        ),
      ),
    ]);
  }
}

Color? hexColor(String? hex) {
  if (hex == null || !hex.startsWith('#')) return null;
  final h = hex.substring(1);
  if (h.length == 6) return Color(int.parse('FF$h', radix: 16));
  if (h.length == 8) return Color(int.parse('${h.substring(6)}${h.substring(0, 6)}', radix: 16));
  return null;
}

/// A tiny phone drawn in a theme's colors: Home, Battle or Profile.
class ThemeMockup extends StatelessWidget {
  const ThemeMockup({super.key, required this.tokens, this.screen = 'home', this.width = 110});
  final VduoTokens tokens;
  final String screen;
  final double width;

  @override
  Widget build(BuildContext context) {
    final k = tokens;
    final s = width / 110;
    final r = (k.radiusControl * 0.45 * s).clamp(2.0, 10.0);
    Widget bar(double w, {Color? c, double h = 4}) => Container(width: w * s, height: h * s, decoration: BoxDecoration(color: c ?? k.textSecondary.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(2 * s)));
    Widget card({double? h, Widget? child, Color? color, Gradient? gradient}) => Container(
          height: h == null ? null : h * s,
          decoration: BoxDecoration(color: gradient == null ? (color ?? k.surface) : null, gradient: gradient, borderRadius: BorderRadius.circular(r), border: Border.all(color: k.borderSubtle, width: 0.6)),
          child: child,
        );
    final cta = LinearGradient(colors: [k.ctaStart, k.ctaMid, k.ctaEnd]);
    final hero = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [k.ctaStart.withValues(alpha: 0.85), k.surfaceAccent]);

    final content = switch (screen) {
      'battle' => Column(children: [
          Row(children: [Text('Battle', style: TextStyle(color: k.textPrimary, fontSize: 7 * s, fontWeight: FontWeight.w700)), const Spacer(), bar(14, c: k.accent)]),
          SizedBox(height: 6 * s),
          Expanded(
            child: Stack(alignment: Alignment.center, children: [
              Row(children: [
                Expanded(child: card(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [k.surfaceAccent, k.ctaEnd.withValues(alpha: 0.7)]), child: Align(alignment: Alignment.bottomLeft, child: Padding(padding: EdgeInsets.all(4 * s), child: Text('A', style: TextStyle(color: k.onMedia, fontSize: 6 * s)))))),
                SizedBox(width: 4 * s),
                Expanded(child: card(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [k.surfaceRaised, k.surfaceAccent]), child: Align(alignment: Alignment.bottomLeft, child: Padding(padding: EdgeInsets.all(4 * s), child: Text('B', style: TextStyle(color: k.onMedia, fontSize: 6 * s)))))),
              ]),
              Container(width: 16 * s, height: 16 * s, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, color: k.bg, border: Border.all(color: k.accentSecondary, width: 1)), child: Text('VS', style: TextStyle(color: k.textPrimary, fontSize: 5 * s, fontWeight: FontWeight.w700))),
            ]),
          ),
          SizedBox(height: 6 * s),
          Container(height: 14 * s, alignment: Alignment.center, decoration: BoxDecoration(gradient: cta, borderRadius: BorderRadius.circular(r)), child: Text('Vote', style: TextStyle(color: k.onAccent, fontSize: 6 * s, fontWeight: FontWeight.w600))),
          SizedBox(height: 4 * s),
          Container(height: 10 * s, decoration: BoxDecoration(borderRadius: BorderRadius.circular(r), border: Border.all(color: k.borderControl, width: 0.6))),
        ]),
      'profile' => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            height: 34 * s,
            margin: EdgeInsets.only(bottom: 4 * s),
            decoration: BoxDecoration(gradient: hero, borderRadius: BorderRadius.circular(r)),
            child: Padding(
              padding: EdgeInsets.all(5 * s),
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Container(width: 18 * s, height: 18 * s, decoration: BoxDecoration(shape: BoxShape.circle, color: k.surfaceRaised, border: Border.all(color: k.accentSecondary, width: 1.2))),
                SizedBox(width: 4 * s),
                Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [bar(22, c: k.textPrimary), SizedBox(height: 2 * s), bar(14)]),
              ]),
            ),
          ),
          card(
            h: 30,
            child: Padding(
              padding: EdgeInsets.all(5 * s),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('63%', style: TextStyle(color: k.textPrimary, fontSize: 9 * s, fontWeight: FontWeight.w700, height: 1)),
                const Spacer(),
                ClipRRect(borderRadius: BorderRadius.circular(2), child: LinearProgressIndicator(value: 0.63, minHeight: 2.5 * s, color: k.accent, backgroundColor: k.borderSubtle)),
              ]),
            ),
          ),
          SizedBox(height: 4 * s),
          card(h: 20, child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [for (var i = 0; i < 3; i++) Container(width: 6 * s, height: 6 * s, decoration: BoxDecoration(shape: BoxShape.circle, color: k.accentSecondary.withValues(alpha: 0.7)))])),
          SizedBox(height: 4 * s),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [for (var i = 0; i < 4; i++) Container(width: 9 * s, height: 9 * s, decoration: BoxDecoration(shape: BoxShape.circle, color: k.surfaceRaised, border: Border.all(color: k.goldText.withValues(alpha: 0.6), width: 0.6)))]),
        ]),
      _ => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Text('Vduo', style: TextStyle(color: k.textPrimary, fontSize: 7 * s, fontWeight: FontWeight.w800)), const Spacer(), bar(14, c: k.accent)]),
          SizedBox(height: 5 * s),
          Row(children: [
            Container(width: 24 * s, height: 7 * s, decoration: BoxDecoration(color: k.accent, borderRadius: BorderRadius.circular(r))),
            for (var i = 0; i < 2; i++) ...[SizedBox(width: 3 * s), Container(width: 24 * s, height: 7 * s, decoration: BoxDecoration(borderRadius: BorderRadius.circular(r), border: Border.all(color: k.borderControl, width: 0.6)))],
          ]),
          SizedBox(height: 5 * s),
          card(h: 46, gradient: hero, child: Center(child: Container(width: 14 * s, height: 14 * s, decoration: BoxDecoration(shape: BoxShape.circle, color: k.onMedia), child: Icon(Icons.play_arrow_rounded, size: 10 * s, color: k.bg)))),
          SizedBox(height: 6 * s),
          bar(34, c: k.textPrimary),
          SizedBox(height: 5 * s),
          Expanded(child: Row(children: [Expanded(child: card()), SizedBox(width: 4 * s), Expanded(child: card())])),
        ]),
    };

    return Container(
      width: width,
      height: width * 2,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: k.bg,
        borderRadius: BorderRadius.circular(14 * s),
        border: Border.all(color: k.glassStrokeStrong),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.45), blurRadius: 18 * s, offset: Offset(0, 8 * s))],
      ),
      child: Column(children: [
        Expanded(child: Padding(padding: EdgeInsets.fromLTRB(7 * s, 9 * s, 7 * s, 0), child: content)),
        SizedBox(height: 5 * s),
        // Bottom nav with the centered upload button.
        Container(
          height: 16 * s,
          decoration: BoxDecoration(color: k.surface, border: Border(top: BorderSide(color: k.borderSubtle, width: 0.6))),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            Container(width: 6 * s, height: 6 * s, decoration: BoxDecoration(color: k.accentSecondary, borderRadius: BorderRadius.circular(2))),
            Container(width: 6 * s, height: 6 * s, decoration: BoxDecoration(color: k.navInactive.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(2))),
            Container(width: 11 * s, height: 11 * s, decoration: BoxDecoration(shape: BoxShape.circle, color: k.accent), child: Icon(Icons.add, size: 8 * s, color: k.onAccent)),
            Container(width: 6 * s, height: 6 * s, decoration: BoxDecoration(color: k.navInactive.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(2))),
            Container(width: 6 * s, height: 6 * s, decoration: BoxDecoration(color: k.navInactive.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(2))),
          ]),
        ),
      ]),
    );
  }
}

/// Applies a free or owned item (frame, theme or avatar). Returns true on success.
Future<bool> applyCosmetic(BuildContext context, WidgetRef ref, Cosmetic item) async {
  try {
    await ref.read(apiClientProvider).post<dynamic>('/v1/cosmetics/${item.id}/apply');
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiException.from(e).message)));
    return false;
  }
  if (item.kind == 'THEME') ref.read(appThemeProvider.notifier).apply({'slug': item.slug, 'metadata': item.metadata});
  ref.invalidate(cosmeticsProvider(item.kind));
  ref.invalidate(myProfileProvider);
  if (item.kind == 'AVATAR') ref.read(authProvider.notifier).refreshProfile().catchError((_) {});
  if (context.mounted) {
    final what = switch (item.kind) { 'THEME' => 'theme', 'AVATAR' => 'avatar', _ => 'frame' };
    showVduoToast(context, '${item.name} $what applied');
  }
  return true;
}

/// Figma 34 → 35: full-screen purchase review, then the purchase-complete screen.
Future<void> buyCosmetic(BuildContext context, WidgetRef ref, Cosmetic item) async {
  await context.push('/studio/purchase/${item.id}', extra: item);
  ref.invalidate(cosmeticsProvider(item.kind));
}

/// Figma "Gift Art": the tier sets the silhouette and colour, the glyph (Vuesax bold) the concept.
/// Entry rounded square · Standard indigo disc · Mid magenta hexagon · Advanced plum diamond with a
/// gold rim · Legendary gold 8-point badge with an indigo core. Drawn in code until the tier art is exported.
class GiftIcon extends StatelessWidget {
  const GiftIcon({super.key, required this.gift, this.size = 64});
  final GiftItem gift;
  final double size;

  static String glyphFor(String slug) {
    final s = slug.toLowerCase();
    bool has(String k) => s.contains(k);
    if (has('spark') || has('magic')) return 'magic-star-bold';
    if (has('heart') || has('love')) return 'heart-bold';
    if (s == 'gg' || has('emoji') || has('smile')) return 'emoji-happy-bold';
    if (has('thumb') || has('like')) return 'like-bold';
    if (has('clutch') || has('star')) return 'star-bold';
    if (has('replay') || has('repeat')) return 'repeat-bold';
    if (has('legend') || has('crown')) return 'crown-bold';
    if (has('diamond')) return 'diamonds-bold';
    if (has('coin')) return 'coin-bold';
    if (has('squad') || has('people') || has('team')) return 'people-bold';
    if (has('flash') || has('energy') || has('bolt')) return 'flash-circle-bold';
    if (has('shield') || has('guard')) return 'shield-tick-bold';
    if (has('cup') || has('trophy')) return 'cup-bold';
    if (has('flag')) return 'flag-bold';
    if (has('lamp') || has('idea') || has('genius')) return 'lamp-charge-bold';
    if (has('ticket')) return 'ticket-star-bold';
    return 'gift';
  }

  @override
  Widget build(BuildContext context) {
    final glyph = size * 0.367;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(alignment: Alignment.center, children: [
        Positioned.fill(child: CustomPaint(painter: _GiftArtPainter(gift.tier))),
        if (gift.iconUrl != null)
          SizedBox(width: glyph * 1.3, height: glyph * 1.3, child: NetImage(gift.iconUrl, fit: BoxFit.contain))
        else ...[
          Transform.translate(
            offset: Offset(0, size * 0.017),
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: size * 0.0125, sigmaY: size * 0.0125),
              child: VIcon(glyphFor(gift.slug), size: glyph, color: const Color(0x731A0833)),
            ),
          ),
          VIcon(glyphFor(gift.slug), size: glyph, color: Colors.white),
        ],
      ]),
    );
  }
}

class _GiftArtPainter extends CustomPainter {
  _GiftArtPainter(this.tier);
  final String tier;

  static Path _rounded(List<Offset> pts, double r) {
    final p = Path();
    for (var i = 0; i < pts.length; i++) {
      final v = pts[i];
      final prev = pts[(i - 1 + pts.length) % pts.length];
      final next = pts[(i + 1) % pts.length];
      Offset toward(Offset o) {
        final d = o - v;
        final len = d.distance;
        return v + d / len * math.min(r, len / 2);
      }

      final a = toward(prev);
      final b = toward(next);
      if (i == 0) {
        p.moveTo(a.dx, a.dy);
      } else {
        p.lineTo(a.dx, a.dy);
      }
      p.quadraticBezierTo(v.dx, v.dy, b.dx, b.dy);
    }
    return p..close();
  }

  static List<Offset> _polygon(Offset c, int n, double r, {double start = -math.pi / 2, double? inner}) => [
        for (var i = 0; i < (inner == null ? n : n * 2); i++)
          c +
              Offset.fromDirection(
                start + i * math.pi * 2 / (inner == null ? n : n * 2),
                inner != null && i.isOdd ? inner : r,
              ),
      ];

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = size.center(Offset.zero);
    final body = Rect.fromCenter(center: c, width: s * 0.84, height: s * 0.84);

    final (Path shape, List<Color> colors) = switch (tier) {
      'STANDARD' => (Path()..addOval(body), const [Color(0xFF9AA6FF), Color(0xFF5B5BE6), Color(0xFF2F2A9E)]),
      'MID' => (_rounded(_polygon(c, 6, s * 0.44), s * 0.08), const [Color(0xFFFF9BDE), Color(0xFFD03AB5), Color(0xFF7A1A78)]),
      'ADVANCED' => (_rounded(_polygon(c, 4, s * 0.46), s * 0.12), const [Color(0xFFC07ADF), Color(0xFF7E2E9C), Color(0xFF431257)]),
      'LEGENDARY' => (_rounded(_polygon(c, 8, s * 0.47, inner: s * 0.40, start: -math.pi / 2), s * 0.035), const [Color(0xFFFFE6A6), Color(0xFFE2B45A), Color(0xFF9A6A1E)]),
      _ => (Path()..addRRect(RRect.fromRectAndRadius(body, Radius.circular(s * 0.24))), const [Color(0xFFC9B2FF), Color(0xFFA176F5), Color(0xFF7C3AED)]),
    };

    // Glow
    canvas.drawPath(
      shape.shift(Offset(0, s * 0.05)),
      Paint()
        ..color = colors[1].withValues(alpha: 0.55)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.08),
    );
    // Body (135°)
    final bounds = shape.getBounds();
    canvas.drawPath(shape, Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors).createShader(bounds));

    if (tier == 'ADVANCED') {
      canvas.drawPath(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.035
          ..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFE6A6), Color(0xFFC98A2E), Color(0xFFF4D58D)]).createShader(bounds),
      );
    }
    if (tier == 'LEGENDARY') {
      final core = Rect.fromCircle(center: c, radius: s * 0.29);
      canvas.drawOval(core, Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF5A4FE0), Color(0xFF2A2380), Color(0xFF15114A)]).createShader(core));
      canvas.drawOval(
        core,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.02
          ..color = const Color(0xFFFFE6A6).withValues(alpha: 0.8),
      );
    }

    // Bevel: a soft inner edge.
    final inset = s * 0.05;
    final scale = (bounds.width - inset * 2) / bounds.width;
    final bevel = shape.transform((Matrix4.identity()
          ..translateByDouble(c.dx, c.dy, 0, 1)
          ..scaleByDouble(scale, scale, 1, 1)
          ..translateByDouble(-c.dx, -c.dy, 0, 1))
        .storage);
    canvas.drawPath(
      bevel,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, s * 0.018)
        ..color = Colors.white.withValues(alpha: 0.22),
    );
    // Gloss on the top half.
    canvas.save();
    canvas.clipPath(shape);
    canvas.drawRect(
      Rect.fromLTRB(bounds.left, bounds.top, bounds.right, bounds.center.dy),
      Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white.withValues(alpha: 0.30), Colors.white.withValues(alpha: 0)]).createShader(Rect.fromLTRB(bounds.left, bounds.top, bounds.right, bounds.center.dy)),
    );
    canvas.restore();
    // Rim highlight.
    canvas.drawPath(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: tier == 'ADVANCED' ? 0 : 0.30),
    );
  }

  @override
  bool shouldRepaint(_GiftArtPainter old) => old.tier != tier;
}
