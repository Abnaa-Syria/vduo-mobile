import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/valor_tokens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../ui/framed_avatar.dart';
import '../../ui/screen_header.dart';
import '../../ui/valor_sheets.dart';
import '../../ui/valor_widgets.dart';
import '../auth/auth_controller.dart';

const _gold = Color(0xFFE8CD92);
const _silver = Color(0xFFC9CFDB);
const _bronze = Color(0xFFD9A07A);

/// Figma 13 — Leaderboard tab: weekly / monthly, podium for the top three, my row pinned.
class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  ConsumerState<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends ConsumerState<LeaderboardScreen> {
  int _tab = 0;
  String get _period => _tab == 0 ? 'weekly' : 'monthly';

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final async = ref.watch(leaderboardProvider(_period));
    final board = async.value;
    final me = ref.watch(authProvider).user?.id;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final mine = board?.me;
    final meInList = mine != null && board!.items.take(50).any((r) => r.player.id == mine.player.id);

    return Stack(
      children: [
        RefreshIndicator(
          color: t.accentSecondary,
          backgroundColor: t.surfaceRaised,
          onRefresh: () async {
            ref.invalidate(leaderboardProvider(_period));
            await ref.read(leaderboardProvider(_period).future).then((_) {}, onError: (_) {});
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: ScreenHeader(
                  back: false,
                  overline: 'Ranked by battle wins',
                  title: 'Leaderboard',
                  below: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 14, 8, 0),
                    child: TextTabs(tabs: const ['This week', 'This month'], index: _tab, onChanged: (i) => setState(() => _tab = i)),
                  ),
                ),
              ),
              if (board == null)
                SliverToBoxAdapter(child: async.hasError ? PageError(error: async.error!, onRetry: () => ref.invalidate(leaderboardProvider(_period))) : const PageLoading())
              else if (board.items.isEmpty)
                const SliverToBoxAdapter(
                  child: StateMessage(icon: Icons.emoji_events_outlined, title: 'No winners yet', message: 'Win a 1v1 battle to be the first name on the board.'),
                )
              else ...[
                SliverToBoxAdapter(child: _Podium(rows: board.items.take(3).toList(), me: me)),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, bottom + (mine != null && !meInList ? 190 : 120)),
                  sliver: SliverList.separated(
                    itemCount: board.items.length > 3 ? board.items.length - 3 : 0,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) => _RankRow(row: board.items[i + 3], isMe: board.items[i + 3].player.id == me),
                  ),
                ),
              ],
            ],
          ),
        ),
        // My standing, pinned above the tab bar when I'm not already visible in the list.
        if (mine != null && !meInList)
          Positioned(
            left: 12,
            right: 12,
            bottom: bottom + 92,
            child: DecoratedBox(
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 24, offset: Offset(0, 8))]),
              child: _RankRow(row: mine, isMe: true, pinned: true),
            ),
          ),
      ],
    );
  }
}

class _Podium extends StatelessWidget {
  const _Podium({required this.rows, required this.me});
  final List<LeaderboardRow> rows;
  final String? me;

  @override
  Widget build(BuildContext context) {
    LeaderboardRow? at(int rank) => rows.where((r) => r.rank == rank).firstOrNull ?? (rows.length >= rank ? rows[rank - 1] : null);
    final first = at(1), second = at(2), third = at(3);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 18, 12, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(child: second == null ? const SizedBox() : _PodiumSpot(row: second, color: _silver, height: 92, avatar: 84, isMe: second.player.id == me)),
          Expanded(child: first == null ? const SizedBox() : _PodiumSpot(row: first, color: _gold, height: 124, avatar: 108, isMe: first.player.id == me, crown: true)),
          Expanded(child: third == null ? const SizedBox() : _PodiumSpot(row: third, color: _bronze, height: 72, avatar: 84, isMe: third.player.id == me)),
        ],
      ),
    );
  }
}

class _PodiumSpot extends StatelessWidget {
  const _PodiumSpot({required this.row, required this.color, required this.height, required this.avatar, required this.isMe, this.crown = false});
  final LeaderboardRow row;
  final Color color;
  final double height;
  final double avatar;
  final bool isMe;
  final bool crown;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return GestureDetector(
      onTap: () => context.push('/players/${row.player.id}'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (crown) const Icon(Icons.workspace_premium_rounded, color: _gold, size: 28),
          FramedAvatar(url: row.player.avatarUrl, name: row.player.username, frame: FrameStyle.fromJson(row.frame), size: avatar),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(isMe ? 'You' : row.player.username, maxLines: 1, overflow: TextOverflow.ellipsis, style: ValorText.label.copyWith(color: t.textPrimary)),
          ),
          Text('${row.wins} ${row.wins == 1 ? 'win' : 'wins'}', style: ValorText.caption.copyWith(color: color)),
          const SizedBox(height: 8),
          Container(
            height: height,
            margin: const EdgeInsets.symmetric(horizontal: 5),
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [color.withValues(alpha: 0.32), color.withValues(alpha: 0.03)]),
              border: Border(top: BorderSide(color: color.withValues(alpha: 0.8), width: 2)),
            ),
            alignment: const Alignment(0, -0.5),
            child: Text('${row.rank}', style: ValorText.hero.copyWith(color: color, fontSize: crown ? 40 : 32)),
          ),
        ],
      ),
    );
  }
}

class _RankRow extends StatelessWidget {
  const _RankRow({required this.row, required this.isMe, this.pinned = false});
  final LeaderboardRow row;
  final bool isMe;
  final bool pinned;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: () => context.push('/players/${row.player.id}'),
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          padding: const EdgeInsets.fromLTRB(14, 10, 16, 10),
          decoration: BoxDecoration(
            color: isMe ? (pinned ? t.surfaceAccent : t.accentTint) : t.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: isMe ? t.accentStroke : t.glassStroke),
          ),
          child: Row(children: [
            SizedBox(width: 34, child: Text(row.rank > 0 ? '${row.rank}' : '—', style: ValorText.cardTitle.copyWith(color: isMe ? t.accentText : t.textSecondary, fontWeight: FontWeight.w700))),
            ValorAvatar(url: row.player.avatarUrl, name: row.player.username, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(isMe ? '${row.player.username} (you)' : row.player.username, maxLines: 1, overflow: TextOverflow.ellipsis, style: ValorText.label.copyWith(color: t.textPrimary)),
                Text('${row.battles} ${row.battles == 1 ? 'battle' : 'battles'} · ${formatCount(row.votes)} votes', style: ValorText.caption.copyWith(color: t.textMuted)),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('${row.wins}', style: ValorText.cardTitle.copyWith(color: t.textPrimary, fontWeight: FontWeight.w700)),
              Text(row.wins == 1 ? 'win' : 'wins', style: ValorText.caption.copyWith(color: t.textMuted)),
            ]),
          ]),
        ),
      ),
    );
  }
}
