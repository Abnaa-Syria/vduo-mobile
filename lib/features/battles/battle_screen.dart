import 'dart:math';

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
import '../../ui/valor_widgets.dart';
import '../auth/auth_controller.dart';
import 'battle_widgets.dart';
import 'video_panel.dart';

String _newKey() {
  final r = Random.secure();
  return List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
}

/// Figma 08 (Active Battle and its states 08a–08g) and 09 (Results).
class BattleScreen extends ConsumerStatefulWidget {
  const BattleScreen({super.key, required this.battleId});

  final String battleId;

  @override
  ConsumerState<BattleScreen> createState() => _BattleScreenState();
}

class _BattleScreenState extends ConsumerState<BattleScreen> {
  final _playing = ValueNotifier<String?>(null);
  String? _votingSide;
  String? _voteKey; // same key when retrying the same vote, so it can never count twice
  String? _voteKeySide;
  bool _justVoted = false;
  bool _voteFailed = false;

  @override
  void dispose() {
    _playing.dispose();
    super.dispose();
  }

  void _reload() => ref.invalidate(battleProvider(widget.battleId));

  Future<void> _vote(Battle battle, String side) async {
    if (_votingSide != null) return;
    if (_voteKeySide != side) {
      _voteKey = _newKey();
      _voteKeySide = side;
    }
    setState(() {
      _votingSide = side;
      _voteFailed = false;
    });
    try {
      await ref.read(apiClientProvider).post<Json>('/v1/battles/${battle.id}/votes', body: {'side': side}, headers: {'Idempotency-Key': _voteKey!});
      _justVoted = true;
      _reload();
      refreshBattleData(ref);
    } on ApiException catch (e) {
      if (!mounted) return;
      switch (e.code) {
        case 'INSUFFICIENT_CREDITS':
          ref.invalidate(walletProvider);
          await _showNoCredits();
        case 'ALREADY_VOTED' || 'VOTING_CLOSED' || 'OWN_BATTLE' || 'NOT_FOUND':
          _reload();
          refreshBattleData(ref);
        default:
          setState(() => _voteFailed = true);
      }
    } finally {
      if (mounted) setState(() => _votingSide = null);
    }
  }

  Future<void> _showNoCredits() {
    return showModalBottomSheet<void>(context: context, backgroundColor: Colors.transparent, barrierColor: const Color(0xB3090811), isScrollControlled: true, builder: (_) => const _NoCreditsSheet());
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final async = ref.watch(battleProvider(widget.battleId));
    final battle = async.value;

    return Scaffold(
      backgroundColor: t.bg,
      body: Stack(
        children: [
          Positioned(left: -140, top: 120, width: 470, height: 460, child: SvgPicture.asset('assets/images/ambient-top-left.svg', fit: BoxFit.fill)),
          Positioned(right: -140, top: 360, width: 380, height: 420, child: SvgPicture.asset('assets/images/ambient-magenta.svg', fit: BoxFit.fill)),
          Positioned.fill(
            child: battle == null
                ? (async.hasError ? _LoadError(error: async.error!, onRetry: _reload) : Center(child: CircularProgressIndicator(color: t.accentSecondary, strokeWidth: 2.5)))
                : battle.isClosed
                ? _ResultsBody(battle: battle, playing: _playing)
                : _ActiveBody(
                    battle: battle,
                    playing: _playing,
                    justVoted: _justVoted,
                    voteFailed: _voteFailed,
                    votingSide: _votingSide,
                    onVote: (side) => _vote(battle, side),
                    onEnded: _reload,
                    onRefresh: () async {
                      await ref.refresh(battleProvider(widget.battleId).future).then((_) {}, onError: (_) {});
                    },
                  ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: FlowTopBar(
              filled: true,
              title: battle == null ? '' : (battle.isClosed ? 'Battle results' : battle.game.name),
              trailing: battle == null ? null : (battle.isClosed ? 'Closed' : (battle.isCancelled ? 'Cancelled' : 'Anonymous 1v1')),
              onBack: () => context.canPop() ? context.pop() : context.go('/'),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final e = ApiException.from(error);
    return Center(
      child: StateMessage(
        icon: e.isNetwork ? Icons.wifi_off_rounded : Icons.error_outline_rounded,
        title: e.isNetwork ? 'No connection' : (e.code == 'NOT_FOUND' ? 'Battle not found' : 'Couldn’t load this battle'),
        message: e.isNetwork ? 'Check your internet and try again.' : (e.code == 'NOT_FOUND' ? 'It may have been removed.' : e.message),
        actionLabel: 'Try again',
        onAction: onRetry,
      ),
    );
  }
}

// ───────────── Active battle ─────────────

class _ActiveBody extends StatelessWidget {
  const _ActiveBody({
    required this.battle,
    required this.playing,
    required this.justVoted,
    required this.voteFailed,
    required this.votingSide,
    required this.onVote,
    required this.onEnded,
    required this.onRefresh,
  });

  final Battle battle;
  final ValueNotifier<String?> playing;
  final bool justVoted;
  final bool voteFailed;
  final String? votingSide;
  final ValueChanged<String> onVote;
  final VoidCallback onEnded;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final padding = MediaQuery.paddingOf(context);
    final open = battle.votingOpen;
    final cancelled = battle.isCancelled;

    final (String chip, bool live) = cancelled
        ? ('Cancelled', false)
        : !open
        ? ('Counting votes', false)
        : battle.isParticipant
        ? ('Your battle · Live', true)
        : ('Voting live', true);

    Widget? banner;
    if (cancelled) {
      banner = const _InfoCard(icon: Icons.block_rounded, title: 'This battle was cancelled', message: 'Votes and battle entries were refunded.');
    } else if (voteFailed) {
      banner = const ValorBanner(title: 'Your vote wasn’t sent', message: 'No Voting Credit used. Check your connection and vote again.');
    } else if (!open) {
      banner = const _InfoCard(icon: Icons.info_outline_rounded, title: 'Voting has closed', message: 'This battle isn’t accepting votes anymore. Results are almost ready.');
    } else if (battle.isParticipant) {
      banner = _InfoCard(icon: Icons.person_outline_rounded, title: 'This is your battle', message: 'Clip ${battle.mySide} is yours — only you see this label. Participants can’t vote.');
    } else if (battle.myVote != null) {
      banner = _InfoCard(
        success: true,
        icon: Icons.check_circle_rounded,
        title: 'Vote recorded — you chose Clip ${battle.myVote}',
        message: justVoted ? '1 Voting Credit used. Keep watching both clips.' : 'Your vote is in. Keep watching both clips.',
      );
    }

    final (IconData ruleIcon, String rule) = battle.myVote != null
        ? (Icons.lock_outline_rounded, 'Your vote can’t be changed or withdrawn.')
        : (Icons.visibility_off_outlined, 'Creators stay anonymous. Counts and percentages stay hidden until voting closes.');

    final caption = cancelled
        ? 'This battle was cancelled.'
        : !open
        ? 'Voting has ended.'
        : battle.isParticipant
        ? 'You can’t vote in your own battle.'
        : battle.myVote != null
        ? 'Your vote is final. Results reveal when voting closes.'
        : '1 Voting Credit per vote · final, can’t be changed.';

    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: onRefresh,
            color: t.accentSecondary,
            backgroundColor: t.surfaceRaised,
            edgeOffset: padding.top + 56,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(16, padding.top + 56 + 8, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                VIcon('timer', size: 16, color: t.accentSecondary),
                                const SizedBox(width: 6),
                                Text(open ? 'Voting closes in' : 'Voting closed', style: ValorText.secondary.copyWith(color: t.textSecondary)),
                              ],
                            ),
                            const SizedBox(height: 4),
                            open
                                ? Countdown(
                                    endsAt: battle.votingEndsAt,
                                    onDone: onEnded,
                                    builder: (_, left) => Text(formatClock(left), style: ValorText.timer.copyWith(color: t.textPrimary)),
                                  )
                                : Text(cancelled ? 'Cancelled' : 'Ended', style: ValorText.timer.copyWith(color: t.textPrimary)),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
                        decoration: BoxDecoration(
                          color: t.accentTint,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: t.accentStroke),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (live) ...[const VIcon('live-dot', size: 12), const SizedBox(width: 8)],
                            Text(chip, style: ValorText.label.copyWith(color: t.textPrimary)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (banner != null) ...[const SizedBox(height: 10), banner],
                  const SizedBox(height: 10),
                  _Stage(
                    key: const ValueKey('stage'), // keeps the players alive when a banner appears above
                    playing: playing,
                    top: BattleVideoPanel(
                      clip: battle.clipA,
                      radius: topPanelRadius,
                      playing: playing,
                      highlight: battle.myVote == 'A',
                      topLeft: _ClipLabel(side: 'A', anonymous: !battle.clipA.isMine),
                      topRight: _sideTag(battle, 'A'),
                    ),
                    bottom: BattleVideoPanel(
                      clip: battle.clipB,
                      radius: bottomPanelRadius,
                      playing: playing,
                      highlight: battle.myVote == 'B',
                      topLeft: _ClipLabel(side: 'B', anonymous: !battle.clipB.isMine),
                      topRight: _sideTag(battle, 'B'),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _Rule(icon: ruleIcon, text: rule),
                  if (battle.myVote == null && !battle.isParticipant && open) ...[
                    const SizedBox(height: 8),
                    const _Rule(icon: Icons.info_outline_rounded, text: 'Judge the play, not the player. One final vote per battle.'),
                  ],
                ],
              ),
            ),
          ),
        ),
        ActionBar(
          children: [
            VotePair(battle: battle, onVote: onVote, loadingSide: votingSide),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(battle.myVote != null ? Icons.lock_outline_rounded : Icons.info_outline_rounded, size: 16, color: battle.myVote != null ? t.successText : t.textSecondary),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(caption, style: ValorText.caption.copyWith(color: t.textSecondary)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget? _sideTag(Battle battle, String side) {
    if (battle.myVote == side) return const _Tag(text: 'Your vote', icon: Icons.check_circle_rounded, success: true);
    if (battle.mySide == side) return const _Tag(text: 'Your clip', icon: Icons.person_outline_rounded);
    return null;
  }
}

/// The two clip panels on the signature surface, with the VS socket on the seam.
class _Stage extends StatelessWidget {
  const _Stage({super.key, required this.top, required this.bottom, required this.playing});

  final Widget top;
  final Widget bottom;
  final ValueNotifier<String?> playing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final panelHeight = (c.maxWidth - 16) * 204 / 342;
        return SignatureSurface(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(height: panelHeight, child: top),
                    const SizedBox(height: 16),
                    SizedBox(height: panelHeight, child: bottom),
                  ],
                ),
                const IgnorePointer(child: VsMedallion(size: 56, border: 4)),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ClipLabel extends StatelessWidget {
  const _ClipLabel({required this.side, this.anonymous = false});

  final String side;
  final bool anonymous;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
      decoration: BoxDecoration(color: const Color(0x99090811), borderRadius: BorderRadius.circular(16)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SideLetter(side),
          const SizedBox(width: 8),
          Text('Clip $side', style: ValorText.label.copyWith(color: t.onMedia)),
          if (anonymous) ...[
            const SizedBox(width: 8),
            Container(width: 1, height: 16, color: t.glassStrokeStrong),
            const SizedBox(width: 8),
            const AnonymousMark(),
            const SizedBox(width: 6),
            Text('Anonymous', style: ValorText.caption.copyWith(color: t.onMediaSecondary)),
          ],
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, this.icon, this.success = false, this.filled = false});

  final String text;
  final IconData? icon;
  final bool success;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
      decoration: BoxDecoration(
        color: filled ? null : const Color(0xB3090811),
        gradient: filled ? t.ctaGradient : null,
        borderRadius: BorderRadius.circular(14),
        boxShadow: filled ? [BoxShadow(color: t.accent.withValues(alpha: 0.6), blurRadius: 14)] : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 16, color: success ? t.successText : t.onMedia), const SizedBox(width: 6)],
          Text(text, style: ValorText.label.copyWith(color: t.onMedia)),
        ],
      ),
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: t.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: ValorText.secondary.copyWith(color: t.textSecondary)),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.icon, required this.title, required this.message, this.success = false});

  final IconData icon;
  final String title;
  final String message;
  final bool success;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: t.surfaceRaised,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: success ? t.successText.withValues(alpha: 0.4) : t.accentStroke),
        ),
        child: Row(
          children: [
            Icon(icon, size: 22, color: success ? t.successText : t.accentSecondary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: ValorText.label.copyWith(color: t.textPrimary)),
                  Text(message, style: ValorText.caption.copyWith(color: t.textSecondary)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────── Results ─────────────

class _ResultsBody extends ConsumerWidget {
  const _ResultsBody({required this.battle, required this.playing});

  final Battle battle;
  final ValueNotifier<String?> playing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final padding = MediaQuery.paddingOf(context);
    final r = battle.results!;
    final winner = r.winnerSide;
    final winnerClip = winner == null ? null : (winner == 'A' ? battle.clipA : battle.clipB);
    final winnerPercent = winner == 'A' ? r.percentA : r.percentB;

    final title = winner == null ? 'It’s a draw' : 'Clip $winner wins';
    final String line;
    if (r.totalVotes == 0) {
      line = 'Nobody voted in this battle, so there is no winner.';
    } else if (winner == null) {
      line = 'Both clips finished level with ${r.votesA} votes each.';
    } else if (battle.mySide != null) {
      line = battle.mySide == winner
          ? 'You take the battle with $winnerPercent% of the final vote.'
          : '${winnerClip?.player?.username ?? 'Your opponent'} takes the battle with $winnerPercent% of the final vote.';
    } else {
      line = '${winnerClip?.player?.username ?? 'Clip $winner'} takes the battle with $winnerPercent% of the final vote.';
    }

    String outcome(String side) => winner == null ? 'Draw' : (winner == side ? 'Win' : 'Loss');

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(16, padding.top + 56 + 20, 16, 24),
            child: Column(
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [t.ctaStart, t.ctaMid, t.ctaEnd]),
                    border: Border.all(color: t.accentSecondary.withValues(alpha: 0.6), width: 1.5),
                    boxShadow: [BoxShadow(color: t.accent.withValues(alpha: 0.55), blurRadius: 30)],
                  ),
                  child: Icon(winner == null ? Icons.handshake_outlined : Icons.emoji_events_rounded, color: t.onAccent, size: 30),
                ),
                const SizedBox(height: 12),
                Text('VOTING CLOSED · ${battle.game.name.toUpperCase()}', style: ValorText.overline.copyWith(color: t.accentText)),
                const SizedBox(height: 8),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: ValorText.hero.copyWith(color: t.textPrimary),
                ),
                const SizedBox(height: 8),
                Text(
                  line,
                  textAlign: TextAlign.center,
                  style: ValorText.body.copyWith(color: t.textSecondary),
                ),
                const SizedBox(height: 16),
                // Final vote split
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: t.surface.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: t.glassStroke),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text('Clip A · ${outcome('A')}', style: ValorText.label.copyWith(color: winner == 'B' ? t.textSecondary : t.textPrimary)),
                          ),
                          Text('FINAL VOTE', style: ValorText.overline.copyWith(color: t.textMuted)),
                          Expanded(
                            child: Text(
                              'Clip B · ${outcome('B')}',
                              textAlign: TextAlign.right,
                              style: ValorText.label.copyWith(color: winner == 'A' ? t.textSecondary : t.textPrimary),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _SplitBar(percentA: r.percentA, percentB: r.percentB, winner: winner, empty: r.totalVotes == 0),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Text('${r.percentA}%', style: ValorText.sectionTitle.copyWith(color: winner == 'B' ? t.textSecondary : t.textPrimary)),
                          ),
                          Text('${formatCount(r.totalVotes)} ${r.totalVotes == 1 ? 'vote' : 'votes'}', style: ValorText.caption.copyWith(color: t.textMuted)),
                          Expanded(
                            child: Text(
                              '${r.percentB}%',
                              textAlign: TextAlign.right,
                              style: ValorText.sectionTitle.copyWith(color: winner == 'A' ? t.textSecondary : t.textPrimary),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (battle.myVote != null) ...[
                  const SizedBox(height: 10),
                  _InfoCard(
                    success: battle.myVote == winner,
                    icon: battle.myVote == winner ? Icons.check_circle_rounded : Icons.how_to_vote_outlined,
                    title: 'You voted Clip ${battle.myVote}',
                    message: winner == null ? 'The community was split.' : (battle.myVote == winner ? 'You backed the winning play.' : 'The community went the other way this time.'),
                  ),
                ],
                const SizedBox(height: 16),
                _Stage(
                  playing: playing,
                  top: _resultPanel(context, battle.clipA, topPanelRadius, r.percentA, winner),
                  bottom: _resultPanel(context, battle.clipB, bottomPanelRadius, r.percentB, winner),
                ),
              ],
            ),
          ),
        ),
        ActionBar(
          children: [
            ValorButton(
              label: 'Back to Battle Arena',
              onPressed: () {
                ref.read(shellTabProvider.notifier).go(1);
                context.go('/');
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _resultPanel(BuildContext context, BattleClip clip, BorderRadius radius, int percent, String? winner) {
    final t = context.tokens;
    final won = winner == clip.side;
    final lost = winner != null && !won;
    return BattleVideoPanel(
      clip: clip,
      radius: radius,
      playing: playing,
      highlight: won,
      dimmed: lost,
      topLeft: _ClipLabel(side: clip.side),
      topRight: winner == null ? const _Tag(text: 'Draw') : (won ? const _Tag(text: 'Winner', icon: Icons.emoji_events_rounded, filled: true) : const _Tag(text: 'Loss')),
      bottomInfo: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          ValorAvatar(url: clip.player?.avatarUrl, name: clip.player?.username ?? '?', size: 34),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  clip.player?.username ?? 'Player',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ValorText.label.copyWith(color: t.onMedia),
                ),
                Text(clip.isMine ? 'Creator · You' : 'Creator', style: ValorText.caption.copyWith(color: t.onMediaSecondary)),
              ],
            ),
          ),
          Text('$percent%', style: ValorText.screenTitle.copyWith(color: t.onMedia)),
        ],
      ),
    );
  }
}

class _SplitBar extends StatelessWidget {
  const _SplitBar({required this.percentA, required this.percentB, required this.winner, required this.empty});

  final int percentA;
  final int percentB;
  final String? winner;
  final bool empty;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    Widget bar(int flex, bool strong) => Expanded(
      flex: flex.clamp(1, 100),
      child: Container(
        height: 8,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(4),
          gradient: strong ? LinearGradient(colors: [t.ctaStart, t.ctaMid]) : null,
          color: strong ? null : t.borderSubtle,
        ),
      ),
    );
    final a = empty ? 50 : percentA, b = empty ? 50 : percentB;
    return Semantics(
      label: 'Clip A $percentA percent, Clip B $percentB percent',
      child: Row(children: [bar(a, !empty && winner != 'B'), const SizedBox(width: 4), bar(b, !empty && winner != 'A')]),
    );
  }
}

// ───────────── No Voting Credits (Figma 08d) ─────────────

class _NoCreditsSheet extends ConsumerWidget {
  const _NoCreditsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final wallet = ref.watch(walletProvider).value?.voting;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Container(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(36)),
        gradient: const LinearGradient(begin: Alignment(-0.6, -1), end: Alignment(0.6, 1), colors: [Color(0xFF341A5C), Color(0xFF1B1433), Color(0xFF14122C)]),
        border: Border(top: BorderSide(color: t.accentStroke)),
      ),
      padding: EdgeInsets.fromLTRB(16, 10, 16, bottom + 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(color: t.glassStrokeStrong, borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(height: 18),
          Text('VOTING CREDITS', style: ValorText.overline.copyWith(color: t.accentText)),
          const SizedBox(height: 8),
          Text('No votes left', style: ValorText.sectionTitle.copyWith(color: t.textPrimary)),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Each vote uses 1 Voting Credit. Your vote wasn’t submitted and nothing was deducted.',
              textAlign: TextAlign.center,
              style: ValorText.body.copyWith(color: t.textSecondary),
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 20, 12),
            decoration: BoxDecoration(
              color: const Color(0x73090811),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: t.glassStroke),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Available Voting Credits', style: ValorText.label.copyWith(color: t.textPrimary)),
                      const SizedBox(height: 2),
                      Text(
                        wallet == null ? '—' : '${wallet.free} of ${wallet.dailyAllowance} free left today · ${wallet.purchased} purchased',
                        style: ValorText.caption.copyWith(color: t.textSecondary),
                      ),
                    ],
                  ),
                ),
                Text('${wallet?.total ?? 0}', style: ValorText.timer.copyWith(color: t.textPrimary)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text('Voters stay anonymous. The battle keeps running.', style: ValorText.caption.copyWith(color: t.textMuted)),
          const SizedBox(height: 14),
          ValorButton(
            label: 'Get Voting Credits',
            onPressed: () {
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('The store comes in a later phase. Free credits reset every day.')));
            },
          ),
          const SizedBox(height: 4),
          ValorButton(label: 'Return to Battle', variant: ValorButtonVariant.ghost, onPressed: () => Navigator.of(context).pop()),
        ],
      ),
    );
  }
}
