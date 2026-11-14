import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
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
import '../battles/history_screen.dart';

/// Back button used on the large-title pages (Wallet, Store, History…).
class _TopBack extends StatelessWidget {
  const _TopBack({this.trailing});
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 4, left: 6, right: 16),
      child: Row(
        children: [
          IconButton(tooltip: 'Back', onPressed: () => context.pop(), icon: SvgPicture.asset('assets/icons/chevron-left.svg', width: 24, colorFilter: ColorFilter.mode(t.textPrimary, BlendMode.srcIn))),
          const Spacer(),
          ?trailing,
        ],
      ),
    );
  }
}

class _Ambient extends StatelessWidget {
  const _Ambient();

  @override
  Widget build(BuildContext context) => Stack(children: [
        Positioned(left: -60, top: -100, width: 520, height: 380, child: SvgPicture.asset('assets/images/ambient-top-left.svg', fit: BoxFit.fill, colorFilter: context.tokens.ambientFilter('ambient-top-left'))),
        Positioned(right: -120, top: -20, width: 360, height: 320, child: SvgPicture.asset('assets/images/ambient-top-right.svg', fit: BoxFit.fill, colorFilter: context.tokens.ambientFilter('ambient-top-right'))),
      ]);
}

// ───────────── Wallet (Figma 19) ─────────────

class WalletScreen extends ConsumerWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final async = ref.watch(walletProvider);
    return Scaffold(
      backgroundColor: t.bg,
      body: Stack(
        children: [
          const Positioned.fill(child: _Ambient()),
          RefreshIndicator(
            color: t.accentSecondary,
            backgroundColor: t.surfaceRaised,
            onRefresh: () async {
              ref.invalidate(walletProvider);
              await ref.read(walletProvider.future).then((_) {}, onError: (_) {});
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 24),
              children: [
                _TopBack(
                  trailing: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: t.textPrimary,
                      side: BorderSide(color: t.borderSubtle),
                      backgroundColor: t.surface,
                      minimumSize: const Size(0, 44),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => context.push('/wallet/history'),
                    icon: Icon(Icons.receipt_long_outlined, size: 18, color: t.accentSecondary),
                    label: Text('History', style: ValorText.label.copyWith(color: t.textPrimary)),
                  ),
                ),
                const Padding(padding: EdgeInsets.fromLTRB(16, 4, 16, 20), child: PageTitle(title: 'Wallet', subtitle: 'Credits for voting and entering battles.')),
                ...async.when(
                  skipLoadingOnRefresh: true,
                  loading: () => [const PageLoading()],
                  error: (e, _) => [PageError(error: e, onRetry: () => ref.invalidate(walletProvider))],
                  data: (w) => [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _CreditCard(type: 'VOTING', wallet: w.voting),
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _CreditCard(type: 'CHALLENGE', wallet: w.challenge),
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.info_outline_rounded, size: 16, color: t.textMuted),
                          const SizedBox(width: 8),
                          Expanded(child: Text('Free credits refill every day and don’t carry over. Purchased credits never expire. Free credits are used first.', style: ValorText.caption.copyWith(color: t.textMuted))),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CreditCard extends StatelessWidget {
  const _CreditCard({required this.type, required this.wallet});

  final String type;
  final CreditWallet wallet;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final voting = type == 'VOTING';
    final glow = voting ? t.accent : const Color(0xFFC0389A);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: voting ? [t.signature1, t.signature2, t.cardBottom] : [t.cardMagentaTop, t.signature2, t.cardBottom],
        ),
        border: Border.all(color: glow.withValues(alpha: 0.4)),
        boxShadow: [BoxShadow(color: glow.withValues(alpha: 0.22), blurRadius: 30, offset: const Offset(0, 14))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: glow.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(10)),
                child: Center(child: voting ? Icon(Icons.check_box_rounded, size: 20, color: t.accentSecondary) : VIcon('flash', size: 20, color: const Color(0xFFE879C5))),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(voting ? 'Voting Credits' : 'Challenge Credits', style: ValorText.label.copyWith(color: t.textPrimary)),
                  Text(voting ? '1 credit = 1 battle vote' : '1 credit = 1 battle entry', style: ValorText.caption.copyWith(color: t.textSecondary)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('${wallet.total}', style: ValorText.hero.copyWith(color: t.textPrimary, fontSize: 52, height: 1)),
              const SizedBox(width: 10),
              Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('available', style: ValorText.body.copyWith(color: t.textSecondary))),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: const Color(0x66090811), borderRadius: BorderRadius.circular(18), border: Border.all(color: t.glassStroke)),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Free today', style: ValorText.caption.copyWith(color: t.textSecondary)),
                        const SizedBox(height: 2),
                        Text('${wallet.free} of ${wallet.dailyAllowance}', style: ValorText.label.copyWith(color: t.textPrimary)),
                        const SizedBox(height: 6),
                        Row(children: [
                          for (var i = 0; i < wallet.dailyAllowance.clamp(0, 10); i++) ...[
                            if (i > 0) const SizedBox(width: 4),
                            Container(width: 14, height: 4, decoration: BoxDecoration(borderRadius: BorderRadius.circular(2), color: i < wallet.free ? (voting ? t.accentSecondary : const Color(0xFFE879C5)) : t.borderSubtle)),
                          ],
                        ]),
                      ],
                    ),
                  ),
                  VerticalDivider(color: t.borderSubtle, width: 24),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Purchased', style: ValorText.caption.copyWith(color: t.textSecondary)),
                        const SizedBox(height: 2),
                        Text('${wallet.purchased}', style: ValorText.label.copyWith(color: t.textPrimary)),
                        const SizedBox(height: 4),
                        Text('Bought in Store', style: ValorText.caption.copyWith(color: t.textMuted)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          ValorButton(label: voting ? 'Buy voting credits' : 'Buy challenge credits', variant: ValorButtonVariant.secondary, onPressed: () => context.push('/store?tab=${voting ? 'voting' : 'challenge'}')),
        ],
      ),
    );
  }
}

// ───────────── Transaction history (Figma 23 / 23a / 23b) ─────────────

const _reasonLabels = {
  'DAILY_ALLOWANCE': 'Daily free credits',
  'FREE_EXPIRED': 'Unused free credits expired',
  'PURCHASE': 'Credits purchased',
  'VOTE': 'Battle vote',
  'BATTLE_ENTRY': 'Battle entry',
  'MATCHMAKING_REFUND': 'Matchmaking refund',
  'ADMIN_ADJUSTMENT': 'Adjustment by VALOR',
};

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  int _tab = 0;

  String? get _type => switch (_tab) { 1 => 'VOTING', 2 => 'CHALLENGE', _ => null };

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final async = ref.watch(transactionsProvider(_type));
    return Scaffold(
      backgroundColor: t.bg,
      body: Stack(
        children: [
          const Positioned.fill(child: _Ambient()),
          RefreshIndicator(
            color: t.accentSecondary,
            backgroundColor: t.surfaceRaised,
            onRefresh: () async {
              ref.invalidate(transactionsProvider);
              await ref.read(transactionsProvider(_type).future).then((_) {}, onError: (_) {});
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 24),
              children: [
                const _TopBack(),
                const Padding(padding: EdgeInsets.fromLTRB(16, 4, 16, 16), child: PageTitle(title: 'Transaction history', subtitle: 'Your Voting and Challenge Credit activity.')),
                Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: TextTabs(tabs: const ['All', 'Voting', 'Challenge'], index: _tab, onChanged: (i) => setState(() => _tab = i))),
                ...async.when(
                  skipLoadingOnRefresh: true,
                  loading: () => [const PageLoading()],
                  error: (e, _) => [PageError(error: e, onRetry: () => ref.invalidate(transactionsProvider(_type)))],
                  data: (items) => items.isEmpty ? [const StateMessage(icon: Icons.receipt_long_outlined, title: 'No activity yet')] : _grouped(context, items),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _grouped(BuildContext context, List<LedgerEntry> items) {
    final t = context.tokens;
    final now = DateTime.now();
    String label(DateTime d) {
      final day = DateTime(d.year, d.month, d.day);
      final diff = DateTime(now.year, now.month, now.day).difference(day).inDays;
      final date = shortDate(d).toUpperCase();
      return diff == 0 ? 'TODAY · $date' : (diff == 1 ? 'YESTERDAY · $date' : date);
    }

    final out = <Widget>[];
    String? current;
    var group = <LedgerEntry>[];
    void flush() {
      if (group.isEmpty) return;
      out.add(Padding(padding: const EdgeInsets.fromLTRB(16, 18, 16, 8), child: Text(current!, style: ValorText.overline.copyWith(color: t.textMuted))));
      out.add(Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(22), border: Border.all(color: t.glassStroke)),
          child: Column(children: [for (var i = 0; i < group.length; i++) _LedgerRow(entry: group[i], last: i == group.length - 1)]),
        ),
      ));
      group = [];
    }

    for (final e in items) {
      final l = label(e.createdAt);
      if (l != current) {
        flush();
        current = l;
      }
      group.add(e);
    }
    flush();
    return out;
  }
}

class _LedgerRow extends StatelessWidget {
  const _LedgerRow({required this.entry, required this.last});

  final LedgerEntry entry;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final e = entry;
    final voting = e.type == 'VOTING';
    final plus = e.amount > 0;
    final time = '${e.createdAt.hour.toString().padLeft(2, '0')}:${e.createdAt.minute.toString().padLeft(2, '0')}';
    final sub = [voting ? 'Voting' : 'Challenge', e.source == 'FREE' ? (e.reason == 'DAILY_ALLOWANCE' ? 'Daily allowance' : 'Free daily') : 'Purchased', ?e.note, time].join(' · ');
    final IconData icon = switch (e.reason) {
      'DAILY_ALLOWANCE' => Icons.event_available_rounded,
      'PURCHASE' => Icons.shopping_bag_outlined,
      'MATCHMAKING_REFUND' => Icons.replay_rounded,
      'FREE_EXPIRED' => Icons.hourglass_bottom_rounded,
      'ADMIN_ADJUSTMENT' => Icons.tune_rounded,
      _ => voting ? Icons.check_box_outlined : Icons.bolt_rounded,
    };
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: t.borderSubtle))),
      child: Row(
        children: [
          Container(width: 40, height: 40, decoration: BoxDecoration(color: t.surfaceRaised, borderRadius: BorderRadius.circular(12)), child: Icon(icon, size: 20, color: t.accentSecondary)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_reasonLabels[e.reason] ?? e.reason, style: ValorText.label.copyWith(color: t.textPrimary)),
                Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: ValorText.caption.copyWith(color: t.textSecondary)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('${plus ? '+' : '−'}${e.amount.abs()}', style: ValorText.cardTitle.copyWith(color: plus ? t.successText : t.textPrimary)),
              Text(e.source == 'FREE' ? 'Free' : 'Purchased', style: ValorText.caption.copyWith(color: t.textMuted)),
            ],
          ),
        ],
      ),
    );
  }
}

// ───────────── Store (Figma 20 / 20a) ─────────────

class StoreScreen extends ConsumerStatefulWidget {
  const StoreScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  ConsumerState<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends ConsumerState<StoreScreen> {
  late int _tab = widget.initialTab;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final async = ref.watch(storeProvider);
    final voting = _tab == 0;
    return Scaffold(
      backgroundColor: t.bg,
      body: Stack(
        children: [
          const Positioned.fill(child: _Ambient()),
          ListView(
            padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 24),
            children: [
              const _TopBack(),
              const Padding(padding: EdgeInsets.fromLTRB(16, 4, 16, 16), child: PageTitle(title: 'Store', subtitle: 'Credit packs for voting and entering battles.')),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: TextTabs(tabs: const ['Voting Packs', 'Challenge Packs'], index: _tab, onChanged: (i) => setState(() => _tab = i))),
              const SizedBox(height: 16),
              ...async.when(
                loading: () => [const PageLoading()],
                error: (e, _) => [PageError(error: e, onRetry: () => ref.invalidate(storeProvider))],
                data: (s) {
                  final w = voting ? s.wallet.voting : s.wallet.challenge;
                  final packs = voting ? s.voting : s.challenge;
                  return [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: t.glassStroke)),
                        child: Row(
                          children: [
                            voting ? Icon(Icons.check_box_rounded, color: t.accentSecondary) : VIcon('flash', color: const Color(0xFFE879C5)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('You have ${w.total} ${voting ? 'Voting' : 'Challenge'} Credits', style: ValorText.label.copyWith(color: t.textPrimary)),
                                  Text('${w.free} free today · ${w.purchased} purchased', style: ValorText.caption.copyWith(color: t.textSecondary)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: GridView.count(
                        padding: EdgeInsets.zero,
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 16,
                        crossAxisSpacing: 16,
                        childAspectRatio: 0.92,
                        children: [for (final p in packs) _PackCard(pack: p, onTap: () => context.push('/store/review', extra: p))],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(children: [
                        Icon(Icons.info_outline_rounded, size: 16, color: t.textMuted),
                        const SizedBox(width: 8),
                        Expanded(child: Text('Credits you buy are added to your wallet and never expire.', style: ValorText.caption.copyWith(color: t.textMuted))),
                      ]),
                    ),
                  ];
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PackCard extends StatelessWidget {
  const _PackCard({required this.pack, required this.onTap});

  final CreditPack pack;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final voting = pack.type == 'VOTING';
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(28),
        child: Ink(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: voting ? [t.cardAccentTop, t.surface] : [t.cardMagentaTop, t.surface]),
            border: Border.all(color: t.glassStroke),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(color: t.accentTint, borderRadius: BorderRadius.circular(10)),
                child: Center(child: voting ? Icon(Icons.check_box_rounded, size: 18, color: t.accentSecondary) : VIcon('flash', size: 18, color: const Color(0xFFE879C5))),
              ),
              const Spacer(),
              Text('${pack.credits}', style: ValorText.hero.copyWith(color: t.textPrimary, fontSize: 38, height: 1.1)),
              Text(voting ? 'Voting Credits' : 'Challenge Credits', style: ValorText.caption.copyWith(color: t.textSecondary)),
              const SizedBox(height: 10),
              Divider(color: t.borderSubtle, height: 1),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: Text('SAR ${pack.priceSar}', style: ValorText.label.copyWith(color: t.textPrimary))),
                  Icon(Icons.chevron_right_rounded, color: t.accentSecondary),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────── Purchase review & success (Figma 21 / 22, 21f) ─────────────

class PurchaseReviewScreen extends ConsumerStatefulWidget {
  const PurchaseReviewScreen({super.key, required this.pack});

  final CreditPack pack;

  @override
  ConsumerState<PurchaseReviewScreen> createState() => _PurchaseReviewScreenState();
}

class _PurchaseReviewScreenState extends ConsumerState<PurchaseReviewScreen> {
  bool _buying = false;
  String? _error;
  late final String _txId = 'test-${newIdempotencyKey()}';
  late final String _key = newIdempotencyKey();

  Future<void> _buy(Wallet before) async {
    setState(() {
      _buying = true;
      _error = null;
    });
    try {
      // v1 test mode: no real payment. With store keys this becomes an App Store / Play purchase + receipt.
      await ref.read(apiClientProvider).post<Json>(
        '/v1/store/purchases',
        body: {'provider': 'TEST', 'productId': widget.pack.productId, 'transactionId': _txId},
        headers: {'Idempotency-Key': _key},
      );
      refreshBattleData(ref);
      if (!mounted) return;
      context.pushReplacement('/store/success', extra: (pack: widget.pack, before: before));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.isNetwork ? 'The connection dropped. You weren’t charged — try again.' : e.message);
    } finally {
      if (mounted) setState(() => _buying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final p = widget.pack;
    final voting = p.type == 'VOTING';
    final name = voting ? 'Voting' : 'Challenge';
    final wallet = ref.watch(walletProvider).value;
    final w = wallet == null ? null : (voting ? wallet.voting : wallet.challenge);
    final padding = MediaQuery.paddingOf(context);
    return Scaffold(
      backgroundColor: t.bg,
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                const Positioned.fill(child: _Ambient()),
                ListView(
                  padding: EdgeInsets.fromLTRB(16, padding.top + 56 + 16, 16, 24),
                  children: [
                    if (_error != null) ...[ValorBanner(title: 'Purchase not completed', message: _error), const SizedBox(height: 16)],
                    SignatureSurface(
                      radius: 32,
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Container(width: 32, height: 32, decoration: BoxDecoration(color: t.accentTint, borderRadius: BorderRadius.circular(9)), child: Center(child: voting ? Icon(Icons.check_box_rounded, size: 18, color: t.accentSecondary) : VIcon('flash', size: 18, color: const Color(0xFFE879C5)))),
                              const SizedBox(width: 12),
                              Text('${name.toUpperCase()} PACK', style: ValorText.overline.copyWith(color: t.accentText)),
                            ]),
                            const SizedBox(height: 16),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text('${p.credits}', style: ValorText.hero.copyWith(color: t.textPrimary, fontSize: 52, height: 1)),
                                const SizedBox(width: 10),
                                Expanded(child: Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('$name Credits', style: ValorText.body.copyWith(color: t.textSecondary)))),
                                Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('SAR ${p.priceSar}', style: ValorText.sectionTitle.copyWith(color: t.textPrimary))),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(24), border: Border.all(color: t.glassStroke)),
                      child: Column(
                        children: [
                          _Line(label: 'Package', value: '$name Pack · ${p.credits} credits'),
                          _Line(label: 'Purchased $name Credits', value: w == null ? '—' : '${w.purchased} → ${w.purchased + p.credits}'),
                          _Line(label: 'Available $name Credits', value: w == null ? '—' : '${w.total} → ${w.total + p.credits}'),
                          _Line(label: 'Total', value: 'SAR ${p.priceSar}', strong: true, last: true),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(children: [
                      Icon(Icons.info_outline_rounded, size: 16, color: t.textMuted),
                      const SizedBox(width: 8),
                      Expanded(child: Text('You still get ${w?.dailyAllowance ?? 5} free ${voting ? 'votes' : 'battle entries'} every day.', style: ValorText.caption.copyWith(color: t.textMuted))),
                    ]),
                    const SizedBox(height: 10),
                    Row(children: [
                      Icon(Icons.science_outlined, size: 16, color: t.goldText),
                      const SizedBox(width: 8),
                      Expanded(child: Text('Test mode: no real payment is taken in this build.', style: ValorText.caption.copyWith(color: t.goldText))),
                    ]),
                  ],
                ),
                Positioned(top: 0, left: 0, right: 0, child: FlowTopBar(filled: true, title: 'Review purchase')),
              ],
            ),
          ),
          ActionBar(children: [
            ValorButton(label: _error != null ? 'Try again · SAR ${p.priceSar}' : 'Confirm purchase · SAR ${p.priceSar}', loading: _buying, onPressed: wallet == null ? null : () => _buy(wallet)),
          ]),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value, this.strong = false, this.last = false});

  final String label;
  final String value;
  final bool strong;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: t.borderSubtle))),
      child: Row(
        children: [
          Expanded(child: Text(label, style: (strong ? ValorText.label : ValorText.secondary).copyWith(color: strong ? t.textPrimary : t.textSecondary))),
          Text(value, style: (strong ? ValorText.sectionTitle : ValorText.label).copyWith(color: t.textPrimary)),
        ],
      ),
    );
  }
}

typedef PurchaseResult = ({CreditPack pack, Wallet before});

class PurchaseSuccessScreen extends ConsumerWidget {
  const PurchaseSuccessScreen({super.key, required this.result});

  final PurchaseResult result;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final p = result.pack;
    final voting = p.type == 'VOTING';
    final name = voting ? 'Voting' : 'Challenge';
    final before = voting ? result.before.voting : result.before.challenge;
    final now = ref.watch(walletProvider).value;
    final after = now == null ? before.total + p.credits : (voting ? now.voting.total : now.challenge.total);
    return Scaffold(
      backgroundColor: t.bg,
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                const Positioned.fill(child: _Ambient()),
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SuccessMark(size: 64),
                        const SizedBox(height: 20),
                        Text('PURCHASE COMPLETE', style: ValorText.overline.copyWith(color: t.accentText)),
                        const SizedBox(height: 8),
                        Text('+${p.credits} $name Credits', textAlign: TextAlign.center, style: ValorText.hero.copyWith(color: t.textPrimary)),
                        const SizedBox(height: 8),
                        Text('Added to your wallet. They never expire.', style: ValorText.body.copyWith(color: t.textSecondary)),
                        const SizedBox(height: 24),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                          decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(24), border: Border.all(color: t.glassStroke)),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('${before.total}', style: ValorText.timer.copyWith(color: t.textMuted)),
                              Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: Icon(Icons.arrow_forward_rounded, color: t.accentSecondary)),
                              Text('$after', style: ValorText.timer.copyWith(color: t.textPrimary)),
                              const SizedBox(width: 10),
                              Text('$name Credits\navailable', style: ValorText.caption.copyWith(color: t.textSecondary)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          ActionBar(children: [
            ValorButton(label: voting ? 'Back to battles' : 'Done', onPressed: () => context.pop()),
            ValorButton(
              label: 'View wallet',
              variant: ValorButtonVariant.ghost,
              onPressed: () {
                // Close this screen and the store; open the wallet only if we didn't come from it.
                final router = GoRouter.of(context);
                router.pop();
                if (router.state.matchedLocation == '/store') router.pop();
                if (router.state.matchedLocation != '/wallet') router.push('/wallet');
              },
            ),
          ]),
        ],
      ),
    );
  }
}
