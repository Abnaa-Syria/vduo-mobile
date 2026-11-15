import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/valor_tokens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../ui/valor_button.dart';
import '../../ui/valor_sheets.dart';
import '../../ui/valor_widgets.dart';
import '../auth/auth_controller.dart';
import 'notification_target.dart';

/// Notification centre — the list under the bell (PRD FR-NOT-1, §21.4; not drawn in Figma,
/// built from the VALOR components). Tapping an item opens what it is about.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  final Set<String> _readLocally = {};
  bool _markingAll = false;

  Future<void> _markRead(List<String>? ids) async {
    try {
      await ref.read(apiClientProvider).post<Json>('/v1/notifications/read', body: {'ids': ?ids});
      ref.invalidate(unreadCountProvider);
    } catch (_) {
      // Read state is cosmetic; a failure just keeps the dot until next refresh.
    }
  }

  Future<void> _markAll(List<AppNotification> items) async {
    setState(() {
      _markingAll = true;
      _readLocally.addAll(items.map((n) => n.id));
    });
    await _markRead(null);
    if (mounted) setState(() => _markingAll = false);
  }

  void _open(AppNotification n) {
    if (n.unread && !_readLocally.contains(n.id)) {
      setState(() => _readLocally.add(n.id));
      _markRead([n.id]);
    }
    final target = notificationTarget(n.type, n.data);
    if (target == null) {
      _showFull(n);
    } else if (target.tab != null) {
      ref.read(shellTabProvider.notifier).go(target.tab!);
      context.go('/');
    } else {
      if (target.route == '/gifts/received') ref.invalidate(myProfileProvider);
      context.push(target.route!, extra: target.extra);
    }
  }

  void _showFull(AppNotification n) {
    showValorSheet<void>(
      context,
      builder: (sheet) => Column(
        children: [
          SheetHeading(overline: n.type == 'ANNOUNCEMENT' ? 'From VALOR' : 'Notification', title: n.title, message: n.body),
          const SizedBox(height: 20),
          ValorButton(label: 'Got it', onPressed: () => Navigator.of(sheet).pop()),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final padding = MediaQuery.paddingOf(context);
    final async = ref.watch(notificationsProvider);
    final items = async.value ?? const <AppNotification>[];
    final anyUnread = items.any((n) => n.unread && !_readLocally.contains(n.id));

    return Scaffold(
      backgroundColor: t.bg,
      body: Stack(
        children: [
          Positioned(
            left: -60,
            top: -100,
            width: 520,
            height: 380,
            child: SvgPicture.asset('assets/images/ambient-top-left.svg', fit: BoxFit.fill, colorFilter: context.tokens.ambientFilter('ambient-top-left')),
          ),
          RefreshIndicator(
            color: t.accentSecondary,
            backgroundColor: t.surfaceRaised,
            onRefresh: () async {
              _readLocally.clear();
              ref.invalidate(notificationsProvider);
              ref.invalidate(unreadCountProvider);
              await ref.read(notificationsProvider.future).then((_) {}, onError: (_) {});
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.only(bottom: padding.bottom + 24),
              children: [
                Padding(
                  padding: EdgeInsets.only(top: padding.top + 4, left: 6, right: 8),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Back',
                        onPressed: () => context.pop(),
                        icon: SvgPicture.asset('assets/icons/chevron-left.svg', width: 24, colorFilter: ColorFilter.mode(t.textPrimary, BlendMode.srcIn)),
                      ),
                      const Spacer(),
                      if (anyUnread)
                        TextButton(
                          onPressed: _markingAll ? null : () => _markAll(items),
                          child: Text('Mark all read', style: ValorText.label.copyWith(color: t.accentText)),
                        ),
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 4, 16, 16),
                  child: PageTitle(overline: 'Activity', title: 'Notifications', subtitle: 'Battles, rematches, gifts and news from VALOR.'),
                ),
                ...async.when(
                  skipLoadingOnRefresh: true,
                  loading: () => [const PageLoading()],
                  error: (e, _) => [PageError(error: e, onRetry: () => ref.invalidate(notificationsProvider))],
                  data: (list) => list.isEmpty
                      ? [const StateMessage(icon: Icons.notifications_none_rounded, title: 'You’re all caught up', message: 'Match results, rematch requests and gifts will show up here.')]
                      : [
                          for (final n in list)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                              child: _NotificationTile(n: n, unread: n.unread && !_readLocally.contains(n.id), onTap: () => _open(n)),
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

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.n, required this.unread, required this.onTap});

  final AppNotification n;
  final bool unread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (IconData icon, Color color) = switch (n.type) {
      'MATCH_FOUND' => (Icons.bolt_rounded, t.accentSecondary),
      'BATTLE_RESULT' => (Icons.emoji_events_rounded, const Color(0xFFE8CD92)),
      'BATTLE_CANCELLED' => (Icons.block_rounded, ValorTokens.error),
      'ENTRY_EXPIRED' => (Icons.hourglass_bottom_rounded, t.goldText),
      'GIFT_RECEIVED' => (Icons.card_giftcard_rounded, const Color(0xFFE879C5)),
      'FRIEND_JOINED' => (Icons.group_add_rounded, t.successText),
      'BADGE_EARNED' => (Icons.military_tech_rounded, const Color(0xFFE8CD92)),
      'REMATCH_REQUESTED' || 'REMATCH_ACCEPTED' => (Icons.replay_rounded, t.accentSecondary),
      'REMATCH_DECLINED' || 'REMATCH_EXPIRED' => (Icons.replay_rounded, t.textMuted),
      'ANNOUNCEMENT' => (Icons.campaign_rounded, t.accentSecondary),
      _ => (Icons.notifications_rounded, t.accentSecondary),
    };
    return Semantics(
      button: true,
      label: '${unread ? 'Unread. ' : ''}${n.title}. ${n.body}',
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Ink(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: unread ? t.surfaceAccent.withValues(alpha: 0.75) : t.surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: unread ? t.accentStroke : t.glassStroke),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(12)),
                  child: Icon(icon, size: 21, color: color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              n.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ValorText.label.copyWith(color: t.textPrimary),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(timeAgo(n.createdAt), style: ValorText.caption.copyWith(color: t.textMuted)),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        n.body,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: ValorText.secondary.copyWith(color: t.textSecondary),
                      ),
                    ],
                  ),
                ),
                if (unread) ...[
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(color: Color(0xFFFF7A59), shape: BoxShape.circle),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
