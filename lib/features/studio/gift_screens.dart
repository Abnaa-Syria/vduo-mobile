import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/valor_tokens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../ui/screen_header.dart';
import '../../ui/valor_button.dart';
import '../../ui/valor_sheets.dart';
import '../../ui/valor_widgets.dart';
import '../auth/auth_controller.dart';
import 'studio_widgets.dart';

/// Who a gift goes to: a player's profile, or one side of a live (anonymous) battle.
class GiftTarget {
  const GiftTarget.player(this.playerId) : battleId = null, side = null;
  const GiftTarget.battle(this.battleId, this.side) : playerId = null;

  final String? playerId;
  final String? battleId;
  final String? side;

  bool get isBattle => battleId != null;
  Map<String, dynamic> get body => isBattle ? {'battleId': battleId, 'side': side} : {'recipientId': playerId};
  String get query => isBattle ? 'battle=$battleId&side=$side' : 'to=$playerId';

  static GiftTarget? fromQuery(Map<String, String> q) {
    if (q['to'] != null) return GiftTarget.player(q['to']!);
    if (q['battle'] != null && (q['side'] == 'A' || q['side'] == 'B')) return GiftTarget.battle(q['battle']!, q['side']!);
    return null;
  }
}

/// Name and picture of the recipient (battle clips stay anonymous).
({String name, String? avatar, String? sub}) _recipient(WidgetRef ref, GiftTarget target) {
  if (target.isBattle) return (name: 'Clip ${target.side}', avatar: null, sub: 'Anonymous until voting ends');
  final p = ref.watch(playerProfileProvider(target.playerId!)).value;
  return (name: p?.username ?? 'Player', avatar: p?.avatarUrl, sub: p == null || p.games.isEmpty ? null : p.games.take(2).map((g) => g.name).join('\n'));
}

Widget _recipientAvatar(BuildContext context, GiftTarget target, String name, String? avatar, {double size = 44}) {
  final t = context.tokens;
  if (target.isBattle) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [t.ctaStart, t.ctaEnd])),
      child: Text(target.side!, style: ValorText.cardTitle.copyWith(color: t.onAccent, fontWeight: FontWeight.w700)),
    );
  }
  return ValorAvatar(url: avatar, name: name, size: size);
}

/// Figma 24 — gift catalog by tier.
class GiftCatalogScreen extends ConsumerStatefulWidget {
  const GiftCatalogScreen({super.key, required this.target});
  final GiftTarget target;

  @override
  ConsumerState<GiftCatalogScreen> createState() => _GiftCatalogScreenState();
}

class _GiftCatalogScreenState extends ConsumerState<GiftCatalogScreen> {
  final _keys = <String, GlobalKey>{};
  String? _tier;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final async = ref.watch(giftCatalogProvider);
    final r = _recipient(ref, widget.target);
    final tiers = (async.value ?? const <GiftTier>[]).where((x) => x.items.isNotEmpty).toList();
    _tier ??= tiers.firstOrNull?.tier;

    return Scaffold(
      backgroundColor: t.bg,
      body: ListView(
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 24),
        children: [
          const ScreenHeader(title: 'Send a Gift', subtitle: 'Gifts add popularity to the player you send them to. They never count as votes or change a result.'),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: t.glassStroke)),
              child: Row(children: [
                _recipientAvatar(context, widget.target, r.name, r.avatar),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Sending to', style: ValorText.caption.copyWith(color: t.textMuted)),
                    Text(r.name, style: ValorText.label.copyWith(color: t.textPrimary)),
                  ]),
                ),
                if (r.sub != null) Text(r.sub!, textAlign: TextAlign.right, style: ValorText.caption.copyWith(color: t.textSecondary)),
              ]),
            ),
          ),
          if (widget.target.isBattle)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Text('Battle gifts reach the player when voting ends, so the battle stays anonymous.', style: ValorText.caption.copyWith(color: t.textMuted)),
            ),
          const SizedBox(height: 16),
          if (tiers.isNotEmpty)
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: tiers.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final tier = tiers[i];
                  final on = tier.tier == _tier;
                  return ChoiceChip(
                    label: Text(tier.label),
                    selected: on,
                    showCheckmark: false,
                    labelStyle: ValorText.label.copyWith(color: on ? t.onAccent : t.textPrimary),
                    selectedColor: t.accent,
                    backgroundColor: t.surface,
                    side: BorderSide(color: on ? t.accent : t.borderSubtle),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(t.radiusControl)),
                    onSelected: (_) {
                      setState(() => _tier = tier.tier);
                      final ctx = _keys[tier.tier]?.currentContext;
                      if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
                    },
                  );
                },
              ),
            ),
          ...async.when(
            loading: () => [const PageLoading()],
            error: (e, _) => [PageError(error: e, onRetry: () => ref.invalidate(giftCatalogProvider))],
            data: (_) => [
              for (final tier in tiers) ...[
                Padding(
                  key: _keys.putIfAbsent(tier.tier, GlobalKey.new),
                  padding: const EdgeInsets.fromLTRB(16, 22, 16, 10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${tier.label} gifts', style: ValorText.sectionTitle.copyWith(color: t.textPrimary)),
                    if (tier.items.first.priceSar != null)
                      Text('SAR ${tier.items.first.priceSar} each · +${tier.items.first.popularityValue ?? 0} popularity to the recipient', style: ValorText.caption.copyWith(color: t.textMuted)),
                  ]),
                ),
                SizedBox(
                  height: 206,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: tier.items.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (_, i) => _GiftCard(gift: tier.items[i], target: widget.target),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _GiftCard extends StatelessWidget {
  const _GiftCard({required this.gift, required this.target});
  final GiftItem gift;
  final GiftTarget target;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Opacity(
      opacity: gift.available ? 1 : 0.5,
      child: GestureDetector(
        onTap: gift.available ? () => context.push('/gifts/send?${target.query}', extra: gift) : null,
        child: Container(
          width: 124,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [t.surfaceRaised, t.surface]),
            border: Border.all(color: t.glassStroke),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: GiftIcon(gift: gift, size: 64)),
            const SizedBox(height: 12),
            Text(gift.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ValorText.label.copyWith(color: t.textPrimary)),
            Text(gift.sticker ? 'Sticker' : 'Gift', style: ValorText.caption.copyWith(color: t.textMuted)),
            const Spacer(),
            Divider(height: 10, color: t.glassStroke),
            Text(gift.priceSar == null ? 'Soon' : 'SAR ${gift.priceSar}', style: ValorText.label.copyWith(color: t.textPrimary)),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(color: t.accentTint, borderRadius: BorderRadius.circular(8)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.thumb_up_alt_rounded, size: 11, color: t.accentSecondary),
                const SizedBox(width: 3),
                Text('+${gift.popularityValue ?? 0}', style: ValorText.caption.copyWith(color: t.accentText, fontSize: 11)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Figma 25 → 26 → 27 — gift details, pay, sent.
class SendGiftScreen extends ConsumerStatefulWidget {
  const SendGiftScreen({super.key, required this.gift, required this.target});
  final GiftItem gift;
  final GiftTarget target;

  @override
  ConsumerState<SendGiftScreen> createState() => _SendGiftScreenState();
}

class _SendGiftScreenState extends ConsumerState<SendGiftScreen> {
  int _qty = 1;
  bool _busy = false;
  String? _error;
  Map<String, dynamic>? _sent;
  late String _txId = 'test-${newIdempotencyKey()}';
  late String _key = newIdempotencyKey();

  Future<void> _send() async {
    final ok = await showValorSheet<bool>(context, builder: (sheet) {
      final t = sheet.tokens;
      final total = ((double.tryParse(widget.gift.priceSar ?? '') ?? 0) * _qty).toStringAsFixed(2);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SheetHeading(overline: 'Send gift review', title: '${_qty > 1 ? '$_qty× ' : ''}${widget.gift.name} · SAR $total'),
        const SizedBox(height: 10),
        Row(children: [
          Icon(Icons.science_outlined, size: 16, color: t.goldText),
          const SizedBox(width: 6),
          Expanded(child: Text('Test store — no real payment is taken in this build.', style: ValorText.caption.copyWith(color: t.textMuted))),
        ]),
        const SizedBox(height: 16),
        ValorButton(label: 'Pay SAR $total', onPressed: () => Navigator.of(sheet).pop(true)),
        const SizedBox(height: 6),
        ValorButton(label: 'Cancel', variant: ValorButtonVariant.ghost, onPressed: () => Navigator.of(sheet).pop(false)),
      ]);
    });
    if (ok != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await ref.read(apiClientProvider).post<Json>(
        '/v1/store/purchases',
        body: {'provider': 'TEST', 'productId': widget.gift.productId, 'transactionId': _txId, 'quantity': _qty, 'gift': widget.target.body},
        headers: {'Idempotency-Key': _key},
      );
      if (!widget.target.isBattle) ref.invalidate(playerProfileProvider(widget.target.playerId!));
      ref.invalidate(transactionsProvider);
      if (mounted) setState(() => _sent = (res['gift'] as Map?)?.cast<String, dynamic>() ?? {});
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.isNetwork ? 'The connection dropped. You weren’t charged — try again.' : e.message;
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

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final g = widget.gift;
    final r = _recipient(ref, widget.target);
    final top = MediaQuery.paddingOf(context).top;
    final sent = _sent;
    Widget row(String a, Widget b) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(children: [Expanded(child: Text(a, style: ValorText.secondary.copyWith(color: t.textSecondary))), b]),
        );
    Widget val(String s, {Color? color, TextStyle? style}) => Text(s, style: (style ?? ValorText.label).copyWith(color: color ?? t.textPrimary));
    final tierLabel = '${g.tier[0]}${g.tier.substring(1).toLowerCase()} ${g.sticker ? 'sticker' : 'gift'}';

    final hero = SizedBox(
      height: 240,
      child: Stack(alignment: Alignment.center, children: [
        if (sent != null)
          Container(width: 240, height: 240, decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [t.accent.withValues(alpha: 0.45), t.accent.withValues(alpha: 0)]))),
        Positioned(bottom: 30, child: Container(width: 120, height: 18, decoration: BoxDecoration(borderRadius: BorderRadius.circular(60), boxShadow: [BoxShadow(color: t.accent.withValues(alpha: 0.5), blurRadius: 30)]))),
        TweenAnimationBuilder<double>(
          key: ValueKey(sent != null),
          tween: Tween(begin: sent != null ? 0.6 : 1, end: 1),
          duration: const Duration(milliseconds: 520),
          curve: Curves.elasticOut,
          builder: (_, s, child) => Transform.scale(scale: s, child: child),
          child: GiftIcon(gift: g, size: 132),
        ),
      ]),
    );

    if (sent != null) {
      final pop = (sent['recipientPopularity'] as Map?)?.cast<String, dynamic>();
      final total = ((double.tryParse(g.priceSar ?? '') ?? 0) * _qty).toStringAsFixed(2);
      return Scaffold(
        backgroundColor: t.bg,
        body: ListView(padding: EdgeInsets.fromLTRB(16, top + 40, 16, 24), children: [
          hero,
          Text('Gift sent', textAlign: TextAlign.center, style: ValorText.screenTitle.copyWith(color: t.textPrimary)),
          const SizedBox(height: 6),
          Text(
            widget.target.isBattle ? 'It reaches the player behind clip ${widget.target.side} when voting ends.' : '${r.name} received your ${_qty > 1 ? '$_qty× ' : ''}${g.name}.',
            textAlign: TextAlign.center,
            style: ValorText.body.copyWith(color: t.textSecondary),
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: t.glassStroke)),
            child: Column(children: [
              row('Gift', val('${g.name} · ${g.tier[0]}${g.tier.substring(1).toLowerCase()}')),
              Divider(height: 1, color: t.glassStroke),
              row('Paid', val('SAR $total')),
              Divider(height: 1, color: t.glassStroke),
              if (pop != null)
                row('${r.name}’s popularity', val('${formatCount((pop['before'] as num).toInt())} → ${formatCount((pop['after'] as num).toInt())}', style: ValorText.cardTitle))
              else
                row('Popularity', val('+${sent['popularity'] ?? 0} when voting ends', color: t.accentText)),
            ]),
          ),
        ]),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (!widget.target.isBattle)
                ValorButton(
                  label: 'View ${r.name}’s profile',
                  onPressed: () {
                    // The catalog is opened from the player's profile: go back past it.
                    final router = GoRouter.of(context);
                    router.pop();
                    if (router.canPop()) router.pop();
                  },
                )
              else
                ValorButton(label: 'Back to the battle', onPressed: () => context.pop()),
              const SizedBox(height: 4),
              ValorButton(label: 'Send another gift', variant: ValorButtonVariant.ghost, onPressed: () => context.pop()),
            ]),
          ),
        ),
      );
    }

    final unit = double.tryParse(g.priceSar ?? '') ?? 0;
    return Scaffold(
      backgroundColor: t.bg,
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, top, 16, 24),
        children: [
          Align(alignment: Alignment.centerLeft, child: IconButton(onPressed: () => context.pop(), icon: Icon(Icons.chevron_left_rounded, color: t.textPrimary, size: 30), tooltip: 'Back')),
          hero,
          Text(g.name, textAlign: TextAlign.center, style: ValorText.screenTitle.copyWith(color: t.textPrimary)),
          const SizedBox(height: 8),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: t.accentTint, borderRadius: BorderRadius.circular(10)),
              child: Text(tierLabel, style: ValorText.caption.copyWith(color: t.accentText)),
            ),
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: t.glassStroke)),
            child: Column(children: [
              row('Price', val('SAR ${(unit * _qty).toStringAsFixed(2)}')),
              Divider(height: 1, color: t.glassStroke),
              row(
                'Quantity',
                Row(mainAxisSize: MainAxisSize.min, children: [
                  _QtyButton(icon: Icons.remove_rounded, onTap: _qty > 1 ? () => setState(() => _qty--) : null),
                  SizedBox(width: 34, child: Text('$_qty', textAlign: TextAlign.center, style: ValorText.cardTitle.copyWith(color: t.textPrimary))),
                  _QtyButton(icon: Icons.add_rounded, onTap: _qty < 10 ? () => setState(() => _qty++) : null),
                ]),
              ),
              Divider(height: 1, color: t.glassStroke),
              row('Popularity for ${r.name}', val('+${(g.popularityValue ?? 0) * _qty}', color: t.accentText)),
              Divider(height: 1, color: t.glassStroke),
              row('Sending to', Row(mainAxisSize: MainAxisSize.min, children: [_recipientAvatar(context, widget.target, r.name, r.avatar, size: 28), const SizedBox(width: 8), val(r.name)])),
            ]),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: t.accentTintSoft, borderRadius: BorderRadius.circular(16), border: Border.all(color: t.accentStroke)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.info_outline_rounded, size: 18, color: t.accentSecondary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'The popularity goes to ${r.name}, not to you. Gifts don’t count as votes, can’t change a battle result and can’t be exchanged.',
                  style: ValorText.caption.copyWith(color: t.textSecondary, height: 1.4),
                ),
              ),
            ]),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: ValorText.caption.copyWith(color: ValorTokens.error)),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: ValorButton(label: 'Continue to send', loading: _busy, onPressed: g.productId == null ? null : _send),
        ),
      ),
    );
  }
}

class _QtyButton extends StatelessWidget {
  const _QtyButton({required this.icon, this.onTap});
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      color: t.surfaceRaised,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide(color: t.borderSubtle)),
      child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(10), child: SizedBox(width: 32, height: 32, child: Icon(icon, size: 18, color: onTap == null ? t.disabledText : t.textPrimary))),
    );
  }
}

/// Figma 17 — my popularity and the gifts I collected.
class PopularityScreen extends ConsumerStatefulWidget {
  const PopularityScreen({super.key});

  @override
  ConsumerState<PopularityScreen> createState() => _PopularityScreenState();
}

class _PopularityScreenState extends ConsumerState<PopularityScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final async = ref.watch(popularityProvider);
    final p = async.value;
    final items = p == null
        ? const <CollectedGift>[]
        : switch (_tab) {
            1 => p.collection.where((c) => !c.gift.sticker).toList(),
            2 => p.collection.where((c) => c.gift.sticker).toList(),
            _ => p.collection,
          };
    final fromFriends = p?.sources['REFERRAL'] ?? 0;
    final fromGifts = p?.sources['GIFT'] ?? 0;

    return Scaffold(
      backgroundColor: t.bg,
      body: RefreshIndicator(
        color: t.accentSecondary,
        backgroundColor: t.surfaceRaised,
        onRefresh: () async {
          ref.invalidate(popularityProvider);
          await ref.read(popularityProvider.future).then((_) {}, onError: (_) {});
        },
        child: ListView(
          padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 24),
          children: [
            const ScreenHeader(title: 'Popularity & gifts'),
            const SizedBox(height: 16),
            if (p == null)
              async.hasError ? PageError(error: async.error!, onRetry: () => ref.invalidate(popularityProvider)) : const PageLoading()
            else ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SignatureSurface(
                  radius: 28,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Container(width: 32, height: 32, decoration: BoxDecoration(color: t.accentTint, borderRadius: BorderRadius.circular(10)), child: Icon(Icons.thumb_up_alt_rounded, size: 17, color: t.accentSecondary)),
                        const SizedBox(width: 10),
                        Text('POPULARITY POINTS', style: ValorText.overline.copyWith(color: t.textSecondary)),
                      ]),
                      const SizedBox(height: 10),
                      Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, runSpacing: 6, children: [
                        Text(formatCount(p.popularity), style: ValorText.hero.copyWith(color: t.textPrimary, fontSize: 48, height: 1.1)),
                        if (fromFriends > 0) _Pill('+$fromFriends from friends joined'),
                        if (fromGifts > 0) _Pill('+$fromGifts from gifts'),
                      ]),
                      const SizedBox(height: 10),
                      Row(children: [
                        Icon(Icons.visibility_outlined, size: 16, color: t.textMuted),
                        const SizedBox(width: 6),
                        Text('Always public on your profile', style: ValorText.caption.copyWith(color: t.textMuted)),
                      ]),
                    ]),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 26, 16, 6),
                child: Row(children: [
                  Expanded(child: Text('Gifts & stickers', style: ValorText.sectionTitle.copyWith(color: t.textPrimary))),
                  Text('${p.collected} collected', style: ValorText.caption.copyWith(color: t.textMuted)),
                ]),
              ),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: TextTabs(tabs: const ['All', 'Gifts', 'Stickers'], index: _tab, onChanged: (i) => setState(() => _tab = i))),
              const SizedBox(height: 12),
              if (items.isEmpty)
                StateMessage(icon: Icons.card_giftcard_rounded, title: _tab == 2 ? 'No stickers yet' : 'No gifts yet', message: 'Gifts from other players show up here and add to your popularity.')
              else
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.86,
                  children: [
                    for (final c in items)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [t.surfaceRaised, t.surface]),
                          border: Border.all(color: t.glassStroke),
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            GiftIcon(gift: c.gift, size: 46),
                            const Spacer(),
                            Text('×${c.count}', style: ValorText.label.copyWith(color: t.textPrimary)),
                          ]),
                          const Spacer(),
                          Text(c.gift.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ValorText.label.copyWith(color: t.textPrimary)),
                          Text(c.gift.sticker ? 'Sticker' : 'Gift', style: ValorText.caption.copyWith(color: t.textMuted)),
                        ]),
                      ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: t.accentTint, borderRadius: BorderRadius.circular(10), border: Border.all(color: t.accentStroke)),
      child: Text(text, style: ValorText.caption.copyWith(color: t.accentText)),
    );
  }
}
