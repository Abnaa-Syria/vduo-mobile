import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/valor_tokens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../ui/framed_avatar.dart';
import '../../ui/valor_button.dart';
import '../../ui/valor_chrome.dart';
import '../../ui/valor_sheets.dart';
import '../../ui/valor_widgets.dart';
import '../auth/auth_controller.dart';
import 'studio_widgets.dart';

/// The item passed as route extra, or looked up again from the frame / theme lists.
Cosmetic? _findCosmetic(WidgetRef ref, String id, Object? extra) {
  if (extra is Cosmetic && extra.id == id) {
    // Prefer the fresh copy (owned / active flags change after a purchase).
    final fresh = ref.watch(cosmeticsProvider(extra.kind)).value?.where((c) => c.id == id).firstOrNull;
    return fresh ?? extra;
  }
  for (final kind in const ['FRAME', 'THEME']) {
    final hit = ref.watch(cosmeticsProvider(kind)).value?.where((c) => c.id == id).firstOrNull;
    if (hit != null) return hit;
  }
  return null;
}

String _kindLabel(Cosmetic item) => item.kind == 'THEME' ? 'App theme' : 'Profile frame';

Widget _notFound(BuildContext context, String title) {
  final t = context.tokens;
  return Scaffold(
    backgroundColor: t.bg,
    body: Stack(children: [
      Center(child: StateMessage(title: title, actionLabel: 'Go back', onAction: () => context.pop())),
      const Positioned(top: 0, left: 0, right: 0, child: FlowTopBar(filled: true)),
    ]),
  );
}

/// Figma 34 / 34f — Review purchase (full screen), with the not-completed banner state.
class CosmeticPurchaseReviewScreen extends ConsumerStatefulWidget {
  const CosmeticPurchaseReviewScreen({super.key, required this.itemId, this.initial});
  final String itemId;
  final Cosmetic? initial;

  @override
  ConsumerState<CosmeticPurchaseReviewScreen> createState() => _CosmeticPurchaseReviewScreenState();
}

class _CosmeticPurchaseReviewScreenState extends ConsumerState<CosmeticPurchaseReviewScreen> {
  bool _busy = false;
  String? _error;
  String _txId = 'test-${newIdempotencyKey()}';
  String _key = newIdempotencyKey();

  Future<void> _pay(Cosmetic item) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // v1 test mode: no real payment. With store keys this becomes an App Store / Play purchase + receipt.
      await ref.read(apiClientProvider).post<Json>(
        '/v1/store/purchases',
        body: {'provider': 'TEST', 'productId': item.productId, 'transactionId': _txId},
        headers: {'Idempotency-Key': _key},
      );
      _done(item);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'ALREADY_OWNED') return _done(item);
      setState(() {
        _error = e.isNetwork ? 'Nothing was added to your collection. Try again.' : e.message;
        // A real failure: the next attempt is a new purchase.
        if (!e.isNetwork) {
          _txId = 'test-${newIdempotencyKey()}';
          _key = newIdempotencyKey();
        }
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _done(Cosmetic item) {
    ref.invalidate(cosmeticsProvider(item.kind));
    if (mounted) context.pushReplacement('/studio/purchase/${item.id}/done', extra: item);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final item = _findCosmetic(ref, widget.itemId, widget.initial);
    if (item == null) return _notFound(context, 'Item not available');
    final profile = ref.watch(myProfileProvider).value;
    final top = MediaQuery.paddingOf(context).top;
    final theme = item.kind == 'THEME';
    final price = 'SAR ${item.priceSar ?? '—'}';
    final frameStyle = FrameStyle.fromJson(item.frameJson);

    return Scaffold(
      backgroundColor: t.bg,
      body: Stack(children: [
        ListView(
          padding: EdgeInsets.fromLTRB(16, top + 56 + 16, 16, 24),
          children: [
            if (_error != null) ...[ValorBanner(title: 'Purchase not completed', message: _error), const SizedBox(height: 20)],
            SummaryCard(
              light: theme ? themeTokensOf(item).accent : frameStyle?.glow,
              art: theme
                  ? ClipRRect(borderRadius: BorderRadius.circular(10), child: SizedBox(width: 108, height: 108, child: OverflowBox(maxHeight: 200, alignment: Alignment.topCenter, child: Padding(padding: const EdgeInsets.only(top: 8), child: ThemeMockup(tokens: themeTokensOf(item), width: 64)))))
                  : FramedAvatar(url: profile?.avatarUrl, name: profile?.username ?? '', frame: frameStyle, size: 108, glow: false),
              title: item.name,
              caption: '${_kindLabel(item)} · Premium',
              footer: AvatarLine(label: 'For ${profile?.username ?? 'you'}', avatar: profile?.avatarUrl),
            ),
            const SizedBox(height: 20),
            DetailsCard(rows: [
              DetailRow('Item', '${item.name} · ${_kindLabel(item)}'),
              DetailRow('Price', price),
              const DetailRow('Ownership', 'Permanent'),
              DetailRow('Total', price, strong: true),
            ]),
            const SizedBox(height: 20),
            InfoNote(theme
                ? 'Yours permanently. Switch between your owned themes any time without paying again — only one theme is active at a time.'
                : 'Yours permanently. Switch between your owned frames any time without paying again — only one frame is active at a time.'),
            if (kDebugMode) ...[
              const SizedBox(height: 12),
              NoteRow('Test mode: no real payment is taken in this build.', color: t.goldText),
            ],
          ],
        ),
        const Positioned(top: 0, left: 0, right: 0, child: FlowTopBar(filled: true, title: 'Review purchase')),
      ]),
      bottomNavigationBar: ActionBar(children: [
        ValorButton(
          label: _error != null ? 'Review and try again' : 'Confirm purchase · $price',
          loading: _busy,
          onPressed: item.productId == null || item.owned ? null : () => _pay(item),
        ),
      ]),
    );
  }
}

/// Figma 35 (frame) / 35a (theme) — Purchase complete.
class CosmeticPurchaseDoneScreen extends ConsumerStatefulWidget {
  const CosmeticPurchaseDoneScreen({super.key, required this.itemId, this.initial});
  final String itemId;
  final Cosmetic? initial;

  @override
  ConsumerState<CosmeticPurchaseDoneScreen> createState() => _CosmeticPurchaseDoneScreenState();
}

class _CosmeticPurchaseDoneScreenState extends ConsumerState<CosmeticPurchaseDoneScreen> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final item = _findCosmetic(ref, widget.itemId, widget.initial);
    if (item == null) return _notFound(context, 'Item not available');
    final profile = ref.watch(myProfileProvider).value;
    final top = MediaQuery.paddingOf(context).top;
    final theme = item.kind == 'THEME';
    final frameStyle = FrameStyle.fromJson(item.frameJson);
    final k = theme ? themeTokensOf(item) : null;

    final hero = theme
        ? SuccessBurst(
            color: k!.accent,
            height: 228,
            child: SizedBox(width: 300, height: 214, child: ThemeFan(tokens: k, width: 300, side: 92, centre: 105.6, sideTop: 12, centreTop: 0)),
          )
        : SuccessBurst(
            color: frameStyle?.glow ?? t.accent,
            height: 228,
            child: FramedAvatar(url: profile?.avatarUrl, name: profile?.username ?? '', frame: frameStyle, size: 201.6, glow: false),
          );

    return Scaffold(
      backgroundColor: t.bg,
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, top + 68, 16, 24),
        children: [
          hero,
          const SizedBox(height: 24),
          Text('${item.name} is yours', textAlign: TextAlign.center, style: ValorText.screenTitle.copyWith(color: t.textPrimary)),
          const SizedBox(height: 8),
          Text('Owned permanently. Use it now or later.', textAlign: TextAlign.center, style: ValorText.body.copyWith(color: t.textSecondary)),
          const SizedBox(height: 24),
          DetailsCard(rows: [
            DetailRow('Item', '${item.name} · ${_kindLabel(item)}'),
            DetailRow('Paid', 'SAR ${item.priceSar ?? '—'}'),
            DetailRow('Status', '', strong: true, trailing: Text('Owned · permanent', style: ValorText.label.copyWith(color: t.successText, fontWeight: FontWeight.w600))),
          ]),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ValorButton(
              label: item.active ? 'In use' : 'Use now',
              loading: _busy,
              onPressed: item.active
                  ? null
                  : () async {
                      setState(() => _busy = true);
                      final ok = await applyCosmetic(context, ref, item);
                      if (!context.mounted) return;
                      setState(() => _busy = false);
                      if (ok) backToStudio(context);
                    },
            ),
            const SizedBox(height: 4),
            ValorButton(label: 'Back to Customization', variant: ValorButtonVariant.ghost, onPressed: () => backToStudio(context)),
          ]),
        ),
      ),
    );
  }
}

/// Figma 29a — Owned items: every frame and theme you can switch to for free.
class OwnedItemsScreen extends ConsumerWidget {
  const OwnedItemsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final framesAsync = ref.watch(cosmeticsProvider('FRAME'));
    final themesAsync = ref.watch(cosmeticsProvider('THEME'));
    final profile = ref.watch(myProfileProvider).value;
    bool mine(Cosmetic c) => c.owned || c.isFree;
    final frames = framesAsync.value?.where(mine).toList();
    final themes = themesAsync.value?.where(mine).toList();

    Widget group(String title) => SizedBox(
          height: 40,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(alignment: Alignment.centerLeft, child: Text(title, style: ValorText.sectionTitle.copyWith(color: t.textPrimary))),
          ),
        );

    String sub(Cosmetic c) {
      final kind = c.isFree ? (c.isDefault ? 'Default' : 'Free') : 'Premium';
      if (c.active) return '$kind · ${c.kind == 'THEME' ? 'in use now' : 'on your profile now'}';
      return c.isFree ? '$kind · switch any time' : '$kind · purchased';
    }

    Widget row(Cosmetic c) {
      final art = c.kind == 'THEME'
          ? Container(
              width: 68,
              height: 68,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: themeTokensOf(c).bg, borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0x24F7F3FF))),
              child: OverflowBox(maxHeight: 120, alignment: Alignment.topCenter, child: Padding(padding: const EdgeInsets.only(top: 8), child: ThemeMockup(tokens: themeTokensOf(c), width: 40))),
            )
          : FramedAvatar(url: profile?.avatarUrl, name: profile?.username ?? '', frame: FrameStyle.fromJson(c.frameJson), size: 68, glow: false);
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => context.push(c.kind == 'THEME' ? '/studio/themes/${c.id}' : '/studio/frames/${c.id}'),
            child: Ink(
              height: 88,
              padding: const EdgeInsets.fromLTRB(12, 0, 14, 0),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [t.cardTop, t.cardBottom]),
                border: Border.all(color: c.active ? const Color(0xB3B38BFF) : t.rimStart, width: c.active ? 1.5 : 1),
              ),
              child: Row(children: [
                art,
                const SizedBox(width: 14),
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ValorText.cardTitle.copyWith(color: t.textPrimary)),
                    const SizedBox(height: 6),
                    Text(sub(c), maxLines: 1, overflow: TextOverflow.ellipsis, style: ValorText.caption.copyWith(color: t.textMuted)),
                  ]),
                ),
                const SizedBox(width: 8),
                CosmeticBadge(item: c),
              ]),
            ),
          ),
        ),
      );
    }

    final error = framesAsync.error ?? themesAsync.error;
    return PinnedBackPage(
      onRefresh: () async {
        ref.invalidate(cosmeticsProvider);
        await ref.read(cosmeticsProvider('FRAME').future).then((_) {}, onError: (_) {});
      },
      children: [
        const StudioTitle('Owned items', subtitle: 'Everything here is yours permanently. Tap one to preview it and apply it — no charge.'),
        const SizedBox(height: 24),
        if (frames == null || themes == null)
          error != null
              ? PageError(
                  error: error,
                  onRetry: () {
                    ref.invalidate(cosmeticsProvider('FRAME'));
                    ref.invalidate(cosmeticsProvider('THEME'));
                  },
                )
              : const PageLoading()
        else ...[
          group('Frames · ${frames.length}'),
          const SizedBox(height: 8),
          for (final f in frames) row(f),
          const SizedBox(height: 12),
          group('Themes · ${themes.length}'),
          const SizedBox(height: 8),
          for (final th in themes) row(th),
        ],
      ],
    );
  }
}
