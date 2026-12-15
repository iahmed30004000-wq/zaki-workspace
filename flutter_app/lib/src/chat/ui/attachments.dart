import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/dates.dart';
import '../../i18n/i18n.dart';
import '../../theme/zk_theme.dart';
import '../album_layout.dart';
import '../chat_models.dart';
import '../media_state.dart';
import '../platform.dart';
import '../waveform.dart';
import 'media_viewer.dart';

/// The files of a message, drawn the way the site's bubble draws them: pictures and videos as ONE mosaic (`album_layout.dart`), a voice message as a play button with its
/// wave, a file as a line with its size. [width] is the room inside the bubble; [fg] its text colour; [overlay] is drawn over the mosaic's corner (the time of a message with no words).
class MessageAttachments extends ConsumerWidget {
  const MessageAttachments({super.key, required this.message, required this.width, required this.fg, this.overlay});

  final Message message;
  final double width;
  final Color fg;
  final Widget? overlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = message.attachments;
    final media = <Attachment>[for (final a in all) if (isAlbumMedia(kind: a.kind, mime: a.mime, url: a.url) && !a.round) a].take(albumMax).toList(growable: false);
    final rounds = <Attachment>[for (final a in all) if (a.round) a];
    final rest = <Attachment>[for (final a in all) if (!media.contains(a) && !a.round) a];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: <Widget>[
      if (media.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 2), child: Album(items: media, width: width, overlay: overlay)),
      for (final a in rounds) Padding(padding: const EdgeInsets.only(bottom: 2), child: RoundVideo(attachment: a)),
      for (final a in rest)
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: a.kind == 'AUDIO' ? VoiceTile(attachment: a, fg: fg, mine: message.mine, voice: message.kind == 'VOICE') : FileTile(attachment: a, fg: fg),
        ),
    ]);
  }
}

/// Pictures and videos in one box, each cell opening the viewer at its place.
class Album extends ConsumerWidget {
  const Album({super.key, required this.items, required this.width, this.overlay});
  final List<Attachment> items;
  final double width;
  final Widget? overlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layout = layoutAlbum(<AlbumSize>[for (final a in items) AlbumSize(a.width, a.height)], width: width.floor().clamp(96, albumWidth));
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        key: const Key('album'),
        width: layout.width.toDouble(),
        height: layout.height.toDouble(),
        child: Stack(children: <Widget>[
          for (final cell in layout.cells)
            // the first picture sits at the INLINE START of the box (the right in Arabic), as on the site
            PositionedDirectional(
              start: cell.x.toDouble(),
              top: cell.y.toDouble(),
              width: cell.width.toDouble(),
              height: cell.height.toDouble(),
              child: GestureDetector(
                key: Key('album-cell-${cell.index}'),
                onTap: () => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => MediaViewer(items: items, initial: cell.index))),
                child: MediaThumb(attachment: items[cell.index], cacheWidth: cell.width),
              ),
            ),
          if (overlay != null) PositionedDirectional(end: 6, bottom: 6, child: overlay!),
        ]),
      ),
    );
  }
}

/// One cell: the picture (decoded no bigger than its cell, so a 15 MB photo costs a few KB of memory), or a still box with the play mark for a video.
class MediaThumb extends ConsumerWidget {
  const MediaThumb({super.key, required this.attachment, this.cacheWidth, this.fit = BoxFit.cover});
  final Attachment attachment;
  final int? cacheWidth;
  final BoxFit fit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final a = attachment;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    if (a.isVideo) {
      return Container(
        color: c.surface2,
        alignment: Alignment.center,
        child: Stack(alignment: Alignment.center, children: <Widget>[
          Container(width: 48, height: 48, decoration: BoxDecoration(shape: BoxShape.circle, color: c.scrim.withValues(alpha: 0.55)), child: Icon(Icons.play_arrow_rounded, size: 32, color: c.onPhoto, semanticLabel: tr('chat.f.play'))),
          if (a.durationMs != null) PositionedDirectional(start: 6, top: 6, child: _Chip(text: formatDuration(a.durationMs!))),
        ]),
      );
    }
    final file = ref.watch(attachmentFileProvider(a.url));
    return file.when(
      data: (f) => f == null
          ? _Retry(onTap: () => ref.invalidate(attachmentFileProvider(a.url)))
          : Image.file(f, fit: fit, cacheWidth: cacheWidth == null ? null : (cacheWidth! * dpr).round(), gaplessPlayback: true, errorBuilder: (_, _, _) => _Retry(onTap: () => ref.invalidate(attachmentFileProvider(a.url)))),
      loading: () => Container(key: const Key('thumb-loading'), color: c.surface2),
      error: (_, _) => _Retry(onTap: () => ref.invalidate(attachmentFileProvider(a.url))),
    );
  }
}

class _Chip extends ConsumerWidget {
  const _Chip({required this.text});
  final String text;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1), decoration: BoxDecoration(color: c.scrim.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(8)), child: Text(text, style: TextStyle(fontSize: 12, color: c.onPhoto)));
  }
}

/// A picture that could not be had: quiet, and a tap tries again.
class _Retry extends ConsumerWidget {
  const _Retry({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return GestureDetector(
      key: const Key('thumb-retry'),
      onTap: onTap,
      child: Container(color: c.surface2, alignment: Alignment.center, child: Icon(Icons.refresh_rounded, color: c.fgMuted, semanticLabel: tr('outbox.retry'))),
    );
  }
}

/// A round video message: a circle that opens the player.
class RoundVideo extends ConsumerWidget {
  const RoundVideo({super.key, required this.attachment});
  final Attachment attachment;
  static const double size = 200;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return GestureDetector(
      key: const Key('round-video'),
      onTap: () => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => MediaViewer(items: <Attachment>[attachment], initial: 0))),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: c.surface2),
        alignment: Alignment.center,
        child: Stack(alignment: Alignment.center, children: <Widget>[
          Icon(Icons.play_arrow_rounded, size: 56, color: c.fg, semanticLabel: tr('chat.f.play')),
          if (attachment.durationMs != null) PositionedDirectional(bottom: 14, child: _Chip(text: formatDuration(attachment.durationMs!))),
        ]),
      ),
    );
  }
}

/// A file as a line: its kind's icon, name and size. A tap fetches it once and hands it to the phone's own apps.
class FileTile extends ConsumerStatefulWidget {
  const FileTile({super.key, required this.attachment, required this.fg});
  final Attachment attachment;
  final Color fg;

  @override
  ConsumerState<FileTile> createState() => _FileTileState();
}

class _FileTileState extends ConsumerState<FileTile> {
  bool _busy = false;
  bool _failed = false;

  Future<void> _open() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    final a = widget.attachment;
    final file = await ref.read(mediaCacheProvider).get(a.url, ext: extensionOf(a.name));
    var opened = false;
    if (file != null && mounted) opened = await ref.read(fileOpenerProvider).open(file.path);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _failed = !opened;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.zk;
    final a = widget.attachment;
    final fg = widget.fg;
    return GestureDetector(
      key: const Key('file-tile'),
      onTap: _open,
      child: Container(
        constraints: const BoxConstraints(minWidth: 180),
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(shape: BoxShape.circle, color: c.accent),
            child: _busy ? Padding(padding: const EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 2, color: c.accentFg)) : Icon(Icons.insert_drive_file_rounded, color: c.accentFg),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: <Widget>[
              Text(a.name.isEmpty ? tr('chat.f.file_label') : a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: fg)),
              Text(_failed ? tr('appshell.chat.file_open_failed') : fmtSize(a.size), style: TextStyle(fontSize: 13, color: _failed ? c.danger : fg.withValues(alpha: 0.65))),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// «.pdf» of a name (with its dot), or nothing. The phone opens a file by its ending.
String extensionOf(String name) {
  final i = name.lastIndexOf('.');
  if (i <= 0 || i == name.length - 1 || name.length - i > 8) return '';
  return name.substring(i).replaceAll(RegExp(r'[^A-Za-z0-9.]'), '');
}

/// A voice message: the play button, the wave (drag it to jump), the time left, and the speed. Only one plays at a time.
class VoiceTile extends ConsumerWidget {
  const VoiceTile({super.key, required this.attachment, required this.fg, required this.mine, required this.voice});
  final Attachment attachment;
  final Color fg;
  final bool mine;

  /// A recorded voice message (with a wave) — an audio file somebody sent is the same player without the wave.
  final bool voice;

  static const double width = 230;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final a = attachment;
    final now = ref.watch(voicePlaybackProvider);
    final playing = now.isPlaying(a.url);
    final mine_ = now.url == a.url;
    final total = Duration(milliseconds: a.durationMs ?? 0);
    final position = mine_ ? now.position : Duration.zero;
    final progress = total.inMilliseconds <= 0 ? 0.0 : (position.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
    final shown = mine_ && position > Duration.zero ? position.inMilliseconds : (a.durationMs ?? 0);
    // against the note's own loudest moment: a quiet note keeps its shape
    final bars = toLoudest(barsFor(a.peaks, 28));
    final failure = mine_ ? now.failure : null;
    // the bubble is a tint of the accent now (mine) or the surface (theirs): the button is the accent on both
    final button = c.accent;
    final buttonFg = c.accentFg;
    return SizedBox(
      width: width,
      child: Row(children: <Widget>[
        GestureDetector(
          key: const Key('voice-play'),
          onTap: () => ref.read(voicePlaybackProvider.notifier).toggle(a.url),
          child: Container(width: 44, height: 44, decoration: BoxDecoration(shape: BoxShape.circle, color: button), child: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: buttonFg, size: 28, semanticLabel: tr(playing ? 'chat.f.pause' : 'chat.f.play'))),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: <Widget>[
            LayoutBuilder(builder: (context, box) {
              return GestureDetector(
                key: const Key('voice-wave'),
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => ref.read(voicePlaybackProvider.notifier).seek(a.url, _fraction(context, d.localPosition.dx, box.maxWidth), total),
                onHorizontalDragUpdate: (d) => ref.read(voicePlaybackProvider.notifier).seek(a.url, _fraction(context, d.localPosition.dx, box.maxWidth), total),
                child: SizedBox(height: 28, width: double.infinity, child: CustomPaint(painter: WavePainter(bars: bars, progress: progress, played: fg, rest: fg.withValues(alpha: 0.35), textDirection: Directionality.of(context)))),
              );
            }),
            Row(children: <Widget>[
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  // why it could not be heard, said in full (a lost file is not a lost line), in place of the time
                  child: Text(failure ?? formatDuration(shown), key: const Key('voice-time'), maxLines: failure == null ? 1 : 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: failure != null ? c.danger : fg.withValues(alpha: 0.65))),
                ),
              ),
              if (mine_ && (playing || now.state == PlayState.paused || now.speed != 1))
                GestureDetector(
                  key: const Key('voice-speed'),
                  onTap: () => ref.read(voicePlaybackProvider.notifier).cycleSpeed(),
                  child: Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1), decoration: BoxDecoration(color: fg.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(8)), child: Text(_speedText(now.speed), style: TextStyle(fontSize: 12, color: fg, fontWeight: FontWeight.w700))),
                ),
            ]),
          ]),
        ),
      ]),
    );
  }

  static double _fraction(BuildContext context, double x, double w) {
    final f = (x / (w <= 0 ? 1 : w)).clamp(0.0, 1.0);
    // the wave runs with the reading direction: from the right in Arabic
    return Directionality.of(context) == TextDirection.rtl ? 1 - f : f;
  }

  static String _speedText(double s) => s == s.roundToDouble() ? '${s.round()}x' : '${s}x';
}

/// The bars of a wave, the played part drawn in full and the rest dimmed. A wave with nothing measured (stored flat, or never stored) is a plain line
/// with the same played part: a row of dots read as a broken player (the owner's phone, 13/12).
class WavePainter extends CustomPainter {
  WavePainter({required this.bars, required this.progress, required this.played, required this.rest, required this.textDirection});
  final List<int> bars;
  final double progress;
  final Color played;
  final Color rest;
  final TextDirection textDirection;

  /// The thickness of the line of a wave with no shape.
  static const double lineWidth = 3;

  /// Drawn as the plain line (nothing measured)?
  bool get line => !hasShape(bars);

  @override
  void paint(Canvas canvas, Size size) {
    final rtl = textDirection == TextDirection.rtl;
    if (line) {
      const inset = lineWidth / 2;
      final y = size.height / 2;
      final start = rtl ? size.width - inset : inset;
      final end = rtl ? inset : size.width - inset;
      canvas.drawLine(Offset(start, y), Offset(end, y), Paint()
        ..color = rest
        ..strokeWidth = lineWidth
        ..strokeCap = StrokeCap.round);
      if (progress > 0) {
        canvas.drawLine(Offset(start, y), Offset(start + (end - start) * progress.clamp(0.0, 1.0), y), Paint()
          ..color = played
          ..strokeWidth = lineWidth
          ..strokeCap = StrokeCap.round);
      }
      return;
    }
    final slot = size.width / bars.length;
    final barW = (slot * 0.55).clamp(1.5, 4.0);
    for (var i = 0; i < bars.length; i++) {
      final h = (3 + (bars[i] / 100) * (size.height - 3)).clamp(3.0, size.height);
      final cx = (rtl ? size.width - (i + 0.5) * slot : (i + 0.5) * slot);
      final isPlayed = (i + 0.5) / bars.length <= progress;
      final paint = Paint()..color = isPlayed ? played : rest;
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, size.height / 2), width: barW, height: h), const Radius.circular(2)), paint);
    }
  }

  @override
  bool shouldRepaint(WavePainter old) => old.progress != progress || old.bars != bars || old.played != played;
}

/// The picture a person is about to send (still on the phone): used by the composer's tray and the waiting bubble.
class LocalThumb extends StatelessWidget {
  const LocalThumb({super.key, required this.path, required this.kind, required this.size, this.fit = BoxFit.cover});
  final String path;
  final String kind;
  final double size;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    if (kind == 'IMAGE') {
      final dpr = MediaQuery.devicePixelRatioOf(context);
      return Image.file(File(path), width: size, height: size, fit: fit, cacheWidth: (size * dpr).round(), errorBuilder: (_, _, _) => _icon(Icons.broken_image_rounded));
    }
    return _icon(kind == 'VIDEO' || kind == 'VIDEO_NOTE' ? Icons.videocam_rounded : (kind == 'FILE' ? Icons.insert_drive_file_rounded : Icons.mic_rounded));
  }

  Widget _icon(IconData i) => SizedBox(width: size, height: size, child: Icon(i, size: size * 0.5));
}
