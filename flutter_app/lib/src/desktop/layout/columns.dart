import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers.dart';

/// THE NUMBERS OF THE THREE COLUMNS (Telegram Desktop's), all of them pure.
abstract final class Cols {
  /// The folders rail: always this wide.
  static const double rail = 72;

  /// The chats column when it shows pictures only (a round picture and its counter).
  static const double pictures = 72;

  /// The widths the chats column may be dragged between, and where it starts.
  static const double chatsMin = 260;
  static const double chatsMax = 480;
  static const double chatsDefault = 340;

  /// Dragged under this, the column lets go and becomes pictures only.
  static const double snapToPictures = 150;

  /// The conversation pane never gets narrower than this: a column that would squeeze it folds to pictures first, then the layout becomes one column.
  static const double paneMin = 420;

  /// Under this the window is one column (the phone's own screens).
  static const double singleBelow = Cols.rail + Cols.pictures + Cols.paneMin;
}

/// What the window shows at this width.
class ColumnsPlan {
  const ColumnsPlan({required this.three, required this.chats, required this.picturesOnly});

  /// Rail + chats + pane. False: one column (the phone's screens at the window's width).
  final bool three;

  /// The chats column's width (pictures only → [Cols.pictures]); 0 when there is no such column.
  final double chats;
  final bool picturesOnly;

  /// What the pane gets.
  double paneOf(double window) => three ? window - Cols.rail - chats : window;
}

/// The plan for a window [width] when the person asked for a chats column of [wanted] (null: the default; at or under [Cols.snapToPictures]: pictures only),
/// keeping [reserve] pixels for the info panel.
ColumnsPlan planOf(double width, {double? wanted, double reserve = 0}) {
  if (width < Cols.singleBelow) return const ColumnsPlan(three: false, chats: 0, picturesOnly: false);
  final asked = wanted ?? Cols.chatsDefault;
  var chats = asked <= Cols.snapToPictures ? Cols.pictures : asked.clamp(Cols.chatsMin, Cols.chatsMax).toDouble();
  // the pane keeps its room: a chats column that would squeeze it folds to pictures first
  // [reserve]: room kept for the info panel the person opened — the list gives way to it before the pane does
  if (width - Cols.rail - chats - reserve < Cols.paneMin) chats = Cols.pictures;
  return ColumnsPlan(three: true, chats: chats, picturesOnly: chats == Cols.pictures);
}

/// The width the person dragged the chats column to, kept between runs (`desktop.columns`). Null: the default.
class ColumnsWanted extends Notifier<double?> {
  static const String _key = 'desktop.columns';

  @override
  double? build() {
    unawaited(_load());
    return null;
  }

  Future<void> _load() async {
    try {
      final raw = await ref.read(kvStoreProvider).read(_key);
      if (raw is String) {
        final v = (jsonDecode(raw) as Map)['w'];
        if (v is num && v.isFinite && ref.mounted && state == null) state = v.toDouble();
      }
    } catch (_) {
      // the default
    }
  }

  /// While dragging.
  void drag(double width) => state = width;

  /// Let go: the width is kept.
  Future<void> keep() async {
    final w = state;
    if (w == null) return;
    try {
      await ref.read(kvStoreProvider).write(_key, jsonEncode(<String, Object?>{'w': w}));
    } catch (_) {
      // not remembered this time
    }
  }
}

final columnsWantedProvider = NotifierProvider<ColumnsWanted, double?>(ColumnsWanted.new);
