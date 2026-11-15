import 'dart:async';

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
import '../battles/battle_widgets.dart';

/// Figma 06 (Finding your opponent) → 06a (Opponent found), plus expired / cancelled states.
/// Polls the entry every few seconds; matchmaking runs on the server.
class EntryScreen extends ConsumerStatefulWidget {
  const EntryScreen({super.key, required this.entryId});

  final String entryId;

  @override
  ConsumerState<EntryScreen> createState() => _EntryScreenState();
}

class _EntryScreenState extends ConsumerState<EntryScreen> {
  Timer? _poll;
  bool _cancelling = false;

  @override
  void initState() {
    super.initState();
    _poll = Timer.periodic(const Duration(seconds: 4), (_) {
      final entry = ref.read(entryProvider(widget.entryId)).value;
      if (entry == null || entry.waiting) ref.invalidate(entryProvider(widget.entryId));
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _cancelEntry() async {
    final ok = await showValorSheet<bool>(
      context,
      builder: (sheet) => Column(
        children: [
          const SheetHeading(overline: 'Battle entry', title: 'Stop looking for an opponent?', message: 'Your clip goes back to your gallery and your Challenge Credit is refunded.'),
          const SizedBox(height: 20),
          ValorButton(label: 'Cancel entry', onPressed: () => Navigator.of(sheet).pop(true)),
          const SizedBox(height: 4),
          ValorButton(label: 'Keep searching', variant: ValorButtonVariant.ghost, onPressed: () => Navigator.of(sheet).pop(false)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _cancelling = true);
    try {
      await ref.read(apiClientProvider).delete<Json>('/v1/battles/entries/${widget.entryId}');
      refreshBattleData(ref);
      ref.invalidate(entryProvider(widget.entryId));
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Entry cancelled · 1 Challenge Credit refunded')));
    } on ApiException catch (e) {
      ref.invalidate(entryProvider(widget.entryId)); // it may have matched meanwhile
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.code == 'ENTRY_NOT_WAITING' ? 'Too late — an opponent was already found.' : e.message)));
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  void _home() {
    ref.read(shellTabProvider.notifier).go(0);
    context.go('/');
  }

  void _gallery() {
    ref.read(shellTabProvider.notifier).go(4);
    context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final padding = MediaQuery.paddingOf(context);
    final async = ref.watch(entryProvider(widget.entryId));
    final entry = async.value;
    final clips = ref.watch(myClipsProvider).value ?? const <FeedClip>[];
    final clip = entry == null ? null : clips.where((c) => c.id == entry.clipId).firstOrNull;
    // 06c: entered from My Gallery ("Move to Battle") → the secondary action returns there.
    final fromGallery = GoRouterState.of(context).uri.queryParameters['from'] == 'gallery';

    final (String chip, Color? chipColor, bool pulse, String title, String body) = switch (entry?.status) {
      'MATCHED' => ('Match found', null, false, 'Opponent found', 'A compatible clip is ready. Your battle goes live for an anonymous vote.'),
      'EXPIRED' => ('No match', t.goldText, false, 'No opponent this time', 'Nobody with the same criteria entered in time. Your Challenge Credit was refunded and the clip is back in your gallery.'),
      'CANCELLED' => ('Cancelled', t.textMuted, false, 'Entry cancelled', 'Your Challenge Credit was refunded and the clip is back in your gallery.'),
      _ => ('Searching', null, true, 'Finding your opponent', 'We’re looking for a clip from the same game that fits your criteria.'),
    };

    return Scaffold(
      backgroundColor: t.bg,
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned(left: -120, top: 160, width: 460, height: 420, child: SvgPicture.asset('assets/images/ambient-top-left.svg', fit: BoxFit.fill, colorFilter: t.ambientFilter('ambient-top-left'))),
                Positioned(left: 160, top: 380, width: 360, height: 320, child: SvgPicture.asset('assets/images/ambient-top-right.svg', fit: BoxFit.fill, colorFilter: t.ambientFilter('ambient-top-right'))),
                Positioned.fill(
                  child: entry == null
                      ? (async.hasError ? Center(child: PageError(error: async.error!, onRetry: () => ref.invalidate(entryProvider(widget.entryId)))) : const PageLoading())
                      : SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(16, padding.top + 56 + 24, 16, 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _StatusChip(text: chip, color: chipColor, pulse: pulse),
                              const SizedBox(height: 12),
                              Text(title, style: ValorText.screenTitle.copyWith(color: t.textPrimary)),
                              const SizedBox(height: 12),
                              Text(body, style: ValorText.body.copyWith(color: t.textSecondary)),
                              const SizedBox(height: 24),
                              _MatchCard(entry: entry, clip: clip),
                              const SizedBox(height: 24),
                              Text(entry.status == 'MATCHED' ? 'MATCHED ON' : 'YOUR CRITERIA', style: ValorText.overline.copyWith(color: t.textMuted)),
                              const SizedBox(height: 10),
                              Wrap(spacing: 8, runSpacing: 8, children: [InfoPill(entry.game.name), InfoPill('Weapon class · ${entry.weaponClass}'), InfoPill('Rank · ${entry.rank}')]),
                              if (entry.waiting) ...[
                                const SizedBox(height: 24),
                                _HowMatching(game: entry.game.name),
                              ] else if (entry.status == 'MATCHED') ...[
                                // Figma 06a "What happens next".
                                const SizedBox(height: 24),
                                _HowMatching(game: entry.game.name, matched: true),
                              ],
                            ],
                          ),
                        ),
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: FlowTopBar(filled: true, title: 'Battle entry', closeIcon: true, onBack: () => context.canPop() ? context.pop() : _home()),
                ),
              ],
            ),
          ),
          if (entry != null)
            ActionBar(children: [
              if (entry.status == 'MATCHED' && entry.battleId != null)
                ValorButton(label: 'View Battle', onPressed: () => context.pushReplacement('/battles/${entry.battleId}'))
              else if (entry.waiting) ...[
                ValorButton(label: fromGallery ? 'View my gallery' : 'Back to Home', variant: ValorButtonVariant.secondary, onPressed: fromGallery ? _gallery : _home),
                ValorButton(label: 'Cancel entry', variant: ValorButtonVariant.ghost, loading: _cancelling, foreground: ValorTokens.error, onPressed: _cancelEntry),
              ] else
                ValorButton(label: 'Back to Home', onPressed: _home),
            ]),
        ],
      ),
    );
  }
}

/// "Your clip" vs the searching / anonymous opponent tile on the Signature surface.
class _MatchCard extends StatelessWidget {
  const _MatchCard({required this.entry, required this.clip});

  final BattleEntry entry;
  final FeedClip? clip;

  /// Figma "Your clip" tile scrim: starts at 45%.
  static const _scrim = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0.45, 1], colors: [Color(0x00070611), Color(0xD9070611)]);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final matched = entry.status == 'MATCHED';
    return Stack(
      clipBehavior: Clip.none,
      children: [
        SignatureSurface(
          notch: const Size(132, 56),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('BLIND 1V1', style: ValorText.overline.copyWith(color: t.textPrimary)),
                      const SizedBox(height: 2),
                      Text(matched ? 'Match ready' : (entry.waiting ? 'Waiting for a match' : 'Not matched'), style: ValorText.cardTitle.copyWith(color: t.textPrimary)),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 190,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: leftClipRadius,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  NetImage(clip?.thumbnailUrl),
                                  const DecoratedBox(decoration: BoxDecoration(gradient: _scrim)),
                                  Positioned(left: 12, bottom: 12, child: Text('Your clip', style: ValorText.cardTitle.copyWith(color: t.onMedia))),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: CustomPaint(
                              painter: _DashedBorder(color: t.accentStroke, radius: rightClipRadius),
                              child: Container(
                                decoration: BoxDecoration(color: t.accentTint, borderRadius: rightClipRadius),
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (matched)
                                      const AnonymousMark(size: 36)
                                    else if (entry.waiting)
                                      _Loop(
                                        duration: const Duration(milliseconds: 2400),
                                        builder: (a) => RotationTransition(turns: a, child: VIcon('radar-2', size: 36, color: t.accentSecondary)),
                                      )
                                    else
                                      VIcon('timer', size: 32, color: t.textMuted),
                                    const SizedBox(height: 8),
                                    Text(matched ? 'Opponent clip' : (entry.waiting ? 'Searching…' : 'No opponent'), style: ValorText.label.copyWith(color: t.textPrimary)),
                                    const SizedBox(height: 8),
                                    Text('Opponent stays anonymous', textAlign: TextAlign.center, style: ValorText.caption.copyWith(color: t.textSecondary)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const VsMedallion(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          top: 11,
          right: 10,
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 7, 12, 7),
            decoration: BoxDecoration(
              color: const Color(0x99090811),
              borderRadius: BorderRadius.circular(14),
              boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 14, offset: Offset(0, 6))],
            ),
            // "FX/Float — Chip" inner highlight (0,1 #FFFFFF24).
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment(0, -0.6), colors: [Color(0x24FFFFFF), Color(0x00FFFFFF)]),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [VIcon('game', size: 16, color: t.textPrimary), const SizedBox(width: 6), Text(entry.game.name, style: ValorText.label.copyWith(color: t.textPrimary))]),
          ),
        ),
      ],
    );
  }
}

/// Figma "How matching works" (06 / 06c): a 4-step vertical stepper on a content card.
class _HowMatching extends StatelessWidget {
  const _HowMatching({required this.game, this.matched = false});

  final String game;

  /// 06a (opponent found): "What happens next" instead of "How matching works".
  final bool matched;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final steps = matched
        ? [
            ('Match found', 'Your clip is paired with a $game clip of the same weapon class and rank tier.'),
            ('Anonymous vote', 'Voters see Clip A and Clip B only — no names, photos or stats.'),
            ('Watch, don’t vote', 'You can follow your battle, but you can’t vote in it.'),
            ('Names revealed at the end', 'Both creators and the final split appear when voting closes.'),
          ]
        : [
            ('Searching now', 'Looking for a $game clip that fits your criteria.'),
            ('Range may widen', 'If it takes a while, the rank range can widen. Game requirements stay the same.'),
            ('Battle starts automatically', 'When a match is found, an anonymous 24-hour vote begins.'),
            ('Back to your profile', 'When voting ends, your clip returns to your profile with the result.'),
          ];
    Widget node(int i) => Container(
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: i == 0
              ? BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [t.ctaStart, t.ctaMid, t.ctaEnd]))
              : BoxDecoration(shape: BoxShape.circle, color: t.bg, border: Border.all(color: t.borderControl, width: 1.2)),
          child: Text('${i + 1}', style: ValorText.caption.copyWith(color: i == 0 ? t.onAccent : t.textSecondary)),
        );
    return ContentCard(
      anchor: Corner.bottomLeft,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(matched ? 'What happens next' : 'How matching works', style: ValorText.cardTitle.copyWith(color: t.textPrimary)),
          const SizedBox(height: 18),
          for (var i = 0; i < steps.length; i++)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 26,
                    child: Column(
                      children: [
                        node(i),
                        // Connector to the next node (1.5 wide, border-subtle).
                        if (i < steps.length - 1) Expanded(child: Container(width: 1.5, color: t.borderSubtle)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(top: 3, bottom: i < steps.length - 1 ? 18 : 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(steps[i].$1, style: ValorText.label.copyWith(color: i == 0 ? t.textPrimary : t.textSecondary)),
                          const SizedBox(height: 2),
                          Text(steps[i].$2, style: ValorText.caption.copyWith(color: t.textMuted)),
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

/// Figma status chip: accent-tint fill + accent-stroke border with the live-dot glyph (pulsing while
/// searching). Final states (no match / cancelled) keep their own tone and a plain dot.
class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.text, this.color, this.pulse = false});

  final String text;
  final Color? color;
  final bool pulse;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = color;
    const dot = VIcon('live-dot', size: 14);
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
      decoration: BoxDecoration(
        color: c == null ? t.accentTint : c.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c == null ? t.accentStroke : c.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (c != null)
            Container(width: 8, height: 8, decoration: BoxDecoration(color: c, shape: BoxShape.circle))
          else if (pulse)
            _Loop(
              duration: const Duration(milliseconds: 1100),
              reverse: true,
              builder: (a) => FadeTransition(opacity: Tween(begin: 0.35, end: 1.0).animate(a), child: dot),
            )
          else
            dot,
          const SizedBox(width: 8),
          Text(text, style: ValorText.label.copyWith(color: t.textPrimary)),
        ],
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  _DashedBorder({required this.color, required this.radius});
  final Color color;
  final BorderRadius radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(radius.toRRect(Offset.zero & size).deflate(0.6));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 10) {
        canvas.drawPath(m.extractPath(d, d + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.color != color;
}

/// A repeating animation driver (radar sweep, live-dot pulse).
class _Loop extends StatefulWidget {
  const _Loop({required this.duration, required this.builder, this.reverse = false});

  final Duration duration;
  final bool reverse;
  final Widget Function(Animation<double> animation) builder;

  @override
  State<_Loop> createState() => _LoopState();
}

class _LoopState extends State<_Loop> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration)..repeat(reverse: widget.reverse);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_c);
}
