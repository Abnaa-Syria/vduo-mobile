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
import 'record_screen.dart';

/// A rematch request (PRD §21.4 "Incoming rematch request", designed in the 11a style).
/// Opponent: accept with a new clip (1 Challenge Credit) or decline. Challenger: wait or cancel.
class RematchScreen extends ConsumerStatefulWidget {
  const RematchScreen({super.key, required this.rematchId});

  final String rematchId;

  @override
  ConsumerState<RematchScreen> createState() => _RematchScreenState();
}

class _RematchScreenState extends ConsumerState<RematchScreen> {
  String? _clipId;
  String? _busy; // 'accept' | 'decline' | 'cancel'
  String? _error;
  final _key = newIdempotencyKey();

  void _refresh() {
    ref.invalidate(rematchProvider(widget.rematchId));
    ref.invalidate(rematchesProvider);
    refreshBattleData(ref);
  }

  Future<void> _run(String action, Future<void> Function() call) async {
    setState(() {
      _busy = action;
      _error = null;
    });
    try {
      await call();
      _refresh();
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'INSUFFICIENT_CREDITS') {
        await NoCreditsSheet.show(context, type: 'CHALLENGE', message: 'Accepting a rematch uses 1 Challenge Credit. Nothing was deducted.', note: 'The request stays open until it expires.', returnLabel: 'Back to the request');
      } else {
        setState(() => _error = e.message);
        if (e.code == 'REMATCH_NOT_PENDING' || e.code == 'REMATCH_EXPIRED') _refresh();
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final padding = MediaQuery.paddingOf(context);
    final me = ref.watch(authProvider).user?.id;
    final async = ref.watch(rematchProvider(widget.rematchId));
    final r = async.value;
    final incoming = r != null && r.opponent.id == me;
    final other = r == null ? null : (incoming ? r.challenger : r.opponent);
    final api = ref.read(apiClientProvider);

    final (String chip, Color color) = switch (r?.status) {
      'ACCEPTED' => ('Accepted', t.successText),
      'DECLINED' => ('Declined', t.textMuted),
      'EXPIRED' => ('Expired', t.goldText),
      'CANCELLED' => ('Cancelled', t.textMuted),
      _ => (incoming ? 'Waiting for you' : 'Waiting for an answer', t.accentSecondary),
    };

    return Scaffold(
      backgroundColor: t.bg,
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned(left: -120, top: 120, width: 480, height: 440, child: SvgPicture.asset('assets/images/ambient-top-left.svg', fit: BoxFit.fill, colorFilter: context.tokens.ambientFilter('ambient-top-left'))),
                Positioned.fill(
                  child: r == null
                      ? (async.hasError ? Center(child: PageError(error: async.error!, onRetry: _refresh)) : const PageLoading())
                      : SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(16, padding.top + 56 + 20, 16, 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              StatusChip(text: chip, color: color, pulse: r.pending),
                              const SizedBox(height: 14),
                              Text(incoming ? '${r.challenger.username} wants a rematch' : 'Rematch vs ${r.opponent.username}', style: ValorText.screenTitle.copyWith(color: t.textPrimary)),
                              const SizedBox(height: 8),
                              Text(
                                incoming
                                    ? 'They lost your last ${r.game.name} battle and want to run it back with a new clip. Pick one of yours to accept.'
                                    : 'Your request went to ${r.opponent.username}. If they accept, a new anonymous battle starts right away.',
                                style: ValorText.body.copyWith(color: t.textSecondary),
                              ),
                              const SizedBox(height: 20),
                              SignatureSurface(
                                radius: 28,
                                child: Padding(
                                  padding: const EdgeInsets.all(18),
                                  child: Row(
                                    children: [
                                      ValorAvatar(url: other?.avatarUrl, name: other?.username ?? '?', size: 48, borderColor: t.accentSecondary, borderWidth: 1.5),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(other?.username ?? '', style: ValorText.cardTitle.copyWith(color: t.textPrimary)),
                                            Text('${r.game.name} · rematch', style: ValorText.caption.copyWith(color: t.textSecondary)),
                                          ],
                                        ),
                                      ),
                                      const VsMedallion(size: 40, border: 2),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              if (r.pending)
                                Row(
                                  children: [
                                    VIcon('timer', size: 18, color: t.accentSecondary),
                                    const SizedBox(width: 8),
                                    Countdown(
                                      endsAt: r.expiresAt,
                                      onDone: _refresh,
                                      builder: (_, left) => Text('${formatClock(left)} left to answer', style: ValorText.label.copyWith(color: t.textPrimary)),
                                    ),
                                  ],
                                ),
                              if (incoming && r.pending) ...[
                                const SizedBox(height: 20),
                                Text('Your clip for the rematch', style: ValorText.label.copyWith(color: t.textPrimary)),
                                const SizedBox(height: 8),
                                ClipPicker(gameId: r.game.id, selected: _clipId, onSelected: (id) => setState(() => _clipId = id)),
                                const SizedBox(height: 10),
                                Text('Accepting uses 1 Challenge Credit. Both clips stay anonymous until voting closes.', style: ValorText.caption.copyWith(color: t.textMuted)),
                              ],
                              if (_error != null) ...[const SizedBox(height: 16), ValorBanner(title: 'Couldn’t complete that', message: _error)],
                            ],
                          ),
                        ),
                ),
                Positioned(top: 0, left: 0, right: 0, child: FlowTopBar(filled: true, title: 'Rematch')),
              ],
            ),
          ),
          if (r != null)
            ActionBar(children: [
              if (r.status == 'ACCEPTED' && r.battleId != null)
                ValorButton(label: 'Open rematch battle', onPressed: () => context.pushReplacement('/battles/${r.battleId}'))
              else if (r.pending && incoming) ...[
                ValorButton(
                  label: 'Accept rematch',
                  loading: _busy == 'accept',
                  onPressed: _clipId == null || _busy != null ? null : () => _run('accept', () => api.post<Json>('/v1/rematches/${r.id}/accept', body: {'clipId': _clipId}, headers: {'Idempotency-Key': _key})),
                ),
                ValorButton(label: 'Decline', variant: ValorButtonVariant.ghost, loading: _busy == 'decline', onPressed: _busy != null ? null : () => _run('decline', () => api.post<Json>('/v1/rematches/${r.id}/decline'))),
              ] else if (r.pending)
                ValorButton(
                  label: 'Cancel request',
                  variant: ValorButtonVariant.secondary,
                  loading: _busy == 'cancel',
                  onPressed: _busy != null ? null : () => _run('cancel', () => api.delete<Json>('/v1/rematches/${r.id}')),
                )
              else
                ValorButton(label: 'View the first battle', variant: ValorButtonVariant.secondary, onPressed: () => context.push('/battles/${r.originalBattleId}/record')),
            ]),
        ],
      ),
    );
  }
}

/// Banner on the Arena when a rematch request is waiting for me.
class IncomingRematchBanner extends ConsumerWidget {
  const IncomingRematchBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final me = ref.watch(authProvider).user?.id;
    final list = ref.watch(rematchesProvider).value ?? const <Rematch>[];
    final waiting = list.where((r) => r.opponent.id == me && r.pending).toList();
    if (waiting.isEmpty) return const SizedBox.shrink();
    final r = waiting.first;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => context.push('/rematches/${r.id}'),
          borderRadius: BorderRadius.circular(20),
          child: Ink(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: t.accentTint, borderRadius: BorderRadius.circular(20), border: Border.all(color: t.accentStroke)),
            child: Row(
              children: [
                ValorAvatar(url: r.challenger.avatarUrl, name: r.challenger.username, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${r.challenger.username} wants a rematch', style: ValorText.label.copyWith(color: t.textPrimary)),
                      Text(waiting.length > 1 ? '${r.game.name} · +${waiting.length - 1} more waiting' : '${r.game.name} · tap to answer', style: ValorText.caption.copyWith(color: t.textSecondary)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: t.textPrimary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
