import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/valor_tokens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../ui/screen_header.dart';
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
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Invite link copied')));
  }

  Future<void> _share(Profile p) async {
    await SharePlus.instance.share(ShareParams(
      text: 'Battle me on VALOR — blind 1v1 clip battles, the community votes. Join with my link: ${p.inviteUrl}',
      subject: 'Join me on VALOR',
    ));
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

    Widget stat(String value, String label) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [t.cardTop, t.cardBottom]),
              border: Border.all(color: t.glassStroke),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(value, style: ValorText.screenTitle.copyWith(color: t.textPrimary)),
              const SizedBox(height: 4),
              Text(label, style: ValorText.caption.copyWith(color: t.textSecondary)),
            ]),
          ),
        );

    return Scaffold(
      backgroundColor: t.bg,
      body: ListView(
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 24),
        children: [
          const ScreenHeader(overline: 'Grow the arena', title: 'Invite friends'),
          const SizedBox(height: 18),
          if (p == null)
            async.hasError ? PageError(error: async.error!, onRetry: () => ref.invalidate(myProfileProvider)) : const PageLoading()
          else ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SignatureSurface(
                radius: 28,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        ShaderMask(
                          shaderCallback: (r) => LinearGradient(colors: [t.textPrimary, t.accentSecondary]).createShader(r),
                          child: Text('+$per', style: ValorText.hero.copyWith(color: Colors.white, fontSize: 52, height: 1.05)),
                        ),
                        const SizedBox(height: 6),
                        Text('popularity points for every friend who joins', style: ValorText.cardTitle.copyWith(color: t.textPrimary, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        Text('Added when a new account is created through your link.', style: ValorText.caption.copyWith(color: t.textSecondary)),
                      ]),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [t.ctaStart, t.ctaEnd]),
                        boxShadow: [BoxShadow(color: t.accent.withValues(alpha: 0.5), blurRadius: 20)],
                      ),
                      child: Icon(Icons.person_add_alt_1_rounded, color: t.onAccent, size: 28),
                    ),
                  ]),
                ),
              ),
            ),
            Padding(padding: const EdgeInsets.fromLTRB(20, 22, 16, 8), child: Text('Your invite link', style: ValorText.label.copyWith(color: t.textSecondary))),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: p.inviteUrl == null ? null : () => _copy(p.inviteUrl!),
                  borderRadius: BorderRadius.circular(t.radiusControl + 4),
                  child: Ink(
                    padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                    decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(t.radiusControl + 4), border: Border.all(color: t.borderControl)),
                    child: Row(children: [
                      Expanded(child: Text((p.inviteUrl ?? '').replaceFirst(RegExp(r'^https?://'), ''), maxLines: 1, overflow: TextOverflow.ellipsis, style: ValorText.body.copyWith(color: t.textPrimary))),
                      Icon(Icons.copy_rounded, color: t.accentSecondary, semanticLabel: 'Copy link'),
                    ]),
                  ),
                ),
              ),
            ),
            if (p.referralCode != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 16, 0),
                child: Text('Or share your code: ${p.referralCode}', style: ValorText.caption.copyWith(color: t.textMuted)),
              ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                stat(formatCount(p.friendsJoined ?? 0), (p.friendsJoined ?? 0) == 1 ? 'Friend joined' : 'Friends joined'),
                const SizedBox(width: 10),
                stat('+${formatCount(p.referralPointsEarned ?? 0)}', 'Points earned'),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 4, 0),
              child: Row(children: [
                Icon(hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 18, color: t.textMuted),
                const SizedBox(width: 8),
                Expanded(child: Text(hidden ? 'Your referral count is hidden from other players' : 'Other players can see your referral count', style: ValorText.caption.copyWith(color: t.textSecondary))),
                Switch(value: !hidden, onChanged: (show) => _toggleHide(!show), activeTrackColor: t.accent),
              ]),
            ),
            Padding(padding: const EdgeInsets.fromLTRB(16, 18, 16, 10), child: Text('How it works', style: ValorText.sectionTitle.copyWith(color: t.textPrimary))),
            for (final (i, step) in ['Share your link with a friend.', 'They create a new VALOR account through it.', 'You receive $per popularity points.'].indexed)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Row(children: [
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: t.accentTint, borderRadius: BorderRadius.circular(8)),
                    child: Text('${i + 1}', style: ValorText.label.copyWith(color: t.accentText)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(step, style: ValorText.secondary.copyWith(color: t.textSecondary))),
                ]),
              ),
          ],
        ],
      ),
      bottomNavigationBar: p?.inviteUrl == null
          ? null
          : SafeArea(
              top: false,
              child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), child: ValorButton(label: 'Share invite link', onPressed: () => _share(p!))),
            ),
    );
  }
}

/// A badge medal: earned = glowing disc, locked = dark serrated seal.
class BadgeMedal extends StatelessWidget {
  const BadgeMedal({super.key, required this.badge, this.size = 44});
  final BadgeItem badge;
  final double size;

  static IconData iconFor(BadgeItem b) => switch (b.metric) {
        'battlesWon' => Icons.check_circle_rounded,
        'battlesPlayed' => Icons.bolt_rounded,
        'gamesPlayed' => Icons.sports_esports_rounded,
        'clipsPublished' => Icons.smart_display_rounded,
        _ => b.name.toLowerCase().contains('revenge')
            ? Icons.replay_circle_filled_rounded
            : b.name.toLowerCase().contains('weapon')
                ? Icons.gps_fixed_rounded
                : Icons.military_tech_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final on = badge.earned;
    if (badge.iconUrl != null) {
      return SizedBox(width: size, height: size, child: Opacity(opacity: on ? 1 : 0.45, child: NetImage(badge.iconUrl, fit: BoxFit.contain)));
    }
    return Container(
      width: size,
      height: size,
      decoration: on
          ? BoxDecoration(shape: BoxShape.circle, color: t.accentTint, boxShadow: [BoxShadow(color: t.accent.withValues(alpha: 0.35), blurRadius: 14)])
          : ShapeDecoration(color: Colors.black, shape: StarBorder(points: 14, innerRadiusRatio: 0.88, side: BorderSide(color: t.borderSubtle))),
      child: Icon(iconFor(badge), size: size * 0.5, color: on ? t.accentSecondary : t.accentSecondary.withValues(alpha: 0.75)),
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
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SheetHeading(overline: on ? 'Badge · Earned' : 'Badge · Locked', title: badge.name, message: how),
        const SizedBox(height: 18),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: t.accentStroke)),
            child: BadgeMedal(badge: badge, size: 52),
          ),
          const SizedBox(width: 14),
          Flexible(
            child: Text(
              on ? 'Earned ${timeAgo(badge.earnedAt!).toLowerCase()}' : (badge.pending ? 'Criteria pending' : (badge.rule ?? 'Locked')),
              style: ValorText.secondary.copyWith(color: t.textPrimary),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        Text('Badges don’t add popularity points.', textAlign: TextAlign.center, style: ValorText.caption.copyWith(color: t.textMuted)),
        const SizedBox(height: 16),
        ValorButton(label: 'Got it', onPressed: () => Navigator.of(sheet).pop()),
      ]);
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
            padding: const EdgeInsets.fromLTRB(6, 14, 6, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: b.earned ? [t.badgeTop, t.badgeBottom] : [t.surface, t.surface]),
              border: Border.all(color: b.earned ? t.glassStrokeStrong : t.glassStroke),
            ),
            child: Column(children: [
              BadgeMedal(badge: b),
              const SizedBox(height: 10),
              Text(b.name, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: ValorText.caption.copyWith(color: b.earned ? t.textPrimary : t.textSecondary, fontWeight: FontWeight.w600)),
            ]),
          ),
        );
    Widget grid(List<BadgeItem> items) => GridView.count(
          crossAxisCount: 4,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 0.7,
          children: [for (final b in items) tile(b)],
        );
    Widget heading(String a, String b) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 22, 16, 12),
          child: Row(children: [
            Expanded(child: Text(a, style: ValorText.sectionTitle.copyWith(color: t.textPrimary))),
            Text(b, style: ValorText.caption.copyWith(color: t.textMuted)),
          ]),
        );

    return Scaffold(
      backgroundColor: t.bg,
      body: ListView(
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 24),
        children: [
          ScreenHeader(overline: playerId == null ? 'Your achievements' : 'Achievements', title: 'Badges'),
          ...async.when(
            loading: () => [const PageLoading()],
            error: (e, _) => [PageError(error: e, onRetry: () => ref.invalidate(badgesProvider(playerId)))],
            data: (items) {
              final earned = items.where((b) => b.earned).toList();
              final locked = items.where((b) => !b.earned).toList();
              return [
                heading('Earned', '${earned.length} earned'),
                if (earned.isEmpty)
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text('No badges yet — win, battle and post clips to earn them.', style: ValorText.secondary.copyWith(color: t.textMuted)))
                else
                  grid(earned),
                if (locked.isNotEmpty) ...[
                  heading('Locked', locked.any((b) => b.pending) ? 'Some criteria pending' : '${locked.length} to go'),
                  grid(locked),
                ],
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
                  child: Text('Tap a badge to see how it’s earned. Badges don’t add popularity points.', style: ValorText.caption.copyWith(color: t.textMuted)),
                ),
              ];
            },
          ),
        ],
      ),
    );
  }
}
