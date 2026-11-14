import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/valor_tokens.dart';
import '../../data/models.dart';
import '../../ui/valor_widgets.dart';

const _l = Radius.circular(28); // radius/content-l (outer corners)
const _seam = Radius.circular(10); // radius/seam (shared edge)

/// Mirrored corner shapes: A and B share a seam so neither side is favoured.
const leftClipRadius = BorderRadius.only(topLeft: _l, bottomLeft: _l, topRight: _seam, bottomRight: _seam);
const rightClipRadius = BorderRadius.only(topRight: _l, bottomRight: _l, topLeft: _seam, bottomLeft: _seam);
const topPanelRadius = BorderRadius.only(topLeft: _l, topRight: _l, bottomLeft: _seam, bottomRight: _seam);
const bottomPanelRadius = BorderRadius.only(bottomLeft: _l, bottomRight: _l, topLeft: _seam, topRight: _seam);
const _voteLeftRadius = BorderRadius.only(bottomLeft: _l, topLeft: _seam, topRight: _seam, bottomRight: _seam);
const _voteRightRadius = BorderRadius.only(bottomRight: _l, topLeft: _seam, topRight: _seam, bottomLeft: _seam);

const mediaScrim = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0.35, 1], colors: [Color(0x00070611), Color(0xD9070611)]);

/// "A" / "B" letter in a gradient circle.
class SideLetter extends StatelessWidget {
  const SideLetter(this.side, {super.key, this.size = 24});

  final String side;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [t.ctaStart, t.ctaMid, t.ctaEnd]),
      ),
      alignment: Alignment.center,
      child: Text(side, style: (size < 24 ? ValorText.caption : ValorText.label).copyWith(color: t.onAccent, height: 1)),
    );
  }
}

/// Dashed "?" mark: the creator is hidden while voting is open.
class AnonymousMark extends StatelessWidget {
  const AnonymousMark({super.key, this.size = 24});

  final double size;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return CustomPaint(
      painter: _DashedCircle(t.textMuted),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: t.glassFill),
        alignment: Alignment.center,
        child: Text('?', style: (size < 24 ? ValorText.caption.copyWith(fontWeight: FontWeight.w600) : ValorText.label).copyWith(color: t.onMedia, height: 1)),
      ),
    );
  }
}

class _DashedCircle extends CustomPainter {
  _DashedCircle(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final rect = Offset.zero & size;
    const dashes = 14;
    const sweep = 6.283185307 / dashes;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(rect.deflate(0.5), i * sweep, sweep * 0.55, false, paint);
    }
  }

  @override
  bool shouldRepaint(_DashedCircle old) => old.color != color;
}

/// A still clip tile (thumbnail + scrim + play) used in cards. Not playable in place.
class ClipTile extends StatelessWidget {
  const ClipTile({super.key, required this.clip, required this.radius, this.label, this.playSize = 44, this.scrim});

  /// Overrides the default media scrim (e.g. Arena's featured split).
  final Gradient? scrim;
  final BattleClip clip;
  final BorderRadius radius;
  final String? label;
  final double playSize;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ClipRRect(
      borderRadius: radius,
      child: Stack(
        fit: StackFit.expand,
        children: [
          NetImage(clip.thumbnailUrl),
          DecoratedBox(decoration: BoxDecoration(gradient: scrim ?? mediaScrim)),
          if (playSize > 0) Center(child: PlayBadge(size: playSize)),
          if (label != null)
            Positioned(
              left: 12,
              bottom: 10,
              child: Text(label!, style: ValorText.cardTitle.copyWith(color: t.onMedia)),
            ),
        ],
      ),
    );
  }
}

enum VoteVisual { eligible, chosen, disabled }

/// Figma "Battle Vote Bar" pair: the same mirrored A | B buttons in every state.
class VotePair extends StatelessWidget {
  const VotePair({super.key, required this.battle, this.onVote, this.loadingSide});

  final Battle battle;

  /// Null = display only (e.g. the Home card opens the battle instead).
  final ValueChanged<String>? onVote;
  final String? loadingSide;

  @override
  Widget build(BuildContext context) {
    VoteVisual visual(String side) {
      if (battle.myVote == side) return VoteVisual.chosen;
      if (battle.myVote != null || battle.isParticipant || !battle.votingOpen) return VoteVisual.disabled;
      return VoteVisual.eligible;
    }

    Widget button(String side) => Expanded(
      child: _VoteButton(
        side: side,
        visual: visual(side),
        loading: loadingSide == side,
        radius: side == 'A' ? _voteLeftRadius : _voteRightRadius,
        onTap: onVote == null || loadingSide != null ? null : () => onVote!(side),
      ),
    );

    return Row(children: [button('A'), const SizedBox(width: 10), button('B')]);
  }
}

class _VoteButton extends StatelessWidget {
  const _VoteButton({required this.side, required this.visual, required this.radius, this.onTap, this.loading = false});

  final String side;
  final VoteVisual visual;
  final BorderRadius radius;
  final VoidCallback? onTap;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final chosen = visual == VoteVisual.chosen;
    final disabled = visual == VoteVisual.disabled;
    final label = chosen ? 'Voted · Clip $side' : 'Vote Clip $side';
    return Opacity(
      opacity: disabled ? 0.38 : 1,
      child: Semantics(
        button: true,
        enabled: visual == VoteVisual.eligible,
        label: label,
        excludeSemantics: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: visual == VoteVisual.eligible ? onTap : null,
            borderRadius: radius,
            child: Ink(
              height: 48,
              decoration: BoxDecoration(
                color: chosen ? t.surfaceRaised : t.accentTint,
                borderRadius: radius,
                border: Border.all(color: chosen ? const Color(0x664CC49A) : t.accentStroke),
              ),
              child: Center(
                child: loading
                    ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: t.textPrimary))
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (chosen) ...[const VIcon('tick-circle-bold', size: 20, color: Color(0xFF4CC49A)), const SizedBox(width: 8)],
                          Text(label, style: ValorText.label.copyWith(color: t.textPrimary)),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pill with the time left ("17:42:09").
class CountdownPill extends StatelessWidget {
  const CountdownPill({super.key, required this.endsAt, this.onDone});

  final DateTime endsAt;
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
      decoration: BoxDecoration(
        color: const Color(0x99090811),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: t.borderSubtle),
        boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 14, offset: Offset(0, 6))],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment(0, -0.6), colors: [Color(0x24FFFFFF), Color(0x00FFFFFF)]),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          VIcon('timer-bold', size: 16, color: t.accentSecondary),
          const SizedBox(width: 6),
          Countdown(
            endsAt: endsAt,
            onDone: onDone,
            builder: (_, left) => Text(
              formatClock(left),
              style: ValorText.label.copyWith(color: t.onMedia, fontFeatures: const [FontFeature.tabularFigures()]),
            ),
          ),
        ],
      ),
    );
  }
}

/// Figma "Battle VS Card" (signature tier) — the featured battle on Home.
/// Anonymous: no names, avatars, counts, percentages or leader.
class BattleVsCard extends StatelessWidget {
  const BattleVsCard({super.key, required this.battle, required this.onOpen, this.onExpired});

  final Battle battle;
  final VoidCallback onOpen;
  final VoidCallback? onExpired;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Stack plate: implies more battles underneath.
        Positioned(
          left: 24,
          right: 24,
          bottom: -12,
          height: 40,
          child: DecoratedBox(
            decoration: BoxDecoration(color: t.surfaceAccent.withValues(alpha: 0.75), borderRadius: BorderRadius.circular(28)),
          ),
        ),
        GestureDetector(
          onTap: onOpen,
          child: SignatureSurface(
            notch: const Size(141, 67),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 42,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 141),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(battle.isParticipant ? 'YOUR BATTLE' : 'ANONYMOUS BATTLE', style: ValorText.overline.copyWith(color: t.textPrimary)),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              battle.isParticipant ? 'Voting is live' : (battle.myVote != null ? 'Your vote is in' : 'Choose the better clip'),
                              maxLines: 1,
                              style: ValorText.cardTitle.copyWith(color: t.textPrimary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 200,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: ClipTile(clip: battle.clipA, radius: leftClipRadius, label: 'Clip A'),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ClipTile(clip: battle.clipB, radius: rightClipRadius, label: 'Clip B'),
                            ),
                          ],
                        ),
                        const VsMedallion(),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      VIcon('eye-slash', size: 16, color: t.textMuted),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${battle.game.name} · Identities and votes hidden until close',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: ValorText.caption.copyWith(color: t.textSecondary),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // Votes are cast on the battle screen, after watching both clips.
                  VotePair(battle: battle, onVote: (_) => onOpen()),
                ],
              ),
            ),
          ),
        ),
        // The countdown floats in the carved socket.
        Positioned(
          top: 14,
          right: 12,
          child: CountdownPill(endsAt: battle.votingEndsAt, onDone: onExpired),
        ),
      ],
    );
  }
}

/// Row in the "Active battles" list of the Arena.
class BattleListTile extends StatelessWidget {
  const BattleListTile({super.key, required this.battle, required this.onTap, this.onExpired});

  final Battle battle;
  final VoidCallback onTap;
  final VoidCallback? onExpired;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final note = battle.isParticipant
        ? 'Your battle'
        : battle.myVote != null
        ? 'You voted · Clip ${battle.myVote}'
        : 'Anonymous · 2 clips';
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(28),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.only(topLeft: _l, topRight: _l, bottomRight: _l, bottomLeft: Radius.circular(12)),
            color: t.surface,
            boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 14, offset: Offset(0, 12))],
          ),
          height: 96,
          padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
          child: Row(
            children: [
              SizedBox(
                width: 124,
                height: 84,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: ClipTile(
                            clip: battle.clipA,
                            playSize: 0,
                            radius: const BorderRadius.horizontal(left: Radius.circular(20), right: Radius.circular(6)),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: ClipTile(
                            clip: battle.clipB,
                            playSize: 0,
                            radius: const BorderRadius.horizontal(left: Radius.circular(6), right: Radius.circular(20)),
                          ),
                        ),
                      ],
                    ),
                    VsMedallion(size: 28, border: 2.5, borderColor: t.surface, small: true),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      battle.game.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ValorText.cardTitle.copyWith(color: t.textPrimary),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        VIcon('timer', size: 14, color: t.accentSecondary),
                        const SizedBox(width: 6),
                        Countdown(
                          endsAt: battle.votingEndsAt,
                          onDone: onExpired,
                          builder: (_, left) => Text(
                            '${formatClock(left)} left',
                            style: ValorText.caption.copyWith(color: t.textSecondary, fontFeatures: const [FontFeature.tabularFigures()]),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(note, style: ValorText.caption.copyWith(color: battle.myVote != null ? t.successText : t.textMuted)),
                  ],
                ),
              ),
              SizedBox(
                width: 44,
                height: 44,
                child: Center(child: VIcon('chevron-right', size: 20, color: t.textMuted)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
