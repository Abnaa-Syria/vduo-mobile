import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/valor_tokens.dart';
import 'valor_sheets.dart';

/// Top of a pushed (or tab) page: ambient light, optional back button, overline + title.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({super.key, this.overline, required this.title, this.subtitle, this.back = true, this.trailing, this.below, this.light});

  final String? overline;
  final String title;
  final String? subtitle;
  final bool back;
  final Widget? trailing;

  /// Extra content under the title (tabs, chips), drawn over the same ambient light.
  final Widget? below;

  /// Replaces the default violet + magenta ambient (e.g. the leaderboard's indigo arena light).
  final Widget? light;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final top = MediaQuery.paddingOf(context).top;
    // Clip.none: the ambient light fades out naturally instead of ending in a hard edge.
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (light != null)
          light!
        else ...[
          Positioned(
            left: -60,
            top: -80,
            width: 520,
            height: 380,
            child: SvgPicture.asset('assets/images/ambient-top-left.svg', fit: BoxFit.fill, colorFilter: context.tokens.ambientFilter('ambient-top-left')),
          ),
          Positioned(
            right: -120,
            top: -20,
            width: 360,
            height: 320,
            child: SvgPicture.asset('assets/images/ambient-magenta.svg', fit: BoxFit.fill, colorFilter: context.tokens.ambientFilter('ambient-magenta')),
          ),
        ],
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(height: top + (back ? 4 : 7)), // tab page (Figma 13): title top 13 below the status bar
            if (back)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: IconButton(
                  tooltip: 'Back',
                  onPressed: () => context.pop(),
                  icon: SvgPicture.asset('assets/icons/chevron-left.svg', width: 24, colorFilter: ColorFilter.mode(t.textPrimary, BlendMode.srcIn)),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: PageTitle(overline: overline, title: title, subtitle: subtitle, trailing: trailing),
            ),
            ?below,
          ],
        ),
      ],
    );
  }
}
