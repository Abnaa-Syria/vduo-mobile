import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/valor_tokens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../ui/valor_button.dart';
import '../../ui/valor_widgets.dart';
import 'battle_widgets.dart';
import 'rematch_screen.dart';

/// Figma 07 — Battles / Arena.
class ArenaScreen extends ConsumerStatefulWidget {
  const ArenaScreen({super.key});

  @override
  ConsumerState<ArenaScreen> createState() => _ArenaScreenState();
}

class _ArenaScreenState extends ConsumerState<ArenaScreen> {
  String? _gameId;

  Future<void> _refresh() async {
    ref.invalidate(featuredBattleProvider);
    ref.invalidate(activeBattlesProvider);
    ref.invalidate(rematchesProvider);
    await ref.read(activeBattlesProvider(_gameId).future).catchError((_) => const <Battle>[]);
  }

  void _showRules() {
    final t = context.tokens;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: t.surfaceRaised,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('How battles work', style: ValorText.sectionTitle.copyWith(color: t.textPrimary)),
              const SizedBox(height: 12),
              for (final line in const [
                'Two clips from the same game, weapon class and rank are matched automatically.',
                'Voting stays open for 24 hours. Nobody sees who made which clip, or the score.',
                'Each vote uses 1 Voting Credit. It’s final and can’t be changed.',
                'When voting closes, the creators and the final split are revealed.',
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(padding: const EdgeInsets.only(top: 7, right: 10), child: Container(width: 6, height: 6, decoration: BoxDecoration(color: t.accentSecondary, shape: BoxShape.circle))),
                      Expanded(child: Text(line, style: ValorText.secondary.copyWith(color: t.textSecondary))),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final padding = MediaQuery.paddingOf(context);
    final games = ref.watch(gamesProvider).value ?? const <Game>[];
    final featured = ref.watch(featuredBattleProvider(_gameId)).value;
    final battles = ref.watch(activeBattlesProvider(_gameId));
    void open(Battle b) => context.push('/battles/${b.id}');

    return RefreshIndicator(
      onRefresh: _refresh,
      color: t.accentSecondary,
      backgroundColor: t.surfaceRaised,
      edgeOffset: padding.top,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(bottom: padding.bottom + 110),
        child: Stack(
          children: [
            Positioned(left: -80, top: -120, width: 520, height: 420, child: SvgPicture.asset('assets/images/ambient-top-left.svg', fit: BoxFit.fill, colorFilter: context.tokens.ambientFilter('ambient-top-left'))),
            Positioned(right: -160, top: -40, width: 420, height: 360, child: SvgPicture.asset('assets/images/ambient-magenta.svg', fit: BoxFit.fill, colorFilter: context.tokens.ambientFilter('ambient-magenta'))),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(height: padding.top + 16),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 10, 0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('BLIND 1V1 · SAME GAME', style: ValorText.overline.copyWith(color: t.onMediaAccent)),
                            const SizedBox(height: 8),
                            Text('Battle Arena', style: ValorText.hero.copyWith(color: t.onMedia)),
                            const SizedBox(height: 6),
                            Text('Two anonymous clips. Watch both, back the better play.', style: ValorText.body.copyWith(color: t.textSecondary)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Material(
                        color: t.surfaceRaised,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: t.borderSubtle)),
                        child: InkWell(
                          onTap: _showRules,
                          borderRadius: BorderRadius.circular(12),
                          child: SizedBox(width: 44, height: 44, child: Center(child: VIcon('info-circle', color: t.textPrimary))),
                        ),
                      ),
                    ],
                  ),
                ),
                const IncomingRematchBanner(),
                const SizedBox(height: 20),
                GameChips(games: games, selectedId: _gameId, onSelected: (id) => setState(() => _gameId = id)),
                if (featured != null) ...[
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: _FeaturedSplit(battle: featured, onOpen: () => open(featured), onExpired: () => ref.invalidate(featuredBattleProvider(_gameId))),
                  ),
                ],
                const SizedBox(height: 20),
                const SectionHeader(title: 'Active battles', link: 'Ending soon'),
                const SizedBox(height: 2),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: battles.when(
                    skipLoadingOnRefresh: true,
                    loading: () => const Column(children: [Skeleton(height: 100), SizedBox(height: 12), Skeleton(height: 100), SizedBox(height: 12), Skeleton(height: 100)]),
                    error: (e, _) {
                      final err = ApiException.from(e);
                      return StateMessage(
                        icon: err.isNetwork ? Icons.wifi_off_rounded : Icons.error_outline_rounded,
                        title: err.isNetwork ? 'No connection' : 'Couldn’t load battles',
                        message: err.isNetwork ? 'Check your internet and try again.' : err.message,
                        actionLabel: 'Try again',
                        onAction: () => ref.invalidate(activeBattlesProvider(_gameId)),
                      );
                    },
                    data: (items) => items.isEmpty
                        ? const StateMessage(icon: Icons.bolt_outlined, title: 'No live battles', message: 'Battles start as soon as two clips with the same game, weapon class and rank are matched.')
                        : Column(
                            children: [
                              for (var i = 0; i < items.length; i++) ...[
                                if (i > 0) const SizedBox(height: 12),
                                BattleListTile(battle: items[i], onTap: () => open(items[i]), onExpired: () => ref.invalidate(activeBattlesProvider(_gameId))),
                              ],
                            ],
                          ),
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

/// The featured battle as one wide split image with a "Watch & vote" bar.
class _FeaturedSplit extends StatelessWidget {
  const _FeaturedSplit({required this.battle, required this.onOpen, this.onExpired});

  final Battle battle;
  final VoidCallback onOpen;
  final VoidCallback? onExpired;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    Widget label(String side) => Container(
          padding: const EdgeInsets.fromLTRB(4, 4, 6, 4),
          decoration: BoxDecoration(color: const Color(0x99090811), borderRadius: BorderRadius.circular(16)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [SideLetter(side), const SizedBox(width: 8), Text('Clip $side', style: ValorText.label.copyWith(color: t.onMedia)), const SizedBox(width: 8), const AnonymousMark()]),
        );
    return GestureDetector(
      onTap: onOpen,
      child: SizedBox(
        height: 248,
        child: Stack(
          children: [
            Positioned.fill(
              child: Row(
                children: [
                  Expanded(child: ClipTile(clip: battle.clipA, radius: leftClipRadius, playSize: 0)),
                  const SizedBox(width: 6),
                  Expanded(child: ClipTile(clip: battle.clipB, radius: rightClipRadius, playSize: 0)),
                ],
              ),
            ),
            Positioned(left: 12, top: 12, child: label('A')),
            Positioned(right: 12, top: 12, child: label('B')),
            const Align(alignment: Alignment(0, -0.28), child: VsMedallion(size: 56, border: 4)),
            Positioned(
              left: 8,
              right: 8,
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                decoration: BoxDecoration(color: const Color(0xD9090811), borderRadius: BorderRadius.circular(22), border: Border.all(color: t.glassStroke)),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('FEATURED · ${battle.game.name.toUpperCase()}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ValorText.overline.copyWith(color: t.accentText)),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              VIcon('timer-bold', size: 16, color: t.accentSecondary),
                              const SizedBox(width: 6),
                              Countdown(
                                endsAt: battle.votingEndsAt,
                                onDone: onExpired,
                                builder: (_, left) => Text('${formatClock(left)} left', style: ValorText.label.copyWith(color: t.onMedia, fontFeatures: const [FontFeature.tabularFigures()])),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    ValorButton(label: 'Watch & vote', expand: false, onPressed: onOpen),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
