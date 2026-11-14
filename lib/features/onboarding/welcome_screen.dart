import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/valor_tokens.dart';
import '../../ui/valor_button.dart';
import '../../ui/valor_chrome.dart';

/// Figma 00d — Welcome.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: t.bg,
      body: LayoutBuilder(builder: (context, size) {
        final s = size.maxWidth / 390;
        return Stack(
          children: [
            // Hero art — 1060×600 at x −335 in the 390-wide design, cropped by the screen.
            Positioned(
              left: -335 * s,
              top: 0,
              width: 1060 * s,
              height: 600 * s,
              child: Image.asset('assets/images/welcome-hero.jpg', fit: BoxFit.cover, excludeFromSemantics: true),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 640 * s,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0, 0.22, 0.6, 0.9],
                    colors: [Color(0x80090811), Color(0x0D090811), Color(0x8C090811), Color(0xFF090811)],
                  ),
                ),
              ),
            ),
            Positioned(
              left: -65 * s,
              bottom: 64 * s,
              width: 520 * s,
              height: 360 * s,
              child: SvgPicture.asset('assets/images/ambient-bottom.svg', fit: BoxFit.fill, colorFilter: context.tokens.ambientFilter('ambient-bottom')),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: bottom + 12,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Transform.translate(offset: const Offset(-4, 0), child: const ValorLogo(width: 200, height: 80)),
                  const SizedBox(height: 8),
                  Text('Where the best plays win.', style: ValorText.hero.copyWith(color: t.onMedia)),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: 340,
                    child: Text(
                      'Share your clips, battle anonymously, and let the community decide.',
                      style: ValorText.body.copyWith(color: t.textSecondary),
                    ),
                  ),
                  const SizedBox(height: 18),
                  ValorButton(label: 'Create Account', onPressed: () => context.push('/sign-up')),
                  const SizedBox(height: 10),
                  ValorButton(label: 'Log In', variant: ValorButtonVariant.secondary, onPressed: () => context.push('/login')),
                ],
              ),
            ),
          ],
        );
      }),
    );
  }
}
