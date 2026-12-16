import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../net/api_result.dart';
import '../../providers.dart';

/// Whether the person opened the info panel (the button on the conversation's bar). The window may hide it by itself when it narrows; this stays what they chose.
class InfoOpen extends Notifier<bool> {
  @override
  bool build() => false;
  void toggle() => state = !state;
  void close() => state = false;
}

final infoOpenProvider = NotifierProvider<InfoOpen, bool>(InfoOpen.new);

/// How many of each kind a conversation holds (`GET .../media?counts=1`), null when the site would not say.
class MediaCounts {
  const MediaCounts({required this.photos, required this.videos, required this.files, required this.audio, required this.links, required this.gifs, required this.voice});
  final int photos;
  final int videos;
  final int files;
  final int audio;
  final int links;
  final int gifs;
  final int voice;

  static MediaCounts? of(Map<String, dynamic> json) {
    final c = json['counts'];
    if (c is! Map) return null;
    int n(Object? v) => v is num ? v.toInt() : 0;
    final parts = json['parts'] is Map ? json['parts'] as Map : const <String, dynamic>{};
    final gifs = n(parts['GIF']);
    final music = parts['MUSIC'] == null ? n(c['AUDIO']) : n(parts['MUSIC']);
    return MediaCounts(photos: n(c['IMAGE']) - gifs, videos: n(c['VIDEO']), files: n(c['FILE']), audio: music, links: n(c['LINK']), gifs: gifs, voice: n(c['AUDIO']) - music);
  }
}

final mediaCountsProvider = FutureProvider.family<MediaCounts?, String>((ref, id) async {
  final r = await ref.watch(workspaceApiProvider).getJson('/api/chat/conversations/$id/media', query: <String, String>{'counts': '1'});
  return switch (r) { Ok(:final value) => MediaCounts.of(value), Err() => null };
});
