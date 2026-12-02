import 'dart:ui';

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/vduo_tokens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../ui/vduo_button.dart';
import '../../ui/vduo_chrome.dart';
import '../../ui/vduo_sheets.dart';
import '../../ui/vduo_widgets.dart';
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

  Future<void> _showNoCredits() => NoCreditsSheet.show(
    context,
    type: 'VOTING',
    message: 'Each vote uses 1 Voting Credit. Your vote wasn’t submitted and nothing was deducted.',
    note: 'Voters stay anonymous. The battle keeps running.',
    returnLabel: 'Return to Battle',
  );

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final async = ref.watch(battleProvider(widget.battleId));
    final battle = async.value;

    return Scaffold(
      backgroundColor: t.bg,
      body: Stack(
        children: [
          Positioned(
            left: -140,
            top: 120,
            width: 470,
            height: 460,
            child: SvgPicture.asset('assets/images/ambient-top-left.svg', fit: BoxFit.fill, colorFilter: context.tokens.ambientFilter('ambient-top-left')),
          ),
          Positioned(
            right: -140,
            top: 360,
            width: 380,
            height: 420,
            child: SvgPicture.asset('assets/images/ambient-magenta.svg', fit: BoxFit.fill, colorFilter: context.tokens.ambientFilter('ambient-magenta')),
          ),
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

class _ActiveBody extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final padding = MediaQuery.paddingOf(context);
    final open = battle.votingOpen;
    final cancelled = battle.isCancelled;

    final (String chip, bool live) = cancelled
        ? ('Cancelled', false)
        : !open
        ? ('Results ready', true)
        : battle.isParticipant
        ? ('Your battle · Live', true)
        : ('Voting live', true);

    Widget? banner;
    if (cancelled) {
      banner = const _InfoCard(icon: 'info-circle', title: 'This battle was cancelled', message: 'Votes and battle entries were refunded.');
    } else if (voteFailed) {
      banner = const VduoBanner(title: 'Your vote wasn’t sent', message: 'No Voting Credit used. Check your connection and vote again.');
    } else if (!open) {
      banner = battle.isParticipant
          ? const _InfoCard(tone: _Tone.participant, icon: 'user', title: 'Voting has closed', message: 'Results are ready. Both creators and the final split are revealed on the results screen.')
          : const _InfoCard(icon: 'info-circle', title: 'Voting has closed', message: 'This battle isn’t accepting votes anymore. Results are ready.');
    } else if (battle.isParticipant) {
      banner = _InfoCard(tone: _Tone.participant, icon: 'user', title: 'This is your battle', message: 'Clip ${battle.mySide} is yours — only you see this label. Participants can’t vote.');
    } else if (battle.myVote != null) {
      banner = _InfoCard(
        tone: _Tone.success,
        icon: 'tick-circle-bold',
        title: 'Vote recorded — you chose Clip ${battle.myVote}',
        message: justVoted ? '1 Voting Credit used. Keep watching both clips.' : 'Your vote is in. Keep watching both clips.',
      );
    }

    final List<(String, String)> rules = cancelled
        ? const []
        : !open
        ? (battle.isParticipant
              ? const [('eye-slash', 'Interim results were never shown.'), ('info-circle', 'Both clips return to their profiles with the result.')]
              : const [('eye-slash', 'Voting has ended. Creators and the final split are on the results screen.')])
        : battle.isParticipant
        ? const [('eye-slash', 'Your opponent stays anonymous, and no one sees interim results.'), ('info-circle', 'When voting ends, both clips return to their profiles with the result.')]
        : battle.myVote != null
        ? const [('lock', 'Your vote can’t be changed or withdrawn.'), ('eye-slash', 'Results and creators are revealed when voting closes.')]
        : const [('eye-slash', 'Creators stay anonymous. Counts and percentages stay hidden until voting closes.'), ('info-circle', 'Judge the play, not the player. One final vote per battle.')];
    final canGift = open && !battle.isParticipant && battle.myVote == null && ref.watch(paymentsEnabledProvider);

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
              padding: EdgeInsets.fromLTRB(16, padding.top + 56 + 4, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                VIcon('timer', size: 16, color: t.accentSecondary),
                                const SizedBox(width: 6),
                                Text(open ? 'Voting closes in' : 'Voting closed', style: VduoText.secondary.copyWith(color: t.textSecondary)),
                              ],
                            ),
                            const SizedBox(height: 4),
                            open
                                ? Countdown(
                                    endsAt: battle.votingEndsAt,
                                    onDone: onEnded,
                                    builder: (_, left) => Text(formatClock(left), style: VduoText.timer.copyWith(color: t.textPrimary)),
                                  )
                                : Text(cancelled ? 'Cancelled' : 'Ended', style: VduoText.timer.copyWith(color: t.textPrimary)),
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
                            Text(chip, style: VduoText.label.copyWith(color: t.textPrimary)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (banner != null) ...[const SizedBox(height: 10), banner, const SizedBox(height: 10)] else const SizedBox(height: 6),
                  _Stage(
                    key: const ValueKey('stage'), // keeps the players alive when a banner appears above
                    playing: playing,
                    top: BattleVideoPanel(
                      clip: battle.clipA,
                      radius: topPanelRadius,
                      playing: playing,
                      highlight: battle.myVote == 'A',
                      topLeft: _ClipLabel(side: 'A', anonymous: !battle.clipA.isMine),
                      topRight: _sideTag(battle, 'A') ?? (canGift ? _GiftButton(onTap: () => context.push('/gifts?battle=${battle.id}&side=A')) : null),
                    ),
                    bottom: BattleVideoPanel(
                      clip: battle.clipB,
                      radius: bottomPanelRadius,
                      playing: playing,
                      highlight: battle.myVote == 'B',
                      topLeft: _ClipLabel(side: 'B', anonymous: !battle.clipB.isMine),
                      topRight: _sideTag(battle, 'B') ?? (canGift ? _GiftButton(onTap: () => context.push('/gifts?battle=${battle.id}&side=B')) : null),
                    ),
                  ),
                  if (rules.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    for (var i = 0; i < rules.length; i++) ...[if (i > 0) SizedBox(height: battle.myVote != null ? 12 : 8), _Rule(icon: rules[i].$1, text: rules[i].$2)],
                  ],
                ],
              ),
            ),
          ),
        ),
        if (!open && !cancelled)
          ActionBar(
            children: [VduoButton(label: 'View results', onPressed: onEnded)],
          )
        else
          ActionBar(
            children: [
              VotePair(battle: battle, onVote: onVote, loadingSide: votingSide),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    VIcon(battle.myVote != null || battle.isParticipant ? 'lock' : 'info-circle', size: 16, color: t.textMuted),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(caption, style: VduoText.caption.copyWith(color: t.textSecondary)),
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
    if (battle.myVote == side) return const _Tag(text: 'Your vote', icon: 'tick-circle-bold', success: true);
    if (battle.mySide == side) return const _Tag(text: 'Your clip', icon: 'user');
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
          waist: true,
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
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 2.5, sigmaY: 2.5),
        child: Container(
          padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
          color: const Color(0x99090811),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SideLetter(side),
              const SizedBox(width: 8),
              Text('Clip $side', style: VduoText.label.copyWith(color: t.onMedia)),
              if (anonymous) ...[
                const SizedBox(width: 8),
                Container(width: 1, height: 16, color: t.glassStrokeStrong),
                const SizedBox(width: 8),
                const AnonymousMark(),
                const SizedBox(width: 6),
                Text('Anonymous', style: VduoText.caption.copyWith(color: t.onMediaSecondary)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, this.icon, this.success = false, this.filled = false, this.loss = false});

  final String text;
  final String? icon;
  final bool success;
  final bool filled;
  final bool loss;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[VIcon(icon!, size: 16, color: success ? const Color(0xFF4CC49A) : (filled ? t.onAccent : t.accentSecondary)), const SizedBox(width: 6)],
        Text(text, style: VduoText.label.copyWith(color: filled ? t.onAccent : (loss ? t.textPrimary : t.onMedia))),
      ],
    );
    const pad = EdgeInsets.fromLTRB(8, 5, 10, 5);
    if (filled || loss) {
      return Container(
        padding: pad,
        decoration: BoxDecoration(gradient: filled ? t.ctaGradient : null, color: loss ? t.surfaceRaised : null, borderRadius: BorderRadius.circular(12)),
        child: content,
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 2.5, sigmaY: 2.5),
        child: Container(padding: pad, color: const Color(0x99090811), child: content),
      ),
    );
  }
}

/// Figma in-panel gift button: 44, surfaceRaised, borderSubtle, radius 12, gift 24.
class _GiftButton extends StatelessWidget {
  const _GiftButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      color: t.surfaceRaised,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: t.borderSubtle),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(child: VIcon('gift', size: 24, color: t.textPrimary)),
        ),
      ),
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule({required this.icon, required this.text});

  final String icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          VIcon(icon, size: 20, color: icon == 'info-circle' ? t.accentSecondary : t.textMuted),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: VduoText.secondary.copyWith(color: t.textSecondary)),
          ),
        ],
      ),
    );
  }
}

enum _Tone { info, success, participant }

/// Figma status banner: success (green), participant (tint + user), info/closed (neutral).
class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.icon, required this.title, required this.message, this.tone = _Tone.info});

  final String icon;
  final String title;
  final String message;
  final _Tone tone;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    const green = Color(0xFF4CC49A);
    final (Color bg, Color border, Color iconColor) = switch (tone) {
      _Tone.success => (t.surfaceRaised, green.withValues(alpha: 0.4), green),
      _Tone.participant => (t.accentTint, t.accentStroke, t.accentSecondary),
      _Tone.info => (t.surfaceRaised, t.borderSubtle, t.textSecondary),
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border),
        ),
        child: Row(
          children: [
            VIcon(icon, size: 22, color: iconColor),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: VduoText.label.copyWith(color: t.textPrimary)),
                  Text(message, style: VduoText.caption.copyWith(color: t.textSecondary)),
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
                    border: Border.all(color: const Color(0x40F7F3FF), width: 1.5),
                    boxShadow: [BoxShadow(color: t.accent.withValues(alpha: 0.45), blurRadius: 16, offset: const Offset(0, 8))],
                  ),
                  child: Center(child: VIcon(winner == null ? 'people-bold' : 'crown-bold', size: 32, color: t.onAccent)),
                ),
                const SizedBox(height: 18),
                Text('VOTING CLOSED · ${battle.game.name.toUpperCase()}', style: VduoText.overline.copyWith(color: t.accentText)),
                const SizedBox(height: 10),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: VduoText.hero.copyWith(color: t.onMedia),
                ),
                const SizedBox(height: 10),
                Text(
                  line,
                  textAlign: TextAlign.center,
                  style: VduoText.body.copyWith(color: t.onMediaSecondary),
                ),
                const SizedBox(height: 18),
                // Final vote split
                ClipRRect(
                  borderRadius: ContentCard.corners(Corner.bottomLeft),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      decoration: BoxDecoration(
                        color: t.glassBar,
                        borderRadius: ContentCard.corners(Corner.bottomLeft),
                        border: Border.all(color: t.glassStroke),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text('Clip A · ${outcome('A')}', style: VduoText.label.copyWith(color: winner == 'B' ? t.textSecondary : t.textPrimary)),
                              ),
                              Text('FINAL VOTE', style: VduoText.overline.copyWith(color: t.textMuted)),
                              Expanded(
                                child: Text(
                                  'Clip B · ${outcome('B')}',
                                  textAlign: TextAlign.right,
                                  style: VduoText.label.copyWith(color: winner == 'A' ? t.textSecondary : t.textPrimary),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          _SplitBar(percentA: r.percentA, percentB: r.percentB, winner: winner, empty: r.totalVotes == 0),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: Text('${r.percentA}%', style: VduoText.sectionTitle.copyWith(color: winner == 'B' ? t.textSecondary : t.textPrimary)),
                              ),
                              Expanded(
                                child: Text(
                                  '${r.percentB}%',
                                  textAlign: TextAlign.right,
                                  style: VduoText.sectionTitle.copyWith(color: winner == 'A' ? t.textSecondary : t.textPrimary),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                _Stage(
                  playing: playing,
                  top: _resultPanel(context, battle.clipA, topPanelRadius, r.percentA, winner),
                  bottom: _resultPanel(context, battle.clipB, bottomPanelRadius, r.percentB, winner),
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(color: t.accentTint, borderRadius: BorderRadius.circular(16)),
                  child: Row(
                    children: [
                      VIcon('profile-circle', size: 20, color: t.accentSecondary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text('Both clips are back on their creators’ profiles, showing this result.', style: VduoText.secondary.copyWith(color: t.textSecondary)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        ActionBar(
          children: [
            if (battle.isParticipant)
              VduoButton(label: 'View battle record', onPressed: () => context.push('/battles/${battle.id}/record'))
            else
              VduoButton(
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
      topRight: winner == null ? const _Tag(text: 'Draw') : (won ? const _Tag(text: 'Winner', icon: 'crown-bold', filled: true) : const _Tag(text: 'Loss', loss: true)),
      bottomInfo: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          VduoAvatar(url: clip.player?.avatarUrl, name: clip.player?.username ?? '?', size: 32),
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
                  style: VduoText.label.copyWith(color: t.onMedia),
                ),
                Text(clip.isMine ? 'Creator · You' : 'Creator', style: VduoText.caption.copyWith(color: t.onMediaSecondary)),
              ],
            ),
          ),
          Text('$percent%', style: VduoText.timer.copyWith(color: lost ? t.onMediaSecondary : t.onMedia)),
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
        height: 10,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(5),
          gradient: strong ? t.ctaGradient : null,
          color: strong ? null : t.surfaceRaised,
          border: strong ? null : Border.all(color: t.borderSubtle),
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
