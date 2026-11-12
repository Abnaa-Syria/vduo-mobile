import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/valor_tokens.dart';
import '../../ui/valor_button.dart';
import '../../ui/valor_chrome.dart';
import '../auth/auth_controller.dart';

class _Page {
  const _Page(this.image, this.stageHeight, this.title, this.body);
  final String image;
  final double stageHeight; // design height of the stage (width 390)
  final String title;
  final String body;
}

const _pages = [
  _Page('assets/images/onboarding-share.jpg', 660, 'Make your best moments seen.', 'Capture a highlight from any match and share it with the community.'),
  _Page('assets/images/onboarding-compete.jpg', 660, 'Two clips. One battle.', 'Same game. Anonymous 1v1. Best play wins.'),
  _Page('assets/images/onboarding-vote.jpg', 600, 'The community decides.', 'Anonymous clips. One final vote each.'),
];

/// Figma 00a / 00b / 00c — three onboarding steps (swipe or tap Next).
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    for (final p in _pages) {
      precacheImage(AssetImage(p.image), context);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _finish() => ref.read(authProvider.notifier).completeOnboarding();

  void _next() {
    if (_page == _pages.length - 1) return _finish();
    _controller.nextPage(duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final padding = MediaQuery.paddingOf(context);
    final last = _page == _pages.length - 1;
    return Scaffold(
      backgroundColor: t.bg,
      body: Stack(
        children: [
          PageView.builder(
            controller: _controller,
            itemCount: _pages.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (context, i) => _OnboardingPage(page: _pages[i], bottomInset: padding.bottom),
          ),
          if (!last)
            Positioned(
              top: padding.top + 4,
              right: 8,
              child: ValorButton(label: 'Skip', variant: ValorButtonVariant.ghost, expand: false, foreground: t.onMediaAccent, onPressed: _finish),
            ),
          Positioned(
            left: 16,
            right: 16,
            bottom: padding.bottom + 16,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                OnboardingProgress(step: _page, count: _pages.length),
                const SizedBox(height: 20),
                ValorButton(label: last ? 'Get Started' : 'Next', onPressed: _next),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OnboardingPage extends StatelessWidget {
  const _OnboardingPage({required this.page, required this.bottomInset});

  final _Page page;
  final double bottomInset;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return LayoutBuilder(builder: (context, size) {
      final stageHeight = size.maxWidth * page.stageHeight / 390;
      return Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: stageHeight,
            child: Image.asset(page.image, fit: BoxFit.cover, alignment: Alignment.topCenter, excludeFromSemantics: true),
          ),
          // Copy sits 24 above the progress dots (progress 6 + 20 + button 48 + 16 + inset).
          Positioned(
            left: 16,
            right: 16,
            bottom: bottomInset + 16 + 48 + 20 + 6 + 24,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(page.title, style: ValorText.hero.copyWith(color: t.onMedia)),
                const SizedBox(height: 12),
                Text(page.body, style: ValorText.body.copyWith(color: t.onMediaSecondary)),
              ],
            ),
          ),
        ],
      );
    });
  }
}
