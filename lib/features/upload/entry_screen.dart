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

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final padding = MediaQuery.paddingOf(context);
    final async = ref.watch(entryProvider(widget.entryId));
    final entry = async.value;
    final clips = ref.watch(myClipsProvider).value ?? const <FeedClip>[];
    final clip = entry == null ? null : clips.where((c) => c.id == entry.clipId).firstOrNull;

    final (String chip, Color chipColor, bool pulse, String title, String body) = switch (entry?.status) {
      'MATCHED' => ('Match found', t.accentSecondary, false, 'Opponent found', 'A compatible clip is ready. Your battle goes live for an anonymous vote.'),
      'EXPIRED' => ('No match', t.goldText, false, 'No opponent this time', 'Nobody with the same criteria entered in time. Your Challenge Credit was refunded and the clip is back in your gallery.'),
      'CANCELLED' => ('Cancelled', t.textMuted, false, 'Entry cancelled', 'Your Challenge Credit was refunded and the clip is back in your gallery.'),
      _ => ('Searching', t.accentSecondary, true, 'Finding your opponent', 'We’re looking for a clip from the same game that fits your criteria.'),
    };

    return Scaffold(
      backgroundColor: t.bg,
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned(left: -120, top: 200, width: 470, height: 460, child: SvgPicture.asset('assets/images/ambient-top-left.svg', fit: BoxFit.fill, colorFilter: context.tokens.ambientFilter('ambient-top-left'))),
                Positioned.fill(
                  child: entry == null
                      ? (async.hasError ? Center(child: PageError(error: async.error!, onRetry: () => ref.invalidate(entryProvider(widget.entryId)))) : const PageLoading())
                      : SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(16, padding.top + 56 + 20, 16, 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              StatusChip(text: chip, color: chipColor, pulse: pulse),
                              const SizedBox(height: 14),
                              Text(title, style: ValorText.screenTitle.copyWith(color: t.textPrimary)),
                              const SizedBox(height: 8),
                              Text(body, style: ValorText.body.copyWith(color: t.textSecondary)),
                              const SizedBox(height: 24),
                              _MatchCard(entry: entry, clip: clip),
                              const SizedBox(height: 24),
                              Text(entry.status == 'MATCHED' ? 'MATCHED ON' : 'YOUR CRITERIA', style: ValorText.overline.copyWith(color: t.textMuted)),
                              const SizedBox(height: 10),
                              Wrap(spacing: 8, runSpacing: 8, children: [InfoPill(entry.game.name), InfoPill('Weapon class · ${entry.weaponClass}'), InfoPill('Rank · ${entry.rank}')]),
                              if (entry.waiting && entry.expiresAt != null) ...[
                                const SizedBox(height: 20),
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: t.glassStroke)),
                                  child: Row(
                                    children: [
                                      VIcon('timer', size: 20, color: t.accentSecondary),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Countdown(
                                          endsAt: entry.expiresAt!,
                                          onDone: () => ref.invalidate(entryProvider(widget.entryId)),
                                          builder: (_, left) => Text(
                                            'We keep searching for ${formatClock(left)}. If nobody matches, your credit comes back automatically.',
                                            style: ValorText.secondary.copyWith(color: t.textSecondary),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text('You can leave this screen. We’ll notify you when the battle starts.', style: ValorText.caption.copyWith(color: t.textMuted)),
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
                ValorButton(label: 'Back to Home', variant: ValorButtonVariant.secondary, onPressed: _home),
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
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('BLIND 1V1', style: ValorText.overline.copyWith(color: t.textPrimary)),
                const SizedBox(height: 2),
                Text(matched ? 'Match ready' : (entry.waiting ? 'Waiting for a match' : 'Not matched'), style: ValorText.cardTitle.copyWith(color: t.textPrimary)),
                const SizedBox(height: 18),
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
                                  const DecoratedBox(decoration: BoxDecoration(gradient: mediaScrim)),
                                  Positioned(left: 12, bottom: 10, child: Text('Your clip', style: ValorText.cardTitle.copyWith(color: t.onMedia))),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: CustomPaint(
                              painter: _DashedBorder(color: t.accentStroke, radius: rightClipRadius),
                              child: Container(
                                decoration: BoxDecoration(color: t.accentTintSoft, borderRadius: rightClipRadius),
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (matched)
                                      const AnonymousMark(size: 36)
                                    else if (entry.waiting)
                                      _Radar(color: t.accentSecondary)
                                    else
                                      Icon(Icons.hourglass_disabled_rounded, size: 32, color: t.textMuted),
                                    const SizedBox(height: 10),
                                    Text(matched ? 'Opponent clip' : (entry.waiting ? 'Searching…' : 'No opponent'), style: ValorText.label.copyWith(color: t.textPrimary)),
                                    const SizedBox(height: 2),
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
          top: 10,
          right: 10,
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 7, 12, 7),
            decoration: BoxDecoration(color: const Color(0xB3090811), borderRadius: BorderRadius.circular(14), border: Border.all(color: t.borderSubtle)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [VIcon('game', size: 16, color: t.textPrimary), const SizedBox(width: 6), Text(entry.game.name, style: ValorText.label.copyWith(color: t.textPrimary))]),
          ),
        ),
      ],
    );
  }
}

class _DashedBorder extends CustomPainter {
  _DashedBorder({required this.color, required this.radius});
  final Color color;
  final BorderRadius radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(radius.toRRect(Offset.zero & size).deflate(0.7));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 10) {
        canvas.drawPath(m.extractPath(d, d + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.color != color;
}

/// Rotating sweep, the "Searching…" icon.
class _Radar extends StatefulWidget {
  const _Radar({required this.color});
  final Color color;

  @override
  State<_Radar> createState() => _RadarState();
}

class _RadarState extends State<_Radar> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 40,
      height: 40,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: widget.color.withValues(alpha: 0.6), width: 1.5))),
          Container(width: 22, height: 22, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: widget.color.withValues(alpha: 0.4)))),
          RotationTransition(
            turns: _c,
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: SweepGradient(colors: [widget.color.withValues(alpha: 0), widget.color.withValues(alpha: 0.55)]),
              ),
            ),
          ),
          Container(width: 5, height: 5, decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle)),
        ],
      ),
    );
  }
}
