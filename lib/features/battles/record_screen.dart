import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/valor_tokens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../ui/valor_button.dart';
import '../../ui/valor_chrome.dart';
import '../../ui/valor_sheets.dart';
import '../../ui/valor_widgets.dart';
import '../auth/auth_controller.dart';
import 'clip_player_screen.dart';
import 'history_screen.dart';

/// Figma 11 — Battle Record (a finished battle seen by one of its players), with Rematch (11a).
class RecordScreen extends ConsumerWidget {
  const RecordScreen({super.key, required this.battleId});

  final String battleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final async = ref.watch(battleProvider(battleId));
    final b = async.value;

    return Scaffold(
      backgroundColor: t.bg,
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned(left: -160, top: 140, width: 460, height: 420, child: SvgPicture.asset('assets/images/ambient-top-left.svg', fit: BoxFit.fill, colorFilter: context.tokens.ambientFilter('ambient-top-left'))),
                Positioned(right: -140, top: 300, width: 360, height: 360, child: SvgPicture.asset('assets/images/ambient-magenta.svg', fit: BoxFit.fill, colorFilter: context.tokens.ambientFilter('ambient-magenta'))),
                Positioned.fill(
                  child: b == null
                      ? (async.hasError ? Center(child: PageError(error: async.error!, onRetry: () => ref.invalidate(battleProvider(battleId)))) : const PageLoading())
                      : !b.isClosed
                          ? Center(
                              child: StateMessage(
                                icon: Icons.hourglass_top_rounded,
                                title: b.isCancelled ? 'This battle was cancelled' : 'This battle is still live',
                                message: b.isCancelled ? 'Entries and votes were refunded.' : 'The record is ready when voting closes.',
                                actionLabel: b.isCancelled ? null : 'Open battle',
                                onAction: () => context.pushReplacement('/battles/$battleId'),
                              ),
                            )
                          : _RecordBody(battle: b),
                ),
                Positioned(top: 0, left: 0, right: 0, child: FlowTopBar(filled: true, title: 'Battle record', trailing: b?.isClosed == true ? 'Completed' : null)),
              ],
            ),
          ),
          if (b != null && b.isClosed) _RematchBar(battle: b),
        ],
      ),
    );
  }
}

class _RecordBody extends ConsumerWidget {
  const _RecordBody({required this.battle});

  final Battle battle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final padding = MediaQuery.paddingOf(context);
    final r = battle.results!;
    final a = battle.clipA, bClip = battle.clipB;
    String name(BattleClip c) => c.isMine ? 'You' : (c.player?.username ?? 'Player');
    String nameOrYou(BattleClip c) => c.player?.username ?? 'Player';
    final winner = r.winnerSide;
    String outcome(String side) => winner == null ? 'Draw' : (winner == side ? 'Winner' : 'Loss');
    final noVotes = r.totalVotes == 0;
    final resultLine = noVotes
        ? 'Draw · nobody voted'
        : winner == null
        ? 'Draw · ${r.percentA}% – ${r.percentB}%'
        : '${nameOrYou(winner == 'A' ? a : bClip)} won · ${winner == 'A' ? r.percentA : r.percentB}% – ${winner == 'A' ? r.percentB : r.percentA}%';

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16, padding.top + 56 + 16, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${battle.game.name.toUpperCase()} · COMPLETED', style: ValorText.overline.copyWith(color: t.accentText)),
          const SizedBox(height: 6),
          Text('${nameOrYou(a)} vs ${nameOrYou(bClip)}', style: ValorText.screenTitle.copyWith(color: t.textPrimary)),
          const SizedBox(height: 6),
          Text('Voting closed ${dateTime(battle.votingEndsAt)} · 24-hour vote', style: ValorText.secondary.copyWith(color: t.textSecondary)),
          const SizedBox(height: 18),
          // Confrontation
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              SignatureSurface(
                radius: 32,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 46),
                  child: Column(
                    children: [
                      SizedBox(
                        height: 236,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Row(
                              children: [
                                Expanded(child: _RecordClip(clip: a, left: true, percent: noVotes ? null : r.percentA, result: winner == null ? 'DRAW' : (winner == 'A' ? 'WON' : 'LOST'))),
                                const SizedBox(width: 12),
                                Expanded(child: _RecordClip(clip: bClip, left: false, percent: noVotes ? null : r.percentB, result: winner == null ? 'DRAW' : (winner == 'B' ? 'WON' : 'LOST'))),
                              ],
                            ),
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(shape: BoxShape.circle, color: t.bg, border: Border.all(color: t.accentStroke, width: 1.2)),
                              alignment: Alignment.center,
                              child: Text('VS', style: ValorText.label.copyWith(color: t.textSecondary)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(child: _Creator(clip: a, won: winner == 'A', role: '${a.isMine ? 'You · ' : ''}${outcome('A')}', label: name(a))),
                          const SizedBox(width: 12),
                          Expanded(child: _Creator(clip: bClip, won: winner == 'B', role: '${bClip.isMine ? 'You · ' : ''}${outcome('B')}', label: name(bClip))),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                bottom: 2,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0x99090811),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 14, offset: Offset(0, 6))],
                  ),
                  foregroundDecoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment(0, -0.5), colors: [Color(0x24FFFFFF), Color(0x00FFFFFF)]),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    VIcon('crown-bold', size: 16, color: t.accentSecondary),
                    const SizedBox(width: 8),
                    Text(noVotes ? 'No votes' : '${r.percentA} – ${r.percentB}', style: ValorText.label.copyWith(color: t.textPrimary)),
                  ]),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(child: Text(noVotes ? nameOrYou(a) : '${nameOrYou(a)} · ${r.percentA}%', maxLines: 1, overflow: TextOverflow.ellipsis, style: ValorText.label.copyWith(color: winner == 'B' ? t.textSecondary : t.textPrimary))),
              Text('FINAL VOTE', style: ValorText.overline.copyWith(color: t.textMuted)),
              Expanded(child: Text(noVotes ? nameOrYou(bClip) : '${r.percentB}% · ${nameOrYou(bClip)}', maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.right, style: ValorText.label.copyWith(color: winner == 'A' ? t.textSecondary : t.textPrimary))),
            ],
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(flex: r.totalVotes == 0 ? 1 : r.percentA.clamp(1, 100), child: Container(height: 8, decoration: BoxDecoration(borderRadius: BorderRadius.circular(4), gradient: winner == 'B' || r.totalVotes == 0 ? null : t.ctaGradient, color: winner == 'B' || r.totalVotes == 0 ? t.borderSubtle : null))),
            const SizedBox(width: 4),
            Expanded(flex: r.totalVotes == 0 ? 1 : r.percentB.clamp(1, 100), child: Container(height: 8, decoration: BoxDecoration(borderRadius: BorderRadius.circular(4), gradient: winner == 'B' ? t.ctaGradient : null, color: winner == 'B' ? null : t.borderSubtle))),
          ]),
          const SizedBox(height: 18),
          ContentCard(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                _Detail(label: 'Result', value: resultLine),
                _Detail(label: 'Game', value: '${battle.game.name} · both clips'),
                _Detail(label: 'Voting', value: '24 hours · closed ${dateTime(battle.votingEndsAt)}'),
                _Detail(label: 'Clips', value: 'Back on both creators’ profiles with this result'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RecordClip extends StatelessWidget {
  const _RecordClip({required this.clip, required this.percent, required this.result, required this.left});

  final BattleClip clip;
  final int? percent;
  final String result;
  final bool left;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final won = result == 'WON';
    final lost = result == 'LOST';
    final radius = left
        ? const BorderRadius.only(topLeft: Radius.circular(28), topRight: Radius.circular(10), bottomRight: Radius.circular(10), bottomLeft: Radius.circular(12))
        : const BorderRadius.only(topLeft: Radius.circular(10), topRight: Radius.circular(28), bottomRight: Radius.circular(12), bottomLeft: Radius.circular(10));
    return GestureDetector(
      onTap: clip.videoUrl == null ? null : () => ClipPlayerScreen.open(context, url: clip.videoUrl!, title: clip.title ?? 'Clip ${clip.side}', poster: clip.thumbnailUrl),
      child: Container(
        foregroundDecoration: won ? BoxDecoration(borderRadius: radius, border: Border.all(color: t.accentSecondary, width: 2)) : null,
        child: ClipRRect(
          borderRadius: radius,
          child: Stack(
            fit: StackFit.expand,
            children: [
              NetImage(clip.thumbnailUrl),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0, 0.3, 0.55, 1],
                    colors: [Color(0x80070611), Color(0x00070611), Color(0x00070611), Color(0xE6070611)],
                  ),
                ),
              ),
              if (lost) const ColoredBox(color: Color(0x66090811)),
              const Center(child: PlayBadge(size: 48)),
              Positioned(left: 10, top: 10, child: ResultBadge(result: result)),
              if (clip.isMine)
                Positioned(
                  right: 10,
                  top: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: const Color(0x99090811), borderRadius: BorderRadius.circular(8)),
                    child: Text('You', style: ValorText.caption.copyWith(color: t.onMedia)),
                  ),
                ),
              if (percent != null)
                Positioned(left: 12, bottom: 14, child: Text('$percent%', style: ValorText.timer.copyWith(color: lost ? t.onMediaSecondary : t.onMedia))),
            ],
          ),
        ),
      ),
    );
  }
}

class _Creator extends StatelessWidget {
  const _Creator({required this.clip, required this.role, required this.label, this.won = false});

  final BattleClip clip;
  final String role;
  final String label;
  final bool won;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final id = clip.player?.id;
    return Row(
      children: [
        ValorAvatar(url: clip.player?.avatarUrl, name: clip.player?.username ?? '?', borderColor: won ? t.accentSecondary : null, borderWidth: won ? 1.5 : 1),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(clip.player?.username ?? 'Player', maxLines: 1, overflow: TextOverflow.ellipsis, style: ValorText.label.copyWith(color: t.textPrimary)),
              Text(role, maxLines: 1, overflow: TextOverflow.ellipsis, style: ValorText.caption.copyWith(color: won ? t.accentText : t.textMuted)),
            ],
          ),
        ),
        if (id != null)
          SizedBox(
            width: 32,
            height: 44,
            child: IconButton(
              padding: EdgeInsets.zero,
              tooltip: 'View profile',
              onPressed: () => GoRouter.of(context).push('/players/$id'),
              icon: VIcon('chevron-right', size: 24, color: t.textSecondary),
            ),
          ),
      ],
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      constraints: const BoxConstraints(minHeight: 60),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: t.borderSubtle))),
      child: Row(
        children: [
          SizedBox(width: 92, child: Text(label, style: ValorText.secondary.copyWith(color: t.textSecondary))),
          const SizedBox(width: 12),
          Expanded(child: Text(value, textAlign: TextAlign.right, style: ValorText.label.copyWith(color: t.textPrimary))),
        ],
      ),
    );
  }
}

/// Action bar under the record: request a rematch, or show where the rematch stands.
class _RematchBar extends ConsumerWidget {
  const _RematchBar({required this.battle});

  final Battle battle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final rm = battle.rematch;
    final me = ref.watch(authProvider).user?.id;
    Widget caption(String text) => Text(text, textAlign: TextAlign.center, style: ValorText.caption.copyWith(color: t.textSecondary));

    if (rm == null) {
      return ActionBar(children: [ValorButton(label: 'Back to Battle History', variant: ValorButtonVariant.secondary, onPressed: () => context.pop())]);
    }
    if (rm.requestId != null) {
      final mine = rm.challengerId == me;
      final (String text, String? cta) = switch (rm.requestStatus) {
        'PENDING' => (mine ? 'Rematch requested · waiting for an answer.' : 'Your opponent wants a rematch.', mine ? 'View request' : 'Answer request'),
        'ACCEPTED' => ('Rematch accepted · the new battle is live.', 'Open rematch battle'),
        'DECLINED' => ('The rematch was declined.', null),
        'EXPIRED' => ('The rematch request expired.', null),
        _ => ('The rematch was cancelled.', null),
      };
      return ActionBar(children: [
        if (cta != null)
          ValorButton(
            label: cta,
            variant: rm.requestStatus == 'ACCEPTED' || !mine ? ValorButtonVariant.primary : ValorButtonVariant.secondary,
            onPressed: () => rm.requestStatus == 'ACCEPTED' && rm.newBattleId != null ? context.push('/battles/${rm.newBattleId}') : context.push('/rematches/${rm.requestId}'),
          ),
        caption(text),
      ]);
    }
    if (rm.canRequest) {
      return ActionBar(children: [
        _RematchButton(onPressed: () => RematchSheet.show(context, battle: battle)),
        if (rm.requestWindowEndsAt != null)
          Countdown(endsAt: rm.requestWindowEndsAt!, onDone: () => ref.invalidate(battleProvider(battle.id)), builder: (_, left) => caption('You can ask for a rematch for ${formatClock(left)} · 1 Challenge Credit')),
      ]);
    }
    final won = battle.results?.winnerSide == battle.mySide;
    return ActionBar(children: [
      _RematchButton(onPressed: null),
      caption(won ? 'Only the player who lost can ask for a rematch.' : 'The time to ask for a rematch has passed.'),
    ]);
  }
}

class _RematchButton extends StatelessWidget {
  const _RematchButton({required this.onPressed});
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final enabled = onPressed != null;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(12),
        child: Ink(
          height: 48,
          decoration: BoxDecoration(
            color: enabled ? t.accentTint : t.disabledSurface.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: enabled ? t.accentStroke : t.borderSubtle),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            VIcon('flash-bold', size: 20, color: enabled ? t.textPrimary : t.disabledText),
            const SizedBox(width: 8),
            Text('Rematch', style: ValorText.label.copyWith(color: enabled ? t.textPrimary : t.disabledText)),
          ]),
        ),
      ),
    );
  }
}

// ───────────── Rematch request sheet (Figma 11a) ─────────────

class RematchSheet extends ConsumerStatefulWidget {
  const RematchSheet({super.key, required this.battle});

  final Battle battle;

  static Future<void> show(BuildContext context, {required Battle battle}) => showValorSheet<void>(context, builder: (_) => RematchSheet(battle: battle));

  @override
  ConsumerState<RematchSheet> createState() => _RematchSheetState();
}

class _RematchSheetState extends ConsumerState<RematchSheet> {
  String? _clipId;
  bool _sending = false;
  String? _error;
  final _key = newIdempotencyKey();

  Future<void> _send() async {
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final data = await ref.read(apiClientProvider).post<Json>('/v1/battles/${widget.battle.id}/rematch', body: {'clipId': _clipId}, headers: {'Idempotency-Key': _key});
      refreshBattleData(ref);
      ref.invalidate(battleProvider(widget.battle.id));
      ref.invalidate(rematchesProvider);
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Rematch requested · your opponent has 24 hours to answer')));
      GoRouter.of(context).push('/rematches/${data['id']}');
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'INSUFFICIENT_CREDITS') {
        Navigator.of(context).pop();
        await NoCreditsSheet.show(context, type: 'CHALLENGE', message: 'A rematch uses 1 Challenge Credit. Nothing was sent or deducted.', note: 'Your free credits refill every day.', returnLabel: 'Back to the record');
        return;
      }
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final b = widget.battle;
    final r = b.results!;
    final me = b.mySide == 'A' ? b.clipA : b.clipB;
    final them = b.mySide == 'A' ? b.clipB : b.clipA;
    final myPct = b.mySide == 'A' ? r.percentA : r.percentB;
    final theirPct = b.mySide == 'A' ? r.percentB : r.percentA;
    final noVotes = r.totalVotes == 0;
    String line(int pct, bool mine) {
      final outcome = r.winnerSide == null ? 'Draw' : ((r.winnerSide == b.mySide) == mine ? 'Win' : 'Loss');
      return noVotes ? 'No votes · $outcome' : '$pct% · $outcome';
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeading(overline: 'Rematch', title: 'Run it back', message: 'Challenge ${them.player?.username ?? 'your opponent'} again with a new clip from ${b.game.name}.'),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: const Color(0x73090811), borderRadius: BorderRadius.circular(24), border: Border.all(color: t.glassStroke)),
          child: Row(
            children: [
              ValorAvatar(url: them.player?.avatarUrl, name: them.player?.username ?? '?'),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(them.player?.username ?? 'Opponent', maxLines: 1, overflow: TextOverflow.ellipsis, style: ValorText.label.copyWith(color: t.textPrimary)),
                  Text(line(theirPct, false), style: ValorText.caption.copyWith(color: t.textSecondary)),
                ]),
              ),
              Column(children: [Text('VS', style: ValorText.label.copyWith(color: t.textPrimary)), Text(b.game.name, style: ValorText.caption.copyWith(color: t.textMuted))]),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('You', style: ValorText.label.copyWith(color: t.textPrimary)),
                  Text(line(myPct, true), style: ValorText.caption.copyWith(color: t.textSecondary)),
                ]),
              ),
              const SizedBox(width: 8),
              ValorAvatar(url: me.player?.avatarUrl, name: me.player?.username ?? '?'),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text('Pick your clip', style: ValorText.label.copyWith(color: t.textPrimary)),
        const SizedBox(height: 8),
        ClipPicker(gameId: b.game.id, exclude: {me.clipId, them.clipId}.whereType<String>().toSet(), selected: _clipId, onSelected: (id) => setState(() => _clipId = id)),
        if (_error != null) ...[const SizedBox(height: 12), ValorBanner(title: 'Couldn’t send the rematch', message: _error)],
        const SizedBox(height: 16),
        ValorButton(label: 'Send rematch · 1 Challenge Credit', loading: _sending, onPressed: _clipId == null ? null : _send),
        const SizedBox(height: 4),
        ValorButton(label: 'Not now', variant: ValorButtonVariant.ghost, onPressed: () => Navigator.of(context).pop()),
      ],
    );
  }
}

/// Horizontal list of my clips from one game that are free to enter a battle.
class ClipPicker extends ConsumerWidget {
  const ClipPicker({super.key, required this.gameId, required this.selected, required this.onSelected, this.exclude = const {}});

  final String gameId;
  final String? selected;
  final ValueChanged<String> onSelected;
  final Set<String> exclude;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final async = ref.watch(myClipsProvider);
    return async.when(
      loading: () => const SizedBox(height: 120, child: PageLoading()),
      error: (e, _) => PageError(error: e, onRetry: () => ref.invalidate(myClipsProvider)),
      data: (clips) {
        final usable = clips.where((c) => c.game.id == gameId && !c.isLive && !exclude.contains(c.id)).toList();
        if (usable.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: const Color(0x73090811), borderRadius: BorderRadius.circular(18), border: Border.all(color: t.glassStroke)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('You have no other clips from this game yet. Publish one as a post first — it only takes a minute.', style: ValorText.secondary.copyWith(color: t.textSecondary)),
                const SizedBox(height: 12),
                ValorButton(label: 'Upload a clip', variant: ValorButtonVariant.secondary, onPressed: () => GoRouter.of(context).push('/upload')),
              ],
            ),
          );
        }
        return SizedBox(
          height: 128,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: usable.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (_, i) {
              final c = usable[i];
              final on = c.id == selected;
              return Semantics(
                selected: on,
                button: true,
                label: c.title,
                child: GestureDetector(
                  onTap: () => onSelected(c.id),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: 150,
                    foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: on ? t.accentSecondary : t.glassStroke, width: on ? 2 : 1)),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Stack(fit: StackFit.expand, children: [
                        NetImage(c.thumbnailUrl),
                        const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0.35, 1], colors: [Color(0x00070611), Color(0xE6070611)]))),
                        Positioned(left: 8, right: 8, bottom: 8, child: Text(c.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: ValorText.caption.copyWith(color: t.onMedia, fontWeight: FontWeight.w600))),
                        if (on) Positioned(right: 8, top: 8, child: Icon(Icons.check_circle_rounded, color: t.accentSecondary)),
                      ]),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
