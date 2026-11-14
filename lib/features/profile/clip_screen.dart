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
import '../battles/clip_player_screen.dart';
import 'report_sheet.dart';

void _toast(BuildContext context, String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

/// Figma 15 — Clip details: the video, its creator, likes and comments.
class ClipScreen extends ConsumerStatefulWidget {
  const ClipScreen({super.key, required this.clipId, this.openComments = false});

  final String clipId;
  final bool openComments;

  @override
  ConsumerState<ClipScreen> createState() => _ClipScreenState();
}

class _ClipScreenState extends ConsumerState<ClipScreen> {
  FeedClip? _local; // optimistic like / comment count
  bool _liking = false;

  @override
  void initState() {
    super.initState();
    if (widget.openComments) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final clip = await ref.read(clipProvider(widget.clipId).future).then<FeedClip?>((c) => c, onError: (_) => null);
        if (clip != null && mounted) _openComments(clip);
      });
    }
  }

  Future<void> _toggleLike(FeedClip before) async {
    if (_liking) return;
    final like = !before.likedByMe;
    setState(() {
      _liking = true;
      _local = before.copyWith(likedByMe: like, likesCount: before.likesCount + (like ? 1 : -1));
    });
    try {
      final api = ref.read(apiClientProvider);
      final res = like ? await api.post<Json>('/v1/clips/${before.id}/like') : await api.delete<Json>('/v1/clips/${before.id}/like');
      if (mounted) setState(() => _local = before.copyWith(likedByMe: res['likedByMe'] == true, likesCount: (res['likesCount'] as num).toInt()));
      ref.invalidate(trendingClipsProvider);
    } catch (e) {
      if (mounted) {
        setState(() => _local = before);
        _toast(context, ApiException.from(e).message);
      }
    } finally {
      if (mounted) setState(() => _liking = false);
    }
  }

  Future<void> _openComments(FeedClip clip) async {
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0xB3090811),
      builder: (_) => CommentsSheet(clip: clip, onCountChanged: (n) {
        if (mounted) setState(() => _local = (_local ?? clip).copyWith(commentsCount: n));
      }),
    );
  }

  Future<void> _edit(FeedClip clip) async {
    final updated = await showValorSheet<FeedClip>(context, builder: (_) => _EditClipSheet(clip: clip));
    if (updated != null && mounted) {
      setState(() => _local = (_local ?? clip).copyWith(title: updated.title, description: updated.description ?? ''));
      ref.invalidate(clipProvider(clip.id));
      ref.invalidate(myClipsProvider);
      _toast(context, 'Clip updated');
    }
  }

  Future<void> _delete(FeedClip clip) async {
    final ok = await showValorSheet<bool>(
      context,
      builder: (sheet) => Column(children: [
        const SheetHeading(
          icon: Icon(Icons.delete_outline_rounded, size: 44, color: ValorTokens.error),
          overline: 'Delete clip',
          title: 'Delete this clip?',
          message: 'It disappears from your profile and the feed, with its likes and comments. Finished battles keep their results.',
        ),
        const SizedBox(height: 20),
        ValorButton(label: 'Delete clip', onPressed: () => Navigator.of(sheet).pop(true)),
        const SizedBox(height: 6),
        ValorButton(label: 'Keep it', variant: ValorButtonVariant.ghost, onPressed: () => Navigator.of(sheet).pop(false)),
      ]),
    );
    if (ok != true || !mounted) return;
    try {
      await ref.read(apiClientProvider).delete<dynamic>('/v1/clips/${clip.id}');
      ref.invalidate(myClipsProvider);
      ref.invalidate(myProfileProvider);
      ref.invalidate(trendingClipsProvider);
      if (!mounted) return;
      _toast(context, 'Clip deleted');
      context.pop();
    } catch (e) {
      final err = ApiException.from(e);
      if (mounted) _toast(context, err.code == 'CLIP_IN_BATTLE' ? 'This clip is in a battle. You can delete it when the battle ends.' : err.message);
    }
  }

  Future<void> _more(FeedClip clip, bool mine) async {
    final t = context.tokens;
    Widget row(BuildContext sheet, IconData icon, String label, String value, {Color? color, bool enabled = true}) => ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          enabled: enabled,
          leading: Icon(icon, color: enabled ? (color ?? t.textPrimary) : t.disabledText),
          title: Text(label, style: ValorText.label.copyWith(color: enabled ? (color ?? t.textPrimary) : t.disabledText)),
          subtitle: !enabled ? Text('Not while the clip is in a battle', style: ValorText.caption.copyWith(color: t.textMuted)) : null,
          onTap: () => Navigator.of(sheet).pop(value),
        );
    final action = await showValorSheet<String>(
      context,
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: mine
            ? [
                row(sheet, Icons.edit_outlined, 'Edit title & description', 'edit'),
                if (!clip.isLive) row(sheet, Icons.sports_mma_rounded, 'Enter a 1v1 battle', 'battle'),
                row(sheet, Icons.delete_outline_rounded, 'Delete clip', 'delete', color: ValorTokens.error, enabled: !clip.isLive),
              ]
            : [
                row(sheet, Icons.person_outline_rounded, 'View ${clip.owner.username}', 'profile'),
                row(sheet, Icons.flag_outlined, 'Report clip', 'report'),
                row(sheet, Icons.block_rounded, 'Block ${clip.owner.username}', 'block', color: ValorTokens.error),
              ],
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'edit':
        await _edit(clip);
      case 'battle':
        context.push('/upload?clip=${clip.id}');
      case 'delete':
        await _delete(clip);
      case 'profile':
        context.push('/players/${clip.owner.id}');
      case 'report':
        await ReportSheet.show(context, targetType: 'CLIP', targetId: clip.id, what: 'this clip');
      case 'block':
        if (await confirmBlock(context, clip.owner) && mounted) context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final async = ref.watch(clipProvider(widget.clipId));
    final me = ref.watch(authProvider).user?.id;
    final fetched = async.value;
    final clip = (_local != null && fetched != null && _local!.id == fetched.id) ? _local! : fetched;
    final top = MediaQuery.paddingOf(context).top;

    if (clip == null) {
      return Scaffold(
        backgroundColor: t.bg,
        appBar: AppBar(backgroundColor: Colors.transparent),
        body: async.hasError
            ? (ApiException.from(async.error!).code == 'NOT_FOUND'
                ? StateMessage(icon: Icons.videocam_off_outlined, title: 'Clip not available', message: 'It was deleted, or it’s in a live battle right now.', actionLabel: 'Go back', onAction: () => context.pop())
                : PageError(error: async.error!, onRetry: () => ref.invalidate(clipProvider(widget.clipId))))
            : const PageLoading(),
      );
    }
    final mine = clip.owner.id == me;

    Widget circle(IconData icon, String tip, VoidCallback onTap) => Material(
          color: const Color(0xB3090811),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: t.glassStroke)),
          child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(14), child: SizedBox(width: 44, height: 44, child: Icon(icon, size: 22, color: t.onMedia, semanticLabel: tip))),
        );

    return Scaffold(
      backgroundColor: t.bg,
      body: RefreshIndicator(
        color: t.accentSecondary,
        backgroundColor: t.surfaceRaised,
        onRefresh: () async {
          _local = null;
          ref.invalidate(clipProvider(widget.clipId));
          await ref.read(clipProvider(widget.clipId).future).then((_) {}, onError: (_) {});
        },
        child: ListView(
          padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 24),
          children: [
            // Poster with the play badge — opens the full-screen player.
            GestureDetector(
              onTap: clip.videoUrl == null ? null : () => ClipPlayerScreen.open(context, url: clip.videoUrl!, title: clip.title, poster: clip.thumbnailUrl),
              child: SizedBox(
                height: top + 300,
                child: Stack(fit: StackFit.expand, children: [
                  NetImage(clip.thumbnailUrl),
                  DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, 0.3, 0.7, 1], colors: [const Color(0xA6070611), const Color(0x00070611), const Color(0x00070611), t.bg]))),
                  const Center(child: PlayBadge(size: 64)),
                  Positioned(
                    top: top + 6,
                    left: 8,
                    right: 12,
                    child: Row(children: [
                      circle(Icons.chevron_left_rounded, 'Back', () => context.pop()),
                      const Spacer(),
                      circle(Icons.more_horiz_rounded, 'More', () => _more(clip, mine)),
                    ]),
                  ),
                  Positioned(
                    left: 16,
                    bottom: 22,
                    child: Row(children: [
                      _Chip(clip.game.name),
                      if (clip.durationSec != null) ...[const SizedBox(width: 6), _Chip(formatMinSec(Duration(seconds: clip.durationSec!)).padLeft(5, '0'))],
                    ]),
                  ),
                ]),
              ),
            ),
            if (mine && clip.isLive)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                  decoration: BoxDecoration(color: t.accentTint, borderRadius: BorderRadius.circular(18), border: Border.all(color: t.accentStroke)),
                  child: Row(children: [
                    Icon(clip.waitingForOpponent ? Icons.radar_rounded : Icons.sports_mma_rounded, color: t.accentSecondary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(clip.waitingForOpponent ? 'Waiting for an opponent' : 'In a live battle', style: ValorText.label.copyWith(color: t.textPrimary)),
                        Text('Only you can see this clip until voting ends.', style: ValorText.caption.copyWith(color: t.textSecondary)),
                      ]),
                    ),
                    if (clip.liveBattleId != null) TextButton(onPressed: () => context.push('/battles/${clip.liveBattleId}'), child: const Text('View')),
                  ]),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(clip.title, style: ValorText.screenTitle.copyWith(color: t.textPrimary)),
                  if ((clip.description ?? '').isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(clip.description!, style: ValorText.body.copyWith(color: t.textSecondary)),
                  ],
                  const SizedBox(height: 16),
                  InkWell(
                    onTap: () => context.push('/players/${clip.owner.id}'),
                    borderRadius: BorderRadius.circular(16),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(children: [
                        ValorAvatar(url: clip.owner.avatarUrl, name: clip.owner.username, size: 44),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(mine ? '${clip.owner.username} (you)' : clip.owner.username, style: ValorText.label.copyWith(color: t.textPrimary)),
                            Text('Posted ${timeAgo(clip.createdAt).toLowerCase()}', style: ValorText.caption.copyWith(color: t.textMuted)),
                          ]),
                        ),
                        Icon(Icons.chevron_right_rounded, color: t.textSecondary),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(children: [
                    Expanded(
                      child: _StatButton(
                        icon: clip.likedByMe ? const Icon(Icons.favorite_rounded, size: 22, color: Color(0xFFF07A93)) : VIcon('heart', size: 22, color: t.textPrimary),
                        label: clip.likedByMe ? 'Liked' : 'Like',
                        count: clip.likesCount,
                        active: clip.likedByMe,
                        onTap: () => _toggleLike(clip),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatButton(
                        icon: VIcon('message', size: 22, color: t.textPrimary),
                        label: 'Comments',
                        count: clip.commentsCount,
                        onTap: () => _openComments(clip),
                      ),
                    ),
                  ]),
                  if (mine && !clip.isLive) ...[
                    const SizedBox(height: 14),
                    ValorButton(label: 'Enter a 1v1 battle', onPressed: () => context.push('/upload?clip=${clip.id}')),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(color: const Color(0x99090811), borderRadius: BorderRadius.circular(9), border: Border.all(color: context.tokens.glassStroke)),
        child: Text(text, style: ValorText.caption.copyWith(color: context.tokens.onMedia)),
      );
}

class _StatButton extends StatelessWidget {
  const _StatButton({required this.icon, required this.label, required this.count, required this.onTap, this.active = false});
  final Widget icon;
  final String label;
  final int count;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: active ? const Color(0x1FF07A93) : t.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: active ? const Color(0x59F07A93) : t.glassStroke),
          ),
          child: Row(children: [
            icon,
            const SizedBox(width: 10),
            Expanded(child: Text(label, style: ValorText.label.copyWith(color: t.textPrimary))),
            Text(formatCount(count), style: ValorText.cardTitle.copyWith(color: t.textPrimary)),
          ]),
        ),
      ),
    );
  }
}

class _EditClipSheet extends ConsumerStatefulWidget {
  const _EditClipSheet({required this.clip});
  final FeedClip clip;

  @override
  ConsumerState<_EditClipSheet> createState() => _EditClipSheetState();
}

class _EditClipSheetState extends ConsumerState<_EditClipSheet> {
  late final _title = TextEditingController(text: widget.clip.title);
  late final _desc = TextEditingController(text: widget.clip.description ?? '');
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Give your clip a title');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final data = await ref.read(apiClientProvider).request<Json>('PATCH', '/v1/clips/${widget.clip.id}', body: {'title': title, 'description': _desc.text.trim().isEmpty ? null : _desc.text.trim()});
      if (mounted) Navigator.of(context).pop(FeedClip.fromJson(data));
    } catch (e) {
      if (mounted) setState(() => _error = ApiException.from(e).message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHeading(overline: 'Edit clip', title: 'Title & description'),
          const SizedBox(height: 16),
          TextField(controller: _title, maxLength: 120, style: ValorText.body.copyWith(color: t.textPrimary), decoration: InputDecoration(labelText: 'Title', errorText: _error)),
          const SizedBox(height: 6),
          TextField(controller: _desc, maxLength: 500, minLines: 2, maxLines: 5, style: ValorText.body.copyWith(color: t.textPrimary), decoration: const InputDecoration(labelText: 'Description (optional)')),
          const SizedBox(height: 12),
          ValorButton(label: 'Save changes', loading: _saving, onPressed: _save),
        ],
      ),
    );
  }
}

/// Figma 15a — the comments sheet: newest first, a composer pinned at the bottom.
class CommentsSheet extends ConsumerStatefulWidget {
  const CommentsSheet({super.key, required this.clip, this.onCountChanged});
  final FeedClip clip;
  final ValueChanged<int>? onCountChanged;

  @override
  ConsumerState<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends ConsumerState<CommentsSheet> {
  final _input = TextEditingController();
  bool _sending = false;
  late int _count = widget.clip.commentsCount;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _setCount(int n) {
    _count = n;
    widget.onCountChanged?.call(n);
    ref.invalidate(trendingClipsProvider);
    ref.invalidate(myClipsProvider);
  }

  Future<void> _send() async {
    final body = _input.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await ref.read(apiClientProvider).post<Json>('/v1/clips/${widget.clip.id}/comments', body: {'body': body});
      _input.clear();
      _setCount(_count + 1);
      ref.invalidate(commentsProvider(widget.clip.id));
    } catch (e) {
      if (mounted) _toast(context, ApiException.from(e).message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _actions(ClipComment c, bool canDelete) async {
    final t = context.tokens;
    final action = await showValorSheet<String>(
      context,
      builder: (sheet) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!c.isMine) ...[
          ListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 4), leading: Icon(Icons.person_outline_rounded, color: t.textPrimary), title: Text('View ${c.user.username}', style: ValorText.label.copyWith(color: t.textPrimary)), onTap: () => Navigator.of(sheet).pop('profile')),
          ListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 4), leading: Icon(Icons.flag_outlined, color: t.textPrimary), title: Text('Report comment', style: ValorText.label.copyWith(color: t.textPrimary)), onTap: () => Navigator.of(sheet).pop('report')),
        ],
        if (canDelete)
          ListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 4), leading: const Icon(Icons.delete_outline_rounded, color: ValorTokens.error), title: Text('Delete comment', style: ValorText.label.copyWith(color: ValorTokens.error)), onTap: () => Navigator.of(sheet).pop('delete')),
      ]),
    );
    if (!mounted) return;
    switch (action) {
      case 'profile':
        Navigator.of(context).pop();
        if (mounted) GoRouter.of(context).push('/players/${c.user.id}');
      case 'report':
        await ReportSheet.show(context, targetType: 'COMMENT', targetId: c.id, what: 'this comment');
      case 'delete':
        try {
          await ref.read(apiClientProvider).delete<dynamic>('/v1/clips/${widget.clip.id}/comments/${c.id}');
          _setCount(_count > 0 ? _count - 1 : 0);
          ref.invalidate(commentsProvider(widget.clip.id));
        } catch (e) {
          if (mounted) _toast(context, ApiException.from(e).message);
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final me = ref.watch(authProvider).user?.id;
    final clipMine = widget.clip.owner.id == me;
    final async = ref.watch(commentsProvider(widget.clip.id));
    final items = async.value;
    final height = MediaQuery.sizeOf(context).height * 0.78;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: t.glassStroke)),
        ),
        child: Column(children: [
          const SizedBox(height: 10),
          Container(width: 40, height: 4, decoration: BoxDecoration(color: t.borderControl, borderRadius: BorderRadius.circular(2))),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
            child: Row(children: [
              Expanded(child: Text('Comments', style: ValorText.sectionTitle.copyWith(color: t.textPrimary))),
              Text(formatCount(items?.length ?? _count), style: ValorText.label.copyWith(color: t.textMuted)),
              IconButton(onPressed: () => Navigator.of(context).pop(), icon: Icon(Icons.close_rounded, color: t.textSecondary), tooltip: 'Close'),
            ]),
          ),
          Divider(height: 1, color: t.glassStroke),
          Expanded(
            child: items == null
                ? (async.hasError ? PageError(error: async.error!, onRetry: () => ref.invalidate(commentsProvider(widget.clip.id))) : const PageLoading())
                : items.isEmpty
                    ? const StateMessage(icon: Icons.chat_bubble_outline_rounded, title: 'No comments yet', message: 'Be the first to say something.')
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 4),
                        itemBuilder: (_, i) {
                          final c = items[i];
                          final canDelete = c.isMine || clipMine;
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(padding: const EdgeInsets.only(top: 8), child: ValorAvatar(url: c.user.avatarUrl, name: c.user.username, size: 34)),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 6),
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Row(children: [
                                      Flexible(child: Text(c.isMine ? '${c.user.username} (you)' : c.user.username, maxLines: 1, overflow: TextOverflow.ellipsis, style: ValorText.label.copyWith(color: t.textPrimary))),
                                      const SizedBox(width: 8),
                                      Text(timeAgo(c.createdAt), style: ValorText.caption.copyWith(color: t.textMuted)),
                                    ]),
                                    const SizedBox(height: 2),
                                    Text(c.body, style: ValorText.secondary.copyWith(color: t.textSecondary, fontWeight: FontWeight.w400)),
                                  ]),
                                ),
                              ),
                              IconButton(
                                onPressed: () => _actions(c, canDelete),
                                icon: Icon(Icons.more_vert_rounded, size: 20, color: t.textMuted),
                                tooltip: 'Comment options',
                              ),
                            ],
                          );
                        },
                      ),
          ),
          Divider(height: 1, color: t.glassStroke),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    maxLength: 500,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    style: ValorText.body.copyWith(color: t.textPrimary),
                    decoration: const InputDecoration(hintText: 'Add a comment…', counterText: '', isDense: true),
                  ),
                ),
                const SizedBox(width: 8),
                ValueListenableBuilder(
                  valueListenable: _input,
                  builder: (_, v, _) => IconButton.filled(
                    onPressed: v.text.trim().isEmpty || _sending ? null : _send,
                    style: IconButton.styleFrom(backgroundColor: t.accent, disabledBackgroundColor: t.disabledSurface, fixedSize: const Size(48, 48)),
                    icon: _sending
                        ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: t.onAccent))
                        : Icon(Icons.send_rounded, color: v.text.trim().isEmpty ? t.disabledText : t.onAccent),
                    tooltip: 'Send',
                  ),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
