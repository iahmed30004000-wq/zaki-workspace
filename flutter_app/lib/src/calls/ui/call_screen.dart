import 'dart:async' show Timer;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../chat/ui/avatar.dart';
import '../../i18n/i18n.dart';
import '../../theme/glass.dart';
import '../../theme/size_reporter.dart';
import '../../theme/zk_theme.dart';
import '../call_engine.dart';
import '../call_media.dart';
import '../call_rules.dart';
import 'recording_mark.dart';

/// The numbers of the call screen.
abstract final class CallLook {
  /// A round control (the Kotlin app's 54, on the glass grid), and the red one that leaves.
  static const double control = 56;
  static const double leave = 64;

  /// The tiles: their corner, the gap between them, and the ring of whoever speaks.
  static const double tileRadius = 18;
  static const double gap = 8;
  static const double ring = 3;

  /// The picture of a person without a camera.
  static const double avatar = 88;
}

/// THE CALL SCREEN (F5; the site's call page and the Kotlin app's `CallScreen`), in glass: the people fill the screen as tiles (their camera or their
/// screen, else their picture; the accent's ring while one speaks; a muted microphone marked), and over them float, in glass, the way back with the
/// title and where the call stands at the top, and at the bottom the microphone, the camera, flipping it, the loudspeaker and the red «اطلع» — with
/// «إنهاء للكل» for the host. «رجوع» leaves the screen, not the call: it goes on, its notification says so, and the conversation's call button brings
/// the screen back.
class CallScreen extends ConsumerStatefulWidget {
  const CallScreen({super.key, required this.id, this.name});

  final String id;

  /// The name the conversation showed (a private call's other person), until the site's own title is known.
  final String? name;

  @override
  ConsumerState<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends ConsumerState<CallScreen> {
  double _top = 0;
  late final CallEngine _engine = ref.read(callEngineProvider.notifier);

  @override
  void initState() {
    super.initState();
    // after the first frame: a provider is not changed while the tree builds
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _engine.join(widget.id, name: widget.name);
    });
  }

  @override
  void dispose() {
    // a call that ended is forgotten once its screen is gone (never during the screen's way out, which would show it connecting again)
    final engine = _engine;
    Future<void>.microtask(engine.dismiss);
    super.dispose();
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.zk;
    final all = ref.watch(callEngineProvider);
    // until the engine has this call (the first frame), it is being connected
    final ui = all.callId == widget.id ? all : CallUi(callId: widget.id, name: widget.name, phase: CallPhase.connecting);
    final engine = _engine;
    final d = ui.detail;
    final title = callTitle(d, ui.name ?? widget.name);
    final status = switch (ui.phase) {
      CallPhase.idle || CallPhase.connecting => tr('calls.connecting'),
      CallPhase.lost => tr('calls.reconnecting'),
      CallPhase.ended => ui.endText ?? tr('calls.ended'),
      // the caller of a private call reads where it stands (going out · ringing · busy · no answer · not connected); once they answer, the timer takes its place
      CallPhase.live => ui.answeredAt == null && d?.startedByMe == true && d?.kind == 'DM' && CallRules.ringKey(d?.ring) != null
          ? tr(CallRules.ringKey(d?.ring)!)
          : tr(d?.video == true ? 'calls.video' : 'calls.audio'),
    };
    final since = ui.phase == CallPhase.live ? ui.answeredAt : null;
    final safe = MediaQuery.paddingOf(context);
    // the controls' row and a gap above it
    final bottomRoom = safe.bottom + 16 + CallLook.leave + 12;

    return Scaffold(
        backgroundColor: c.surface,
        body: Stack(children: <Widget>[
          Positioned.fill(
            child: ui.phase == CallPhase.ended
                ? _Ended(text: ui.endText ?? tr('calls.ended'), top: _top, bottom: bottomRoom)
                : _Stage(ui: ui, title: title, top: _top, bottom: bottomRoom, media: engine.media),
          ),
          // the way back, the title and where the call stands: glass over the tiles
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SizeReporter(
              onSize: (size) {
                if ((size.height - _top).abs() > 0.5 && mounted) setState(() => _top = size.height);
              },
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
                    Row(children: <Widget>[
                      GlassButton(key: const Key('call-back'), icon: Icons.arrow_back_rounded, label: tr('calls.back'), onPressed: _back),
                      const SizedBox(width: 6),
                      Expanded(child: _TitlePill(title: title, status: status, since: since)),
                      if (d?.canEnd == true && ui.phase == CallPhase.live) ...<Widget>[
                        const SizedBox(width: 6),
                        _EndAll(onPressed: engine.endForAll),
                      ],
                    ]),
                    // «عم يتسجّل النص» and the owner's switch for it, while the call is on
                    if (ui.phase == CallPhase.live) Align(alignment: AlignmentDirectional.centerStart, child: RecordingMark(callId: widget.id)),
                    if (ui.notice != null && ui.phase != CallPhase.ended)
                      Padding(padding: const EdgeInsets.only(top: 6), child: _Notice(text: ui.notice!, onTap: engine.consumeNotice)),
                  ]),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: safe.bottom + 16,
            child: ui.phase == CallPhase.ended
                ? Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
                    // the minutes of the call, once it is over (the owner and the call's own host)
                    MinutesButton(callId: widget.id),
                    TextButton(
                      key: const Key('call-done'),
                      onPressed: _back,
                      child: Text(tr('calls.back'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: c.accent)),
                    ),
                  ])
                : _Controls(ui: ui, engine: engine),
          ),
        ]),
    );
  }
}

/// The title and the state of the call in one pill of glass, as the conversation's header holds the name and the last seen.
class _TitlePill extends ConsumerWidget {
  const _TitlePill({required this.title, required this.status, this.since});

  final String title;
  final String status;

  /// The other person answered at this moment: the status is the timer from here, `00:00` and up.
  final DateTime? since;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Glass(
      key: const Key('call-head'),
      radius: GlassSpec.button / 2,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: SizedBox(
          height: GlassSpec.button,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            Text(title, key: const Key('call-title'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15.5, height: 1.2, fontWeight: FontWeight.w600, color: c.fg)),
            since == null
                ? Text(status, key: const Key('call-status'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, height: 1.2, color: c.fgMuted))
                : _Elapsed(since: since!, style: TextStyle(fontSize: 12, height: 1.2, color: c.fgMuted, fontFeatures: const <FontFeature>[FontFeature.tabularFigures()])),
          ]),
        ),
      ),
    );
  }
}

/// The call's timer: `00:00` when they answer, then by the second (`1:02:03` past the hour). Its own clock; nothing else on the screen is rebuilt by it.
class _Elapsed extends ConsumerStatefulWidget {
  const _Elapsed({required this.since, required this.style});

  final DateTime since;
  final TextStyle style;

  @override
  ConsumerState<_Elapsed> createState() => _ElapsedState();
}

String callClock(Duration d) {
  String two(int n) => n.toString().padLeft(2, '0');
  final h = d.inHours;
  final m = d.inMinutes % 60;
  final s = d.inSeconds % 60;
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}

class _ElapsedState extends ConsumerState<_Elapsed> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = ref.read(callNowProvider)().difference(widget.since);
    return Text(callClock(d.isNegative ? Duration.zero : d), key: const Key('call-status'), textDirection: TextDirection.ltr, maxLines: 1, style: widget.style);
  }
}

/// «إنهاء للكل» (the host): the danger colour, solid, with its own text colour.
class _EndAll extends ConsumerWidget {
  const _EndAll({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Glass(
      key: const Key('call-end-all'),
      tone: GlassTone.danger,
      radius: GlassSpec.button / 2,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            height: GlassSpec.button,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Center(child: Text(tr('calls.end_all'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: c.dangerFg))),
            ),
          ),
        ),
      ),
    );
  }
}

/// A notice (the microphone refused, «إنهاء للكل» refused): solid, the warning's mark in its colour and the words in the text colour, so it reads over
/// any picture. A tap clears it.
class _Notice extends ConsumerWidget {
  const _Notice({required this.text, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Material(
      key: const Key('call-notice'),
      color: c.surface2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: c.warn.withValues(alpha: 0.5))),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            Icon(Icons.warning_amber_rounded, size: 18, color: c.warn),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: TextStyle(fontSize: 13, height: 1.35, color: c.fg))),
          ]),
        ),
      ),
    );
  }
}

/// The people. One fills the screen, two share it one above the other, more make a grid of two columns that scrolls clear of the glass. [top] is the
/// height of the glass head, [bottom] the room the controls take.
class _Stage extends ConsumerWidget {
  const _Stage({required this.ui, required this.title, required this.top, required this.bottom, required this.media});

  final CallUi ui;
  final String title;
  final double top;
  final double bottom;
  final CallMedia? media;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final peers = ui.peers;
    final people = ui.detail?.people ?? const [];
    String? avatarOf(MediaPeer p) {
      for (final person in people) {
        if (person.userId == p.id) return person.avatarUrl;
      }
      return null;
    }

    Widget tile(MediaPeer p) => _Tile(key: Key('call-tile-${p.isMe ? 'me' : p.id}'), peer: p, avatarUrl: avatarOf(p), mirror: p.isMe && ui.frontCamera && !p.screen, media: media);

    if (peers.isEmpty) {
      // being connected: whom the call is with, quietly, until the room answers
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
          ZkAvatar(name: title, size: CallLook.avatar),
          const SizedBox(height: 12),
          Text(title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: c.fg)),
        ]),
      );
    }
    const g = CallLook.gap;
    if (peers.length <= 2) {
      // from under the status bar (the glass head floats over the top of the picture) to above the controls (a name is never under a button)
      return Padding(
        padding: EdgeInsets.fromLTRB(g, MediaQuery.paddingOf(context).top + g, g, bottom),
        child: Column(children: <Widget>[
          for (var i = 0; i < peers.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: g),
            Expanded(child: tile(peers[i])),
          ],
        ]),
      );
    }
    return GridView.builder(
      key: const Key('call-grid'),
      padding: EdgeInsets.fromLTRB(g, top + g, g, bottom + g),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: g, crossAxisSpacing: g, childAspectRatio: 0.8),
      itemCount: peers.length,
      itemBuilder: (context, i) => tile(peers[i]),
    );
  }
}

/// One person: their video when they show one, else their picture; the accent's ring while they speak; their name (or «إنت») on a scrim, with the
/// microphone crossed out when it is off.
class _Tile extends ConsumerWidget {
  const _Tile({super.key, required this.peer, required this.avatarUrl, required this.mirror, required this.media});

  final MediaPeer peer;
  final String? avatarUrl;
  final bool mirror;
  final CallMedia? media;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final radius = BorderRadius.circular(CallLook.tileRadius);
    final video = peer.video;
    final m = media;
    return Semantics(
      container: true,
      label: peer.isMe ? tr('calls.you') : peer.name,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: c.surface1, borderRadius: radius),
        // the ring is drawn over the picture, inside the tile
        foregroundDecoration: peer.speaking
            ? BoxDecoration(borderRadius: radius, border: Border.all(color: c.accent, width: CallLook.ring, strokeAlign: BorderSide.strokeAlignInside))
            : null,
        child: Stack(fit: StackFit.expand, children: <Widget>[
          if (video != null && m != null)
            KeyedSubtree(key: ValueKey<Object>(video), child: m.videoView(video, mirror: mirror))
          else
            Center(child: ZkAvatar(name: peer.name, url: avatarUrl, size: CallLook.avatar)),
          PositionedDirectional(
            start: 10,
            bottom: 10,
            child: DecoratedBox(
              decoration: ShapeDecoration(color: c.scrim.withValues(alpha: 0.55), shape: const StadiumBorder()),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                child: Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
                  if (!peer.micOn) ...<Widget>[
                    Icon(Icons.mic_off_rounded, key: const Key('call-muted'), size: 14, color: c.onPhoto, semanticLabel: tr('calls.muted')),
                    const SizedBox(width: 4),
                  ],
                  Text(peer.isMe ? tr('calls.you') : peer.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.onPhoto)),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// The controls, each its own round glass over the picture: the accent when on. The camera's flip appears only while the camera is on.
class _Controls extends StatelessWidget {
  const _Controls({required this.ui, required this.engine});

  final CallUi ui;
  final CallEngine engine;

  @override
  Widget build(BuildContext context) {
    final live = ui.phase == CallPhase.live;
    Widget control(String key, IconData icon, String label, bool on, Future<void> Function() act) => GlassButton(
          key: Key(key),
          icon: icon,
          label: label,
          size: CallLook.control,
          iconSize: 26,
          tone: on ? GlassTone.accent : GlassTone.clear,
          onPressed: live ? () => act() : null,
        );
    return Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: <Widget>[
      control('call-mic', ui.micOn ? Icons.mic_rounded : Icons.mic_off_rounded, tr(ui.micOn ? 'calls.mic_off' : 'calls.mic_on'), ui.micOn, engine.toggleMic),
      control('call-cam', ui.camOn ? Icons.videocam_rounded : Icons.videocam_off_rounded, tr(ui.camOn ? 'calls.cam_off' : 'calls.cam_on'), ui.camOn, engine.toggleCamera),
      if (ui.canShareScreen) control('call-screen', ui.screenOn ? Icons.stop_screen_share_rounded : Icons.screen_share_rounded, tr(ui.screenOn ? 'appshell.call.screen_off' : 'appshell.call.screen_on'), ui.screenOn, engine.toggleScreen),
      if (ui.camOn) control('call-flip', Icons.cameraswitch_rounded, tr('appshell.call.flip'), false, engine.flipCamera),
      control('call-speaker', Icons.volume_up_rounded, tr('appshell.call.speaker'), ui.speaker, engine.toggleSpeaker),
      GlassButton(
        key: const Key('call-leave'),
        icon: Icons.call_end_rounded,
        label: tr('calls.leave'),
        size: CallLook.leave,
        iconSize: 30,
        tone: GlassTone.danger,
        onPressed: engine.leave,
      ),
    ]);
  }
}

/// After the end: why, in the middle.
class _Ended extends ConsumerWidget {
  const _Ended({required this.text, required this.top, required this.bottom});

  final String text;
  final double top;
  final double bottom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Padding(
      padding: EdgeInsets.fromLTRB(24, top, 24, bottom),
      child: Center(child: Text(text, key: const Key('call-ended'), textAlign: TextAlign.center, style: TextStyle(fontSize: 18, height: 1.4, color: c.fg))),
    );
  }
}
