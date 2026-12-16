import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'call_media_livekit.dart';

/// One person as the sound-and-picture layer sees them.
class MediaPeer {
  const MediaPeer({required this.id, required this.name, required this.isMe, this.speaking = false, this.micOn = false, this.video, this.screen = false});

  /// The person's user id (LiveKit's identity is the site's user id).
  final String id;
  final String name;
  final bool isMe;
  final bool speaking;
  final bool micOn;

  /// Their camera or screen, as a handle [CallMedia.videoView] draws; null: their picture is drawn instead.
  final Object? video;

  /// [video] is a shared screen (drawn whole and never mirrored), not a camera.
  final bool screen;
}

/// What the room says, as the call engine needs it.
sealed class MediaEvent {
  const MediaEvent();
}

/// The room is gone. [reason] is the protocol's name (`CLIENT_INITIATED`, `PARTICIPANT_REMOVED`...), null when none was given.
class MediaDisconnected extends MediaEvent {
  const MediaDisconnected(this.reason);
  final String? reason;
}

class MediaReconnecting extends MediaEvent {
  const MediaReconnecting();
}

class MediaReconnected extends MediaEvent {
  const MediaReconnected();
}

/// Anything else (somebody came, went, spoke, opened a camera): the people are read again.
class MediaChanged extends MediaEvent {
  const MediaChanged();
}

/// The sound and the picture of ONE attempt at a call: LiveKit in the app ([LiveKitMedia]), a fake in the tests. A rejoin makes a new one.
/// [connect], [setMicrophone] and [setCamera] throw when they fail (no network, a permission refused); the engine says why.
abstract class CallMedia {
  Stream<MediaEvent> get events;
  Future<void> connect(String url, String token);

  /// Out of the room, and everything let go. Never throws.
  Future<void> close();
  List<MediaPeer> peers();
  bool get micOn;
  bool get camOn;
  Future<void> setMicrophone(bool on);
  Future<void> setCamera(bool on);

  /// This device can share its screen (Android and Windows).
  bool get canShareScreen;
  bool get screenOn;

  /// Asks the person to allow the capture (Android's own box); true where nothing is asked. False: refused.
  Future<bool> requestScreenCapture();

  /// Starts or stops sharing the screen. Throws when the capture could not start.
  Future<void> setScreenShare(bool on);

  /// The camera to the back ([toBack]) or the front. False when it could not.
  Future<bool> flipCamera({required bool toBack});

  /// The loudspeaker on, or the earpiece (a headset wins when there is one).
  Future<void> setSpeaker(bool on);

  /// The picture of a [MediaPeer.video] handle.
  Widget videoView(Object video, {required bool mirror});
}

typedef CallMediaFactory = CallMedia Function();

/// How the engine gets a [CallMedia] for each attempt: LiveKit unless a test says otherwise.
final callMediaFactoryProvider = Provider<CallMediaFactory>((ref) => LiveKitMedia.new);
