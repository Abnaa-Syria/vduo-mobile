import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/valor_tokens.dart';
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
            _ComingSoon(title: 'Upload', message: 'Publish a clip or enter a 1v1 battle. This flow is the next phase.', icon: Icons.add_circle_outline_rounded),
            _ComingSoon(title: 'Leaderboard', message: 'Weekly and monthly rankings by battle wins come in a later phase.', icon: Icons.leaderboard_outlined),
            _ProfilePlaceholder(),
          ],
        ),
        bottomNavigationBar: _BottomNav(index: tab, onTap: (i) => ref.read(shellTabProvider.notifier).go(i)),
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
    return AmbientBackground(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 110),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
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
              const SizedBox(height: 20),
              Text('The full profile, gallery, badges and customization come in a later phase.', style: ValorText.secondary.copyWith(color: t.textSecondary)),
              const Spacer(),
              ValorButton(label: 'Log out', variant: ValorButtonVariant.secondary, onPressed: () => ref.read(authProvider.notifier).logout()),
            ],
          ),
        ),
      ),
    );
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
