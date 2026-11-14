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

/// Figma 14 / 14b — My Gallery: every clip I posted, with its battle state.
class GalleryScreen extends ConsumerStatefulWidget {
  const GalleryScreen({super.key});

  @override
  ConsumerState<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends ConsumerState<GalleryScreen> {
  int _tab = 0; // All · Public · In battle

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final async = ref.watch(myClipsProvider);
    final all = async.value;
    final shown = all == null
        ? null
        : switch (_tab) {
            1 => all.where((c) => !c.isLive).toList(),
            2 => all.where((c) => c.isLive).toList(),
            _ => all,
          };
    final live = all?.where((c) => c.isLive).length ?? 0;

    return Scaffold(
      backgroundColor: t.bg,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/upload'),
        backgroundColor: t.accent,
        foregroundColor: t.onAccent,
        icon: const Icon(Icons.add_rounded),
        label: Text('Upload', style: ValorText.label.copyWith(color: t.onAccent)),
      ),
      body: RefreshIndicator(
        color: t.accentSecondary,
        backgroundColor: t.surfaceRaised,
        onRefresh: () async {
          ref.invalidate(myClipsProvider);
          await ref.read(myClipsProvider.future).then((_) {}, onError: (_) {});
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: ScreenHeader(
                overline: all == null ? 'Your clips' : '${all.length} ${all.length == 1 ? 'clip' : 'clips'}${live > 0 ? ' · $live in battle' : ''}',
                title: 'My Gallery',
                below: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 14, 8, 4),
                  child: TextTabs(tabs: const ['All', 'Public', 'In battle'], index: _tab, onChanged: (i) => setState(() => _tab = i)),
                ),
              ),
            ),
            if (shown == null)
              SliverToBoxAdapter(child: async.hasError ? PageError(error: async.error!, onRetry: () => ref.invalidate(myClipsProvider)) : const PageLoading())
            else if (shown.isEmpty)
              SliverToBoxAdapter(
                child: StateMessage(
                  icon: _tab == 2 ? Icons.sports_mma_rounded : Icons.videocam_outlined,
                  title: _tab == 2 ? 'No clips in battle' : 'No clips yet',
                  message: _tab == 2 ? 'Enter a 1v1 battle from any public clip.' : 'Upload your best play and start battling.',
                ),
              )
            else
              SliverPadding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.paddingOf(context).bottom + 96),
                sliver: SliverGrid.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.72),
                  itemCount: shown.length,
                  itemBuilder: (_, i) => _GalleryTile(clip: shown[i]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _GalleryTile extends StatelessWidget {
  const _GalleryTile({required this.clip});
  final FeedClip clip;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final live = clip.isLive;
    return GestureDetector(
      onTap: () => context.push('/clips/${clip.id}'),
      child: Container(
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: live ? t.accentStroke : t.glassStroke),
          boxShadow: live ? [BoxShadow(color: t.accent.withValues(alpha: 0.25), blurRadius: 18)] : null,
        ),
        padding: const EdgeInsets.all(5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(17),
                child: Stack(fit: StackFit.expand, children: [
                  NetImage(clip.thumbnailUrl),
                  if (live) Container(color: const Color(0x66070611)),
                  Positioned(
                    left: 8,
                    top: 8,
                    child: live
                        ? Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(gradient: LinearGradient(colors: [t.ctaStart, t.ctaMid]), borderRadius: BorderRadius.circular(9)),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(clip.waitingForOpponent ? Icons.radar_rounded : Icons.bolt_rounded, size: 13, color: t.onAccent),
                              const SizedBox(width: 4),
                              Text(clip.waitingForOpponent ? 'Matching' : 'Live battle', style: ValorText.caption.copyWith(color: t.onAccent, fontSize: 11, fontWeight: FontWeight.w700)),
                            ]),
                          )
                        : Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(color: const Color(0x99090811), borderRadius: BorderRadius.circular(8)),
                            child: Text(clip.game.name, style: ValorText.caption.copyWith(color: t.onMedia, fontSize: 11)),
                          ),
                  ),
                  if (live) Center(child: Icon(Icons.visibility_off_outlined, color: t.onMediaSecondary, size: 26)),
                  if (clip.durationSec != null)
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: const Color(0x99090811), borderRadius: BorderRadius.circular(7)),
                        child: Text(formatMinSec(Duration(seconds: clip.durationSec!)).padLeft(5, '0'), style: ValorText.caption.copyWith(color: t.onMedia, fontSize: 11)),
                      ),
                    ),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 6, 4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(clip.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: ValorText.label.copyWith(color: t.textPrimary)),
                const SizedBox(height: 2),
                Text(
                  live ? 'Hidden until voting ends' : '${formatCount(clip.likesCount)} ${clip.likesCount == 1 ? 'like' : 'likes'} · ${formatCount(clip.commentsCount)} ${clip.commentsCount == 1 ? 'comment' : 'comments'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ValorText.caption.copyWith(color: t.textMuted),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}
