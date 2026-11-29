import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/vduo_tokens.dart';
import '../../data/models.dart';
import '../../ui/vduo_widgets.dart';
import 'clip_player_screen.dart';
import '../../core/config.dart';

/// Figma "Clip Panel": one side of a battle, playable in place.
/// [playing] holds the side that is playing, so starting one clip pauses the other.
class BattleVideoPanel extends StatefulWidget {
  const BattleVideoPanel({super.key, required this.clip, required this.radius, required this.playing, this.topLeft, this.topRight, this.bottomInfo, this.highlight = false, this.dimmed = false});

  final BattleClip clip;
  final BorderRadius radius;
  final ValueNotifier<String?> playing;

  /// Label chip (side letter, anonymous mark…).
  final Widget? topLeft;

  /// "Your vote", "Winner", gift button…
  final Widget? topRight;

  /// Revealed creator + final percentage (results only), drawn above the controls.
  final Widget? bottomInfo;
  final bool highlight;
  final bool dimmed;

  @override
  State<BattleVideoPanel> createState() => _BattleVideoPanelState();
}

class _BattleVideoPanelState extends State<BattleVideoPanel> {
  VideoPlayerController? _c;
  bool _loading = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    widget.playing.addListener(_onOtherPlays);
  }

  void _onOtherPlays() {
    if (widget.playing.value != widget.clip.side && (_c?.value.isPlaying ?? false)) _c!.pause();
  }

  void _onTick() {
    if (mounted) setState(() {});
  }

  Future<void> _toggle() async {
    final url = widget.clip.videoUrl;
    if (url == null || _loading) return;
    if (_c == null) {
      setState(() {
        _loading = true;
        _failed = false;
      });
      final c = VideoPlayerController.networkUrl(Uri.parse(url), httpHeaders: AppConfig.mediaHeaders(url));
      try {
        await c.initialize();
      } catch (_) {
        await c.dispose();
        if (mounted) {
          setState(() {
            _loading = false;
            _failed = true;
          });
        }
        return;
      }
      if (!mounted) return c.dispose();
      c.addListener(_onTick);
      setState(() {
        _c = c;
        _loading = false;
      });
    }
    final c = _c!;
    if (c.value.isPlaying) {
      await c.pause();
    } else {
      if (c.value.position >= c.value.duration) await c.seekTo(Duration.zero);
      widget.playing.value = widget.clip.side;
      await c.play();
    }
  }

  Future<void> _fullScreen() async {
    final url = widget.clip.videoUrl;
    if (url == null) return;
    final at = _c?.value.position ?? Duration.zero;
    await _c?.pause();
    if (!mounted) return;
    await ClipPlayerScreen.open(context, url: url, title: 'Clip ${widget.clip.side}', poster: widget.clip.thumbnailUrl, startAt: at);
  }

  @override
  void dispose() {
    widget.playing.removeListener(_onOtherPlays);
    _c?.removeListener(_onTick);
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final v = _c?.value;
    final ready = v?.isInitialized ?? false;
    final isPlaying = v?.isPlaying ?? false;
    // Some files report their length late; never show less than the length the server knows.
    final known = Duration(seconds: widget.clip.durationSec ?? 0);
    final total = ready && v!.duration > known ? v.duration : known;
    final position = ready ? v!.position : Duration.zero;
    final progress = total.inMilliseconds == 0 ? 0.0 : (position.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);

    return Container(
      foregroundDecoration: widget.highlight
          ? BoxDecoration(
              borderRadius: widget.radius,
              border: Border.all(color: t.accentSecondary, width: 2),
            )
          : null,
      child: ClipRRect(
        borderRadius: widget.radius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            NetImage(widget.clip.thumbnailUrl),
            if (ready)
              FittedBox(
                fit: BoxFit.cover,
                clipBehavior: Clip.hardEdge,
                child: SizedBox(width: v!.size.width, height: v.size.height, child: VideoPlayer(_c!)),
              ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0, 0.28, 0.55, 1],
                  colors: [Color(0x8C070611), Color(0x00070611), Color(0x00070611), Color(0xE0070611)],
                ),
              ),
            ),
            // Losing side: dim layer above the scrim (Figma rgba(9,8,17,.45)), labels stay crisp.
            if (widget.dimmed) const IgnorePointer(child: ColoredBox(color: Color(0x73090811))),
            // Tap anywhere on the media to play / pause.
            Positioned.fill(
              child: Semantics(
                button: true,
                label: isPlaying ? 'Pause clip ${widget.clip.side}' : 'Play clip ${widget.clip.side}',
                child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _toggle),
              ),
            ),
            if (!isPlaying)
              IgnorePointer(
                child: Align(
                  alignment: Alignment(0, widget.bottomInfo != null ? -0.1 : -0.06),
                  child: _loading
                      ? SizedBox(width: 30, height: 30, child: CircularProgressIndicator(strokeWidth: 2.5, color: t.accentSecondary))
                      : PlayBadge(size: 52, icon: _failed ? Icons.refresh_rounded : Icons.play_arrow_rounded),
                ),
              ),
            if (widget.topLeft != null) Positioned(left: widget.highlight ? 10 : 12, top: widget.highlight ? 10 : 12, child: widget.topLeft!),
            if (widget.topRight != null) Positioned(right: widget.highlight ? 10 : 12, top: widget.highlight ? 10 : 12, child: widget.topRight!),
            // Results (Figma 09): creator row instead of playback controls.
            if (widget.bottomInfo != null)
              Positioned(
                left: 14,
                right: 14,
                bottom: widget.highlight ? 12 : 14,
                child: IgnorePointer(child: widget.bottomInfo!),
              ),
            if (widget.bottomInfo == null)
              Positioned(
                left: 14,
                right: 4,
                bottom: 2,
                child: Row(
                  children: [
                    Text(
                      _failed ? 'Couldn’t load · tap to retry' : '${formatMinSec(position)} / ${formatMinSec(total)}',
                      style: VduoText.caption.copyWith(color: t.onMedia, fontFeatures: const [FontFeature.tabularFigures()]),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(value: progress, minHeight: 4, backgroundColor: t.glassStroke, valueColor: AlwaysStoppedAnimation(t.onMediaAccent)),
                      ),
                    ),
                    SizedBox(
                      width: 44,
                      height: 44,
                      child: IconButton(
                        tooltip: 'Full screen',
                        onPressed: _fullScreen,
                        icon: VIcon('maximize', size: 20, color: t.onMedia),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
