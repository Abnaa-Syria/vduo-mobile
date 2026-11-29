import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show ImageFilter;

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
import '../../core/theme/vduo_tokens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../ui/vduo_button.dart';
import '../../ui/vduo_chrome.dart';
import '../../ui/vduo_sheets.dart';
import '../../ui/vduo_text_field.dart';
import '../../ui/vduo_widgets.dart';
import '../auth/auth_controller.dart';
import '../battles/clip_player_screen.dart';

const _maxVideoMb = 200;
const _steps = ['Clip', 'Details', 'Publish', 'Review'];
const _successGreen = Color(0xFF4CC49A);
const _glass = Color(0x99090811);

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
        final dest = '${dir.path}/vduo_thumb_${DateTime.now().millisecondsSinceEpoch}.jpg';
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
    setState(
      () => _errors
        ..clear()
        ..addAll(errors),
    );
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
        final entry = await api.post<Json>('/v1/battles/entries', body: {'clipId': widget.existingClipId, 'weaponClass': _weaponClass, 'rank': _rank}, headers: {'Idempotency-Key': _idempotencyKey!});
        _done(entry: BattleEntry.fromJson(entry));
        return;
      }
      final clip = _clip!;
      _cancel = CancelToken();
      Future<FormData> buildForm() async => FormData.fromMap({
        'video': await MultipartFile.fromFile(clip.file.path, filename: clip.name),
        if (clip.thumbnail != null) 'thumbnail': await MultipartFile.fromFile(clip.thumbnail!.path, filename: 'thumbnail.jpg'),
        'gameId': _gameId,
        'title': _title.text.trim(),
        if (_description.text.trim().isNotEmpty) 'description': _description.text.trim(),
        if (clip.duration.inSeconds > 0) 'durationSec': clip.duration.inSeconds.clamp(1, 600),
        if (_battle) 'battle': '{"weaponClass":"$_weaponClass","rank":"$_rank"}',
      });
      final data = await api.upload<Json>('/v1/clips', buildForm, headers: {'Idempotency-Key': _idempotencyKey!}, cancelToken: _cancel, onProgress: (p) => mounted ? setState(() => _progress = p) : null);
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
        final network = _battle ? 'Your clip wasn’t entered and no Challenge Credit was used. Check your connection and try again.' : 'Nothing was posted. Check your connection and try again.';
        setState(() => _failure = e.isNetwork ? network : e.message);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _done({BattleEntry? entry, FeedClip? clip}) {
    refreshBattleData(ref);
    ref.invalidate(trendingClipsProvider);
    if (entry != null) {
      // 06c: entered from the gallery → the waiting screen offers "View my gallery".
      context.pushReplacement('/entries/${entry.id}${_moveToBattle ? '?from=gallery' : ''}');
      return;
    }
    _showPublished(clip);
  }

  Future<void> _showPublished(FeedClip? clip) async {
    await showVduoSheet<void>(
      context,
      dismissible: false,
      builder: (sheet) => Column(
        children: [
          const SuccessMark(),
          const SizedBox(height: 14),
          const SheetHeading(title: 'Post published', message: 'Your clip is live in My Gallery.'),
          const SizedBox(height: 14),
          VduoButton(
            label: 'View Post',
            onPressed: clip?.videoUrl == null
                ? null
                : () {
                    Navigator.of(sheet).pop();
                    ClipPlayerScreen.open(context, url: clip!.videoUrl!, title: clip.title, poster: clip.thumbnailUrl);
                  },
          ),
          const SizedBox(height: 14),
          VduoButton(label: 'Back to My Gallery', variant: VduoButtonVariant.ghost, onPressed: () => Navigator.of(sheet).pop()),
        ],
      ),
    );
    if (!mounted) return;
    // Leave the upload flow for the Profile tab (gallery), wherever it was opened from.
    ref.read(shellTabProvider.notifier).go(4);
    context.go('/');
  }

  // ── UI ──

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final padding = MediaQuery.paddingOf(context);
    final games = ref.watch(gameDetailsProvider).value ?? const <GameDetail>[];
    final game = games.where((g) => g.id == _gameId).firstOrNull;
    final challenge = ref.watch(walletProvider).value?.challenge;

    final Widget body = switch (_step) {
      0 => _StepClip(clip: _clip, picking: _picking, onPick: _pick),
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
        description: _moveToBattle ? (_existing?.description ?? '').trim() : _description.text.trim(),
        battle: _battle,
        weaponClass: _weaponClass,
        rank: _rank,
        moveToBattle: _moveToBattle,
        failure: _failure,
        onEdit: _goTo,
      ),
    };

    final existingLine = _existing == null ? '' : '${_existing!.title} · ${game?.name ?? _existing!.game.name} · ${formatMinSec(Duration(seconds: _existing!.durationSec ?? 0))}. ';
    final (String title, String subtitle) = switch (_step) {
      0 => ('Choose your clip', 'Pick a recorded gameplay clip. You’ll decide how to publish it next.'),
      1 => ('Clip details', 'Add the game and a title. Battles only match clips from the same game.'),
      2 =>
        _moveToBattle ? ('Enter this clip in a battle', '${existingLine}Check the battle criteria first.') : ('How should it go live?', 'Choose one. You’ll review everything before it’s published.'),
      _ => _moveToBattle ? ('Review & enter', 'This clip is already in your gallery. Nothing is re-uploaded.') : ('Review & publish', 'Check everything. Tap Edit to change a step.'),
    };

    Widget caption(String text, {Color? color}) => Text(
      text,
      textAlign: TextAlign.center,
      style: VduoText.caption.copyWith(color: color ?? t.textMuted),
    );

    final Widget action = switch (_step) {
      0 when _clip == null => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const VduoButton(label: 'Continue', onPressed: null),
          const SizedBox(height: 8),
          caption('Choose a clip to continue'),
        ],
      ),
      3 => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _SubmitButton(battle: _battle, submitting: _submitting, progress: _progress, moveToBattle: _moveToBattle, onPressed: _submit, failed: _failure != null),
          const SizedBox(height: 8),
          _battle
              ? caption(
                  challenge == null ? 'Uses 1 Challenge Credit.' : 'Uses 1 Challenge Credit · you have ${challenge.total}',
                  color: challenge != null && challenge.total == 0 ? VduoTokens.error : null,
                )
              : caption('Free and unlimited · goes straight to My Gallery'),
        ],
      ),
      2 when !_battle => VduoButton(label: 'Review post', onPressed: _next),
      _ => VduoButton(label: 'Continue', onPressed: _next),
    };

    // Figma ambient light moves with the step (02/02a · 03 · 04/04a/04c · 05/05f).
    final glow = switch (_step) {
      0 => const Rect.fromLTWH(60, 230, 420, 380),
      1 => const Rect.fromLTWH(-120, 120, 380, 320),
      2 => const Rect.fromLTWH(140, 210, 380, 360),
      _ => const Rect.fromLTWH(-100, 200, 420, 360),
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
                  Positioned.fromRect(
                    rect: glow,
                    child: SvgPicture.asset('assets/images/ambient-top-left.svg', fit: BoxFit.fill, colorFilter: t.ambientFilter('ambient-top-left')),
                  ),
                  Positioned.fill(
                    child: SingleChildScrollView(
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: EdgeInsets.fromLTRB(16, padding.top + 56 + 16, 16, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (!_moveToBattle) ...[_StepProgress(step: _step), const SizedBox(height: 24)],
                          Text(title, style: VduoText.screenTitle.copyWith(color: t.textPrimary)),
                          const SizedBox(height: 8),
                          Text(subtitle, style: VduoText.body.copyWith(color: t.textSecondary)),
                          const SizedBox(height: 24),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            child: KeyedSubtree(key: ValueKey(_step), child: body),
                          ),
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
                      title: _moveToBattle ? 'Move to Battle' : 'Upload clip',
                      trailing: _moveToBattle ? (_step >= 3 ? 'Review' : 'From gallery') : 'Step ${_step + 1} of 4',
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
                      gradient: i == step ? t.ctaGradient : null,
                      color: i < step ? t.accentSecondary : (i == step ? null : t.borderSubtle),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(_steps[i], style: VduoText.caption.copyWith(color: i < step ? t.textSecondary : (i == step ? t.textPrimary : t.textMuted))),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Shapes ──

/// A rounded rect with a square socket carved out of one corner (Figma option cards, selected clip).
/// The path is built for a top-right socket and mirrored for the others, so [tl] / [bl] / [br] are the
/// radii in that top-right frame.
typedef _Shape = ({Size notch, bool mirrorX, bool mirrorY, double tl, double bl, double br});

Path _socketPath(Size s, _Shape shape) {
  const a = 16.0, b = 20.0; // socket corner radii
  final w = s.width, h = s.height, nh = shape.notch.height;
  final x = w - shape.notch.width;
  final p = Path()
    ..moveTo(shape.tl, 0)
    ..lineTo(x - a, 0)
    ..arcToPoint(Offset(x, a), radius: const Radius.circular(a))
    ..lineTo(x, nh - a)
    ..arcToPoint(Offset(x + a, nh), radius: const Radius.circular(a), clockwise: false)
    ..lineTo(w - b, nh)
    ..arcToPoint(Offset(w, nh + b), radius: const Radius.circular(b))
    ..lineTo(w, h - shape.br)
    ..arcToPoint(Offset(w - shape.br, h), radius: Radius.circular(shape.br))
    ..lineTo(shape.bl, h)
    ..arcToPoint(Offset(0, h - shape.bl), radius: Radius.circular(shape.bl))
    ..lineTo(0, shape.tl)
    ..arcToPoint(Offset(shape.tl, 0), radius: Radius.circular(shape.tl))
    ..close();
  if (!shape.mirrorX && !shape.mirrorY) return p;
  final sx = shape.mirrorX ? -1.0 : 1.0, sy = shape.mirrorY ? -1.0 : 1.0;
  return p.transform(Float64List.fromList([sx, 0, 0, 0, 0, sy, 0, 0, 0, 0, 1, 0, shape.mirrorX ? w : 0, shape.mirrorY ? h : 0, 0, 1]));
}

class _SocketClipper extends CustomClipper<Path> {
  _SocketClipper(this.shape);
  final _Shape shape;

  @override
  Path getClip(Size size) => _socketPath(size, shape);

  @override
  bool shouldReclip(_SocketClipper old) => old.shape != shape;
}

/// Paints a socket shape as a Signature surface (gradient, glows, rim, bloom) or a content surface.
class _SocketPainter extends CustomPainter {
  _SocketPainter(this.t, this.shape, {required this.signature, this.shadow = true, this.fill = true, this.stroke = true});

  final VduoTokens t;
  final _Shape shape;
  final bool signature;
  final bool shadow;
  final bool fill;
  final bool stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final path = _socketPath(size, shape);
    if (shadow) {
      if (signature) {
        canvas.drawPath(
          path.shift(const Offset(0, 18)),
          Paint()
            ..color = const Color(0x427C3AED)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 20),
        );
        canvas.drawPath(
          path.shift(const Offset(0, 8)),
          Paint()
            ..color = const Color(0x80000000)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
        );
      } else {
        canvas.drawPath(
          path.shift(const Offset(0, 12)),
          Paint()
            ..color = const Color(0x73000000)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
        );
      }
    }
    if (fill) {
      canvas.save();
      canvas.clipPath(path);
      if (signature) {
        canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(begin: const Alignment(-0.9, -1), end: const Alignment(0.7, 1), colors: [t.signature1, t.signature2, t.signature3], stops: const [0, 0.58, 1]).createShader(rect),
        );
        paintSignatureGlows(canvas, rect);
        canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [t.accentSecondary.withValues(alpha: 0.30), t.accentSecondary.withValues(alpha: 0), const Color(0x003548A2), const Color(0x733548A2)],
              stops: const [0, 0.2, 0.72, 1],
            ).createShader(rect),
        );
      } else {
        canvas.drawRect(rect, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [t.cardTop, t.cardBottom]).createShader(rect));
        canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: const Alignment(0, -0.55),
              colors: [t.accentSecondary.withValues(alpha: 0.10), t.accentSecondary.withValues(alpha: 0)],
            ).createShader(rect),
        );
      }
      canvas.restore();
    }
    if (stroke) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = signature ? 1.2 : 1;
      if (signature) {
        paint.shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0, 0.42, 1],
          colors: [const Color(0xFFD9C4FF).withValues(alpha: 0.55), t.accentSecondary.withValues(alpha: 0.04), const Color(0xFF3548A2).withValues(alpha: 0.40)],
        ).createShader(rect);
      } else {
        paint.color = t.rimStart;
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_SocketPainter old) => old.t != t || old.shape != shape || old.signature != signature || old.shadow != shadow || old.fill != fill || old.stroke != stroke;
}

/// Figma glass tag over media: rgba(9,8,17,.6) + blur 5, padding 10/5, radius 10, icon 14.
class _GlassTag extends StatelessWidget {
  const _GlassTag({required this.icon, required this.text});
  final Widget icon;
  final String text;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(10),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 2.5, sigmaY: 2.5),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        color: _glass,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            icon,
            const SizedBox(width: 6),
            Text(text, style: VduoText.caption.copyWith(color: context.tokens.onMedia)),
          ],
        ),
      ),
    ),
  );
}

// ── Step 1 ──

class _StepClip extends StatelessWidget {
  const _StepClip({required this.clip, required this.picking, required this.onPick});

  final _LocalClip? clip;
  final bool picking;
  final ValueChanged<ImageSource> onPick;

  static const _media = (notch: Size(58, 58), mirrorX: false, mirrorY: true, tl: 36.0, bl: 36.0, br: 36.0);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    if (clip == null) {
      // Figma 02a — empty state on the Signature surface.
      return SizedBox(
        height: 300,
        width: double.infinity,
        child: SignatureSurface(
          radius: 36,
          child: Padding(
            padding: const EdgeInsets.all(10.8),
            child: CustomPaint(
              painter: _DashedRRect(color: t.accentStroke, radius: 26),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 13.2),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(color: t.accentTint, borderRadius: BorderRadius.circular(22)),
                        child: Center(child: VIcon('video-add', size: 32, color: t.accentSecondary)),
                      ),
                      const SizedBox(height: 12),
                      Text('Choose a gameplay clip', style: VduoText.cardTitle.copyWith(color: t.textPrimary)),
                      const SizedBox(height: 12),
                      Text(
                        'Pick a recorded clip from your device’s gallery.',
                        textAlign: TextAlign.center,
                        style: VduoText.secondary.copyWith(color: t.textSecondary),
                      ),
                      const SizedBox(height: 12),
                      Center(
                        child: VduoButton(label: picking ? 'Opening…' : 'Open Gallery', icon: 'gallery', expand: false, loading: picking, onPressed: () => onPick(ImageSource.gallery)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    // Figma 02 — selected: Signature silhouette with the replace button in a bottom-right socket.
    final c = clip!;
    return SizedBox(
      height: 300,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _SocketPainter(t, _media, signature: true, fill: false, stroke: false),
              foregroundPainter: _SocketPainter(t, _media, signature: true, fill: false, shadow: false),
              child: ClipPath(
                clipper: _SocketClipper(_media),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    c.thumbnail != null ? Image.file(c.thumbnail!, fit: BoxFit.cover) : ColoredBox(color: t.surfaceRaised),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0.45, 1], colors: [Color(0x00070611), Color(0xE6070611)]),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => ClipPlayerScreen.open(context, url: c.file.uri.toString(), title: c.name),
                      child: const Center(child: PlayBadge(size: 52)),
                    ),
                    Positioned(
                      left: 16,
                      top: 16,
                      child: _GlassTag(
                        icon: const VIcon('tick-circle-bold', size: 14, color: _successGreen),
                        text: 'Selected',
                      ),
                    ),
                    Positioned(
                      left: 18,
                      right: 72,
                      bottom: 20,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: VduoText.label.copyWith(color: t.onMedia),
                          ),
                          Text('${formatMinSec(c.duration).padLeft(5, '0')} · From your gallery', style: VduoText.caption.copyWith(color: t.onMediaSecondary)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            right: 10,
            bottom: 10,
            child: Material(
              color: t.surfaceRaised,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: t.borderSubtle),
              ),
              child: InkWell(
                onTap: picking ? null : () => onPick(ImageSource.gallery),
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Center(
                    child: VIcon('video-add', size: 24, color: t.textPrimary, semantic: 'Choose another clip'),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DashedRRect extends CustomPainter {
  _DashedRRect({required this.color, required this.radius});
  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(0.6), Radius.circular(radius)));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (final metric in path.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 12) {
        canvas.drawPath(metric.extractPath(d, d + 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRRect old) => old.color != color || old.radius != radius;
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
    return ContentCard(
      anchor: Corner.bottomLeft,
      padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.only(topLeft: Radius.circular(22), topRight: Radius.circular(10), bottomRight: Radius.circular(10), bottomLeft: Radius.circular(6)),
            child: SizedBox(
              width: 112,
              height: 72,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  clip?.thumbnail != null ? Image.file(clip!.thumbnail!, fit: BoxFit.cover) : const NetImage(null),
                  Center(child: VIcon('video-play-bold', size: 24, color: t.onMedia)),
                ],
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: VduoText.label.copyWith(color: t.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(formatMinSec(dur).padLeft(5, '0'), style: VduoText.caption.copyWith(color: t.textMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Figma "Text Field · Select": chevron-down 20, 16px padding both sides, opens a list sheet.
class _SelectField extends StatelessWidget {
  const _SelectField({required this.label, required this.value, required this.options, required this.onChanged, this.hint = 'Choose', this.helper, this.error});

  final String label;
  final String? value;
  final List<String> options;
  final ValueChanged<String> onChanged;
  final String hint;
  final String? helper;
  final String? error;

  Future<void> _open(BuildContext context) async {
    final picked = await showVduoSheet<String>(
      context,
      builder: (context) {
        final t = context.tokens;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              label,
              textAlign: TextAlign.center,
              style: VduoText.sectionTitle.copyWith(color: t.textPrimary),
            ),
            const SizedBox(height: 12),
            for (final o in options)
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => Navigator.of(context).pop(o),
                child: Container(
                  height: 52,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  margin: const EdgeInsets.only(bottom: 6),
                  decoration: BoxDecoration(
                    color: o == value ? t.accentTint : const Color(0x40090811),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: o == value ? t.accentStroke : t.glassStroke),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(o, style: VduoText.body.copyWith(color: t.textPrimary)),
                      ),
                      if (o == value) VIcon('tick-circle-bold', size: 20, color: t.accentSecondary),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final hasError = error != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: VduoText.label.copyWith(color: t.textSecondary)),
        const SizedBox(height: 8),
        Semantics(
          button: true,
          label: '$label: ${value ?? hint}',
          excludeSemantics: true,
          child: InkWell(
            onTap: options.isEmpty ? null : () => _open(context),
            borderRadius: BorderRadius.circular(t.radiusControl),
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(t.radiusControl),
                border: Border.all(color: hasError ? VduoTokens.error : t.borderControl, width: hasError ? 1.5 : 1),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      value ?? hint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: VduoText.body.copyWith(color: value == null ? t.textMuted : t.textPrimary),
                    ),
                  ),
                  const SizedBox(width: 12),
                  VIcon('chevron-down', size: 20, color: t.textSecondary),
                ],
              ),
            ),
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1, right: 6),
                child: VIcon('danger', size: 15, color: VduoTokens.error),
              ),
              Expanded(
                child: Text(error!, style: VduoText.caption.copyWith(color: VduoTokens.error)),
              ),
            ],
          ),
        ] else if (helper != null) ...[
          const SizedBox(height: 8),
          Text(helper!, style: VduoText.caption.copyWith(color: t.textMuted)),
        ],
      ],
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
        _SelectField(
          label: 'Game',
          value: current,
          hint: 'Choose the game',
          options: names.keys.toList(),
          helper: 'Required for battle matching',
          error: errors['game'],
          onChanged: (name) => onGame(names[name]!),
        ),
        const SizedBox(height: 24),
        VduoTextField(
          label: 'Clip title',
          hint: 'Held the gate alone for the final push',
          helper: 'Shown with your clip',
          controller: title,
          error: errors['title'],
          textInputAction: TextInputAction.next,
          onChanged: (_) => onClearError('title'),
        ),
        const SizedBox(height: 24),
        VduoTextField(label: 'Description (optional)', hint: 'Add context for viewers', helper: 'Optional', controller: description, textInputAction: TextInputAction.done),
        const SizedBox(height: 24),
        const NoteRow('Battle matching details come next — only if you choose a 1v1 battle.'),
      ],
    );
  }
}

// ── Step 3 ──

class _StepPublish extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!moveToBattle) ...[
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 224),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _OptionCard(left: true, selected: !battle, icon: 'gallery', title: 'Publish as post', body: 'Goes to your profile as a regular clip.', onTap: () => onBattle(false)),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _OptionCard(
                      left: false,
                      selected: battle,
                      icon: 'flash-bold',
                      title: 'Enter 1v1 battle',
                      body: 'Auto-matched with a same-game clip. Anonymous 24h vote.',
                      onTap: () => onBattle(true),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          alignment: Alignment.topCenter,
          child: !battle
              ? const NoteRow('Posting is free and unlimited — no Challenge Credit is used. Your clip goes straight to My Gallery.')
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ContentCard(
                      anchor: Corner.topRight,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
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
                                    Text('Battle criteria', style: VduoText.cardTitle.copyWith(color: t.textPrimary)),
                                    Text('${game?.name ?? 'Game'} · fields set by Vduo for this game', style: VduoText.caption.copyWith(color: t.textMuted)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          _SelectField(label: 'Weapon class', value: weaponClass, options: game?.weaponClasses ?? const [], error: errors['weapon'], onChanged: onWeapon),
                          const SizedBox(height: 14),
                          _SelectField(label: 'Your rank', value: rank, options: game?.ranks ?? const [], error: errors['rank'], helper: 'Starting match range', onChanged: onRank),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    const _HowBattlesWork(),
                  ],
                ),
        ),
      ],
    );
  }
}

/// Figma "How battles work": three icon rows under the criteria card (04 / 04c).
class _HowBattlesWork extends StatelessWidget {
  const _HowBattlesWork();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    Widget row(String icon, Color color, String text) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        VIcon(icon, size: 20, color: color),
        const SizedBox(width: 12),
        Expanded(
          child: Text(text, style: VduoText.secondary.copyWith(color: t.textSecondary)),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        children: [
          row('flash-bold', t.accentSecondary, 'Matching is automatic — a clip from the same game that fits these criteria.'),
          const SizedBox(height: 14),
          row('timer', t.accentSecondary, 'Voting opens for 24 hours as soon as a match is found.'),
          const SizedBox(height: 14),
          row('eye-slash', t.textMuted, 'Names and votes stay hidden until voting ends.'),
        ],
      ),
    );
  }
}

/// Figma option card (57:609): mirrored pair meeting at a radius-10 seam, with the selection
/// indicator in a socket carved from the outer top corner (Post top-left, Battle top-right).
class _OptionCard extends StatelessWidget {
  const _OptionCard({required this.left, required this.selected, required this.icon, required this.title, required this.body, required this.onTap});

  final bool left;
  final bool selected;
  final String icon;
  final String title;
  final String body;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final shape = (notch: const Size(54, 54), mirrorX: left, mirrorY: false, tl: 10.0, bl: 10.0, br: 28.0);
    return Semantics(
      selected: selected,
      button: true,
      label: '$title. $body',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: CustomPaint(
          painter: _SocketPainter(t, shape, signature: selected),
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 66, 16, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(color: selected ? t.accentTint : t.surfaceRaised, borderRadius: BorderRadius.circular(14)),
                      child: Center(child: VIcon(icon, size: 24, color: t.textPrimary)),
                    ),
                    const SizedBox(height: 8),
                    Text(title, style: VduoText.cardTitle.copyWith(color: t.textPrimary)),
                    const SizedBox(height: 8),
                    Text(body, style: VduoText.caption.copyWith(color: t.textSecondary)),
                  ],
                ),
              ),
              Positioned(
                top: 10,
                left: left ? 10 : null,
                right: left ? null : 10,
                child: SizedBox(
                  width: 32,
                  height: 32,
                  child: selected
                      ? VIcon('tick-circle-bold', size: 32, color: t.accentSecondary)
                      : Center(
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: t.textMuted, width: 1.5),
                            ),
                          ),
                        ),
                ),
              ),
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
    final time = formatMinSec(dur).padLeft(5, '0');
    final summaryRadius = ContentCard.corners(Corner.bottomLeft);
    // On the Move to Battle route the clip, game, title and description belong to a clip that is
    // already published, so they can't be edited here.
    VoidCallback? edit(int step) => moveToBattle && step < 2 ? null : () => onEdit(step);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (failure != null) ...[VduoBanner(title: battle ? 'Couldn’t enter the battle' : 'Couldn’t publish your clip', message: failure), const SizedBox(height: 24)],
        ContentCard(
          anchor: Corner.bottomLeft,
          child: ClipRRect(
            borderRadius: summaryRadius,
            child: SizedBox(
              height: 210,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  clip?.thumbnail != null ? Image.file(clip!.thumbnail!, fit: BoxFit.cover) : NetImage(existing?.thumbnailUrl),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0.3, 1], colors: [Color(0x00070611), Color(0xE6070611)]),
                    ),
                  ),
                  Positioned(
                    left: 14,
                    top: 14,
                    child: _GlassTag(
                      icon: VIcon('game', size: 14, color: t.onMedia),
                      text: game?.name ?? '',
                    ),
                  ),
                  Positioned(
                    right: 14,
                    top: 14,
                    child: _GlassTag(
                      icon: VIcon(battle ? 'flash-bold' : 'gallery', size: 14, color: t.onMedia),
                      text: battle ? '1v1 Blind Battle' : 'Post',
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    top: 146,
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: VduoText.cardTitle.copyWith(color: t.onMedia),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        _ReviewRow(label: 'Clip', value: moveToBattle ? 'From your gallery · $time' : '${clip?.name ?? ''} · $time', onEdit: edit(0)),
        _ReviewRow(label: 'Game', value: game?.name ?? '—', onEdit: edit(1)),
        _ReviewRow(label: 'Title', value: title, onEdit: edit(1)),
        _ReviewRow(label: 'Description', value: description.isEmpty ? 'Not added' : description, onEdit: edit(1)),
        _ReviewRow(label: 'Publish as', value: battle ? '1v1 Blind Battle' : 'Regular post', onEdit: edit(2)),
        if (battle)
          _ReviewRow(label: 'Battle criteria', value: 'Weapon class: ${weaponClass ?? '—'} · Rank: ${rank ?? '—'}', onEdit: edit(2))
        else
          const _ReviewRow(label: 'Posted to', value: 'My Gallery · free, no Challenge Credit'),
        if (battle) ...[
          const SizedBox(height: 24),
          _TintNote(
            moveToBattle
                ? 'While the battle is live, this clip is hidden from your public profile so voters can’t link it to you. It comes back with the result when voting ends.'
                : 'Voting runs for 24 hours once matched. You can’t vote in your own battle. When it ends, your clip returns to your profile with the result.',
          ),
        ],
      ],
    );
  }
}

/// Figma rules note: accent-tint panel, radius 16, info-circle 18, caption in text-secondary.
class _TintNote extends StatelessWidget {
  const _TintNote(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: t.accentTint, borderRadius: BorderRadius.circular(16)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          VIcon('info-circle', size: 18, color: t.accentText),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: VduoText.caption.copyWith(color: t.textSecondary)),
          ),
        ],
      ),
    );
  }
}

class _ReviewRow extends StatelessWidget {
  const _ReviewRow({required this.label, required this.value, this.onEdit});

  final String label;
  final String value;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      constraints: const BoxConstraints(minHeight: 60),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.borderSubtle)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label, style: VduoText.caption.copyWith(color: t.textMuted)),
                const SizedBox(height: 2),
                Text(value, style: VduoText.label.copyWith(color: t.textPrimary)),
              ],
            ),
          ),
          if (onEdit != null) ...[
            const SizedBox(width: 12),
            Semantics(
              button: true,
              label: 'Edit $label',
              excludeSemantics: true,
              child: InkWell(
                onTap: onEdit,
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  height: 44,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        VIcon('edit-2', size: 16, color: t.accentText),
                        const SizedBox(width: 6),
                        Text('Edit', style: VduoText.label.copyWith(color: t.accentText)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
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
    final label = failed ? 'Review and try again' : (battle ? 'Enter Battle' : 'Publish Post');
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
                  if (battle) ...[VIcon('flash-bold', size: 20, color: t.onAccent), const SizedBox(width: 8)],
                  Text(label, style: VduoText.label.copyWith(color: t.onAccent)),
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
                    Text(text, style: VduoText.label.copyWith(color: t.onAccent)),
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
