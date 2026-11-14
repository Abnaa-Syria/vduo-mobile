import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/valor_tokens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../ui/framed_avatar.dart';
import '../../ui/screen_header.dart';
import '../../ui/valor_sheets.dart';
import '../../ui/valor_widgets.dart';
import '../auth/auth_controller.dart';

/// Podium spot styles (Figma 13): #1 gold, #2 violet, #3 magenta.
class _Spot {
  const _Spot(this.top, this.border, this.number, this.height, this.width, this.radius, this.avatar, this.numberSize);
  final Color top;
  final Color border;
  final List<Color> number;
  final double height;
  final double width;
  final BorderRadius radius;
  final double avatar;
  final double numberSize;
}

const _first = _Spot(Color(0xFF3A2A66), Color(0xB3E8C27A), [Color(0xFFF6DFA6), Color(0xFFC9973F)], 156, 126, BorderRadius.vertical(top: Radius.circular(28)), 88, 64);
const _second = _Spot(Color(0xFF2C2350), Color(0xB3B38BFF), [Color(0xFFE4D8FF), Color(0xFF8E6CD8)], 104, 108, BorderRadius.only(topLeft: Radius.circular(28), topRight: Radius.circular(10)), 66, 48);
const _third = _Spot(Color(0xFF2A1F45), Color(0xB3DD58B2), [Color(0xFFF4C6E4), Color(0xFFB04A92)], 80, 108, BorderRadius.only(topLeft: Radius.circular(10), topRight: Radius.circular(28)), 66, 48);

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
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: ScreenHeader(
                  back: false,
                  title: 'Leaderboard',
                  subtitle: 'The community’s standout players.',
                  below: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 14, 8, 0),
                    child: TextTabs(tabs: const ['Weekly', 'Monthly'], index: _tab, onChanged: (i) => setState(() => _tab = i)),
                  ),
                ),
              ),
              if (board == null)
                SliverToBoxAdapter(child: async.hasError ? PageError(error: async.error!, onRetry: () => ref.invalidate(leaderboardProvider(_period))) : const PageLoading())
              else if (board.items.isEmpty)
                const SliverToBoxAdapter(child: StateMessage(icon: Icons.emoji_events_outlined, title: 'No winners yet', message: 'Win a 1v1 battle to be the first name on the board.'))
              else ...[
                SliverToBoxAdapter(child: _Podium(rows: board.items.take(3).toList(), me: me)),
                if (top10.length > 3) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
                      child: Text('Rankings', style: ValorText.sectionTitle.copyWith(color: t.textPrimary)),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: ContentCard.corners(Corner.bottomLeft),
                          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1A1529), Color(0xFF110F1A)]),
                          border: Border.all(color: t.rimStart),
                        ),
                        child: Column(children: [
                          for (var i = 3; i < top10.length; i++) ...[
                            if (i > 3) const Divider(height: 1, thickness: 1, indent: 52, color: Color(0x0FFFFFFF)),
                            _RankRow(row: top10[i], isMe: top10[i].player.id == me),
                          ],
                        ]),
                      ),
                    ),
                  ),
                ],
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16, 14, 16, bottom + (pinned ? 200 : 120)),
                    child: Text(
                      pinned ? 'Top 10 · Your position is pinned below' : 'Top ${top10.length}',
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
          Positioned(left: 16, right: 16, bottom: bottom + 64 + 18, child: _PinnedMe(row: mine)),
        ],
      ],
    );
  }
}

class _Podium extends StatelessWidget {
  const _Podium({required this.rows, required this.me});
  final List<LeaderboardRow> rows;
  final String? me;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    LeaderboardRow? at(int i) => rows.length > i ? rows[i] : null;
    final first = at(0), second = at(1), third = at(2);
    return SizedBox(
      height: 330,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          // Spotlight cone above #1 and the glow under the podium.
          Positioned(
            top: 0,
            width: 220,
            height: 260,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [t.accentSecondary.withValues(alpha: 0.0), t.accentSecondary.withValues(alpha: 0.10), t.accentSecondary.withValues(alpha: 0)]),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -30,
            width: 360,
            height: 110,
            child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(colors: [t.accent.withValues(alpha: 0.35), t.accent.withValues(alpha: 0)])))),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (second != null) _PodiumSpot(row: second, rank: 2, spot: _second, isMe: second.player.id == me) else const SizedBox(width: 108),
              const SizedBox(width: 8),
              if (first != null) _PodiumSpot(row: first, rank: 1, spot: _first, isMe: first.player.id == me, crown: true),
              const SizedBox(width: 8),
              if (third != null) _PodiumSpot(row: third, rank: 3, spot: _third, isMe: third.player.id == me) else const SizedBox(width: 108),
            ],
          ),
        ],
      ),
    );
  }
}

class _PodiumSpot extends StatelessWidget {
  const _PodiumSpot({required this.row, required this.rank, required this.spot, required this.isMe, this.crown = false});
  final LeaderboardRow row;
  final int rank;
  final _Spot spot;
  final bool isMe;
  final bool crown;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final ring = spot.avatar + 10;
    return GestureDetector(
      onTap: () => context.push('/players/${row.player.id}'),
      child: SizedBox(
        width: spot.width,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (crown) const VIcon('crown-bold', size: 26, color: Color(0xFFE8C27A)) else const SizedBox(height: 0),
            if (crown) const SizedBox(height: 4),
            SizedBox(
              width: ring + 20,
              height: ring + 20,
              child: FramedAvatar(url: row.player.avatarUrl, name: row.player.username, frame: FrameStyle.fromJson(row.frame), size: ring + 20, glow: false),
            ),
            const SizedBox(height: 4),
            Text(
              isMe ? 'You' : row.player.username,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: (crown ? ValorText.cardTitle : ValorText.label).copyWith(color: t.textPrimary),
            ),
            Text('${row.wins} ${row.wins == 1 ? 'win' : 'wins'}', style: ValorText.caption.copyWith(color: t.textMuted)),
            const SizedBox(height: 8),
            Container(
              height: spot.height,
              decoration: BoxDecoration(
                borderRadius: spot.radius,
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, 0.45, 1], colors: [spot.top, const Color(0xFF151124), t.bg]),
                border: Border(top: BorderSide(color: spot.border), left: BorderSide(color: spot.border), right: BorderSide(color: spot.border)),
              ),
              foregroundDecoration: BoxDecoration(
                borderRadius: spot.radius,
                gradient: LinearGradient(begin: Alignment.topCenter, end: const Alignment(0, -0.6), colors: [spot.border.withValues(alpha: 0.35), spot.border.withValues(alpha: 0)]),
              ),
              alignment: Alignment.topCenter,
              padding: const EdgeInsets.only(top: 13),
              child: ShaderMask(
                shaderCallback: (r) => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: spot.number).createShader(r),
                child: Text(
                  '$rank',
                  style: ValorText.hero.copyWith(color: Colors.white, fontSize: spot.numberSize, height: 1, letterSpacing: -spot.numberSize * 0.04),
                ),
              ),
            ),
          ],
        ),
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
        child: Row(children: [
          const SizedBox(width: 12),
          SizedBox(
            width: 28,
            child: Text('${row.rank}', textAlign: TextAlign.center, style: ValorText.cardTitle.copyWith(color: isMe ? t.accentText : t.textMuted)),
          ),
          const SizedBox(width: 12),
          ValorAvatar(url: row.player.avatarUrl, name: row.player.username, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(row.player.username, maxLines: 1, overflow: TextOverflow.ellipsis, style: ValorText.label.copyWith(color: t.textPrimary))),
                if (isMe) ...[const SizedBox(width: 8), const _YouTag()],
              ]),
              Text('${row.wins} ${row.wins == 1 ? 'win' : 'wins'} · ${formatCount(row.votes)} votes', style: ValorText.caption.copyWith(color: t.textMuted)),
            ]),
          ),
          const SizedBox(width: 16),
        ]),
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
            gradient: const LinearGradient(colors: [Color(0xFF2B1D55), Color(0xFF1A1529)]),
            border: Border.all(color: const Color(0xCCB38BFF)),
          ),
          child: Row(children: [
            const SizedBox(width: 12),
            SizedBox(
              width: 28,
              child: Text('${row.rank}', textAlign: TextAlign.center, style: ValorText.cardTitle.copyWith(color: t.accentText, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 12),
            ValorAvatar(url: row.player.avatarUrl, name: row.player.username, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: Text(row.player.username, maxLines: 1, overflow: TextOverflow.ellipsis, style: ValorText.label.copyWith(color: t.textPrimary))),
                  const SizedBox(width: 8),
                  const _YouTag(),
                ]),
                Text('${row.wins} ${row.wins == 1 ? 'win' : 'wins'} · ${formatCount(row.votes)} votes', style: ValorText.caption.copyWith(color: t.textMuted)),
              ]),
            ),
            const SizedBox(width: 16),
          ]),
        ),
      ),
    );
  }
}
