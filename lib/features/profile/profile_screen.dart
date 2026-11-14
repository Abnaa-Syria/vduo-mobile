import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/valor_tokens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../ui/framed_avatar.dart';
import '../../ui/valor_button.dart';
import '../../ui/valor_sheets.dart';
import '../../ui/valor_widgets.dart';
import '../auth/auth_controller.dart';
import 'report_sheet.dart';

/// Figma 12 — My Profile (as the Profile tab) and 16 — Player Profile (public, [playerId] set).
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key, this.playerId});

  /// Null = my own profile.
  final String? playerId;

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
    if (!_mine && playerId == me) return const ProfileScreen();

    final async = _mine ? ref.watch(myProfileProvider) : ref.watch(playerProfileProvider(playerId!));
    final clips = (_mine ? ref.watch(myClipsProvider) : ref.watch(playerClipsProvider(playerId!))).value ?? const <FeedClip>[];
    final p = async.value;
    final padding = MediaQuery.paddingOf(context);

    final body = p == null
        ? (async.hasError
              ? Center(
                  child: _ProfileError(error: async.error!, onRetry: () => _refresh(ref)),
                )
              : const Center(child: PageLoading()))
        : RefreshIndicator(
            color: t.accentSecondary,
            backgroundColor: t.surfaceRaised,
            onRefresh: () => _refresh(ref),
            child: ListView(
              padding: EdgeInsets.only(bottom: padding.bottom + (_mine ? 120 : 110)),
              children: [
                _Header(profile: p, mine: _mine),
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _WinRateCard(stats: p.battles),
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _SocialStats(profile: p),
                ),
                if (_mine) ...[const SizedBox(height: 14), ..._myLinks(context, ref, p)],
                const SizedBox(height: 22),
                _BadgesStrip(playerId: playerId),
                const SizedBox(height: 22),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(_mine ? 'Highlights' : 'Public clips', style: ValorText.sectionTitle.copyWith(color: t.textPrimary)),
                      ),
                      if (_mine)
                        InkWell(
                          onTap: () => context.push('/gallery'),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Row(
                              children: [
                                Text('My gallery', style: ValorText.label.copyWith(color: t.accentText)),
                                Icon(Icons.chevron_right_rounded, size: 18, color: t.accentText),
                              ],
                            ),
                          ),
                        )
                      else
                        Text('${clips.length} ${clips.length == 1 ? 'clip' : 'clips'}', style: ValorText.caption.copyWith(color: t.textMuted)),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
                  child: Row(
                    children: [
                      VIcon('eye-slash', size: 16, color: t.textMuted),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text('Clips in live battles appear here once voting ends.', style: ValorText.caption.copyWith(color: t.textMuted)),
                      ),
                    ],
                  ),
                ),
                if (clips.where((c) => !c.isLive).isEmpty)
                  StateMessage(icon: Icons.videocam_outlined, title: _mine ? 'No clips yet' : 'No public clips yet', message: _mine ? 'Upload your best play from the + button.' : null)
                else
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: _ClipGrid(clips: clips.where((c) => !c.isLive).take(_mine ? 6 : 50).toList()),
                  ),
              ],
            ),
          );

    if (_mine) return body;
    return Scaffold(
      backgroundColor: t.bg,
      body: body,
      bottomNavigationBar: p == null
          ? null
          : SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: ValorButton(label: 'Send a gift', onPressed: () => context.push('/gifts?to=$playerId')),
              ),
            ),
    );
  }

  List<Widget> _myLinks(BuildContext context, WidgetRef ref, Profile p) {
    final t = context.tokens;
    final waiting = (ref.watch(myEntriesProvider).value ?? const <BattleEntry>[]).where((e) => e.waiting).toList();
    Widget link(IconData icon, String title, String sub, VoidCallback onTap, {bool highlight = false}) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Ink(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: highlight ? t.accentTint : t.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: highlight ? t.accentStroke : t.glassStroke),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: t.accentTint, borderRadius: BorderRadius.circular(12)),
                  child: Icon(icon, size: 21, color: t.accentSecondary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: ValorText.label.copyWith(color: t.textPrimary)),
                      Text(sub, style: ValorText.caption.copyWith(color: t.textSecondary)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: t.textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
    return [
      for (final e in waiting) link(Icons.radar_rounded, 'Waiting for an opponent', '${e.game.name} · ${e.weaponClass} · ${e.rank}', () => context.push('/entries/${e.id}'), highlight: true),
      link(Icons.emoji_events_outlined, 'Battle history', '${p.battles.total} completed ${p.battles.total == 1 ? 'battle' : 'battles'}', () => context.push('/history')),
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

class _Header extends ConsumerWidget {
  const _Header({required this.profile, required this.mine});

  final Profile profile;
  final bool mine;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final top = MediaQuery.paddingOf(context).top;
    final frame = FrameStyle.fromJson(profile.frame);
    Widget roundButton(IconData icon, String tip, VoidCallback onTap) => Material(
      color: const Color(0xB3090811),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: t.glassStroke),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(icon, size: 21, color: t.onMedia, semanticLabel: tip),
        ),
      ),
    );

    return SizedBox(
      height: top + 252,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Banner: the player's own banner, or the VALOR hero art.
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: top + 170,
            child: ClipRRect(
              borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(36), bottomRight: Radius.circular(36)),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  profile.bannerUrl != null ? NetImage(profile.bannerUrl) : Image.asset('assets/images/welcome-hero.jpg', fit: BoxFit.cover, alignment: const Alignment(0.2, -0.3)),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [t.bg.withValues(alpha: 0.35), t.accent.withValues(alpha: 0.18), t.bg.withValues(alpha: 0.85)],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: top + 6,
            left: 8,
            right: 12,
            child: Row(
              children: [
                if (!mine) roundButton(Icons.chevron_left_rounded, 'Back', () => context.pop()),
                const Spacer(),
                if (mine) ...[
                  roundButton(Icons.palette_outlined, 'Customize', () => context.push('/studio')),
                  const SizedBox(width: 8),
                  roundButton(Icons.account_balance_wallet_outlined, 'Wallet', () => context.push('/wallet')),
                  const SizedBox(width: 8),
                  roundButton(Icons.settings_outlined, 'Settings', () => context.push('/settings')),
                ] else
                  roundButton(
                    Icons.more_horiz_rounded,
                    'More',
                    () => PlayerActionsSheet.show(
                      context,
                      player: PlayerSummary(id: profile.id, username: profile.username, avatarUrl: profile.avatarUrl),
                    ),
                  ),
              ],
            ),
          ),
          Positioned(
            left: 8,
            right: 16,
            top: top + 112,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                FramedAvatar(url: profile.avatarUrl, name: profile.username, frame: frame, size: 132),
                const SizedBox(width: 6),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(mine ? 'MY PROFILE' : 'PLAYER', style: ValorText.overline.copyWith(color: t.accentText)),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(profile.username, style: ValorText.hero.copyWith(color: t.textPrimary)),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          profile.games.isEmpty ? 'No battles yet' : profile.games.map((g) => g.name).join(' · '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: ValorText.secondary.copyWith(color: t.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WinRateCard extends StatelessWidget {
  const _WinRateCard({required this.stats});
  final BattleStats stats;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final decided = stats.won + stats.lost;
    Widget small(String label, int v, Color dot) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(label, style: ValorText.caption.copyWith(color: t.textSecondary)),
          ],
        ),
        const SizedBox(height: 4),
        Text('$v', style: ValorText.timer.copyWith(color: t.textPrimary)),
      ],
    );
    return SignatureSurface(
      radius: 28,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('WIN RATE', style: ValorText.overline.copyWith(color: t.textSecondary)),
                      Text(stats.total == 0 ? '—' : '${stats.winRate}%', style: ValorText.hero.copyWith(color: t.textPrimary, fontSize: 44, height: 1.15)),
                    ],
                  ),
                ),
                Container(width: 1, height: 52, color: t.glassStroke),
                const SizedBox(width: 18),
                small('Wins', stats.won, t.accentSecondary),
                const SizedBox(width: 26),
                small('Losses', stats.lost, t.textMuted),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  flex: decided == 0 ? 1 : (stats.won == 0 ? 1 : stats.won * 10),
                  child: Container(
                    height: 5,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(3),
                      gradient: decided == 0 ? null : LinearGradient(colors: [t.ctaStart, t.ctaMid]),
                      color: decided == 0 ? t.borderSubtle : null,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  flex: decided == 0 ? 1 : (stats.lost == 0 ? 1 : stats.lost * 10),
                  child: Container(
                    height: 5,
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), color: t.borderSubtle),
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

class _SocialStats extends StatelessWidget {
  const _SocialStats({required this.profile});
  final Profile profile;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    Widget cell(IconData icon, String value, String label, {bool hidden = false}) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(hidden ? Icons.lock_outline_rounded : icon, size: 18, color: hidden ? t.textMuted : t.accentSecondary),
            const SizedBox(height: 8),
            Text(value, style: ValorText.cardTitle.copyWith(color: hidden ? t.textMuted : t.textPrimary, fontSize: 20)),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ValorText.caption.copyWith(color: t.textSecondary),
            ),
          ],
        ),
      ),
    );
    final gifts = profile.giftsReceived;
    final friends = profile.friendsJoined;
    return GestureDetector(
      onTap: profile.mine ? () => context.push('/popularity') : null,
      child: Container(
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: t.glassStroke),
        ),
        child: IntrinsicHeight(
          child: Row(
            children: [
              cell(Icons.thumb_up_alt_rounded, formatCount(profile.popularity), 'Popularity'),
              VerticalDivider(width: 1, color: t.glassStroke),
              cell(Icons.card_giftcard_rounded, gifts == null ? 'Hidden' : formatCount(gifts), 'Gifts', hidden: gifts == null),
              VerticalDivider(width: 1, color: t.glassStroke),
              cell(Icons.person_add_alt_rounded, friends == null ? 'Hidden' : formatCount(friends), 'Friends joined', hidden: friends == null),
            ],
          ),
        ),
      ),
    );
  }
}

class _BadgesStrip extends ConsumerWidget {
  const _BadgesStrip({required this.playerId});
  final String? playerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final badges = ref.watch(badgesProvider(playerId)).value;
    if (badges == null || badges.isEmpty) return const SizedBox.shrink();
    final earned = badges.where((b) => b.earned).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: Text('Badges', style: ValorText.sectionTitle.copyWith(color: t.textPrimary)),
              ),
              Text('$earned of ${badges.length} earned', style: ValorText.caption.copyWith(color: t.textMuted)),
            ],
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 112,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: badges.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (_, i) => _BadgeTile(badge: badges[i]),
          ),
        ),
      ],
    );
  }
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile({required this.badge});
  final BadgeItem badge;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final on = badge.earned;
    return GestureDetector(
      onTap: () => showValorSheet<void>(
        context,
        builder: (sheet) => Column(
          children: [
            SheetHeading(
              icon: Icon(on ? Icons.military_tech_rounded : Icons.lock_outline_rounded, size: 48, color: on ? const Color(0xFFE8CD92) : t.textMuted),
              overline: on ? 'Badge earned' : 'Locked badge',
              title: badge.name,
              message: [?badge.description, ?badge.rule, if (on) 'Earned ${timeAgo(badge.earnedAt!).toLowerCase()}'].join('\n'),
            ),
            const SizedBox(height: 18),
            ValorButton(label: 'Close', variant: ValorButtonVariant.secondary, onPressed: () => Navigator.of(sheet).pop()),
          ],
        ),
      ),
      child: Container(
        width: 96,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: on ? LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [t.badgeTop, t.badgeBottom]) : null,
          color: on ? null : t.surface.withValues(alpha: 0.6),
          border: Border.all(color: on ? const Color(0x59DDBB76) : t.glassStroke),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            badge.iconUrl != null
                ? SizedBox(
                    width: 40,
                    height: 40,
                    child: Opacity(
                      opacity: on ? 1 : 0.35,
                      child: NetImage(badge.iconUrl, fit: BoxFit.contain),
                    ),
                  )
                : Icon(on ? Icons.military_tech_rounded : Icons.lock_outline_rounded, size: 34, color: on ? const Color(0xFFE8CD92) : t.textMuted),
            const SizedBox(height: 8),
            Text(
              badge.name,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: ValorText.caption.copyWith(color: on ? t.textPrimary : t.textMuted, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

/// 2-column grid of clips; tapping opens the clip details.
class _ClipGrid extends StatelessWidget {
  const _ClipGrid({required this.clips});
  final List<FeedClip> clips;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return GridView.builder(
      padding: EdgeInsets.zero,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 0.82),
      itemCount: clips.length,
      itemBuilder: (_, i) {
        final c = clips[i];
        return GestureDetector(
          onTap: () => context.push('/clips/${c.id}'),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Stack(
              fit: StackFit.expand,
              children: [
                NetImage(c.thumbnailUrl),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0.4, 1], colors: [Color(0x00070611), Color(0xE6070611)]),
                  ),
                ),
                Positioned(
                  left: 10,
                  top: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(color: const Color(0x99090811), borderRadius: BorderRadius.circular(8)),
                    child: Text(c.game.name, style: ValorText.caption.copyWith(color: t.onMedia, fontSize: 11)),
                  ),
                ),
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 10,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: ValorText.label.copyWith(color: t.onMedia, height: 1.25),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.favorite_rounded, size: 13, color: t.onMediaSecondary),
                          const SizedBox(width: 4),
                          Text(formatCount(c.likesCount), style: ValorText.caption.copyWith(color: t.onMediaSecondary)),
                          const SizedBox(width: 10),
                          Icon(Icons.mode_comment_rounded, size: 13, color: t.onMediaSecondary),
                          const SizedBox(width: 4),
                          Text(formatCount(c.commentsCount), style: ValorText.caption.copyWith(color: t.onMediaSecondary)),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Copies an invite link (used from Settings).
Future<void> copyInvite(BuildContext context, String url) async {
  await Clipboard.setData(ClipboardData(text: url));
  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Invite link copied')));
}

/// Helper so other screens can open a player's profile (or mine).
void openPlayer(BuildContext context, String id) => context.push('/players/$id');
