import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/valor_tokens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../ui/valor_sheets.dart';
import '../../ui/valor_widgets.dart';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
String shortDate(DateTime d) => '${_months[d.month - 1]} ${d.day}';
String dateTime(DateTime d) => '${shortDate(d)}, ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// Figma 10 — Battle History.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  String? _gameId;
  int _tab = 0; // All / Won / Lost

  HistoryQuery get _q => (gameId: _gameId, result: switch (_tab) { 1 => 'won', 2 => 'lost', _ => null });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final padding = MediaQuery.paddingOf(context);
    final games = ref.watch(gamesProvider).value ?? const <Game>[];
    // Stats always describe all battles in the selected game, whatever the Won/Lost tab.
    final stats = ref.watch(historyProvider((gameId: _gameId, result: null))).value?.stats;
    final async = ref.watch(historyProvider(_q));

    return Scaffold(
      backgroundColor: t.bg,
      body: RefreshIndicator(
        color: t.accentSecondary,
        backgroundColor: t.surfaceRaised,
        onRefresh: () async {
          ref.invalidate(historyProvider);
          await ref.read(historyProvider(_q).future).then((_) {}, onError: (_) {});
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Stack(
                children: [
                  const Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    child: HeroAtmosphere(image: 'assets/images/history-podium.jpg', height: 330, relight: 0.6, fade: [0.6, 0.3, 0.7, 1], fadeStops: [0, 0.3, 0.62, 1]),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(height: padding.top + 4),
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: SizedBox(
                          width: 44,
                          height: 44,
                          child: IconButton(padding: EdgeInsets.zero, tooltip: 'Back', onPressed: () => context.pop(), icon: SvgPicture.asset('assets/icons/chevron-left.svg', width: 24, colorFilter: ColorFilter.mode(t.textPrimary, BlendMode.srcIn))),
                        ),
                      ),
                      const Padding(padding: EdgeInsets.fromLTRB(16, 14, 16, 0), child: PageTitle(overline: 'Completed 1v1 battles', title: 'Battle History')),
                      const SizedBox(height: 20),
                      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _RecordSummary(stats: stats)),
                      const SizedBox(height: 20),
                      GameChips(games: games, selectedId: _gameId, onSelected: (id) => setState(() => _gameId = id)),
                      const SizedBox(height: 12),
                      Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: TextTabs(divider: true, tabs: const ['All', 'Won', 'Lost'], index: _tab, onChanged: (i) => setState(() => _tab = i))),
                    ],
                  ),
                ],
              ),
            ),
            ...async.when(
              skipLoadingOnRefresh: true,
              loading: () => [const SliverToBoxAdapter(child: PageLoading())],
              error: (e, _) => [SliverToBoxAdapter(child: PageError(error: e, onRetry: () => ref.invalidate(historyProvider(_q))))],
              data: (h) => h.items.isEmpty
                  ? [
                      SliverToBoxAdapter(
                        child: StateMessage(
                          icon: Icons.emoji_events_outlined,
                          title: _tab == 0 ? 'No finished battles yet' : (_tab == 1 ? 'No wins here yet' : 'No losses here'),
                          message: 'Battles show up here once voting closes.',
                        ),
                      ),
                    ]
                  : [
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(16, 16, 16, padding.bottom + 24),
                        sliver: SliverList.separated(
                          itemCount: h.items.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 12),
                          itemBuilder: (_, i) => HistoryTile(item: h.items[i], onTap: () => context.push('/battles/${h.items[i].id}/record')),
                        ),
                      ),
                    ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RecordSummary extends StatelessWidget {
  const _RecordSummary({required this.stats});

  final HistoryStats? stats;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final s = stats;
    Widget stat(String value, String label, {Color? color}) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Text(value, style: ValorText.timer.copyWith(color: color ?? t.textPrimary)), Text(label, style: ValorText.caption.copyWith(color: t.textMuted))],
        );
    final decided = (s?.won ?? 0) + (s?.lost ?? 0);
    return SignatureSurface(
      borderRadius: ContentCard.corners(Corner.bottomLeft),
      bloom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                stat('${s?.won ?? '–'}', 'Wins'),
                stat('${s?.lost ?? '–'}', 'Losses', color: t.textSecondary),
                stat(s == null ? '–' : '${s.winRate}%', 'Win rate'),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: decided == 0 ? 1 : (s!.won == 0 ? 1 : s.won * 10),
                  child: Container(height: 6, decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), gradient: decided == 0 ? null : t.ctaGradient, color: decided == 0 ? t.borderSubtle : null)),
                ),
                const SizedBox(width: 4),
                Expanded(
                  flex: decided == 0 ? 1 : (s!.lost == 0 ? 1 : s.lost * 10),
                  child: Container(height: 6, decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), color: t.borderSubtle)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              s == null ? ' ' : '${formatCount(s.votesReceived)} audience ${s.votesReceived == 1 ? 'vote' : 'votes'} received across completed battles${s.draws > 0 ? ' · ${s.draws} ${s.draws == 1 ? 'draw' : 'draws'}' : ''}',
              style: ValorText.caption.copyWith(color: t.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

const _thumbScrim = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  stops: [0.45, 1],
  colors: [Color(0x00070611), Color(0xD9070611)],
);

/// Figma "Battle History Item".
class HistoryTile extends StatelessWidget {
  const HistoryTile({super.key, required this.item, required this.onTap});

  final HistoryItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final won = item.result == 'WON';
    final draw = item.result == 'DRAW';
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: ContentCard.corners(Corner.bottomLeft),
        child: Ink(
          padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
          decoration: BoxDecoration(
            borderRadius: ContentCard.corners(Corner.bottomLeft),
            color: t.surface,
            gradient: won ? RadialGradient(center: const Alignment(-0.57, 0), radius: 0.75, colors: [t.accent.withValues(alpha: 0.30), t.surface]) : null,
            border: won ? Border.all(color: t.accentSecondary.withValues(alpha: 0.45)) : null,
            boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 28, offset: Offset(0, 12))],
          ),
          child: Row(
            children: [
              SizedBox(
                width: 124,
                height: 84,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: const BorderRadius.horizontal(left: Radius.circular(20), right: Radius.circular(6)),
                            child: Stack(fit: StackFit.expand, children: [
                              NetImage(item.myThumbnailUrl),
                              const DecoratedBox(decoration: BoxDecoration(gradient: _thumbScrim)),
                              if (!won && !draw) const ColoredBox(color: Color(0x73090811)),
                              Positioned(left: 6.5, bottom: 8, child: Text('You', style: ValorText.caption.copyWith(color: t.onMedia))),
                            ]),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: const BorderRadius.horizontal(left: Radius.circular(6), right: Radius.circular(20)),
                            child: Stack(fit: StackFit.expand, children: [
                              NetImage(item.opponentThumbnailUrl),
                              const DecoratedBox(decoration: BoxDecoration(gradient: _thumbScrim)),
                              if (won) const ColoredBox(color: Color(0x73090811)),
                            ]),
                          ),
                        ),
                      ],
                    ),
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: t.bg, border: Border.all(color: t.accentStroke)),
                      alignment: Alignment.center,
                      child: Text('VS', style: ValorText.caption.copyWith(color: t.onMediaSecondary, fontSize: 10)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        ResultBadge(result: item.result),
                        const SizedBox(width: 8),
                        if (item.closedAt != null) Text('Ended ${shortDate(item.closedAt!)}', style: ValorText.caption.copyWith(color: t.textMuted)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(item.game.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ValorText.cardTitle.copyWith(color: t.textPrimary)),
                    Text(
                      'vs ${item.opponent?.username ?? 'Player'} · ${item.totalVotes == 0 ? 'no votes' : '${item.myPercent}% of votes'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ValorText.caption.copyWith(color: t.textSecondary),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 44, height: 44, child: Center(child: VIcon('chevron-right', size: 20, color: t.textSecondary))),
            ],
          ),
        ),
      ),
    );
  }
}

/// WIN / LOSS / DRAW badge (win is filled with a crown).
class ResultBadge extends StatelessWidget {
  const ResultBadge({super.key, required this.result});

  final String result; // WON | LOST | DRAW

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final won = result == 'WON';
    return Container(
      padding: won ? const EdgeInsets.fromLTRB(6, 3, 8, 3) : const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        gradient: won ? t.ctaGradient : null,
        color: won ? null : t.surfaceRaised,
        borderRadius: BorderRadius.circular(8),
        border: won ? null : Border.all(color: t.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (won) ...[VIcon('crown-bold', size: 12, color: t.onAccent), const SizedBox(width: 4)],
          Text(won ? 'WIN' : (result == 'DRAW' ? 'DRAW' : 'LOSS'), style: ValorText.overline.copyWith(color: won ? t.onAccent : t.textSecondary, height: 16 / 11)),
        ],
      ),
    );
  }
}
