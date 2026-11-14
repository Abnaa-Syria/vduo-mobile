import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/theme/valor_tokens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../ui/valor_button.dart';
import '../../ui/valor_sheets.dart';
import '../../ui/valor_widgets.dart';
import '../auth/auth_controller.dart';

/// Status chip used across the studio: Active · Owned · Free · Premium.
class CosmeticBadge extends StatelessWidget {
  const CosmeticBadge({super.key, required this.item, this.showPrice = false});
  final Cosmetic item;
  final bool showPrice;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (IconData? icon, String label, Color fg, Color bg, Color border) = item.active
        ? (Icons.check_circle_rounded, 'Active', t.onAccent, t.accent, t.accent)
        : item.isFree
            ? (null, 'Free', t.successText, t.successText.withValues(alpha: 0.12), t.successText.withValues(alpha: 0.35))
            : item.owned
                ? (Icons.verified_rounded, 'Owned', t.textSecondary, t.surfaceRaised, t.borderSubtle)
                : (Icons.workspace_premium_rounded, showPrice && item.priceSar != null ? 'SAR ${item.priceSar}' : 'Premium', t.goldText, t.goldText.withValues(alpha: 0.12), t.goldText.withValues(alpha: 0.35));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10), border: Border.all(color: border)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 13, color: fg), const SizedBox(width: 4)],
        Text(label, style: ValorText.caption.copyWith(color: fg, fontWeight: FontWeight.w600)),
      ]),
    );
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
  final ValorTokens tokens;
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
          Row(children: [Text('VALOR', style: TextStyle(color: k.textPrimary, fontSize: 7 * s, fontWeight: FontWeight.w800)), const Spacer(), bar(14, c: k.accent)]),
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
      height: width * 1.72,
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
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${item.name} $what applied')));
  }
  return true;
}

/// Figma 34 → 35: review the purchase, pay (test store in v1), then offer to apply it.
Future<void> buyCosmetic(BuildContext context, WidgetRef ref, Cosmetic item) async {
  final bought = await showValorSheet<bool>(context, builder: (_) => _CosmeticPurchaseSheet(item: item));
  if (bought != true || !context.mounted) return;
  ref.invalidate(cosmeticsProvider(item.kind));
  final apply = await showValorSheet<bool>(
    context,
    builder: (sheet) => Column(children: [
      SheetHeading(
        icon: const SuccessMark(),
        overline: 'Purchase complete',
        title: '${item.name} is yours',
        message: 'It stays in your collection permanently. Apply it now or any time from the studio.',
      ),
      const SizedBox(height: 20),
      ValorButton(label: item.kind == 'THEME' ? 'Apply theme now' : 'Apply frame now', onPressed: () => Navigator.of(sheet).pop(true)),
      const SizedBox(height: 6),
      ValorButton(label: 'Later', variant: ValorButtonVariant.ghost, onPressed: () => Navigator.of(sheet).pop(false)),
    ]),
  );
  if (apply == true && context.mounted) await applyCosmetic(context, ref, item);
}

class _CosmeticPurchaseSheet extends ConsumerStatefulWidget {
  const _CosmeticPurchaseSheet({required this.item});
  final Cosmetic item;

  @override
  ConsumerState<_CosmeticPurchaseSheet> createState() => _CosmeticPurchaseSheetState();
}

class _CosmeticPurchaseSheetState extends ConsumerState<_CosmeticPurchaseSheet> {
  bool _busy = false;
  String? _error;
  late final String _txId = 'test-${newIdempotencyKey()}';
  late final String _key = newIdempotencyKey();

  Future<void> _pay() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // v1 test mode: no real payment. With store keys this becomes an App Store / Play purchase + receipt.
      await ref.read(apiClientProvider).post<Json>(
        '/v1/store/purchases',
        body: {'provider': 'TEST', 'productId': widget.item.productId, 'transactionId': _txId},
        headers: {'Idempotency-Key': _key},
      );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'ALREADY_OWNED') return Navigator.of(context).pop(true);
      setState(() => _error = e.isNetwork ? 'The connection dropped. You weren’t charged — try again.' : e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final item = widget.item;
    final kind = item.kind == 'THEME' ? 'theme' : 'frame';
    Widget row(String k, String v, {Color? color}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(children: [
            Expanded(child: Text(k, style: ValorText.secondary.copyWith(color: t.textSecondary))),
            Text(v, style: ValorText.label.copyWith(color: color ?? t.textPrimary)),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SheetHeading(overline: 'Purchase review', title: '${item.name} · Premium $kind'),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: t.glassStroke)),
        child: Column(children: [
          row('Item', item.name),
          Divider(height: 1, color: t.glassStroke),
          row('Ownership', 'Yours permanently'),
          Divider(height: 1, color: t.glassStroke),
          row('Total', 'SAR ${item.priceSar ?? '—'}', color: t.accentText),
        ]),
      ),
      const SizedBox(height: 12),
      Row(children: [
        Icon(Icons.science_outlined, size: 16, color: t.goldText),
        const SizedBox(width: 6),
        Expanded(child: Text('Test store — no real payment is taken in this build.', style: ValorText.caption.copyWith(color: t.textMuted))),
      ]),
      if (_error != null) ...[
        const SizedBox(height: 10),
        Text(_error!, style: ValorText.caption.copyWith(color: ValorTokens.error)),
      ],
      const SizedBox(height: 16),
      ValorButton(label: 'Pay SAR ${item.priceSar ?? ''}', loading: _busy, onPressed: item.productId == null ? null : _pay),
      const SizedBox(height: 6),
      ValorButton(label: 'Cancel', variant: ValorButtonVariant.ghost, onPressed: () => Navigator.of(context).pop(false)),
    ]);
  }
}

/// Glossy gift / sticker tile (Figma "Gift icon"): gifts are rounded squares, stickers are discs.
class GiftIcon extends StatelessWidget {
  const GiftIcon({super.key, required this.gift, this.size = 64});
  final GiftItem gift;
  final double size;

  static IconData iconFor(String slug) => switch (slug) {
        'spark' => Icons.auto_awesome_rounded,
        'heart' => Icons.favorite_rounded,
        'gg' => Icons.sentiment_very_satisfied_rounded,
        'thumbs-up' || 'thumbs_up' || 'thumbsup' => Icons.thumb_up_rounded,
        'clutch' => Icons.stars_rounded,
        'replay' => Icons.replay_rounded,
        'legend' => Icons.diamond_rounded,
        'coin-drop' => Icons.toll_rounded,
        'gift-box' => Icons.card_giftcard_rounded,
        'crown' => Icons.workspace_premium_rounded,
        'fire' => Icons.local_fire_department_rounded,
        _ => Icons.redeem_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final legendary = gift.tier == 'LEGENDARY' || gift.tier == 'ADVANCED';
    final colors = legendary
        ? const [Color(0xFFF4D58D), Color(0xFFC98A2E), Color(0xFF7A4A12)]
        : gift.sticker
            ? const [Color(0xFF8F86FF), Color(0xFF5B46E0), Color(0xFF3A2A9E)]
            : const [Color(0xFFC39BFF), Color(0xFF8B4CF0), Color(0xFF5A26B8)];
    final radius = gift.sticker ? size / 2 : size * 0.28;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
              boxShadow: [BoxShadow(color: colors[1].withValues(alpha: 0.55), blurRadius: size * 0.35, offset: Offset(0, size * 0.1))],
              border: Border.all(color: Colors.white.withValues(alpha: 0.35), width: 1),
            ),
          ),
        ),
        // Inner bevel + top gloss.
        Positioned.fill(
          child: Padding(
            padding: EdgeInsets.all(size * 0.09),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(radius * 0.8),
                border: Border.all(color: Colors.white.withValues(alpha: 0.22), width: 1),
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.center, colors: [Colors.white.withValues(alpha: 0.28), Colors.white.withValues(alpha: 0)]),
              ),
            ),
          ),
        ),
        Center(
          child: gift.iconUrl != null
              ? SizedBox(width: size * 0.55, height: size * 0.55, child: NetImage(gift.iconUrl, fit: BoxFit.contain))
              : Icon(iconFor(gift.slug), size: size * 0.46, color: Colors.white, shadows: [Shadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 6, offset: const Offset(0, 2))]),
        ),
      ]),
    );
  }
}
