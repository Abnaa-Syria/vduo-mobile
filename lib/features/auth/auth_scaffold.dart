import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/valor_tokens.dart';
import '../../ui/valor_chrome.dart';

/// Layout shared by Sign Up, Log In and Forgot Password (Figma 00e / 00f / 00g):
/// ambient light, glass top bar, logo + heading + form, and a fixed action bar.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    required this.action,
    this.onBack,
    this.header,
  });

  /// Between the logo and the heading (e.g. the "Invited by" pill, Figma 00h).
  final Widget? header;

  final String title;
  final String subtitle;
  final List<Widget> children;
  final Widget action;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: t.bg,
      body: AmbientBackground(
        child: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(16, top + 68, 16, 32),
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      child: AutofillGroup(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const ValorLogo(),
                            const SizedBox(height: 16),
                            if (header != null) ...[header!, const SizedBox(height: 16)],
                            Text(title, style: ValorText.screenTitle.copyWith(color: t.textPrimary)),
                            const SizedBox(height: 8),
                            Text(subtitle, style: ValorText.body.copyWith(color: t.textSecondary)),
                            const SizedBox(height: 16),
                            ...children,
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(left: 0, right: 0, top: 0, child: FlowTopBar(onBack: onBack)),
                ],
              ),
            ),
            ActionBar(children: [action]),
          ],
        ),
      ),
    );
  }
}

/// "Already have an account? Log In" style row.
class SwitchRow extends StatelessWidget {
  const SwitchRow({super.key, required this.text, required this.link, required this.onTap});

  final String text;
  final String link;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(text, style: ValorText.secondary.copyWith(color: t.textSecondary)),
        const SizedBox(width: 6),
        TextLink(label: link, onTap: onTap),
      ],
    );
  }
}

class TextLink extends StatelessWidget {
  const TextLink({super.key, required this.label, required this.onTap, this.padding = const EdgeInsets.symmetric(horizontal: 4)});

  final String label;
  final VoidCallback onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: padding,
          child: Center(widthFactor: 1, child: Text(label, style: ValorText.label.copyWith(color: context.tokens.accentText))),
        ),
      ),
    );
  }
}
