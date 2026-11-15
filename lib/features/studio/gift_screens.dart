import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/valor_tokens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../ui/valor_button.dart';
import '../../ui/valor_chrome.dart';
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

typedef _Recipient = ({String name, String short, String label, String? avatar, String? sub});

/// Name and picture of the recipient (battle clips stay anonymous).
_Recipient _recipient(WidgetRef ref, GiftTarget target) {
  if (target.isBattle) {
    final game = ref.watch(battleProvider(target.battleId!)).value?.game.name;
    return (name: 'Clip ${target.side} · anonymous', short: 'Clip ${target.side}', label: game == null ? 'Sending to' : 'Sending to · $game battle', avatar: null, sub: 'Identity\nhidden');
  }
  final p = ref.watch(playerProfileProvider(target.playerId!)).value;
  final name = p?.username ?? 'Player';
  return (name: name, short: name, label: 'Sending to', avatar: p?.avatarUrl, sub: p == null || p.games.isEmpty ? null : p.games.take(2).map((g) => g.name).join('\n'));
}

/// Player avatar, or Figma "Avatar/Anonymous" for a battle clip.
Widget _recipientAvatar(BuildContext context, GiftTarget target, String name, String? avatar, {double size = 44}) {
  final t = context.tokens;
  if (target.isBattle) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: t.surfaceRaised,
        border: Border.all(color: t.borderSubtle),
      ),
      child: Center(
        child: VIcon('user', size: size / 2, color: t.textSecondary),
      ),
    );
  }
  return ValorAvatar(url: avatar, name: name, size: size);
}

String _tierLabel(GiftItem g) => '${g.tier[0]}${g.tier.substring(1).toLowerCase()} ${g.sticker ? 'sticker' : 'gift'}';

String _money(double v) => v.toStringAsFixed(2);

/// "+1" reward pill (accent-tint-strong, radius 8, like-bold 12).
class _RewardPill extends StatelessWidget {
  const _RewardPill(this.text, {this.gold = false});
  final String text;
  final bool gold;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    const goldColor = Color(0xFFDDBB76);
    final fg = gold ? goldColor : t.accentText;
    return Container(
      padding: gold ? const EdgeInsets.fromLTRB(8, 3, 10, 3) : const EdgeInsets.fromLTRB(7, 2, 8, 2),
      decoration: BoxDecoration(color: gold ? const Color(0x2EE8C27A) : t.accentTintStrong, borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          VIcon('like-bold', size: 12, color: gold ? goldColor : t.accentSecondary),
          const SizedBox(width: 3),
          Text(text, style: ValorText.caption.copyWith(color: fg)),
        ],
      ),
    );
  }
}

/// Figma 24 / 24b — gift catalog by tier.
class GiftCatalogScreen extends ConsumerStatefulWidget {
  const GiftCatalogScreen({super.key, required this.target});
  final GiftTarget target;

  @override
  ConsumerState<GiftCatalogScreen> createState() => _GiftCatalogScreenState();
}

class _GiftCatalogScreenState extends ConsumerState<GiftCatalogScreen> {
  final _keys = <String, GlobalKey>{};
  String? _tier;

  String _tierSubtitle(GiftTier tier) {
    final prices = tier.items.map((g) => double.tryParse(g.priceSar ?? '')).whereType<double>().toList()..sort();
    final pops = tier.items.map((g) => g.popularityValue).whereType<int>().toList()..sort();
    if (prices.isEmpty) {
      final pop = pops.isEmpty ? '' : ' · +${pops.first}${pops.last != pops.first ? ' to +${pops.last}' : ''} popularity';
      return 'Item prices coming soon$pop';
    }
    final price = prices.first == prices.last ? 'SAR ${_money(prices.first)} each' : 'SAR ${_money(prices.first)}–${_money(prices.last)}';
    final pop = pops.isEmpty
        ? ''
        : pops.first == pops.last
        ? ' · +${pops.first} popularity to the recipient'
        : ' · +${pops.first} to +${pops.last} popularity';
    final pending = tier.items.any((g) => g.priceSar == null) ? ' · some prices coming soon' : '';
    return '$price$pop$pending';
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final async = ref.watch(giftCatalogProvider);
    final r = _recipient(ref, widget.target);
    final tiers = (async.value ?? const <GiftTier>[]).where((x) => x.items.isNotEmpty).toList();
    _tier ??= tiers.firstOrNull?.tier;

    return PinnedBackPage(
      children: [
        const StudioTitle('Send a Gift', hero: true, subtitle: 'Gifts add popularity to the player you send them to. They never count as votes or change a result.'),
        const SizedBox(height: 20),
        // Recipient card
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: t.borderSubtle),
            ),
            child: Row(
              children: [
                _recipientAvatar(context, widget.target, r.name, r.avatar, size: widget.target.isBattle ? 48 : 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ValorText.caption.copyWith(color: t.textMuted),
                      ),
                      Text(
                        r.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ValorText.label.copyWith(color: t.textPrimary),
                      ),
                    ],
                  ),
                ),
                if (r.sub != null) ...[
                  const SizedBox(width: 12),
                  Text(
                    r.sub!,
                    textAlign: TextAlign.right,
                    style: ValorText.caption.copyWith(color: t.textMuted),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        if (tiers.isNotEmpty)
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: tiers.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                final tier = tiers[i];
                final on = tier.tier == _tier;
                return Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      setState(() => _tier = tier.tier);
                      final ctx = _keys[tier.tier]?.currentContext;
                      if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
                    },
                    child: Ink(
                      height: 44,
                      padding: const EdgeInsets.fromLTRB(14, 0, 16, 0),
                      decoration: BoxDecoration(
                        color: on ? t.accent : t.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: on ? null : Border.all(color: t.borderSubtle),
                      ),
                      child: Center(
                        child: Text(tier.label, style: ValorText.label.copyWith(color: on ? t.onAccent : t.textSecondary)),
                      ),
                    ),
                  ),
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
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${tier.label} gifts', style: ValorText.sectionTitle.copyWith(color: t.textPrimary)),
                    const SizedBox(height: 2),
                    Text(_tierSubtitle(tier), style: ValorText.caption.copyWith(color: t.textMuted)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: tier.tier == 'LEGENDARY'
                    ? Column(
                        children: [
                          for (final (i, g) in tier.items.indexed) ...[if (i > 0) const SizedBox(height: 15), _LegendaryCard(gift: g, target: widget.target)],
                        ],
                      )
                    : LayoutBuilder(
                        builder: (_, c) {
                          final w = (c.maxWidth - 30) / 3;
                          return Wrap(
                            spacing: 15,
                            runSpacing: 15,
                            children: [for (final g in tier.items) _GiftCard(gift: g, target: widget.target, width: w)],
                          );
                        },
                      ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// Figma gift card: 109×192, 24/24/24 + bl12, art 84, name, type, divider, price, reward pill.
/// Pending (no price yet): 148 tall, not tappable, full opacity.
class _GiftCard extends StatelessWidget {
  const _GiftCard({required this.gift, required this.target, required this.width});
  final GiftItem gift;
  final GiftTarget target;
  final double width;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final ready = gift.available && gift.priceSar != null;
    final br = ContentCard.corners(Corner.bottomLeft, radius: 24);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: br,
        onTap: ready ? () => context.push('/gifts/send?${target.query}', extra: gift) : null,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: ready ? 192 : 148),
          child: Ink(
            width: width,
            decoration: BoxDecoration(
              borderRadius: br,
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [t.cardTop, t.cardBottom]),
              border: Border.all(color: t.rimStart),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 7, 12, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(child: GiftIcon(gift: gift, size: 84)),
                  const SizedBox(height: 8),
                  Text(
                    gift.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ValorText.label.copyWith(color: t.textPrimary),
                  ),
                  Text(gift.sticker ? 'Sticker' : 'Gift', style: ValorText.caption.copyWith(color: t.textMuted)),
                  if (ready) ...[
                    const SizedBox(height: 6),
                    Divider(height: 1, thickness: 1, color: t.borderSubtle),
                    const SizedBox(height: 7),
                    Text('SAR ${gift.priceSar}', style: ValorText.label.copyWith(color: t.textPrimary)),
                    const SizedBox(height: 2),
                    _RewardPill('+${gift.popularityValue ?? 0}'),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Figma Legendary card: full width, 196 tall, 28/tr12/28/28, gold rim, art 162, text at x189.
class _LegendaryCard extends StatelessWidget {
  const _LegendaryCard({required this.gift, required this.target});
  final GiftItem gift;
  final GiftTarget target;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final ready = gift.available && gift.priceSar != null;
    final br = ContentCard.corners(Corner.topRight);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: br,
        onTap: ready ? () => context.push('/gifts/send?${target.query}', extra: gift) : null,
        child: Ink(
          height: 196,
          decoration: BoxDecoration(
            borderRadius: br,
            border: Border.all(color: const Color(0x99E8C27A)),
            gradient: const LinearGradient(begin: Alignment(-0.8, -1), end: Alignment(0.8, 1), stops: [0, 0.357, 0.714], colors: [Color(0xFF2B2236), Color(0xFF1A1230), Color(0xFF110F1A)]),
          ),
          child: ClipRRect(
            borderRadius: br,
            child: Stack(
              children: [
                Positioned(
                  left: -41,
                  top: -21,
                  width: 220,
                  height: 200,
                  child: const IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(gradient: RadialGradient(colors: [Color(0x55E8C27A), Color(0x00E8C27A)])),
                    ),
                  ),
                ),
                Positioned(left: 7, top: 16, child: GiftIcon(gift: gift, size: 162)),
                Positioned(
                  left: 189,
                  right: 16,
                  top: 0,
                  bottom: 0,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        gift.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ValorText.screenTitle.copyWith(color: t.textPrimary),
                      ),
                      Text('Legendary ${gift.sticker ? 'sticker' : 'gift'}', style: ValorText.caption.copyWith(color: t.textMuted)),
                      const SizedBox(height: 10),
                      Divider(height: 1, thickness: 1, color: t.borderSubtle),
                      const SizedBox(height: 10),
                      Text(ready ? 'SAR ${gift.priceSar}' : 'Price coming soon', style: (ready ? ValorText.sectionTitle : ValorText.label).copyWith(color: t.textPrimary)),
                      if (gift.popularityValue != null) ...[const SizedBox(height: 6), _RewardPill('+${gift.popularityValue} popularity', gold: true)],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Figma 25 gift stage: light 260×200, pedestal 150×28, art 170 (210 tall).
Widget _giftStage(BuildContext context, GiftItem g) {
  final t = context.tokens;
  return SizedBox(
    height: 210,
    child: Stack(
      alignment: Alignment.topCenter,
      children: [
        Positioned(
          top: 0,
          width: 260,
          height: 200,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: RadialGradient(colors: [t.accent.withValues(alpha: 0.35), t.accent.withValues(alpha: 0)])),
            ),
          ),
        ),
        Positioned(
          top: 170,
          width: 150,
          height: 28,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.all(Radius.elliptical(75, 14)),
              gradient: RadialGradient(colors: [t.accentSecondary.withValues(alpha: 0.45), t.accent.withValues(alpha: 0)]),
            ),
          ),
        ),
        Positioned(top: 8, child: GiftIcon(gift: g, size: 170)),
      ],
    ),
  );
}

/// Figma 25 → 26 → 27 — gift details, review (own screen), sent.
class SendGiftScreen extends ConsumerStatefulWidget {
  const SendGiftScreen({super.key, required this.gift, required this.target});
  final GiftItem gift;
  final GiftTarget target;

  @override
  ConsumerState<SendGiftScreen> createState() => _SendGiftScreenState();
}

class _SendGiftScreenState extends ConsumerState<SendGiftScreen> {
  int _qty = 1;
  Map<String, dynamic>? _sent;

  Future<void> _review() async {
    final res = await context.push<Map<String, dynamic>>('/gifts/review?${widget.target.query}', extra: widget.gift);
    if (res == null || !mounted) return;
    setState(() {
      _qty = (res['qty'] as int?) ?? 1;
      _sent = (res['gift'] as Map?)?.cast<String, dynamic>() ?? {};
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final g = widget.gift;
    final r = _recipient(ref, widget.target);
    final top = MediaQuery.paddingOf(context).top;
    final sent = _sent;

    if (sent != null) {
      final pop = (sent['recipientPopularity'] as Map?)?.cast<String, dynamic>();
      final total = _money((double.tryParse(g.priceSar ?? '') ?? 0) * _qty);
      return Scaffold(
        backgroundColor: t.bg,
        body: ListView(
          padding: EdgeInsets.fromLTRB(16, top + 74, 16, 24),
          children: [
            SuccessBurst(
              height: 222,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.6, end: 1),
                duration: const Duration(milliseconds: 520),
                curve: Curves.elasticOut,
                builder: (_, s, child) => Transform.scale(scale: s, child: child),
                child: GiftIcon(gift: g, size: 204),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Gift sent',
              textAlign: TextAlign.center,
              style: ValorText.screenTitle.copyWith(color: t.textPrimary),
            ),
            const SizedBox(height: 8),
            Text(
              widget.target.isBattle ? 'It reaches the player behind clip ${widget.target.side} when voting ends.' : '${r.short} received your ${_qty > 1 ? '$_qty× ' : ''}${g.name}.',
              textAlign: TextAlign.center,
              style: ValorText.body.copyWith(color: t.textSecondary),
            ),
            const SizedBox(height: 24),
            DetailsCard(
              rows: [
                DetailRow('Gift', '${_qty > 1 ? '$_qty× ' : ''}${g.name} · ${g.tier[0]}${g.tier.substring(1).toLowerCase()}'),
                DetailRow('Paid', 'SAR $total'),
                if (pop != null)
                  DetailRow('${r.short}’s popularity', '${formatCount((pop['before'] as num).toInt())} → ${formatCount((pop['after'] as num).toInt())}', strong: true)
                else
                  DetailRow('Popularity', '+${sent['popularity'] ?? (g.popularityValue ?? 0) * _qty} when voting ends', valueColor: t.accentText),
              ],
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!widget.target.isBattle)
                  ValorButton(
                    label: 'View ${r.short}’s profile',
                    onPressed: () {
                      // The catalog is opened from the player's profile: go back past it.
                      final router = GoRouter.of(context);
                      router.pop();
                      if (router.canPop()) router.pop();
                    },
                  )
                else
                  ValorButton(
                    label: 'Back to the battle',
                    onPressed: () {
                      final router = GoRouter.of(context);
                      router.pop();
                      if (router.canPop()) router.pop();
                    },
                  ),
                const SizedBox(height: 4),
                ValorButton(label: 'Back to gift catalog', variant: ValorButtonVariant.ghost, onPressed: () => context.pop()),
              ],
            ),
          ),
        ),
      );
    }

    return PinnedBackPage(
      topPadding: top + 52,
      bottom: ActionBar(
        children: [ValorButton(label: 'Continue to send', onPressed: g.productId == null ? null : _review)],
      ),
      children: [
        _giftStage(context, g),
        const SizedBox(height: 20),
        Text(
          g.name,
          textAlign: TextAlign.center,
          style: ValorText.hero.copyWith(color: t.textPrimary),
        ),
        const SizedBox(height: 8),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(color: t.accent.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(10)),
            child: Text(_tierLabel(g), style: ValorText.caption.copyWith(color: t.accentText)),
          ),
        ),
        const SizedBox(height: 20),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              DetailsCard(
                rows: [
                  DetailRow('Price', 'SAR ${g.priceSar ?? '—'}'),
                  DetailRow('Popularity for ${r.short}', '+${g.popularityValue ?? 0}', valueColor: t.accentText),
                  DetailRow(
                    'Sending to',
                    r.short,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _recipientAvatar(context, widget.target, r.short, r.avatar, size: 24),
                        const SizedBox(width: 8),
                        Text(r.short, style: ValorText.label.copyWith(color: t.textPrimary)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              InfoNote('The popularity goes to ${r.short}, not to you. Gifts don’t count as votes, can’t change a battle result and can’t be exchanged.'),
            ],
          ),
        ),
      ],
    );
  }
}

/// Figma 26 / 26f — Review gift (full screen) with quantity, and the not-sent banner state.
/// Pops with `{'gift': <server gift>, 'qty': n}` once sent.
class SendGiftReviewScreen extends ConsumerStatefulWidget {
  const SendGiftReviewScreen({super.key, required this.gift, required this.target});
  final GiftItem gift;
  final GiftTarget target;

  @override
  ConsumerState<SendGiftReviewScreen> createState() => _SendGiftReviewScreenState();
}

class _SendGiftReviewScreenState extends ConsumerState<SendGiftReviewScreen> {
  int _qty = 1;
  bool _busy = false;
  String? _error;
  String _txId = 'test-${newIdempotencyKey()}';
  String _key = newIdempotencyKey();

  Future<void> _send(String short) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await ref
          .read(apiClientProvider)
          .post<Json>(
            '/v1/store/purchases',
            body: {'provider': 'TEST', 'productId': widget.gift.productId, 'transactionId': _txId, 'quantity': _qty, 'gift': widget.target.body},
            headers: {'Idempotency-Key': _key},
          );
      if (!widget.target.isBattle) ref.invalidate(playerProfileProvider(widget.target.playerId!));
      ref.invalidate(transactionsProvider);
      if (mounted) context.pop(<String, dynamic>{'gift': res['gift'], 'qty': _qty});
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.isNetwork ? '$short’s popularity hasn’t changed. Try again.' : e.message;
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
    final unit = double.tryParse(g.priceSar ?? '') ?? 0;
    final total = _money(unit * _qty);

    return Scaffold(
      backgroundColor: t.bg,
      body: Stack(
        children: [
          ListView(
            padding: EdgeInsets.fromLTRB(16, top + 56 + 16, 16, 24),
            children: [
              if (_error != null) ...[ValorBanner(title: 'Gift not sent', message: _error), const SizedBox(height: 20)],
              SummaryCard(
                art: GiftIcon(gift: g, size: 108),
                title: g.name,
                caption: '${g.tier[0]}${g.tier.substring(1).toLowerCase()} ${g.sticker ? 'sticker' : 'gift'} · SAR ${g.priceSar ?? '—'}',
                footer: AvatarLine(label: 'To ${r.short}', avatar: r.avatar, leading: widget.target.isBattle ? _recipientAvatar(context, widget.target, r.short, null, size: 20) : null),
              ),
              const SizedBox(height: 20),
              DetailsCard(
                rows: [
                  DetailRow(
                    'Quantity',
                    '$_qty',
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _QtyButton(icon: Icons.remove_rounded, onTap: _qty > 1 && !_busy ? () => setState(() => _qty--) : null),
                        SizedBox(
                          width: 34,
                          child: Text(
                            '$_qty',
                            textAlign: TextAlign.center,
                            style: ValorText.label.copyWith(color: t.textPrimary),
                          ),
                        ),
                        _QtyButton(icon: Icons.add_rounded, onTap: _qty < 10 && !_busy ? () => setState(() => _qty++) : null),
                      ],
                    ),
                  ),
                  DetailRow('Unit price', 'SAR ${g.priceSar ?? '—'}'),
                  DetailRow('Popularity to ${r.short}', '+${(g.popularityValue ?? 0) * _qty}', valueColor: t.accentText),
                  DetailRow('Total', 'SAR $total', strong: true),
                ],
              ),
              const SizedBox(height: 20),
              const InfoNote('Sending a gift doesn’t add popularity to you, and doesn’t use your Voting or Challenge Credits.'),
              if (kDebugMode) ...[const SizedBox(height: 12), NoteRow('Test mode: no real payment is taken in this build.', color: t.goldText)],
            ],
          ),
          const Positioned(top: 0, left: 0, right: 0, child: FlowTopBar(filled: true, title: 'Review gift')),
        ],
      ),
      bottomNavigationBar: ActionBar(
        children: [ValorButton(label: _error != null ? 'Review and try again' : 'Send gift · SAR $total', loading: _busy, onPressed: g.productId == null ? null : () => _send(r.short))],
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
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: t.borderSubtle),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(width: 32, height: 32, child: Icon(icon, size: 18, color: onTap == null ? t.disabledText : t.textPrimary)),
      ),
    );
  }
}

/// What Figma 28 needs to show a received gift. Built from a [GiftItem] or a push / notification payload.
class GiftReceivedInfo {
  const GiftReceivedInfo({required this.gift, this.sender, this.popularity, this.quantity = 1});

  final GiftItem gift;
  final String? sender;
  final int? popularity;
  final int quantity;

  static GiftReceivedInfo? from(Object? extra) {
    if (extra is GiftReceivedInfo) return extra;
    if (extra is! Map) return null;
    final j = extra.cast<String, dynamic>();
    final g = j['gift'];
    final GiftItem gift;
    if (g is GiftItem) {
      gift = g;
    } else if (g is Map) {
      gift = GiftItem.fromJson(g.cast<String, dynamic>());
    } else {
      final name = (j['giftName'] as String?) ?? 'Gift';
      gift = GiftItem(
        id: '',
        slug: (j['giftSlug'] as String?) ?? name.toLowerCase().replaceAll(' ', '-'),
        name: name,
        kind: (j['giftKind'] as String?) ?? 'GIFT',
        tier: (j['tier'] as String?) ?? 'ENTRY',
        available: true,
      );
    }
    final sender = j['sender'];
    return GiftReceivedInfo(
      gift: gift,
      sender: sender is Map ? sender['username'] as String? : (sender as String?) ?? j['senderName'] as String?,
      popularity: (j['popularity'] as num?)?.toInt() ?? (j['popularityAwarded'] as num?)?.toInt(),
      quantity: (j['quantity'] as num?)?.toInt() ?? 1,
    );
  }
}

/// Figma 28 — You received a gift.
class GiftReceivedScreen extends ConsumerWidget {
  const GiftReceivedScreen({super.key, this.info});
  final GiftReceivedInfo? info;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final top = MediaQuery.paddingOf(context).top;
    final i = info;
    if (i == null) {
      return Scaffold(
        backgroundColor: t.bg,
        body: Stack(
          children: [
            Center(
              child: StateMessage(title: 'Gift not found', message: 'Your gifts are in your collection.', actionLabel: 'View my collection', onAction: () => context.pushReplacement('/popularity')),
            ),
            const Positioned(top: 0, left: 0, right: 0, child: FlowTopBar(filled: true)),
          ],
        ),
      );
    }
    final g = i.gift;
    // Wait for a fresh profile: a cached one predates this gift and would show the wrong "before".
    final profile = ref.watch(myProfileProvider);
    final after = profile.isLoading ? null : profile.value?.popularity;
    final gained = i.popularity ?? (g.popularityValue == null ? null : g.popularityValue! * i.quantity);
    final what = '${i.quantity > 1 ? '${i.quantity}× ' : 'a '}${g.name}';

    return Scaffold(
      backgroundColor: t.bg,
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, top + 74, 16, 24),
        children: [
          SuccessBurst(height: 222, child: GiftIcon(gift: g, size: 204)),
          const SizedBox(height: 24),
          Text(
            'You received a gift',
            textAlign: TextAlign.center,
            style: ValorText.screenTitle.copyWith(color: t.textPrimary),
          ),
          const SizedBox(height: 8),
          Text(
            '${i.sender ?? 'A player'} sent you $what · ${_tierLabel(g)}',
            textAlign: TextAlign.center,
            style: ValorText.body.copyWith(color: t.textSecondary),
          ),
          const SizedBox(height: 24),
          DetailsCard(
            rows: [
              DetailRow('Popularity gained', gained == null ? '—' : '+$gained', valueColor: t.accentText),
              const DetailRow('Added to', 'Gifts & stickers'),
              DetailRow('Your popularity', after == null ? '—' : (gained == null ? formatCount(after) : '${formatCount(after - gained)} → ${formatCount(after)}'), strong: true),
            ],
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ValorButton(label: 'View my collection', onPressed: () => context.pushReplacement('/popularity')),
              const SizedBox(height: 4),
              ValorButton(label: 'Back to my profile', variant: ValorButtonVariant.ghost, onPressed: () => context.pop()),
            ],
          ),
        ),
      ),
    );
  }
}

/// Figma 17 — my popularity, the gifts I collected and what others can see.
class PopularityScreen extends ConsumerStatefulWidget {
  const PopularityScreen({super.key});

  @override
  ConsumerState<PopularityScreen> createState() => _PopularityScreenState();
}

class _PopularityScreenState extends ConsumerState<PopularityScreen> {
  int _tab = 0;
  bool? _hideFriends;
  bool? _hideGifts;

  Future<void> _setHideGifts(bool hide) async {
    setState(() => _hideGifts = hide);
    try {
      await ref.read(apiClientProvider).request<dynamic>('PATCH', '/v1/me', body: {'hideGiftCollection': hide});
      ref.invalidate(myProfileProvider);
    } catch (e) {
      if (!mounted) return;
      setState(() => _hideGifts = !hide);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiException.from(e).message)));
    }
  }

  Future<void> _setHideFriends(bool hide) async {
    setState(() => _hideFriends = hide);
    try {
      await ref.read(apiClientProvider).request<dynamic>('PATCH', '/v1/me', body: {'hideReferralCount': hide});
      ref.invalidate(myProfileProvider);
    } catch (e) {
      if (!mounted) return;
      setState(() => _hideFriends = !hide);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiException.from(e).message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final async = ref.watch(popularityProvider);
    final profile = ref.watch(myProfileProvider).value;
    final p = async.value;
    final top = MediaQuery.paddingOf(context).top;
    final items = p == null
        ? const <CollectedGift>[]
        : switch (_tab) {
            1 => p.collection.where((c) => !c.gift.sticker).toList(),
            2 => p.collection.where((c) => c.gift.sticker).toList(),
            _ => p.collection,
          };
    final fromFriends = p?.sources['REFERRAL'] ?? 0;
    final fromGifts = p?.sources['GIFT'] ?? 0;
    final friends = profile?.friendsJoined;
    final hideFriends = _hideFriends ?? profile?.hideReferralCount ?? true;
    final hideGifts = _hideGifts ?? profile?.hideGiftCollection ?? false;

    Widget visibilityRow(String title, String sub, Widget trailing, {bool divider = true}) => Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: divider
          ? BoxDecoration(
              border: Border(top: BorderSide(color: t.borderSubtle)),
            )
          : null,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: ValorText.label.copyWith(color: t.textPrimary)),
                const SizedBox(height: 2),
                Text(sub, style: ValorText.caption.copyWith(color: t.textMuted)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          trailing,
        ],
      ),
    );

    final cardRadius = ContentCard.corners(Corner.bottomLeft);

    return Scaffold(
      backgroundColor: t.bg,
      body: Stack(
        children: [
          RefreshIndicator(
            color: t.accentSecondary,
            backgroundColor: t.surfaceRaised,
            edgeOffset: top + 56,
            onRefresh: () async {
              ref.invalidate(popularityProvider);
              ref.invalidate(myProfileProvider);
              await ref.read(popularityProvider.future).then((_) {}, onError: (_) {});
            },
            child: ListView(
              padding: EdgeInsets.only(top: top + 72, bottom: MediaQuery.paddingOf(context).bottom + 24),
              children: [
                if (p == null)
                  async.hasError ? PageError(error: async.error!, onRetry: () => ref.invalidate(popularityProvider)) : const PageLoading()
                else ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: cardRadius,
                        boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 28, offset: Offset(0, 12))],
                      ),
                      child: SignatureSurface(
                        borderRadius: cardRadius,
                        stroke: false,
                        bloom: false,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(color: t.surfaceAccent, borderRadius: BorderRadius.circular(12)),
                                    child: Center(child: VIcon('like-bold', size: 20, color: t.accentSecondary)),
                                  ),
                                  const SizedBox(width: 10),
                                  Text('POPULARITY POINTS', style: ValorText.overline.copyWith(color: t.textMuted)),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 12,
                                runSpacing: 6,
                                children: [
                                  Text(
                                    formatCount(p.popularity),
                                    style: ValorText.hero.copyWith(color: t.textPrimary, fontSize: 48, height: 52 / 48, letterSpacing: -0.96),
                                  ),
                                  if (fromFriends > 0) _Pill('+$fromFriends from ${friends == null ? '' : '$friends '}friend${friends == 1 ? '' : 's'} joined'),
                                  if (fromGifts > 0) _Pill('+$fromGifts from gifts'),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  VIcon('eye', size: 16, color: t.textSecondary),
                                  const SizedBox(width: 6),
                                  Text('Always public on your profile', style: ValorText.caption.copyWith(color: t.textSecondary)),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text('Gifts & stickers', style: ValorText.sectionTitle.copyWith(color: t.textPrimary)),
                        ),
                        Text('${p.collected} collected', style: ValorText.caption.copyWith(color: t.textMuted)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.only(left: 16),
                    child: TextTabs(tabs: const ['All', 'Gifts', 'Stickers'], index: _tab, onChanged: (i) => setState(() => _tab = i)),
                  ),
                  const SizedBox(height: 20),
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
                      childAspectRatio: 112.67 / 132,
                      children: [
                        for (final c in items)
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [t.cardTop, t.cardBottom]),
                              border: Border.all(color: t.rimStart),
                            ),
                            child: Stack(
                              children: [
                                Positioned(left: 5, top: 9, child: GiftIcon(gift: c.gift, size: 64)),
                                Positioned(
                                  right: 12,
                                  top: 17,
                                  child: Text('×${c.count}', style: ValorText.label.copyWith(color: t.textPrimary)),
                                ),
                                Positioned(
                                  left: 13,
                                  right: 10,
                                  bottom: 12,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        c.gift.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: ValorText.label.copyWith(color: t.textPrimary),
                                      ),
                                      Text(c.gift.sticker ? 'Sticker' : 'Gift', style: ValorText.caption.copyWith(color: t.textMuted)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  const SizedBox(height: 20),
                  // Profile visibility
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Profile visibility', style: ValorText.sectionTitle.copyWith(color: t.textPrimary)),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
                          decoration: BoxDecoration(
                            borderRadius: ContentCard.corners(Corner.topLeft),
                            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [t.cardTop, t.cardBottom]),
                            border: Border.all(color: t.rimStart),
                          ),
                          child: Column(
                            children: [
                              visibilityRow(
                                'Popularity points',
                                'Visible to every player. This can’t be turned off.',
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(color: t.surfaceRaised, borderRadius: BorderRadius.circular(10)),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      VIcon('eye', size: 14, color: t.textSecondary),
                                      const SizedBox(width: 4),
                                      Text('Always public', style: ValorText.caption.copyWith(color: t.textSecondary)),
                                    ],
                                  ),
                                ),
                                divider: false,
                              ),
                              visibilityRow(
                                'Gifts & stickers collection',
                                hideGifts ? 'Off: your collection is hidden from other players.' : 'On: other players see your collection.',
                                ValorToggle(value: !hideGifts, onChanged: profile == null ? null : (on) => _setHideGifts(!on)),
                              ),
                              visibilityRow(
                                'Friends joined count',
                                hideFriends ? 'Off: other players see “Hidden”.' : 'On: other players see how many friends joined.',
                                ValorToggle(value: !hideFriends, onChanged: profile == null ? null : (on) => _setHideFriends(!on)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Positioned(top: 0, left: 0, right: 0, child: FlowTopBar(filled: true, title: 'Popularity & gifts')),
        ],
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: t.accent.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(10)),
      child: Text(text, style: ValorText.caption.copyWith(color: t.accentText)),
    );
  }
}
