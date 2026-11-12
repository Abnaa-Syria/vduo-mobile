import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../core/theme/valor_tokens.dart';
import '../../ui/valor_chrome.dart';

/// Figma 00 — Splash. Lights are placed relative to the logo, which sits in the middle.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      backgroundColor: t.bg,
      body: LayoutBuilder(builder: (context, size) {
        final s = size.maxWidth / 390; // design width
        final cy = size.maxHeight / 2; // logo centre (design: y = 416 of 844)
        double y(double designY) => cy + (designY - 416) * s;
        Widget light(String asset, double x, double top, double w, double h) => Positioned(
              left: x * s,
              top: y(top),
              width: w * s,
              height: h * s,
              child: SvgPicture.asset(asset, fit: BoxFit.fill),
            );
        return Stack(
          children: [
            light('assets/images/splash-core-light.svg', -105, 120, 600, 600),
            light('assets/images/splash-magenta-key.svg', 150, -170, 440, 420),
            light('assets/images/splash-indigo-fill.svg', -220, 560, 520, 460),
            light('assets/images/splash-light-pillar.svg', 125, 60, 140, 720),
            Positioned(
              left: 30 * s,
              top: y(512),
              width: 330 * s,
              height: 1,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [Color(0x00B38BFF), Color(0x8CD9C4FF), Color(0x00B38BFF)]),
                ),
              ),
            ),
            Positioned(left: 35 * s, top: y(352), child: ValorLogo(width: 320 * s, height: 128 * s)),
          ],
        );
      }),
    );
  }
}
