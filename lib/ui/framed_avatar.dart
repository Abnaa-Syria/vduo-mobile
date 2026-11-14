import 'package:flutter/material.dart';

import '../core/theme/valor_tokens.dart';
import 'valor_widgets.dart';

/// A cosmetic frame as the API returns it: ring artwork + where the avatar and ring sit
/// (fractions of a square canvas). Same maths as the dashboard's FramePreview.
class FrameStyle {
  const FrameStyle({this.ringUrl, this.glow = const Color(0xFF7C3AED), this.avatar = const Rect.fromLTWH(32 / 168, 32 / 168, 104 / 168, 104 / 168), this.ring = const Rect.fromLTWH(12 / 168, 12 / 168, 144 / 168, 144 / 168)});

  final String? ringUrl;
  final Color glow;
  final Rect avatar;
  final Rect ring;

  static FrameStyle? fromJson(Object? json) {
    if (json is! Map) return null;
    final meta = (json['metadata'] as Map?)?.cast<String, dynamic>() ?? const {};
    final layout = (meta['layout'] as Map?)?.cast<String, dynamic>();
    double n(Map? m, String k, double d) => (m?[k] is num) ? (m![k] as num).toDouble() : d;
    final a = layout?['avatar'] as Map?;
    final r = layout?['ring'] as Map?;
    Color glow = const Color(0xFF7C3AED);
    final g = meta['glowColor'];
    if (g is String && g.length == 7 && g.startsWith('#')) glow = Color(int.parse('FF${g.substring(1)}', radix: 16));
    return FrameStyle(
      ringUrl: json['assetUrl'] as String?,
      glow: glow,
      avatar: Rect.fromLTWH(n(a, 'x', 32 / 168), n(a, 'y', 32 / 168), n(a, 'size', 104 / 168), n(a, 'size', 104 / 168)),
      ring: Rect.fromLTWH(n(r, 'x', 12 / 168), n(r, 'y', 12 / 168), n(r, 'width', 144 / 168), n(r, 'height', 144 / 168)),
    );
  }
}

/// Avatar inside the player's equipped frame. [size] is the whole canvas (ring included).
class FramedAvatar extends StatelessWidget {
  const FramedAvatar({super.key, this.url, required this.name, this.frame, this.size = 120, this.glow = true});

  final String? url;
  final String name;
  final FrameStyle? frame;
  final double size;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final f = frame ?? const FrameStyle();
    Rect px(Rect r) => Rect.fromLTWH(r.left * size, r.top * size, r.width * size, r.height * size);
    final a = px(f.avatar);
    final r = px(f.ring);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (glow)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: f.glow.withValues(alpha: 0.45), blurRadius: size * 0.22, spreadRadius: -size * 0.08)]),
              ),
            ),
          Positioned.fromRect(
            rect: a,
            child: ClipOval(
              child: url != null && url!.isNotEmpty
                  ? NetImage(url)
                  : Container(
                      color: t.surfaceRaised,
                      alignment: Alignment.center,
                      child: VIcon('user', size: a.width * 0.41, color: t.textMuted),
                    ),
            ),
          ),
          if (f.ringUrl != null)
            Positioned.fromRect(rect: r, child: IgnorePointer(child: NetImage(f.ringUrl, fit: BoxFit.contain)))
          else
            // No frame equipped: Figma's default gradient ring around the photo.
            Positioned.fromRect(
              rect: Rect.fromCenter(center: a.center, width: a.width * 110 / 98, height: a.height * 110 / 98),
              child: IgnorePointer(child: CustomPaint(painter: _DefaultRing(t.accentSecondary, t.ctaEnd, a.width * 2.5 / 98))),
            ),
        ],
      ),
    );
  }
}

class _DefaultRing extends CustomPainter {
  _DefaultRing(this.a, this.b, this.width);
  final Color a;
  final Color b;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.drawCircle(
      r.center,
      size.width / 2 - width / 2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..shader = SweepGradient(colors: [a, b, a.withValues(alpha: 0.7), a]).createShader(r),
    );
  }

  @override
  bool shouldRepaint(_DefaultRing old) => old.a != a || old.b != b || old.width != width;
}
