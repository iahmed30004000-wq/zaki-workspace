import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter_webrtc/flutter_webrtc.dart' as rtc;
import 'package:livekit_client/livekit_client.dart';
import 'package:material_ui/material_ui.dart';

import 'call_media.dart';
import 'call_rules.dart';

/// [CallMedia] on LiveKit's own Flutter package: the site's room `zk-<callId>`, joined with the pass the site signs, so a call between the phone and
/// the site (or the Kotlin app) connects both ways. Nothing of it runs in the tests (no WebRTC there): they use a fake.
class LiveKitMedia implements CallMedia {
  LiveKitMedia();

  final Room _room = Room(roomOptions: const RoomOptions(adaptiveStream: true, dynacast: true));
  final StreamController<MediaEvent> _events = StreamController<MediaEvent>.broadcast();
  EventsListener<RoomEvent>? _listener;
  bool _closed = false;

  @override
  Stream<MediaEvent> get events => _events.stream;

  void _emit(MediaEvent e) {
    if (!_closed) _events.add(e);
  }

  @override
  Future<void> connect(String url, String token) async {
    _listener = _room.createListener()
      ..on<RoomDisconnectedEvent>((e) => _emit(MediaDisconnected(e.reason == null ? null : CallRules.reasonName(e.reason!.name))))
      ..on<RoomReconnectingEvent>((_) => _emit(const MediaReconnecting()))
      ..on<RoomReconnectedEvent>((_) => _emit(const MediaReconnected()))
      ..on<ParticipantConnectedEvent>((_) => _emit(const MediaChanged()))
      ..on<ParticipantDisconnectedEvent>((_) => _emit(const MediaChanged()))
      ..on<ActiveSpeakersChangedEvent>((_) => _emit(const MediaChanged()))
      ..on<TrackSubscribedEvent>((_) => _emit(const MediaChanged()))
      ..on<TrackUnsubscribedEvent>((_) => _emit(const MediaChanged()))
      ..on<TrackMutedEvent>((_) => _emit(const MediaChanged()))
      ..on<TrackUnmutedEvent>((_) => _emit(const MediaChanged()))
      ..on<LocalTrackPublishedEvent>((_) => _emit(const MediaChanged()))
      ..on<LocalTrackUnpublishedEvent>((_) => _emit(const MediaChanged()));
    await _room.connect(url, token);
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    try {
      await _listener?.dispose();
      await _room.disconnect();
      await _room.dispose();
    } catch (_) {
      // already gone: nothing is left to let go
    }
    await _events.close();
  }

  @override
  List<MediaPeer> peers() {
    final me = _room.localParticipant;
    return <MediaPeer>[
      if (me != null) _peerOf(me, isMe: true),
      for (final p in _room.remoteParticipants.values) _peerOf(p, isMe: false),
    ];
  }

  MediaPeer _peerOf(Participant p, {required bool isMe}) {
    VideoTrack? screen;
    VideoTrack? camera;
    for (final pub in p.videoTrackPublications) {
      final track = pub.track;
      if (track is! VideoTrack || pub.muted) continue;
      if (pub.source == TrackSource.screenShareVideo) {
        screen = track;
      } else if (pub.source == TrackSource.camera) {
        camera = track;
      }
    }
    return MediaPeer(id: p.identity, name: p.name, isMe: isMe, speaking: p.isSpeaking, micOn: p.isMicrophoneEnabled(), video: screen ?? camera, screen: screen != null);
  }

  @override
  bool get micOn => _room.localParticipant?.isMicrophoneEnabled() ?? false;

  @override
  bool get camOn => _room.localParticipant?.isCameraEnabled() ?? false;

  @override
  Future<void> setMicrophone(bool on) async => _room.localParticipant?.setMicrophoneEnabled(on);

  @override
  Future<void> setCamera(bool on) async => _room.localParticipant?.setCameraEnabled(on);

  @override
  bool get canShareScreen => Platform.isAndroid || Platform.isWindows;

  @override
  bool get screenOn => _room.localParticipant?.isScreenShareEnabled() ?? false;

  @override
  Future<bool> requestScreenCapture() async {
    if (!Platform.isAndroid) return true;
    try {
      return await rtc.Helper.requestCapturePermission();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> setScreenShare(bool on) async {
    final me = _room.localParticipant;
    if (me == null) throw StateError('not in the room');
    if (!on) {
      await me.setScreenShareEnabled(false);
      return;
    }
    if (Platform.isWindows) {
      // the main screen, with no list to choose from (the program has no words of its own for one)
      final sources = await rtc.desktopCapturer.getSources(types: <rtc.SourceType>[rtc.SourceType.Screen]);
      if (sources.isEmpty) throw StateError('no screen');
      final track = await LocalVideoTrack.createScreenShareTrack(ScreenShareCaptureOptions(sourceId: sources.first.id, maxFrameRate: 15));
      try {
        await me.publishVideoTrack(track);
      } catch (_) {
        // not published: the capture must not keep running with nobody to show it to
        await track.stop();
        rethrow;
      }
      _watchEnd(track);
      return;
    }
    final pub = await me.setScreenShareEnabled(true);
    final track = pub?.track;
    if (track is LocalVideoTrack) _watchEnd(track);
  }

  /// The capture ended under us (Android's own «stop sharing» chip, a screen that went away): the share is taken down and the engine hears of it.
  void _watchEnd(LocalVideoTrack track) {
    track.mediaStreamTrack.onEnded = () {
      if (_closed) return;
      unawaited(() async {
        try {
          await _room.localParticipant?.setScreenShareEnabled(false);
        } catch (_) {
          // the room is going away anyway
        }
        _emit(const MediaChanged());
      }());
    };
  }

  @override
  Future<bool> flipCamera({required bool toBack}) async {
    final me = _room.localParticipant;
    if (me == null) return false;
    for (final pub in me.videoTrackPublications) {
      final track = pub.track;
      if (pub.source == TrackSource.camera && track is LocalVideoTrack) {
        try {
          await track.setCameraPosition(toBack ? CameraPosition.back : CameraPosition.front);
          return true;
        } catch (_) {
          return false;
        }
      }
    }
    return false;
  }

  /// LiveKit's own routing (its audio switch on Android): off, a connected headset or Bluetooth wins over the earpiece.
  @override
  Future<void> setSpeaker(bool on) async {
    try {
      await AudioManager.instance.setSpeakerOutputPreferred(on);
    } catch (_) {
      // a phone without a choice of output: the sound stays where it is
    }
  }

  @override
  Widget videoView(Object video, {required bool mirror}) =>
      video is VideoTrack ? VideoTrackRenderer(video, fit: video.source == TrackSource.screenShareVideo ? VideoViewFit.contain : VideoViewFit.cover, mirrorMode: mirror ? VideoViewMirrorMode.mirror : VideoViewMirrorMode.off) : const SizedBox.shrink();
}
