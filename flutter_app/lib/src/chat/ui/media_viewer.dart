import 'dart:io';

import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../i18n/i18n.dart';
import '../../theme/glass.dart';
import '../../theme/glass_head.dart' show namesPage;
import '../../theme/zk_theme.dart';
import '../chat_models.dart';
import '../platform.dart';
import '../media_state.dart';

/// Full screen: the pictures and videos of one message, swiped through. A picture zooms with two fingers; a video plays with its own controls.
/// No bar hides the top of the picture: the way out (round glass) and, for a message of several, where this one stands among them (a glass
/// pill) float over it, as the conversation's head floats over the messages.
class MediaViewer extends ConsumerStatefulWidget {
  const MediaViewer({super.key, required this.items, this.initial = 0});
  final List<Attachment> items;
  final int initial;

  /// The phone's clock and battery are light over the picture (`statusBarOverPicture`), and a picture that reaches the top (a phone's
  /// screenshot, any picture zoomed in) can be as light as they are. So a flat band of the scrim at this opacity lies under them, exactly as
  /// tall as the status bar, as Material's bar had: over the dark scrim it does not show, over a white picture it keeps them at 4.5:1 in all
  /// eight themes. The head needs none: its controls are glass.
  static const double statusScrim = 0.6;

  @override
  ConsumerState<MediaViewer> createState() => _MediaViewerState();
}

class _MediaViewerState extends ConsumerState<MediaViewer> {
  late final PageController _pages = PageController(initialPage: widget.initial);
  late int _at = widget.initial;
  bool _zoomed = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.zk;
    // over the dark scrim the status bar's icons are light, in every theme (`statusBarOverPicture`), with the band under them (`statusScrim`)
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: statusBarOverPicture,
      child: Scaffold(
        key: const Key('media-viewer'),
        backgroundColor: c.scrim,
        body: Stack(
          children: <Widget>[
            Positioned.fill(
              child: PageView.builder(
                controller: _pages,
                physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
                itemCount: widget.items.length,
                onPageChanged: (i) => setState(() => _at = i),
                itemBuilder: (context, i) {
                  final a = widget.items[i];
                  return a.isVideo ? VideoPage(attachment: a, autoPlay: i == widget.initial) : _ZoomableImage(attachment: a, onZoom: (z) => setState(() => _zoomed = z));
                },
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: MediaQuery.paddingOf(context).top,
              child: IgnorePointer(child: ColoredBox(key: const Key('viewer-status-scrim'), color: c.scrim.withValues(alpha: MediaViewer.statusScrim))),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
                  child: Row(
                    children: <Widget>[
                      GlassButton(key: const Key('viewer-close'), icon: Icons.close_rounded, label: tr('chatalb.close'), onPressed: () => Navigator.of(context).maybePop()),
                      if (widget.items.length > 1) ...<Widget>[
                        const SizedBox(width: 6),
                        Glass(
                          key: const Key('viewer-position'),
                          radius: GlassSpec.button / 2,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: GlassSpec.button),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                              child: Center(
                                widthFactor: 1,
                                heightFactor: 1,
                                // where the picture stands names the page, as Material's bar did (`namesPage`)
                                child: Semantics(
                                  container: true,
                                  header: true,
                                  namesRoute: namesPage(context),
                                  child: Text(
                                    tr('chatalb.position', {'n': '${_at + 1}', 'total': '${widget.items.length}'}),
                                    style: TextStyle(fontSize: 15.5, height: 1.2, fontWeight: FontWeight.w600, color: c.fg),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ZoomableImage extends ConsumerStatefulWidget {
  const _ZoomableImage({required this.attachment, required this.onZoom});
  final Attachment attachment;
  final void Function(bool zoomed) onZoom;

  @override
  ConsumerState<_ZoomableImage> createState() => _ZoomableImageState();
}

class _ZoomableImageState extends ConsumerState<_ZoomableImage> {
  final TransformationController _t = TransformationController();

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.zk;
    final file = ref.watch(attachmentFileProvider(widget.attachment.url));
    return file.when(
      data: (f) => f == null
          ? Center(child: IconButton(key: const Key('viewer-retry'), iconSize: 40, color: c.onPhoto, icon: const Icon(Icons.refresh_rounded), onPressed: () => ref.invalidate(attachmentFileProvider(widget.attachment.url))))
          : InteractiveViewer(
              key: const Key('viewer-zoom'),
              transformationController: _t,
              minScale: 1,
              maxScale: 5,
              onInteractionEnd: (_) => widget.onZoom(_t.value.getMaxScaleOnAxis() > 1.02),
              child: Center(child: Image.file(f, fit: BoxFit.contain, cacheWidth: 2048, errorBuilder: (_, _, _) => Icon(Icons.broken_image_rounded, color: c.onPhoto, size: 48))),
            ),
      loading: () => Center(child: CircularProgressIndicator(color: c.onPhoto)),
      error: (_, _) => Center(child: Icon(Icons.broken_image_rounded, color: c.onPhoto, size: 48)),
    );
  }
}

/// One video: fetched once to the phone (a big one is streamed to disk, never held in memory), then played by the system player with play / pause and a bar.
class VideoPage extends ConsumerStatefulWidget {
  const VideoPage({super.key, required this.attachment, this.autoPlay = false});
  final Attachment attachment;
  final bool autoPlay;

  @override
  ConsumerState<VideoPage> createState() => _VideoPageState();
}

class _VideoPageState extends ConsumerState<VideoPage> {
  VideoPlayerController? _video;
  bool _failed = false;

  /// Where the video was kept when this computer plays it outside the app (Windows): one press hands it to the computer's own player.
  File? _outside;
  bool _noPlayer = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    final File? file = await ref.read(mediaCacheProvider).get(widget.attachment.url, ext: '.mp4');
    if (!mounted) return;
    if (file == null) {
      setState(() => _failed = true);
      return;
    }
    if (!ref.read(videoInAppProvider)) {
      setState(() => _outside = file);
      return;
    }
    final video = VideoPlayerController.file(file);
    try {
      await video.initialize();
    } catch (_) {
      await video.dispose();
      if (mounted) setState(() => _failed = true);
      return;
    }
    if (!mounted) {
      await video.dispose();
      return;
    }
    video.addListener(() {
      if (mounted) setState(() {});
    });
    setState(() => _video = video);
    if (widget.autoPlay) await video.play();
  }

  @override
  void dispose() {
    _video?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.zk;
    final v = _video;
    final outside = _outside;
    if (outside != null) {
      return Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: <Widget>[
        IconButton(
          key: const Key('viewer-play-outside'),
          iconSize: 72,
          color: c.onPhoto,
          icon: const Icon(Icons.play_circle_fill_rounded),
          onPressed: () async {
            final ok = await ref.read(fileOpenerProvider).open(outside.path);
            if (mounted) setState(() => _noPlayer = !ok);
          },
        ),
        if (_noPlayer) Text(tr('appshell.chat.file_open_failed'), key: const Key('viewer-no-player'), style: TextStyle(color: c.onPhoto)),
      ]);
    }
    if (_failed) return Center(child: IconButton(key: const Key('viewer-retry'), iconSize: 40, color: c.onPhoto, icon: const Icon(Icons.refresh_rounded), onPressed: _load));
    if (v == null) return Center(child: CircularProgressIndicator(color: c.onPhoto));
    final playing = v.value.isPlaying;
    final round = widget.attachment.round;
    final picture = AspectRatio(aspectRatio: round ? 1 : (v.value.aspectRatio <= 0 ? 16 / 9 : v.value.aspectRatio), child: VideoPlayer(v));
    return Stack(alignment: Alignment.center, children: <Widget>[
      GestureDetector(onTap: () => playing ? v.pause() : v.play(), child: Center(child: round ? ClipOval(child: picture) : picture)),
      if (!playing) IgnorePointer(child: Icon(Icons.play_circle_fill_rounded, size: 72, color: c.onPhoto.withValues(alpha: 0.9))),
      PositionedDirectional(start: 12, end: 12, bottom: 24, child: VideoProgressIndicator(v, allowScrubbing: true, colors: VideoProgressColors(playedColor: c.accent, bufferedColor: c.onPhoto.withValues(alpha: 0.3), backgroundColor: c.onPhoto.withValues(alpha: 0.15)))),
    ]);
  }
}
