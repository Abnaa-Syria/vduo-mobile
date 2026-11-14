import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/valor_tokens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../ui/valor_chrome.dart';
import '../../ui/valor_sheets.dart';
import '../../ui/valor_widgets.dart';
import '../auth/auth_controller.dart';
import 'home_screen.dart';

final _trendingAllProvider = FutureProvider.autoDispose.family<List<FeedClip>, String?>((ref, gameId) async {
  final data = await ref.watch(apiClientProvider).get<Json>('/v1/clips', query: {'sort': 'trending', 'pageSize': 50, 'gameId': ?gameId});
  return [for (final c in (data['items'] as List)) FeedClip.fromJson((c as Map).cast())];
});

/// "See all" from Home's Trending clips: the full trending feed with game filters.
class TrendingScreen extends ConsumerStatefulWidget {
  const TrendingScreen({super.key});

  @override
  ConsumerState<TrendingScreen> createState() => _TrendingScreenState();
}

class _TrendingScreenState extends ConsumerState<TrendingScreen> {
  String? _gameId;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final top = MediaQuery.paddingOf(context).top;
    final games = ref.watch(gamesProvider).value ?? const <Game>[];
    final async = ref.watch(_trendingAllProvider(_gameId));
    return Scaffold(
      backgroundColor: t.bg,
      body: Stack(children: [
        RefreshIndicator(
          color: t.accentSecondary,
          backgroundColor: t.surfaceRaised,
          edgeOffset: top + 56,
          onRefresh: () async {
            ref.invalidate(_trendingAllProvider(_gameId));
            await ref.read(_trendingAllProvider(_gameId).future).then((_) {}, onError: (_) {});
          },
          child: ListView(
            padding: EdgeInsets.fromLTRB(0, top + 56 + 16, 0, MediaQuery.paddingOf(context).bottom + 24),
            children: [
              GameChips(games: games, selectedId: _gameId, onSelected: (id) => setState(() => _gameId = id)),
              const SizedBox(height: 16),
              ...async.when(
                skipLoadingOnRefresh: true,
                loading: () => [const PageLoading()],
                error: (e, _) => [PageError(error: e, onRetry: () => ref.invalidate(_trendingAllProvider(_gameId)))],
                data: (items) => items.isEmpty
                    ? [const StateMessage(title: 'No clips yet', message: 'Clips published in this game will show up here.', icon: Icons.videocam_outlined)]
                    : [
                        for (final c in items)
                          Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 20), child: ClipCard(key: ValueKey(c.id), clip: c)),
                      ],
              ),
            ],
          ),
        ),
        const Positioned(left: 0, right: 0, top: 0, child: FlowTopBar(title: 'Trending clips', filled: true)),
      ]),
    );
  }
}
