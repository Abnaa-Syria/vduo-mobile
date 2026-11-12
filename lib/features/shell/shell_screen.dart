import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/valor_tokens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../ui/valor_button.dart';
import '../../ui/valor_chrome.dart';
import '../../ui/valor_widgets.dart';
import '../auth/auth_controller.dart';
import '../battles/arena_screen.dart';
import '../home/home_screen.dart';

/// The signed-in app: five tabs under one glass bottom navigation (Figma "Bottom Nav Item").
class ShellScreen extends ConsumerWidget {
  const ShellScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final tab = ref.watch(shellTabProvider);
    return PopScope(
      canPop: tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) ref.read(shellTabProvider.notifier).go(0);
      },
      child: Scaffold(
        backgroundColor: t.bg,
        extendBody: true,
        body: IndexedStack(
          index: tab,
          children: const [
            HomeScreen(),
            ArenaScreen(),
            SizedBox.shrink(), // Upload opens as its own flow
            _ComingSoon(title: 'Leaderboard', message: 'Weekly and monthly rankings by battle wins come in a later phase.', icon: Icons.leaderboard_outlined),
            _ProfilePlaceholder(),
          ],
        ),
        bottomNavigationBar: _BottomNav(
          index: tab,
          onTap: (i) => i == 2 ? context.push('/upload') : ref.read(shellTabProvider.notifier).go(i),
        ),
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.index, required this.onTap});

  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final bottom = MediaQuery.paddingOf(context).bottom;
    Widget item(int i, String icon, String label, {String? activeIcon}) {
      final active = index == i;
      return Expanded(
        child: Semantics(
          button: true,
          selected: active,
          label: label,
          excludeSemantics: true,
          child: InkResponse(
            onTap: () => onTap(i),
            radius: 40,
            child: SizedBox(
              height: 64,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  VIcon(active ? (activeIcon ?? icon) : icon, color: active ? t.accentSecondary : t.navInactive),
                  const SizedBox(height: 4),
                  FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, softWrap: false, style: ValorText.caption.copyWith(color: active ? t.textPrimary : t.navInactive))),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final barHeight = 64.0 + (bottom > 0 ? bottom : 10.0);
    return SizedBox(
      height: barHeight + 14,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: barHeight,
            child: ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                child: Container(
                  padding: EdgeInsets.only(left: 6, right: 6, bottom: bottom > 0 ? bottom : 10),
                  decoration: BoxDecoration(color: t.glassBar, border: Border(top: BorderSide(color: t.glassStroke))),
                  child: Row(
                    children: [
                      item(0, 'home-bold', 'Home'),
                      item(1, 'flash', 'Battles'),
                      const Expanded(child: SizedBox()),
                      item(3, 'ranking', 'Leaderboard'),
                      item(4, 'profile-circle', 'Profile'),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Upload sits raised above the bar.
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: Center(
              child: Semantics(
                button: true,
                label: 'Upload',
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onTap(2),
                  child: SizedBox(
                    width: 72,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [t.ctaStart, t.ctaMid, t.ctaEnd]),
                            boxShadow: [BoxShadow(color: t.accent.withValues(alpha: 0.5), blurRadius: 16, offset: const Offset(0, 4))],
                          ),
                          child: Center(child: VIcon('add', color: t.onAccent)),
                        ),
                        const SizedBox(height: 4),
                        Text('Upload', style: ValorText.caption.copyWith(color: t.textPrimary)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ComingSoon extends StatelessWidget {
  const _ComingSoon({required this.title, required this.message, required this.icon});

  final String title;
  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return AmbientBackground(child: Center(child: StateMessage(icon: icon, title: title, message: message)));
  }
}

class _ProfilePlaceholder extends ConsumerWidget {
  const _ProfilePlaceholder();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final user = ref.watch(authProvider).user;
    final wallet = ref.watch(walletProvider).value;
    final unread = ref.watch(unreadCountProvider).value ?? 0;
    final waiting = (ref.watch(myEntriesProvider).value ?? const <BattleEntry>[]).where((e) => e.waiting).toList();
    return AmbientBackground(
      child: RefreshIndicator(
        color: t.accentSecondary,
        backgroundColor: t.surfaceRaised,
        onRefresh: () async {
          refreshBattleData(ref);
          await ref.read(authProvider.notifier).refreshProfile().then((_) {}, onError: (_) {});
        },
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 24, 16, 120),
          children: [
            Row(
              children: [
                ValorAvatar(url: user?.avatarUrl, name: user?.username ?? '', size: 64, borderColor: t.accentSecondary, borderWidth: 1.5),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user?.username ?? '', style: ValorText.screenTitle.copyWith(color: t.textPrimary)),
                      Text(user?.email ?? '', style: ValorText.secondary.copyWith(color: t.textMuted)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                _Stat(label: 'Popularity', value: formatCount(user?.popularity ?? 0)),
                const SizedBox(width: 10),
                _Stat(label: 'Voting Credits', value: wallet == null ? '—' : '${wallet.voting.total}'),
                const SizedBox(width: 10),
                _Stat(label: 'Challenge Credits', value: wallet == null ? '—' : '${wallet.challenge.total}'),
              ],
            ),
            for (final e in waiting) ...[
              const SizedBox(height: 14),
              _MenuRow(
                icon: Icons.radar_rounded,
                title: 'Waiting for an opponent',
                subtitle: '${e.game.name} · ${e.weaponClass} · ${e.rank}',
                highlight: true,
                onTap: () => context.push('/entries/${e.id}'),
              ),
            ],
            const SizedBox(height: 20),
            Container(
              decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(24), border: Border.all(color: t.glassStroke)),
              child: Column(
                children: [
                  _MenuRow(icon: Icons.emoji_events_outlined, title: 'Battle history', subtitle: 'Wins, losses and records', onTap: () => context.push('/history')),
                  _MenuRow(icon: Icons.account_balance_wallet_outlined, title: 'Wallet', subtitle: 'Voting and Challenge Credits', onTap: () => context.push('/wallet')),
                  _MenuRow(icon: Icons.storefront_outlined, title: 'Store', subtitle: 'Credit packs', onTap: () => context.push('/store')),
                  _MenuRow(icon: Icons.notifications_none_rounded, title: 'Notifications', subtitle: unread > 0 ? '$unread unread' : 'All caught up', onTap: () => context.push('/notifications'), last: true),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text('Gallery, badges, customization and settings come in a later phase.', style: ValorText.caption.copyWith(color: t.textMuted)),
            const SizedBox(height: 24),
            ValorButton(label: 'Log out', variant: ValorButtonVariant.secondary, onPressed: () => ref.read(authProvider.notifier).logout()),
          ],
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.icon, required this.title, required this.subtitle, required this.onTap, this.last = false, this.highlight = false});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool last;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final row = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: highlight || last ? null : BoxDecoration(border: Border(bottom: BorderSide(color: t.borderSubtle))),
        child: Row(
          children: [
            Container(width: 40, height: 40, decoration: BoxDecoration(color: t.accentTint, borderRadius: BorderRadius.circular(12)), child: Icon(icon, size: 21, color: t.accentSecondary)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: ValorText.label.copyWith(color: t.textPrimary)),
                  Text(subtitle, style: ValorText.caption.copyWith(color: t.textSecondary)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: t.textSecondary),
          ],
        ),
      ),
    );
    if (!highlight) return row;
    return Container(decoration: BoxDecoration(color: t.accentTint, borderRadius: BorderRadius.circular(24), border: Border.all(color: t.accentStroke)), child: row);
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: t.borderSubtle)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: ValorText.sectionTitle.copyWith(color: t.textPrimary)),
            const SizedBox(height: 2),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ValorText.caption.copyWith(color: t.textMuted)),
          ],
        ),
      ),
    );
  }
}
