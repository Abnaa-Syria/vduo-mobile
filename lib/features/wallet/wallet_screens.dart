import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/vduo_tokens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../ui/vduo_button.dart';
import '../../ui/vduo_chrome.dart';
import '../../ui/vduo_sheets.dart';
import '../../ui/vduo_widgets.dart';
import '../auth/auth_controller.dart';
import '../battles/history_screen.dart';

/// Back button used on the large-title pages (Wallet, Store, History…).
class _TopBack extends StatelessWidget {
  const _TopBack();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 4, left: 6, right: 16),
      child: Row(
        children: [
          SizedBox(width: 44, height: 44, child: IconButton(padding: EdgeInsets.zero, tooltip: 'Back', onPressed: () => context.pop(), icon: SvgPicture.asset('assets/icons/chevron-left.svg', width: 24, colorFilter: ColorFilter.mode(t.textPrimary, BlendMode.srcIn)))),
        ],
      ),
    );
  }
}

/// Figma "Status scrim (fixed)": 64px at the top, above scrolling content.
class _StatusScrim extends StatelessWidget {
  const _StatusScrim();

  @override
  Widget build(BuildContext context) => Positioned(
        left: 0,
        right: 0,
        top: 0,
        height: 64,
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0, 0.6, 1],
                colors: [context.tokens.scrimStrong, context.tokens.scrimMid, context.tokens.scrimMid.withValues(alpha: 0)],
              ),
            ),
          ),
        ),
      );
}

class _Ambient extends StatelessWidget {
  const _Ambient();

  @override
  Widget build(BuildContext context) => Stack(children: [
        Positioned(left: -90, top: 120, width: 480, height: 420, child: SvgPicture.asset('assets/images/ambient-top-left.svg', fit: BoxFit.fill, colorFilter: context.tokens.ambientFilter('ambient-top-left'))),
      ]);
}

// ───────────── Wallet (Figma 19) ─────────────

class WalletScreen extends ConsumerWidget {
  const WalletScreen({super.key, this.justAdded});

  /// Figma 19a: the pack just bought ({type, credits}).
  final ({String type, int credits})? justAdded;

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
                const _TopBack(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                  child: PageTitle(
                    title: 'Wallet',
                    subtitle: 'Credits for voting and entering battles.',
                    trailing: Material(
                      color: t.surface,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: t.borderSubtle)),
                      child: InkWell(
                        onTap: () => context.push('/wallet/history'),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          height: 44,
                          padding: const EdgeInsets.fromLTRB(12, 0, 14, 0),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            VIcon('receipt-text', size: 18, color: t.accentSecondary),
                            const SizedBox(width: 6),
                            Text('History', style: VduoText.label.copyWith(color: t.textPrimary)),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ),
                ...async.when(
                  skipLoadingOnRefresh: true,
                  loading: () => [const PageLoading()],
                  error: (e, _) => [PageError(error: e, onRetry: () => ref.invalidate(walletProvider))],
                  data: (w) => [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _CreditCard(type: 'VOTING', wallet: w.voting, justAdded: justAdded?.type == 'VOTING' ? justAdded!.credits : null),
                    ),
                    const SizedBox(height: 20),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _CreditCard(type: 'CHALLENGE', wallet: w.challenge, justAdded: justAdded?.type == 'CHALLENGE' ? justAdded!.credits : null),
                    ),
                    const SizedBox(height: 20),
                    Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _DailyRules(allowance: w.voting.dailyAllowance)),
                  ],
                ),
              ],
            ),
          ),
          const _StatusScrim(),
        ],
      ),
    );
  }
}

/// Magenta used for everything Challenge (Figma #DD58B2).
const _magenta = Color(0xFFDD58B2);

class _CreditCard extends ConsumerWidget {
  const _CreditCard({required this.type, required this.wallet, this.justAdded});

  final String type;
  final CreditWallet wallet;

  /// Figma 19a: "+N just added" next to Purchased after a purchase.
  final int? justAdded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final voting = type == 'VOTING';
    final tint = voting ? t.accentSecondary : _magenta;
    final radius = voting ? ContentCard.corners(Corner.bottomLeft) : ContentCard.corners(Corner.topRight);
    return ClipRRect(
      borderRadius: radius,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [voting ? t.cardAccentTop2 : t.cardMagentaTop, t.cardBottom]),
          border: Border.all(color: tint.withValues(alpha: 0.5)),
        ),
        child: Stack(children: [
          // Corner light.
          Positioned(
            left: voting ? -71 : null,
            right: voting ? null : -71,
            top: -91,
            width: 260,
            height: 200,
            child: IgnorePointer(
              child: DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(colors: [tint.withValues(alpha: 0.35), tint.withValues(alpha: 0)]))),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(color: tint.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(12)),
                      child: Center(child: VIcon(voting ? 'tick-square-bold' : 'flash-bold', size: 20, color: tint)),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(voting ? 'Voting Credits' : 'Challenge Credits', style: VduoText.label.copyWith(color: t.textPrimary)),
                        Text(voting ? '1 credit = 1 battle vote' : '1 credit = 1 battle entry', style: VduoText.caption.copyWith(color: t.textMuted)),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('${wallet.total}', style: VduoText.hero.copyWith(color: t.textPrimary, fontSize: 56, height: 60 / 56, letterSpacing: -1.68)),
                    const SizedBox(width: 8),
                    Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('available', style: VduoText.secondary.copyWith(color: t.textSecondary))),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: t.inset, borderRadius: BorderRadius.circular(12), border: Border.all(color: t.borderSubtle)),
                  child: IntrinsicHeight(
                    child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Free today', style: VduoText.caption.copyWith(color: t.textMuted)),
                            Text('${wallet.free} of ${wallet.dailyAllowance}', style: VduoText.label.copyWith(color: t.textPrimary)),
                            const SizedBox(height: 6),
                            Row(children: [
                              for (var i = 0; i < wallet.dailyAllowance.clamp(0, 10); i++) ...[
                                if (i > 0) const SizedBox(width: 4),
                                Container(width: 14, height: 6, decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), color: i < wallet.free ? tint : t.surfaceRaised)),
                              ],
                            ]),
                          ],
                        ),
                      ),
                      // Purchased credits only while the store is on (or if some were bought before).
                      if (ref.watch(paymentsEnabledProvider) || wallet.purchased > 0) ...[
                      Container(width: 1, color: t.borderSubtle, margin: const EdgeInsets.symmetric(horizontal: 12)),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Purchased', style: VduoText.caption.copyWith(color: t.textMuted)),
                            Row(children: [
                              Text('${wallet.purchased}', style: VduoText.label.copyWith(color: t.textPrimary)),
                              if ((justAdded ?? 0) > 0) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                  decoration: BoxDecoration(color: t.accent.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(6)),
                                  child: Text('+$justAdded just added', style: VduoText.caption.copyWith(color: t.accentText)),
                                ),
                              ],
                            ]),
                            Text('Bought in Store', style: VduoText.caption.copyWith(color: t.textMuted)),
                          ],
                        ),
                      ),
                      ],
                    ],
                  ),
                  ),
                ),
                if (ref.watch(paymentsEnabledProvider)) ...[
                  const SizedBox(height: 10),
                  VduoButton(
                    label: voting ? 'Buy voting credits' : 'Buy challenge credits',
                    variant: VduoButtonVariant.tint,
                    onPressed: () => context.push('/store?tab=${voting ? 'voting' : 'challenge'}'),
                  ),
                ],
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

/// Figma 19 "How daily credits work" card with a live refill countdown (midnight KSA, UTC+3).
class _DailyRules extends ConsumerWidget {
  const _DailyRules({required this.allowance});
  final int allowance;

  static DateTime nextRefill() {
    final ksa = DateTime.now().toUtc().add(const Duration(hours: 3));
    final midnight = DateTime.utc(ksa.year, ksa.month, ksa.day).add(const Duration(days: 1));
    return midnight.subtract(const Duration(hours: 3)).toLocal();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    Widget rule(String icon, Widget text) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 1), child: VIcon(icon, size: 18, color: t.accentSecondary)),
          const SizedBox(width: 12),
          Expanded(child: text),
        ]);
    final style = VduoText.secondary.copyWith(color: t.textSecondary);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(28), border: Border.all(color: t.borderSubtle)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('How daily credits work', style: VduoText.sectionTitle.copyWith(color: t.textPrimary)),
        const SizedBox(height: 14),
        rule('calendar-tick-bold', Text('You get $allowance free votes and $allowance free battle entries every day.', style: style)),
        const SizedBox(height: 14),
        rule(
          'clock',
          Countdown(
            endsAt: nextRefill(),
            builder: (_, left) => Text(
              'Free credits refill at midnight (KSA) — next refill in ${left.inHours}h ${left.inMinutes.remainder(60)}m. Unused free credits don’t carry over.',
              style: style,
            ),
          ),
        ),
        const SizedBox(height: 14),
        if (ref.watch(paymentsEnabledProvider)) rule('empty-wallet-bold', Text('Credits you buy are added to your wallet.', style: style)),
      ]),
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
  'ADMIN_ADJUSTMENT': 'Adjustment by Vduo',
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
          const _StatusScrim(),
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
      out.add(Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 8), child: Text(current!, style: VduoText.overline.copyWith(color: t.textMuted))));
      out.add(Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 0, 16, 0),
          decoration: BoxDecoration(color: t.surface, borderRadius: ContentCard.corners(Corner.bottomLeft, radius: 20), border: Border.all(color: t.borderSubtle)),
          child: Column(children: [for (var i = 0; i < group.length; i++) _LedgerRow(entry: group[i], last: i == group.length - 1)]),
        ),
      ));
      group = [];
    }

    for (final e in _collapse(items)) {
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

  /// Figma 23a: consecutive free usages of the same kind collapse into one row ("5 battle votes").
  List<LedgerEntry> _collapse(List<LedgerEntry> items) {
    final out = <LedgerEntry>[];
    for (final e in items) {
      final prev = out.isEmpty ? null : out.last;
      final sameDay = prev != null && prev.createdAt.year == e.createdAt.year && prev.createdAt.month == e.createdAt.month && prev.createdAt.day == e.createdAt.day;
      if (prev != null && sameDay && e.amount < 0 && prev.amount < 0 && e.source == 'FREE' && prev.source == 'FREE' && e.reason == prev.reason && e.type == prev.type) {
        out[out.length - 1] = prev.merged(e);
      } else {
        out.add(e);
      }
    }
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
    final n = e.count;
    final kind = voting ? 'Voting' : 'Challenge';
    final title = switch (e.reason) {
      'PURCHASE' => '$kind pack · ${e.amount.abs()} credits',
      'VOTE' => n > 1 ? '$n battle votes' : 'Battle vote',
      'BATTLE_ENTRY' => n > 1 ? '$n battle entries' : 'Battle entry',
      _ => _reasonLabels[e.reason] ?? e.reason,
    };
    final how = switch (e.reason) {
      'PURCHASE' => 'Purchase',
      'MATCHMAKING_REFUND' => 'Entry expired',
      'DAILY_ALLOWANCE' => 'Daily allowance',
      _ => e.source == 'FREE' ? 'Free daily' : 'Purchased',
    };
    final sub = [kind, how, ?e.note, n > 1 ? 'by $time' : time].join(' · ');
    final (String icon, Color color) = switch (e.reason) {
      'DAILY_ALLOWANCE' => ('calendar-tick-bold', t.accentSecondary),
      'PURCHASE' => ('bag-2-bold', t.accentSecondary),
      'MATCHMAKING_REFUND' => ('rotate-left-bold', t.accentSecondary),
      'FREE_EXPIRED' => ('clock', t.textSecondary),
      'ADMIN_ADJUSTMENT' => ('info-circle', t.textSecondary),
      _ => (voting ? 'tick-square-bold' : 'flash-bold', t.textSecondary),
    };
    final amountNote = switch (e.reason) {
      'PURCHASE' => e.priceSar == null ? 'Purchased' : 'SAR ${e.priceSar}',
      'MATCHMAKING_REFUND' => e.source == 'FREE' ? 'To free' : 'To purchased',
      _ => e.source == 'FREE' ? 'Free' : 'Purchased',
    };
    return Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: t.borderSubtle))),
      child: Row(
        children: [
          Container(width: 40, height: 40, decoration: BoxDecoration(color: t.surfaceRaised, borderRadius: BorderRadius.circular(12)), child: Center(child: VIcon(icon, size: 20, color: color))),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: VduoText.label.copyWith(color: t.textPrimary)),
                Text(sub, style: VduoText.caption.copyWith(color: t.textMuted)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${plus ? '+' : '−'}${e.amount.abs()}',
                style: GoogleFonts.spaceGrotesk(fontSize: 17, fontWeight: FontWeight.w700, height: 22 / 17, color: plus ? t.accentText : t.textSecondary),
              ),
              Text(amountNote, style: VduoText.caption.copyWith(color: t.textMuted)),
            ],
          ),
        ],
      ),
    );
  }
}

// ───────────── Store (Figma 20 / 20a) ─────────────

class StoreScreen extends ConsumerStatefulWidget {
  const StoreScreen({super.key, this.initialTab = 0, this.fromBattle = false});

  final int initialTab;

  /// Opened from a battle's "no credits" sheet: success offers "Back to Battle".
  final bool fromBattle;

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
              const Padding(padding: EdgeInsets.fromLTRB(16, 4, 16, 20), child: PageTitle(title: 'Store', subtitle: 'Credit packs for voting and entering battles.')),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: TextTabs(tabs: const ['Voting Packs', 'Challenge Packs'], index: _tab, onChanged: (i) => setState(() => _tab = i))),
              const SizedBox(height: 20),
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
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: t.borderSubtle)),
                        child: Row(
                          children: [
                            VIcon(voting ? 'tick-square-bold' : 'flash-bold', size: 20, color: voting ? t.accentSecondary : _magenta),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('You have ${w.total} ${voting ? 'Voting' : 'Challenge'} Credits', style: VduoText.label.copyWith(color: t.textPrimary)),
                                  Text('${w.free} of ${w.dailyAllowance} free left today · ${w.purchased} purchased', style: VduoText.caption.copyWith(color: t.textMuted)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: GridView.count(
                        padding: EdgeInsets.zero,
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 16,
                        crossAxisSpacing: 16,
                        childAspectRatio: 171 / 172,
                        children: [for (final p in packs) _PackCard(pack: p, onTap: () => context.push('/store/review${widget.fromBattle ? '?from=battle' : ''}', extra: p))],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(children: [
                        VIcon('info-circle', size: 18, color: t.textMuted),
                        const SizedBox(width: 10),
                        Expanded(child: Text('Credits you buy are added to your wallet.', style: VduoText.caption.copyWith(color: t.textMuted))),
                      ]),
                    ),
                  ];
                },
              ),
            ],
          ),
          const _StatusScrim(),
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
    final tint = voting ? t.accentSecondary : _magenta;
    final radius = ContentCard.corners(Corner.bottomLeft);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [voting ? t.cardAccentTop : t.cardMagentaTop, t.cardBottom]),
            border: Border.all(color: tint.withValues(alpha: 0.45)),
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: Stack(children: [
              Positioned(
                left: voting ? -41 : 60,
                top: -51,
                width: 150,
                height: 110,
                child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(colors: [tint.withValues(alpha: 0.32), tint.withValues(alpha: 0)])))),
              ),
              Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(color: (voting ? t.accent : _magenta).withValues(alpha: 0.22), borderRadius: BorderRadius.circular(12)),
                      child: Center(child: VIcon(voting ? 'tick-square-bold' : 'flash-bold', size: 20, color: t.accentSecondary)),
                    ),
                    const SizedBox(height: 10),
                    Text('${pack.credits}', style: VduoText.hero.copyWith(color: t.textPrimary, fontSize: 40, height: 44 / 40, letterSpacing: -0.8)),
                    Text(voting ? 'Voting Credits' : 'Challenge Credits', style: VduoText.caption.copyWith(color: t.textMuted)),
                    const Spacer(),
                    Divider(color: t.borderSubtle, height: 1),
                    const SizedBox(height: 9),
                    Row(
                      children: [
                        Expanded(child: Text('SAR ${pack.priceSar}', style: VduoText.label.copyWith(color: t.textPrimary))),
                        VIcon('chevron-right', size: 20, color: t.accentSecondary),
                      ],
                    ),
                  ],
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

// ───────────── Purchase review & success (Figma 21 / 22, 21f) ─────────────

class PurchaseReviewScreen extends ConsumerStatefulWidget {
  const PurchaseReviewScreen({super.key, required this.pack, this.fromBattle = false});

  final CreditPack pack;
  final bool fromBattle;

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
      context.pushReplacement('/store/success${widget.fromBattle ? '?from=battle' : ''}', extra: (pack: widget.pack, before: before));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.isNetwork ? 'Your balance hasn’t changed. Try again.' : e.message);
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
                    if (_error != null) ...[VduoBanner(title: 'Purchase not completed', message: _error), const SizedBox(height: 20)],
                    _PackHero(pack: p),
                    const SizedBox(height: 20),
                    DetailsCard(
                      rows: [
                        DetailRow('Package', '$name Pack · ${p.credits} credits'),
                        DetailRow('Purchased $name Credits', w == null ? '—' : (_error != null ? '${w.purchased} (unchanged)' : '${w.purchased} → ${w.purchased + p.credits}')),
                        DetailRow('Available $name Credits', w == null ? '—' : (_error != null ? '${w.total} (unchanged)' : '${w.total} → ${w.total + p.credits}')),
                        DetailRow('Total', 'SAR ${p.priceSar}', strong: true),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Row(children: [
                      VIcon('info-circle', size: 18, color: t.textMuted),
                      const SizedBox(width: 10),
                      Expanded(child: Text('You still get ${w?.dailyAllowance ?? 5} free ${voting ? 'votes' : 'battle entries'} every day.', style: VduoText.caption.copyWith(color: t.textMuted))),
                    ]),
                    if (kDebugMode) ...[
                      const SizedBox(height: 10),
                      Row(children: [
                        VIcon('info-circle', size: 18, color: t.goldText),
                        const SizedBox(width: 10),
                        Expanded(child: Text('Test mode: no real payment is taken in this build.', style: VduoText.caption.copyWith(color: t.goldText))),
                      ]),
                    ],
                  ],
                ),
                Positioned(top: 0, left: 0, right: 0, child: FlowTopBar(filled: true, title: 'Review purchase')),
              ],
            ),
          ),
          ActionBar(children: [
            VduoButton(label: _error != null ? 'Review and try again' : 'Confirm purchase · SAR ${p.priceSar}', loading: _buying, onPressed: wallet == null ? null : () => _buy(wallet)),
          ]),
        ],
      ),
    );
  }
}

typedef PurchaseResult = ({CreditPack pack, Wallet before});

class PurchaseSuccessScreen extends ConsumerWidget {
  const PurchaseSuccessScreen({super.key, required this.result, this.fromBattle = false});

  final PurchaseResult result;
  final bool fromBattle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final p = result.pack;
    final voting = p.type == 'VOTING';
    final name = voting ? 'Voting' : 'Challenge';
    final before = voting ? result.before.voting : result.before.challenge;
    final now = ref.watch(walletProvider).value;
    final nowW = now == null ? null : (voting ? now.voting : now.challenge);
    final after = nowW?.total ?? before.total + p.credits;
    final purchasedAfter = nowW?.purchased ?? before.purchased + p.credits;
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: t.bg,
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, top + 40, 16, 24),
        children: [
          const Center(child: SuccessMedallion()),
          Text('Purchase complete', textAlign: TextAlign.center, style: VduoText.screenTitle.copyWith(color: t.textPrimary)),
          const SizedBox(height: 6),
          Text('${p.credits} $name Credits were added to your wallet.', textAlign: TextAlign.center, style: VduoText.body.copyWith(color: t.textSecondary)),
          const SizedBox(height: 26),
          DetailsCard(rows: [
            DetailRow('Package', '$name Pack · ${p.credits} credits'),
            DetailRow('Paid', 'SAR ${p.priceSar}'),
            DetailRow('Purchased $name Credits', '${before.purchased} → $purchasedAfter'),
            DetailRow('Available $name Credits', '${before.total} → $after', strong: true),
          ]),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (fromBattle)
              VduoButton(label: 'Back to Battle', onPressed: () {
                final router = GoRouter.of(context);
                router.pop();
                if (router.state.matchedLocation == '/store') router.pop();
              })
            else ...[
              VduoButton(
                label: 'View Wallet',
                onPressed: () {
                  final router = GoRouter.of(context);
                  router.pop();
                  if (router.state.matchedLocation == '/store') router.pop();
                  if (router.state.matchedLocation == '/wallet') router.pop();
                  router.push('/wallet', extra: (type: p.type, credits: p.credits));
                },
              ),
              const SizedBox(height: 4),
              VduoButton(label: 'Back to Store', variant: VduoButtonVariant.ghost, onPressed: () => context.pop()),
            ],
          ]),
        ),
      ),
    );
  }
}

/// Figma 21 package card (credit-card style: card-accent gradient, tinted border, corner light).
class _PackHero extends StatelessWidget {
  const _PackHero({required this.pack});
  final CreditPack pack;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final voting = pack.type == 'VOTING';
    final tint = voting ? t.accentSecondary : _magenta;
    final radius = ContentCard.corners(Corner.bottomLeft);
    return Container(
      height: 168,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [voting ? t.cardAccentTop2 : t.cardMagentaTop, t.cardBottom]),
        border: Border.all(color: tint.withValues(alpha: 0.5)),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(children: [
          Positioned(
            left: -71,
            top: -91,
            width: 260,
            height: 200,
            child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(colors: [tint.withValues(alpha: 0.35), tint.withValues(alpha: 0)])))),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: tint.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(12)),
                  child: Center(child: VIcon(voting ? 'tick-square-bold' : 'flash-bold', size: 20, color: tint)),
                ),
                const SizedBox(width: 12),
                Text('${voting ? 'VOTING' : 'CHALLENGE'} PACK', style: VduoText.overline.copyWith(color: t.accentText)),
              ]),
              const SizedBox(height: 16),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('${pack.credits}', style: VduoText.hero.copyWith(color: t.textPrimary, fontSize: 56, height: 60 / 56, letterSpacing: -1.68)),
                const SizedBox(width: 8),
                Expanded(child: Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('${voting ? 'Voting' : 'Challenge'} Credits', style: VduoText.secondary.copyWith(color: t.textSecondary)))),
                Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('SAR ${pack.priceSar}', style: VduoText.sectionTitle.copyWith(color: t.textPrimary))),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}
