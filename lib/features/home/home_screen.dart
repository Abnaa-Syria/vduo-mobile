import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/valor_tokens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../ui/valor_chrome.dart';
import '../../ui/valor_sheets.dart';
import '../../ui/valor_widgets.dart';
import '../auth/auth_controller.dart';
import '../profile/report_sheet.dart';
import '../battles/battle_widgets.dart';
import '../battles/clip_player_screen.dart';

/// Figma 01 — Home.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  String? _gameId;

  Future<void> _refresh() async {
    ref.invalidate(featuredBattleProvider);
    ref.invalidate(trendingClipsProvider);
    ref.invalidate(walletProvider);
    ref.invalidate(unreadCountProvider);
    await ref.read(featuredBattleProvider(_gameId).future).catchError((_) => null);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final padding = MediaQuery.paddingOf(context);
    final games = ref.watch(gamesProvider).value ?? const <Game>[];
    final featured = ref.watch(featuredBattleProvider(_gameId));
    final clips = ref.watch(trendingClipsProvider(_gameId));

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: _refresh,
          color: t.accentSecondary,
          backgroundColor: t.surfaceRaised,
          edgeOffset: padding.top,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.only(bottom: padding.bottom + 110),
            child: Stack(
              children: [
                const _HeroAtmosphere(),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: padding.top + 6),
                    const _Header(),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('BLIND 1V1 BATTLES', style: ValorText.overline.copyWith(color: t.onMediaAccent)),
                          const SizedBox(height: 8),
                          Text('Two clips.\nOne vote.', style: ValorText.hero.copyWith(color: t.onMedia)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    GameChips(games: games, selectedId: _gameId, onSelected: (id) => setState(() => _gameId = id)),
                    const SizedBox(height: 15),
                    SectionHeader(title: 'Featured battle', link: 'All battles', onLink: () => ref.read(shellTabProvider.notifier).go(1)),
                    const SizedBox(height: 3),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: featured.when(
                        skipLoadingOnRefresh: true,
                        loading: () => const Skeleton(height: 388, radius: 36),
                        error: (e, _) => _ErrorCard(error: e, onRetry: () => ref.invalidate(featuredBattleProvider(_gameId))),
                        data: (battle) => battle == null
                            ? _NoBattleCard(onArena: () => ref.read(shellTabProvider.notifier).go(1))
                            : BattleVsCard(battle: battle, onOpen: () => context.push('/battles/${battle.id}'), onExpired: () => ref.invalidate(featuredBattleProvider(_gameId))),
                      ),
                    ),
                    const SizedBox(height: 31),
                    SectionHeader(title: 'Trending clips', link: 'See all', onLink: () => context.push('/trending')),
                    const SizedBox(height: 3),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: clips.when(
                        skipLoadingOnRefresh: true,
                        loading: () => const Column(children: [Skeleton(height: 320), SizedBox(height: 20), Skeleton(height: 320)]),
                        error: (e, _) => _ErrorCard(error: e, onRetry: () => ref.invalidate(trendingClipsProvider(_gameId))),
                        data: (items) => items.isEmpty
                            ? const StateMessage(title: 'No clips yet', message: 'Clips published in this game will show up here.', icon: Icons.videocam_outlined)
                            : Column(
                                children: [
                                  for (var i = 0; i < items.length; i++) ...[if (i > 0) const SizedBox(height: 20), ClipCard(clip: items[i])],
                                ],
                              ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        // Status scrim (fixed) keeps the status bar readable over the hero art.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: padding.top + 20,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, 0.6, 1], colors: [t.scrimStrong, t.scrimMid, t.scrimMid.withValues(alpha: 0)]),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _HeroAtmosphere extends StatelessWidget {
  const _HeroAtmosphere();

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final s = w / 390;
    return SizedBox(
      height: 900 * s,
      width: w,
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(
            left: -330 * s,
            top: -20 * s,
            width: 928 * s,
            height: 520 * s,
            child: Opacity(opacity: 0.9, child: Image.asset('assets/images/welcome-hero.jpg', fit: BoxFit.cover, excludeFromSemantics: true)),
          ),
          Positioned(
            left: 0,
            top: 0,
            right: 0,
            height: 520 * s,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(stops: [0, 0.42, 0.75], colors: [Color(0xEB090811), Color(0x8C090811), Color(0x0D090811)]),
              ),
            ),
          ),
          Positioned(
            left: 0,
            top: 0,
            right: 0,
            height: 521 * s,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0, 0.18, 0.55, 0.86],
                  colors: [Color(0x8C090811), Color(0x1A090811), Color(0x59090811), Color(0xFF090811)],
                ),
              ),
            ),
          ),
          Positioned(
            left: 120 * s,
            top: 120 * s,
            width: 420 * s,
            height: 320 * s,
            child: SvgPicture.asset('assets/images/ambient-magenta.svg', fit: BoxFit.fill, colorFilter: context.tokens.ambientFilter('ambient-magenta')),
          ),
          Positioned(
            left: -200 * s,
            top: 470 * s,
            width: 520 * s,
            height: 420 * s,
            child: SvgPicture.asset('assets/images/ambient-indigo.svg', fit: BoxFit.fill, colorFilter: context.tokens.ambientFilter('ambient-indigo')),
          ),
        ],
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final user = ref.watch(authProvider).user;
    final wallet = ref.watch(walletProvider).value;
    final unread = ref.watch(unreadCountProvider).value ?? 0;
    return Padding(
      padding: const EdgeInsets.only(left: 16, right: 10),
      child: Row(
        children: [
          const ValorLogo(width: 104, height: 42),
          const Spacer(),
          // Credit chip: Voting Credits left (what the chip shows is client decision D9).
          Semantics(
            button: true,
            label: 'Wallet. Voting Credits: ${wallet?.voting.total ?? 0}',
            excludeSemantics: true,
            child: GestureDetector(
              onTap: () => context.push('/wallet'),
              child: Container(
                height: 44,
                padding: const EdgeInsets.only(left: 10, right: 14),
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: const Color(0x59DDBB76)),
                  boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 14, offset: Offset(0, 6))],
                ),
                foregroundDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment(0, -0.6), colors: [Color(0x24FFFFFF), Color(0x00FFFFFF)]),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const VIcon('coin', size: 20),
                    const SizedBox(width: 8),
                    Text(wallet == null ? '—' : formatCount(wallet.voting.total), style: ValorText.label.copyWith(color: t.textPrimary)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 44,
            height: 44,
            child: Stack(
              children: [
                Center(
                  child: IconButton(
                    tooltip: unread > 0 ? 'Notifications, $unread unread' : 'Notifications',
                    onPressed: () => context.push('/notifications'),
                    icon: VIcon('notification', color: t.textPrimary),
                  ),
                ),
                if (unread > 0)
                  Positioned(
                    left: 24,
                    top: 9,
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFC886F),
                        shape: BoxShape.circle,
                        border: Border.all(color: t.bg, width: 2),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => ref.read(shellTabProvider.notifier).go(4),
            child: SizedBox(
              width: 44,
              height: 44,
              child: Center(
                child: ValorAvatar(url: user?.avatarUrl, name: user?.username ?? '', borderColor: t.accentSecondary, borderWidth: 1.5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoBattleCard extends StatelessWidget {
  const _NoBattleCard({required this.onArena});

  final VoidCallback onArena;

  @override
  Widget build(BuildContext context) {
    return SignatureSurface(
      child: SizedBox(
        width: double.infinity,
        child: StateMessage(
          icon: Icons.bolt_outlined,
          title: 'No battle to vote on right now',
          message: 'You voted in every live battle here, or none is running. New battles start as soon as two clips match.',
          actionLabel: 'Open Battle Arena',
          onAction: onArena,
        ),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final e = ApiException.from(error);
    return StateMessage(
      icon: e.isNetwork ? Icons.wifi_off_rounded : Icons.error_outline_rounded,
      title: e.isNetwork ? 'No connection' : 'Couldn’t load this',
      message: e.isNetwork ? 'Check your internet and try again.' : e.message,
      actionLabel: 'Try again',
      onAction: onRetry,
    );
  }
}

/// Figma "Clip Card" (content tier): three generous corners + one anchor corner under the creator.
class ClipCard extends ConsumerStatefulWidget {
  const ClipCard({super.key, required this.clip});

  final FeedClip clip;

  @override
  ConsumerState<ClipCard> createState() => _ClipCardState();
}

class _ClipCardState extends ConsumerState<ClipCard> {
  late FeedClip _clip = widget.clip;
  bool _busy = false;

  @override
  void didUpdateWidget(ClipCard old) {
    super.didUpdateWidget(old);
    if (old.clip.id != widget.clip.id || old.clip.likesCount != widget.clip.likesCount) _clip = widget.clip;
  }

  Future<void> _more(BuildContext context) async {
    final t = context.tokens;
    final clip = _clip;
    Widget row(BuildContext sheet, String icon, String label, String value) => ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          leading: VIcon(icon, color: t.textPrimary),
          title: Text(label, style: ValorText.label.copyWith(color: t.textPrimary)),
          onTap: () => Navigator.of(sheet).pop(value),
        );
    final action = await showValorSheet<String>(
      context,
      builder: (sheet) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        row(sheet, 'video-play-bold', 'Open clip', 'clip'),
        row(sheet, 'user', 'View ${clip.owner.username}', 'player'),
        row(sheet, 'danger', 'Report clip', 'report'),
      ]),
    );
    if (!context.mounted || action == null) return;
    switch (action) {
      case 'clip':
        context.push('/clips/${clip.id}');
      case 'player':
        context.push('/players/${clip.owner.id}');
      case 'report':
        await ReportSheet.show(context, targetType: 'CLIP', targetId: clip.id, what: 'this clip');
    }
  }

  Future<void> _toggleLike() async {
    if (_busy) return;
    final before = _clip;
    final like = !before.likedByMe;
    setState(() {
      _busy = true;
      _clip = before.copyWith(likedByMe: like, likesCount: before.likesCount + (like ? 1 : -1));
    });
    try {
      final api = ref.read(apiClientProvider);
      like ? await api.post<Json>('/v1/clips/${before.id}/like') : await api.delete<Json>('/v1/clips/${before.id}/like');
    } catch (_) {
      if (mounted) setState(() => _clip = before); // put it back if the server didn't accept it
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final clip = _clip;
    const shape = BorderRadius.only(topLeft: Radius.circular(28), topRight: Radius.circular(28), bottomRight: Radius.circular(28), bottomLeft: Radius.circular(12));
    return Container(
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: shape,
        boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 28, offset: Offset(0, 12))],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: shape,
        gradient: LinearGradient(begin: Alignment.topCenter, end: const Alignment(0, -0.75), colors: [t.accentSecondary.withValues(alpha: 0.10), t.accentSecondary.withValues(alpha: 0)]),
      ),
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: clip.videoUrl == null ? null : () => ClipPlayerScreen.open(context, url: clip.videoUrl!, title: clip.title, poster: clip.thumbnailUrl),
            child: ClipRRect(
              borderRadius: const BorderRadius.only(topLeft: Radius.circular(22), topRight: Radius.circular(22), bottomLeft: Radius.circular(10), bottomRight: Radius.circular(10)),
              child: SizedBox(
                height: 195,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    NetImage(clip.thumbnailUrl),
                    const DecoratedBox(decoration: BoxDecoration(gradient: mediaScrim)),
                    Positioned(left: 12, top: 12, child: _Tag(clip.game.name)),
                    const Center(child: PlayBadge(size: 48)),
                    if (clip.durationSec != null) Positioned(right: 10, bottom: 12, child: _Tag(formatMinSec(Duration(seconds: clip.durationSec!)).padLeft(5, '0'))),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 14, 10, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: () => context.push('/players/${clip.owner.id}'),
                  borderRadius: BorderRadius.circular(12),
                  child: Row(
                    children: [
                      ValorAvatar(url: clip.owner.avatarUrl, name: clip.owner.username),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              clip.owner.username,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ValorText.label.copyWith(color: t.textPrimary),
                            ),
                            Text(timeAgo(clip.createdAt), style: ValorText.caption.copyWith(color: t.textMuted)),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 44,
                        height: 44,
                        child: IconButton(
                          tooltip: 'More',
                          onPressed: () => _more(context),
                          icon: VIcon('more', color: t.textMuted),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                GestureDetector(
                  onTap: () => context.push('/clips/${clip.id}'),
                  child: Text(clip.title, style: ValorText.cardTitle.copyWith(color: t.textPrimary)),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Semantics(
                      button: true,
                      label: clip.likedByMe ? 'Unlike, ${clip.likesCount} likes' : 'Like, ${clip.likesCount} likes',
                      excludeSemantics: true,
                      child: InkWell(
                        onTap: _toggleLike,
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          height: 20,
                          child: Row(
                            children: [
                              clip.likedByMe ? VIcon('heart-bold', size: 20, color: t.textPrimary) : VIcon('heart', size: 20, color: t.textSecondary),
                              const SizedBox(width: 6),
                              Text(formatCount(clip.likesCount), style: ValorText.secondary.copyWith(color: t.textSecondary)),
                              const SizedBox(width: 16),
                            ],
                          ),
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () => context.push('/clips/${clip.id}?comments=1'),
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        height: 20,
                        child: Row(
                          children: [
                            VIcon('message', size: 20, color: t.textSecondary),
                            const SizedBox(width: 6),
                            Text(formatCount(clip.commentsCount), style: ValorText.secondary.copyWith(color: t.textSecondary)),
                            const SizedBox(width: 8),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 2, sigmaY: 2),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        color: const Color(0x99090811),
        child: Text(text, style: ValorText.caption.copyWith(color: context.tokens.onMedia)),
      ),
    ),
  );
}
