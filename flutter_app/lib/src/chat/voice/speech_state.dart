import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../net/api_result.dart';
import '../chat_state.dart' show chatRepositoryProvider;
import 'dictation.dart';
import 'speech_langs.dart';

/// The phone's speech recognition. Replaced at start with the real one, and in tests with a stand-in.
final speechEngineProvider = Provider<SpeechEngine>((ref) => throw UnimplementedError('speechEngineProvider is overridden at start'));

/// The person's «تحويل الكلام لنص» choices (`User.chatPrefs.speech`) and whether they were read (until then nothing is sent for the words by itself).
class SpeechState {
  const SpeechState({this.prefs = const SpeechPrefs(), this.ready = false});
  final SpeechPrefs prefs;
  final bool ready;
}

class SpeechNotifier extends Notifier<SpeechState> {
  @override
  SpeechState build() {
    unawaited(Future<void>.microtask(load));
    return const SpeechState();
  }

  Future<void> load() async {
    final r = await ref.read(chatRepositoryProvider).speechPrefs();
    if (!ref.mounted) return;
    if (r case Ok(:final value)) state = SpeechState(prefs: value, ready: true);
  }

  /// A choice: shown at once, saved on the account; a refused save puts the old one back and says so (false).
  Future<bool> change(SpeechPrefs next) async {
    final before = state;
    state = SpeechState(prefs: next, ready: true);
    final r = await ref.read(chatRepositoryProvider).saveSpeechPrefs(next);
    if (!ref.mounted) return true;
    if (r is Err<void>) {
      state = before;
      return false;
    }
    return true;
  }
}

final speechProvider = NotifierProvider<SpeechNotifier, SpeechState>(SpeechNotifier.new);
