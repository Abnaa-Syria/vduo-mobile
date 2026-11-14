import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../core/theme/app_theme.dart';
import '../core/theme/valor_tokens.dart';
import '../data/models.dart';

/// A VALOR icon (Vuesax glyph from the Figma icons library). `color: null` keeps the artwork colors.
class VIcon extends StatelessWidget {
  const VIcon(this.name, {super.key, this.size = 24, this.color});

  final String name;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
        'assets/icons/$name.svg',
        width: size,
        height: size,
        colorFilter: color == null ? null : ColorFilter.mode(color!, BlendMode.srcIn),
      );
}

String formatCount(int n) {
  final s = n.toString();
  final out = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
    out.write(s[i]);
  }
  return out.toString();
}

String formatClock(Duration d) {
  if (d.isNegative) d = Duration.zero;
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
}

String formatMinSec(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

String timeAgo(DateTime date) {
  final d = DateTime.now().difference(date);
  if (d.inMinutes < 1) return 'Just now';
  if (d.inMinutes < 60) return '${d.inMinutes}m ago';
  if (d.inHours < 24) return '${d.inHours}h ago';
  if (d.inDays < 7) return '${d.inDays}d ago';
  return '${(d.inDays / 7).floor()}w ago';
}

/// Rebuilds every second with the time left until [endsAt]; calls [onDone] once when it reaches zero.
class Countdown extends StatefulWidget {
  const Countdown({super.key, required this.endsAt, required this.builder, this.onDone});

  final DateTime endsAt;
  final Widget Function(BuildContext context, Duration left) builder;
  final VoidCallback? onDone;

  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown> {
  Timer? _timer;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    if (!mounted) return;
    setState(() {});
    if (!_done && !widget.endsAt.isAfter(DateTime.now())) {
      _done = true;
      widget.onDone?.call();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, widget.endsAt.difference(DateTime.now()));
}

/// Network image with a quiet placeholder (thumbnails, avatars).
class NetImage extends StatelessWidget {
  const NetImage(this.url, {super.key, this.fit = BoxFit.cover});

  final String? url;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final empty = ColoredBox(color: t.surfaceRaised);
    if (url == null || url!.isEmpty) return empty;
    return CachedNetworkImage(
      imageUrl: url!,
      fit: fit,
      fadeInDuration: const Duration(milliseconds: 200),
      placeholder: (_, _) => empty,
      errorWidget: (_, _, _) => empty,
    );
  }
}

/// Figma "Avatar": a revealed identity. Falls back to the first letter of the name.
class ValorAvatar extends StatelessWidget {
  const ValorAvatar({super.key, this.url, required this.name, this.size = 32, this.borderColor, this.borderWidth = 1});

  final String? url;
  final String name;
  final double size;
  final Color? borderColor;
  final double borderWidth;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: borderColor ?? t.borderSubtle, width: borderWidth)),
      child: ClipOval(
        child: url != null && url!.isNotEmpty
            ? NetImage(url)
            : Container(
                color: t.surfaceAccent,
                alignment: Alignment.center,
                child: Text(
                  name.isEmpty ? '?' : name[0].toUpperCase(),
                  style: ValorText.label.copyWith(color: t.textPrimary, fontSize: size * 0.42, height: 1),
                ),
              ),
      ),
    );
  }
}

/// Round glass play button drawn over media.
class PlayBadge extends StatelessWidget {
  const PlayBadge({super.key, this.size = 44, this.icon = Icons.play_arrow_rounded});

  final double size;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xB3090811),
          border: Border.all(color: const Color(0x29F7F3FF)),
        ),
        child: Icon(icon, color: Colors.white, size: size * 0.55),
      );
}

/// The gradient "VS" medallion that sits on the seam between two clips.
class VsMedallion extends StatelessWidget {
  const VsMedallion({super.key, this.size = 48, this.border = 3});

  final double size;
  final double border;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: t.bg, width: border),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [t.ctaStart, t.ctaMid, t.ctaEnd]),
      ),
      alignment: Alignment.center,
      child: Text('VS', style: ValorText.vs.copyWith(color: t.onAccent, fontSize: size >= 48 ? 18 : 13)),
    );
  }
}

/// Figma "Game Filter Chip" row: "All games" + one chip per game. 44 high, radius 12.
class GameChips extends StatelessWidget {
  const GameChips({super.key, required this.games, required this.selectedId, required this.onSelected});

  final List<Game> games;
  final String? selectedId;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: games.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final game = i == 0 ? null : games[i - 1];
          return _GameChip(label: game?.name ?? 'All games', selected: game?.id == selectedId, onTap: () => onSelected(game?.id));
        },
      ),
    );
  }
}

class _GameChip extends StatelessWidget {
  const _GameChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.only(left: 14, right: 16),
          decoration: BoxDecoration(
            color: selected ? t.accent : t.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? t.accent : t.borderSubtle),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              VIcon(selected ? 'game-bold' : 'game', size: 18, color: selected ? t.onAccent : t.textSecondary),
              const SizedBox(width: 8),
              Text(label, style: ValorText.label.copyWith(color: selected ? t.onAccent : t.textSecondary)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Section header: title on the left, optional text link on the right.
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.link, this.onLink});

  final String title;
  final String? link;
  final VoidCallback? onLink;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(child: Text(title, style: ValorText.sectionTitle.copyWith(color: t.textPrimary))),
          if (link != null)
            InkWell(
              onTap: onLink,
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                height: 44,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Text(link!, style: ValorText.label.copyWith(color: t.accentText)),
                  ),
                ),
              ),
            )
          else
            const SizedBox(height: 44),
        ],
      ),
    );
  }
}

/// Figma "Gradient/Signature Surface" + "FX/Rim Light — Signature": the volumetric violet
/// panel behind battles. With [notch] it carves the top-right socket the countdown floats in.
class SignatureSurface extends StatelessWidget {
  const SignatureSurface({super.key, required this.child, this.notch, this.radius = 36, this.highlight = false});

  final Widget child;

  /// Size of the carved top-right socket (Battle VS Card), or null for a plain panel.
  final Size? notch;
  final double radius;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return CustomPaint(painter: _SignaturePainter(t, notch, radius, highlight), child: child);
  }
}

class _SignaturePainter extends CustomPainter {
  _SignaturePainter(this.t, this.notch, this.radius, this.highlight);

  final ValorTokens t;
  final Size? notch;
  final double radius;
  final bool highlight;

  Path _path(Size s) {
    final r = radius;
    final p = Path();
    if (notch == null) {
      return p..addRRect(RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(r)));
    }
    final nw = notch!.width, nh = notch!.height;
    const a = 18.0, b = 22.0; // inner corner radii of the socket
    final x = s.width - nw; // where the top edge ends
    p.moveTo(r, 0);
    p.lineTo(x - a, 0);
    p.arcToPoint(Offset(x, a), radius: const Radius.circular(a));
    p.lineTo(x, nh - a);
    p.arcToPoint(Offset(x + a, nh), radius: const Radius.circular(a), clockwise: false);
    p.lineTo(s.width - b, nh);
    p.arcToPoint(Offset(s.width, nh + b), radius: const Radius.circular(b));
    p.lineTo(s.width, s.height - r);
    p.arcToPoint(Offset(s.width - r, s.height), radius: Radius.circular(r));
    p.lineTo(r, s.height);
    p.arcToPoint(Offset(0, s.height - r), radius: Radius.circular(r));
    p.lineTo(0, r);
    p.arcToPoint(Offset(r, 0), radius: Radius.circular(r));
    return p..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final path = _path(size);

    // Drop shadows: violet bloom + dark contact shadow.
    canvas.drawPath(path.shift(const Offset(0, 18)), Paint()..color = t.accent.withValues(alpha: 0.26)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 20));
    canvas.drawPath(path.shift(const Offset(0, 8)), Paint()..color = const Color(0x80000000)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));

    // Signature gradient.
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: const Alignment(-0.9, -1),
          end: const Alignment(0.7, 1),
          colors: [t.signature1, t.signature2, t.signature3],
          stops: const [0, 0.55, 1],
        ).createShader(rect),
    );

    canvas.save();
    canvas.clipPath(path);
    // Rim light: violet from the top, indigo from the bottom.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [t.accentSecondary.withValues(alpha: 0.30), t.accentSecondary.withValues(alpha: 0), t.ctaEnd.withValues(alpha: 0), t.ctaEnd.withValues(alpha: 0.35)],
          stops: const [0, 0.22, 0.72, 1],
        ).createShader(rect),
    );
    canvas.restore();

    // Edge stroke.
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = highlight ? 1.8 : 1.2
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [t.accentSecondary.withValues(alpha: highlight ? 0.95 : 0.6), t.accentSecondary.withValues(alpha: 0.12), t.accentSecondary.withValues(alpha: highlight ? 0.7 : 0.35)],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_SignaturePainter old) => old.t != t || old.notch != notch || old.radius != radius || old.highlight != highlight;
}

/// Loading / error / empty states used by lists and pages.
class StateMessage extends StatelessWidget {
  const StateMessage({super.key, required this.title, this.message, this.actionLabel, this.onAction, this.icon});

  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 32, color: t.textMuted), const SizedBox(height: 12)],
          Text(title, textAlign: TextAlign.center, style: ValorText.cardTitle.copyWith(color: t.textPrimary)),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(message!, textAlign: TextAlign.center, style: ValorText.secondary.copyWith(color: t.textSecondary)),
          ],
          if (actionLabel != null) ...[
            const SizedBox(height: 12),
            TextButton(onPressed: onAction, child: Text(actionLabel!, style: ValorText.label.copyWith(color: t.accentText))),
          ],
        ],
      ),
    );
  }
}

/// A pulsing block shown while content loads.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.height = 120, this.radius = 28});

  final double height;
  final double radius;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return FadeTransition(
      opacity: Tween(begin: 0.45, end: 1.0).animate(_c),
      child: Container(height: widget.height, decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(widget.radius))),
    );
  }
}
