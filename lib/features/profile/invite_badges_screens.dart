import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/valor_tokens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';

import 'package:flutter_svg/flutter_svg.dart';

import '../../ui/valor_chrome.dart';
import '../../ui/valor_button.dart';
import '../../ui/valor_sheets.dart';
import '../../ui/valor_widgets.dart';
import '../auth/auth_controller.dart';

/// Figma 18 — Invite friends: points per friend, invite link, stats, how it works.
class InviteScreen extends ConsumerStatefulWidget {
  const InviteScreen({super.key});

  @override
  ConsumerState<InviteScreen> createState() => _InviteScreenState();
}

class _InviteScreenState extends ConsumerState<InviteScreen> {
  bool? _hide;

  Future<void> _copy(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (mounted) showValorToast(context, 'Invite link copied');
  }

  Future<void> _share(Profile p) async {
    await SharePlus.instance.share(ShareParams(text: 'Battle me on VALOR — blind 1v1 clip battles, the community votes. Join with my link: ${p.inviteUrl}', subject: 'Join me on VALOR'));
  }

  Future<void> _toggleHide(bool hide) async {
    setState(() => _hide = hide);
    try {
      await ref.read(apiClientProvider).request<dynamic>('PATCH', '/v1/me', body: {'hideReferralCount': hide});
      ref.invalidate(myProfileProvider);
    } catch (e) {
      if (!mounted) return;
      setState(() => _hide = !hide);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiException.from(e).message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final async = ref.watch(myProfileProvider);
    final p = async.value;
    final hidden = _hide ?? p?.hideReferralCount ?? true;
    final per = p?.referralPoints ?? 10;
    final joined = ref.watch(referralsProvider).value ?? const <Referral>[];

    Widget stat(String value, String label, Corner anchor) => Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          borderRadius: ContentCard.corners(anchor),
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [t.cardTop, t.cardBottom]),
          border: Border.all(color: t.rimStart),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: ValorText.screenTitle.copyWith(color: t.textPrimary)),
            const SizedBox(height: 2),
            Text(label, style: ValorText.caption.copyWith(color: t.textMuted)),
          ],
        ),
      ),
    );

    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: t.bg,
      body: Stack(
        children: [
          RefreshIndicator(
            color: t.accentSecondary,
            backgroundColor: t.surfaceRaised,
            edgeOffset: top + 56,
            onRefresh: () async {
              ref.invalidate(myProfileProvider);
              ref.invalidate(referralsProvider);
              await ref.read(myProfileProvider.future).then((_) {}, onError: (_) {});
            },
            child: ListView(
              padding: EdgeInsets.fromLTRB(0, top + 56 + 16, 0, 24),
              children: [
                if (p == null)
                  async.hasError ? PageError(error: async.error!, onRetry: () => ref.invalidate(myProfileProvider)) : const PageLoading()
                else ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SignatureSurface(
                      borderRadius: ContentCard.corners(Corner.bottomLeft),
                      stroke: false,
                      bloom: false,
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ShaderMask(
                                    shaderCallback: (r) => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [t.textPrimary, t.accentSecondary]).createShader(r),
                                    child: Text(
                                      '+$per',
                                      style: ValorText.hero.copyWith(color: Colors.white, fontSize: 56, height: 60 / 56, letterSpacing: -1.68),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  SizedBox(
                                    width: 230,
                                    child: Text('popularity points for every friend who joins', style: ValorText.label.copyWith(color: t.textPrimary)),
                                  ),
                                  const SizedBox(height: 6),
                                  Text('Added when a new account is created through your link.', style: ValorText.caption.copyWith(color: t.textMuted)),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(20),
                                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, stops: const [0, 0.71], colors: [t.accentSecondary, t.accent]),
                                boxShadow: [BoxShadow(color: t.accent.withValues(alpha: 0.5), blurRadius: 24, spreadRadius: -4, offset: const Offset(0, 8))],
                              ),
                              child: Center(child: VIcon('user-add', size: 30, color: t.onAccent)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
                    child: Text('Your invite link', style: ValorText.label.copyWith(color: t.textSecondary)),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Material(
                      type: MaterialType.transparency,
                      child: InkWell(
                        onTap: p.inviteUrl == null ? null : () => _copy(p.inviteUrl!),
                        borderRadius: BorderRadius.circular(12),
                        child: Ink(
                          height: 56,
                          padding: const EdgeInsets.fromLTRB(16, 0, 4, 0),
                          decoration: BoxDecoration(
                            color: t.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: t.borderControl),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  (p.inviteUrl ?? '').replaceFirst(RegExp(r'^https?://'), ''),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: ValorText.body.copyWith(color: t.textPrimary),
                                ),
                              ),
                              SizedBox(
                                width: 44,
                                height: 44,
                                child: Center(
                                  child: VIcon('copy', size: 24, color: t.accentSecondary, semantic: 'Copy link'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (p.referralCode != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 16, 0),
                      child: Text('Or share your code: ${p.referralCode}', style: ValorText.caption.copyWith(color: t.textMuted)),
                    ),
                  const SizedBox(height: 20),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        stat(formatCount(p.friendsJoined ?? 0), (p.friendsJoined ?? 0) == 1 ? 'Friend joined' : 'Friends joined', Corner.topLeft),
                        const SizedBox(width: 10),
                        stat('+${formatCount(p.referralPointsEarned ?? 0)}', 'Points earned', Corner.bottomLeft),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                    child: SizedBox(
                      height: 44,
                      child: Row(
                        children: [
                          VIcon(hidden ? 'eye-slash' : 'eye', size: 16, color: t.textMuted),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              hidden ? 'Your referral count is hidden from other players' : 'Other players can see your referral count',
                              style: ValorText.caption.copyWith(color: t.textMuted),
                            ),
                          ),
                          TextButton(
                            onPressed: () => _toggleHide(!hidden),
                            child: Text('Change', style: ValorText.label.copyWith(color: t.accentText)),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (joined.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 14),
                      child: Text('Recently joined', style: ValorText.sectionTitle.copyWith(color: t.textPrimary)),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          borderRadius: ContentCard.corners(Corner.topRight),
                          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [t.cardTop, t.cardBottom]),
                          border: Border.all(color: t.rimStart),
                        ),
                        child: Column(
                          children: [
                            for (final (i, r) in joined.indexed) ...[
                              if (i > 0) Container(height: 1, color: t.borderSubtle),
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                child: Row(
                                  children: [
                                    ValorAvatar(url: r.player.avatarUrl, name: r.player.username, size: 40),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            r.player.username,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: ValorText.label.copyWith(color: t.textPrimary),
                                          ),
                                          Text('Joined ${_joinedDate(r.joinedAt)}', style: ValorText.caption.copyWith(color: t.textMuted)),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Text('+${formatCount(r.points)}', style: ValorText.label.copyWith(color: t.accentText)),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 14),
                    child: Text('How it works', style: ValorText.sectionTitle.copyWith(color: t.textPrimary)),
                  ),
                  for (final (i, step) in ['Share your link with a friend.', 'They create a new VALOR account through it.', 'You receive $per popularity points.'].indexed)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                      child: Row(
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: t.surfaceAccent, borderRadius: BorderRadius.circular(9)),
                            child: Text('${i + 1}', style: ValorText.label.copyWith(color: t.accentText)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(step, style: ValorText.secondary.copyWith(color: t.textSecondary)),
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
          const Positioned(left: 0, right: 0, top: 0, child: FlowTopBar(title: 'Invite friends', filled: true)),
        ],
      ),
      bottomNavigationBar: p?.inviteUrl == null
          ? null
          : ActionBar(
              children: [ValorButton(label: 'Share invite link', onPressed: () => _share(p!))],
            ),
    );
  }
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "Nov 5", or "Nov 5, 2025" when not this year.
String _joinedDate(DateTime d) => '${_months[d.month - 1]} ${d.day}${d.year == DateTime.now().year ? '' : ', ${d.year}'}';

/// A badge medal: earned = glowing disc, locked = dark serrated seal.
class BadgeMedal extends StatelessWidget {
  const BadgeMedal({super.key, required this.badge, this.size = 44});
  final BadgeItem badge;
  final double size;

  static String iconFor(BadgeItem b) => switch (b.metric) {
    'battlesWon' => 'tick-circle-bold',
    'battlesPlayed' => 'flash-bold',
    'gamesPlayed' => 'game-bold',
    'clipsPublished' => 'video-play-bold',
    _ => b.name.toLowerCase().contains('weapon') ? 'flash-circle-bold' : 'crown-bold',
  };

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final on = badge.earned;
    if (badge.iconUrl != null) {
      return SizedBox(
        width: size,
        height: size,
        child: Opacity(
          opacity: on ? 1 : 0.45,
          child: NetImage(badge.iconUrl, fit: BoxFit.contain),
        ),
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: on
          ? BoxDecoration(shape: BoxShape.circle, color: t.accentTint)
          : ShapeDecoration(
              color: Colors.black,
              shape: StarBorder(points: 14, innerRadiusRatio: 0.88, side: BorderSide(color: t.borderSubtle)),
            ),
      child: Center(
        child: VIcon(iconFor(badge), size: size * 0.5, color: t.accentSecondary),
      ),
    );
  }
}

/// Figma 12g/12h — badge details sheet.
Future<void> showBadgeSheet(BuildContext context, BadgeItem badge) {
  return showValorSheet<void>(
    context,
    builder: (sheet) {
      final t = sheet.tokens;
      final on = badge.earned;
      final how = on
          ? (badge.description ?? 'You earned this badge.')
          : badge.pending
          ? 'How this badge is earned is pending confirmation.'
          : (badge.rule ?? badge.description ?? 'Keep battling to unlock it.');
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeading(overline: on ? 'Badge · Earned' : 'Badge · Locked', title: badge.name, message: how),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CustomPaint(
                  painter: _Dashed(t.accentStroke),
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: t.accentTint),
                    child: Center(child: VIcon(BadgeMedal.iconFor(badge), size: 30, color: t.accentSecondary)),
                  ),
                ),
                const SizedBox(width: 16),
                Flexible(
                  child: Text(
                    on ? 'Earned ${timeAgo(badge.earnedAt!).toLowerCase()}' : (badge.pending ? 'Criteria pending' : (badge.rule ?? 'Locked')),
                    style: ValorText.caption.copyWith(color: t.textSecondary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Badges don’t add popularity points.',
            textAlign: TextAlign.center,
            style: ValorText.caption.copyWith(color: t.textMuted),
          ),
          const SizedBox(height: 16),
          ValorButton(label: 'Got it', onPressed: () => Navigator.of(sheet).pop()),
        ],
      );
    },
  );
}

/// Figma 12f — all badges, earned then locked. [playerId] null = mine.
class BadgesScreen extends ConsumerWidget {
  const BadgesScreen({super.key, this.playerId});
  final String? playerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final async = ref.watch(badgesProvider(playerId));
    Widget tile(BadgeItem b) => GestureDetector(
      onTap: () => showBadgeSheet(context, b),
      child: Container(
        padding: const EdgeInsets.fromLTRB(4, 11, 4, 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [t.badgeTop, t.badgeBottom]),
          border: Border.all(color: const Color(0x59B38BFF)),
        ),
        child: Column(
          children: [
            BadgeMedal(badge: b),
            const SizedBox(height: 8),
            Text(
              b.name,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: ValorText.caption.copyWith(color: t.textSecondary),
            ),
          ],
        ),
      ),
    );
    Widget grid(List<BadgeItem> items) => GridView.count(
      crossAxisCount: 4,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 82 / 108,
      children: [for (final b in items) tile(b)],
    );
    Widget heading(String a, String b) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: Text(a, style: ValorText.sectionTitle.copyWith(color: t.textPrimary)),
          ),
          Text(b, style: ValorText.caption.copyWith(color: t.textMuted)),
        ],
      ),
    );

    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: t.bg,
      body: Stack(
        children: [
          Positioned(
            left: -40,
            top: 60,
            width: 440,
            height: 320,
            child: SvgPicture.asset('assets/images/ambient-top-left.svg', fit: BoxFit.fill, colorFilter: t.ambientFilter('ambient-top-left')),
          ),
          ListView(
            padding: EdgeInsets.fromLTRB(0, top + 56 + 4, 0, MediaQuery.paddingOf(context).bottom + 24),
            children: [
              ...async.when(
                loading: () => [const PageLoading()],
                error: (e, _) => [PageError(error: e, onRetry: () => ref.invalidate(badgesProvider(playerId)))],
                data: (items) {
                  final earned = items.where((b) => b.earned).toList();
                  final locked = items.where((b) => !b.earned).toList();
                  return [
                    heading('Earned', '${earned.length} earned'),
                    if (earned.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text('No badges yet — win, battle and post clips to earn them.', style: ValorText.secondary.copyWith(color: t.textMuted)),
                      )
                    else
                      grid(earned),
                    if (locked.isNotEmpty) ...[heading('Locked', locked.any((b) => b.pending) ? 'Criteria pending' : '${locked.length} to go'), grid(locked)],
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
                      child: Text(
                        locked.any((b) => b.pending)
                            ? 'How these badges are earned will be shared soon. Badges don’t add popularity points.'
                            : 'Tap a badge to see how it’s earned. Badges don’t add popularity points.',
                        style: ValorText.caption.copyWith(color: t.textMuted),
                      ),
                    ),
                  ];
                },
              ),
            ],
          ),
          const Positioned(left: 0, right: 0, top: 0, child: FlowTopBar(title: 'Badges', filled: true)),
        ],
      ),
    );
  }
}

class _Dashed extends CustomPainter {
  _Dashed(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final r = size.width / 2 - 0.75;
    const dashes = 24;
    for (var i = 0; i < dashes; i++) {
      final a0 = i * 2 * 3.14159265 / dashes;
      canvas.drawArc(Rect.fromCircle(center: size.center(Offset.zero), radius: r), a0, 3.14159265 / dashes, false, paint);
    }
  }

  @override
  bool shouldRepaint(_Dashed old) => old.color != color;
}
