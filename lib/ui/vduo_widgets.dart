import 'dart:ui';
import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../core/theme/app_theme.dart';
import '../core/theme/vduo_tokens.dart';
import '../data/models.dart';
import '../core/config.dart';

/// A Vduo icon (Vuesax glyph from the Figma icons library). `color: null` keeps the artwork colors.
class VIcon extends StatelessWidget {
  const VIcon(this.name, {super.key, this.size = 24, this.color, this.semantic});

  final String name;
  final double size;
  final Color? color;
  final String? semantic;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
        'assets/icons/$name.svg',
        width: size,
        height: size,
        semanticsLabel: semantic,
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
      httpHeaders: AppConfig.mediaHeaders(url!),
      fit: fit,
      fadeInDuration: const Duration(milliseconds: 200),
      placeholder: (_, _) => empty,
      errorWidget: (_, _, _) => empty,
    );
  }
}

/// Figma "Avatar": a revealed identity. Falls back to the first letter of the name.
class VduoAvatar extends StatelessWidget {
  const VduoAvatar({super.key, this.url, required this.name, this.size = 32, this.borderColor, this.borderWidth = 1});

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
                color: t.surfaceRaised,
                alignment: Alignment.center,
                child: VIcon('user', size: size * 0.5, color: t.textMuted),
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
  Widget build(BuildContext context) => ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0x99090811), border: Border.all(color: const Color(0x1FF7F3FF))),
            child: Center(child: VIcon('play', size: size * 0.273)),
          ),
        ),
      );
}

/// The gradient "VS" medallion that sits on the seam between two clips.
class VsMedallion extends StatelessWidget {
  const VsMedallion({super.key, this.size = 48, this.border = 3, this.borderColor, this.small = false});

  final double size;
  final double border;
  final Color? borderColor;

  /// Inter Medium 12 label (Arena list tiles) instead of Display/VS.
  final bool small;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: borderColor ?? t.bg, width: border),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [t.ctaStart, t.ctaMid, t.ctaEnd]),
      ),
      alignment: Alignment.center,
      child: Text('VS', style: small ? VduoText.caption.copyWith(color: t.onAccent) : VduoText.vs.copyWith(color: t.onAccent, fontSize: size >= 48 ? 18 : 13)),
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
              Text(label, style: VduoText.label.copyWith(color: selected ? t.onAccent : t.textSecondary)),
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
          Expanded(child: Text(title, style: VduoText.sectionTitle.copyWith(color: t.textPrimary))),
          if (link != null)
            InkWell(
              onTap: onLink,
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                height: 44,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Text(link!, style: VduoText.label.copyWith(color: t.accentText)),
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
/// panel behind battles, hero cards and sheets.
/// - [notch]: carves the top-right socket the countdown floats in (Battle VS Card).
/// - [waist]: the hourglass battle stage (sides step in 10px around the middle).
/// - [borderRadius]: per-corner radii (Figma content shapes use 28/28/28 + a 12 "anchor" corner).
/// - [stroke] / [bloom]: the 1.2px gradient edge and the violet drop glow (off on flat hero cards).
class SignatureSurface extends StatelessWidget {
  const SignatureSurface({
    super.key,
    required this.child,
    this.notch,
    this.radius = 36,
    this.borderRadius,
    this.highlight = false,
    this.waist = false,
    this.stroke = true,
    this.bloom = true,
  });

  final Widget child;
  final Size? notch;
  final double radius;
  final BorderRadius? borderRadius;
  final bool highlight;
  final bool waist;
  final bool stroke;
  final bool bloom;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return CustomPaint(painter: _SignaturePainter(t, notch, borderRadius ?? BorderRadius.circular(radius), highlight, waist, stroke, bloom), child: child);
  }
}

/// Figma's two radial glows on Signature fills: magenta top-right, indigo bottom-left.
void paintSignatureGlows(Canvas canvas, Rect rect) {
  canvas.drawRect(
    rect,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.95, -0.95),
        radius: 0.9,
        colors: [const Color(0xFFDD58B2).withValues(alpha: 0.30), const Color(0x00DD58B2)],
      ).createShader(rect),
  );
  canvas.drawRect(
    rect,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.95, 0.95),
        radius: 0.95,
        colors: [const Color(0xFF3548A2).withValues(alpha: 0.38), const Color(0x003548A2)],
      ).createShader(rect),
  );
}

class _SignaturePainter extends CustomPainter {
  _SignaturePainter(this.t, this.notch, this.br, this.highlight, this.waist, this.stroke, this.bloom);

  final VduoTokens t;
  final Size? notch;
  final BorderRadius br;
  final bool highlight;
  final bool waist;
  final bool stroke;
  final bool bloom;

  Path _path(Size s) {
    final p = Path();
    if (waist) {
      // Hourglass stage: radius-36 rect whose sides step in 10px between h/2-31.5 and h/2+31.5.
      const r = 36.0, inset = 10.0, k = 5.45;
      final y1 = s.height / 2 - 31.5, y2 = s.height / 2 + 31.5;
      p.moveTo(r, 0);
      p.lineTo(s.width - r, 0);
      p.arcToPoint(Offset(s.width, r), radius: const Radius.circular(r));
      p.lineTo(s.width, y1 - k);
      p.arcToPoint(Offset(s.width - k, y1), radius: const Radius.circular(k));
      p.lineTo(s.width - inset + k, y1);
      p.arcToPoint(Offset(s.width - inset, y1 + k), radius: const Radius.circular(k), clockwise: false);
      p.lineTo(s.width - inset, y2 - k);
      p.arcToPoint(Offset(s.width - inset + k, y2), radius: const Radius.circular(k), clockwise: false);
      p.lineTo(s.width - k, y2);
      p.arcToPoint(Offset(s.width, y2 + k), radius: const Radius.circular(k));
      p.lineTo(s.width, s.height - r);
      p.arcToPoint(Offset(s.width - r, s.height), radius: const Radius.circular(r));
      p.lineTo(r, s.height);
      p.arcToPoint(Offset(0, s.height - r), radius: const Radius.circular(r));
      p.lineTo(0, y2 + k);
      p.arcToPoint(Offset(k, y2), radius: const Radius.circular(k));
      p.lineTo(inset - k, y2);
      p.arcToPoint(Offset(inset, y2 - k), radius: const Radius.circular(k), clockwise: false);
      p.lineTo(inset, y1 + k);
      p.arcToPoint(Offset(inset - k, y1), radius: const Radius.circular(k), clockwise: false);
      p.lineTo(k, y1);
      p.arcToPoint(Offset(0, y1 - k), radius: const Radius.circular(k));
      p.lineTo(0, r);
      p.arcToPoint(const Offset(r, 0), radius: const Radius.circular(r));
      return p..close();
    }
    if (notch == null) return p..addRRect(br.toRRect(Offset.zero & s));
    final r = br.topLeft.x;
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

    // Drop shadows: violet bloom (signature) or the content shadow, plus a dark contact shadow.
    if (bloom) {
      canvas.drawPath(path.shift(const Offset(0, 18)), Paint()..color = t.accent.withValues(alpha: 0.26)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 20));
      canvas.drawPath(path.shift(const Offset(0, 8)), Paint()..color = const Color(0x80000000)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
    } else {
      canvas.drawPath(path.shift(const Offset(0, 12)), Paint()..color = const Color(0x73000000)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14));
    }

    canvas.save();
    canvas.clipPath(path);
    // Signature gradient + its two radial glows.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: const Alignment(-0.9, -1),
          end: const Alignment(0.7, 1),
          colors: [t.signature1, t.signature2, t.signature3],
          stops: const [0, 0.58, 1],
        ).createShader(rect),
    );
    paintSignatureGlows(canvas, rect);
    // Rim light (inner shadows): lilac from the top, indigo from the bottom.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [t.accentSecondary.withValues(alpha: 0.30), t.accentSecondary.withValues(alpha: 0), const Color(0x003548A2), const Color(0x733548A2)],
          stops: const [0, 0.2, 0.72, 1],
        ).createShader(rect),
    );
    canvas.restore();

    if (!stroke) return;
    // Edge stroke: #D9C4FF@.55 → #B38BFF@.04 (.42) → #3548A2@.40.
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = highlight ? 1.8 : 1.2
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0, 0.42, 1],
          colors: [const Color(0xFFD9C4FF).withValues(alpha: highlight ? 0.9 : 0.55), t.accentSecondary.withValues(alpha: 0.04), const Color(0xFF3548A2).withValues(alpha: 0.40)],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_SignaturePainter old) =>
      old.t != t || old.notch != notch || old.br != br || old.highlight != highlight || old.waist != waist || old.stroke != stroke || old.bloom != bloom;
}

enum Corner { topLeft, topRight, bottomRight, bottomLeft }

/// Figma content card ("FX/Rim Light — Content"): three 28 corners + one 12 anchor corner, no border,
/// drop shadow 0,12/28 @.45 and a soft lilac inner glow from the top.
class ContentCard extends StatelessWidget {
  const ContentCard({
    super.key,
    required this.child,
    this.anchor = Corner.bottomLeft,
    this.radius = 28,
    this.anchorRadius = 12,
    this.padding = EdgeInsets.zero,
    this.color,
    this.gradient,
    this.border,
    this.shadow = true,
  });

  final Widget child;
  final Corner? anchor;
  final double radius;
  final double anchorRadius;
  final EdgeInsets padding;
  final Color? color;
  final Gradient? gradient;
  final BoxBorder? border;
  final bool shadow;

  static BorderRadius corners(Corner? anchor, {double radius = 28, double small = 12}) => BorderRadius.only(
        topLeft: Radius.circular(anchor == Corner.topLeft ? small : radius),
        topRight: Radius.circular(anchor == Corner.topRight ? small : radius),
        bottomRight: Radius.circular(anchor == Corner.bottomRight ? small : radius),
        bottomLeft: Radius.circular(anchor == Corner.bottomLeft ? small : radius),
      );

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final br = corners(anchor, radius: radius, small: anchorRadius);
    return Container(
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? t.surface) : null,
        gradient: gradient,
        borderRadius: br,
        border: border,
        boxShadow: shadow ? const [BoxShadow(color: Color(0x73000000), blurRadius: 28, offset: Offset(0, 12))] : null,
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: br,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: const Alignment(0, -0.55),
          colors: [t.accentSecondary.withValues(alpha: 0.10), t.accentSecondary.withValues(alpha: 0)],
        ),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// Figma "Details card": key/value rows (tl12 · tr/br/bl 28, cardTop→cardBottom, rim border).
class DetailsCard extends StatelessWidget {
  const DetailsCard({super.key, required this.rows, this.anchor = Corner.topLeft});

  final List<Widget> rows;
  final Corner anchor;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      decoration: BoxDecoration(
        borderRadius: ContentCard.corners(anchor),
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [t.cardTop, t.cardBottom]),
        border: Border.all(color: t.rimStart),
      ),
      child: Column(children: [
        for (var i = 0; i < rows.length; i++) ...[if (i > 0) Divider(height: 1, thickness: 1, color: t.borderSubtle), rows[i]],
      ]),
    );
  }
}

/// One row of a [DetailsCard]: label left, value right (py14). [strong] = total-style row.
class DetailRow extends StatelessWidget {
  const DetailRow(this.label, this.value, {super.key, this.valueColor, this.strong = false, this.trailing});

  final String label;
  final String value;
  final Color? valueColor;
  final bool strong;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(children: [
        Expanded(child: Text(label, style: (strong ? VduoText.label : VduoText.secondary).copyWith(color: strong ? t.textPrimary : t.textSecondary))),
        trailing ?? Text(value, textAlign: TextAlign.right, style: (strong ? VduoText.sectionTitle : VduoText.label).copyWith(color: valueColor ?? t.textPrimary)),
      ]),
    );
  }
}

/// Figma info note: accent-tint-soft panel, info-circle 18, caption text.
class InfoNote extends StatelessWidget {
  const InfoNote(this.text, {super.key, this.icon = 'info-circle'});

  final String text;
  final String icon;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: t.accentTintSoft, borderRadius: BorderRadius.circular(12), border: Border.all(color: t.accentStrokeSoft)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        VIcon(icon, size: 18, color: t.accentText),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: VduoText.caption.copyWith(color: t.textSecondary))),
      ]),
    );
  }
}

/// Figma plain note row (no panel): icon 18 + caption, gap 8.
class NoteRow extends StatelessWidget {
  const NoteRow(this.text, {super.key, this.icon = 'info-circle', this.color});

  final String text;
  final String icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      VIcon(icon, size: 18, color: color ?? t.textMuted),
      const SizedBox(width: 8),
      Expanded(child: Text(text, style: VduoText.caption.copyWith(color: t.textMuted))),
    ]);
  }
}

/// Centred pill toast (Figma 18a): success check + label.
void showVduoToast(BuildContext context, String text, {bool success = true}) {
  final t = context.tokens;
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
    behavior: SnackBarBehavior.floating,
    backgroundColor: Colors.transparent,
    elevation: 0,
    padding: EdgeInsets.zero,
    duration: const Duration(seconds: 2),
    content: Center(
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
        decoration: BoxDecoration(
          color: t.surfaceRaised,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: t.borderSubtle),
          boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 14, offset: Offset(0, 6))],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (success) ...[VIcon('tick-circle-bold', size: 18, color: t.successText), const SizedBox(width: 8)],
          Flexible(child: Text(text, style: VduoText.label.copyWith(color: t.textPrimary))),
        ]),
      ),
    ),
  ));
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
          Text(title, textAlign: TextAlign.center, style: VduoText.cardTitle.copyWith(color: t.textPrimary)),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(message!, textAlign: TextAlign.center, style: VduoText.secondary.copyWith(color: t.textSecondary)),
          ],
          if (actionLabel != null) ...[
            const SizedBox(height: 12),
            TextButton(onPressed: onAction, child: Text(actionLabel!, style: VduoText.label.copyWith(color: t.accentText))),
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

/// Figma hero atmosphere: art, a violet re-light with blend mode "color", and a fade into the page.
/// Used on Battle Arena (07), Results (09) and History (10).
class HeroAtmosphere extends StatelessWidget {
  const HeroAtmosphere({
    super.key,
    required this.image,
    required this.height,
    this.relight = 0.55,
    this.fade = const [0.55, 0.25, 0.55, 1],
    this.fadeStops = const [0, 0.25, 0.6, 0.92],
    this.alignment = Alignment.center,
  });

  final String image;
  final double height;
  final double relight;
  final List<double> fade;
  final List<double> fadeStops;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SizedBox(
      height: height,
      child: ClipRect(
        child: Stack(fit: StackFit.expand, children: [
        ColorFiltered(
          colorFilter: ColorFilter.mode(t.accent.withValues(alpha: relight), BlendMode.color),
          child: Image.asset(image, fit: BoxFit.cover, alignment: alignment),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: fadeStops,
              colors: [for (final a in fade) t.bg.withValues(alpha: a)],
            ),
          ),
        ),
      ]),
      ),
    );
  }
}
