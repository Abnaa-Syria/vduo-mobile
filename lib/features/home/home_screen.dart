import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/valor_tokens.dart';
import '../../ui/valor_button.dart';
import '../../ui/valor_chrome.dart';
import '../auth/auth_controller.dart';

/// Temporary home: confirms the session works. The real Home (Figma 01) comes in phase 2.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final user = ref.watch(authProvider).user;
    return Scaffold(
      body: AmbientBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ValorLogo(),
                const SizedBox(height: 24),
                Text('Hi ${user?.username ?? 'there'}', style: ValorText.screenTitle.copyWith(color: t.textPrimary)),
                const SizedBox(height: 8),
                Text(
                  'You are logged in. Home, battles and voting come next.',
                  style: ValorText.body.copyWith(color: t.textSecondary),
                ),
                if (user != null) ...[
                  const SizedBox(height: 16),
                  Text('${user.email} · ${user.popularity} popularity', style: ValorText.secondary.copyWith(color: t.textMuted)),
                ],
                const Spacer(),
                ValorButton(label: 'Log out', variant: ValorButtonVariant.secondary, onPressed: () => ref.read(authProvider.notifier).logout()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
