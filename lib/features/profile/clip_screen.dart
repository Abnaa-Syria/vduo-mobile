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
import '../battles/video_panel.dart';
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
      barrierColor: const Color(0x99090811),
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
    Widget row(BuildContext sheet, String icon, String label, String value, {Color? color, bool enabled = true}) => ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          enabled: enabled,
          leading: VIcon(icon, color: enabled ? (color ?? t.textPrimary) : t.disabledText),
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
                row(sheet, 'edit-2', 'Edit title & description', 'edit'),
                if (!clip.isLive) row(sheet, 'flash-bold', 'Move to Battle', 'battle'),
                row(sheet, 'danger', 'Delete clip', 'delete', color: ValorTokens.error, enabled: !clip.isLive),
              ]
            : [
                row(sheet, 'user', 'View ${clip.owner.username}', 'profile'),
                row(sheet, 'flag-bold', 'Report clip', 'report'),
                row(sheet, 'close', 'Block ${clip.owner.username}', 'block', color: ValorTokens.error),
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

  final _playing = ValueNotifier<String?>(null);

  @override
  void dispose() {
    _playing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final async = ref.watch(clipProvider(widget.clipId));
    final me = ref.watch(authProvider).user;
    final fetched = async.value;
    final clip = (_local != null && fetched != null && _local!.id == fetched.id) ? _local! : fetched;
    final top = MediaQuery.paddingOf(context).top;

    if (clip == null) {
      return Scaffold(
        backgroundColor: t.bg,
        body: Stack(children: [
          Center(
            child: async.hasError
                ? (ApiException.from(async.error!).code == 'NOT_FOUND'
                    ? StateMessage(icon: Icons.videocam_off_outlined, title: 'Clip not available', message: 'It was deleted, or it’s in a live battle right now.', actionLabel: 'Go back', onAction: () => context.pop())
                    : PageError(error: async.error!, onRetry: () => ref.invalidate(clipProvider(widget.clipId))))
                : const PageLoading(),
          ),
          const Positioned(left: 0, right: 0, top: 0, child: FlowTopBar(title: 'Clip', filled: true)),
        ]),
      );
    }
    final mine = clip.owner.id == me?.id;
    final comments = ref.watch(commentsProvider(clip.id)).value;
    final media = BattleClip(side: 'A', clipId: clip.id, videoUrl: clip.videoUrl, thumbnailUrl: clip.thumbnailUrl, durationSec: clip.durationSec, isMine: mine, title: clip.title);
    final canBattle = mine && !clip.isLive;

    return Scaffold(
      backgroundColor: t.bg,
      body: Stack(children: [
        Positioned(left: -60, top: 120, width: 460, height: 380, child: SvgPicture.asset('assets/images/ambient-top-left.svg', fit: BoxFit.fill, colorFilter: t.ambientFilter('ambient-top-left'))),
        RefreshIndicator(
          color: t.accentSecondary,
          backgroundColor: t.surfaceRaised,
          edgeOffset: top + 56,
          onRefresh: () async {
            _local = null;
            ref.invalidate(clipProvider(widget.clipId));
            ref.invalidate(commentsProvider(widget.clipId));
            await ref.read(clipProvider(widget.clipId).future).then((_) {}, onError: (_) {});
          },
          child: ListView(
            padding: EdgeInsets.fromLTRB(16, top + 56 + 16, 16, 24),
            children: [
              // Inline player card (Figma: 358×236, 28/28/28 + bottom-left 12, rim .24).
              SizedBox(
                height: 236,
                child: Container(
                  foregroundDecoration: BoxDecoration(borderRadius: ContentCard.corners(Corner.bottomLeft), border: Border.all(color: const Color(0x3DFFFFFF))),
                  child: BattleVideoPanel(
                    clip: media,
                    radius: ContentCard.corners(Corner.bottomLeft),
                    playing: _playing,
                    topLeft: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        color: const Color(0x99090811),
                        child: Text(clip.game.name, style: ValorText.caption.copyWith(color: t.onMedia)),
                      ),
                    ),
                  ),
                ),
              ),
              if (mine && clip.isLive) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                  decoration: BoxDecoration(color: t.accentTint, borderRadius: BorderRadius.circular(16), border: Border.all(color: t.accentStroke)),
                  child: Row(children: [
                    VIcon(clip.waitingForOpponent ? 'radar-2' : 'flash-bold', color: t.accentSecondary),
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
              ],
              const SizedBox(height: 16),
              Text(clip.title, style: ValorText.screenTitle.copyWith(color: t.textPrimary)),
              const SizedBox(height: 12),
              InkWell(
                onTap: () => context.push('/players/${clip.owner.id}'),
                borderRadius: BorderRadius.circular(12),
                child: Row(children: [
                  ValorAvatar(url: clip.owner.avatarUrl, name: clip.owner.username, size: 32),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(mine ? '${clip.owner.username} · You' : clip.owner.username, style: ValorText.label.copyWith(color: t.textPrimary)),
                      Text('Posted ${timeAgo(clip.createdAt).toLowerCase()} · Free clip', style: ValorText.caption.copyWith(color: t.textMuted)),
                    ]),
                  ),
                ]),
              ),
              if ((clip.description ?? '').isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(clip.description!, style: ValorText.body.copyWith(color: t.textSecondary)),
              ],
              const SizedBox(height: 16),
              Row(children: [
                _Pill(
                  icon: clip.likedByMe ? 'heart-bold' : 'heart',
                  count: clip.likesCount,
                  label: clip.likedByMe ? 'Unlike' : 'Like',
                  onTap: () => _toggleLike(clip),
                ),
                const SizedBox(width: 10),
                _Pill(icon: 'message', count: clip.commentsCount, label: 'Comments', onTap: () => _openComments(clip)),
              ]),
              const SizedBox(height: 20),
              // Comments preview (Figma: anchor top-right).
              Container(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                decoration: BoxDecoration(
                  borderRadius: ContentCard.corners(Corner.topRight),
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [t.cardTop, t.cardBottom]),
                  border: Border.all(color: t.rimStart),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Comments · ${formatCount(clip.commentsCount)}', style: ValorText.sectionTitle.copyWith(color: t.textPrimary)),
                  const SizedBox(height: 14),
                  if (comments == null)
                    const SizedBox(height: 40)
                  else if (comments.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(mine ? 'No comments yet — your post just went live.' : 'No comments yet — be the first.', style: ValorText.secondary.copyWith(color: t.textMuted)),
                    )
                  else ...[
                    for (final c in comments.take(2)) ...[
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        ValorAvatar(url: c.user.avatarUrl, name: c.user.username, size: 32),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(_commentMeta(c), style: ValorText.caption.copyWith(color: t.textMuted)),
                            const SizedBox(height: 2),
                            Text(c.body, style: ValorText.secondary.copyWith(color: t.textPrimary, fontWeight: FontWeight.w500)),
                          ]),
                        ),
                        const SizedBox(width: 8),
                        CommentLikeButton(clipId: clip.id, comment: c),
                      ]),
                      const SizedBox(height: 14),
                    ],
                    InkWell(
                      onTap: () => _openComments(clip),
                      child: SizedBox(
                        height: 44,
                        child: Row(children: [
                          Text(clip.commentsCount == 1 ? 'View comment' : 'View all ${formatCount(clip.commentsCount)} comments', style: ValorText.label.copyWith(color: t.accentText)),
                          const SizedBox(width: 2),
                          VIcon('chevron-right', size: 16, color: t.accentText),
                        ]),
                      ),
                    ),
                  ],
                ]),
              ),
            ],
          ),
        ),
        Positioned(left: 0, right: 0, top: 0, child: FlowTopBar(title: 'Clip', filled: true)),
        Positioned(
          top: top + 6,
          right: 8,
          child: SizedBox(
            width: 44,
            height: 44,
            child: IconButton(padding: EdgeInsets.zero, tooltip: 'More', onPressed: () => _more(clip, mine), icon: VIcon('more', color: t.textPrimary)),
          ),
        ),
      ]),
      bottomNavigationBar: canBattle
          ? ActionBar(children: [
              ValorButton(label: 'Move to Battle', icon: 'flash-bold', onPressed: () => context.push('/upload?clip=${clip.id}')),
              Text('Only you see this · Uses the battle publishing flow', textAlign: TextAlign.center, style: ValorText.caption.copyWith(color: t.textMuted)),
            ])
          : null,
    );
  }
}

/// Figma like / comments pill: hug width, 44 high, surface + borderSubtle, radius 12.
class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.count, required this.label, required this.onTap});
  final String icon;
  final int count;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      label: '$label, $count',
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Ink(
            height: 44,
            padding: const EdgeInsets.fromLTRB(16, 0, 18, 0),
            decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: t.borderSubtle)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              VIcon(icon, size: 20, color: t.textPrimary),
              const SizedBox(width: 8),
              Text(formatCount(count), style: ValorText.label.copyWith(color: t.textPrimary)),
            ]),
          ),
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
    final me = ref.watch(authProvider).user;
    final clipMine = widget.clip.owner.id == me?.id;
    final async = ref.watch(commentsProvider(widget.clip.id));
    final items = async.value;
    final height = MediaQuery.sizeOf(context).height * 0.76;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(36)),
        child: CustomPaint(
          painter: _SheetFill(t),
          child: SizedBox(
            height: height,
            child: Column(children: [
              const SizedBox(height: 12),
              Container(width: 40, height: 4, decoration: BoxDecoration(color: t.textMuted, borderRadius: BorderRadius.circular(2))),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 6, 4),
                child: Row(children: [
                  Expanded(child: Text('${formatCount(items?.length ?? _count)} ${(items?.length ?? _count) == 1 ? 'comment' : 'comments'}', style: ValorText.sectionTitle.copyWith(color: t.textPrimary))),
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: IconButton(padding: EdgeInsets.zero, onPressed: () => Navigator.of(context).pop(), icon: VIcon('close', color: t.textPrimary), tooltip: 'Close'),
                  ),
                ]),
              ),
              Expanded(
                child: items == null
                    ? (async.hasError ? PageError(error: async.error!, onRetry: () => ref.invalidate(commentsProvider(widget.clip.id))) : const PageLoading())
                    : items.isEmpty
                        ? const StateMessage(icon: Icons.chat_bubble_outline_rounded, title: 'No comments yet', message: 'Be the first to say something.')
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                            itemCount: items.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 18),
                            itemBuilder: (_, i) {
                              final c = items[i];
                              final canDelete = c.isMine || clipMine;
                              return GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onLongPress: () => _actions(c, canDelete),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    ValorAvatar(url: c.user.avatarUrl, name: c.user.username, size: 36),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                        Text(_commentMeta(c), style: ValorText.caption.copyWith(color: t.textMuted)),
                                        const SizedBox(height: 2),
                                        Text(c.body, style: ValorText.secondary.copyWith(color: t.textPrimary, fontWeight: FontWeight.w500)),
                                      ]),
                                    ),
                                    const SizedBox(width: 8),
                                    CommentLikeButton(clipId: widget.clip.id, comment: c),
                                  ],
                                ),
                              );
                            },
                          ),
              ),
              Container(
                padding: EdgeInsets.fromLTRB(16, 12, 16, bottom > 0 ? bottom + 6 : 16),
                decoration: BoxDecoration(border: Border(top: BorderSide(color: t.borderSubtle))),
                child: Row(children: [
                  ValorAvatar(url: me?.avatarUrl, name: me?.username ?? '', size: 32),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: t.borderControl)),
                      alignment: Alignment.centerLeft,
                      child: TextField(
                        controller: _input,
                        maxLength: 500,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        style: ValorText.body.copyWith(color: t.textPrimary),
                        cursorColor: t.accentSecondary,
                        decoration: InputDecoration(
                          isCollapsed: true,
                          border: InputBorder.none,
                          counterText: '',
                          hintText: 'Add a comment…',
                          hintStyle: ValorText.body.copyWith(color: t.textMuted),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ValueListenableBuilder(
                    valueListenable: _input,
                    builder: (_, v, _) => Material(
                      color: t.surfaceRaised,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: t.borderSubtle)),
                      child: InkWell(
                        onTap: v.text.trim().isEmpty || _sending ? null : _send,
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          width: 44,
                          height: 44,
                          child: Center(
                            child: _sending
                                ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: t.accentSecondary))
                                : VIcon('send-2-bold', size: 24, color: v.text.trim().isEmpty ? t.textMuted : t.accentSecondary, semantic: 'Send'),
                          ),
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// "Name · 1d", or "Name · You · 1d" on my own comment.
String _commentMeta(ClipComment c) => c.isMine ? '${c.user.username} · You · ${timeAgo(c.createdAt).toLowerCase()}' : '${c.user.username} · ${timeAgo(c.createdAt)}';

/// Comment like column (32×44): heart over the count. Toggles optimistically, reverts on error.
class CommentLikeButton extends ConsumerStatefulWidget {
  const CommentLikeButton({super.key, required this.clipId, required this.comment});

  final String clipId;
  final ClipComment comment;

  @override
  ConsumerState<CommentLikeButton> createState() => _CommentLikeButtonState();
}

class _CommentLikeButtonState extends ConsumerState<CommentLikeButton> {
  late bool _liked = widget.comment.likedByMe;
  late int _count = widget.comment.likesCount;
  bool _busy = false;

  @override
  void didUpdateWidget(CommentLikeButton old) {
    super.didUpdateWidget(old);
    if (!_busy && (old.comment.likedByMe != widget.comment.likedByMe || old.comment.likesCount != widget.comment.likesCount || old.comment.id != widget.comment.id)) {
      _liked = widget.comment.likedByMe;
      _count = widget.comment.likesCount;
    }
  }

  Future<void> _toggle() async {
    if (_busy) return;
    final (beforeLiked, beforeCount) = (_liked, _count);
    final like = !_liked;
    setState(() {
      _busy = true;
      _liked = like;
      _count = like ? _count + 1 : (_count > 0 ? _count - 1 : 0);
    });
    try {
      final api = ref.read(apiClientProvider);
      final path = '/v1/clips/${widget.clipId}/comments/${widget.comment.id}/like';
      final res = like ? await api.post<Json>(path) : await api.delete<Json>(path);
      if (mounted) {
        setState(() {
          _liked = res['likedByMe'] == true;
          _count = (res['likesCount'] as num?)?.toInt() ?? _count;
        });
      }
      // Keep the clip preview and the comments sheet in sync.
      ref.invalidate(commentsProvider(widget.clipId));
    } catch (e) {
      if (mounted) {
        setState(() {
          _liked = beforeLiked;
          _count = beforeCount;
        });
        _toast(context, ApiException.from(e).message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      label: _liked ? 'Unlike comment' : 'Like comment',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _toggle,
        child: SizedBox(
          width: 32,
          height: 44,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            VIcon(_liked ? 'heart-bold' : 'heart', size: 16, color: _liked ? t.accentText : t.textMuted),
            const SizedBox(height: 2),
            SizedBox(
              height: 16,
              child: _count == 0 ? null : Text(formatCount(_count), maxLines: 1, style: ValorText.caption.copyWith(color: t.textMuted)),
            ),
          ]),
        ),
      ),
    );
  }
}

class _SheetFill extends CustomPainter {
  _SheetFill(this.t);
  final ValorTokens t;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(begin: const Alignment(-0.7, -1), end: const Alignment(0.7, 1), stops: const [0, 0.58, 1], colors: [t.signature1, t.signature2, t.signature3]).createShader(rect),
    );
    paintSignatureGlows(canvas, rect);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, 0.08],
          colors: [t.accentSecondary.withValues(alpha: 0.30), t.accentSecondary.withValues(alpha: 0)],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_SheetFill old) => old.t != t;
}
