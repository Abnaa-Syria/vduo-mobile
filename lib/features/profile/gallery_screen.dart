import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/valor_tokens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../ui/valor_chrome.dart';
import '../../ui/valor_sheets.dart';
import '../../ui/valor_widgets.dart';
import '../home/home_screen.dart';

/// Figma 14 / 14b — My gallery: published clips as clip cards, game filter, battle note.
/// Clips in a live battle are not listed (they're hidden until voting ends).
class GalleryScreen extends ConsumerStatefulWidget {
  const GalleryScreen({super.key});

  @override
  ConsumerState<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends ConsumerState<GalleryScreen> {
  String? _gameId;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final top = MediaQuery.paddingOf(context).top;
    final async = ref.watch(myClipsProvider);
    final games = ref.watch(gamesProvider).value ?? const <Game>[];
    final all = async.value;
    final public = all?.where((c) => !c.isLive).toList();
    final live = all?.where((c) => c.isLive).toList() ?? const <FeedClip>[];
    final shown = public?.where((c) => _gameId == null || c.game.id == _gameId).toList();

    return Scaffold(
      backgroundColor: t.bg,
      body: Stack(children: [
        RefreshIndicator(
          color: t.accentSecondary,
          backgroundColor: t.surfaceRaised,
          edgeOffset: top + 56,
          onRefresh: () async {
            ref.invalidate(myClipsProvider);
            await ref.read(myClipsProvider.future).then((_) {}, onError: (_) {});
          },
          child: ListView(
            padding: EdgeInsets.fromLTRB(0, top + 56 + 16, 0, MediaQuery.paddingOf(context).bottom + 24),
            children: [
              if (all == null)
                async.hasError ? PageError(error: async.error!, onRetry: () => ref.invalidate(myClipsProvider)) : const PageLoading()
              else ...[
                // Summary + upload
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(
                          live.isEmpty ? '${public!.length} published ${public.length == 1 ? 'clip' : 'clips'}' : '${public!.length} public ${public.length == 1 ? 'clip' : 'clips'}',
                          style: ValorText.sectionTitle.copyWith(color: t.textPrimary),
                        ),
                        Text(
                          live.isEmpty ? 'Posted to your public profile' : '${live.length} ${live.length == 1 ? 'clip is' : 'clips are'} in a live battle',
                          style: ValorText.caption.copyWith(color: t.textMuted),
                        ),
                      ]),
                    ),
                    Material(
                      color: t.surfaceRaised,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: t.borderSubtle)),
                      child: InkWell(
                        onTap: () => context.push('/upload'),
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(width: 44, height: 44, child: Center(child: VIcon('add', size: 24, color: t.textPrimary, semantic: 'Upload'))),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: 16),
                // Battle note
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      onTap: () => live.isNotEmpty && live.first.liveBattleId != null ? context.push('/battles/${live.first.liveBattleId}') : context.push('/history'),
                      borderRadius: BorderRadius.circular(12),
                      child: Ink(
                        height: 56,
                        padding: const EdgeInsets.only(left: 14, right: 8),
                        decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: t.borderSubtle)),
                        child: Row(children: [
                          VIcon(live.isEmpty ? 'flash' : 'eye-slash', size: 20, color: t.accentSecondary),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              live.isEmpty ? 'Battle clips live in Battle history' : '“${live.first.title}” is hidden while voting is live',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ValorText.secondary.copyWith(color: t.textSecondary),
                            ),
                          ),
                          Text('Open', style: ValorText.label.copyWith(color: t.accentText)),
                          VIcon('chevron-right', size: 16, color: t.accentText),
                        ]),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                GameChips(games: games, selectedId: _gameId, onSelected: (id) => setState(() => _gameId = id)),
                const SizedBox(height: 16),
                if (shown!.isEmpty)
                  StateMessage(icon: Icons.videocam_outlined, title: _gameId == null ? 'No clips yet' : 'No clips in this game', message: 'Upload your best play and start battling.')
                else
                  for (final c in shown) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), child: ClipCard(key: ValueKey(c.id), clip: c)),
              ],
            ],
          ),
        ),
        const Positioned(left: 0, right: 0, top: 0, child: FlowTopBar(title: 'My gallery', filled: true)),
      ]),
    );
  }
}
