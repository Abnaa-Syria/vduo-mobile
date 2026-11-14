import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/valor_tokens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../ui/valor_button.dart';
import '../../ui/valor_sheets.dart';
import '../../ui/valor_widgets.dart';
import '../auth/auth_controller.dart';

void _toast(BuildContext context, String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

/// Report a clip, a comment or a player. Reasons are presets, with "Something else" for free text.
class ReportSheet extends ConsumerStatefulWidget {
  const ReportSheet({super.key, required this.targetType, required this.targetId, required this.what});

  final String targetType; // CLIP | COMMENT | USER
  final String targetId;
  final String what; // "this clip", "this comment", "ShadowVex"

  static Future<bool?> show(BuildContext context, {required String targetType, required String targetId, required String what}) =>
      showValorSheet<bool>(context, builder: (_) => ReportSheet(targetType: targetType, targetId: targetId, what: what));

  @override
  ConsumerState<ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends ConsumerState<ReportSheet> {
  static const _other = 'Something else';
  late final List<String> _reasons = switch (widget.targetType) {
    'USER' => const ['Harassment or bullying', 'Hate speech', 'Cheating or boosting', 'Impersonation', 'Spam or scam', _other],
    'COMMENT' => const ['Harassment or bullying', 'Hate speech', 'Spam or scam', 'Sexual content', _other],
    _ => const ['Cheating or hacks', 'Violence or gore', 'Sexual content', 'Hate speech', 'Stolen clip', 'Spam or scam', _other],
  };

  String? _picked;
  final _details = TextEditingController();
  bool _sending = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final reason = _picked == _other ? _details.text.trim() : [_picked!, if (_details.text.trim().isNotEmpty) _details.text.trim()].join(' — ');
    if (reason.length < 3) {
      setState(() => _error = 'Tell us a little more (at least 3 characters).');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref.read(apiClientProvider).post<dynamic>('/v1/reports', body: {'targetType': widget.targetType, 'targetId': widget.targetId, 'reason': reason.length > 500 ? reason.substring(0, 500) : reason});
      if (mounted) setState(() => _sent = true);
    } catch (e) {
      if (mounted) setState(() => _error = ApiException.from(e).message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    if (_sent) {
      return Column(children: [
        const SheetHeading(
          icon: SuccessMark(),
          overline: 'Report sent',
          title: 'Thanks for keeping VALOR fair',
          message: 'Our moderators will review it. We don’t tell the other player who reported them.',
        ),
        const SizedBox(height: 20),
        ValorButton(label: 'Done', onPressed: () => Navigator.of(context).pop(true)),
      ]);
    }
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeading(overline: 'Report', title: 'What’s wrong with ${widget.what}?'),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final r in _reasons)
                ChoiceChip(
                  label: Text(r),
                  selected: _picked == r,
                  showCheckmark: false,
                  labelStyle: ValorText.secondary.copyWith(color: _picked == r ? t.onAccent : t.textPrimary),
                  selectedColor: t.accent,
                  backgroundColor: t.surfaceRaised,
                  side: BorderSide(color: _picked == r ? t.accent : t.borderSubtle),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  onSelected: (_) => setState(() {
                    _picked = r;
                    _error = null;
                  }),
                ),
            ],
          ),
          if (_picked != null) ...[
            const SizedBox(height: 16),
            TextField(
              controller: _details,
              maxLength: 400,
              minLines: 2,
              maxLines: 4,
              style: ValorText.body.copyWith(color: t.textPrimary),
              decoration: InputDecoration(hintText: _picked == _other ? 'Describe the problem' : 'Add details (optional)'),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 6),
            Text(_error!, style: ValorText.caption.copyWith(color: ValorTokens.error)),
          ],
          const SizedBox(height: 14),
          ValorButton(label: 'Send report', loading: _sending, onPressed: _picked == null ? null : _send),
          const SizedBox(height: 6),
          ValorButton(label: 'Cancel', variant: ValorButtonVariant.ghost, onPressed: () => Navigator.of(context).pop()),
        ],
      ),
    );
  }
}

/// Blocks a player after confirming. Returns true when blocked.
Future<bool> confirmBlock(BuildContext context, PlayerSummary player) async {
  final ref = ProviderScope.containerOf(context, listen: false);
  final ok = await showValorSheet<bool>(
    context,
    builder: (sheet) => Column(children: [
      SheetHeading(
        icon: Icon(Icons.block_rounded, size: 44, color: ValorTokens.error),
        overline: 'Block player',
        title: 'Block ${player.username}?',
        message: 'You won’t see each other’s clips, comments or profiles, and you won’t be matched in battles. You can unblock them from Settings.',
      ),
      const SizedBox(height: 20),
      ValorButton(label: 'Block', onPressed: () => Navigator.of(sheet).pop(true)),
      const SizedBox(height: 6),
      ValorButton(label: 'Cancel', variant: ValorButtonVariant.ghost, onPressed: () => Navigator.of(sheet).pop(false)),
    ]),
  );
  if (ok != true || !context.mounted) return false;
  try {
    await ref.read(apiClientProvider).post<dynamic>('/v1/players/${player.id}/block');
  } catch (e) {
    if (context.mounted) _toast(context, ApiException.from(e).message);
    return false;
  }
  // Their content disappears everywhere.
  ref.invalidate(trendingClipsProvider);
  ref.invalidate(leaderboardProvider);
  ref.invalidate(blocksProvider);
  ref.invalidate(commentsProvider);
  if (context.mounted) _toast(context, '${player.username} is blocked');
  return true;
}

/// "•••" on a player's profile: report or block.
class PlayerActionsSheet extends ConsumerWidget {
  const PlayerActionsSheet({super.key, required this.player});
  final PlayerSummary player;

  static Future<void> show(BuildContext context, {required PlayerSummary player}) async {
    final action = await showValorSheet<String>(context, builder: (_) => PlayerActionsSheet(player: player));
    if (!context.mounted || action == null) return;
    if (action == 'report') {
      await ReportSheet.show(context, targetType: 'USER', targetId: player.id, what: player.username);
    } else if (action == 'block') {
      final ok = await confirmBlock(context, player);
      if (ok && context.mounted && context.canPop()) context.pop();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    Widget row(IconData icon, String label, String value, {Color? color}) => ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          leading: Icon(icon, color: color ?? t.textPrimary),
          title: Text(label, style: ValorText.label.copyWith(color: color ?? t.textPrimary)),
          onTap: () => Navigator.of(context).pop(value),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          ValorAvatar(url: player.avatarUrl, name: player.username, size: 40),
          const SizedBox(width: 12),
          Expanded(child: Text(player.username, style: ValorText.cardTitle.copyWith(color: t.textPrimary))),
        ]),
        const SizedBox(height: 12),
        row(Icons.flag_outlined, 'Report ${player.username}', 'report'),
        row(Icons.block_rounded, 'Block ${player.username}', 'block', color: ValorTokens.error),
      ],
    );
  }
}
