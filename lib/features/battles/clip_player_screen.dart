import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/vduo_tokens.dart';
import '../../ui/vduo_widgets.dart';
import '../../core/config.dart';

/// Full-screen player for one clip.
class ClipPlayerScreen extends StatefulWidget {
  const ClipPlayerScreen({super.key, required this.url, this.title, this.poster, this.startAt = Duration.zero});

  final String url;
  final String? title;
  final String? poster;
  final Duration startAt;

  static Future<void> open(BuildContext context, {required String url, String? title, String? poster, Duration startAt = Duration.zero}) {
    return Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (_, _, _) => ClipPlayerScreen(url: url, title: title, poster: poster, startAt: startAt),
        transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
      ),
    );
  }

  @override
  State<ClipPlayerScreen> createState() => _ClipPlayerScreenState();
}

class _ClipPlayerScreenState extends State<ClipPlayerScreen> {
  // Local files (a clip picked for upload) play from disk; everything else streams.
  late final VideoPlayerController _c = widget.url.startsWith('file://')
      ? VideoPlayerController.file(File(Uri.parse(widget.url).toFilePath()))
      : VideoPlayerController.networkUrl(Uri.parse(widget.url), httpHeaders: AppConfig.mediaHeaders(widget.url));
  bool _failed = false;
  bool _controls = true;

  @override
  void initState() {
    super.initState();
    _c.addListener(_onTick);
    _c.initialize().then((_) async {
      if (!mounted) return;
      if (widget.startAt > Duration.zero) await _c.seekTo(widget.startAt);
      await _c.setLooping(true);
      await _c.play();
    }).catchError((_) {
      if (mounted) setState(() => _failed = true);
    });
  }

  void _onTick() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _c.removeListener(_onTick);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final v = _c.value;
    final padding = MediaQuery.paddingOf(context);
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _controls = !_controls),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_failed)
              const Center(child: StateMessage(icon: Icons.videocam_off_outlined, title: 'Couldn’t play this clip', message: 'Check your connection and try again.'))
            else if (v.isInitialized)
              Center(child: AspectRatio(aspectRatio: v.aspectRatio, child: VideoPlayer(_c)))
            else ...[
              if (widget.poster != null) Center(child: NetImage(widget.poster, fit: BoxFit.contain)),
              Center(child: CircularProgressIndicator(color: t.accentSecondary, strokeWidth: 2.5)),
            ],
            if (_controls) ...[
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: EdgeInsets.only(top: padding.top + 4, left: 6, right: 16, bottom: 20),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xCC000000), Color(0x00000000)]),
                  ),
                  child: Row(
                    children: [
                      IconButton(tooltip: 'Close', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close_rounded, color: Colors.white)),
                      if (widget.title != null) Expanded(child: Text(widget.title!, maxLines: 1, overflow: TextOverflow.ellipsis, style: VduoText.cardTitle.copyWith(color: Colors.white))),
                    ],
                  ),
                ),
              ),
              if (v.isInitialized)
                Center(
                  child: GestureDetector(
                    onTap: () => v.isPlaying ? _c.pause() : _c.play(),
                    child: PlayBadge(size: 64, icon: v.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
                  ),
                ),
              if (v.isInitialized)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: padding.bottom + 20,
                  child: Row(
                    children: [
                      Text('${formatMinSec(v.position)} / ${formatMinSec(v.duration)}', style: VduoText.caption.copyWith(color: Colors.white)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: VideoProgressIndicator(
                            _c,
                            allowScrubbing: true,
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            colors: VideoProgressColors(playedColor: t.accentSecondary, bufferedColor: const Color(0x55FFFFFF), backgroundColor: const Color(0x33FFFFFF)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
