import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/valor_tokens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../ui/screen_header.dart';
import '../../ui/valor_sheets.dart';
import '../../ui/valor_widgets.dart';
import '../auth/auth_controller.dart';

/// Podium spot styles (Figma 13, node 153:2605): #1 gold, #2 violet, #3 magenta.
/// Geometry is the Figma frame's absolute layout inside a 390×352 podium.
class _Spot {
  const _Spot({
    required this.top,
    required this.border,
    required this.number,
    required this.plinth,
    required this.radius,
    required this.ringTop,
    required this.ring,
    required this.ringStroke,
    required this.ringWidth,
    required this.ringGlow,
    required this.ringBlur,
    required this.light,
    required this.numberSize,
  });
  final Color top;
  final Color border;
  final List<Color> number;
  final Rect plinth;
  final BorderRadius radius;
  final double ringTop;
  final double ring;
  final List<Color> ringStroke;
  final double ringWidth;
  final Color ringGlow;
  final double ringBlur;
  final Color light;
  final double numberSize;
}

/// Figma 13 values are VALOR Night. Other themes swap the violet / magenta / indigo for their own
/// accent colours; #1 keeps its gold (the winner's colour in every theme).
bool _isNight(ValorTokens t) => t.accent == ValorTokens.night.accent && t.accentSecondary == ValorTokens.night.accentSecondary;

/// [night] in VALOR Night, otherwise [themed].
Color _pick(ValorTokens t, Color night, Color themed) => _isNight(t) ? night : themed;

Color _light(Color c, double amount) => Color.lerp(c, const Color(0xFFFFFFFF), amount)!;

List<_Spot> _spots(ValorTokens t) => [
      _Spot(
        top: _pick(t, const Color(0xFF3A2A66), t.hero1),
        border: const Color(0xB3E8C27A),
        number: const [Color(0xFFF6DFA6), Color(0xFFC9973F)],
        plinth: const Rect.fromLTWH(132, 196, 126, 156),
        radius: const BorderRadius.vertical(top: Radius.circular(28)),
        ringTop: 45,
        ring: 98,
        ringStroke: const [Color(0xFFF6DFA6), Color(0xFFC9973F)],
        ringWidth: 2,
        ringGlow: const Color(0x59E8C27A),
        ringBlur: 11,
        light: const Color(0xFFE8C27A),
        numberSize: 64,
      ),
      _Spot(
        top: _pick(t, const Color(0xFF2C2350), t.cardAccentTop2),
        border: t.accentSecondary.withValues(alpha: 0.7),
        number: [_pick(t, const Color(0xFFE4D8FF), _light(t.accentSecondary, 0.65)), _pick(t, const Color(0xFF8E6CD8), t.accentSecondary)],
        plinth: const Rect.fromLTWH(16, 248, 108, 104),
        radius: const BorderRadius.only(topLeft: Radius.circular(28), topRight: Radius.circular(10)),
        ringTop: 123,
        ring: 76,
        ringStroke: [t.accentSecondary, t.accentSecondary],
        ringWidth: 1.5,
        ringGlow: t.accent.withValues(alpha: 0.45),
        ringBlur: 9,
        light: t.accentSecondary,
        numberSize: 48,
      ),
      _Spot(
        top: _pick(t, const Color(0xFF2A1F45), t.cardMagentaTop),
        border: _pick(t, const Color(0xB3DD58B2), t.accent.withValues(alpha: 0.7)),
        number: [_pick(t, const Color(0xFFF4C6E4), _light(t.accent, 0.6)), _pick(t, const Color(0xFFB04A92), t.accent)],
        plinth: const Rect.fromLTWH(266, 272, 108, 80),
        radius: const BorderRadius.only(topLeft: Radius.circular(10), topRight: Radius.circular(28)),
        ringTop: 147,
        ring: 76,
        ringStroke: [_pick(t, const Color(0xFFDD58B2), t.accent), _pick(t, const Color(0xFFDD58B2), t.accent)],
        ringWidth: 1.5,
        ringGlow: _pick(t, const Color(0x59DD58B2), t.accent.withValues(alpha: 0.35)),
        ringBlur: 9,
        light: _pick(t, const Color(0xFFDD58B2), t.accent),
        numberSize: 48,
      ),
    ];

/// Figma 13 — Leaderboard tab: weekly / monthly, podium for the top three, rankings card, my row pinned.
class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  ConsumerState<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends ConsumerState<LeaderboardScreen> {
  int _tab = 0;
  String get _period => _tab == 0 ? 'weekly' : 'monthly';

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final async = ref.watch(leaderboardProvider(_period));
    final board = async.value;
    final me = ref.watch(authProvider).user?.id;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final mine = board?.me;
    final top10 = board?.items.take(10).toList() ?? const <LeaderboardRow>[];
    final meVisible = mine != null && top10.any((r) => r.player.id == mine.player.id);
    final pinned = mine != null && !meVisible;

    return Stack(
      children: [
        RefreshIndicator(
          color: t.accentSecondary,
          backgroundColor: t.surfaceRaised,
          onRefresh: () async {
            ref.invalidate(leaderboardProvider(_period));
            await ref.read(leaderboardProvider(_period).future).then((_) {}, onError: (_) {});
          },
          child: ListView(
            padding: EdgeInsets.zero,
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              _Box(
                child: ScreenHeader(
                  back: false,
                  light: const _ArenaLight(),
                  title: 'Leaderboard',
                  subtitle: 'The community’s standout players.',
                  below: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 14, 8, 0),
                    child: TextTabs(tabs: const ['Weekly', 'Monthly'], index: _tab, onChanged: (i) => setState(() => _tab = i)),
                  ),
                ),
              ),
              if (board == null)
                _Box(
                  child: async.hasError ? PageError(error: async.error!, onRetry: () => ref.invalidate(leaderboardProvider(_period))) : const PageLoading(),
                )
              else if (board.items.isEmpty)
                const _Box(
                  child: StateMessage(icon: Icons.emoji_events_outlined, title: 'No winners yet', message: 'Win a 1v1 battle to be the first name on the board.'),
                )
              else ...[
                _Box(child: _Podium(rows: board.items.take(3).toList())),
                if (top10.length > 3) ...[
                  _Box(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                      child: Text('Rankings', style: ValorText.sectionTitle.copyWith(color: t.textPrimary)),
                    ),
                  ),
                  _Box(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: ContentCard.corners(Corner.bottomLeft),
                          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_pick(t, const Color(0xFF1A1529), t.cardTop), t.cardBottom]),
                          border: Border.all(color: t.rimStart),
                        ),
                        child: Column(
                          children: [
                            for (var i = 3; i < top10.length; i++) ...[
                              if (i > 3) const Divider(height: 1, thickness: 1, indent: 52, color: Color(0x0FFFFFFF)),
                              _RankRow(row: top10[i], isMe: top10[i].player.id == me),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
                _Box(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16, 14, 16, bottom + (pinned ? 200 : 140)),
                    child: Text(
                      pinned ? 'Top 10 · Your position is pinned below' : '',
                      textAlign: TextAlign.center,
                      style: ValorText.caption.copyWith(color: t.textMuted),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        // My standing, pinned above the tab bar when I'm not in the top 10.
        if (pinned) ...[
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: bottom + 64 + 140,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, 0.36, 1], colors: [t.bg.withValues(alpha: 0), t.bg.withValues(alpha: 0.96), t.bg]),
                ),
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: bottom + 64 + 18,
            child: _PinnedMe(row: mine),
          ),
        ],
      ],
    );
  }
}

/// Figma "Arena light — indigo": 520×420 ellipse at (−65, 60), #3548A2 at 42%, blur 60.
class _ArenaLight extends StatelessWidget {
  const _ArenaLight();

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: -65,
      top: 60,
      width: 520,
      height: 420,
      child: IgnorePointer(child: CustomPaint(painter: _BlurPainter.ellipse(_pick(context.tokens, const Color(0xFF3548A2), context.tokens.accent).withValues(alpha: 0.42), 60))),
    );
  }
}

/// Paints a blurred shape (Figma layer blur: Gaussian, σ = stdDeviation).
class _BlurPainter extends CustomPainter {
  const _BlurPainter.ellipse(this.color, this.sigma) : trapezoid = null, gradient = null;
  const _BlurPainter.spotlight(this.trapezoid, this.gradient, this.sigma) : color = null;

  final Color? color;
  final double sigma;

  /// Top-left x, top-right x, bottom-right x, bottom-left x (relative to the box).
  final List<double>? trapezoid;
  final Gradient? gradient;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..maskFilter = MaskFilter.blur(BlurStyle.normal, sigma);
    final rect = Offset.zero & size;
    final q = trapezoid;
    if (q != null) {
      paint.shader = gradient!.createShader(rect);
      canvas.drawPath(
        Path()
          ..moveTo(q[0], 0)
          ..lineTo(q[1], 0)
          ..lineTo(q[2], size.height)
          ..lineTo(q[3], size.height)
          ..close(),
        paint,
      );
    } else {
      paint.color = color!;
      canvas.drawOval(rect, paint);
    }
  }

  @override
  bool shouldRepaint(_BlurPainter old) => old.color != color || old.sigma != sigma;
}

/// Figma 13 "Top 3 — podium": 390×352, spotlight on #1, podium glow, three plinths, ringed avatars.
class _Podium extends StatelessWidget {
  const _Podium({required this.rows});
  final List<LeaderboardRow> rows;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    LeaderboardRow? at(int i) => rows.length > i ? rows[i] : null;
    final sp = _spots(t);
    final spots = [(at(1), sp[1], 2), (at(0), sp[0], 1), (at(2), sp[2], 3)];
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: 390,
          height: 352,
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              // Spotlight on #1: 146×204 trapezoid, violet 0 → 20% → 0, blur 9.
              Positioned(
                left: 122,
                top: 0,
                width: 146,
                height: 204,
                child: CustomPaint(
                  painter: _BlurPainter.spotlight(
                    const [50, 96, 146, 0],
                    LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, 0.55, 1], colors: [t.accentSecondary.withValues(alpha: 0), t.accentSecondary.withValues(alpha: 0.2), t.accentSecondary.withValues(alpha: 0)]),
                    9,
                  ),
                ),
              ),
              // Podium glow: 360×160 ellipse, #7C3AED at 28%, blur 35.
              Positioned(left: 15, top: 214, width: 360, height: 160, child: CustomPaint(painter: _BlurPainter.ellipse(t.accent.withValues(alpha: 0.28), 35))),
              for (final (row, spot, rank) in spots) ...[
                Positioned.fromRect(
                  rect: spot.plinth,
                  child: _Plinth(spot: spot, rank: rank),
                ),
                if (row != null) ..._person(context, t, row, spot, rank),
              ],
              if (at(0) != null) const Positioned(left: 182, top: 14, child: VIcon('crown-bold', size: 26, color: Color(0xFFE8C27A))),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _person(BuildContext context, ValorTokens t, LeaderboardRow row, _Spot spot, int rank) {
    final cx = spot.plinth.center.dx;
    final first = rank == 1;
    void open() => context.push('/players/${row.player.id}');
    return [
      Positioned(
        left: cx - spot.ring / 2,
        top: spot.ringTop,
        child: GestureDetector(
          onTap: open,
          child: _Ring(row: row, spot: spot),
        ),
      ),
      Positioned(
        left: cx - 62,
        width: 124,
        top: spot.ringTop + spot.ring + (first ? 5 : 3),
        child: GestureDetector(
          onTap: open,
          child: Column(
            children: [
              Text(
                row.player.username,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: (first ? ValorText.cardTitle : ValorText.label).copyWith(color: t.textPrimary),
              ),
              if (row.mainGame != null)
                Text(
                  row.mainGame!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: ValorText.caption.copyWith(color: t.textMuted),
                ),
            ],
          ),
        ),
      ),
    ];
  }
}

/// Figma "Ring": dark disc with a coloured stroke and a soft glow; the avatar sits 5px inside.
class _Ring extends StatelessWidget {
  const _Ring({required this.row, required this.spot});
  final LeaderboardRow row;
  final _Spot spot;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: spot.ring,
      height: spot.ring,
      padding: EdgeInsets.all(spot.ringWidth),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(begin: Alignment.topLeft, end: const Alignment(0.45, 0.45), colors: spot.ringStroke),
        boxShadow: [BoxShadow(color: spot.ringGlow, blurRadius: spot.ringBlur * 2)],
      ),
      child: Container(
        decoration: BoxDecoration(shape: BoxShape.circle, color: context.tokens.bg),
        alignment: Alignment.center,
        child: ValorAvatar(url: row.player.avatarUrl, name: row.player.username, size: spot.ring - 10, borderWidth: 0, borderColor: const Color(0x00000000)),
      ),
    );
  }
}

/// Figma plinth: gradient top → #151124 (45%) → #090811, 1px rank border, top light, gradient rank number.
class _Plinth extends StatelessWidget {
  const _Plinth({required this.spot, required this.rank});
  final _Spot spot;
  final int rank;

  @override
  Widget build(BuildContext context) {
    final w = spot.plinth.width;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: spot.radius,
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, 0.45, 1], colors: [spot.top, _pick(context.tokens, const Color(0xFF151124), context.tokens.cardBottom), context.tokens.bg]),
      ),
      // Rim: fades out toward the floor, no bottom edge (Figma: the plinth melts into the podium glow).
      foregroundDecoration: _FadingRim(color: spot.border, radius: spot.radius),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Top light: ellipse 80% of the plinth width × 40 on the top edge, 35%, blur 9.
          Positioned(
            left: w * 0.092,
            top: -21,
            width: w * 0.8,
            height: 40,
            child: CustomPaint(painter: _BlurPainter.ellipse(spot.light.withValues(alpha: 0.35), 9)),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 13,
            child: ShaderMask(
              shaderCallback: (r) => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: spot.number).createShader(r),
              child: Text(
                '$rank',
                textAlign: TextAlign.center,
                style: ValorText.hero.copyWith(color: Colors.white, fontSize: spot.numberSize, height: 1.28, letterSpacing: -spot.numberSize * 0.04),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Row inside the grouped Rankings card: rank · avatar · name/game.
class _RankRow extends StatelessWidget {
  const _RankRow({required this.row, required this.isMe});
  final LeaderboardRow row;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return InkWell(
      onTap: () => context.push('/players/${row.player.id}'),
      child: SizedBox(
        height: 64,
        child: Row(
          children: [
            const SizedBox(width: 12),
            SizedBox(
              width: 28,
              child: Text(
                '${row.rank}',
                textAlign: TextAlign.center,
                style: ValorText.cardTitle.copyWith(color: isMe ? t.accentText : t.textMuted),
              ),
            ),
            const SizedBox(width: 12),
            ValorAvatar(url: row.player.avatarUrl, name: row.player.username, size: 40, borderWidth: 0, borderColor: const Color(0x00000000)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          row.player.username,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ValorText.label.copyWith(color: t.textPrimary),
                        ),
                      ),
                      if (isMe) ...[const SizedBox(width: 8), const _YouTag()],
                    ],
                  ),
                  if (row.mainGame != null)
                    Text(
                      row.mainGame!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ValorText.caption.copyWith(color: t.textMuted),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 16),
          ],
        ),
      ),
    );
  }
}

class _YouTag extends StatelessWidget {
  const _YouTag();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: t.accent.withValues(alpha: 0.28), borderRadius: BorderRadius.circular(8)),
      child: Text('You', style: ValorText.caption.copyWith(color: t.accentText)),
    );
  }
}

/// Figma "Your position": violet gradient card, anchor corner top-left.
class _PinnedMe extends StatelessWidget {
  const _PinnedMe({required this.row});
  final LeaderboardRow row;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: () => context.push('/players/${row.player.id}'),
        borderRadius: ContentCard.corners(Corner.topLeft),
        child: Ink(
          height: 64,
          decoration: BoxDecoration(
            borderRadius: ContentCard.corners(Corner.topLeft),
            gradient: LinearGradient(colors: [_pick(t, const Color(0xFF2B1D55), t.cardAccentTop2), _pick(t, const Color(0xFF1A1529), t.cardTop)]),
            border: Border.all(color: t.accentSecondary.withValues(alpha: 0.8)),
          ),
          child: Row(
            children: [
              const SizedBox(width: 12),
              SizedBox(
                width: 28,
                child: Text(
                  '${row.rank}',
                  textAlign: TextAlign.center,
                  style: ValorText.cardTitle.copyWith(color: t.accentText, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 12),
              ValorAvatar(url: row.player.avatarUrl, name: row.player.username, size: 40, borderWidth: 0, borderColor: const Color(0x00000000)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            row.player.username,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ValorText.label.copyWith(color: t.textPrimary),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const _YouTag(),
                      ],
                    ),
                    if (row.mainGame != null)
                      Text(
                        row.mainGame!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ValorText.caption.copyWith(color: t.textMuted),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
            ],
          ),
        ),
      ),
    );
  }
}

/// Plain list item. The page is a ListView (not slivers) so later rows paint over the header's
/// overflowing arena light instead of under it.
class _Box extends StatelessWidget {
  const _Box({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// A 1px rounded-top rim whose colour fades to nothing at the bottom, with no bottom edge.
class _FadingRim extends Decoration {
  const _FadingRim({required this.color, required this.radius});
  final Color color;
  final BorderRadius radius;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _FadingRimPainter(this);
}

class _FadingRimPainter extends BoxPainter {
  _FadingRimPainter(this.d);
  final _FadingRim d;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final r = (offset & configuration.size!).deflate(0.5);
    final tl = d.radius.topLeft.x, tr = d.radius.topRight.x;
    final path = Path()
      ..moveTo(r.left, r.bottom)
      ..lineTo(r.left, r.top + tl)
      ..arcToPoint(Offset(r.left + tl, r.top), radius: Radius.circular(tl))
      ..lineTo(r.right - tr, r.top)
      ..arcToPoint(Offset(r.right, r.top + tr), radius: Radius.circular(tr))
      ..lineTo(r.right, r.bottom);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const [0, 0.55, 1],
        colors: [d.color, d.color.withValues(alpha: d.color.a * 0.45), d.color.withValues(alpha: 0)],
      ).createShader(r);
    canvas.drawPath(path, paint);
  }
}
