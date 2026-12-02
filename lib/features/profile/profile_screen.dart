import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/vduo_tokens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../ui/framed_avatar.dart';
import '../../ui/vduo_button.dart';
import '../../ui/vduo_chrome.dart';
import '../../ui/vduo_sheets.dart';
import '../../ui/vduo_widgets.dart';
import '../auth/auth_controller.dart';
import '../studio/studio_widgets.dart';
import 'invite_badges_screens.dart';
import 'report_sheet.dart';

/// Figma 12 — My Profile (Profile tab), 12j — new player, 16 — Player Profile (public, [playerId] set).
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key, this.playerId, this.standalone = false});

  /// Null = my own profile.
  final String? playerId;

  /// My own profile opened as its own page (e.g. tapping my row on the leaderboard),
  /// not as the Profile tab: it needs its own Scaffold and a back button.
  final bool standalone;

  bool get _mine => playerId == null;

  Future<void> _refresh(WidgetRef ref) async {
    if (_mine) {
      ref.invalidate(myProfileProvider);
      ref.invalidate(myClipsProvider);
      ref.invalidate(myEntriesProvider);
      ref.invalidate(badgesProvider(null));
      refreshBattleData(ref);
      await ref.read(myProfileProvider.future).then((_) {}, onError: (_) {});
    } else {
      ref.invalidate(playerProfileProvider(playerId!));
      ref.invalidate(playerClipsProvider(playerId!));
      ref.invalidate(badgesProvider(playerId));
      await ref.read(playerProfileProvider(playerId!).future).then((_) {}, onError: (_) {});
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final me = ref.watch(authProvider).user?.id;
    // Opening my own id from a feed shows my profile, not a "public" copy of it.
    if (!_mine && playerId == me) return const ProfileScreen(standalone: true);

    final async = _mine ? ref.watch(myProfileProvider) : ref.watch(playerProfileProvider(playerId!));
    final clips = ((_mine ? ref.watch(myClipsProvider) : ref.watch(playerClipsProvider(playerId!))).value ?? const <FeedClip>[]).where((c) => !c.isLive).toList();
    final p = async.value;
    final padding = MediaQuery.paddingOf(context);
    final isNew = p != null && p.battles.total == 0 && clips.isEmpty;

    final body = p == null
        ? (async.hasError ? Center(child: _ProfileError(error: async.error!, onRetry: () => _refresh(ref))) : const Center(child: PageLoading()))
        : RefreshIndicator(
            color: t.accentSecondary,
            backgroundColor: t.surfaceRaised,
            onRefresh: () => _refresh(ref),
            child: ListView(
              padding: EdgeInsets.only(bottom: padding.bottom + (_mine ? 120 : 110)),
              children: [
                _Header(profile: p, mine: _mine, isNew: isNew, back: !_mine || standalone),
                const SizedBox(height: 20),
                if (!isNew) ...[
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _WinRateCard(stats: p.battles)),
                  const SizedBox(height: 12),
                ],
                Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _SocialStats(profile: p, isNew: isNew)),
                if (isNew)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Text('Your clips, battles and badges will show up here once you start playing.', style: VduoText.secondary.copyWith(color: t.textSecondary)),
                  )
                else ...[
                  if (_mine) ...[const SizedBox(height: 12), ..._myLinks(context, ref, p)],
                  const SizedBox(height: 24),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Expanded(child: Text(_mine ? 'Highlights' : 'Public clips', style: VduoText.sectionTitle.copyWith(color: t.textPrimary))),
                        if (_mine)
                          InkWell(
                            onTap: () => context.push('/gallery'),
                            child: SizedBox(
                              height: 44,
                              child: Row(children: [
                                Text('My gallery', style: VduoText.label.copyWith(color: t.accentText)),
                                const SizedBox(width: 2),
                                VIcon('chevron-right', size: 16, color: t.accentText),
                              ]),
                            ),
                          )
                        else
                          Text('${clips.length} ${clips.length == 1 ? 'clip' : 'clips'}', style: VduoText.caption.copyWith(color: t.textMuted)),
                      ],
                    ),
                  ),
                  if (_mine)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Row(children: [
                        VIcon('eye-slash', size: 16, color: t.textMuted),
                        const SizedBox(width: 6),
                        Expanded(child: Text('Clips in live battles appear here once voting ends.', style: VduoText.caption.copyWith(color: t.textMuted))),
                      ]),
                    )
                  else
                    const SizedBox(height: 8),
                  if (clips.isEmpty)
                    StateMessage(icon: Icons.videocam_outlined, title: _mine ? 'No clips yet' : 'No public clips yet', message: _mine ? 'Upload your best play from the + button.' : null)
                  else
                    Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _ClipBento(clips: clips.take(_mine ? 5 : 30).toList())),
                  const SizedBox(height: 24),
                  _BadgesStrip(playerId: playerId),
                ],
              ],
            ),
          );

    if (_mine && !standalone) return body;
    return Scaffold(
      backgroundColor: t.bg,
      body: body,
      bottomNavigationBar: p == null || _mine || !ref.watch(paymentsEnabledProvider) ? null : ActionBar(children: [VduoButton(label: 'Send a gift', icon: 'gift', onPressed: () => context.push('/gifts?to=$playerId'))]),
    );
  }

  List<Widget> _myLinks(BuildContext context, WidgetRef ref, Profile p) {
    final t = context.tokens;
    final waiting = (ref.watch(myEntriesProvider).value ?? const <BattleEntry>[]).where((e) => e.waiting).toList();
    Widget link(String icon, String title, String sub, VoidCallback onTap, {bool highlight = false}) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(12),
              child: Ink(
                height: 64,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: highlight ? t.accentTint : t.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: highlight ? t.accentStroke : t.borderSubtle),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(color: t.surfaceAccent, borderRadius: BorderRadius.circular(12)),
                      child: Center(child: VIcon(icon, size: 20, color: t.accentSecondary)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: VduoText.label.copyWith(color: t.textPrimary)),
                          Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: VduoText.caption.copyWith(color: t.textMuted)),
                        ],
                      ),
                    ),
                    VIcon('chevron-right', size: 20, color: t.textSecondary),
                  ],
                ),
              ),
            ),
          ),
        );
    return [
      for (final e in waiting) link('radar-2', 'Waiting for an opponent', '${e.game.name} · ${e.weaponClass} · ${e.rank}', () => context.push('/entries/${e.id}'), highlight: true),
      link('clock', 'Battle history', '${p.battles.total} completed ${p.battles.total == 1 ? 'battle' : 'battles'}', () => context.push('/history')),
    ];
  }
}

class _ProfileError extends StatelessWidget {
  const _ProfileError({required this.error, required this.onRetry});
  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final e = ApiException.from(error);
    if (e.code == 'NOT_FOUND') {
      return StateMessage(
        icon: Icons.person_off_outlined,
        title: 'Player not available',
        message: 'This profile is private to you, or the account no longer exists.',
        actionLabel: 'Go back',
        onAction: () => context.pop(),
      );
    }
    return PageError(error: error, onRetry: onRetry);
  }
}

/// Cover (192 incl. status bar, bottom-right corner 36, violet re-light + grade) + identity block.
class _Header extends ConsumerWidget {
  const _Header({required this.profile, required this.mine, required this.isNew, required this.back});

  final Profile profile;
  final bool mine;
  final bool isNew;

  /// Show the back button (another player's profile, or my own opened as a page).
  final bool back;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final top = MediaQuery.paddingOf(context).top;
    final frame = FrameStyle.fromJson(profile.frame);
    final coverH = top + 147.0;
    Widget iconButton(String icon, String tip, VoidCallback onTap) => Material(
          color: t.surfaceRaised,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: t.borderSubtle)),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(width: 44, height: 44, child: Center(child: VIcon(icon, size: 24, color: t.textPrimary, semantic: tip))),
          ),
        );
    Widget ghost(String icon, String tip, VoidCallback onTap) => SizedBox(
          width: 44,
          height: 44,
          child: IconButton(padding: EdgeInsets.zero, tooltip: tip, onPressed: onTap, icon: VIcon(icon, size: 24, color: t.textPrimary)),
        );
    const avatarSize = 132.0;
    return SizedBox(
      height: coverH + 120,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Ambient — violet, behind the identity block.
          Positioned(left: -150, top: coverH - 32, width: 420, height: 360, child: SvgPicture.asset('assets/images/ambient-top-left.svg', fit: BoxFit.fill, colorFilter: t.ambientFilter('ambient-top-left'))),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: coverH,
            child: ClipRRect(
              borderRadius: const BorderRadius.only(bottomRight: Radius.circular(36)),
              child: Stack(fit: StackFit.expand, children: [
                ColorFiltered(
                  colorFilter: ColorFilter.mode(t.accent.withValues(alpha: 0.55), BlendMode.color),
                  child: profile.bannerUrl != null ? NetImage(profile.bannerUrl) : Image.asset('assets/images/welcome-hero.jpg', fit: BoxFit.cover, alignment: const Alignment(0.2, -0.3)),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0, 0.35, 1],
                      colors: [t.bg.withValues(alpha: 0.55), t.bg.withValues(alpha: 0.05), t.bg.withValues(alpha: 0.92)],
                    ),
                  ),
                ),
              ]),
            ),
          ),
          Positioned(
            top: top + 6,
            left: 6,
            right: 16,
            child: Row(
              children: [
                if (back) ghost('chevron-left', 'Back', () => context.pop()),
                const Spacer(),
                if (mine && !isNew) ...[
                  iconButton('brush', 'Customize', () => context.push('/studio')),
                  const SizedBox(width: 8),
                  iconButton('empty-wallet-bold', 'Wallet', () => context.push('/wallet')),
                  const SizedBox(width: 8),
                ],
                if (mine) iconButton('setting-2', 'Settings', () => context.push('/settings')),
                if (!mine) ghost('more', 'More', () => PlayerActionsSheet.show(context, player: PlayerSummary(id: profile.id, username: profile.username, avatarUrl: profile.avatarUrl))),
              ],
            ),
          ),
          // Avatar centred on the cover's bottom edge.
          Positioned(left: 12 - (avatarSize - 120) / 2, top: coverH - avatarSize / 2, child: FramedAvatar(url: profile.avatarUrl, name: profile.username, frame: frame, size: avatarSize)),
          Positioned(
            left: 140,
            right: 16,
            top: coverH + 10,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(mine ? 'MY PROFILE' : 'PLAYER', style: VduoText.overline.copyWith(color: t.accentText)),
                const SizedBox(height: 2),
                FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(profile.username, style: VduoText.hero.copyWith(color: t.textPrimary))),
                const SizedBox(height: 4),
                Text(
                  profile.games.isEmpty ? 'New to Vduo' : profile.games.map((g) => g.name).join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: VduoText.secondary.copyWith(color: t.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Figma "Performance": signature fill, no stroke, corners 28/28/28 + bottom-left 12.
class _WinRateCard extends StatelessWidget {
  const _WinRateCard({required this.stats});
  final BattleStats stats;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final decided = stats.won + stats.lost;
    Widget small(String label, int v, Color dot) => SizedBox(
          width: 86,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Container(width: 8, height: 8, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
                const SizedBox(width: 6),
                Text(label, style: VduoText.caption.copyWith(color: t.textMuted)),
              ]),
              const SizedBox(height: 8),
              Text('$v', style: VduoText.timer.copyWith(color: t.textPrimary)),
            ],
          ),
        );
    return SignatureSurface(
      borderRadius: ContentCard.corners(Corner.bottomLeft),
      stroke: false,
      bloom: false,
      child: SizedBox(
        height: 136,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 16, 20),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('WIN RATE', style: VduoText.overline.copyWith(color: t.textMuted)),
                      Text(stats.total == 0 ? '—' : '${stats.winRate}%', style: VduoText.hero.copyWith(color: t.textPrimary, fontSize: 48, height: 52 / 48, letterSpacing: -0.96)),
                    ]),
                  ),
                  Container(width: 1, height: 56, color: t.borderSubtle),
                  const SizedBox(width: 20),
                  small('Wins', stats.won, const Color(0xFFB38BFF)),
                  small('Losses', stats.lost, const Color(0xFFA39AAC)),
                ],
              ),
              const Spacer(),
              Row(children: [
                Expanded(
                  flex: decided == 0 ? 1 : (stats.won == 0 ? 1 : stats.won * 10),
                  child: Container(height: 6, decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), gradient: decided == 0 ? null : LinearGradient(colors: [t.ctaStart, t.accentSecondary]), color: decided == 0 ? t.borderSubtle : null)),
                ),
                const SizedBox(width: 4),
                Expanded(
                  flex: decided == 0 ? 1 : (stats.lost == 0 ? 1 : stats.lost * 10),
                  child: Container(height: 6, decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), color: const Color(0xFF5C5469))),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

/// Figma "Social": popularity · gifts & stickers · friends joined (each a link on my profile).
class _SocialStats extends ConsumerWidget {
  const _SocialStats({required this.profile, required this.isNew});
  final Profile profile;
  final bool isNew;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final mine = profile.mine && !isNew;
    final collection = mine ? ref.watch(popularityProvider).value?.collection : null;
    Widget well(Widget child, {bool raised = false}) => Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(color: raised ? t.surfaceRaised : t.surfaceAccent, borderRadius: BorderRadius.circular(9)),
          child: Center(child: child),
        );
    Widget cell({required Widget glyph, required String value, required String label, String? route, bool hidden = false, bool first = false}) => Expanded(
          child: InkWell(
            onTap: mine && route != null ? () => context.push(route) : null,
            child: Padding(
              padding: EdgeInsets.fromLTRB(first ? 16 : 14, 18, 8, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    hidden ? well(VIcon('lock', size: 16, color: t.textMuted), raised: true) : glyph,
                    const Spacer(),
                    if (mine && route != null) VIcon('chevron-right', size: 16, color: t.textMuted),
                  ]),
                  const SizedBox(height: 6),
                  Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: VduoText.sectionTitle.copyWith(color: hidden ? t.textMuted : t.textPrimary)),
                  const SizedBox(height: 4),
                  Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: VduoText.caption.copyWith(color: t.textMuted)),
                ],
              ),
            ),
          ),
        );
    final gifts = profile.giftsReceived;
    final friends = profile.friendsJoined;
    Widget giftGlyph;
    if (collection != null && collection.isNotEmpty) {
      final shown = collection.take(3).toList();
      giftGlyph = SizedBox(
        width: 30 + 18.0 * (shown.length - 1),
        height: 30,
        child: Stack(children: [for (var i = 0; i < shown.length; i++) Positioned(left: 18.0 * i, child: GiftIcon(gift: shown[i].gift, size: 30))]),
      );
    } else {
      giftGlyph = well(VIcon('gift', size: 16, color: t.accentSecondary));
    }
    Widget divider() => Container(width: 1, height: 52, color: t.borderSubtle);
    return Container(
      decoration: BoxDecoration(
        borderRadius: ContentCard.corners(Corner.topLeft),
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [t.cardTop, t.cardBottom]),
        border: Border.all(color: t.rimStart),
      ),
      child: Row(
        children: [
          cell(first: true, glyph: well(VIcon('like-bold', size: 16, color: t.accentSecondary)), value: formatCount(profile.popularity), label: 'Popularity', route: '/popularity'),
          divider(),
          cell(glyph: giftGlyph, value: gifts == null ? 'Hidden' : formatCount(gifts), label: 'Gifts & stickers', route: '/popularity', hidden: gifts == null),
          divider(),
          cell(glyph: well(VIcon('user', size: 16, color: t.accentSecondary)), value: friends == null ? 'Hidden' : formatCount(friends), label: 'Friends joined', route: '/invite', hidden: friends == null),
        ],
      ),
    );
  }
}

/// Figma badges strip: earned only, up to 4 tiles of 82×92 (they stretch to fill the row).
class _BadgesStrip extends ConsumerWidget {
  const _BadgesStrip({required this.playerId});
  final String? playerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final badges = ref.watch(badgesProvider(playerId)).value;
    if (badges == null) return const SizedBox.shrink();
    final earned = badges.where((b) => b.earned).toList();
    if (earned.isEmpty) return const SizedBox.shrink();
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => context.push(playerId == null ? '/badges' : '/players/$playerId/badges'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(child: Text('Badges', style: VduoText.sectionTitle.copyWith(color: t.textPrimary))),
              Text('${earned.length} earned', style: VduoText.caption.copyWith(color: t.textMuted)),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              for (var i = 0; i < 4; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(child: i < earned.length ? _BadgeTile(badge: earned[i]) : const SizedBox(height: 92)),
              ],
            ]),
          ],
        ),
      ),
    );
  }
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile({required this.badge});
  final BadgeItem badge;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return GestureDetector(
      onTap: () => showBadgeSheet(context, badge),
      child: Container(
        height: 92,
        padding: const EdgeInsets.fromLTRB(4, 11, 4, 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [t.badgeTop, t.badgeBottom]),
          border: Border.all(color: const Color(0x59B38BFF)),
        ),
        child: Column(
          children: [
            BadgeMedal(badge: badge, size: 44),
            const Spacer(),
            Text(badge.name, maxLines: 1, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: VduoText.caption.copyWith(color: t.textSecondary)),
          ],
        ),
      ),
    );
  }
}

/// Figma highlights bento: one wide hero tile, then two columns with alternating heights.
class _ClipBento extends StatelessWidget {
  const _ClipBento({required this.clips});
  final List<FeedClip> clips;

  @override
  Widget build(BuildContext context) {
    final first = clips.first;
    final rest = clips.skip(1).toList();
    final left = <Widget>[], right = <Widget>[];
    const corners = [Corner.topRight, Corner.bottomLeft, Corner.topLeft, Corner.bottomRight];
    for (var i = 0; i < rest.length; i++) {
      final leftCol = i.isEven;
      final indexInCol = i ~/ 2;
      // Left column: tall then short; right column: short then tall.
      final tall = leftCol ? indexInCol.isEven : indexInCol.isOdd;
      final tile = Padding(
        padding: EdgeInsets.only(top: indexInCol == 0 ? 0 : 12),
        child: _BentoTile(clip: rest[i], height: tall ? 232 : 152, anchor: corners[i % 4]),
      );
      (leftCol ? left : right).add(tile);
    }
    return Column(children: [
      _BentoTile(clip: first, height: 204, anchor: Corner.bottomLeft, hero: true),
      if (rest.isNotEmpty) ...[
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(children: left)),
          const SizedBox(width: 12),
          Expanded(child: Column(children: right)),
        ]),
      ],
    ]);
  }
}

class _BentoTile extends StatelessWidget {
  const _BentoTile({required this.clip, required this.height, required this.anchor, this.hero = false});

  final FeedClip clip;
  final double height;
  final Corner anchor;
  final bool hero;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final radius = ContentCard.corners(anchor);
    final duration = clip.durationSec == null ? null : formatMinSec(Duration(seconds: clip.durationSec!));
    Widget tag(String text) => ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 2, sigmaY: 2),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              color: const Color(0x99090811),
              child: Text(text, style: VduoText.caption.copyWith(color: t.onMedia)),
            ),
          ),
        );
    return GestureDetector(
      onTap: () => context.push('/clips/${clip.id}'),
      child: Container(
        height: height,
        foregroundDecoration: BoxDecoration(borderRadius: radius, border: Border.all(color: const Color(0x38FFFFFF))),
        child: ClipRRect(
          borderRadius: radius,
          child: Stack(fit: StackFit.expand, children: [
            ColorFiltered(colorFilter: ColorFilter.mode(t.accent.withValues(alpha: 0.30), BlendMode.color), child: NetImage(clip.thumbnailUrl)),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0.35, 1], colors: [Color(0x00090811), Color(0xE0090811)]),
              ),
            ),
            if (hero) ...[
              const Center(child: PlayBadge(size: 48)),
              // Result Badge: the clip won its last finished battle (the design shows WIN only).
              if (clip.battleResult == 'WON')
                Positioned(
                  left: 16,
                  top: 16,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(6, 3, 8, 3),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), gradient: t.ctaGradientFor(const Size(54, 22))),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      VIcon('crown-bold', size: 12, color: t.onAccent),
                      const SizedBox(width: 4),
                      Text('WIN', style: VduoText.overline.copyWith(color: t.onAccent)),
                    ]),
                  ),
                ),
              if (duration != null) Positioned(right: 12, bottom: 12, child: tag(duration)),
              Positioned(
                left: 16,
                right: 80,
                bottom: 14,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(clip.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: VduoText.cardTitle.copyWith(color: t.onMedia)),
                  Text(clip.game.name, style: VduoText.caption.copyWith(color: t.onMediaSecondary)),
                ]),
              ),
            ] else ...[
              const Positioned(left: 12, top: 12, child: PlayBadge(size: 36)),
              if (duration != null) Positioned(right: 12, top: 12, child: tag(duration)),
              Positioned(left: 12, right: 12, bottom: 12, child: Text(clip.game.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: VduoText.caption.copyWith(color: t.onMediaSecondary))),
            ],
          ]),
        ),
      ),
    );
  }
}

/// Copies an invite link (used from Settings).
Future<void> copyInvite(BuildContext context, String url) async {
  await Clipboard.setData(ClipboardData(text: url));
  if (context.mounted) showVduoToast(context, 'Invite link copied');
}

/// Helper so other screens can open a player's profile (or mine).
void openPlayer(BuildContext context, String id) => context.push('/players/$id');
