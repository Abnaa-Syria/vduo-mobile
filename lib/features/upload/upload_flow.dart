import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';
import 'package:fc_native_video_thumbnail/fc_native_video_thumbnail.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/valor_tokens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../ui/valor_button.dart';
import '../../ui/valor_chrome.dart';
import '../../ui/valor_sheets.dart';
import '../../ui/valor_text_field.dart';
import '../../ui/valor_widgets.dart';
import '../auth/auth_controller.dart';
import '../battles/clip_player_screen.dart';

const _maxVideoMb = 200;
const _steps = ['Clip', 'Details', 'Publish', 'Review'];

/// A clip picked from the device, ready to upload.
class _LocalClip {
  _LocalClip({required this.file, required this.name, required this.duration, required this.sizeBytes, this.thumbnail});

  final File file;
  final String name;
  final Duration duration;
  final int sizeBytes;
  final File? thumbnail;
}

/// Figma 02 → 05 (+ 02a, 04a, 05a, 05b, 05c, 05e, 05g) and the "Move to Battle" route (04c / 05f)
/// when [existingClipId] is set (a clip already in the player's gallery).
class UploadFlowScreen extends ConsumerStatefulWidget {
  const UploadFlowScreen({super.key, this.existingClipId});

  final String? existingClipId;

  @override
  ConsumerState<UploadFlowScreen> createState() => _UploadFlowScreenState();
}

class _UploadFlowScreenState extends ConsumerState<UploadFlowScreen> {
  int _step = 0;
  _LocalClip? _clip;
  FeedClip? _existing;
  bool _picking = false;

  final _title = TextEditingController();
  final _description = TextEditingController();
  String? _gameId;
  bool _battle = true;
  String? _weaponClass;
  String? _rank;
  final Map<String, String?> _errors = {};

  // Submit state
  bool _submitting = false;
  double _progress = 0;
  String? _failure;
  String? _idempotencyKey;
  CancelToken? _cancel;

  bool get _moveToBattle => widget.existingClipId != null;

  @override
  void initState() {
    super.initState();
    if (_moveToBattle) {
      _battle = true;
      _loadExisting();
    }
  }

  Future<void> _loadExisting() async {
    final clips = await ref.read(myClipsProvider.future);
    final clip = clips.where((c) => c.id == widget.existingClipId).firstOrNull;
    if (!mounted || clip == null) return;
    setState(() {
      _existing = clip;
      _gameId = clip.game.id;
      _title.text = clip.title;
      _step = 2; // straight to criteria (Figma 04c)
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _cancel?.cancel();
    super.dispose();
  }

  // ── Step 1: pick ──

  Future<void> _pick(ImageSource source) async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final x = await ImagePicker().pickVideo(source: source, maxDuration: const Duration(minutes: 5));
      if (x == null) return;
      final file = File(x.path);
      final size = await file.length();
      if (size > _maxVideoMb * 1024 * 1024) {
        _snack('This clip is over $_maxVideoMb MB. Trim it and try again.');
        return;
      }
      final player = VideoPlayerController.file(file);
      var duration = Duration.zero;
      try {
        await player.initialize();
        duration = player.value.duration;
      } catch (_) {
        _snack('This file can’t be played. Choose an MP4 or MOV video.');
        return;
      } finally {
        await player.dispose();
      }
      File? thumb;
      try {
        final dir = await getTemporaryDirectory();
        final dest = '${dir.path}/valor_thumb_${DateTime.now().millisecondsSinceEpoch}.jpg';
        final ok = await FcNativeVideoThumbnail().saveThumbnailToFile(srcFile: x.path, destFile: dest, width: 720, height: 720, format: 'jpeg', quality: 82);
        if (ok) thumb = File(dest);
      } catch (_) {
        // The clip still uploads without a cover image.
      }
      setState(() {
        _clip = _LocalClip(file: file, name: x.name, duration: duration, sizeBytes: size, thumbnail: thumb);
        _idempotencyKey = null;
      });
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _snack(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  // ── Navigation ──

  bool _validate() {
    final errors = <String, String?>{};
    if (_step == 1) {
      if (_gameId == null) errors['game'] = 'Choose the game this clip is from';
      if (_title.text.trim().isEmpty) errors['title'] = 'Give your clip a title';
    }
    if (_step == 2 && _battle) {
      if (_weaponClass == null) errors['weapon'] = 'Choose a weapon class';
      if (_rank == null) errors['rank'] = 'Choose your rank';
    }
    setState(() => _errors
      ..clear()
      ..addAll(errors));
    return errors.isEmpty;
  }

  void _next() {
    FocusScope.of(context).unfocus();
    if (_step == 0 && _clip == null) return;
    if (!_validate()) return;
    setState(() {
      _step++;
      _failure = null;
    });
  }

  void _back() {
    if (_submitting) return;
    final first = _moveToBattle ? 2 : 0;
    if (_step > first) {
      setState(() {
        _step--;
        _failure = null;
      });
    } else {
      context.pop();
    }
  }

  void _goTo(int step) => setState(() {
        _step = step;
        _failure = null;
      });

  // ── Submit ──

  Future<void> _submit() async {
    if (_submitting) return;
    _idempotencyKey ??= newIdempotencyKey();
    setState(() {
      _submitting = true;
      _failure = null;
      _progress = 0;
    });
    final api = ref.read(apiClientProvider);
    try {
      if (_moveToBattle) {
        final entry = await api.post<Json>(
          '/v1/battles/entries',
          body: {'clipId': widget.existingClipId, 'weaponClass': _weaponClass, 'rank': _rank},
          headers: {'Idempotency-Key': _idempotencyKey!},
        );
        _done(entry: BattleEntry.fromJson(entry));
        return;
      }
      final clip = _clip!;
      _cancel = CancelToken();
      final form = FormData.fromMap({
        'video': await MultipartFile.fromFile(clip.file.path, filename: clip.name),
        if (clip.thumbnail != null) 'thumbnail': await MultipartFile.fromFile(clip.thumbnail!.path, filename: 'thumbnail.jpg'),
        'gameId': _gameId,
        'title': _title.text.trim(),
        if (_description.text.trim().isNotEmpty) 'description': _description.text.trim(),
        if (clip.duration.inSeconds > 0) 'durationSec': clip.duration.inSeconds.clamp(1, 600),
        if (_battle) 'battle': '{"weaponClass":"$_weaponClass","rank":"$_rank"}',
      });
      final data = await api.upload<Json>(
        '/v1/clips',
        form,
        headers: {'Idempotency-Key': _idempotencyKey!},
        cancelToken: _cancel,
        onProgress: (p) => mounted ? setState(() => _progress = p) : null,
      );
      final entry = data['battleEntry'] is Map ? BattleEntry.fromJson((data['battleEntry'] as Map).cast()) : null;
      _done(entry: entry, clip: FeedClip.fromJson((data['clip'] as Map).cast()));
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'INSUFFICIENT_CREDITS') {
        _idempotencyKey = null; // nothing happened; a later try is a new request
        ref.invalidate(walletProvider);
        await NoCreditsSheet.show(
          context,
          type: 'CHALLENGE',
          message: 'Entering a battle uses 1 Challenge Credit. Your clip wasn’t entered and nothing was deducted.',
          note: 'Posting to your gallery stays free.',
          returnLabel: 'Return to Review',
        );
      } else if (e.code == 'REQUEST_IN_PROGRESS') {
        setState(() => _failure = 'Your upload is still being processed. Wait a moment, then try again.');
      } else {
        if (e.code != 'NETWORK_ERROR' && e.code != 'UNKNOWN') _idempotencyKey = null;
        setState(() => _failure = e.isNetwork ? 'The connection dropped. Nothing was charged — try again.' : e.message);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _done({BattleEntry? entry, FeedClip? clip}) {
    refreshBattleData(ref);
    ref.invalidate(trendingClipsProvider);
    if (entry != null) {
      context.pushReplacement('/entries/${entry.id}');
      return;
    }
    _showPublished(clip);
  }

  Future<void> _showPublished(FeedClip? clip) async {
    await showValorSheet<void>(
      context,
      dismissible: false,
      builder: (sheet) => Column(
        children: [
          const SuccessMark(),
          const SizedBox(height: 16),
          const SheetHeading(title: 'Post published', message: 'Your clip is live in My Gallery.'),
          const SizedBox(height: 20),
          ValorButton(
            label: 'View Post',
            onPressed: clip?.videoUrl == null
                ? null
                : () {
                    Navigator.of(sheet).pop();
                    ClipPlayerScreen.open(context, url: clip!.videoUrl!, title: clip.title, poster: clip.thumbnailUrl);
                  },
          ),
          const SizedBox(height: 4),
          ValorButton(label: 'Back to My Gallery', variant: ValorButtonVariant.ghost, onPressed: () => Navigator.of(sheet).pop()),
        ],
      ),
    );
    if (!mounted) return;
    ref.read(shellTabProvider.notifier).go(4);
    context.pop();
  }

  // ── UI ──

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final padding = MediaQuery.paddingOf(context);
    final games = ref.watch(gameDetailsProvider).value ?? const <GameDetail>[];
    final game = games.where((g) => g.id == _gameId).firstOrNull;

    final Widget body = switch (_step) {
      0 => _StepClip(clip: _clip, picking: _picking, onPick: _pick, onClear: () => setState(() => _clip = null)),
      1 => _StepDetails(
          clip: _clip,
          games: games,
          gameId: _gameId,
          title: _title,
          description: _description,
          errors: _errors,
          onGame: (id) => setState(() {
            if (_gameId != id) {
              _weaponClass = null;
              _rank = null;
            }
            _gameId = id;
            _errors.remove('game');
          }),
          onClearError: (k) => setState(() => _errors.remove(k)),
        ),
      2 => _StepPublish(
          battle: _battle,
          moveToBattle: _moveToBattle,
          game: game,
          weaponClass: _weaponClass,
          rank: _rank,
          errors: _errors,
          onBattle: (v) => setState(() => _battle = v),
          onWeapon: (v) => setState(() {
            _weaponClass = v;
            _errors.remove('weapon');
          }),
          onRank: (v) => setState(() {
            _rank = v;
            _errors.remove('rank');
          }),
        ),
      _ => _StepReview(
          clip: _clip,
          existing: _existing,
          game: game,
          title: _title.text.trim(),
          description: _description.text.trim(),
          battle: _battle,
          weaponClass: _weaponClass,
          rank: _rank,
          moveToBattle: _moveToBattle,
          failure: _failure,
          onEdit: _goTo,
        ),
    };

    final (String title, String subtitle) = switch (_step) {
      0 => ('Choose your clip', 'Pick a recorded gameplay clip. You’ll decide how to publish it next.'),
      1 => ('Clip details', 'Add the game and a title. Battles only match clips from the same game.'),
      2 => _moveToBattle ? ('Move to battle', 'Set the battle criteria for this clip. It leaves your gallery until the battle ends.') : ('How should it go live?', 'Choose one. You’ll review everything before it’s published.'),
      _ => ('Review & publish', 'Check everything. Tap Edit to change a step.'),
    };

    final Widget action = switch (_step) {
      3 => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _SubmitButton(battle: _battle, submitting: _submitting, progress: _progress, moveToBattle: _moveToBattle, onPressed: _submit, failed: _failure != null),
            const SizedBox(height: 8),
            Text(_battle ? 'Uses 1 Challenge Credit.' : 'Free · goes to your gallery.', style: ValorText.caption.copyWith(color: t.textSecondary)),
          ],
        ),
      _ => ValorButton(label: 'Continue', onPressed: (_step == 0 && _clip == null) ? null : _next),
    };

    return PopScope(
      canPop: !_submitting && _step == (_moveToBattle ? 2 : 0),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: t.bg,
        resizeToAvoidBottomInset: true,
        body: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned(left: 60, top: 230, width: 420, height: 380, child: SvgPicture.asset('assets/images/ambient-top-left.svg', fit: BoxFit.fill, colorFilter: context.tokens.ambientFilter('ambient-top-left'))),
                  Positioned.fill(
                    child: SingleChildScrollView(
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: EdgeInsets.fromLTRB(16, padding.top + 56 + 16, 16, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (!_moveToBattle) ...[_StepProgress(step: _step), const SizedBox(height: 24)],
                          Text(title, style: ValorText.screenTitle.copyWith(color: t.textPrimary)),
                          const SizedBox(height: 8),
                          Text(subtitle, style: ValorText.body.copyWith(color: t.textSecondary)),
                          const SizedBox(height: 24),
                          AnimatedSwitcher(duration: const Duration(milliseconds: 220), child: KeyedSubtree(key: ValueKey(_step), child: body)),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: FlowTopBar(
                      filled: true,
                      title: _moveToBattle ? 'Battle entry' : 'Upload clip',
                      trailing: _moveToBattle ? null : 'Step ${_step + 1} of 4',
                      onBack: _back,
                    ),
                  ),
                ],
              ),
            ),
            ActionBar(children: [action]),
          ],
        ),
      ),
    );
  }
}

class _StepProgress extends StatelessWidget {
  const _StepProgress({required this.step});

  final int step;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      label: 'Step ${step + 1} of 4: ${_steps[step]}',
      child: Row(
        children: [
          for (var i = 0; i < _steps.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    height: 4,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(2),
                      gradient: i <= step ? LinearGradient(colors: [t.ctaStart, t.ctaMid]) : null,
                      color: i <= step ? null : t.borderSubtle,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(_steps[i], style: ValorText.caption.copyWith(color: i == step ? t.textPrimary : t.textMuted, fontWeight: i == step ? FontWeight.w600 : FontWeight.w500)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Step 1 ──

class _StepClip extends StatelessWidget {
  const _StepClip({required this.clip, required this.picking, required this.onPick, required this.onClear});

  final _LocalClip? clip;
  final bool picking;
  final ValueChanged<ImageSource> onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    if (clip == null) {
      // Figma 02a — empty state
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(32), border: Border.all(color: t.glassStroke)),
        child: CustomPaint(
          painter: _DashedRRect(color: t.accentStroke, radius: 24),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 40, 24, 28),
            child: Column(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(color: t.accentTint, borderRadius: BorderRadius.circular(20), border: Border.all(color: t.accentStroke)),
                  child: Icon(Icons.video_library_outlined, size: 32, color: t.accentSecondary),
                ),
                const SizedBox(height: 14),
                Text('Choose a gameplay clip', style: ValorText.cardTitle.copyWith(color: t.textPrimary)),
                const SizedBox(height: 8),
                Text('Pick a recorded clip from your device’s gallery.', textAlign: TextAlign.center, style: ValorText.secondary.copyWith(color: t.textSecondary)),
                const SizedBox(height: 20),
                ValorButton(label: picking ? 'Opening…' : 'Choose from gallery', loading: picking, onPressed: () => onPick(ImageSource.gallery)),
                const SizedBox(height: 8),
                ValorButton(label: 'Record a clip', variant: ValorButtonVariant.secondary, onPressed: picking ? null : () => onPick(ImageSource.camera)),
                const SizedBox(height: 14),
                Text('MP4 or MOV · up to $_maxVideoMb MB · up to 5 minutes', style: ValorText.caption.copyWith(color: t.textMuted)),
              ],
            ),
          ),
        ),
      );
    }

    // Figma 02 — selected
    final c = clip!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 300,
          child: Stack(
            children: [
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(32),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      c.thumbnail != null ? Image.file(c.thumbnail!, fit: BoxFit.cover) : ColoredBox(color: t.surfaceRaised),
                      const DecoratedBox(
                        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0.45, 1], colors: [Color(0x00070611), Color(0xE6070611)])),
                      ),
                      GestureDetector(onTap: () => ClipPlayerScreen.open(context, url: c.file.uri.toString(), title: c.name), child: const Center(child: PlayBadge(size: 52))),
                      Positioned(
                        left: 16,
                        top: 16,
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
                          decoration: BoxDecoration(color: const Color(0x99090811), borderRadius: BorderRadius.circular(12)),
                          child: Row(children: [Icon(Icons.check_circle_rounded, size: 16, color: t.successText), const SizedBox(width: 6), Text('Selected', style: ValorText.caption.copyWith(color: t.onMedia))]),
                        ),
                      ),
                      Positioned(
                        left: 18,
                        right: 80,
                        bottom: 18,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ValorText.label.copyWith(color: t.onMedia)),
                            Text('${formatMinSec(c.duration).padLeft(5, '0')} · ${(c.sizeBytes / 1024 / 1024).toStringAsFixed(1)} MB · From your gallery', style: ValorText.caption.copyWith(color: t.onMediaSecondary)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                right: 12,
                bottom: 12,
                child: Material(
                  color: t.surfaceRaised,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: t.borderSubtle)),
                  child: InkWell(
                    onTap: picking ? null : () => onPick(ImageSource.gallery),
                    borderRadius: BorderRadius.circular(14),
                    child: SizedBox(width: 48, height: 48, child: Icon(Icons.swap_horiz_rounded, color: t.textPrimary, semanticLabel: 'Choose another clip')),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text('Tap the clip to preview it. Use the swap button to pick another one.', style: ValorText.caption.copyWith(color: t.textMuted)),
      ],
    );
  }
}

class _DashedRRect extends CustomPainter {
  _DashedRRect({required this.color, required this.radius});
  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final metric in path.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 12) {
        canvas.drawPath(metric.extractPath(d, d + 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRRect old) => old.color != color;
}

/// Small file card at the top of steps 2–4.
class _FileCard extends StatelessWidget {
  const _FileCard({this.clip});

  final _LocalClip? clip;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final name = clip?.name ?? '';
    final dur = clip?.duration ?? Duration.zero;
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(24), border: Border.all(color: t.glassStroke)),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              width: 112,
              height: 70,
              child: clip?.thumbnail != null ? Image.file(clip!.thumbnail!, fit: BoxFit.cover) : const NetImage(null),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ValorText.label.copyWith(color: t.textPrimary)),
                const SizedBox(height: 2),
                Text(formatMinSec(dur).padLeft(5, '0'), style: ValorText.caption.copyWith(color: t.textMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Step 2 ──

class _StepDetails extends StatelessWidget {
  const _StepDetails({
    required this.clip,
    required this.games,
    required this.gameId,
    required this.title,
    required this.description,
    required this.errors,
    required this.onGame,
    required this.onClearError,
  });

  final _LocalClip? clip;
  final List<GameDetail> games;
  final String? gameId;
  final TextEditingController title;
  final TextEditingController description;
  final Map<String, String?> errors;
  final ValueChanged<String> onGame;
  final ValueChanged<String> onClearError;

  @override
  Widget build(BuildContext context) {
    final names = {for (final g in games) g.name: g.id};
    final current = games.where((g) => g.id == gameId).firstOrNull?.name;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FileCard(clip: clip),
        const SizedBox(height: 24),
        SelectField(
          label: 'Game',
          value: current,
          hint: 'Choose the game',
          options: names.keys.toList(),
          helper: 'Required for battle matching',
          error: errors['game'],
          onChanged: (name) => onGame(names[name]!),
        ),
        const SizedBox(height: 16),
        ValorTextField(
          label: 'Clip title',
          hint: 'Held the gate alone for the final push',
          helper: 'Shown with your clip',
          controller: title,
          error: errors['title'],
          textInputAction: TextInputAction.next,
          onChanged: (_) => onClearError('title'),
        ),
        const SizedBox(height: 12),
        ValorTextField(
          label: 'Description (optional)',
          hint: 'Add context for viewers',
          helper: 'Optional',
          controller: description,
          textInputAction: TextInputAction.done,
        ),
      ],
    );
  }
}

// ── Step 3 ──

class _StepPublish extends ConsumerWidget {
  const _StepPublish({
    required this.battle,
    required this.moveToBattle,
    required this.game,
    required this.weaponClass,
    required this.rank,
    required this.errors,
    required this.onBattle,
    required this.onWeapon,
    required this.onRank,
  });

  final bool battle;
  final bool moveToBattle;
  final GameDetail? game;
  final String? weaponClass;
  final String? rank;
  final Map<String, String?> errors;
  final ValueChanged<bool> onBattle;
  final ValueChanged<String> onWeapon;
  final ValueChanged<String> onRank;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final challenge = ref.watch(walletProvider).value?.challenge;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!moveToBattle) ...[
          SizedBox(
            height: 224,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _OptionCard(selected: !battle, icon: Icons.photo_outlined, title: 'Publish as post', body: 'Goes to your profile as a regular clip.', onTap: () => onBattle(false))),
                const SizedBox(width: 16),
                Expanded(child: _OptionCard(selected: battle, svgIcon: 'flash', title: 'Enter 1v1 battle', body: 'Auto-matched with a same-game clip. Anonymous 24h vote.', onTap: () => onBattle(true))),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          alignment: Alignment.topCenter,
          child: !battle
              ? Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(24), border: Border.all(color: t.glassStroke)),
                  child: Row(
                    children: [
                      Icon(Icons.public_rounded, color: t.accentSecondary),
                      const SizedBox(width: 12),
                      Expanded(child: Text('Your clip shows on your profile and in the feed, with your name. Free.', style: ValorText.secondary.copyWith(color: t.textSecondary))),
                    ],
                  ),
                )
              : Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(24), border: Border.all(color: t.glassStroke)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(color: t.accentTint, borderRadius: BorderRadius.circular(12)),
                            child: Center(child: VIcon('game', size: 22, color: t.accentSecondary)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Battle criteria', style: ValorText.cardTitle.copyWith(color: t.textPrimary)),
                                Text('${game?.name ?? 'Game'} · fields set by VALOR for this game', style: ValorText.caption.copyWith(color: t.textSecondary)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SelectField(label: 'Weapon class', value: weaponClass, options: game?.weaponClasses ?? const [], error: errors['weapon'], onChanged: onWeapon),
                      const SizedBox(height: 14),
                      SelectField(label: 'Your rank', value: rank, options: game?.ranks ?? const [], error: errors['rank'], helper: 'You’re matched with the same game, weapon class and rank.', onChanged: onRank),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          VIcon('flash', size: 18, color: t.accentSecondary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              challenge == null ? 'Uses 1 Challenge Credit.' : 'Uses 1 Challenge Credit · you have ${challenge.total}',
                              style: ValorText.secondary.copyWith(color: challenge != null && challenge.total == 0 ? ValorTokens.error : t.textSecondary),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({required this.selected, this.icon, this.svgIcon, required this.title, required this.body, required this.onTap});

  final bool selected;
  final IconData? icon;
  final String? svgIcon;
  final String title;
  final String body;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      selected: selected,
      button: true,
      label: '$title. $body',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: selected ? [context.tokens.hero1, context.tokens.hero2] : [context.tokens.cardTop, context.tokens.cardBottom],
            ),
            border: Border.all(color: selected ? t.accentSecondary : t.glassStroke, width: selected ? 1.5 : 1),
            boxShadow: selected ? [BoxShadow(color: t.accent.withValues(alpha: 0.35), blurRadius: 24, offset: const Offset(0, 10))] : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Align(
                alignment: Alignment.topRight,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? t.accent : Colors.transparent,
                    border: Border.all(color: selected ? t.accent : t.textMuted, width: 1.5),
                  ),
                  child: selected ? Icon(Icons.check_rounded, size: 16, color: t.onAccent) : null,
                ),
              ),
              const Spacer(),
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: selected ? t.accent.withValues(alpha: 0.35) : t.surfaceRaised, borderRadius: BorderRadius.circular(14)),
                child: Center(child: svgIcon != null ? VIcon(svgIcon!, color: t.textPrimary) : Icon(icon, color: t.textPrimary)),
              ),
              const SizedBox(height: 12),
              Text(title, style: ValorText.cardTitle.copyWith(color: t.textPrimary)),
              const SizedBox(height: 4),
              Text(body, style: ValorText.caption.copyWith(color: t.textSecondary)),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Step 4 ──

class _StepReview extends StatelessWidget {
  const _StepReview({
    required this.clip,
    required this.existing,
    required this.game,
    required this.title,
    required this.description,
    required this.battle,
    required this.weaponClass,
    required this.rank,
    required this.moveToBattle,
    required this.failure,
    required this.onEdit,
  });

  final _LocalClip? clip;
  final FeedClip? existing;
  final GameDetail? game;
  final String title;
  final String description;
  final bool battle;
  final String? weaponClass;
  final String? rank;
  final bool moveToBattle;
  final String? failure;
  final ValueChanged<int> onEdit;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final dur = clip?.duration ?? Duration(seconds: existing?.durationSec ?? 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (failure != null) ...[
          ValorBanner(title: battle ? 'Battle entry not sent' : 'Post not published', message: failure),
          const SizedBox(height: 16),
        ],
        ClipRRect(
          borderRadius: BorderRadius.circular(32),
          child: SizedBox(
            height: 210,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                clip?.thumbnail != null ? Image.file(clip!.thumbnail!, fit: BoxFit.cover) : NetImage(existing?.thumbnailUrl),
                const DecoratedBox(
                  decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0.3, 1], colors: [Color(0x00070611), Color(0xE6070611)])),
                ),
                Positioned(left: 14, top: 14, child: _GlassTag(icon: VIcon('game', size: 16, color: t.onMedia), text: game?.name ?? '')),
                Positioned(right: 14, top: 14, child: _GlassTag(icon: VIcon(battle ? 'flash' : 'profile-circle', size: 16, color: t.onMedia), text: battle ? '1v1 Blind Battle' : 'Post')),
                Positioned(left: 16, right: 16, bottom: 16, child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: ValorText.sectionTitle.copyWith(color: t.onMedia))),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (!moveToBattle) _ReviewRow(label: 'Clip', value: '${clip?.name ?? ''} · ${formatMinSec(dur).padLeft(5, '0')}', onEdit: () => onEdit(0)),
        _ReviewRow(label: 'Game', value: game?.name ?? '—', onEdit: moveToBattle ? null : () => onEdit(1)),
        _ReviewRow(label: 'Title', value: title, onEdit: moveToBattle ? null : () => onEdit(1)),
        if (!moveToBattle) _ReviewRow(label: 'Description', value: description.isEmpty ? 'Not added' : description, onEdit: () => onEdit(1)),
        _ReviewRow(label: 'Publishing', value: battle ? 'Enter 1v1 battle' : 'Publish as post', onEdit: moveToBattle ? null : () => onEdit(2)),
        if (battle) _ReviewRow(label: 'Battle criteria', value: '${weaponClass ?? '—'} · ${rank ?? '—'}', onEdit: () => onEdit(2), last: true),
        if (battle) ...[
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.visibility_off_outlined, size: 18, color: t.textSecondary),
              const SizedBox(width: 10),
              Expanded(child: Text('Your clip stays anonymous and leaves your public gallery until the battle ends. If no opponent is found in time, your Challenge Credit is refunded.', style: ValorText.caption.copyWith(color: t.textSecondary))),
            ],
          ),
        ],
      ],
    );
  }
}

class _GlassTag extends StatelessWidget {
  const _GlassTag({required this.icon, required this.text});
  final Widget icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(8, 6, 10, 6),
        decoration: BoxDecoration(color: const Color(0x99090811), borderRadius: BorderRadius.circular(10)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [icon, const SizedBox(width: 6), Text(text, style: ValorText.caption.copyWith(color: context.tokens.onMedia))]),
      );
}

class _ReviewRow extends StatelessWidget {
  const _ReviewRow({required this.label, required this.value, this.onEdit, this.last = false});

  final String label;
  final String value;
  final VoidCallback? onEdit;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: t.borderSubtle))),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: ValorText.caption.copyWith(color: t.textMuted)),
                const SizedBox(height: 2),
                Text(value, style: ValorText.label.copyWith(color: t.textPrimary)),
              ],
            ),
          ),
          if (onEdit != null)
            TextButton.icon(
              onPressed: onEdit,
              icon: Icon(Icons.edit_outlined, size: 16, color: t.accentText),
              label: Text('Edit', style: ValorText.label.copyWith(color: t.accentText)),
            ),
        ],
      ),
    );
  }
}

/// Primary submit with the upload progress drawn inside the button.
class _SubmitButton extends StatelessWidget {
  const _SubmitButton({required this.battle, required this.submitting, required this.progress, required this.moveToBattle, required this.onPressed, required this.failed});

  final bool battle;
  final bool submitting;
  final double progress;
  final bool moveToBattle;
  final VoidCallback onPressed;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final label = failed ? 'Try again' : (battle ? 'Enter Battle' : 'Publish Post');
    if (!submitting) {
      return Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(t.radiusControl),
            child: Ink(
              height: 48,
              decoration: BoxDecoration(gradient: t.ctaGradient, borderRadius: BorderRadius.circular(t.radiusControl)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (battle) ...[VIcon('flash', size: 20, color: t.onAccent), const SizedBox(width: 8)],
                  Text(label, style: ValorText.label.copyWith(color: t.onAccent)),
                ],
              ),
            ),
          ),
        ),
      );
    }
    final uploading = !moveToBattle && progress < 1;
    final text = uploading ? 'Uploading ${(progress * 100).round()}%' : (battle ? 'Entering battle…' : 'Publishing…');
    return Semantics(
      liveRegion: true,
      label: text,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(t.radiusControl),
        child: SizedBox(
          height: 48,
          child: Stack(
            children: [
              Positioned.fill(child: ColoredBox(color: t.disabledSurface)),
              Positioned.fill(
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: uploading ? progress.clamp(0.02, 1.0) : 1,
                  child: DecoratedBox(decoration: BoxDecoration(gradient: t.ctaGradient)),
                ),
              ),
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: t.onAccent)),
                    const SizedBox(width: 10),
                    Text(text, style: ValorText.label.copyWith(color: t.onAccent)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
