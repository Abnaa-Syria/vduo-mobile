import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/valor_tokens.dart';
import '../../ui/valor_button.dart';
import '../../ui/valor_sheets.dart';
import '../../ui/valor_widgets.dart';
import 'auth_controller.dart';

/// Figma 00i — Referral recognized / 00i1 — Account created (no referral): shown once after sign-up.
class AccountCreatedScreen extends ConsumerWidget {
  const AccountCreatedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final auth = ref.watch(authProvider);
    final w = auth.welcome;
    final name = auth.user?.username ?? 'player';
    final applied = w?.referral == 'APPLIED' && w?.inviter != null;
    final invalid = w?.referral == 'INVALID';
    final top = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: t.bg,
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, top, 16, 24),
        children: [
          // Figma: ring top 75 below the status bar, title 32 under the ring.
          const SizedBox(
            height: 75 + 112 + 32,
            child: Stack(clipBehavior: Clip.none, children: [Positioned(left: 0, right: 0, top: 15, child: Center(child: SuccessMedallion()))]),
          ),
          Text('You’re in, $name', textAlign: TextAlign.center, style: ValorText.screenTitle.copyWith(color: t.textPrimary)),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              applied
                  ? 'Your account is ready. ${w!.inviter}’s invite was recognized.'
                  : invalid
                      ? 'Your account is ready. The invite link wasn’t valid, so no referral was applied.'
                      : 'Your account is ready. Share your best plays and enter your first battle.',
              textAlign: TextAlign.center,
              style: ValorText.body.copyWith(color: t.textSecondary),
            ),
          ),
          const SizedBox(height: 22),
          DetailsCard(rows: [
            if (applied) DetailRow('Invited by', w!.inviter!) else if (invalid) const DetailRow('Referral', 'Not applied'),
            const DetailRow('Account', 'Created'),
            if (applied) DetailRow('${w!.inviter} receives', '+${w.points} popularity'),
          ]),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          // Figma: the button sits 72 above the home-indicator area.
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 72),
          child: ValorButton(label: 'Start exploring', onPressed: () => ref.read(authProvider.notifier).finishWelcome()),
        ),
      ),
    );
  }
}
